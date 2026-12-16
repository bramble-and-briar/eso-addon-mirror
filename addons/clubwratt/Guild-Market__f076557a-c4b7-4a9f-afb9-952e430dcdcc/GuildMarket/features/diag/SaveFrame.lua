-- SaveFrame: the game's save frame. The console writes every add-on's saved data whole, in one frame, each time a
-- menu closes and at every loading screen; that frame is the stutter a player sees, and its length follows the
-- bytes saved. Each write is heard by the game's own events EVENT_SAVE_DATA_START and _COMPLETE.
--
-- The question its lines answer: how long does the game's write of the saved data hold a frame, and how often?
-- (T6: the game's save frame beside the saved data's bytes.)
--
--   saved D05: the game wrote the saved data (write 3 of this UI load): 215 ms from its start to the add-on's next
--          frame update, 214 ms between the game's start and complete events; the pool 52.10 -> 52.10 MB
--   saved D05: the game wrote the saved data 19 times this UI load: the longest 231 ms, 4.1 s in all
--
-- The first FIRST writes of a UI load each have a line; after them only a write of LONG_MS or more, so a session
-- of dozens keeps its long ones and a handful of ordinary ones to set beside them. A write begun while the last
-- one's frame is awaited is counted only. Where the game gives no pool reading as this file runs, nothing is
-- heard. The game's two events are heard only where the support log is on (base/Log.On: LibConsoleLogger loaded
-- and enabled as the add-on loaded, game/Logger), from the add-on's load event.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Signal = GM.Signal
local Events = GM.Events
local Loop = GM.Loop
local Memory = GM.Memory

local SaveFrame = {}

local FIRST = 10
local LONG_MS = 100

local writes, longest, totalMs = 0, 0, 0
local waiting = false
local startMs, completeMs, startPool = 0, nil, nil

local function Frame()
  waiting = false
  local took = Clock.Ms() - startMs
  totalMs = totalMs + took
  if took > longest then
    longest = took
  end
  if writes > FIRST and took < LONG_MS then
    return
  end
  local pool = Memory.Pool()
  Log.Add("saved D05", "the game wrote the saved data (write %s of this UI load): %.0f ms from its start to the " ..
    "add-on's next frame update, %s between the game's start and complete events; the pool %s -> %s MB",
    Text.Count(writes), took, completeMs and Text.Format("%.0f ms", completeMs - startMs) or "no complete event",
    startPool and Text.Format("%.2f", startPool) or "not read", pool and Text.Format("%.2f", pool) or "not read")
end

local function Start()
  writes = writes + 1
  if waiting then
    return
  end
  waiting = true
  startMs, completeMs, startPool = Clock.Ms(), nil, Memory.Pool()
  Events.Later("save frame", 0, Frame)
end

local function Complete()
  if waiting and not completeMs then
    completeMs = Clock.Ms()
  end
end

local function Goes()
  if writes > 0 then
    Log.Add("saved D05", "the game wrote the saved data %s times this UI load: the longest %.0f ms, %.1f s in all",
      Text.Count(writes), longest, totalMs / 1000)
  end
  writes, longest, totalMs = 0, 0, 0
end

if Memory.Pool() then
  Signal.On(Loop.LOADED, function()
    if Log.On() then
      Events.On(EVENT_SAVE_DATA_START, "save data start", Start)
      Events.On(EVENT_SAVE_DATA_COMPLETE, "save data complete", Complete)
    end
  end)
  Signal.On(Loop.GOES, Goes)
end

GM.SaveFrame = SaveFrame
