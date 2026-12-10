-- HistoryReader: the standing reader of his guilds' sales history. It asks the game for more, one request at a time,
-- for as long as any of his guilds lacks the last 28 days; the answers' events are read by History's reading job.
--
--   HistoryReader.Fetch() -> words   the settings page's Read Now and /gm read: a guild set aside for now (not one
--                  the game sends nothing for) is asked again, the reader begins where it had ended, and the words
--                  say what it does now (waits on the game for a guild's answer, asks for one, has nothing to ask)
--                  and HistoryReader.Status()
--   HistoryReader.Status([guildId])   the words of how far his guilds' history is: with a guild, that guild's (Your
--                  Guilds' words beside its row); without, all of them ("Guild sales: 1 of 5 guilds whole, 3 being
--                  read (<guild> day 12 of 28), 1 cannot be read now"), which the bar shows while sales are read
--                  (History.Say). Nothing for a guild not his, or where he is in none
--   HistoryReader.COMPLETE, HELD_DAYS, NOTHING_NEW, REFUSED, SILENT   why a guild's turn ended, the words of its line
--
-- The reader, a flow ("history reader"), from "settled" on, for the session:
--   choose     after each answer the next guild that lacks, so that his guilds take turns at the one ask out
--              the game's queue lets through every few minutes: of those with a guild store, not
--              whole and not set aside, the ones holding some sales before those holding none, then the fewest days
--              held (the days read: what the add-on has read and saved of the last 28 days, HistoryHeld, which a
--              UI load and a restart of the game keep), ties the one asked longest ago. Each guild has one request, made
--              at its first ask for the last 28 days up to the present and kept, as the game's own screen keeps one
--              a guild; each ask of it names what the guild lacks now (Want): where what is held does not reach the
--              present, the window from the present down (no ids); else the gap below the newest stretch held,
--              between the ids of its two ends. So what the add-on holds is never asked for again, and an empty
--              answer means that gap gave nothing
--   asked      the request is asked for more (RequestMoreGuildHistoryEvents, queued where a cooldown runs): sent at
--              once, or held in the game's queue until the cooldown for add-ons ends
--   answered   the request's flags say no ask is out (looked at on the guild's update and once a second)
--   reading    the reading job takes the events in; then the guild is asked again, until its turn ends:
--                HELD_DAYS    whole: the game holds 28 days of it without a gap
--                COMPLETE     whole: the game says the window down to 28 days back is all held (READY, or the
--                             request complete); it stays whole while the game holds it up to date that far down
--                NOTHING_NEW  set aside: two asks in a row brought nothing new (never called whole)
--                REFUSED      set aside: the game refused the request, or the guild is his no more
--   wait       an ask is never taken back before it has had its turn: 10 minutes (LET_GO_MS, five cooldowns for
--              add-ons) since it was sent, or, never sent, since it was asked. Then it is taken back
--              (GuildHistory.Withdraw) and the guild set aside, SILENT, "the game sends no sales history", for this UI
--              load: asked again at the next, last in the order; from its third load running, once a day.
--              A guild set aside NOTHING_NEW or REFUSED is asked again ASIDE_MS later. A whole guild's new sales
--              come by themselves (the game pushes them) and are read; it is asked again only once the game no
--              longer holds it whole.
--              With no guild lacking, the reader ends; it begins again on Read Now, at a UI load, when a guild's
--              history changes and it lacks, and when a guild set aside for now is due. With the pool at Room's
--              limit (85 MB) it halts at once, at its next choice or poll, its requests let go, and looks again a
--              minute later.
-- One ask is out at a time. Each request is a thing the flow took, its undo (Release) letting it go with its ask
-- taken back (GuildHistory.Withdraw): given back as its guild is whole or set aside, as he leaves the guild once its
-- ask is over, when the ask has had its turn unanswered (the wait above); and every one at once however the flow
-- ends: a cancel at any step, no guild lacking, the 85 MB halt. A loading screen (Loop.GOES then Loop.ARRIVED) ends
-- nothing: the requests are kept through it, as the game's own screen keeps its own (it destroys none), the ask out
-- keeps its place in the game's queue, and nothing new is asked until the arrival. A UI reload or a logout lets
-- nothing go either: the ask out is taken up at the next load (TakeUp), as main's reader did (console.log:51969).
--
-- In the log, "capture:" lines: each answer as it is read (how many events the game's answer brought, the events
-- read and the sales kept and his own of them, his purchases, the days now held, the days asked, the seconds waited
-- and how many of them queued, the pool), but none for an answer that brought nothing; a guild whole or set aside,
-- and why, but none for a guild set aside again that brought nothing; and at "settled" after a UI load, each guild's
-- days and where the reader takes up. Nothing per event or per frame, and nothing while it waits.
--
--
-- What is saved in the world: historySilent[guild id] = { UI loads running the game sent the guild no history, the
-- day (days since 1970) it was last } for such a guild, none for the others; historyAsk = { request id, guild id,
-- game clock in ms, seconds since 1970, 1 where its window reaches 28 days back } for the request last asked,
-- cleared as it is let go (so it outlives a UI load with the request kept, or where the game would not let it go):
-- after a UI load in the same run of the game (the game clock, which a restart of the game begins again, has moved
-- on with the calendar)
-- such a request is taken up again where the game still holds it as an add-on's (GuildHistory.Mine) or its ask is
-- still out.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Signal = GM.Signal
local Flow = GM.Flow
local Loop = GM.Loop
local Events = GM.Events
local Memory = GM.Memory
local GuildHistory = GM.GuildHistory
local Saved = GM.Saved
local History = GM.History
local Room = GM.Room
local HistoryHeld = GM.HistoryHeld
local Grow, Days, Whole, Want, HoldWindow = HistoryHeld.Grow, HistoryHeld.Days, HistoryHeld.Whole, HistoryHeld.Want,
  HistoryHeld.HoldWindow

local HistoryReader = {}

HistoryReader.COMPLETE = "the game holds the last 28 days of it"
HistoryReader.HELD_DAYS = "28 days held"
HistoryReader.NOTHING_NEW = "no more from the game for now: two asks in a row brought nothing new"
HistoryReader.REFUSED = "the game refused its request"
HistoryReader.SILENT = "the game sends no sales history"

local DAYS = 28
local KEPT_S = DAYS * 86400
local POLL_MS = 1000         -- how often an ask's flags are looked at while it is out (a call, no garbage)
local READ_POLL_MS, READ_MOST_MS = 500, 30000   -- an answer's reading is looked at each half second, 30 s at most
local EMPTY_MOST = 2         -- asks in a row with nothing new before a guild is set aside (above)
local ASIDE_MS = 30 * 60000  -- how long a guild set aside waits before it is asked again
local LET_GO_MS = 10 * 60000 -- an ask out this long (five cooldowns for add-ons of about 2 min) has had its turn
local SILENT_LOADS = 3       -- a guild set aside SILENT on this many UI loads running is asked once a day
local CLOCKS_SLACK_S = 60    -- how far the game clock and the calendar may part before a saved ask is another run's
local READER = "history reader"
local HALT_MS = 60000         -- with the pool at the limit the reader halts, and looks again this much later
local halted = false          -- a look again is set: one timer, and nothing begun meanwhile
local RESUME_MB = 5           -- halted, the reader begins again with the pool this far under the limit
local away = false            -- between Loop.GOES and the next arrival: nothing is begun

local world = nil
local settled = false
local guilds = {}                       -- scratch: the guild list

-- The ask: the add-on's one request and what the reader knows of it (the top comment).
local ask = { request = nil, guild = nil, askedMs = 0, askedS = 0, sentMs = nil, held = 0, answeredMs = 0, read = 0,
  kept = 0, own = 0, bought = 0, floor = false, top = false, gap = 0, newest = 0, oldest = 0 }
-- Each guild's one request, kept while the guild is read (requests[id]), and the flow's undo for it (handles[id]).
local requests, handles = {}, {}
-- The ask out, saved (historyAsk, the file's top comment): one table for the session, filled in place at each ask.
local savedAsk = {}
-- Whether the game let the last request go (gone). Those it would not, and a request from before a UI load that may
-- be another run's (the clocks parted) with an ask out at its id (orphans[k]): never asked nor let go again (as
-- LibHistoire tries a destroy once, GuildHistoryServerRequest.lua:122-135), only waited out while its ask is out,
-- until orphanUntilMs[k], so that no second ask is out beside it; then forgotten. As many as his guilds at most.
local gone, orphans, orphanUntilMs = true, {}, {}
-- Per guild, this session: why its last turn ended (why[id]: History.COMPLETE ... REFUSED), when it was set aside
-- (asideMs[id]), and its asks in a row that brought nothing (empty[id]). The guild whose turn it is: turn.
local why, asideMs, empty = {}, {}, {}
-- Per guild, this session: the answers read in its turn (answered[id]: a turn runs from its first ask until it is
-- whole or set aside, its asks taking turns with the other guilds'), whether its turn is a quiet one (quiet[id]: a
-- guild set aside asked again, its lines written only once an answer brings something), and when it was last asked
-- (lastAskMs[id]: guilds equal in days held are asked in turn).
local answered, quiet, lastAskMs = {}, {}, {}
-- Per guild, this UI load: the game has answered it (heard[id]): such a guild's ask waits three times as long before
-- it is taken back, since a guild that answers and waits is behind other asks in the game's queue, not silent.
local heard = {}
-- Saved in the world, historySilent[guild id] = { UI loads running it was set aside SILENT, the day (days since
-- 1970) it was last }: such a guild is asked last, and once a day from its SILENT_LOADS-th load running.
local silent = {}
local turn = nil
local run = {}                          -- the reader's context (the flow's; the reader keeps its own state)

