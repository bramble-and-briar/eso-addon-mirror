-- Loop: the add-on's life as the game tells it, as signals, and the frame that runs the scheduler and the flows.
--
--   Loop.LOADED     "add-on loaded": once, when the game says this add-on's saved data is in memory (its own
--                   EVENT_ADD_ON_LOADED). Every add-on's files have run by then
--   Loop.ARRIVED    "arrived" (first): each entry into the world; first is true for the first of this UI load
--   Loop.Settled(name, fn)   fn() once, SETTLE_MS after the first arrival, when the crowd of every add-on's work
--                   on arrival has passed; nothing heavy starts before it. What the add-on must begin by itself
--                   whatever he does (reading the guilds' history, housekeeping) begins here. Where the add-on is
--                   set to work only while he is at it (game/Parts, background off), these too wait for his
--                   first need, and begin then ahead of the starts of Loop.Needed
--   Loop.Needed(name, fn)    fn() once, at his first need of the add-on in this UI load, once settled: what only
--                   his trading needs (the walks that ready the Market's and the Scans' figures) waits for it, so a
--                   UI load in which he only plays costs none of it (James: "Sometimes you reload the UI while
--                   you're actually playing the game and not shopping, and you wouldn't want such a heavy thing to
--                   be happening at that time at all")
--   Loop.Need()     tells that need: called where he turns to trading (a trader opens, the add-on's screen opens)
--                   The starts of both kinds are spread: one a frame, the frame's own first call, in the order
--                   they were handed in, each guarded under "settled: <name>" or "needed: <name>" so that the
--                   memory meter names each. No frame carries them all (in one frame ten took 298 ms, console.log
--                   58748). A start begins whatever rests: it is each start's own work, a job, that rests for
--                   want of room. A start that took SLOW_MS or more is named in one "work:" line
--   Loop.GOES       "ui goes": the world is left (a loading screen, a UI reload, a logout); the game writes the
--                   saved data next. The game gives the same event for each, so a zone change says it too, and
--                   "arrived" follows it when the UI stays. Guard.Tally is called after its listeners
--   Loop.SETTLE_MS  20,000: the first 20 to 30 seconds after arrival belong to every add-on at once
--   Loop.FilesLoaded()  called by Main.lua, the last file: checks every flow's steps (Flow.Check, guarded: a
--                   broken flow is logged and the rest of the add-on starts)
--   Loop.Loaded()   true from the add-on's load event on
--
-- From the load event on, each frame runs Flow.Frame under its own guard and then Work.Frame, which guards each
-- job's step itself, under the job's name: so a throw in one leaves the other running, and the memory meter, which
-- hears the calls made directly inside a door, names each job that ran in the frame (a throw in the scheduler's
-- own code is caught by the frame's door, after the flows have run).
--
-- Layers start by hearing "add-on loaded" in the order their files load; a layer
-- that hears it and emits a signal of its own (Vars' "saved ready") has that signal heard before any later
-- layer hears "add-on loaded", so the lower layers are ready by the time the higher ones start.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Guard = GM.Guard
local Signal = GM.Signal
local Work = GM.Work
local Flow = GM.Flow
local Parts = GM.Parts
-- The game's count of the add-on time every add-on has used in the frame so far (work/Work, OTHERS); nil where this
-- game has none, and the work then takes its whole share.
local UsedNow = rawget(_G, "GetTotalUserAddOnCPUTimeUsedNowMS")
local Events = GM.Events

local Loop = {}

Loop.LOADED = "add-on loaded"
Loop.ARRIVED = "arrived"
Loop.GOES = "ui goes"
Loop.SETTLE_MS = 20000

Signal.Declare(Loop.LOADED)
Signal.Declare(Loop.ARRIVED)
Signal.Declare(Loop.GOES)

local filesLoaded = false
local loaded = false
local arrivals = 0
local stopLoaded = nil

Clock.Set(GetGameTimeMilliseconds, GetTimeStamp)

local SLOW_MS = 50                  -- a start this long is named: three frames
-- What begins by itself, a label and a function each, in the order handed in: `atSettle` once the arrival has
-- settled, `atNeed` at his first need after that.
local atSettle, atNeed = { count = 0 }, { count = 0 }
local due, dueAt, dueCount = {}, 1, 0       -- the starts due, a label then a function: the frame makes one
local settled, needed = false, false
local slow = nil                    -- the starts that took SLOW_MS or more, in words

local function Hand(list, label, fn)
  if type(fn) ~= "function" then
    error("Loop: a start is a name and a function", 3)
  end
  list.count = list.count + 1
  list[list.count * 2 - 1], list[list.count * 2] = label, fn
end

function Loop.Settled(name, fn)
  Hand(atSettle, "settled: " .. name, fn)
end

function Loop.Needed(name, fn)
  Hand(atNeed, "needed: " .. name, fn)
end

local function Due(list)
  for i = 1, list.count * 2 do
    dueCount = dueCount + 1
    due[dueCount] = list[i]
  end
end

-- One start, the frame's own.
local function StartOne()
  local label, fn = due[dueAt], due[dueAt + 1]
  dueAt = dueAt + 2
  local began = Clock.Ms()
  Guard.Call(label, fn)
  local took = Clock.Ms() - began
  if took >= SLOW_MS then
    slow = (slow and slow .. ", " or "") .. string.format("%s %.0f ms", label, took)
  end
  if dueAt > dueCount and slow then
    Log.Add("work W03", "of the starts made a frame each, these took %.0f ms or more: %s", SLOW_MS, slow)
    slow = nil
  end
end

local function Frame()
  if dueAt <= dueCount then
    StartOne()
  end
  Guard.Call("flow frame", Flow.Frame)
  Work.Frame(UsedNow and UsedNow())     -- (every add-on's time in this frame so far: work/Work, OTHERS)
end

local function Settled()
  settled = true
  if Parts.background or needed then
    Due(atSettle)
  end
  if needed then
    Due(atNeed)
  end
end

function Loop.Need()
  if not needed then
    needed = true
    if settled then
      if not Parts.background then
        Due(atSettle)
      end
      Due(atNeed)
    end
  end
end

local function OnLoaded(name)
  if name ~= GM.name or loaded then
    return
  end
  loaded = true
  stopLoaded()
  if not filesLoaded then
    Log.Add("error E03", "the add-on's last file did not run before its load event: a file stopped as it loaded")
  end
  Events.Every("frame", 0, Frame)
  Signal.Emit(Loop.LOADED)
end

local function OnArrived()
  arrivals = arrivals + 1
  local first = arrivals == 1
  Signal.Emit(Loop.ARRIVED, first)
  if first then
    Events.Later("settled", Loop.SETTLE_MS, Settled)
  end
end

local function OnGoes()
  Signal.Emit(Loop.GOES)
  Guard.Tally()          -- how often each error written came again, told before the saved data is written
  Work.Tally()           -- and the steps that overran, by job
end

function Loop.FilesLoaded()
  filesLoaded = true
  Guard.Call("the flows' steps", Flow.Check)
end

function Loop.Loaded()
  return loaded
end

stopLoaded = Events.On(EVENT_ADD_ON_LOADED, "loaded", OnLoaded)
Events.On(EVENT_PLAYER_ACTIVATED, "arrived", OnArrived)
Events.On(EVENT_PLAYER_DEACTIVATED, "ui goes", OnGoes)

GM.Loop = Loop
