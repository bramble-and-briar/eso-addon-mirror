-- ReadKnown: what the read open (facts/Reads) knows, shared with its end (facts/ReadEnd): the read's plain values
-- and the known set, each listing by its place. Nothing of it is saved.
--
--   ReadKnown.r                 the read's plain values (facts/Reads sets them as a read begins; its header and
--                               facts/ReadEnd's say what each means). r.before is how many listings were known as the
--                               read began (the first places), r.counted how many of those its line counts
--   ReadKnown.Begin()           empties the known set, its room kept for the next read
--   ReadKnown.Know(item, kind, stack, price, hour, seller, state) -> place    adds one listing to it: its end in hours,
--                               its seller by the place at the trader
--   ReadKnown.Of(i) -> item, kind, stack, price, seller    known listing i
--   ReadKnown.State(i) -> state, hour    where it stands, and its end
--   ReadKnown.Be(i, state)      it stands so from now on. r.moves counts these: while it stands still, so does the set
--   ReadKnown.Due(n, after, lapse) -> due, lapsed
--                               of the first n listings, each UNSEEN one that ends after hour `after` (nil: any) becomes
--                               LAPSED where its end is no later than hour `lapse`, else DUE; how many of each
--   ReadKnown.First(item) -> i or nothing    the known listing of the item added last
--   ReadKnown.Next(i, item) -> i or nothing  the one of the same item added before it
--   ReadKnown.UNSEEN, STAYED, NEW, PAIRED, TAKEN, LAPSED, SHOWN_BEFORE, DUE
--                               a known listing's states (facts/Reads' header says how each comes; DUE: inside the
--                               scope of a read ending, not shown, to be told apart by its end's steps)
--   ReadKnown.List(item) -> true    notes the item as one in the trader's list; true where it was not
--   ReadKnown.placeOf, .sellerAt, .toGather, .newItems
--                               by a seller's number, its place at the trader; by a place, its seller's number; the items
--                               to gather (at a whole read's end, its standing items); the items the page under way added
--   ReadKnown.Like(least, item, kind, stack, price, seller, state, hour) -> place or nothing
--                               the known listing in that state that is the one of those facts by Listings.Match,
--                               at the grade `least` or better: the best grade, then the nearest end
--   ReadKnown.Kin(i, item, kind) -> i, state, hour, each, seller
--                               the known listing of that item and kind added before listing i (the one added last where
--                               i is nil), its price for one with it; nothing where there is none
--   ReadKnown.ListNone()        no item is noted as one in the trader's list
--   ReadKnown.Listed(page, out) -> n    the items noted, a page at a time (1 to ReadKnown.ListPages()) and in rising
--                               order, page by page and in each: put into `out`, and how many
--   ReadKnown.Empty(t)          empties a table in place
--
-- A trader's five or six thousand listings are known at once, so one is three whole numbers under 2^53 in `Pages`, each
-- field as wide as its saved digits allow (facts/Listings). From the lowest field up:
--   goods   item 2^20 . price 2^33
--   terms   kind 2^13 . stack 2^13 . seller 2^13
--   stands  state 8 . end 2^20 (hours since 2026) . the place added before it in its bucket 2^25
-- An item's bucket is its number modulo BUCKETS: a chain from the listing added last to the first, its item's and a few
-- others'. A table by item would cost the console as much as the listings themselves.
local GM = GuildMarket
local Pages = GM.Pages
local Saved = GM.Saved
local Listings = GM.Listings

local ReadKnown = {}

local Match, Better = Listings.Match, Listings.Better
local Get, Set, SIZE = Pages.Get, Pages.Set, Pages.SIZE
local floor, ceil = math.floor, math.ceil

ReadKnown.UNSEEN, ReadKnown.STAYED, ReadKnown.NEW, ReadKnown.PAIRED, ReadKnown.TAKEN, ReadKnown.LAPSED,
  ReadKnown.SHOWN_BEFORE, ReadKnown.DUE = 0, 1, 2, 3, 4, 5, 6, 7

local ITEMS, FIELD, STATES, HOURS = 2 ^ 20, 2 ^ 13, 8, 2 ^ 20
local BUCKETS = 2048
local BITS = 30                       -- items a number of `inList` holds
local LIST_PAGE = 16                  -- numbers of `inList` a page of ReadKnown.Listed is: 480 items' marks

-- The read that is open: `r` holds its plain values, the arrays below what it knows.
local r = { open = false, kept = false, number = 0, known = 0, moves = 0, depth = 0, all = false }     -- kept: ended not whole, it may be opened again (Reads.Again)
local goods, terms, stands = Pages.New(), Pages.New(), Pages.New()
local buckets, inList = Pages.New(), Pages.New()

ReadKnown.r = r
ReadKnown.placeOf, ReadKnown.toGather, ReadKnown.newItems, ReadKnown.sellerAt = {}, {}, {}, {}

function ReadKnown.Empty(t)
  for k in pairs(t) do
    t[k] = nil
  end
end

function ReadKnown.Begin()
  for i = 1, r.known do
    Set(buckets, Get(goods, i) % ITEMS % BUCKETS + 1, 0)
  end
  r.known = 0
  ReadKnown.ListNone()
end

function ReadKnown.ListNone()
  for p = 1, Pages.PageCount(inList) do
    local page = inList[p]
    for k = 1, page and SIZE or 0 do
      page[k] = 0
    end
  end
end

function ReadKnown.Know(item, kind, stack, price, hour, seller, state)
  local n, bucket = r.known + 1, item % BUCKETS + 1
  r.known = n
  Set(goods, n, item + price * ITEMS)
  Set(terms, n, kind + (stack + seller * FIELD) * FIELD)
  Set(stands, n, state + (hour + (Get(buckets, bucket) or 0) * HOURS) * STATES)
  Set(buckets, bucket, n)
  return n
end

function ReadKnown.Of(i)
  local a, b = Get(goods, i), Get(terms, i)
  return a % ITEMS, b % FIELD, floor(b / FIELD) % FIELD, floor(a / ITEMS), floor(b / (FIELD * FIELD))
end

function ReadKnown.State(i)
  local c = Get(stands, i)
  return c % STATES, floor(c / STATES) % HOURS
end

function ReadKnown.Be(i, state)
  local c = Get(stands, i)
  Set(stands, i, c - c % STATES + state)
  r.moves = r.moves + 1
end

-- (A whole trader's listings in one step, so the pages are read with no call a listing.)
function ReadKnown.Due(n, after, lapse)
  local UNSEEN, LAPSED, DUE = ReadKnown.UNSEEN, ReadKnown.LAPSED, ReadKnown.DUE
  local due, lapsed = 0, 0
  for p = 1, ceil(n / SIZE) do
    local page = stands[p]
    for k = 1, p * SIZE <= n and SIZE or n - (p - 1) * SIZE do
      local c = page[k]
      if c % STATES == UNSEEN then
        local ends = (c - UNSEEN) / STATES % HOURS
        if ends <= lapse and not (after and ends <= after) then
          page[k], lapsed = c - UNSEEN + LAPSED, lapsed + 1
        elseif not after or ends > after then
          page[k], due = c - UNSEEN + DUE, due + 1
        end
      end
    end
  end
  return due, lapsed
end

-- The first listing of the item from place i down its bucket's chain, place i among them; nothing where there is none.
local function From(i, item)
  while i > 0 do
    if Get(goods, i) % ITEMS == item then
      return i
    end
    i = floor(Get(stands, i) / (STATES * HOURS))
  end
  return nil
end

function ReadKnown.First(item)
  return From(Get(buckets, item % BUCKETS + 1) or 0, item)
end

function ReadKnown.Next(i, item)
  return From(floor(Get(stands, i) / (STATES * HOURS)), item)
end

function ReadKnown.Kin(i, item, kind)
  if i then
    i = floor(Get(stands, i) / (STATES * HOURS))
  else
    i = Get(buckets, item % BUCKETS + 1) or 0
  end
  while i > 0 do
    local p, k = floor((i - 1) / SIZE) + 1, (i - 1) % SIZE + 1
    local a, b, c = goods[p][k], terms[p][k], stands[p][k]
    if a % ITEMS == item and b % FIELD == kind then
      return i, c % STATES, floor(c / STATES) % HOURS, floor(a / ITEMS) / (floor(b / FIELD) % FIELD), floor(b / (FIELD * FIELD))
    end
    i = floor(c / (STATES * HOURS))
  end
  return nil
end

function ReadKnown.ListPages()
  return ceil(Pages.Count(inList) / LIST_PAGE)
end

function ReadKnown.Listed(page, out)
  local n, from = 0, (page - 1) * LIST_PAGE
  for at = from + 1, math.min(from + LIST_PAGE, Pages.Count(inList)) do
    local marks, item = Get(inList, at), (at - 1) * BITS
    while marks > 0 do
      item = item + 1
      if marks % 2 == 1 then
        n = n + 1
        out[n] = item
        marks = marks - 1
      end
      marks = marks / 2
    end
  end
  return n
end

function ReadKnown.List(item)
  local at, bit = ceil(item / BITS), 2 ^ ((item - 1) % BITS)
  local marks = Get(inList, at) or 0
  if floor(marks / bit) % 2 == 1 then
    return false
  end
  Set(inList, at, marks + bit)
  return true
end

function ReadKnown.Like(least, item, kind, stack, price, seller, state, hour)
  local best, bestGrade, bestApart = nil, nil, 0
  local i = Get(buckets, item % BUCKETS + 1) or 0
  while i > 0 do                         -- (Next's walk and Of, with no call of either: a page asks this of each listing it shows)
    local p, k = floor((i - 1) / SIZE) + 1, (i - 1) % SIZE + 1
    local a, c = goods[p][k], stands[p][k]
    if c % STATES == state and a % ITEMS == item then
      local b = terms[p][k]
      local grade, apart = Match(item, kind, 0, stack, price, hour, seller, item, b % FIELD, 0, floor(b / FIELD) % FIELD,
        floor(a / ITEMS), floor(c / STATES) % HOURS, floor(b / (FIELD * FIELD)))      -- (one trader's listings, all of them)
      if grade >= least and Better(grade, apart, bestGrade, bestApart) then
        best, bestGrade, bestApart = i, grade, apart
      end
    end
    i = floor(c / (STATES * HOURS))
  end
  return best
end

GM.ReadKnown = ReadKnown
