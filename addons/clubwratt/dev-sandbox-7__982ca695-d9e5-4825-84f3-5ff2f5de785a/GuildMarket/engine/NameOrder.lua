-- NameOrder: the Market's order by name: each item's rank among the names A to Z, so that a reading by name passes
-- the index and orders its rows by a number, as a reading by any other order does (engine/Readings.lua). Nothing of
-- it exists until the first reading by name of a UI load asks for it (James, 2026-12-13: "I want to click on the
-- column header for item and sort by the name of the item"); from then the ranks are held for the UI load, one
-- number an item, and nothing is saved.
--
-- The order is the name as the player reads it: the name as the game gave it up to its grammar mark ("^"), whose
-- worded form (Items.Wording) differs from it only in case, compared case-blind, byte by byte (a space and marks
-- before digits, digits before letters, as a plain text sort puts them). Items of one name have one rank. An item
-- with no name (met only in a guild's history) has rank 0.
--
-- The ranks are spaced GAP apart at the making, so an item named later (a scan's new items, a name met late) takes
-- a rank half way between its neighbours by name, found by a search of the list the making sorted: one number is
-- written and no other item's moves. Where a gap is used up, or many were placed, the next reading by name spaces
-- every rank anew first, as a job in pieces (a merge of the list and those placed, by rank: no name compared).
--
--   NameOrder.Make(deadlineMs) -> finished
--                         readies the ranks for a reading by name, a piece of work at a time until Clock.Ms()
--                         reaches the deadline, false until the last piece: the first time, ranks every item;
--                         later, spaces them anew where due, and places the items named since. True, at once, where
--                         nothing is to do. The ranks before stand until the new are whole. The first making of a
--                         UI load writes one line (engine N04)
--   NameOrder.Pages() -> P   the ranks by item number (data/Pages), nil before the first making
--   NameOrder.Rank(item)     the item's rank; 0 where it has none
--   NameOrder.Texts(ta, fa, za, tb, fb, zb) -> -1, 0, 1
--                         two names that lie in texts (from, to) compared in place as the order compares them: -1
--                         where the first comes first A to Z. Makes no garbage
--   NameOrder.Place(item)    the same, an item named since the ranks were made placed now (0 before the first)
--   NameOrder.Reset()     no ranks and no making under way, as at a UI load (for the tests and the yardstick)
--
-- How the ranks are made, in pieces (a code is a number that orders names by their first WIDTH letters, a letter
-- by its class below, so two names of unequal codes are in the order of their codes):
--   1. every item's text is walked in order; each named item goes on a list with the code of its first letters
--   2. the list is sorted by code (a merge sort in pieces), and each run of equal codes whose names go on is a
--      segment of the next level, whose codes are of the next WIDTH letters, sorted in turn; a run whose names end
--      within the level is put in order by comparing its names in place
--   3. the ranks are written from the list, GAP apart
-- So a run of names that share a long beginning ("Blueprint: Alinor ...") costs a level a WIDTH letters of it.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Pages = GM.Pages
local Collector = GM.Collector
local Items = GM.Items

local NameOrder = {}

local WIDTH, BASE = 10, 39       -- the letters a code holds, and the classes a letter falls in: 39^10 < 2^53
local LOOK = 64                  -- the pieces between two looks at the clock
local GAP = 2 ^ 20               -- between two ranks at the making: 20 places at one spot, at worst, before it is used
                                 -- up (each half way between the last placed and a neighbour)
local FRESH_MOST = 1024          -- items placed since the making past which the next reading spaces the ranks anew
local NEED = -1                  -- an item's code still to be made at the level under way

local byte, floor = string.byte, math.floor

-- A letter's class, by its byte read case-blind: 0 the end (the grammar mark ends the name as the player reads
-- it), 1 a space or a mark before the digits, 2 to 11 the digits, 12 the marks between the digits and the
-- letters, 13 to 37 a to y, 38 z and every byte above it. FOLD is the byte itself, case-blind, the mark 0.
local CLASS, FOLD = {}, {}
for c = 0, 255 do
  local f = (c >= 65 and c <= 90) and c + 32 or c
  f = f == 94 and 0 or f
  FOLD[c] = f
  CLASS[c] = f == 0 and 0 or f < 48 and 1 or f < 58 and f - 46 or f < 97 and 12 or f < 122 and f - 84 or 38
end

local rank = nil                 -- the ranks by item (Pages), nil before the first making
local built = 0                  -- the items the ranks were made over or placed up to
local order, m = nil, 0          -- the items named at the making (or the spacing anew), by name: the list a search reads
local fresh, freshRank = {}, {}  -- the items placed since, as they came, and their ranks
local due = false                -- a gap is used up: the ranks are spaced anew before the next reading by name
local cap = nil                  -- (Reset's upTo)
local said = false               -- the first making's line is written
local S = nil                    -- the making under way

function NameOrder.Pages()
  return rank
end

function NameOrder.Rank(item)
  return rank and Pages.Get(rank, item) or 0
end

function NameOrder.Texts(ta, fa, za, tb, fb, zb)
  while true do
    local ca = fa <= za and FOLD[byte(ta, fa)] or 0
    local cb = fb <= zb and FOLD[byte(tb, fb)] or 0
    if ca ~= cb then
      return ca < cb and -1 or 1
    elseif ca == 0 then
      return 0
    end
    fa, fb = fa + 1, fb + 1
  end
end

-- Two items' names compared in place, as the order compares them: -1 where a's comes first A to Z; an item with
-- no name after every name. Makes no garbage.
local function Compare(a, b)
  local ta, fa, za = Items.NameSpan(a)
  local tb, fb, zb = Items.NameSpan(b)
  local na, nb = ta ~= nil and za >= fa, tb ~= nil and zb >= fb
  if na and nb then
    return NameOrder.Texts(ta, fa, za, tb, fb, zb)
  end
  return na == nb and 0 or na and -1 or 1
end

-- The code of WIDTH letters of a name, from its letter skip + 1.
local function Code(text, from, to, skip)
  local code, ended = 0, false
  for at = from + skip, from + skip + WIDTH - 1 do
    local class = 0
    if not ended and at <= to then
      class = CLASS[byte(text, at)]
      ended = class == 0
    end
    code = code * BASE + class
  end
  return code
end

-- ---------------------------------------------------------------- the making, in pieces

local function Begin()
  return { count = Items.Count(), level = 0, at = 1, m = 0, text = nil, to = nil, order = {}, buf = {}, key = {},
    same = {}, segs = {}, segCount = 0, seg = 1, next = {}, nextCount = 0, members = 0, walk = false, phase = "codes",
    startMs = Clock.Ms(),
    heap = Collector.Heap(), pieces = 0 }
end

-- Phase 1, and the codes of a level past the first: the codes of up to `budget` items. The first level, and one
-- whose segments hold many of the items, walks every text in order (one find a text); a level of few is found item
-- by item (a find for each text before it in its block).
local function Codes(budget)
  local key, order, skip = S.key, S.order, S.level * WIDTH
  if S.level == 0 or S.walk then
    local at, text, to = S.at, S.text, S.to
    while budget > 0 and at <= S.count do
      local from
      text, from, to = Items.NameSpan(at, text, to)
      if S.level == 0 and text and to >= from then
        S.m = S.m + 1
        order[S.m], key[at] = at, Code(text, from, to, 0)
      elseif S.level > 0 and key[at] == NEED then
        key[at] = Code(text, from, to, skip)
      end
      at, budget = at + 1, budget - 1
    end
    S.at, S.text, S.to = at, text, to
    return at > S.count
  end
  local seg, at = S.seg, S.at
  while budget > 0 and seg <= S.segCount do
    local lo, hi = S.segs[seg * 2 - 1], S.segs[seg * 2]
    at = at < lo and lo or at
    while budget > 0 and at <= hi do
      local item = order[at]
      local text, from, to = Items.NameSpan(item)
      key[item] = Code(text, from, to, skip)
      at, budget = at + 1, budget - 1
    end
    if at > hi then
      seg = seg + 1
    end
  end
  S.seg, S.at = seg, at
  return seg > S.segCount
end

-- Moves up to `budget` places of the merge sort of the segment under way; true once it is sorted (in S.order).
local function Merge(budget)
  local key, src, dst = S.key, S.src, S.dst
  local i, iEnd, j, jEnd, k = S.i, S.iEnd, S.j, S.jEnd, S.k
  while budget > 0 do
    if k > jEnd then
      if S.pair > S.hi then
        S.width, src, dst = S.width * 2, dst, src
        S.src, S.dst = src, dst
        if S.width > S.hi - S.lo then
          for at = S.lo, S.hi do
            S.order[at] = src[at]
          end
          return true
        end
        S.pair = S.lo
      end
      i, k = S.pair, S.pair
      iEnd = i + S.width - 1 < S.hi and i + S.width - 1 or S.hi
      j, jEnd = iEnd + 1, i + 2 * S.width - 1 < S.hi and i + 2 * S.width - 1 or S.hi
      S.pair = jEnd + 1
    end
    while budget > 0 and k <= jEnd do
      local first
      if i > iEnd then
        first = false
      elseif j > jEnd then
        first = true
      else
        local a, b = src[i], src[j]
        local ka, kb = key[a], key[b]
        first = ka < kb or ka == kb and a < b
      end
      if first then
        dst[k], i = src[i], i + 1
      else
        dst[k], j = src[j], j + 1
      end
      k, budget = k + 1, budget - 1
    end
  end
  S.i, S.iEnd, S.j, S.jEnd, S.k = i, iEnd, j, jEnd, k
  return false
end

-- A run whose names end within the level: put in order by its names, compared in place (it is in item order
-- already, so names that are one stay so), and each name equal to the one before it marked to share its rank.
local function Ended(lo, hi)
  local order, same = S.order, S.same
  for at = lo + 1, hi do
    local item, to = order[at], at - 1
    while to >= lo and Compare(item, order[to]) < 0 do
      order[to + 1], to = order[to], to - 1
    end
    order[to + 1] = item
  end
  for at = lo + 1, hi do
    if Compare(order[at - 1], order[at]) == 0 then
      same[order[at]] = true
    end
  end
end

-- The runs of equal codes in the sorted segment: a run that ends is put in order now, one that goes on is a
-- segment of the next level.
local function Runs(lo, hi)
  local key, order = S.key, S.order
  local at = lo
  while at <= hi do
    local code, to = key[order[at]], at
    while to < hi and key[order[to + 1]] == code do
      to = to + 1
    end
    if to > at then
      if code % BASE == 0 then
        Ended(at, to)
      else
        S.nextCount = S.nextCount + 1
        S.next[S.nextCount * 2 - 1], S.next[S.nextCount * 2] = at, to
        for p = at, to do
          key[order[p]] = NEED
        end
        S.members = S.members + to - at + 1
      end
    end
    at = to + 1
  end
end

-- Phase 2: the level's segments sorted, a piece at a time; true once the last is sorted and its runs found.
local function Sort(budget)
  while S.seg <= S.segCount do
    if not S.lo then
      S.lo, S.hi = S.segs[S.seg * 2 - 1], S.segs[S.seg * 2]
      S.width, S.pair, S.src, S.dst, S.k, S.jEnd = 1, S.lo, S.order, S.buf, 1, 0
    end
    if not Merge(budget) then
      return false
    end
    Runs(S.lo, S.hi)
    S.lo, S.seg, budget = nil, S.seg + 1, budget - (S.hi - S.lo + 1)
    if budget <= 0 then
      return false
    end
  end
  return true
end

-- Phase 3: the ranks, written from the list, GAP apart (items of one name one rank) into new pages, which take the
-- place of those before once whole.
local function Ranks(budget)
  local order, same = S.order, S.same
  local at, r = S.at, S.r or 0
  while budget > 0 and at <= S.m do
    local item = order[at]
    if not same[item] then
      r = r + GAP
    end
    Pages.Set(S.rank, item, r)
    at, budget = at + 1, budget - 1
  end
  S.at, S.r = at, r
  return at > S.m
end

-- The spacing anew: the list and the items placed since, merged by their ranks into one list (an item of the rank
-- of the one before it shares its rank), then the ranks written from it as at the making.
local function ByRank(a, b)
  return Pages.Get(rank, a) < Pages.Get(rank, b)
end

local function Respace(budget)
  if not S.merged then
    S.merged, S.i, S.j, S.mOld = {}, 1, 1, S.m
    table.sort(S.fresh, ByRank)
  end
  local merged, fresh, i, j = S.merged, S.fresh, S.i, S.j
  while budget > 0 and (i <= S.mOld or j <= #fresh) do
    local item
    if j > #fresh or i <= S.mOld and Pages.Get(rank, order[i]) <= Pages.Get(rank, fresh[j]) then
      item, i = order[i], i + 1
    else
      item, j = fresh[j], j + 1
    end
    local k = #merged
    if k > 0 and Pages.Get(rank, merged[k]) == Pages.Get(rank, item) then
      S.same[item] = true
    end
    merged[k + 1], budget = item, budget - 1
  end
  S.i, S.j = i, j
  if i <= S.mOld or j <= #fresh then
    return false
  end
  S.order, S.m = merged, #merged
  return true
end

-- One piece of the making: true once it is whole.
local function Piece()
  if S.phase == "codes" then
    if Codes(LOOK) then
      if S.level == 0 then
        S.segCount, S.segs[1], S.segs[2] = S.m > 1 and 1 or 0, 1, S.m
      end
      S.phase, S.seg, S.at = "sort", 1, 1
    end
  elseif S.phase == "sort" or S.phase == "respace" then
    if S.phase == "respace" and Respace(LOOK) or S.phase == "sort" and Sort(LOOK) then
      if S.nextCount > 0 then
        S.segs, S.next, S.segCount, S.nextCount = S.next, S.segs, S.nextCount, 0
        S.level, S.phase, S.seg, S.at, S.text = S.level + 1, "codes", 1, 1, nil
        S.walk, S.members = S.members * 8 > S.count, 0
      else
        S.phase, S.at, S.rank = "ranks", 1, Pages.New()
        Pages.Set(S.rank, S.count, 0)
      end
    end
  elseif Ranks(LOOK) then
    return true
  end
  return false
end

-- A newcomer's place: a search of the list by name for its neighbours, narrowed by the items placed since the list
-- was made, and the rank half way between theirs; one number written. Where its gap is under 1 the next reading by
-- name spaces every rank anew first (the half way stands meanwhile: a double holds it exactly).
local function Place(item)
  local lo, hi = 1, m
  while lo <= hi do
    local mid = floor((lo + hi) / 2)
    if Compare(order[mid], item) <= 0 then
      lo = mid + 1
    else
      hi = mid - 1
    end
  end
  local below = lo > 1 and Pages.Get(rank, order[lo - 1]) or 0
  local above = lo <= m and Pages.Get(rank, order[lo]) or (m + 1) * GAP + GAP
  for i = 1, #fresh do
    local r = freshRank[i]
    if r > below and r < above then
      local c = Compare(fresh[i], item)
      if c <= 0 then
        below = r
      else
        above = r
      end
    end
  end
  fresh[#fresh + 1] = item
  local r = below == (lo > 1 and Pages.Get(rank, order[lo - 1]) or -1) and Compare(order[lo - 1], item) == 0
    and below or (below + above) / 2
  due = due or above - below < 2
  freshRank[#fresh] = r
  Pages.Set(rank, item, r)
  return r
end

-- The item's rank, an item named since the ranks were made placed now: 0 for one with no name, or before the first
-- making.
function NameOrder.Place(item)
  local r = NameOrder.Rank(item)
  if r == 0 and rank and Items.Named(item) then
    return Place(item)
  end
  return r
end

local function Said()
  said = true
  local heap = Collector.Heap()
  Log.Add("engine N04", "the name order: %.0f item(s) ranked by name, %.0f with no name, in %.0f ms and %.0f piece(s) " ..
    "of work; %.0f level(s) of codes; the heap %s", S.m, S.count - S.m, Clock.Ms() - S.startMs, S.pieces + 1, S.level + 1,
    heap and S.heap and string.format("%+.0f KB over it", (heap - S.heap) * 1024) or "unread")
end

-- The next piece: the making or the spacing anew under way, begun where due; else the next item named since.
-- False where nothing is left to do.
local function Next()
  if not S and not rank then
    S = Begin()
    S.count = cap and cap < S.count and cap or S.count
  elseif not S and (due or #fresh > FRESH_MOST) then
    S = Begin()
    S.phase, S.fresh, S.m, S.count, fresh, freshRank, due = "respace", fresh, m, Pages.Count(rank), {}, {}, false
  end
  if S then
    if Piece() then
      local since = fresh
      rank, built, order, m, fresh, freshRank = S.rank, built > S.count and built or S.count, S.order, S.m, {}, {}
      if not said then
        Said()
      end
      S = nil
      for i = 1, #since do
        Place(since[i])        -- (placed during the spacing anew: placed again in the new ranks)
      end
    else
      S.pieces = S.pieces + 1
    end
    return true
  elseif built < (cap or Items.Count()) then
    built = built + 1
    NameOrder.Place(built)
    return true
  end
  return false
end

function NameOrder.Make(deadlineMs)
  while Next() do
    if Clock.Ms() >= deadlineMs then
      return false
    end
  end
  return true
end

-- As at a UI load: no ranks, nothing under way. `upTo`: the ranks reach only the items up to it until a call with
-- `keep` lifts it and keeps them, so that the yardstick can time the placing of the rest.
function NameOrder.Reset(upTo, keep)
  if not keep then
    rank, built, said, S, order, m, fresh, freshRank, due = nil, 0, false, nil, nil, 0, {}, {}, false
  end
  cap = upTo
end

GM.NameOrder = NameOrder
