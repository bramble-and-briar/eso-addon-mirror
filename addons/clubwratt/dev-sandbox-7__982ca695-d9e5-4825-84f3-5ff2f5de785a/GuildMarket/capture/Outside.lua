-- Copying: TSC Price Fetcher's table (game/Tsc) made into the outside table the engine reads (facts/Outside).
-- TSC's table answers an id and cannot be listed, so it is walked by id, SPAN ids a step, as a BACKGROUND job
-- from "settled" on, while TSC is loaded and has read its table (its loading sentinel is honoured: a table still
-- loading is looked at again RETRY_MS later).
--
--   Copying.SPAN     1,500: ids a step reads at most (it stops sooner at its deadline)
--   Copying.FLOOR    300,000: the walk goes at least this far (TSC v120's highest id is 225,220)
--   Copying.GAP      50,000: and on past the highest id found until this many in a row hold nothing (v120's
--                    widest gap is 10,011)
--   Copying.Walking()   a walk is under way
--
-- Where no copy is held, or the one held is of another reference date of TSC's or of an earlier day, the walk
-- takes a new copy aside (Outside.Begin, Add) and Outside.Finish keeps it only where it is sound: it holds an id
-- and at least half the held copy's ids. Otherwise the walk only counts the ids TSC holds against the copy held.
-- Either way, only a table found whole (sound) is read live (Outside.SetLive with Tsc.Read); an empty or cut-short
-- table is not a table, and the copy answers. A copy kept says which ids have other figures than in the one it replaces
-- (facts/Outside, WHAT A NEW TABLE MOVES), and only the items of those are priced anew. A walk cut short (TSC's table
-- stops answering, the UI goes) keeps nothing of it.
-- Where TSC is absent, nothing is read and the copy answers. One "capture:" line says what each walk kept.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Work = GM.Work
local Room = GM.Room
local Loop = GM.Loop
local Events = GM.Events
local Tsc = GM.Tsc
local Saved = GM.Saved
local Outside = GM.Outside

local Copying = {}

Copying.SPAN = 1500
Copying.FLOOR = 300000
Copying.GAP = 50000
local RETRY_MS = 5000
local ROOM_MB = 1              -- a copy aside is about 0.4 MB while it is taken

local walk = nil               -- { at, top, count, build } of the walk under way
local retry = nil

function Copying.Walking()
  return walk ~= nil
end

local function End(top)
  local past = top + Copying.GAP
  return past > Copying.FLOOR and past or Copying.FLOOR
end

local function Due(now)
  local items, date, at = Outside.Copy()
  return not items or date ~= (Tsc.Date() or 0) or Saved.Days(at) ~= Saved.Days(now)
end

local function Finish(w)
  local kept, sound, moved
  if w.build then
    kept, moved = Outside.Finish()
    sound = kept
    Saved.Flush()
  else
    local held = Outside.Copy() or 0
    sound = w.count > 0 and w.count * 2 >= held
  end
  Outside.SetLive(sound and Tsc.Read or nil)
  Log.Add("capture C06", "outside: TSC's table holds %s ids to %s; %s; %s", w.count, w.top,
    w.build and (kept and "a new copy is kept, " .. (moved and string.format("%.0f id(s) with other figures to price by than in the one "
      .. "before", moved) or "new as a whole (none before it to compare with, or its items not all marked yet)") or "the copy held stays (the table is empty or under half of it)")
      or "the copy of today stands", sound and "the table is read live" or "the table is not read")
end

local function Step(_, deadlineMs)
  local w = walk
  if Tsc.State() ~= "ready" then
    if w.build then
      Outside.Drop()
    end
    Outside.SetLive(nil)
    Log.Add("capture C06", "outside: TSC's table stopped answering at id %s: nothing of the walk is kept", w.at)
    return true
  end
  local last = w.at + Copying.SPAN - 1
  local stop = End(w.top)
  if last > stop then
    last = stop
  end
  local Read, Add, build = Tsc.Read, Outside.Add, w.build
  local id = w.at
  while id <= last do
    local found, q1, q2, q3, q4, q5, whole = Read(id)
    if found then
      w.top, w.count = id, w.count + 1
      if build then
        Add(id, q1, q2, q3, q4, q5, whole)
      end
    end
    id = id + 1
    if Clock.Ms() >= deadlineMs then
      break
    end
  end
  w.at = id
  if build then
    Outside.Upto(id)
  end
  if w.at > End(w.top) then
    Finish(w)
    return true
  end
  return false
end

local function Done()
  walk = nil
end

local Start

local function Later()
  if not retry then
    retry = Events.Later("outside", RETRY_MS, function()
      retry = nil
      Start()
    end)
  end
end

Start = function()
  if walk then
    return
  end
  local state = Tsc.State()
  if state == "absent" then
    Outside.SetLive(nil)
    return
  end
  if state == "loading" or not Room.For(ROOM_MB) then
    Outside.SetLive(nil)
    Later()
    return
  end
  local now = Clock.Seconds()
  walk = { at = 1, top = 0, count = 0, build = Due(now) }
  if walk.build then
    Outside.Begin(Tsc.Date() or 0, now)
  end
  -- The bar's words are the pricing's own (engine/Index: "Deriving prices"): to the player the walk is part of
  -- that, not a thing of its own to read about (James: "I don't like how it says 'copying TSC prices.' It should
  -- just say 'adjusting prices' or whatever it normally does after a scan"). A walk that takes no copy changes no price
  -- and says nothing, or the bar would seem to begin the pricing again at each UI load.
  Work.Add({ name = "outside table", label = walk.build and "Deriving prices" or nil, rank = Work.BACKGROUND, step = Step, done = Done })
end

Loop.Settled("the outside table", Start)

GM.Copying = Copying
