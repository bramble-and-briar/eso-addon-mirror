-- Sorted: positions put in order by two numbers each, a piece at a time, so that an item of thousands of facts holds no
-- frame while its points are ordered (table.sort cannot be left half way). A merge sort from left to right over short
-- runs put in order by insertion: equal positions stay in their own order, so the result is one and the same whatever
-- the pieces.
--
--   Sorted.first, Sorted.second            the two numbers of each position p: the caller fills [1] to [n] of both
--   Sorted.Begin(n)                        the positions 1 to n are to be put in order by first[p], then second[p], then p
--   Sorted.Piece(budget) -> true or false  about `budget` positions moved; true once order[1..n] is in order (what stands
--                                          past n in it is an older sort's)
--   Sorted.order                           the positions in order
--   Sorted.spare                           the sort's own while it runs; from its end to the next Begin the caller's to use
--   Sorted.Room(n) -> true or false        the four given room for n positions, one array a call: true once all have it
--
-- ONE SET OF ARRAYS FOR ALL ITS CALLERS. The longest arrays of a pricing are those that hold a number for each fact of the
-- item, and the console's pool never gets them back in a UI load (16 bytes a number there). Chance's copies are done with
-- before Price's points are laid out, so both are sorted here, one after the other: whoever begins a sort has the four
-- until another does. A caller lays its positions out so that what a position is of follows from its number.
local GM = GuildMarket
local Evidence = GM.Evidence

local Sorted = {}

local SEED = 8                  -- the length of the runs put in order by insertion; twice it where that evens the merges

local order, first, second, spare = {}, {}, {}, {}
Sorted.order, Sorted.first, Sorted.second, Sorted.spare = order, first, second, spare
local ALL = { order, first, second, spare }
local room = 0                  -- the positions all four have room for
local n = 0
local run, at = SEED, 1         -- the length of the runs that stand in order; the next position to seed (0: all are)
local src, dst = nil, nil
local i, iEnd, j, jEnd, k = 1, 0, 1, 0, 1     -- the two runs under merge, and the next place to fill

function Sorted.Room(count)
  if count > room and not Evidence.Grown(ALL, count) then
    return false
  end
  room = count > room and count or room
  return true
end

function Sorted.Begin(count)
  n, at = count, 1
  local merges, length = 0, SEED
  while length < count do
    merges, length = merges + 1, length * 2
  end
  run = merges % 2 == 1 and SEED * 2 or SEED         -- (an even number of merges ends in `order` itself)
  src, dst, jEnd, k = order, spare, 0, 1
end

-- Runs of `run` positions put in order in `order`. True once all are.
local function Seed(budget)
  while at > 0 and budget > 0 do
    local last = at + run - 1 < n and at + run - 1 or n
    for p = at, last do
      local a, b, to = first[p], second[p], p - 1
      while to >= at do
        local q = order[to]
        local aq = first[q]
        if aq == a then
          if second[q] <= b then
            break
          end
        elseif aq < a then
          break
        end
        order[to + 1] = q
        to = to - 1
      end
      order[to + 1] = p
    end
    at, budget = last < n and last + 1 or 0, budget - run
  end
  return at == 0
end

-- The two runs under merge joined up to place `to`.
local function Join(to)
  local x, y, place = i, j, k
  if x <= iEnd and y <= jEnd and place <= to then
    local p, q = src[x], src[y]
    local ap, bp, aq, bq = first[p], second[p], first[q], second[q]
    while place <= to do                            -- (only the run that gave a position is read again)
      if ap < aq or ap == aq and bp <= bq then
        dst[place], x, place = p, x + 1, place + 1
        if x > iEnd then
          break
        end
        p = src[x]
        ap, bp = first[p], second[p]
      else
        dst[place], y, place = q, y + 1, place + 1
        if y > jEnd then
          break
        end
        q = src[y]
        aq, bq = first[q], second[q]
      end
    end
  end
  if place <= to then                               -- (one run is out: the other's rest as it stands)
    local isLeft = x <= iEnd
    local from = isLeft and x or y
    for slot = place, to do
      dst[slot], from = src[from], from + 1
    end
    x, y = isLeft and from or x, isLeft and y or from
  end
  i, j, k = x, y, to + 1
end

function Sorted.Piece(budget)
  if n < 1 then
    return true
  elseif at > 0 then
    return Seed(budget) and run >= n
  end
  while run < n do
    if k > jEnd then                                -- (the next two runs; past the last, the next merge)
      if jEnd >= n then
        src, dst, run, jEnd = dst, src, run * 2, 0
        k = 1
      end
      if run >= n then
        break
      end
      i, k = jEnd + 1, jEnd + 1
      iEnd = i + run - 1 < n and i + run - 1 or n
      j, jEnd = iEnd + 1, iEnd + run < n and iEnd + run or n
    end
    if budget <= 0 then
      return false
    end
    local to = k + budget - 1 < jEnd and k + budget - 1 or jEnd
    budget = budget - (to - k + 1)
    Join(to)
  end
  return true
end

GM.Sorted = Sorted
