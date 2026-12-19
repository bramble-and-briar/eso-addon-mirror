#!/usr/bin/env python3
"""
Ranked API — FastAPI server + website for the ESO 1v1 ladder.

  POST /account   {account, password}        create an account
  POST /login     {account, password}     -> {code}   signing key (website shows it)
  GET  /submit?account=&payload=&code=      the add-on's browser push
  GET  /api/ladder                       -> JSON standings (website fetches)
  GET  /api/player?account=&opponent=    -> one duelist's record (the Discord bot uses it)
  GET  /api/ladder.csv                   -> standings as a CSV download
  GET  /api/matches.csv                  -> every match as a CSV download (no account data)
  GET  /api/bg/upload?upload=&part=&parts=&data=
                                            one piece of the add-on's save file (website)
  GET  /api/bg/submit?account=&data=&code=  one battleground, signed (an add-on's browser push)
  GET  /api/bg                           -> your battleground records + players met
  GET  /api/bg/match/{id}                -> one full match (scoreboard, kill feed, timeline...)
  GET  /api/bg/ladder                    -> battleground ELO standings (public, see bg_elo.py)
  GET  /api/bg/elo?account=              -> one player's rating + last 50 changes (public)
  GET  /bg                                  battleground ladder page (/submit redirects BG1 results here)
  GET  /                                    serves web/index.html
  GET  /ladder                              serves web/ladder/index.html (/submit redirects here)

  /api/bg* (except submit, ladder and elo) needs "Authorization: Bearer <token>" (the token /login returns) and only
  ever shows an account its own data.

Storage:
  Everything lives in Elasticsearch (no SQLite):
  * Accounts + encrypted login codes: index RANKED_ES_ACCOUNT_INDEX (default
    "ranked-accounts"), doc id = account name, so names are unique.
  * Matches + ladder: index RANKED_ES_INDEX (default "ranked-matches").
    Configure with RANKED_ES_URL (default http://localhost:9200) and, if security
    is on, RANKED_ES_USER + RANKED_ES_PASSWORD (use https so the password isn't
    sent in the clear; RANKED_ES_CA_CERTS = path to ES's http_ca.crt if self-signed). Doc id = "<account>:<ended>" so a resubmit is a no-op.
  * Battlegrounds: index RANKED_ES_BG_INDEX (default "ranked-battlegrounds"), one doc
    per account + match; and RANKED_ES_BG_PLAYERS_INDEX (default "ranked-bg-players"),
    one doc per account. The add-on's data is kept whole, as JSON text.
  * Battleground ELO uploads: index RANKED_ES_BG_ELO_INDEX (default "ranked-bg-elo").

Credential model:
  * /login issues a random 16-CHARACTER key and stores it ENCRYPTED AT REST with
    Fernet (symmetric AES-128-CBC + HMAC). The Fernet key lives outside
    Elasticsearch (env RANKED_FERNET_KEY, else a 0600 key file next to app.py).
  * The add-on signs each result with HMAC-SHA256 keyed by that key and
    sends only the HMAC in the URL. The key itself never travels in the URL.
  * The key is PERSISTENT: it never expires and logging in again returns the same one.
    To rotate a leaked key, clear account.code_enc and the next login issues a fresh one.
  * Old 5-digit codes can be brute-forced offline from one observed submit URL. They keep
    working until the account's next login, which replaces them with a key. To force
    everyone over, clear code_enc on all accounts.

Run (dev):
  pip install "fastapi>=0.110" "uvicorn[standard]>=0.29" "cryptography>=42" "elasticsearch>=8,<9"
  cd api && python app.py            # uvicorn.run on 127.0.0.1:3000
Production: TLS + no reload.
"""
import base64, hmac, hashlib, logging, secrets, time, re, os, threading, pathlib, csv, io, json, zlib
from fastapi import Depends, FastAPI, HTTPException, Query, Request
from fastapi.responses import HTMLResponse, JSONResponse, RedirectResponse, Response, StreamingResponse
from pydantic import BaseModel, field_validator
from dotenv import load_dotenv; load_dotenv()
from cryptography.fernet import Fernet, InvalidToken
from elasticsearch import Elasticsearch, ApiError, ConflictError, NotFoundError, TransportError
from elasticsearch.helpers import BulkIndexError, bulk, scan
from bg_elo import BgStore, bg_router
from sbr_import import BadSave, read_one, read_save
WEB = pathlib.Path(__file__).resolve().parent.parent / "web"
KEYFILE = pathlib.Path(__file__).resolve().parent / "fernet.key"

