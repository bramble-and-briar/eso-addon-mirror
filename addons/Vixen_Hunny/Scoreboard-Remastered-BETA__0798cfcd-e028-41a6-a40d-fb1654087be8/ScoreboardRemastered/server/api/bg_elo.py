"""Battleground ELO for the Ranked API server (app.py wires it in).

The add-on (Data/Website.lua) opens GET /submit?account=..&payload=BG1|..&code=<hmac>.
app.py checks the signature, then BgStore keeps the raw upload in Elasticsearch and the
ladder is worked out from all of them.

How the rating works
  * Everyone starts at 1500. K is 40 for the first 10 matches, then 24 (as in Arena).
  * You're compared with the average rating of each opposing team. With three teams it's
    the average of the two pairings, so second place lands in between.
  * Your score within your own team moves the change by up to 20%: the top scorer wins a
    little more and loses a little less. A win is always at least +1, a loss at least -1.
    Leaving early counts as a loss.
  * The same match from several players is ONE match. Uploads that disagree are settled by
    majority; an even split isn't rated.
  * Uploading rates YOU. Someone else's upload rates you only if you have uploaded before
    and players from two different teams sent the same result. So one person can't invent
    losses for others, and hiding a loss only works until both teams report it.
  * Ratings are replayed from all matches in order, so late uploads land correctly.
"""
import json
import re
import threading
import time
from collections import Counter

from elasticsearch import ApiError, ConflictError, TransportError
from elasticsearch.helpers import ScanError, scan

START, FLOOR, PLACEMENT = 1500, 100, 5
TIERS = ((1900, "Grandmaster"), (1750, "Diamond"), (1600, "Platinum"), (1450, "Gold"), (1300, "Silver"), (0, "Bronze"))
SAME_MATCH_SECONDS = 600  # clients' clocks differ a little
SAME_ROSTER = 0.7         # people join and leave
MAX_AGE, MAX_AHEAD = 30 * 86400, 600

_INT = re.compile(r"[0-9]{1,12}\Z")


def _ints(parts):
    if not all(_INT.match(p) for p in parts):
        raise ValueError("not a number")
    return [int(p) for p in parts]


def norm(account):
    """Names as the add-on writes them: no @, ASCII letters in lower case (Lua leaves the rest)."""
    return "".join(c.lower() if c.isascii() else c for c in account.strip().removeprefix("@"))


def parse(payload):
    """BG1 payload -> dict. Raises ValueError on anything odd."""
    if len(payload) > 4000:
        raise ValueError("too long")
    fields = payload.split("|")
    if len(fields) != 9 or fields[0] != "BG1":
        raise ValueError("not a battleground")
    bg, game_type, size, seconds, ended = _ints(fields[2:7])
    t = _ints(fields[7].split("~"))
    if len(t) not in (4, 6):
        raise ValueError("teams")
    teams = dict(zip(t[::2], t[1::2]))
    p = fields[8].split("~")
    if len(p) % 4 or not 8 <= len(p) <= 4 * 40:
        raise ValueError("players")
    players = {}
    for i in range(0, len(p), 4):
        team, score, left = _ints(p[i + 1:i + 4])
        if not p[i] or len(p[i]) > 64 or p[i] in players or left > 1:
            raise ValueError("player")
        players[p[i]] = {"team": team, "score": score, "left": bool(left)}
    if len(teams) != len(t) // 2 or {x["team"] for x in players.values()} != set(teams):
        raise ValueError("teams")
    me = norm(fields[1])
    if me not in players:
        raise ValueError("the uploader isn't in the match")
    return {"by": me, "bg": bg, "gameType": game_type, "size": size, "seconds": seconds,
            "ended": ended, "teams": teams, "players": players}


# ------------------------------------------------------------------ rating

def k_factor(games):
    return 40 if games < 10 else 24


def expected(a, b):
    return 1 / (1 + 10 ** ((b - a) / 400))


def tier(rating, games):
    if games < PLACEMENT:
        return "Placement"
    return next(name for least, name in TIERS if rating >= least)


def outcome(teams):
    """((team, place), ...) with 0 for first; equal scores share a place."""
    scores = sorted(set(teams.values()), reverse=True)
    return tuple(sorted((team, scores.index(score)) for team, score in teams.items()))


