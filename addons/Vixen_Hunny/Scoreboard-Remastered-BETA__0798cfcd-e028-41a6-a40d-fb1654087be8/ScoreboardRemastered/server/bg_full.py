"""Whole battlegrounds sent straight from the game: every column of the website's CSV export.

Put this file next to app.py. In app.py, below store_save():

    from bg_full import bg_full_router

    def _bg_secret(account):
        found = get_account(account)
        if not found or not found[0].get("code_enc"):
            return None
        try:
            return FERNET.decrypt(found[0]["code_enc"].encode()).decode()
        except InvalidToken:
            return None

    def _bg_save(account, packed):
        try:
            return "recorded" if store_save(account, read_one(packed, account))["new"] else "duplicate"
        except BadSave:
            return "malformed"

    app.include_router(bg_full_router(
        _bg_secret, _bg_save, lambda account: throttle("submit:" + account, limit=30, window=300),
        (BulkIndexError, *ES_DOWN)))

A link only holds about 2000 characters, so the add-on (Data/Website.lua) sends a match in a few:

    GET /api/bg/submit/full?a=@You&m=<ended>&p=<part>&n=<parts>&d=<data>&code=<hmac>

code is the hex HMAC-SHA256 of "BG2|a|m|p|n|d" with the account's code. Once every part is here
they're turned back into what SBR.Pack(match) gives, so read_one() and store_save() treat it like
any other match. Unfinished matches are kept in memory for an hour, so run one server process (as
/api/bg/upload already needs).
"""
import hashlib
import hmac
import re
import threading
import time

MAX_PARTS, MAX_DATA, KEEP_SECONDS, MAX_PENDING = 12, 2000, 3600, 2000
ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"

# The order is the format. It must match Data/Website.lua.
MATCH = ("battlegroundId", "gameType", "teamSize", "numTeams", "numRounds", "startedAt", "endedAt", "duration", "localTeam")
SCORES = ("SCORE", "KILL", "DEATH", "ASSISTS", "DAMAGE_DONE", "HEALING_DONE", "FLAG_CAPTURED", "KILLED_FLAG_CARRIER",
          "FLAG_CARRIED_TIME", "CAPTURE_DEFENSE_POINTS", "KILL_STREAK", "DAMAGE_TAKEN", "DAMAGED_FLAG_CARRIER",
          "HEALED_FLAG_CARRIER", "CAPTURE_KILLED_ATTACKER", "CAPTURE_KILLED_DEFENDER", "HEALING_DEFENDERS",
          "DAMAGE_SHIELDS_GRANTED", "BUFFS_GRANTED", "DEBUFFS_GRANTED", "FLAG_RETURNED", "RELIC_CAPTURED", "CAPTURE_POINT")
FIGHT = ("damageDone", "healingDone", "damageTaken", "healingTaken", "dps", "hps", "killingBlows", "deaths", "interrupts",
         "interrupted", "ccApplied", "ccTaken", "damageShielded", "damageBlocked", "mitigated", "overheal", "critRate",
         "healCritRate", "maxHit", "lightAttacks", "heavyAttacks", "skillCasts", "ultimates", "weaves", "fights", "activeTime")
VS = ("damageFromYou", "damageToYou", "healedByYou", "healedYou", "killedByYou", "killedYou")


class _Bits:
    def __init__(self, text):
        self.bits = "".join(f"{ALPHABET.index(c):06b}" for c in text)
        self.at = 0

    def take(self, width):
        end = self.at + width
        if end > len(self.bits):
            raise ValueError("cut short")
        value = int(self.bits[self.at:end] or "0", 2)
        self.at = end
        return value

    def number(self):                       # 0 is "nothing", so values are one higher
        return self.take(self.take(6)) - 1 if self._some() else None

    def _some(self):
        return self.take(1) == 1

    def text(self):
        out = bytearray()
        for _ in range(self.take(8)):
            v = self.take(6)
            out += b" " if v == 62 else bytes([self.take(8)]) if v == 63 else ALPHABET[v].encode()
        return out.decode("utf-8")

    def column(self, count):
        width, hundredths = self.take(6), self.take(1)
        values = [self.take(width) - 1 if width else -1 for _ in range(count)]
        return [None if v < 0 else v / 100 if hundredths else v for v in values]


def decode(text):
    """The joined parts -> the match as the add-on keeps it. Raises ValueError."""
    b = _Bits(text)
    m = {"id": b.text(), "name": b.text(), "gameTypeName": b.text(), "account": b.text(), "character": b.text()}
    m["result"] = ("won", "lost", "tie", "unknown")[b.take(2)]
    m.update((k, b.number()) for k in MATCH)
    m["teams"] = {}
    for _ in range(b.take(3)):
        i = b.number()
        m["teams"][i] = {"id": i, "name": b.text(), "color": b.text(), "score": b.number(), "roundsWon": b.number()}
    classes = [b.text() for _ in range(b.take(6))]
    sources = [b.text() for _ in range(b.take(6))]
    medals = [(b.text(), b.number()) for _ in range(b.take(8))]
    count = b.take(6)
    names = [(b.text(), b.text()) for _ in range(count)]
    col = lambda: b.column(count)
    team, class_id, cls, local, left, lives = col(), col(), col(), col(), col(), col()
    scores = {k: col() for k in SCORES}
    medal_count = col()
    fight = {k: col() for k in FIGHT}
    vs = {k: col() for k in VS}
    source, earned = col(), col()
    total = sum(n or 0 for n in earned)
    if total > 2000:
        raise ValueError("medals")
    which, times = b.column(total), b.column(total)
    m["columnsSeen"] = {k: True for k, v in scores.items() if any(x is not None for x in v)}
    m["players"], at = {}, 0
    for i, (character, account) in enumerate(names):
        row = lambda columns: {k: v[i] for k, v in columns.items() if v[i] is not None}
        n = earned[i] or 0
        p = {"characterName": character or None, "displayName": account or None, "team": team[i], "classId": class_id[i],
             "className": classes[cls[i]] if cls[i] is not None else None, "isLocal": bool(local[i]), "left": bool(left[i]) or None,
             "lives": lives[i], "scores": row(scores), "medalCount": medal_count[i],
             "medals": [{"name": medals[w][0], "id": medals[w][1], "count": c}
                        for w, c in zip(which[at:at + n], times[at:at + n])],
             "fight": row(fight), "vs": row(vs) or None}
        at += n
        if source[i] is not None:
            p["fight"]["source"] = sources[source[i]]
        p["fight"] = p["fight"] or None
        m["players"][account or character or "?"] = p
    if len(b.bits) - b.at >= 6:
        raise ValueError("too long")
    return m


