-- Room: the gate that work costing megabytes asks before it begins. Every add-on shares one memory pool, and at
-- 90 MB the game switches all of them off; so work that would take the pool to the limit is refused, and its
-- screen says so, rather than begun.
--
--   Room.For(megabytes)   true where the pool's reading and the cost together stay under Room.LIMIT_MB. Where
--                         they do not, the collector's full pair runs first (Collector.Full) and the pool is
--                         read again; the answer is by that reading. With no reading there is nothing to go
--                         by, and the answer is true
--   Room.Pool()           the pool in MB, nil where there is no reading
--   Room.Set(fn, sizeMB)  the function that reads the pool, and the pool's size; the game's adapter sets them
--   Room.SIZE_MB          the pool's size: the game's word where it gives one (game/Memory), else SIZE_MB's 100
--   Room.LIMIT_MB         the limit; it and TIGHT_MB are shares of the size (below), so a console whose pool is
--                         smaller rests and halts as early in it
--   Room.Look() -> state  reads the pool and says how much room there is, for work that names no cost. The
--                         scheduler looks about once a second (Work.Frame) and rests work by it:
--                           Room.OPEN    everything runs
--                           Room.TIGHT   from Room.TIGHT_MB: what the add-on does by itself rests
--                           Room.FULL    from Room.LIMIT_MB: everything rests but what a screen on show waits
--                                        for (James: "if it's near 85 MB, we should just pretty much halt
--                                        everything"), and Room.For refuses whatever the cost
--                         A state is left LEAVE_MB under the line it was entered at, so a pool that hovers at a
--                         line does not start and stop the work. Each change is told once, as the signal
--                         "room changed" (state, pool), and written as one "mem:" line. With no reading the
--                         state stays as it was (OPEN from the start)
--
-- The full pair is two long frames, so it runs at most once in PAIR_GAP_MS: asked again sooner, the gate goes by
-- the reading alone. A run of refusals writes one "mem:" line.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Collector = GM.Collector

local Room = {}

-- The lines as shares of the pool's size, each figure set on the 100 MB pool his PlayStation gives (hudwarnings.lua:47
-- shows ".. MB/100 MB"), the size where the game gives none. LIMIT: five megabytes of a hundred under the 90 at
-- which the game switches add-ons off: the old add-on stopped a scan at 85 and refused a reading at 90 less its
-- cost. TIGHT: where the guilds' history already stopped by itself (its job's 5 MB under the limit; console.log
-- 60192): one line now for everything the add-on does unasked. LEAVE: how far under a line a state is left.
local NAMED_MB = 100
local LIMIT_SHARE, TIGHT_SHARE, LEAVE_SHARE = 0.85, 0.80, 0.05
local LEAVE_MB = 0

local function Size(mb)
  Room.SIZE_MB, Room.LIMIT_MB, Room.TIGHT_MB, LEAVE_MB = mb, mb * LIMIT_SHARE, mb * TIGHT_SHARE, mb * LEAVE_SHARE
end
Size(NAMED_MB)
local PAIR_GAP_MS = 10000

Room.OPEN, Room.TIGHT, Room.FULL = "open", "tight", "full"

Signal.Declare("room changed")

local readPool = nil
local state = Room.OPEN
local pairAtMs = nil        -- the frame clock when the full pair last ran for the gate
local refusing = false      -- the last answer was a refusal: its line is written

function Room.Set(fn, sizeMB)
  readPool = fn
  if sizeMB then
    Size(sizeMB)
  end
end

function Room.Pool()
  if not readPool then
    return nil
  end
  local ran, pool = pcall(readPool)
  if ran and type(pool) == "number" then
    return pool
  end
  return nil
end

-- The state a pool of that size is, coming from `was`.
local function StateAt(pool, was)
  if pool >= Room.LIMIT_MB or (was == Room.FULL and pool >= Room.LIMIT_MB - LEAVE_MB) then
    return Room.FULL
  elseif pool >= Room.TIGHT_MB or (was ~= Room.OPEN and pool >= Room.TIGHT_MB - LEAVE_MB) then
    return Room.TIGHT
  end
  return Room.OPEN
end

local WORDS = {
  [Room.OPEN] = "there is room again: everything runs",
  [Room.TIGHT] = "little room: what the add-on does by itself rests",
  [Room.FULL] = "no room: everything rests but what a screen on show waits for",
}

function Room.Look()
  local pool = Room.Pool()
  local now = pool and StateAt(pool, state) or state
  if now ~= state then
    state = now
    Log.Add("mem M04", "%s, with the pool at %.1f MB (little room from %.0f, none from %.0f)", WORDS[now], pool,
      Room.TIGHT_MB, Room.LIMIT_MB)
    Signal.Emit("room changed", now, pool)
  end
  return state
end

-- Whether work of that cost fits now: under the limit with its cost, and the room not full.
local function Fits(megabytes)
  local pool = Room.Pool()
  return not pool or (Room.Look() ~= Room.FULL and pool + megabytes < Room.LIMIT_MB), pool
end

function Room.For(megabytes)
  local fits, pool = Fits(megabytes)
  if fits then
    refusing = false
    return true
  end
  local now = Clock.Ms()
  if not pairAtMs or now - pairAtMs >= PAIR_GAP_MS then
    pairAtMs = now
    Collector.Full()
    fits, pool = Fits(megabytes)
    if fits then
      refusing = false
      return true
    end
  end
  if not refusing then
    refusing = true
    Log.Add("mem M04", "no room: work of %.1f MB refused with the pool at %.1f MB (the limit is %.0f)",
      megabytes, pool, Room.LIMIT_MB)
  end
  return false
end

GM.Room = Room