def same_match(a, b):
    if a["bg"] != b["bg"] or abs(a["ended"] - b["ended"]) > SAME_MATCH_SECONDS or set(a["teams"]) != set(b["teams"]):
        return False
    x = {(n, p["team"]) for n, p in a["players"].items()}
    y = {(n, p["team"]) for n, p in b["players"].items()}
    return len(x & y) / min(len(x), len(y)) >= SAME_ROSTER


def group(uploads):
    """Uploads -> matches, each a list of uploads of that match, in order of time."""
    matches = []
    for u in sorted(uploads, key=lambda u: (u["ended"], u["by"])):
        for m in reversed(matches):
            if u["ended"] - m[0]["ended"] > SAME_MATCH_SECONDS:
                matches.append([u])
                break
            if same_match(m[0], u) and all(x["by"] != u["by"] for x in m):
                m.append(u)
                break
        else:
            matches.append([u])
    return matches


def _change(name, players, places, ratings, average, games):
    """(rating change, 1 won .. 0 lost) for one player."""
    p = players[name]
    team, others = p["team"], [t for t in places if t != p["team"]]
    if p["left"]:
        actual = 0.0
    else:
        actual = sum(1.0 if places[team] < places[t] else 0.5 if places[team] == places[t] else 0.0
                     for t in others) / len(others)
    # half your own rating, half your team's: you neither carry alone nor hide in a team
    strength = (ratings(name) + average[team]) / 2
    change = k_factor(games) * (actual - sum(expected(strength, average[t]) for t in others) / len(others))
    mates = [q["score"] for n, q in players.items() if q["team"] == team and n != name]
    if mates and not p["left"]:
        standing = (sum(s < p["score"] for s in mates) - sum(s > p["score"] for s in mates)) / len(mates)
        change *= 1 + 0.2 * standing * (1 if change >= 0 else -1)  # standing: -1 last .. +1 first
    change = round(change)
    if actual == 1:
        change = max(1, change)
    elif actual == 0:
        change = min(-1, change)
    return change, actual


def rate(uploads):
    """All uploads -> the ladder, best first. The same uploads always give the same ladder."""
    matches = group(uploads)
    joined = {}  # account -> its first upload
    for m in matches:
        for u in m:
            joined.setdefault(u["by"], u["ended"])
    table = {}

    def ratings(name):
        return table[name]["rating"] if name in table else START

    for number, m in enumerate(matches, 1):
        votes = Counter(outcome(u["teams"]) for u in m).most_common()
        if len(votes) > 1 and votes[0][1] == votes[1][1]:
            continue  # evenly disputed
        agreeing = [u for u in m if outcome(u["teams"]) == votes[0][0]]
        places = dict(votes[0][0])
        base = agreeing[0]
        players = base["players"]
        uploaders = {u["by"] for u in agreeing}
        confirmed = len({u["players"][u["by"]]["team"] for u in agreeing}) > 1
        average = {}
        for team in places:
            members = [ratings(n) for n, p in players.items() if p["team"] == team]
            average[team] = sum(members) / len(members)
        # everyone's change from the ratings before the match, then apply them all
        changes = {}
        for name in players:
            if name in uploaders or (confirmed and joined.get(name, base["ended"]) < base["ended"]):
                changes[name] = _change(name, players, places, ratings, average,
                                        table[name]["games"] if name in table else 0)
        for name, (change, actual) in changes.items():
            row = table.setdefault(name, {"account": "@" + name, "rating": START, "peak": START, "games": 0,
                                          "wins": 0, "losses": 0, "ties": 0, "history": []})
            row["rating"] = max(FLOOR, row["rating"] + change)
            row["peak"] = max(row["peak"], row["rating"])
            row["games"] += 1
            result = "won" if actual == 1 else "lost" if actual == 0 else "tie"
            row[{"won": "wins", "lost": "losses", "tie": "ties"}[result]] += 1
            row["history"].append({"match": number, "bg": base["bg"], "ended": base["ended"], "result": result,
                                   "change": change, "rating": row["rating"], "confirmed": confirmed})
    ladder = sorted(table.values(), key=lambda r: (r["games"] < PLACEMENT, -r["rating"], r["account"]))
    for i, row in enumerate(ladder, 1):
        row["tier"] = tier(row["rating"], row["games"])
        row["rank"] = i if row["games"] >= PLACEMENT else None
    return ladder


# ------------------------------------------------------------------ storage