def pack(value):
    """The same text as SBR.Pack() in the add-on's Util.lua, as bytes."""
    if isinstance(value, bool):
        return b"B" if value else b"F"
    if isinstance(value, (int, float)):
        return b"N%s;" % str(value).encode()
    if isinstance(value, str):
        data = value.encode()
        return b"S%d:%s" % (len(data), data)
    items = enumerate(value, 1) if isinstance(value, list) else value.items()
    return b"T" + b"".join(pack(k) + pack(v) for k, v in items if v is not None) + b"E"


_lower = lambda s: "".join(c.lower() if c.isascii() else c for c in s)


class Pending:
    """Parts waiting for the rest of their match. Only signed parts get here."""

    def __init__(self):
        self.lock, self.matches = threading.Lock(), {}

    def add(self, key, part, data):
        """-> (the whole text or None, parts still missing). key is (account, match, parts)."""
        now = time.time()
        with self.lock:
            for k in [k for k, (at, _) in self.matches.items() if now - at > KEEP_SECONDS]:
                del self.matches[k]
            while key not in self.matches and len(self.matches) >= MAX_PENDING:
                del self.matches[min(self.matches, key=lambda k: self.matches[k][0])]
            got = self.matches.get(key, (0, {}))[1]
            got[part] = data
            self.matches[key] = (now, got)
            missing = [i for i in range(1, key[2] + 1) if i not in got]
            return (None if missing else "".join(got[i] for i in range(1, key[2] + 1))), missing

    def done(self, key):
        with self.lock:
            self.matches.pop(key, None)


def bg_full_router(secret_for, save, allowed, storage_errors=()):
    from fastapi import APIRouter, Query
    from fastapi.responses import HTMLResponse, RedirectResponse

    router, pending = APIRouter(), Pending()
    no_store = {"Cache-Control": "no-store"}

    def done(status):
        return RedirectResponse(f"/?status={status}#records", status_code=303, headers=no_store)

    @router.get("/api/bg/submit/full")
    def bg_submit_full(a: str = Query(..., max_length=64), m: int = Query(..., ge=0), p: int = Query(..., ge=1, le=MAX_PARTS),
                       n: int = Query(..., ge=1, le=MAX_PARTS), d: str = Query(..., max_length=MAX_DATA),
                       code: str = Query(..., max_length=64)):
        if not allowed(a):
            return done("throttled")
        try:
            secret = secret_for(a)
        except storage_errors:
            return done("offline")
        if not secret:
            return done("nosession")
        expected = hmac.new(secret.encode(), f"BG2|{a}|{m}|{p}|{n}|{d}".encode(), hashlib.sha256).hexdigest()
        if not hmac.compare_digest(expected.encode(), code.encode()):
            return done("badsig")
        if p > n or not re.fullmatch(r"[\w-]*", d, re.ASCII):
            return done("malformed")
        key = (a, m, n)
        text, missing = pending.add(key, p, d)
        if text is None:
            return HTMLResponse(PAGE.replace("$GOT", str(n - len(missing))).replace("$ALL", str(n))
                                .replace("$NEXT", " and ".join(map(str, missing))), headers=no_store)
        try:
            match = decode(text)
            if _lower(match["account"]) != _lower(a) or match["endedAt"] != m or not re.fullmatch(r"\d+-\d+", match["id"], re.ASCII):
                raise ValueError("not this match")
            packed = pack(match)
        except (ValueError, IndexError, TypeError):
            pending.done(key)
            return done("malformed")
        try:
            status = save(a, packed)
        except storage_errors:
            return done("offline")          # the parts are kept: opening any link again retries
        pending.done(key)
        return done(status)

    return router


PAGE = """<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Part $GOT of $ALL</title><style>:root{color-scheme:dark}body{margin:0;min-height:100vh;display:grid;place-items:center;background:#120821;color:#E3D3F2;font:20px/1.5 system-ui,sans-serif}
main{margin:16px;padding:28px 36px;border:2px solid #FF9CCB99;border-radius:24px;background:linear-gradient(#3A2358,#17122F);text-align:center}h1{margin:0 0 8px;color:#FFD9EC}p{margin:0}</style></head>
<body><main><h1>$GOT of $ALL parts are here</h1><p>Go back to ESO and press Upload again for part $NEXT.</p></main></body></html>"""