local Status, Later, Release, Resume

Saved.Part("history reader", function(w)
  local a, quiet = w.historyAsk, w.historySilent
  if quiet ~= nil and type(quiet) ~= "table" then
    return false
  end
  for id, q in pairs(quiet or {}) do
    if type(id) ~= "number" or type(q) ~= "table" or type(q[1]) ~= "number" or type(q[2]) ~= "number" then
      return false
    end
  end
  return a == nil or type(a) == "table" and type(a[1]) == "number" and type(a[2]) == "number"
    and type(a[3]) == "number" and type(a[4]) == "number" and (a[5] == nil or type(a[5]) == "number")
end, function(w)
  world = w
  w.historySilent = w.historySilent or {}
  silent = w.historySilent
  savedAsk = w.historyAsk or savedAsk
end)

-- The reader: the guilds' days, the window each ask names, the ask, and the flow (the file's top comment).

local function Mine(guildId)
  for k = 1, GuildHistory.Guilds(guilds) do
    if guilds[k] == guildId then
      return true
    end
  end
  return false
end

-- Set aside for now: the game gave nothing new twice, or refused the request; asked again ASIDE_MS later.
local function Aside(guildId)
  local w = why[guildId]
  return w == HistoryReader.SILENT or (w == HistoryReader.NOTHING_NEW or w == HistoryReader.REFUSED) and Clock.Ms() < asideMs[guildId] + ASIDE_MS
