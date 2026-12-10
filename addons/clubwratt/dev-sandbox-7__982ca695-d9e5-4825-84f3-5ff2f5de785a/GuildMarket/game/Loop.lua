-- Loop: the add-on's life as the game tells it, as signals, and the frame that runs the scheduler and the flows.
--
--   Loop.LOADED     "add-on loaded": once, when the game says this add-on's saved data is in memory (its own
--                   EVENT_ADD_ON_LOADED). Every add-on's files have run by then
--   Loop.ARRIVED    "arrived" (first): each entry into the world; first is true for the first of this UI load
--   Loop.SETTLED    "settled": once, SETTLE_MS after the first arrival, when the crowd of every add-on's work on
--                   arrival has passed; nothing heavy starts before it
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
local Events = GM.Events

local Loop = {}

Loop.LOADED = "add-on loaded"
Loop.ARRIVED = "arrived"
Loop.SETTLED = "settled"
Loop.GOES = "ui goes"
Loop.SETTLE_MS = 20000

Signal.Declare(Loop.LOADED)
Signal.Declare(Loop.ARRIVED)
Signal.Declare(Loop.SETTLED)
Signal.Declare(Loop.GOES)

local filesLoaded = false
local loaded = false
local arrivals = 0
local stopLoaded = nil

Clock.Set(GetGameTimeMilliseconds, GetTimeStamp)

local function Frame()
  Guard.Call("flow frame", Flow.Frame)
  Work.Frame()
end

local function Settled()
  Signal.Emit(Loop.SETTLED)
end

local function OnLoaded(name)
  if name ~= GM.name or loaded then
    return
  end
  loaded = true
  stopLoaded()
  if not filesLoaded then
    Log.Add("error", "the add-on's last file did not run before its load event: a file stopped as it loaded")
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