ACCOUNT_RE = re.compile(r"^@[A-Za-z0-9 ._'-]{1,29}$")
OPP_MAX = 64
PBKDF2_ROUNDS = 200_000

ES_URL = os.environ.get("ELASTICSEARCH_URL", "http://localhost:9200")
ES_INDEX = os.environ.get("RANKED_ES_INDEX", "ranked-matches")
ES_ACCOUNT_INDEX = os.environ.get("RANKED_ES_ACCOUNT_INDEX", "ranked-accounts")
ES_BG_INDEX = os.environ.get("RANKED_ES_BG_INDEX", "ranked-battlegrounds")
ES_BG_PLAYERS_INDEX = os.environ.get("RANKED_ES_BG_PLAYERS_INDEX", "ranked-bg-players")
ES_BG_ELO_INDEX = os.environ.get("RANKED_ES_BG_ELO_INDEX", "ranked-bg-elo")
ES_USER = os.environ.get("ELASTICSEARCH_USERNAME")
ES_PASSWORD = os.environ.get("ELASTICSEARCH_PASSWORD")
ES = Elasticsearch(
    ES_URL,
    basic_auth=(ES_USER, ES_PASSWORD) if ES_USER else None,   # username/password login
    ca_certs=os.environ.get("RANKED_ES_CA_CERTS") or None,     # ES 8's self-signed http_ca.crt, for https
    request_timeout=5,
)
ACCOUNT_MAPPING = {
    "dynamic": "strict",
    "properties": {
        "account":  {"type": "keyword"},
        "pw_hash":  {"type": "keyword", "index": False},   # stored, never searchable
        "pw_salt":  {"type": "keyword", "index": False},
        "code_enc": {"type": "keyword", "index": False},   # Fernet token (ASCII)
        "created":  {"type": "date", "format": "epoch_second"},
    },
}
MATCH_MAPPING = {
    "dynamic": "strict",
    "properties": {
        "account":   {"type": "keyword"},
        "opponent":  {"type": "keyword"},
        "won":       {"type": "byte"},
        "my_score":  {"type": "integer"},
        "opp_score": {"type": "integer"},
        "zone":      {"type": "integer"},
        "ended":     {"type": "date", "format": "epoch_second"},
    },
}
# JSON text: kept in _source only. doc_values must be off too, or ES rejects long values.
_BLOB = {"type": "keyword", "index": False, "doc_values": False}
BG_MAPPING = {
    "dynamic": "strict",
    "properties": {
        "account":  {"type": "keyword"},
        "match_id": {"type": "keyword"},
        "at":       {"type": "long"},       # match start, unix seconds
        "result":   {"type": "keyword"},
        "has_full": {"type": "boolean"},
        "record":   _BLOB,                  # the add-on's summary record
        "full":     _BLOB,                  # the whole match, while the add-on still had it
    },
}
BG_PLAYERS_MAPPING = {
    "dynamic": "strict",
    "properties": {"account": {"type": "keyword"}, "updated": {"type": "long"}, "players": _BLOB},
}