end

local function Lacks(guildId)
  return Mine(guildId) and GuildHistory.HasStore(guildId) and not Whole(guildId) and not Aside(guildId)
end

-- The guild to ask next: of his guilds that lack history (with a guild store, not whole, not set aside), those
-- holding some sales before those holding none (a guild holding none may be one whose asks the game leaves
-- unanswered: it must not stand before one that answers; one the game sent no history on an earlier load stands
-- after both), then the fewest days held first, ties in the game's
-- order; nil with none. Also returns how many of his guilds are whole and how many there are.
local function Next()
  local n, wholes, best, bestRank = GuildHistory.Guilds(guilds), 0, nil, nil
  for k = 1, n do
    local guildId = guilds[k]
    if Whole(guildId) then
      wholes = wholes + 1
    elseif GuildHistory.HasStore(guildId) and not Aside(guildId) then
      local rank = Days(guildId) + (GuildHistory.Count(guildId) == 0 and DAYS + 1 or 0)
        + (silent[guildId] and 2 * (DAYS + 1) or 0)
      if not best or rank < bestRank or rank == bestRank and (lastAskMs[guildId] or 0) < (lastAskMs[best] or 0) then
        best, bestRank = guildId, rank
      end
    end
  end
  return best, wholes, n
end

local function Name(guildId)
  return GuildHistory.Name(guildId) or ""
end

-- The guild's name as an owner: "Dawnstar Dealers'", "Sons Of Mer's".
local function Whose(guildId)
  local name = Name(guildId)
  return name .. (name:sub(-1) == "s" and "'" or "'s")
end

-- Per guild, this session: its gaps are asked by time, each on a request of the gap's own (byTime[id], LibHistoire's
-- way, a request a window, GuildHistoryCacheCategory.lua:242-282), where the game answered an ask by two sales' ids
-- otherwise than its own screen's use shows (guildhistory_shared.lua:276-280): refused it, said held a gap whose ends
-- the client does not hold, or brought nothing twice. One line says which. windowOf[id]: the gap (its id) the guild's
-- request is made for; nil, the 28 days.
local byTime, windowOf = {}, {}
local function ByTime(guildId, what)
  byTime[guildId] = true
  Log.Add("capture", "history: %s: the game %s; its gaps are asked by time, a request each (its request: %s)",
    Name(guildId), what, GuildHistory.Said(ask.request))
end

-- How long ago, in words: "just now" in the first second, else "5m ago".
local function Ago(ms)
  local span = Text.Span((Clock.Ms() - ms) / 1000)
  return span == "now" and "just now" or span .. " ago"
end

local function Save()
  local a = savedAsk
  a[1], a[2], a[3], a[4], a[5] = ask.request, ask.guild, ask.askedMs, ask.askedS, ask.floor and 1 or 0
  world.historyAsk = a
end

-- The guild's one request (the file's top comment), the undo the flow holds for it: it is let go, its ask taken back
-- where one is out. True where the game let it go.
function Release(guildId)
  local request = requests[guildId]
  requests[guildId], handles[guildId], windowOf[guildId] = nil, nil, nil
  if not request then
    return true
  end
  gone = GuildHistory.Withdraw(request)
  if not gone then
    local n = #orphans + 1
    orphans[n], orphanUntilMs[n] = request, Clock.Ms() + LET_GO_MS
  end
  if ask.request == request then
    ask.request, ask.guild = nil, nil
    if world and gone then
      world.historyAsk = nil
    end
  end
  return gone
