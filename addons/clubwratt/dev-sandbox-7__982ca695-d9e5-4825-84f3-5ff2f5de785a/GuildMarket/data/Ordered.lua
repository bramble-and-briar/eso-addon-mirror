-- Ordered: a list put in order by a rule of its caller's, a piece at a time: table.sort cannot be left half way, and a
-- heavy item's three thousand rows hold a frame for as long as it takes. A merge sort that takes the runs it finds: rows
-- that come nearly in order (two lists, each the newest first) cost little more than one look at each.
--
--   local S = Ordered.New()               the sort's own state, used again at each sort
--   Ordered.Begin(S, list, n, before)     the first n of `list` are to be put in order; before(a, b) says whether a comes
--                                         before b, one order of all of them (of two values never both ways, nor neither).
--                                         `list` is the sort's until it has ended
--   Ordered.Step(S [, deadlineMs]) -> list or nothing
--                                         on with it until Clock.Ms() reaches the deadline: nothing where it was left; the
--                                         list in order once it is, which may be another table than the one handed in: the
--                                         caller goes on with that one, and nothing past its n-th means anything
local GM = GuildMarket
local Clock = GM.Clock

local Ordered = {}

local PIECE = 32              -- places filled between two looks at the clock
local SHORT = 16              -- a run found shorter than this is made as long by insertion: fewer merges of tiny runs

function Ordered.New()
  -- (starts: where each run begins, `runs` of them, the next pass's written over them; at: the next place to look for
  -- runs from, `open` where the last goes on past it; run, i, j, k: the merge under way and its places)
  return { n = 0, list = nil, spare = {}, before = nil, starts = {}, runs = 0, at = 1, open = false, run = 1, out = 0,
    i = nil, j = 0, k = 0 }
end

function Ordered.Begin(S, list, n, before)
  if S.spare == list then
    S.spare = S.list                    -- (a sort left half way had put the caller's list aside)
  end
  S.list, S.n, S.before, S.runs, S.at, S.i, S.open = list, n, before, 0, 1, nil, false
end

-- One run from place S.at on: as far as the list stands in order there, or SHORT places put in order.
local function Seed(S)
  local list, before, from, n = S.list, S.before, S.at, S.n
  local to = from
  while to < n and to - from < PIECE and before(list[to], list[to + 1]) do
    to = to + 1
  end
  -- (a run longer than a piece goes on as the next one's beginning: S.runs is raised only where the order breaks)
  if S.runs == 0 or not S.open then
    S.runs = S.runs + 1
    S.starts[S.runs] = from
    if to - from < PIECE then
      for place = to + 1, math.min(n, from + SHORT - 1) do
        local value, at = list[place], place - 1
        while at >= from and before(value, list[at]) do
          list[at + 1], at = list[at], at - 1
        end
        list[at + 1], to = value, place
      end
    end
  end
  S.open = to - from >= PIECE and to < n
  S.at = S.open and to or to + 1
end

-- PIECE places more of the merge of the pass's next two runs.
local function Merge(S)
  local list, spare, before, starts = S.list, S.spare, S.before, S.starts
  local from = starts[S.run]
  local middle = S.run < S.runs and starts[S.run + 1] or S.n + 1
  local past = S.run + 1 < S.runs and starts[S.run + 2] or S.n + 1
  local i, j, k = S.i or from, S.i and S.j or middle, S.i and S.k or from
  for _ = 1, math.min(PIECE, past - k) do
    if i < middle and (j >= past or not before(list[j], list[i])) then
      spare[k], i = list[i], i + 1
    else
      spare[k], j = list[j], j + 1
    end
    k = k + 1
  end
  S.i, S.j, S.k = i, j, k
  if k >= past then
    S.out = S.out + 1
    starts[S.out] = from                -- (the runs of the next pass take the places of those merged)
    S.run, S.i = S.run + 2, nil
    if S.run > S.runs then
      S.list, S.spare = spare, list
      S.runs, S.run, S.out = S.out, 1, 0
    end
  end
end

function Ordered.Step(S, deadlineMs)
  while S.at <= S.n or S.runs > 1 do
    if S.at <= S.n then
      Seed(S)
      S.run, S.out = 1, 0
    else
      Merge(S)
    end
    if deadlineMs and Clock.Ms() >= deadlineMs and (S.at <= S.n or S.runs > 1) then
      return nil
    end
  end
  return S.list
end

GM.Ordered = Ordered
