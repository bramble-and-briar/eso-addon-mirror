-- Room: the gate that work costing megabytes asks before it begins. Every add-on shares one memory pool, and at
-- 90 MB the game switches all of them off; so work that would take the pool to the limit is refused, and its
-- screen says so, rather than begun.
--
--   Room.For(megabytes)   true where the pool's reading and the cost together stay under Room.LIMIT_MB. Where
--                         they do not, the collector's full pair runs first (Collector.Full) and the pool is
--                         read again; the answer is by that reading. With no reading there is nothing to go
--                         by, and the answer is true
--   Room.Pool()           the pool in MB, nil where there is no reading
--   Room.Set(fn)          the function that reads the pool; the game's adapter sets it
--   Room.LIMIT_MB         the limit
--
-- The full pair is two long frames, so it runs at most once in PAIR_GAP_MS: asked again sooner, the gate goes by
-- the reading alone. A run of refusals writes one "mem:" line.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Collector = GM.Collector

local Room = {}

-- Five megabytes under the 90 at which the game switches add-ons off: the old add-on stopped a scan at 85 and
-- refused a reading at 90 less its cost.
Room.LIMIT_MB = 85
local PAIR_GAP_MS = 10000

local readPool = nil
local pairAtMs = nil        -- the frame clock when the full pair last ran for the gate
local refusing = false      -- the last answer was a refusal: its line is written

function Room.Set(fn)
  readPool = fn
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

function Room.For(megabytes)
  local pool = Room.Pool()
  if not pool or pool + megabytes < Room.LIMIT_MB then
    refusing = false
    return true
  end
  local now = Clock.Ms()
  if not pairAtMs or now - pairAtMs >= PAIR_GAP_MS then
    pairAtMs = now
    Collector.Full()
    pool = Room.Pool() or pool
    if pool + megabytes < Room.LIMIT_MB then
      refusing = false
      return true
    end
  end
  if not refusing then
    refusing = true
    Log.Add("mem", "no room: work of %.1f MB refused with the pool at %.1f MB (the limit is %.0f)",
      megabytes, pool, Room.LIMIT_MB)
  end
  return false
end

GM.Room = Room