end

-- The guild's request is let go now, by the flow's undo for it.
local function LetGo(guildId)
  local flow = Flow.Running(READER)
  if flow and handles[guildId] then
    Flow.Give(flow, handles[guildId])
  else
    Release(guildId)
  end
end

local function Day(time)
  return math.floor((Clock.Seconds() - time) / 86400)
end

-- Asks the held request for more: "sent" or "queued" where an ask is out; else nil and whether the game holds what
-- was asked already (true) or refused (false).
local function More(newestId, oldestId)
  local state = GuildHistory.More(ask.request, newestId, oldestId)
  if state ~= GuildHistory.ASKED then
    return nil, state == GuildHistory.READY
  end
  ask.askedMs, ask.askedS, ask.sentMs, ask.held = Clock.Ms(), Clock.Seconds(), nil, GuildHistory.Count(ask.guild)
  Save()
  return GuildHistory.Waiting(ask.request) == GuildHistory.PENDING and "sent" or "queued"
end

-- Whether the client holds the gap asked by ids without a hole: its two ends in one of the game's ranges (each a
-- stretch it holds with none missing); the oldest end open, that range reaching past the window's oldest time, or
-- the request complete after an answer (the game's word that nothing older is in the window: no range can reach
-- past a guild's oldest sale).
local function Proven(guildId, answered)
  for k = 1, ask.newestId and GuildHistory.RangeCount(guildId) or 0 do
    local _, oldestTime, newestId, oldestId = GuildHistory.Span(guildId, k)
    if oldestId <= ask.newestId and ask.newestId <= newestId then
      return ask.oldestId and oldestId <= ask.oldestId or not ask.oldestId and (answered or oldestTime <= ask.oldest)
    end
  end
  return false
end

-- After an ask is over (answered, or held already): what the game said is held joins the days read, and what it
-- holds is taken in; then why the guild's turn ends, or nil where it is asked again. A window held asks the next.
-- The game's word (READY, or the request complete) joins only the window asked, and, asked by ids, only where the
-- client holds both ends in one range (Proven), as the game's own screen asks only with ids it holds
-- (guildhistory_shared.lua:250-280):
-- one line says so where no answer's line does.
local function Outcome(guildId, brought, ready, complete)
  silent[guildId] = nil                             -- (the game answers it)
  if not Mine(guildId) then
    return HistoryReader.REFUSED
  end
  local said = (ready or complete) and not History.Pending(guildId)   -- (all the game holds is read)
    and (ask.top or ask.byTime or Proven(guildId, complete and not ready))
  ask.said = said
  if said then                                      -- (an ask with no ids is the whole window)
    HoldWindow(guildId, ask.top, ask.floor or ask.top, ask.gap)
    if brought == 0 and (ready or ask.read == 0) then
      Log.Add("capture", "history: %s: the game says days %s to %s back are held; day %.0f of 28 held", Name(guildId),
        Day(ask.newest), Day(ask.oldest), math.floor(Days(guildId)))
    end
  end
  Grow(guildId)
  if Whole(guildId) then
    return said and (ask.floor or complete) and HistoryReader.COMPLETE or HistoryReader.HELD_DAYS
  end
  empty[guildId] = (brought > 0 or ready or complete) and 0 or (empty[guildId] or 0) + 1
  if empty[guildId] < EMPTY_MOST then
    return nil
  end
  empty[guildId] = 0
  if ask.newestId and not byTime[guildId] then
    ByTime(guildId, "brought nothing twice to an ask by two sales' ids")
    return nil
  end
  HistoryHeld.Skip(guildId, ask.gap)                -- (that gap held for the session: the next one below is asked)
  return select(3, Want(guildId)) == nil and HistoryReader.NOTHING_NEW or nil
end

-- The guild's turn ends, whole or set aside: one line where an answer was read or the guild is set aside, but none
-- for a guild the game holds whole already, nor for one set aside again that brought nothing.
local function EndTurn(guildId, w)
  why[guildId], empty[guildId] = w, nil
  local whole = w == HistoryReader.COMPLETE or w == HistoryReader.HELD_DAYS
  if not whole then
    asideMs[guildId] = Clock.Ms()
  end
  if whole and (answered[guildId] or 0) > 0 then
    Log.Add("capture", "history: %s is whole: %s; %s answer(s) read", Name(guildId), w, answered[guildId])
  elseif not whole and not quiet[guildId] then
    Log.Add("capture", "history: %s is set aside: %s; day %.0f of 28 held, %s answer(s) read; asked again in %.0f min",
      Name(guildId), w, math.floor(Days(guildId)), answered[guildId] or 0, ASIDE_MS / 60000)
  end
  turn = nil
  LetGo(guildId)
end

-- The ask has had its turn and brought no answer: it is taken back and the guild set aside for this UI load, asked
-- again at the next, last in the order; from its SILENT_LOADS-th load running, once a day. One line.
local function Silent(out)
  local guildId, today = ask.guild, math.floor(Clock.Seconds() / 86400)
  local said = GuildHistory.Said(ask.request)
  local q = silent[guildId] or { 0, today }
  q[1], q[2], silent[guildId] = q[1] + 1, today, q
  local waited = (Clock.Ms() - (out == GuildHistory.PENDING and ask.sentMs or ask.askedMs)) / 60000
  LetGo(guildId)
  Log.Add("capture", "history: %s is set aside: %s: its ask brought no answer %.0f min after it was %s (its request: "
    .. "%s; taken back: %s); asked again %s", Name(guildId), HistoryReader.SILENT, waited, out == GuildHistory.PENDING
    and "sent" or "queued", said, gone and "yes" or "no", q[1] >= SILENT_LOADS and "once a day (set aside on " .. q[1]
    .. " UI loads running)" or "at the next UI load, last in the order")
  why[guildId], empty[guildId], turn = HistoryReader.SILENT, nil, nil
end

Status = function(guildId)
  if guildId then
    if not Mine(guildId) then
      return nil
    end
    local days, w = Text.Whole(math.floor(Days(guildId))), why[guildId]
    if not GuildHistory.HasStore(guildId) then
      return "Sales history: none to read: the guild has no guild store (it needs more members)."
    elseif Whole(guildId) then
      return "Sales history: whole, the last 28 days."
    elseif w == HistoryReader.SILENT then
      return "Sales history: day " .. days .. " of 28 held; the game sends no sales history for this guild; asked again "
        .. (silent[guildId] and silent[guildId][1] >= SILENT_LOADS and "tomorrow." or "at the next UI load.")
    elseif Aside(guildId) then
      return "Sales history: day " .. days .. " of 28 held; " .. (w == HistoryReader.REFUSED and "the game refused to send more"
        or "no more from the game for now") .. ", asked again in "
        .. Text.Span((asideMs[guildId] + ASIDE_MS - Clock.Ms()) / 1000) .. "."
    elseif ask.guild == guildId and ask.request and GuildHistory.Waiting(ask.request) then
      return "Sales history: day " .. days .. " of 28 held; asked the game "
        .. Ago(ask.askedMs) .. ", waiting for its answer."
    end
    return "Sales history: day " .. days .. " of 28 held; its turn comes after the guild being asked."
  end
  -- All of them: how many are whole, how many being read, how many cannot be read now (no guild store, or set aside).
  local n, wholes, cannot = GuildHistory.Guilds(guilds), 0, 0
  for k = 1, n do
    local guildId = guilds[k]
    if Whole(guildId) then
      wholes = wholes + 1
    elseif not GuildHistory.HasStore(guildId) or Aside(guildId) then
      cannot = cannot + 1
    end
  end
  if n == 0 then
    return nil
  elseif wholes == n then
    return "Guild sales: all " .. Text.Whole(n) .. " guilds whole"
  end
  local reading = n - wholes - cannot
  local at = reading > 0 and (turn and Lacks(turn) and turn or Next())
  return "Guild sales: " .. Text.Whole(wholes) .. " of " .. Text.Whole(n) .. " guilds whole"
    .. (reading > 0 and ", " .. Text.Whole(reading) .. " being read" .. (at and " (" .. Name(at) .. " day "
      .. Text.Whole(math.floor(Days(at))) .. " of 28)" or "") or "")
    .. (cannot > 0 and ", " .. Text.Whole(cannot) .. " cannot be read now" or "")
end
HistoryReader.Status = Status

-- The flow's answers, made once: the flow reads an answer and never changes it (work/Flow.lua, Await and Settle), so
-- a wait polled once a second all session makes no table.
local POLL, READ_POLL = Flow.Wait(POLL_MS, GuildHistory.CHANGED), Flow.Wait(READ_POLL_MS)
local AWAY = Flow.Wait(POLL_MS, Loop.ARRIVED)      -- (a loading screen: nothing is asked until the arrival)
local TO_CHOOSE, TO_WAIT, TO_READING = Flow.To("history: choose"), Flow.To("history: wait"), Flow.To("history: reading")
local DONE = Flow.End("done")

local Begin

-- The reader ends once no guild lacks; where a guild is set aside for now, it begins again as the first is due.
local pending = false
local function Again()
  pending = false
  Begin()
end
function Later()
  local due = nil
  for guildId, w in pairs(why) do
    if (w == HistoryReader.NOTHING_NEW or w == HistoryReader.REFUSED) and (not due or asideMs[guildId] < due) then
      due = asideMs[guildId]
    end
  end
  if due and not pending then
    pending = true
    Events.Later("history asked again", math.max(1, due + ASIDE_MS - Clock.Ms() + 1), Again)
  end
end

-- Before a guild is chosen: each request held has its undo with the flow (one taken up after a UI load gets it
-- here), and a guild he is in no more has its request let go.
-- Whether a request the game would not let go has its ask out still, within its time; one that has not is forgotten.
local function Outstanding()
  for k = #orphans, 1, -1 do
    if GuildHistory.Waiting(orphans[k]) and Clock.Ms() < orphanUntilMs[k] then
      return true
    end
    if world.historyAsk and world.historyAsk[1] == orphans[k] then
      world.historyAsk = nil
    end
    table.remove(orphans, k)
    table.remove(orphanUntilMs, k)
  end
  return false
end

local function Tend(flow)
  for guildId in pairs(requests) do
    if not handles[guildId] then
      handles[guildId] = Flow.Took(flow, Release, guildId)
    end
  end
  for guildId in pairs(requests) do
    if not Mine(guildId) and not GuildHistory.Waiting(requests[guildId]) then
      LetGo(guildId)               -- (one with its ask out is waited out first: never let go with its ask out)
    end
  end
end

-- The guild's one request, made at its first ask with the window of the last 28 days up to the present (or, asked
-- by time, the gap's window), its undo held by the flow; nil where the game gave none.
local function Request(flow, guildId, newestTime, oldestTime)
  if not requests[guildId] then
    requests[guildId] = GuildHistory.Ask(guildId, newestTime, oldestTime)
    if requests[guildId] then
      handles[guildId] = Flow.Took(flow, Release, guildId)
    end
  end
  return requests[guildId]
end

-- The guild's ask of what it lacks now (Want), on its one request; or, its gaps asked by time (ByTime), the gap on a
-- request made for the gap's window, the request before it let go (its ask answered: none is out).
local function AskOf(flow, guildId)
  turn, lastAskMs[guildId] = guildId, Clock.Ms()
  local newestId, oldestId, newest, oldest, floor, top, gap = Want(guildId)
  if not newest then
    EndTurn(guildId, HistoryReader.NOTHING_NEW)     -- (every gap left held for the session)
    return TO_CHOOSE
  end
  local window = byTime[guildId] and not top and gap or nil
  if requests[guildId] and windowOf[guildId] ~= window then
    LetGo(guildId)
  end
  if not Request(flow, guildId, window and newest, window and oldest or Clock.Seconds() - KEPT_S) then
    EndTurn(guildId, HistoryReader.REFUSED)
    return TO_CHOOSE
  end
  windowOf[guildId] = window
  newestId, oldestId = not window and newestId or nil, not window and oldestId or nil
  ask.request, ask.guild, ask.floor, ask.top, ask.gap = requests[guildId], guildId, floor, top, gap
  ask.newest, ask.oldest, ask.newestId, ask.oldestId, ask.byTime = newest, oldest, newestId, oldestId, window ~= nil
  local sent, ready = More(newestId, oldestId)
  if sent then
    return TO_WAIT
  end
  local w = not ready and HistoryReader.REFUSED or Outcome(guildId, 0, true, false)
  if newestId and (w == nil or w == HistoryReader.REFUSED) and not ask.said then
    ByTime(guildId, ready and "says held a gap whose ends it does not hold" or "refused an ask by two sales' ids")
    return TO_CHOOSE               -- (the same gap asked again at once, by time)
  elseif not w and select(7, Want(guildId)) == gap then
    HistoryHeld.Skip(guildId, gap)                 -- (all held, and yet named again: held for the session)
  end
  if w then
    EndTurn(guildId, w)
  end
  return TO_CHOOSE
end

-- The guild whose turn it is keeps it until its turn ends; then the next. Each guild has one request, made at its
-- first ask with the window of the last 28 days up to the present and kept, the flow holding its undo; each ask names
-- what the guild lacks now (Want). A guild he is in no more has its request let go here.
Flow.Step("history: choose", function(flow, c, signal)
  Tend(flow)                       -- (first: a request taken up at a load has its undo before any end below)
  if away then
    return AWAY                    -- (a loading screen: the requests are kept through it, as the game keeps its own)
  elseif not Room.For(0) then
    if not halted then
      halted = true
      Events.Later("history halted", HALT_MS, Resume)
    end
    return DONE                    -- (the pool near 85 MB: James, "we should just pretty much halt everything")
  end
  if ask.request and GuildHistory.Waiting(ask.request) then
    return TO_WAIT                 -- (taken up after a UI load, its ask still out)
  elseif Outstanding() then
    return POLL                    -- (a request the game would not let go has its ask out: no second beside it)
  elseif History.Reading() then
    return READ_POLL               -- (what the game holds is read before anything more is asked)
  end
  for k = 1, GuildHistory.Guilds(guilds) do
    Grow(guilds[k])                -- (what the game holds of each guild, all read, joins the days read)
  end
  local guildId = Next()
  if not guildId then
    turn = nil
    Later()
    return DONE
  end
  if History.Pending(guildId) then
    return READ_POLL               -- (its reading waits for room: nothing is asked of it until it is read)
  end
  if why[guildId] ~= nil or not answered[guildId] then          -- (its turn begins: its gaps are asked anew)
    answered[guildId], quiet[guildId] = 0, why[guildId] ~= nil
    why[guildId], empty[guildId] = nil, 0
    HistoryHeld.Skip(guildId, nil)
  end
  return AskOf(flow, guildId)
end)

-- Waits for the ask's answer: its own request's flags, looked at on the guild's update and once a second.
Flow.Step("history: wait", function(_, c, signal, guildId)
  if signal == GuildHistory.CHANGED and guildId ~= ask.guild then
    return POLL
  end
  local pool = Room.Pool()
  if not ask.request or pool and pool >= Room.LIMIT_MB then
    return TO_CHOOSE               -- (its request let go, or the pool at the limit)
  end
  local out = GuildHistory.Waiting(ask.request)
  if out then
    if out == GuildHistory.PENDING and not ask.sentMs then
      ask.sentMs = Clock.Ms()
    end
    if Clock.Ms() - (out == GuildHistory.PENDING and ask.sentMs or ask.askedMs) < (heard[ask.guild] and 3 or 1) * LET_GO_MS then
      return POLL
    end
    Silent(out)
    return TO_CHOOSE
  end
  answered[ask.guild], heard[ask.guild] = (answered[ask.guild] or 0) + 1, true
  ask.answeredMs, ask.read, ask.kept, ask.own, ask.bought = Clock.Ms(), 0, 0, 0, 0
  return TO_READING
end)

-- The answer's events are read by the reading job; once it is over, the answer's line, and the next ask.
Flow.Step("history: reading", function(_, _, signal)
  if signal == nil or (History.Reading() and Clock.Ms() - ask.answeredMs < READ_MOST_MS) then
    return READ_POLL
  end
  local guildId = ask.guild
  local mine = Mine(guildId)
  local brought = mine and GuildHistory.Count(guildId) - ask.held or 0
  local w = Outcome(guildId, brought, false, mine and GuildHistory.Complete(ask.request))
  quiet[guildId] = quiet[guildId] and brought == 0
  if brought > 0 or ask.read > 0 then                -- (an answer that brought nothing writes no line)
    local pool = Memory.Pool()
    Log.Add("capture", "history: %s: answer %s: +%s from the game, %s read, %s kept (%s his own), %s his purchase(s); "
      .. "day %.0f of 28 held; asked days %s to %s back; waited %.0f s (%.0f s queued); pool %s MB", Name(guildId),
      answered[guildId], brought, ask.read, ask.kept, ask.own, ask.bought, math.floor(mine and Days(guildId) or 0),
      Day(ask.newest), Day(ask.oldest), (ask.answeredMs - ask.askedMs) / 1000,
      ((ask.sentMs or ask.answeredMs) - ask.askedMs) / 1000, pool and string.format("%.1f", pool) or "?")
  end
  if w then
    EndTurn(guildId, w)
  end
  return TO_CHOOSE
end)

Flow.Define(READER, { "history: choose", "history: wait", "history: reading" })

-- Halted, the reader begins again only once the pool is under 80 MB (Room's limit less RESUME_MB, where the reading
-- job reads again), looked at once a minute: a pool hovering about 85 MB halts it once, not at every crossing.
function Resume()
  local pool = Room.Pool()
  if pool and pool >= Room.LIMIT_MB - RESUME_MB then
    Events.Later("history halted", HALT_MS, Resume)
    return
  end
  halted = false
  Begin()
end

Begin = function()
  if not settled or away or halted or not world or Flow.Running(READER) then
    return false
  end
  local flow = Flow.Start(READER, run)
  return flow ~= nil and not flow.ended
end

function HistoryReader.Fetch()
  for guildId, w in pairs(why) do
    if w == HistoryReader.NOTHING_NEW or w == HistoryReader.REFUSED then
      why[guildId], answered[guildId] = nil, nil
    end
  end
  Begin()
  local doing
  if not settled or not world then
    doing = "the reader has not begun (the game is still loading)"
  elseif not Flow.Running(READER) then
    doing = "nothing to ask the game"
  elseif ask.request and GuildHistory.Waiting(ask.request) then
    doing = string.format("the reader waits on the game for %s sales, asked %s (its request: %s); nothing more "
      .. "is asked while it waits", Whose(ask.guild), Ago(ask.askedMs),
      GuildHistory.Said(ask.request))
  elseif turn then
    doing = "the reader asks the game for " .. Whose(turn) .. " sales"
  else
    doing = "nothing to ask the game"
  end
  return doing .. "; " .. (Status() or "he is in no guild")
end

-- At "settled" after the load: the ask saved before it is taken up where the game still holds it in this run of the
-- game; one line of each guild's days and where the reader takes up (none where he is in no guild and nothing was
-- asked).
local function TakeUp()
  local a, said = world.historyAsk, "nothing was asked before the load"
  if a then
    local sameRun = Clock.Ms() >= a[3]
      and math.abs((Clock.Seconds() - a[4]) - (Clock.Ms() - a[3]) / 1000) <= CLOCKS_SLACK_S
    if sameRun and (GuildHistory.Mine(a[1]) or GuildHistory.Waiting(a[1])) then   -- (an ask out is ours: never doubled)
      ask.request, ask.guild, ask.askedMs, ask.askedS, ask.sentMs = a[1], a[2], a[3], a[4], nil
      ask.floor, ask.top, turn, requests[a[2]] = a[5] == 1, false, a[2], a[1]
      ask.newest, ask.oldest, answered[a[2]], quiet[a[2]] = Clock.Seconds(), Clock.Seconds() - KEPT_S, 0, false
      ask.held = Mine(a[2]) and GuildHistory.Count(a[2]) or 0
      said = string.format("takes up %s request from before the load (its request: %s; asked %.0f s ago)",
        Whose(a[2]), GuildHistory.Said(a[1]), (Clock.Ms() - a[3]) / 1000)
    elseif GuildHistory.Waiting(a[1]) then             -- (the clocks parted: an ask out at its id, ours or not)
      local n = #orphans + 1
      world.historyAsk, orphans[n], orphanUntilMs[n] = nil, a[1], Clock.Ms() + LET_GO_MS
      said = string.format("%s request from before the load may be another run's (the game clock and the calendar "
        .. "parted) but an ask is out at its id (its request: %s): nothing is asked beside it until it ends",
        Whose(a[2]), GuildHistory.Said(a[1]))
    else
      world.historyAsk = nil
      said = string.format("%s request from before the load is gone (%s; its request: %s); its guild is asked anew",
        Whose(a[2]), sameRun and "the game holds it no more" or "the game has restarted since", GuildHistory.Said(a[1]))
    end
  end
  if GuildHistory.Guilds(guilds) > 0 then          -- (a guild he is in no more: what is saved of it goes)
    for guildId in pairs(silent) do
      if not Mine(guildId) then
        silent[guildId] = nil
      end
    end
    HistoryHeld.Keep(Mine)
  end
  local today = math.floor(Clock.Seconds() / 86400)
  for guildId, q in pairs(silent) do
    if q[1] >= SILENT_LOADS and q[2] >= today then
      why[guildId] = HistoryReader.SILENT               -- (asked once a day: today's ask was made)
    end
  end
  local days = {}
  for k = 1, GuildHistory.Guilds(guilds) do
    local guildId = guilds[k]
    days[k] = not GuildHistory.HasStore(guildId) and Name(guildId) .. " no guild store"
      or string.format("%s %.0f%s", Name(guildId), math.floor(Days(guildId)), silent[guildId] and string.format(
      " (no history sent on %s load(s) running%s)", silent[guildId][1], why[guildId] == HistoryReader.SILENT
      and ", asked tomorrow" or "") or "")
  end
  if days[1] or a then
    Log.Add("capture", "history: the UI loaded: days held of 28: %s; %s", table.concat(days, ", "), said)
  end
end

-- The answer's figures: what the reading job read of the asked guild.
Signal.On(History.READ, function(guildId, events, kept, own, bought)
  if ask.guild and guildId == ask.guild then
    ask.read, ask.kept, ask.own, ask.bought = ask.read + events, ask.kept + kept, ask.own + own, ask.bought + bought
  end
end)

Signal.On(Loop.SETTLED, function()
  settled = true
  if not Saved.World() then
    return
  end
  TakeUp()
  Begin()
end)

-- A loading screen: nothing is begun, nor asked by the reader running, until the arrival; then it begins where it
-- was not running.
Signal.On(Loop.GOES, function()
  away = true
end)

Signal.On(Loop.ARRIVED, function(first)
  away = false
  if not first and settled and Saved.World() then
    Begin()
  end
end)

-- A guild's history changed while the reader is not running, and the guild lacks history: the reader begins.
Signal.On(GuildHistory.CHANGED, function(guildId)
  if settled and not Flow.Running(READER) and Lacks(guildId) then
    Begin()
  end
end)

History.Say(function()
  return Status()
end)

GM.HistoryReader = HistoryReader