def load_fernet() -> Fernet:
    # Prefer an env-provided key; otherwise persist one in a 0600 file so codes
    # survive restarts. Keep this key OUT of the database and out of backups.
    k = os.environ.get("FERNET_KEY")
    if k:
        return Fernet(k.encode())
    if KEYFILE.exists():
        return Fernet(KEYFILE.read_bytes())
    k = Fernet.generate_key()
    KEYFILE.write_bytes(k)
    try:
        os.chmod(KEYFILE, 0o600)
    except OSError:
        pass
    return Fernet(k)


FERNET = load_fernet()
app = FastAPI(title="Ranked API", docs_url=None, redoc_url=None)
bg_elo = BgStore(ES, ES_BG_ELO_INDEX)
app.include_router(bg_router(bg_elo))


_es_ready = False
def ensure_indexes():
    # Create both indexes on first use (not at import), so the site still starts
    # if Elasticsearch is down; routes then report "offline" instead.
    global _es_ready
    if not _es_ready:
        for name, mapping in ((ES_ACCOUNT_INDEX, ACCOUNT_MAPPING), (ES_INDEX, MATCH_MAPPING)):
            ES.options(ignore_status=400).indices.create(index=name, mappings=mapping)  # 400 = exists
        _es_ready = True


_bg_ready = False
def ensure_bg_indexes():
    # Separate from the above: if these can't be created, logins and the ladder still work.
    global _bg_ready
    if not _bg_ready:
        for name, mapping in ((ES_BG_INDEX, BG_MAPPING), (ES_BG_PLAYERS_INDEX, BG_PLAYERS_MAPPING)):
            ES.options(ignore_status=400).indices.create(index=name, mappings=mapping)  # 400 = exists
        _bg_ready = True


def es_index() -> str:
    ensure_indexes()
    return ES_INDEX


def get_account(account: str):
    """Return (doc, seq_no, primary_term) or None. GET is real-time, no refresh needed."""
    ensure_indexes()
    try:
        r = ES.get(index=ES_ACCOUNT_INDEX, id=account)
    except NotFoundError:
        return None
    return r["_source"], r["_seq_no"], r["_primary_term"]


ES_DOWN = (ApiError, TransportError)


def hash_pw(pw, salt):
    return hashlib.pbkdf2_hmac("sha256", pw.encode(), bytes.fromhex(salt), PBKDF2_ROUNDS).hex()


_lock = threading.Lock()
_attempts = {}
def throttle(key, limit=10, window=300):
    now = time.time()
    with _lock:
        hits = [t for t in _attempts.get(key, []) if now - t < window]
        hits.append(now)
        _attempts[key] = hits
        return len(hits) <= limit


SESSION_TTL = 12 * 3600

# Signing keys: 16 characters, about 79 bits, without the look-alikes 0/o, 1/l/i.
KEY_CHARS = "abcdefghjkmnpqrstuvwxyz23456789"
OLD_CODE = re.compile(r"[0-9]{5}")       # what /login used to issue; guessable from one link


def new_key() -> str:
    return "".join(secrets.choice(KEY_CHARS) for _ in range(16))


def make_token(account: str) -> str:
    """Website session: an encrypted, timestamped account name. Nothing is stored."""
    return FERNET.encrypt(json.dumps({"session": account}).encode()).decode()


def signed_in(request: Request) -> str:
    scheme, _, token = request.headers.get("authorization", "").partition(" ")
    try:
        if scheme.lower() != "bearer":
            raise ValueError
        # login codes are Fernet tokens too, but never decrypt to {"session": ...}
        return json.loads(FERNET.decrypt(token.encode(), ttl=SESSION_TTL))["session"]
    except (InvalidToken, ValueError, KeyError, TypeError):
        raise HTTPException(401, "log in first")


class Credentials(BaseModel):
    account: str
    password: str

    @field_validator("account")
    @classmethod
    def _acct(cls, v):
        v = v.strip()
        if not ACCOUNT_RE.match(v):
            raise ValueError("account must be @Name (letters, numbers, . _ ' - space)")
        return v

    @field_validator("password")
    @classmethod
    def _pw(cls, v):
        if not (8 <= len(v) <= 128):
            raise ValueError("password must be 8-128 characters")
        return v


