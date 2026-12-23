-- Sorted: positions put in order by two numbers each, a piece at a time, so that an item of thousands of facts holds no
-- frame while its points are ordered (table.sort cannot be left half way). A merge sort from left to right over short
-- runs put in order by insertion: equal positions stay in their own order, so the result is one and the same whatever
-- the pieces.
--
--   Sorted.Begin(list, n, first, second)   the positions 1 to n are to be put into `list` by first[p], then second[p],
--                                          then p. One sort is under way at a time: another begun lets it go
--   Sorted.Piece(budget) -> true or false  about `budget` positions moved; true once list[1..n] is in order (what stands
--                                          past n in it is an older sort's)
--
-- It makes no garbage once warm: beside `list` it holds one array, as long as the longest list sorted, for all its callers.
local GM = GuildMarket

local Sorted = {}

local SEED = 8                  -- the length of the runs put in order by insertion; twice it where that evens the merges

local list, n, byA, byB = nil, 0, nil, nil
local spare = {}
local run, at = SEED, 1         -- the length of the runs that stand in order; the next position to seed (0: all are)
local src, dst = nil, nil
local i, iEnd, j, jEnd, k = 1, 0, 1, 0, 1     -- the two runs under merge, and the next place to fill

function Sorted.Begin(into, count, first, second)
  list, n, byA, byB, run, at = into, count, first, second, SEED, 1
  local merges, length = 0, SEED
  while length < count do
    merges, length = merges + 1, length * 2
  end
  run = merges % 2 == 1 and SEED * 2 or SEED         -- (an even number of merges ends in the list itself)
  src, dst, jEnd, k = into, spare, 0, 1
end

-- Runs of `run` positions put in order in the list. True once all are.
local function Seed(budget)
  while at > 0 and budget > 0 do
    local last = at + run - 1 < n and at + run - 1 or n
    for p = at, last do
      local a, b, to = byA[p], byB[p], p - 1
      while to >= at do
        local q = list[to]
        local aq = byA[q]
        if aq < a or aq == a and byB[q] <= b then
          break
        end
        list[to + 1], to = q, to - 1
      end
      list[to + 1] = p
    end
    at, budget = last < n and last + 1 or 0, budget - run
  end
  return at == 0
end

-- The two runs under merge joined up to place `to`.
local function Join(to)
  while k <= to do
    if i > iEnd or j > jEnd then
      local from = i > iEnd and j or i
      for place = k, to do
        dst[place], from = src[from], from + 1
      end
      i, j, k = i > iEnd and i or from, i > iEnd and from or j, to + 1
      return
    end
    local p, q = src[i], src[j]
    local ap, aq = byA[p], byA[q]
    if ap < aq or ap == aq and byB[p] <= byB[q] then
      dst[k], i = p, i + 1
    else
      dst[k], j = q, j + 1
    end
    k = k + 1
  end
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
