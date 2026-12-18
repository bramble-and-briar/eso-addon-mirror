-- Hitches: whose frame a long one was. Away from a trader's screen and the add-on's own the add-on's work is light or
-- none (work/Work, LIGHT; with "Work in the background" off the scheduler measures no frame at all), so a long frame
-- there is another's: the game's own work, its write of every add-on's saved data, another add-on's code, or a call
-- of this add-on's outside the scheduler (a tooltip's lines, a listener). Each such frame names which.
--
-- The question its lines answer: with the add-on's work light or off, are there still long frames while he plays or
-- reads a menu of the game's, and whose are they? (James, 2026-12-17: "there are still randomly some heavy frames ...
-- put in some probes for measuring frame times".)
--
--   work W03: a frame of 212 ms at a menu (scene gamepad_inventory_root, there 14.2 s): the game's own work: add-on
--        code took 3 ms of it by the game's count, Guild Market's own 1 ms (the most in "a tooltip cleared", 1 ms);
--        the game began a write of the saved data in it
--   work W03: frames of 50 ms or more since he arrived, away from a trader's screen and the add-on's: 9 (the
--        game's own work 6, 4 of them with a write of the saved data; another add-on's code 2; Guild Market's code
--        1), 9 of them written above; at a trader's screen or the add-on's: 31
--
-- A frame's length is the time from one frame's update to the next (Meter's door of the frame, so it is read with
-- the work away too). The add-on's own share of it is the time of every door entered between the two, the
-- scheduler's frame included; every add-on's together is the game's own count for the frame before
-- (GetTotalUserAddOnCPUTimeUsedLastFrameMS; "not given" where this game has none). Whose it was: Guild Market's
-- code where its doors took half the frame or more, another add-on's where the rest of the add-on time did, else the
-- game's own work. A frame at a trader's screen or the add-on's is counted only: there the work has the frame, and
-- work W02 says what it did. The SETTLE_MS after an arrival are every add-on's at once and a frame across a loading
-- screen is the game's: neither is counted. The first LINES_MOST of a UI load each have a line, loading screens
-- and all; later ones are counted, and one line sums what was counted since the arrival as he leaves the world for
-- a loading screen. It runs only where the support log is on (base/Log.On), from the add-on's load event.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Work = GM.Work
local Loop = GM.Loop
local Events = GM.Events
local Scenes = GM.Scenes
local Meter = GM.Meter

local Hitches = {}

local HITCH_MS = 50         -- three frames at 60 a second: the scheduler's own word for a hitch (work/Work)
local LINES_MOST = 40
local FRAME = "frame"       -- the door of the frame's update (Meter's)
local WHERE = { [Work.WORLD] = "in the world", [Work.MENU] = "at a menu", [Work.COMBAT] = "in combat",
  [Work.MAP] = "on the map" }
local GAME, OTHER, OWN = "the game's own work", "another add-on's code", "Guild Market's code"
local UsedLast = rawget(_G, "GetTotalUserAddOnCPUTimeUsedLastFrameMS")

local lastAt = nil                          -- the frame's update before this one began then; nil: none to measure from
local countFrom = nil                       -- frames that began before this are the arrival's; nil: none is counted
local own, top, topMs = 0, FRAME, 0         -- since that update: the add-on's doors' ms, and the longest door
local doing, since = Work.WORLD, 0          -- what he does, and since when
local savedAt = nil                         -- the game began a write of the saved data then
local lines = 0                             -- lines written in this UI load
-- Since the arrival: the lines written, the long frames while trading, and the game's own with a write in them.
local written, trading, saved = 0, 0, 0
local count = { [GAME] = 0, [OTHER] = 0, [OWN] = 0 }

local function Judge(took, began, now)
  if doing == Work.TRADING then
    trading = trading + 1
    return
  end
  local all = UsedLast and UsedLast() or nil
  local whose = own * 2 >= took and OWN or (all and (all - own) * 2 >= took) and OTHER or GAME
  local wrote = savedAt ~= nil and savedAt >= began and savedAt <= now
  count[whose] = count[whose] + 1
  saved = saved + ((wrote and whose == GAME) and 1 or 0)
  if lines >= LINES_MOST then
    return
  end
  lines, written = lines + 1, written + 1
  Log.Add("work W03", "a frame of %.0f ms %s (scene %s, there %.1f s): %s: add-on code took %s ms of it by the game's "
    .. "count, Guild Market's own %.0f ms (the most in \"%s\", %.0f ms); %s", took, WHERE[doing], tostring(Scenes.Current()),
    (began - since) / 1000, whose, all and string.format("%.0f", all) or "not given", own, top, topMs,
    wrote and "the game began a write of the saved data in it" or "no write of the saved data began in it")
end

-- Each outermost door of the add-on as it returns (Meter.Doors): its label, its ms and when it was entered. The
-- frame's own door closes the frame before it.
local function Door(label, ms, at)
  if label == FRAME then
    if lastAt and countFrom and lastAt >= countFrom and at - lastAt >= HITCH_MS then
      Judge(at - lastAt, lastAt, at)
    end
    lastAt, own, top, topMs = at, 0, FRAME, 0
  end
  own = own + ms
  if ms > topMs then
    top, topMs = label, ms
  end
end

local function Goes()
  local away = count[GAME] + count[OTHER] + count[OWN]
  if away + trading > 0 then
    Log.Add("work W03", "frames of %.0f ms or more since he arrived, away from a trader's screen and the add-on's: "
      .. "%.0f (%s %.0f, %.0f of them with a write of the saved data; %s %.0f; %s %.0f), %.0f of them written above; "
      .. "at a trader's screen or the add-on's: %.0f", HITCH_MS, away, GAME, count[GAME], saved, OTHER, count[OTHER], OWN,
      count[OWN], written, trading)
  end
  lastAt, countFrom, written, trading, saved = nil, nil, 0, 0, 0   -- (the next frame's length is a loading screen's)
  count[GAME], count[OTHER], count[OWN] = 0, 0, 0
end

Signal.On(Loop.LOADED, function()
  if not Log.On() then
    return
  end
  Meter.Doors(Door)
  since = Clock.Ms()
  Events.On(EVENT_SAVE_DATA_START, "save data start, for the hitches", function()
    savedAt = Clock.Ms()
  end)
  Signal.On(Work.DOING, function(what)
    doing, since = what, Clock.Ms()
  end)
  Signal.On(Loop.ARRIVED, function()
    lastAt, countFrom = nil, Clock.Ms() + Loop.SETTLE_MS
  end)
  Signal.On(Loop.GOES, Goes)
end)

GM.Hitches = Hitches
