-- ReadWalk: the items a read of a trader may have moved without touching them. A read of trader B moves when B's
-- listings were last seen (facts/Still) and touches none of them, yet a going of the same item at any trader may
-- have one of them among its copies, and its chance (engine/rule/Chance) reads how long that copy stood. A going
-- whose every moment the chance reads (its gap, and its day's moment: the middle of the day its gap's middle fell
-- in, at the latest) is at or before B's last whole read as the read of B before this one ended does not move: every
-- copy B listed then was seen standing at that read or after, and every copy put up since is younger than the
-- moment. So a read of B that showed a known listing again (whole, a range, or any listing it saw stand; a new
-- listing touches its own item) queues a walk of the items B lists, and each with a going whose latest such moment
-- is after that whole read is marked, whatever its district: the band reads every copy. Where no read of B ended in
-- this UI load, the whole read before is the one B still holds (the read was not whole), else the one the line of
-- B's whole read opens at (to the hour, rounded back), else none (every going).
--
--   ReadWalk.Ended(trader, whole, stayed, covered)   a read of the trader ended ("read ended"'s own words)
--   ReadWalk.Waiting() -> true or false   whether a walk is queued
--   ReadWalk.Step(mark) -> true or false  one piece of the walk: the next item the trader under way lists looked at,
--                                         and mark(item) called where it moved; or the next list of them read; or
--                                         the trader done with (true then). A piece costs one item's goings, or one
--                                         list's decode, never the trader's whole store
--   ReadWalk.Reset()                      nothing queued, no read known (for the tests: a UI load)
local GM = GuildMarket
local Traders = GM.Traders
local Goings = GM.Goings

local ReadWalk = {}

local DAY = 86400
local floor = math.floor

local proved = {}         -- by trader: its last whole read as a read of it last ended in this UI load
-- The reads queued: trader and whole read before, by position; the items of the list in hand, how many, how far,
-- and which list.
local walk = { head = 1, tail = 0, trader = {}, since = {} }
local items, n, i, list = {}, 0, 0, 0

-- The whole read of b before the read that just ended, where none ended in this UI load (above).
local function WholeBefore(b, wasWhole, whole)
  if not wasWhole then
    return whole
  end
  if Traders.Lines(b) > 0 then
    local at, window, _, _, _, _, _, flags = Traders.Line(b, 1)
    if whole - at < 60 and floor(flags / Traders.AFTER_WHOLE) % 2 == 1 then   -- (a line's time is to the minute)
      return at - window * 3600
    end
  end
  return 0
end

-- Whether a going of the item reads a moment after `since`.
local function Later(item, since)
  for j = 1, Goings.Open(item) do
    local _, _, _, _, when, _, _, window = Goings.Read(j)
    local day = (floor((when - window * 1800) / DAY) + 0.5) * DAY
    if (day > when and day or when) > since then
      return true
    end
  end
  return false
end

function ReadWalk.Ended(b, wasWhole, stayed, covered)
  if not (wasWhole or covered or stayed > 0) then
    return                        -- (a read that showed no known listing again moved no seen)
  end
  local whole = Traders.Info(b)
  walk.tail = walk.tail + 1
  walk.trader[walk.tail], walk.since[walk.tail] = b, proved[b] or WholeBefore(b, wasWhole, whole)
  proved[b] = whole
end

function ReadWalk.Waiting()
  return walk.head <= walk.tail
end

function ReadWalk.Step(mark)
  if i < n then
    i = i + 1
    if Later(items[i], walk.since[walk.head]) then
      mark(items[i])
    end
    return false
  end
  list = list + 1
  n, i = Traders.ItemsOf(walk.trader[walk.head], list, items, 0) or 0, 0
  if n > 0 then
    return false
  end
  walk.trader[walk.head], walk.since[walk.head] = nil, nil
  walk.head, list = walk.head + 1, 0
  if walk.head > walk.tail then
    walk.head, walk.tail = 1, 0
  end
  return true
end

function ReadWalk.Reset()
  for trader in pairs(proved) do
    proved[trader] = nil
  end
  for k = walk.head, walk.tail do
    walk.trader[k], walk.since[k] = nil, nil
  end
  walk.head, walk.tail, n, i, list = 1, 0, 0, 0, 0
end

GM.ReadWalk = ReadWalk
