-- Rows: what a reading hands a screen: rows as numbers in arrays that are made once and used again, in an order
-- that can grow and change while the reading runs.
--
--   local R = Rows.New(names)     a holder with one array for each column name, and R.sort and R.tie
--   R.n                           how many rows stand in the order
--   R.order[position] -> slot     the row at a position; a column's value for it is R.<name>[slot]
--   R.pending                     true while the reading runs: rows may still come and the order may still change
--   R.askedMs, R.firstMs, R.doneMs   the frame clock when the reading was asked, first told rows, and ended (0: not yet)
--
-- For the reading that fills it:
--   Rows.Clear(R, down, changed)  empties it for a new reading; `down` puts the greatest R.sort first; `changed`
--                                 is the function told of rows (below)
--   Rows.Slot(R) -> slot          a new slot: the reading fills R.<name>[slot], R.sort[slot] (the value the row
--                                 is ordered by) and R.tie[slot] (the lesser first among equal values)
--   Rows.Place(R, slot, most)     puts the slot at its place in the order; with `most`, the row past that many
--                                 falls off the end
--   Rows.Append(R, slot)          puts the slot at the end, whatever its value
--   Rows.Remove(R, position)      takes the row at a position out of the order; the rows after it move up one
--   Rows.Sort(R [, deadlineMs]) -> done     orders every row by value; left at its deadline, it says so and the next call
--                                 goes on (what R.order holds meanwhile is no order). Rows.Clear ends one left so
--   Rows.Heavy(R) -> true or false   whether it has held more rows than a page keeps the room of once it is left (KEPT_ROWS):
--                                 a holder of a few is used again, and one of thousands is let go
--   Rows.Like(from, row, into, count, columns) -> slot   of a list read again, slot `row` of the holder before in the new
--                                 holder's first `count`: the one the same in every column named; of several alike, the one
--                                 of its rank among them (the last where there are fewer now). Nothing where none is
--   Rows.Tell(R)                  tells the taker where rows were placed since the last telling
--   Rows.Done(R)                  the reading is over: pending turns false and the taker is told once more
--
-- The taker: changed(R, from, to) is called with the first and last position that hold another row than at the
-- telling before (to is at most R.n; a row that fell off the end is past it). It is called at the end of a step
-- in which rows were placed, once as soon as the first screen stands, and once as the reading ends, then with
-- R.pending false, and with from greater than to where nothing moved since. It makes its words from the arrays;
-- nothing is made for it here.
local GM = GuildMarket
local Clock = GM.Clock
local Ordered = GM.Ordered

local Rows = {}

local floor = math.floor
local FAR = 2 ^ 31
-- A holder of 256 rows is some 60 KB of the console's; made again at each page he turns it would be garbage that the pool
-- keeps in part. One of his heaviest item's sales is over two megabytes, and big flat arrays come back to the pool whole.
local KEPT_ROWS = 256

function Rows.New(names)
  local R = { n = 0, slots = 0, order = {}, sort = {}, tie = {}, down = true, pending = false, changed = nil,
    most = 0, from = FAR, to = 0, askedMs = 0, firstMs = 0, doneMs = 0, sorter = nil, sorting = false }
  for i = 1, #names do
    R[names[i]] = {}
  end
  return R
end

function Rows.Clear(R, down, changed)
  R.most = R.slots > R.most and R.slots or R.most
  R.n, R.slots, R.down, R.pending, R.changed = 0, 0, down and true or false, true, changed
  R.from, R.to, R.sorting = FAR, 0, false
  R.askedMs, R.firstMs, R.doneMs = Clock.Ms(), 0, 0
end

function Rows.Heavy(R)
  return R.most > KEPT_ROWS or R.slots > KEPT_ROWS
end

function Rows.Slot(R)
  R.slots = R.slots + 1
  return R.slots
end

local function Note(R, from, to)
  R.from = from < R.from and from or R.from
  R.to = to > R.to and to or R.to
end

function Rows.Place(R, slot, most)
  local order, value, tie, down = R.order, R.sort, R.tie, R.down
  local v, t = value[slot], tie[slot]
  local lo, hi = 1, R.n
  while lo <= hi do
    local mid = floor((lo + hi) / 2)
    local other = order[mid]
    local ov = value[other]
    local first = ov == v and tie[other] < t or (down and ov > v) or (not down and ov < v)
    if first then
      lo = mid + 1
    else
      hi = mid - 1
    end
  end
  local n = R.n
  if most and n >= most then
    if lo > most then
      return
    end
    n = most - 1
  end
  for at = n, lo, -1 do
    order[at + 1] = order[at]
  end
  order[lo] = slot
  R.n = n + 1
  Note(R, lo, R.n)
end

function Rows.Append(R, slot)
  R.n = R.n + 1
  R.order[R.n] = slot
  Note(R, R.n, R.n)
end

function Rows.Remove(R, position)
  local order, n = R.order, R.n
  for at = position, n - 1 do
    order[at] = order[at + 1]
  end
  order[n] = nil
  R.n = n - 1
  Note(R, position, n)
end

-- The holder whose rows the comparator below orders: one sort's step runs at a time.
local sorting = nil

local function Before(a, b)
  local va, vb = sorting.sort[a], sorting.sort[b]
  if va ~= vb then
    if sorting.down then
      return va > vb
    end
    return va < vb
  end
  return sorting.tie[a] < sorting.tie[b]
end

function Rows.Sort(R, deadlineMs)
  R.sorter = R.sorter or Ordered.New()
  if not R.sorting then
    Ordered.Begin(R.sorter, R.order, R.n, Before)
    R.sorting = true
  end
  sorting = R
  local order = Ordered.Step(R.sorter, deadlineMs)
  sorting = nil
  if not order then
    return false
  end
  R.order, R.sorting = order, false
  if R.n > 0 then
    Note(R, 1, R.n)
  end
  return true
end

local function Same(from, i, into, j, columns)
  for c = 1, #columns do
    local name = columns[c]
    if from[name][i] ~= into[name][j] then
      return false
    end
  end
  return true
end

function Rows.Like(from, row, into, count, columns)
  local rank, found = 0, nil
  for i = 1, row do
    rank = rank + (Same(from, i, from, row, columns) and 1 or 0)
  end
  for j = 1, count do
    if Same(from, row, into, j, columns) then
      rank, found = rank - 1, j
      if rank == 0 then
        break
      end
    end
  end
  return found
end

function Rows.Tell(R)
  if R.from > R.to and R.pending then
    return
  end
  if R.firstMs == 0 and R.n > 0 then
    R.firstMs = Clock.Ms()
  end
  local from, to = R.from, R.to
  R.from, R.to = FAR, 0
  if R.changed then
    R.changed(R, from, to)
  end
end

function Rows.Done(R)
  R.pending = false
  R.doneMs = Clock.Ms()
  Rows.Tell(R)
end

GM.Rows = Rows
