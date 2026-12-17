-- Postings: the index's (item, place, count) entries, one per item and place, chained per item in flat arrays of
-- numbers with a free list, so the index never makes a table and never shrinks (bench postings.lua: after 1,000
-- random slot changes 58,326 of 58,327 slots were live and nothing was made). Session only, never saved.
--
--   value[k] = count * PLACES + place       the place and the summed count packed in one number
--   next[k]  the next posting of the same item, 0 at the end; a free posting's next is the next free one
--   head[n]  the first posting of item n, 0 or nil for none
--
--   Postings.Reset()
--   Postings.Add(n, place, delta)            item n's count at place moves by delta; a posting at 0 is freed
--   Postings.Put(n, place, count)            a posting made with no search: for a caller that knows item n has
--                                            none at the place yet (a frozen place's records, one an item)
--   Postings.Head(n) -> k (0 for none);  Postings.After(k) -> k;  Postings.Place(k);  Postings.Count(k)
--   Postings.At(n, place) -> count           0 when the item is not at the place
--   Postings.Total(n) -> count
--   Postings.Live() -> postings in use, slots in the arrays
local AI = AllInventories

local Postings = {}

local floor = math.floor

-- Places a session may number: an account holds about 160 (20 characters' two places, two banks, ten storage
-- bags, the vault, 100 houses, five guilds: sizes.lua's maximum); numbers are never reused within a session.
local PLACES = 4096
Postings.PLACES = PLACES

local value, nxt, head, free, used, live = {}, {}, {}, 0, 0, 0

function Postings.Reset()
  value, nxt, head, free, used, live = {}, {}, {}, 0, 0, 0
end

function Postings.Add(n, place, delta)
  if delta == 0 then
    return
  end
  local prev, k = 0, head[n] or 0
  while k ~= 0 and value[k] % PLACES ~= place do
    prev, k = k, nxt[k]
  end
  if k == 0 then
    if delta < 0 then
      error("Postings.Add: item " .. n .. " has nothing at place " .. place .. " to take " .. -delta .. " from", 2)
    end
    if free ~= 0 then
      k, free = free, nxt[free]
    else
      used = used + 1
      k = used
    end
    value[k], nxt[k], head[n] = delta * PLACES + place, head[n] or 0, k
    live = live + 1
    return
  end
  local count = floor(value[k] / PLACES) + delta
  if count > 0 then
    value[k] = count * PLACES + place
    return
  elseif count < 0 then
    error("Postings.Add: item " .. n .. " at place " .. place .. " would hold " .. count, 2)
  end
  if prev == 0 then head[n] = nxt[k] else nxt[prev] = nxt[k] end
  value[k], nxt[k], free = 0, free, k
  live = live - 1
end

function Postings.Put(n, place, count)
  local k
  if free ~= 0 then
    k, free = free, nxt[free]
  else
    used = used + 1
    k = used
  end
  value[k], nxt[k], head[n] = count * PLACES + place, head[n] or 0, k
  live = live + 1
end

function Postings.Head(n)
  return head[n] or 0
end

function Postings.After(k)
  return nxt[k]
end

function Postings.Place(k)
  return value[k] % PLACES
end

function Postings.Count(k)
  return floor(value[k] / PLACES)
end

function Postings.At(n, place)
  local k = head[n] or 0
  while k ~= 0 do
    local v = value[k]
    if v % PLACES == place then
      return floor(v / PLACES)
    end
    k = nxt[k]
  end
  return 0
end

function Postings.Total(n)
  local k, sum = head[n] or 0, 0
  while k ~= 0 do
    sum = sum + floor(value[k] / PLACES)
    k = nxt[k]
  end
  return sum
end

function Postings.Live()
  return live, used
end

function Postings.Held(into)
  into.postingValue, into.postingNext, into.postingHead = value, nxt, head
end

AI.Postings = Postings