@app.post("/account")
def create_account(body: Credentials):
    salt = secrets.token_hex(16)
    doc = {"account": body.account, "pw_hash": hash_pw(body.password, salt),
           "pw_salt": salt, "code_enc": None, "created": int(time.time())}
    try:
        ensure_indexes()
        # op_type=create on id=account is the old PRIMARY KEY: a second create conflicts.
        ES.index(index=ES_ACCOUNT_INDEX, id=body.account, document=doc, op_type="create")
    except ConflictError:
        raise HTTPException(409, "account exists")
    except ES_DOWN:
        raise HTTPException(503, "accounts offline, try again shortly")
    return {"ok": True}


@app.post("/login")
def login(body: Credentials):
    if not throttle("login:" + body.account):
        raise HTTPException(429, "too many attempts, wait a few minutes")
    try:
        for _ in range(3):                              # retry if a parallel login races us
            found = get_account(body.account)
            ok = bool(found) and hmac.compare_digest(
                found[0]["pw_hash"], hash_pw(body.password, found[0]["pw_salt"]))
            if not ok:
                raise HTTPException(403, "bad login")
            row, seq_no, term = found
            if row.get("code_enc"):                     # persistent: reuse the account's code
                try:
                    code = FERNET.decrypt(row["code_enc"].encode()).decode()  # no ttl
                    if not OLD_CODE.fullmatch(code):    # a 5-digit code is replaced below
                        return {"ok": True, "account": body.account, "code": code,
                                "token": make_token(body.account)}
                except InvalidToken:                    # e.g. Fernet key changed; issue a new one
                    pass
            code = new_key()
            code_enc = FERNET.encrypt(code.encode()).decode()   # encrypted at rest
            try:
                # Optimistic concurrency: only write if nobody changed the doc since we read it,
                # so two simultaneous first logins can't hand out two different keys.
                ES.update(index=ES_ACCOUNT_INDEX, id=body.account, doc={"code_enc": code_enc},
                          if_seq_no=seq_no, if_primary_term=term)
            except ConflictError:
                continue                                # someone else set it; re-read and reuse
            return {"ok": True, "account": body.account, "code": code,
                    "token": make_token(body.account)}
    except ES_DOWN:
        raise HTTPException(503, "accounts offline, try again shortly")
    raise HTTPException(503, "busy, try again")


def _to_bg(status: str) -> RedirectResponse:
    return RedirectResponse(f"/bg?status={status}", status_code=303)


def _to_duels(status: str) -> RedirectResponse:
    # Send the browser straight to the ladder page; it shows a fixed message per status.
    return RedirectResponse(f"/ladder?status={status}", status_code=303)


@app.get("/submit")
def submit(account: str = Query(...), payload: str = Query(...), code: str = Query(...)):
    is_bg = payload.startswith("BG1|")                  # a battleground for the ELO ladder
    _to_ladder = _to_bg if is_bg else _to_duels
    # Throttle online guessing per account (does not stop OFFLINE brute force —
    # see SECURITY.md — but blunts someone hammering /submit with guesses).
    if not throttle("submit:" + account, limit=30, window=300):
        return _to_ladder("throttled")
    try:
        found = get_account(account)
    except ES_DOWN:
        return _to_ladder("offline")
    if not found or not found[0].get("code_enc"):
        return _to_ladder("nosession")
    try:
        real_code = FERNET.decrypt(found[0]["code_enc"].encode()).decode()   # persistent: no ttl
    except InvalidToken:                                # undecryptable (key changed): log in again
        return _to_ladder("nosession")
    expected = hmac.new(real_code.encode(), payload.encode(), hashlib.sha256).hexdigest()
    if not hmac.compare_digest(expected.encode(), code.encode()):
        return _to_ladder("badsig")
    if is_bg:
        return _to_bg(bg_elo.submit(account, payload))
    try:
        tag, me, opp, won, my, opp_s, zone, ended = payload.split("|")
        assert tag == "RA1" and me == account.lower()
        doc = {"account": account, "opponent": opp[:OPP_MAX], "won": int(won) & 1,
               "my_score": int(my), "opp_score": int(opp_s), "zone": int(zone), "ended": int(ended)}
    except Exception:
        return _to_ladder("malformed")
    try:
        # op_type=create + deterministic id = the old (account, ended) primary key.
        # refresh=wait_for so the ladder we redirect to already includes this match.
        ES.index(index=es_index(), id=f"{account}:{doc['ended']}", document=doc,
                 op_type="create", refresh="wait_for")
    except ConflictError:
        return _to_ladder("duplicate")
    except ES_DOWN:
        return _to_ladder("offline")
    return _to_ladder("recorded")