ES_DOWN = (ApiError, TransportError, ScanError)
MAPPING = {
    "dynamic": "strict",
    "properties": {
        "account":  {"type": "keyword"},   # as registered, with its capitals
        "ended":    {"type": "long"},
        "received": {"type": "long"},
        "data":     {"type": "keyword", "index": False, "doc_values": False},  # parse()'s result, JSON text
    },
}


class BgStore:
    """Keeps the raw uploads. The ladder is worked out from them, then cached."""

    def __init__(self, es, index, cache_seconds=30):
        self.es, self.index, self.cache_seconds = es, index, cache_seconds
        self.lock = threading.Lock()
        self.ready, self.cache, self.cached_at, self.version = False, None, 0, 0

    def _ensure(self):
        if not self.ready:
            self.es.options(ignore_status=400).indices.create(index=self.index, mappings=MAPPING)  # 400 = exists
            self.ready = True

    def submit(self, account, payload, now=None):
        """The signature has been checked. Returns one of the site's status words."""
        now = now or time.time()
        try:
            match = parse(payload)
        except ValueError:
            return "malformed"
        if match["by"] != norm(account) or not now - MAX_AGE <= match["ended"] <= now + MAX_AHEAD:
            return "malformed"
        try:
            self._ensure()
            self.es.index(index=self.index, id=f"{account}:{match['ended']}", op_type="create", refresh="wait_for",
                          document={"account": account, "ended": match["ended"], "received": int(now),
                                    "data": json.dumps(match, ensure_ascii=False)})
        except ConflictError:
            return "duplicate"
        except ES_DOWN:
            return "offline"
        self.version += 1
        self.cache = None
        return "recorded"

    def ladder(self):
        """Raises ES_DOWN errors. Another server process's uploads show up within cache_seconds."""
        with self.lock:
            if self.cache is None or time.time() - self.cached_at > self.cache_seconds:
                version = self.version
                self._ensure()
                uploads, shown = [], {}
                for hit in scan(self.es, index=self.index, size=1000):
                    u = json.loads(hit["_source"]["data"])
                    u["teams"] = {int(k): v for k, v in u["teams"].items()}  # JSON made the numbers text
                    uploads.append(u)
                    shown[u["by"]] = hit["_source"]["account"]
                ladder = rate(uploads)
                for row in ladder:  # everyone rated has uploaded, so their capitals are known
                    row["account"] = shown[norm(row["account"])]
                if version != self.version:
                    return ladder  # an upload came in meanwhile: don't keep this one
                self.cache, self.cached_at = ladder, time.time()
                return ladder
            return self.cache

    def player(self, account):
        name = norm(account)
        return next((r for r in self.ladder() if norm(r["account"]) == name), None)


# ------------------------------------------------------------------ web

def bg_router(store):
    from fastapi import APIRouter, HTTPException
    from fastapi.responses import HTMLResponse

    router = APIRouter()

    def read(get):
        try:
            return get()
        except ES_DOWN:
            raise HTTPException(503, "ladder offline")

    @router.get("/api/bg/ladder")
    def bg_ladder(limit: int = 100):
        rows = read(store.ladder)[:max(1, min(limit, 500))]
        return {"players": [{k: v for k, v in r.items() if k != "history"} for r in rows]}

    @router.get("/api/bg/elo")
    def bg_elo(account: str):
        row = read(lambda: store.player(account))
        if not row:
            raise HTTPException(404, "No ranked battlegrounds for that account yet.")
        return {**row, "history": row["history"][-50:][::-1]}

    @router.get("/bg", response_class=HTMLResponse)
    def bg_page():
        return PAGE

    return router


