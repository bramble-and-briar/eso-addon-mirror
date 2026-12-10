-- Trail: what the add-on had in flight as a trader's screen hid, and where it stood when the game last went down.
--
-- The question its lines answer: when the game dies (James: 14 records since 2026-12-04 end as the trader's screen
-- closes; 20:22, "they just happened at a random time"), was anything of the add-on's under way, and what? Only the
-- game's own writes reach the disk (a loading screen, the save at the SCENE_HIDDEN of a menu such as the trader's,
-- tradinghouse_gamepad.lua:553), so a line or a number set before such a write is what the next UI load can read.
--
--   trader: the screen hides (for hud): the Market inside, input, strip and layer given back; the game's lock
--           undone; awaited: a search for 2.1 s; a search queued: no; flows: scan, history reader; a history ask
--           out: yes; due at its next opening: a Buy List round (1 of the list's 1 there), a scan to take up from
--           page 3
--       once each time the trader's screen begins to hide, after the add-on's own going down (in place of the
--       Market's "the screen is down" line there). It reaches the disk in the game's save at that screen's
--       SCENE_HIDDEN. "the Market not up" where it was not; the lock "held" (the game's own, while it awaits),
--       "undone" (by an add-on), "given up" (the game's time-out), "none" (nothing awaited). What the next opening
--       of this trader is due to do (the Buy List's round, a stopped scan's take-up) is kept in the trail too, so
--       that a crash after this save, at the next opening, is read with it: no save of the add-on's own can be had
--       (RequestAddOnSavedVariablesPrioritySave makes no write on the console: ErrorCatcher's record, 58 writes in
--       play of which 13 came within 10 s of a request, about what chance gives at one request a minute)
--   start: the UI load before ended after: the game opened a trader, the trader's scene shown, the Buy List's round
--          begun, the Market up inside it, an item's search sent, the item's page came, the question up, the
--          purchase confirmed (oldest first; the last 1532 s into that load, game clock 11734 s); jobs under way
--          then: 2; the last call inside the add-on's frame: "flow frame"; its longest frame after that step: 35 ms;
--          due at the next opening of the trader closed last: a Buy List round (1 of the list's 1 there), no scan
--          to take up
--       once a UI load, as the add-on loads, read off the saved trail; nothing where none was kept. The steps of a
--       trader's opening are marked one by one (the game's open, its scene shown, the arrival's Market, the round, an
--       item's search handed to the game and sent, its page come and read, the listing found on it, the question,
--       the purchase set pending, confirmed and answered, the scan's search and its first page), since a game that
--       dies in the first seconds of a trader leaves only what a save took before it
--
-- The trail: the account's saved `trail`, numbers written in place: slots 1 to 8 the last eight steps (STEPS'
-- numbers) round, `at` the slot written last, `ms` the game clock at it (GetGameTimeMilliseconds: it counts from the
-- game's start, not the UI load's), `from` the game clock as that UI load began, `jobs` how many jobs were under way then
-- (Work.Count), `frame` the add-on's longest frame since it (heard from Meter's frame door) and `job` the
-- label of the last call inside the add-on's frame (the caller's own text, kept by reference); at a trader's
-- close, `list`, `here` and `resume` (Due below). A step makes no table and no text.
--
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Signal = GM.Signal
local Events = GM.Events
local Loop = GM.Loop
local Flow = GM.Flow
local Work = GM.Work
local Scenes = GM.Scenes
local Saved = GM.Saved
local TradingHouse = GM.TradingHouse
local GuildHistory = GM.GuildHistory
local BuyList = GM.BuyList
local Scan = GM.Scan
local Shell = GM.Shell
local Meter = GM.Meter

local Trail = {}

local SLOTS = 8
local TRADER_SCENE = "gamepad_trading_house"   -- (the game's trader scene: features/trader's TraderHost.SCENE)
-- (A step's number is what the saved trail holds: new steps go at the end, so a trail saved by an earlier build
-- reads as it was meant.)
local STEPS = { "the UI loaded", "arrived", "the trader's scene shown", "the trader's screen hiding", "the trader's screen hidden",
  "the trader left", "a search sent", "a page came", "a search failed", "the game's answer to the purchase",
  "a purchase given up", "a scan began", "a scan ended", "the Market down", "a history request made",
  "a history request let go", "a history answer", "the game began a save", "the UI goes", "the game opened a trader",
  "the Market up inside it", "the Buy List's round begun", "an item's search sent", "the item's page came", "the question up",
  "the purchase confirmed", "the scan's first page asked", "the trader busy, the search held back", "the item's page read",
  "the listing found on it", "the purchase set pending", "an item's search handed to the game",
  "the scan's search handed to the game" }
local FLOWS = { "scan", "scan trader", "arrival", "buy", "buyListRound", "findDeals", "readSearch", "lookup", "handoff",
  "history reader" }

local trail = nil               -- root.trail, from its reading out at the load on
local watched, asked = false, false

local function Mark(step)
  if trail then
    trail.at = trail.at % SLOTS + 1
    trail[trail.at], trail.ms, trail.jobs, trail.frame = step, Clock.Ms(), Work.Count(), 0
  end
end

local function Frame(ms)
  if trail and ms > trail.frame then
    trail.frame = ms
  end
end

local function Call(label)
  if trail then
    trail.job = label
  end
end

Saved.Part("trail", function()
  return true
end, function(_, root)
  local kept = root.trail
  if type(kept) ~= "table" or type(kept.at) ~= "number" or type(kept.ms) ~= "number" then
    kept = { at = 0, ms = 0, jobs = 0, frame = 0, job = "" }
    for i = 1, SLOTS do
      kept[i] = 0
    end
    root.trail = kept
  end
end)

-- What a trader's next opening was due to do, as the trail kept it at that trader's close: the Buy List's round
-- (`here` of the list's `list` stand at that trader) and a stopped scan to take up (`resume`, its page; 0: none).
local function Due(list, here, resume)
  local round = here > 0 and Text.Format("a Buy List round (%s of the list's %s there)", Text.Whole(here), Text.Whole(list))
    or list > 0 and Text.Format("no Buy List round (the list's %s stand elsewhere)", Text.Whole(list))
    or "no Buy List round (the list is empty)"
  return round .. (resume > 0 and Text.Format(", a scan to take up from page %s", Text.Whole(resume)) or ", no scan to take up")
end

-- The kept trail in one line, oldest step first; then it is emptied in place for this UI load.
local function ReadOut()
  local root = Saved.Root()
  trail = root and root.trail or nil
  if not trail or trail.at == 0 then
    if trail then
      trail.from = Clock.Ms()
    end
    Mark(1)
    return
  end
  local steps = ""
  for k = 1, SLOTS do
    local name = STEPS[trail[(trail.at + k - 1) % SLOTS + 1]]
    if name then
      steps = steps .. (steps == "" and "" or ", ") .. name
    end
  end
  local into = type(trail.from) == "number" and Text.Format("%.0f s into that load, ", (trail.ms - trail.from) / 1000) or ""
  local due = type(trail.list) == "number" and "; due at the next opening of the trader closed last: "
    .. Due(trail.list, trail.here, trail.resume) or ""
  Log.Add("start", "the UI load before ended after: %s (oldest first; the last %sgame clock %.0f s); jobs under way "
    .. "then: %s; the last call inside the add-on's frame: \"%s\"; its longest frame after that step: %.0f ms%s", steps,
    into, trail.ms / 1000, Text.Count(trail.jobs), tostring(trail.job), trail.frame, due)
  for i = 1, SLOTS do
    trail[i] = 0
  end
  trail.at, trail.from, trail.list, trail.here, trail.resume = 0, Clock.Ms(), nil, nil, nil
  Mark(1)
end

-- The line as the trader's screen hides: what of the add-on's and the game's is still in flight.
local function Hiding()
  local down = Shell.Down()
  local what, seconds, lock, queued = TradingHouse.Awaits()
  local flows = ""
  for i = 1, #FLOWS do
    if Flow.Running(FLOWS[i]) then
      flows = flows .. (flows == "" and "" or ", ") .. FLOWS[i]
    end
  end
  -- (What its next opening is due to do, kept in the trail in place: this save may be the last before a crash.)
  local guildId, here, place = TradingHouse.Open(), 0, nil
  place = guildId and BuyList.AtTrader(guildId, 1)
  while place do
    here, place = here + 1, BuyList.AtTrader(guildId, place + 1)
  end
  local list, resume = BuyList.Count(), guildId and Scan.Resumes(guildId) or 0
  if trail then
    trail.list, trail.here, trail.resume = list, here, resume
  end
  local next = Scenes.Next()
  Log.Add("trader", "the screen hides%s: %s; the game's lock %s; awaited: %s; a search queued: %s; flows: %s; a "
    .. "history ask out: %s; due at its next opening: %s", next and " (for " .. next .. ")" or "", down
    and "the Market inside, " .. down or "the Market not up", lock or "none", what and Text.Format("%s for %.1f s", what,
    seconds) or "nothing", queued and "yes" or "no", flows == "" and "none" or flows, asked and "yes" or "no",
    Due(list, here, resume))
end

local function OnScene(state)
  if state == "shown" then
    Mark(3)
  elseif state == "hiding" then
    Mark(4)
    Hiding()
  elseif state == "hidden" then
    Mark(5)
  end
end

local function On(name, step)
  Signal.On(name, function()
    Mark(step)
  end)
end

Meter.Hear(Frame, Call)
Signal.On(Loop.LOADED, ReadOut)
On(Loop.ARRIVED, 2)
On(Loop.GOES, 19)
-- (The scene's watch is placed as the game opens the first trader, its scene made by then: its "shown" is heard
-- ahead of the add-on's own "trader opened", which waits a frame for it.)
Signal.On("trader opening", function()
  Mark(20)
  if not watched then
    watched = Scenes.Watch(TRADER_SCENE, "the trader's screen, for the trail", OnScene, true) ~= nil
  end
end)
On("trader left", 6)
-- A request by its kind: the item's search the Buy List's round or a purchase sends, the scan's first page.
Signal.On("search asked", function(_, kind, page)
  Mark(kind == TradingHouse.ITEM and 23 or (kind == TradingHouse.STORE and page == 0) and 27 or 7)
end)
Signal.On("page came", function()
  Mark(select(2, TradingHouse.Search()) == TradingHouse.ITEM and 24 or 8)
end)
Signal.On("search handed", function(kind)
  Mark(kind == TradingHouse.ITEM and 32 or 33)
end)
On("search read", 29)
On("search failed", 9)
On("purchase pending", 31)
On("purchase sent", 26)
On("purchase answered", 10)
On("purchase given up", 11)
On("scan began", 12)
On("scan ended", 13)
On("screen hiding", 14)
Signal.On(GuildHistory.REQUEST, function(made)
  asked = made
  Mark(made and 15 or 16)
end)
Signal.On(GuildHistory.CHANGED, function(_, answered)
  if answered then
    asked = false
    Mark(17)
  end
end)
Events.On(EVENT_SAVE_DATA_START, "save data start, for the trail", function()
  Mark(18)
end)
-- The features' own signals, declared by files that load after this one: heard from the first load on.
local heard = false
Signal.On(Loop.LOADED, function()
  if not heard then
    heard = true
    On("arrival up", 21)
    On("buy list round", 22)
    On("buy question up", 25)
    On("trader busy", 28)
    On("listing found", 30)
  end
end)

GM.Trail = Trail