def ladder_rows():
    """Top 100 by wins, then games. Raises ES_DOWN errors to the caller."""
    res = ES.search(index=es_index(), size=0, aggs={"players": {
        "terms": {"field": "account", "size": 100,
                  "order": [{"wins": "desc"}, {"_count": "desc"}]},
        "aggs": {"wins": {"sum": {"field": "won"}}},
    }})
    players = []
    for b in res["aggregations"]["players"]["buckets"]:
        games, wins = b["doc_count"], int(b["wins"]["value"])
        players.append({"account": b["key"], "wins": wins, "losses": games - wins, "games": games})
    return players


@app.get("/api/ladder")
def ladder():
    try:
        return JSONResponse({"players": ladder_rows()})
    except ES_DOWN:
        return JSONResponse({"error": "ladder offline"}, status_code=503)


@app.get("/api/player")
def player(account: str = Query(..., max_length=OPP_MAX), opponent: str | None = Query(None, max_length=OPP_MAX)):
    """Duel record of one account (any capitalisation), optionally against one opponent.
    Only duel results, which /api/matches.csv already publishes."""
    same = lambda field, v: {"term": {field: {"value": v, "case_insensitive": True}}}
    try:
        names = ES.search(index=es_index(), size=0, query=same("account", account),
                          aggs={"names": {"terms": {"field": "account", "size": 20}}})["aggregations"]["names"]["buckets"]
        if not names:
            raise HTTPException(404, "no duels recorded for that account")
        found = [b["key"] for b in names]
        name = account if account in found else found[0]
        filters = [{"term": {"account": name}}] + ([same("opponent", opponent)] if opponent else [])
        res = ES.search(index=es_index(), query={"bool": {"filter": filters}}, size=10, sort=[{"ended": "desc"}],
                        track_total_hits=True, source=["opponent", "won", "my_score", "opp_score", "ended"],
                        aggs={"wins": {"sum": {"field": "won"}},
                              "opponents": {"terms": {"field": "opponent", "size": 5}, "aggs": {"wins": {"sum": {"field": "won"}}}}})
        rank = next((i for i, p in enumerate(ladder_rows(), 1) if p["account"] == name), None)
    except ES_DOWN:
        raise HTTPException(503, "ladder offline")
    games, wins = res["hits"]["total"]["value"], int(res["aggregations"]["wins"]["value"])
    return {"account": name, "rank": rank, "wins": wins, "losses": games - wins, "games": games,
            "opponents": [{"opponent": b["key"], "games": b["doc_count"], "wins": int(b["wins"]["value"])}
                          for b in res["aggregations"]["opponents"]["buckets"]],
            "recent": [h["_source"] for h in res["hits"]["hits"]]}


# ---- CSV downloads (matches + standings only; the accounts index is never exported) ----