PAGE = r"""<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Battleground ladder</title><style>
:root{color-scheme:dark}*{box-sizing:border-box}
body{margin:0;min-height:100vh;color:#E3D3F2;background:radial-gradient(1100px 600px at 85% -10%,#4b2560,transparent 60%),#120821;font:17px/1.4 "Roboto Condensed","Arial Narrow",system-ui,sans-serif}
main{max-width:880px;margin:0 auto;padding:24px 16px;display:grid;gap:18px}
section{min-width:0;border:2px solid #FF9CCB99;border-radius:24px;padding:20px 24px;background:linear-gradient(#3A2358,#17122F);overflow-x:auto}
h1,h2{margin:0 0 12px;color:#FFD9EC}h1 b,a{color:#FF9CCB}
#st{margin:0;padding:10px 20px;border-radius:99px;background:#ffe39a22;color:#FFE39A}form{display:flex;gap:8px;flex-wrap:wrap;margin-bottom:14px}input,button{font:inherit;color:#FFD9EC;border:0;border-radius:99px;padding:7px 18px;background:#ff9ccb33}
input{flex:1;min-width:180px}button{cursor:pointer;background:#ff9ccb66}:focus-visible{outline:2px solid #FFE39A}
table{width:100%;border-collapse:collapse}th{text-align:left;color:#FF9CCB;font-weight:500}td,th{padding:7px 8px}tbody tr:nth-child(odd){background:#b9a2ff14}
td.n,th.n{text-align:right;font-variant-numeric:tabular-nums}.big{font-size:44px;font-weight:700;color:#FFE39A;line-height:1}.up{color:#A8F0C0}.down{color:#FF9DA8}.dim{color:#B7A4CE}
</style></head><body><main><h1>Battleground <b>ladder</b></h1><p id="st" role="status" hidden></p>
<section><h2>Look someone up</h2><form id="f"><input id="q" aria-label="ESO account" placeholder="@account" required><button>Find</button></form><div id="who" aria-live="polite"></div></section>
<section><h2>Standings</h2><div id="top"></div><p class="dim">Players get a rank after 5 matches.</p></section><a href="/">Back to the site</a></main>
<script>
const $=i=>document.getElementById(i);
const el=(t,c,...k)=>{const e=document.createElement(t);if(c)e.className=c;e.append(...k.map(x=>x instanceof Node?x:String(x)));return e};
const table=(heads,rows)=>el("table","",el("thead","",el("tr","",...heads.map(([x,c])=>el("th",c,x)))),el("tbody","",...rows));
const ST={recorded:"Battleground saved. Return to ESO!",duplicate:"That battleground is already saved.",throttled:"Too many attempts. Try again in a few minutes.",nosession:"The website doesn't know that account. Create it or log in first.",badsig:"That key doesn't match. Log in and copy your key into the add-on again.",malformed:"That battleground can't be ranked. Matches older than 30 days don't count.",offline:"Storage is offline, so it wasn't saved. Try again shortly."};
const st=new URLSearchParams(location.search).get("status");if(Object.hasOwn(ST,st||"")){$("st").textContent=ST[st];$("st").hidden=false;history.replaceState(null,"",location.pathname+location.hash)}
async function find(a){const w=$("who");try{const r=await fetch("/api/bg/elo?account="+encodeURIComponent(a));
  if(!r.ok){w.replaceChildren(el("p","dim",r.status===404?"Nobody by that name on the ladder yet.":"That didn't work. Try again shortly."));return}
  const p=await r.json();w.replaceChildren(el("h2","",p.account),el("div","big",p.rating),el("p","",`${p.tier} • ${p.wins} won, ${p.losses} lost, ${p.ties} tied • best ${p.peak}`),
    table([["When"],["Result"],["Change","n"],["Rating","n"]],p.history.map(h=>el("tr","",el("td","",new Date(h.ended*1000).toLocaleString()),el("td","",{won:"Victory!",lost:"Defeat",tie:"Draw"}[h.result]),el("td","n "+(h.change<0?"down":"up"),(h.change>0?"+":"")+h.change),el("td","n",h.rating)))));
  }catch{w.replaceChildren(el("p","dim","The ladder is offline."))}}
$("f").onsubmit=e=>{e.preventDefault();const h="#"+encodeURIComponent($("q").value.trim());if(location.hash===h)go();else location.hash=h};
const go=()=>{let a="";try{a=decodeURIComponent(location.hash.slice(1))}catch{}if(a){$("q").value=a;find(a)}};addEventListener("hashchange",go);go();
fetch("/api/bg/ladder").then(r=>r.json()).then(d=>$("top").replaceChildren(d.players.length?table([["#"],["Player"],["Tier"],["W-L-T","n"],["Rating","n"]],d.players.map(p=>{const a=el("a","",p.account);a.href="#"+encodeURIComponent(p.account);
  return el("tr","",el("td","",p.rank??"-"),el("td","",a),el("td","",p.tier),el("td","n",`${p.wins}-${p.losses}-${p.ties}`),el("td","n",p.rating))})):el("p","dim","Nobody yet. Be the first!"))).catch(()=>$("top").replaceChildren(el("p","dim","The ladder is offline.")));
</script></body></html>"""
