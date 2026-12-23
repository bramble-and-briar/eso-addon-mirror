-- Chance: the chance a listing found gone was a sale, worked out again whenever its item is made, from the facts as
-- they stand (James, 2026-12-18: "logically determining a sale happened is one of the metrics we need, as is at
-- what time"). Nothing is kept of it: a later read of any trader changes the facts, the item is made again, and
-- every going of it is judged again, so the order a district's traders are read in changes nothing.
--
-- THE RULE IN WORDS
--   When        a going's moment is spread evenly over its gap: from when it was last seen standing to when it
--               was found gone. The gap's middles of K equal slices stand for it.
--   Copies      the other listings of its item and kind, each a standing listing or another going.
--   Up          the chance a copy was up at a moment t: 0 before its put-up and from its end; a standing one 1
--               while it was seen, after that the still-there measure (facts/Still.Of, the one every page reads);
--               a gone one 1 before its own gap, 0 after it, and in between the share of its gap still to come
--               (its moment spread evenly too). Was: the chance it was up at some moment of the going's gap up to
--               t, which is its up at the gap's start or at its put-up, the later.
--   Its rivals  the copies asking less for one at another trader of its district (every district, the going's own
--               and its copies', read at its day's moment, below; a trader standing alone has no district and no
--               rival).
--   Situation   at the going's moment, exactly one of
--                 STOOD     a rival was up when it went                  1 - prod(1 - up)
--                 TOGETHER  rivals were up in its gap, all gone by then  prod(1 - up) - prod(1 - was)
--                 NONE      no rival was up in its gap before it went    prod(1 - was)
--               rivals taken as independent at a given moment, each averaged over the K moments.
--   Band        its price for one against the median price for one of every other copy, each weighed by its up
--               at its day's moment (the market as it stood that day): under half of it, up to it, up to twice it,
--               over twice it, or none up (the bands facts/Beside keeps, worked out here from the facts as they
--               stand).
--   Its day's moment   the middle of the day its gap's middle fell in, kept inside the trader week its gap's middle
--               fell in (In.weekAt), so every district a going is judged by is of the one week it went in.
--   The chance  the sum over the three situations of its share times the rate of its cell (how it went, the
--               situation, its band): rate = (sold + parent) / (known + 1), where sold and known are what his own
--               traders' goings filled the cell with (engine/SaleRates, the guilds' histories telling which sold),
--               and parent the same over the cell's every band, (sold + p0) / (known + 1); p0 is FREE 1, the others
--               0 (what Sold/Day counts) and 1 the add-on's one sale's doubt (Price's DOUBT). So a thin cell leans on
--               its situation's whole count, and each moves to the measured share as its count grows.
--   Nothing known   where his traders gave no going of its how a known fate (a player with no guild history, or
--               none yet), the chance is the rule as it stood before any was measured (James, 2026-12-18: "a
--               player with no own-guild history gets no adjustment"): FREE, its clear digit in ninths (Gone.Clear,
--               written as it went), the others 0.
--
--   Chance.Measured(In) -> true or false          whether any cell holds a known going (else nothing is judged)
--   Chance.Judge(In)                              works out every going's situation and band, once a making
--   Chance.Pass(In, Out, budget, first) -> true or false     the same a piece at a time (engine/rule/Passes' `step`);
--                                                 over at once where nothing is measured
--   Chance.Situations(g) -> stood, together, none, band     going g's, as the last Judge left them; the three
--                                                 sum to 1
--   Chance.Visits() -> n                          the copies the last Judge weighed: its work, beside the facts'
--                                                 count, for the index's size of a making
--   Chance.Of(In, g) -> 0 to 1                    its chance of having been a sale (from the last Judge where its how
--                                                 has a known going); 0 for one he bought
--   Chance.Rate(how, situation, band, sold, known) -> 0 to 1   a cell's rate, as above, over cells laid out by
--                                                 Chance.Cell
--   Chance.Cell(how, situation, band) -> 1 to Chance.CELLS     a cell's place in In.chanceSold and In.chanceKnown
--   Chance.STOOD, Chance.TOGETHER, Chance.NONE    the situations, 1 to 3;  Chance.BANDS 5 (UNDER_HALF, UNDER,
--                                                 OVER, OVER_TWICE, NONE_UP, 1 to 5)
--
-- In's fields it reads, beside the going's own: listingKind, listingTrader, listingEach, listingEnds, listingAge;
-- goingKind, goingTrader, goingEach, goingTime, goingWindow, goingPut, goingHow, goingClear (nothing
-- known only); districtAt(trader, time), weekAt(time); chanceSold, chanceKnown.
--
-- What it costs. Judged one going at a time against every copy, an item of 1,000 listings and 600 goings of one kind
-- took 124 ms on the Mac (the console some 13 times that; Tempering Alloy had 847 listings and 1,473 goings on his,
-- console.log 132767). So the copies are put in order of kind and price once a making, and the goings in order of kind,
-- day and week: the copies of a kind up that day (their weight at its moment, their district) are worked out once for
-- all its goings of that day; a going's band is then three searches in the day's running weight, and its rivals the
-- cheaper end of the day's copies, read from the cheapest up until one stood through its whole gap. It is still over
-- half of what such an item's making takes, so it is a pass that can be left half way (engine/rule/Passes): each day's
-- walk of the copies, and between two goings. Nothing is made: every list is an array by position, kept and filled again.
local GM = GuildMarket
local Evidence = GM.Evidence
local Still = GM.Still
local Sorted = GM.Sorted

local Chance = {}

Chance.STOOD, Chance.TOGETHER, Chance.NONE = 1, 2, 3
Chance.UNDER_HALF, Chance.UNDER, Chance.OVER, Chance.OVER_TWICE, Chance.NONE_UP = 1, 2, 3, 4, 5
Chance.BANDS = 5
Chance.CELLS = 4 * 3 * Chance.BANDS

local FREE, BOTH = Evidence.WENT_FREE, Evidence.WENT_BOTH
local BANDS = Chance.BANDS
local LISTING_S = Evidence.LISTING_S
local DAY = 86400
local floor, ceil, huge = math.floor, math.ceil, math.huge
local K = 8                     -- moments a gap is read at: the middles of 8 equal slices (a resolution, a definition)
local DOUBT = 1                 -- one sale's doubt, as Price's DOUBT
local P0 = { [FREE] = 1, [FREE + 1] = 0, [FREE + 2] = 0, [BOTH] = 0 }   -- the chance with nothing known (above)

-- The item's copies by position (listings, then goings: a copy past In.listings is a gone one, its going's place what it
-- is past them): kind, price for one, put-up, end (a gone one: found gone), last seen (a gone one: its gap's start),
-- trader.
local cKind, cEach, cPut, cEnds, cSeen, cTrader = {}, {}, {}, {}, {}, {}
local listings, copies = 0, 0             -- how many copies are listings; how many there are
local order = {}                          -- copies by kind, then price
local gOrder, gWhen = {}, {}              -- goings by kind, then by their gap's middle: its day x WEEKS less its week
local WEEKS = 1024                        -- (weeks back: more than any going is kept)
local visits = 0
-- A day's copies of the kind, in order of price: the copy, the running weight of their up at the day's middle, and its
-- district then (-1 until a going asks it).
local qC, qCum, qPlace = {}, { [0] = 0 }, {}
local q = 0
-- The rivals of the going under way, its copies' places.
local rival, rivals = {}, 0
-- What Judge left, by going.
local oStood, oTogether, oNone, oBand = {}, {}, {}, {}

function Chance.Cell(how, situation, band)
  return ((how - FREE) * 3 + situation - 1) * BANDS + band
end

function Chance.Rate(how, situation, band, sold, known)
  local first = Chance.Cell(how, situation, 1)
  local allSold, allKnown = 0, 0
  for c = first, first + BANDS - 1 do
    allSold, allKnown = allSold + sold[c], allKnown + known[c]
  end
  local parent = (allSold + DOUBT * P0[how]) / (allKnown + DOUBT)
  local c = first + band - 1
  return (sold[c] + DOUBT * parent) / (known[c] + DOUBT)
end

function Chance.Measured(In)
  local known = In.chanceKnown
  for c = 1, Chance.CELLS do
    if known[c] > 0 then
      return true
    end
  end
  return false
end

-- The chance a copy was up at t (above).
local function UpAt(c, t)
  if t < cPut[c] or t >= cEnds[c] then
    return 0
  end
  if c > listings then
    if t <= cSeen[c] then
      return 1
    end
    return (cEnds[c] - t) / (cEnds[c] - cSeen[c])
  end
  return Still.Of(cPut[c], cSeen[c], t)
end

local function Was(c, t, from)
  local put = cPut[c]
  if put > t then
    return 0
  end
  return UpAt(c, put > from and put or from)
end

-- The first place in `order` of a copy of `kind` (or past the last).
local function KindAt(kind)
  local lo, hi = 1, copies
  while lo <= hi do
    local mid = floor((lo + hi) / 2)
    if cKind[order[mid]] < kind then
      lo = mid + 1
    else
      hi = mid - 1
    end
  end
  return lo
end

-- The copies order[p] on of the kind up at some moment from `from` to `to` into the q arrays, weighed at `mid`, about
-- `budget` of them walked. The place it goes on from; nothing once the kind is walked.
local function Day(p, kind, from, to, mid, budget)
  local n, sum, last = q, qCum[q], p + budget - 1 < copies and p + budget - 1 or copies
  local walked = p
  while p <= last do
    local c = order[p]
    if cKind[c] ~= kind then
      break
    end
    local put, ends = cPut[c], cEnds[c]
    if put <= to and ends > from then
      if mid >= put and mid < ends then              -- (UpAt(c, mid), written out: it is asked of every copy, every day)
        local seen = cSeen[c]
        if mid <= seen then
          sum = sum + 1
        elseif c > listings then
          sum = sum + (ends - mid) / (ends - seen)
        else
          sum = sum + Still.Of(put, seen, mid)
        end
      end
      n = n + 1
      qC[n], qCum[n], qPlace[n] = c, sum, -1
    end
    p = p + 1
  end
  q, visits = n, visits + p - walked
  return p > last and last < copies and p or nil
end

-- The weight up of the day's copies asking less than x for one.
local function Under(x)
  local lo, hi = 1, q
  while lo <= hi do
    local mid = floor((lo + hi) / 2)
    if cEach[qC[mid]] < x then
      lo = mid + 1
    else
      hi = mid - 1
    end
  end
  return qCum[lo - 1]
end

-- The going that is copy c against the day's copies weighed at `mid`: its band, its rivals into the r arrays, whether one
-- stood through its whole gap, and how many of the day's copies it looked at.
local function Going(In, c, mid)
  local each, trader = cEach[c], cTrader[c]
  local place = In.districtAt(trader, mid)
  local own = UpAt(c, mid)
  local total = qCum[q] - own
  local half = total / 2
  local band = total <= 0 and Chance.NONE_UP or Under(2 * each) - own < half and Chance.UNDER_HALF
    or Under(each) < half and Chance.UNDER or Under(each / 2) < half and Chance.OVER or Chance.OVER_TWICE
  rivals = 0
  if place == 0 then
    return band, false, 0
  end
  local from, to, at = cSeen[c], cEnds[c], In.districtAt
  for k = 1, q do
    local r = qC[k]
    if cEach[r] >= each then
      return band, false, k
    end
    if cTrader[r] ~= trader and cPut[r] <= to and cEnds[r] > from then
      if qPlace[k] < 0 then
        qPlace[k] = at(cTrader[r], mid)       -- (its district that day, asked once a day)
      end
      if qPlace[k] == place then
        if cPut[r] <= from and cSeen[r] >= to and cEnds[r] > to then
          return band, true, k
        end
        rivals = rivals + 1
        rival[rivals] = r
      end
    end
  end
  return band, false, q
end

-- The situation of the going under way from its rivals, over the K moments of its gap.
local function Situation(from, to)
  if rivals == 0 then
    return 0, 0, 1
  end
  local points = to > from and K or 1
  local stood, none = 0, 0
  for k = 1, points do
    local t = points == 1 and to or from + (k - 0.5) * (to - from) / points
    local notUp, notWas = 1, 1
    for r = 1, rivals do
      notUp = notUp * (1 - UpAt(rival[r], t))
      if notUp == 0 then
        break                   -- a rival surely up: stood at this moment, and was is at least up (none 0)
      end
    end
    for r = 1, notUp > 0 and rivals or 0 do
      notWas = notWas * (1 - Was(rival[r], t, from))
      if notWas == 0 then
        break
      end
    end
    stood, none = stood + 1 - notUp, none + (notUp > 0 and notWas or 0)
  end
  stood, none = stood / points, none / points
  local together = 1 - stood - none
  return stood, together > 0 and together or 0, none
end

-- What Chance.Pass goes on from: its stage, the next place in it, and of the day under way the goings gOrder[dayAt] to
-- gOrder[dayLast], their kind, its middle, and the stretch their gaps and its middle lie in.
local stage, at = 1, 1
local dayAt, dayLast, dayKind, dayMid, dayFrom, dayTo = 1, 0, 0, 0, 0, 0

local STAGES = {}

STAGES[1] = function(In, budget)             -- the standing copies
  local last = at + budget - 1 < In.listings and at + budget - 1 or In.listings
  for c = at, last do
    local ends = In.listingEnds[c]
    local put = ends - LISTING_S
    cKind[c], cEach[c], cPut[c], cEnds[c] = In.listingKind[c], In.listingEach[c], put, ends
    cSeen[c], cTrader[c] = put + In.listingAge[c], In.listingTrader[c]
  end
  at = last + 1
  return last == In.listings
end

STAGES[2] = function(In, budget)             -- the gone ones
  local last = at + budget - 1 < In.goings and at + budget - 1 or In.goings
  for g = at, last do
    local c, to = listings + g, In.goingTime[g]
    local from = to - In.goingWindow[g]
    cKind[c], cEach[c], cPut[c], cEnds[c] = In.goingKind[g], In.goingEach[g], In.goingPut[g], to
    cSeen[c], cTrader[c] = from, In.goingTrader[g]
    gWhen[g] = floor((from + to) / 2 / DAY) * WEEKS - (In.weekAt((from + to) / 2))
  end
  at = last + 1
  if last < In.goings then
    return false
  end
  copies = listings + last
  Sorted.Begin(order, copies, cKind, cEach)
  return true
end

STAGES[3] = function(In, budget)
  if Sorted.Piece(budget) then
    Sorted.Begin(gOrder, In.goings, In.goingKind, gWhen)
    return true
  end
  return false
end

STAGES[4] = function(_, budget)
  return Sorted.Piece(budget)
end

-- The next day's goings found, from gOrder[at] on: of one kind, day and week.
STAGES[5] = function(In)
  local first, last = gOrder[at], at
  local kind, when, from, to = In.goingKind[first], gWhen[first], cSeen[listings + first], cEnds[listings + first]
  local middle = (from + to) / 2
  while last < In.goings and gWhen[gOrder[last + 1]] == when and In.goingKind[gOrder[last + 1]] == kind do
    last = last + 1
    local c = listings + gOrder[last]
    from, to = cSeen[c] < from and cSeen[c] or from, cEnds[c] > to and cEnds[c] or to
  end
  local _, weekFrom, weekTo = In.weekAt(middle)
  local mid = (ceil(when / WEEKS) + 0.5) * DAY
  mid = mid < weekFrom and weekFrom or mid >= weekTo and weekTo - 1 or mid
  dayAt, dayLast, dayKind, dayMid = at, last, kind, mid
  dayFrom, dayTo = from < mid and from or mid, to > mid and to or mid
  q, at = 0, KindAt(kind)
  return true
end

STAGES[6] = function(_, budget)              -- its copies
  at = Day(at, dayKind, dayFrom, dayTo, dayMid, budget)
  return at == nil
end

STAGES[7] = function(In, budget)             -- its goings
  while dayAt <= dayLast do
    local g = gOrder[dayAt]
    local c = listings + g
    local band, through, looked = Going(In, c, dayMid)
    oBand[g] = band
    if through then
      oStood[g], oTogether[g], oNone[g] = 1, 0, 0
    else
      oStood[g], oTogether[g], oNone[g] = Situation(cSeen[c], cEnds[c])
      looked = looked + rivals * K
    end
    dayAt, budget = dayAt + 1, budget - 8 - looked
    if budget <= 0 then
      break
    end
  end
  return dayAt > dayLast
end

function Chance.Pass(In, _, budget, first)
  if first then
    if not Chance.Measured(In) then
      return true
    end
    stage, at, listings, visits = 1, 1, In.listings, 0
  end
  if In.goings == 0 then
    return true                              -- (nothing to judge)
  end
  if STAGES[stage](In, budget) then
    if stage == 7 then
      stage, at = 5, dayLast + 1             -- (the next day's)
    elseif stage < 5 then
      stage, at = stage + 1, 1
    else
      stage = stage + 1                      -- (a day found says where its kind's copies begin)
    end
  end
  return stage == 5 and at > In.goings
end

function Chance.Judge(In)
  stage, at, listings, visits = 1, 1, In.listings, 0
  while not Chance.Pass(In, nil, huge, false) do end
end

function Chance.Visits()
  return visits
end

function Chance.Situations(g)
  return oStood[g], oTogether[g], oNone[g], oBand[g]
end

function Chance.Of(In, g)
  local how = In.goingHow[g]
  if how < FREE or how > BOTH then
    return 0
  end
  local sold, known = In.chanceSold, In.chanceKnown
  local first, any = Chance.Cell(how, 1, 1), 0
  for c = first, first + 3 * BANDS - 1 do
    any = any + known[c]
  end
  if any <= 0 then
    return how == FREE and In.goingClear[g] / 9 or 0
  end
  local band = oBand[g]
  local R = Chance.Rate
  return oStood[g] * R(how, 1, band, sold, known) + oTogether[g] * R(how, 2, band, sold, known)
    + oNone[g] * R(how, 3, band, sold, known)
end

GM.Chance = Chance