def _cell(v):
    # CSV/formula injection guard (OWASP): spreadsheet apps run cells starting with
    # = + - @ (or tab/CR) as formulas, and opponent names are free text from the add-on.
    if isinstance(v, str) and v[:1] in ("=", "+", "-", "@", "\t", "\r"):
        return "'" + v
    return v


def _csv_line(row) -> str:
    buf = io.StringIO()
    csv.writer(buf).writerow([_cell(v) for v in row])
    return buf.getvalue()


def _csv_response(lines, name: str) -> StreamingResponse:
    fname = f"{name}-{time.strftime('%Y-%m-%d', time.gmtime())}.csv"
    return StreamingResponse(lines, media_type="text/csv; charset=utf-8",
                             headers={"Content-Disposition": f'attachment; filename="{fname}"',
                                      "Cache-Control": "no-store"})


def _dump_allowed(request: Request) -> bool:
    ip = request.client.host if request.client else "?"
    return throttle("dump:" + ip, limit=10, window=60)    # exports scan the whole index


@app.get("/api/ladder.csv")
def ladder_csv(request: Request):
    if not _dump_allowed(request):
        raise HTTPException(429, "too many downloads, wait a minute")
    try:
        rows = ladder_rows()
    except ES_DOWN:
        raise HTTPException(503, "ladder offline")
    lines = [_csv_line(["rank", "account", "wins", "losses", "games"])]
    lines += [_csv_line([i, p["account"], p["wins"], p["losses"], p["games"]])
              for i, p in enumerate(rows, 1)]
    return _csv_response(iter(lines), "ranked-ladder")


MATCH_COLS = ["account", "opponent", "won", "my_score", "opp_score", "zone", "ended"]

@app.get("/api/matches.csv")
def matches_csv(request: Request):
    if not _dump_allowed(request):
        raise HTTPException(429, "too many downloads, wait a minute")
    try:
        hits = scan(ES, index=es_index(), query={"sort": [{"ended": "desc"}]},
                    preserve_order=True, size=1000, _source=MATCH_COLS)
        first = next(hits, None)          # fail with a 503 now, not halfway through a download
    except ES_DOWN:
        raise HTTPException(503, "ladder offline")

    def lines():
        yield _csv_line(MATCH_COLS + ["ended_utc"])
        h = first
        while h is not None:
            d = h["_source"]
            ended = time.strftime("%Y-%m-%d %H:%M:%S", time.gmtime(int(d["ended"])))
            yield _csv_line([d.get(k) for k in MATCH_COLS] + [ended])
            h = next(hits, None)
    return _csv_response(lines(), "ranked-matches")


# ---- Battlegrounds: what the Scoreboard Remastered add-on logged ----
# Data arrives in GET query strings. The website gzips the add-on's save file, base64url-encodes
# it and sends it in pieces short enough for any proxy's URL limit.

MAX_SAVE_BYTES = 48 * 1024 * 1024
MAX_PART_CHARS = 6000
MAX_PARTS = 2000
UPLOAD_TTL = 600
MAX_PENDING_CHARS = 200_000_000          # all unfinished uploads together
_uploads = {}                            # account -> unfinished upload (this process only)


class _NoUploadLog(logging.Filter):
    """Those URLs hold players' data and run to thousands of characters: keep them out of the log."""
    def filter(self, record):
        return not any(isinstance(a, str) and (a.startswith(("/api/bg/upload", "/api/bg/submit")) or a.startswith("/submit") and "payload=BG1" in a) for a in record.args or ())


logging.getLogger("uvicorn.access").addFilter(_NoUploadLog())


def _add_part(account: str, upload: str, part: int, parts: int, data: str):
    """Keep one piece. Returns (pieces so far, the whole text once complete)."""
    now = time.time()
    with _lock:
        for a in [a for a, u in _uploads.items() if now - u["at"] > UPLOAD_TTL]:
            del _uploads[a]
        u = _uploads.get(account)
        if not u or u["id"] != upload or u["parts"] != parts:      # a new upload replaces an unfinished one
            u = _uploads[account] = {"id": upload, "parts": parts, "got": {}}
        if part not in u["got"] and sum(len(d) for x in _uploads.values() for d in x["got"].values()) + len(data) > MAX_PENDING_CHARS:
            raise HTTPException(503, "busy, try again shortly")
        u["at"] = now
        u["got"][part] = data
        if len(u["got"]) < parts:
            return len(u["got"]), None
        del _uploads[account]
    return parts, "".join(u["got"][i] for i in range(1, parts + 1))


def _unzip(text: str) -> bytes:
    try:
        d = zlib.decompressobj(31)                                  # 31 = gzip
        out = d.decompress(base64.b64decode(text + "=" * (-len(text) % 4), altchars=b"-_", validate=True), MAX_SAVE_BYTES)
    except (ValueError, zlib.error):
        raise BadSave("the upload arrived damaged, try again")
    if d.unconsumed_tail:
        raise BadSave("that file is too big to be the add-on's save")
    if not d.eof:
        raise BadSave("the upload arrived damaged, try again")
    return out

MAX_BG_RECORDS = 5000


def _dumps(v) -> str:
    return json.dumps(v, ensure_ascii=False, separators=(",", ":"))


def _unix(v) -> int:
    return int(v) if isinstance(v, (int, float)) and 0 <= v < 1e11 else 0


def _stored_players(account: str) -> dict:
    try:
        return json.loads(ES.get(index=ES_BG_PLAYERS_INDEX, id=account)["_source"]["players"])
    except NotFoundError:
        return {}


def store_save(account: str, save: dict) -> dict:
    ensure_bg_indexes()
    es = ES.options(request_timeout=60)

    def actions():
        for mid, rec in save["records"].items():
            doc = {"account": account, "match_id": mid, "at": _unix(rec.get("at")),
                   "result": str(rec.get("result") or "unknown")[:16], "record": _dumps(rec)}
            if mid in save["matches"]:
                doc.update(has_full=True, full=_dumps(save["matches"][mid]))
            # An update keeps fields it doesn't name: once the add-on drops the full match,
            # later uploads only carry the record and the stored full match stays.
            yield {"_op_type": "update", "_index": ES_BG_INDEX, "_id": f"{account}:{mid}",
                   "doc": doc, "doc_as_upsert": True}

    new = 0
    if save["records"]:
        ids = [f"{account}:{mid}" for mid in save["records"]]
        for i in range(0, len(ids), 500):
            found = es.mget(index=ES_BG_INDEX, ids=ids[i:i + 500], source=False)["docs"]
            new += sum(not d.get("found") for d in found)
        bulk(es, actions(), max_chunk_bytes=20 * 1024 * 1024, refresh="wait_for")

    # Player totals only grow, so the entry with more matches is the newer one. Players the
    # add-on has since trimmed stay.
    players = _stored_players(account)
    count = lambda e: e.get("matches") if isinstance(e.get("matches"), (int, float)) else 0
    for key, e in save["players"].items():
        if key not in players or count(e) >= count(players[key]):
            players[key] = e
    if save["players"]:
        es.index(index=ES_BG_PLAYERS_INDEX, id=account, refresh="wait_for",
                 document={"account": account, "updated": int(time.time()), "players": _dumps(players)})
    return {"ok": True, "new": new, "matches": len(save["records"]), "full": len(save["matches"]),
            "players": len(save["players"]), "skipped": save["skipped"]}


@app.get("/api/bg/upload")
def bg_upload(response: Response, account: str = Depends(signed_in),
              upload: str = Query(..., pattern=r"^[A-Za-z0-9-]{8,64}$"),
              part: int = Query(..., ge=1, le=MAX_PARTS), parts: int = Query(..., ge=1, le=MAX_PARTS),
              data: str = Query(..., min_length=1, max_length=MAX_PART_CHARS)):
    response.headers["Cache-Control"] = "no-store"       # a GET that writes must never be cached
    if part > parts:
        raise HTTPException(422, "part is past the end")
    got, text = _add_part(account, upload, part, parts, data)
    if text is None:
        return {"ok": True, "done": False, "received": got}
    if not throttle("upload:" + account, limit=12, window=300):
        raise HTTPException(429, "too many uploads, wait a few minutes")
    try:
        save = read_save(_unzip(text), account)
        if len(save["records"]) > MAX_BG_RECORDS:
            raise BadSave("too many matches in that file")
        return {**store_save(account, save), "done": True}
    except BadSave as e:
        raise HTTPException(422, str(e))
    except (BulkIndexError, *ES_DOWN):
        raise HTTPException(503, "storage offline, try again shortly")


@app.get("/api/bg/submit")
def bg_submit(account: str = Query(...), data: str = Query(...), code: str = Query(...)):
    """One battleground in one link, like /submit: data is SBR.Pack() of a match or of its
    summary record, code is the hex HMAC-SHA256 of data keyed by the signing key."""
    def done(status):
        return RedirectResponse(f"/?status={status}#records", status_code=303, headers={"Cache-Control": "no-store"})
    if not throttle("submit:" + account, limit=30, window=300):     # shared with /submit: same secret
        return done("throttled")
    try:
        found = get_account(account)
        if not found or not found[0].get("code_enc"):
            return done("nosession")
        real_code = FERNET.decrypt(found[0]["code_enc"].encode()).decode()
        expected = hmac.new(real_code.encode(), data.encode(), hashlib.sha256).hexdigest()
        if not hmac.compare_digest(expected.encode(), code.encode()):
            return done("badsig")
        return done("recorded" if store_save(account, read_one(data.encode(), account))["new"] else "duplicate")
    except InvalidToken:
        return done("nosession")
    except BadSave:
        return done("malformed")
    except (BulkIndexError, *ES_DOWN):
        return done("offline")


@app.get("/api/bg")
def bg_records(account: str = Depends(signed_in)):
    try:
        ensure_bg_indexes()
        hits = ES.search(index=ES_BG_INDEX, size=MAX_BG_RECORDS, sort=[{"at": "desc"}],
                         query={"term": {"account": account}}, source=["record", "has_full"])["hits"]["hits"]
        players = _stored_players(account)
    except ES_DOWN:
        raise HTTPException(503, "storage offline, try again shortly")
    records = [{**json.loads(h["_source"]["record"]), "hasFull": bool(h["_source"].get("has_full"))} for h in hits]
    return JSONResponse({"records": records, "players": players}, headers={"Cache-Control": "no-store"})


@app.get("/api/bg/match/{match_id}")
def bg_match(match_id: str, account: str = Depends(signed_in)):
    try:
        ensure_bg_indexes()
        full = ES.get(index=ES_BG_INDEX, id=f"{account}:{match_id}")["_source"].get("full")
    except NotFoundError:
        full = None
    except ES_DOWN:
        raise HTTPException(503, "storage offline, try again shortly")
    if not full:
        raise HTTPException(404, "only the summary of that match was saved")
    return Response(full, media_type="application/json", headers={"Cache-Control": "no-store"})


@app.get("/", response_class=HTMLResponse)
def index():
    return HTMLResponse((WEB / "index.html").read_text(encoding="utf-8"))


@app.get("/ladder", response_class=HTMLResponse)
def ladder_page():
    return HTMLResponse((WEB / "ladder" / "index.html").read_text(encoding="utf-8"))


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="127.0.0.1", port=3000, log_level="info")
    # Production: terminate TLS here or at a reverse proxy, e.g.
    #   uvicorn.run(app, host="0.0.0.0", port=443,
    #               ssl_keyfile="key.pem", ssl_certfile="cert.pem")
    # Do not pass reload=True in production.
