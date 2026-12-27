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
--   Chance.Judge(In)                              works out every going's situation and band, once a making, into
--                                                 Evidence.Out
--   Chance.Pass(In, Out, budget, first) -> true or false     the same a piece at a time (engine/rule/Passes' `step`);
--                                                 over at once where nothing is measured
--   Chance.Situations(g) -> stood, together, none, band     going g's, as the last Judge left them; the three
--                                                 sum to 1
--   Chance.Visits() -> n                          the copies the last Judge weighed: its work, beside the facts'
--                                                 count, for the index's size of a making
--   Chance.Positions(In) -> n                     the positions it sorts: the longest engine/rule/Sorted's arrays get
--   Chance.Of(In, g) -> 0 to 1                    its chance of having been a sale (from the last Judge where its how
--                                                 has a known going); 0 for one he bought
--   Chance.Rate(how, situation, band, sold, known) -> 0 to 1   a cell's rate, as above, over cells laid out by
--                                                 Chance.Cell
--   Chance.Cell(how, situation, band) -> 1 to Chance.CELLS     a cell's place in In.chanceSold and In.chanceKnown
--   Chance.STOOD, Chance.TOGETHER, Chance.NONE    the situations, 1 to 3;  Chance.BANDS 5 (UNDER_HALF, UNDER,
--                                                 OVER, OVER_TWICE, NONE_UP, 1 to 5)
--
-- In's fields it reads: listingKind, listingTrader, listingEach, listingEnds, listingAge; goingKind, goingTrader,
-- goingEach, goingTime, goingWindow, goingPut, goingHow, goingClear (nothing known only); districtAt(trader, time), weekAt(time); chanceSold, chanceKnown.
--
-- What it costs. Judged one going at a time against every copy, an item of 1,000 listings and 600 goings of one kind
-- took 124 ms on the Mac (the console some 13 times that; Tempering Alloy had 847 listings and 1,473 goings on his,
-- console.log 132767). So the copies are put in order of kind and price once a making, and the goings in order of kind,
-- day and week: the copies of a kind up that day (their weight at its moment, their district) are worked out once for
-- all its goings of that day; a going's band is then three searches in the day's running weight, and its rivals the
-- cheaper end of the day's copies, read from the cheapest up until one stood through its whole gap. It is still over
-- half of what such an item's making takes, so it is a pass that can be left half way (engine/rule/Passes): each day's
-- walk of the copies, and between two goings. Nothing is made: every list is an array by position, kept and filled again,
-- and none is this file's own but two short ones by trader: what a copy is stands in In's arrays and is read there, and
-- its order and its day's lists stand in Sorted's four, which Price fills again once the goings are judged.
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

-- The item's copies: c is standing listing c up to `listings`, past them the going c - listings. In's arrays, named here as
-- a judging begins: of a listing its end, the age it was last seen at, its trader and kind; of a going its time, window,
-- put-up, trader and kind.
local listings, copies = 0, 0             -- how many copies are listings; how many there are
local lEnds, lAge, lTrader, lKind, gTime, gWindow, gPut, gTrader, gKind
-- One sort puts in order the copies by kind, then price for one, and past them the goings a second time (going g at place
-- `copies` + g, its kind PAST higher) by kind, then when: their gap's middle, its day x WEEKS less its week. So
-- order[1..copies] are the copies, order[copies + 1 ..] the goings by kind, day and week.
local order, first, price = Sorted.order, Sorted.first, Sorted.second     -- (price[c]; past the copies, a going's when)
local PAST = 2 ^ 20                       -- (more than an item has kinds)
local WEEKS = 1024                        -- (weeks back: more than any going is kept)
local visits = 0
-- A day's copies of the kind, in order of price: the copy, and the running weight of their up at the day's middle. The
-- sort is over by then, so they stand in its spare array and in that of the kinds.
local qC, qCum = Sorted.spare, first
local q = 0
-- The district a trader stood in at the middle of the day under way, asked once a day: `placeDay` holds the day it was
-- asked for, the days counted on from one judging to the next.
local placeDay, placeOf, days = {}, {}, 0
-- The rivals of the going under way, its copies' places.
local rival, rivals = {}, 0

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

-- When listing c was last seen standing, its put-up handed in.
local function SeenOf(c, put)
  local age = lAge[c]
  return age > 0 and put + age or put
end

-- The chance a copy was up at t (above).
local function UpAt(c, t)
  if c <= listings then
    local ends = lEnds[c]
    local put = ends - LISTING_S
    if t < put or t >= ends then
      return 0
    end
    return Still.Of(put, SeenOf(c, put), t)
  end
  c = c - listings
  local ends = gTime[c]
  if t < gPut[c] or t >= ends then
    return 0
  end
  local seen = ends - gWindow[c]
  if t <= seen then
    return 1
  end
  return (ends - t) / (ends - seen)
end

local function Was(c, t, from)
  local put = c <= listings and lEnds[c] - LISTING_S or gPut[c - listings]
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
    local c = order[mid]
    if (c <= listings and lKind[c] or gKind[c - listings]) < kind then
      lo = mid + 1
    else
      hi = mid - 1
    end
  end
  return lo
end

-- The copies order[p] to order[last] (one kind's) up at some moment from `from` to `to` into the q arrays, weighed at `mid`,
-- about `budget` of them walked. The place it goes on from; nothing once the kind is walked.
local function Day(p, last, from, to, mid, budget)
  local n, sum = q, q > 0 and qCum[q] or 0
  local stop = p + budget - 1 < last and p + budget - 1 or last
  for k = p, stop do
    local c = order[k]
    if c <= listings then                            -- (UpAt(c, mid), written out: it is asked of every copy, every day)
      local ends = lEnds[c]
      local put = ends - LISTING_S
      if put <= to and ends > from then
        if mid >= put and mid < ends then
          local seen = lAge[c] > 0 and put + lAge[c] or put
          sum = sum + (mid <= seen and 1 or Still.Of(put, seen, mid))
        end
        n = n + 1
        qC[n], qCum[n] = c, sum
      end
    else
      local ends, put = gTime[c - listings], gPut[c - listings]
      if put <= to and ends > from then
        if mid >= put and mid < ends then
          local seen = ends - gWindow[c - listings]
          sum = sum + (mid <= seen and 1 or (ends - mid) / (ends - seen))
        end
        n = n + 1
        qC[n], qCum[n] = c, sum
      end
    end
  end
  q, visits = n, visits + stop - p + 1
  return stop < last and stop + 1 or nil
end

-- The weight up of the day's copies asking less than x for one.
local function Under(x)
  local lo, hi = 1, q
  while lo <= hi do
    local mid = floor((lo + hi) / 2)
    if price[qC[mid]] < x then
      lo = mid + 1
    else
      hi = mid - 1
    end
  end
  return lo > 1 and qCum[lo - 1] or 0
end

-- The going g against the day's copies weighed at `mid`: its band, its rivals into `rival`, whether one stood through its
-- whole gap, and how many of the day's copies it looked at.
local function Going(In, g, mid)
  local each, trader, at = price[listings + g], gTrader[g], In.districtAt
  local place = at(trader, mid)
  local own = UpAt(listings + g, mid)
  local total = (q > 0 and qCum[q] or 0) - own
  local half = total / 2
  local band = total <= 0 and Chance.NONE_UP or Under(2 * each) - own < half and Chance.UNDER_HALF
    or Under(each) < half and Chance.UNDER or Under(each / 2) < half and Chance.OVER or Chance.OVER_TWICE
  rivals = 0
  if place == 0 then
    return band, false, 0
  end
  local to = gTime[g]
  local from = to - gWindow[g]
  for k = 1, q do
    local r = qC[k]
    if price[r] >= each then
      return band, false, k
    end
    local other, put, ends
    if r <= listings then
      other, ends = lTrader[r], lEnds[r]
      put = ends - LISTING_S
    else
      other, put, ends = gTrader[r - listings], gPut[r - listings], gTime[r - listings]
    end
    if other ~= trader and put <= to and ends > from then
      if placeDay[other] ~= days then
        placeDay[other], placeOf[other] = days, at(other, mid)
      end
      if placeOf[other] == place then
        if put <= from and ends > to and (r <= listings and SeenOf(r, put) or ends - gWindow[r - listings]) >= to then
          return band, true, k
        end
        rivals = rivals + 1
        rival[rivals] = r
      end
    end
  end
  return band, false, q
end

-- The situation of the going under way from its rivals, over the K moments of its gap: STOOD's share and NONE's.
local function Situation(from, to)
  if rivals == 0 then
    return 0, 1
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
  return stood / points, none / points
end

-- What Chance.Pass goes on from: its stage, the next place in it, and of the day under way the goings order[dayAt] to
-- order[dayLast], the last place of their kind's copies, its middle, and the stretch their gaps and its middle lie in.
local stage, at = 1, 1
local dayAt, dayLast, kindLast, dayMid, dayFrom, dayTo = 1, 0, 0, 0, 0, 0

function Chance.Positions(In)
  return In.listings + 2 * In.goings
end

local function Begin(In)
  stage, at, listings, copies, visits = 1, 1, In.listings, In.listings + In.goings, 0
  lEnds, lAge, lTrader, lKind = In.listingEnds, In.listingAge, In.listingTrader, In.listingKind
  gTime, gWindow, gPut, gTrader, gKind = In.goingTime, In.goingWindow, In.goingPut, In.goingTrader, In.goingKind
end

local STAGES = {}

STAGES[1] = function(In)                     -- room for all of it
  return Sorted.Room(Chance.Positions(In))
end

STAGES[2] = function(In, budget)             -- the standing copies
  local last = at + budget - 1 < listings and at + budget - 1 or listings
  for c = at, last do
    first[c], price[c] = lKind[c], In.listingEach[c]
  end
  at = last + 1
  return last == listings
end

STAGES[3] = function(In, budget)             -- the gone ones, and the goings by when
  local last = at + budget - 1 < In.goings and at + budget - 1 or In.goings
  for g = at, last do
    local c, to, kind = listings + g, gTime[g], gKind[g]
    local from = to - gWindow[g]
    first[c], price[c] = kind, In.goingEach[g]
    c = copies + g
    first[c], price[c] = kind + PAST, floor((from + to) / 2 / DAY) * WEEKS - (In.weekAt((from + to) / 2))
  end
  at = last + 1
  if last < In.goings then
    return false
  end
  Sorted.Begin(copies + last)
  return true
end

STAGES[4] = function(_, budget)
  if Sorted.Piece(budget) then
    at = copies + 1
    return true
  end
  return false
end

-- The next day's goings found, from order[at] on: of one kind, day and week.
STAGES[5] = function(In)
  local g, last, ends = order[at] - copies, at, copies + In.goings
  local kind, when, to = gKind[g], price[copies + g], gTime[g]
  local from = to - gWindow[g]
  local middle = (from + to) / 2
  while last < ends and price[order[last + 1]] == when and gKind[order[last + 1] - copies] == kind do
    last = last + 1
    g = order[last] - copies
    local gone = gTime[g]
    local seen = gone - gWindow[g]
    from, to = seen < from and seen or from, gone > to and gone or to
  end
  local _, weekFrom, weekTo = In.weekAt(middle)
  local mid = (ceil(when / WEEKS) + 0.5) * DAY
  mid = mid < weekFrom and weekFrom or mid >= weekTo and weekTo - 1 or mid
  dayAt, dayLast, dayMid, days = at, last, mid, days + 1
  dayFrom, dayTo = from < mid and from or mid, to > mid and to or mid
  q, at, kindLast = 0, KindAt(kind), KindAt(kind + 1) - 1
  return true
end

STAGES[6] = function(_, budget)              -- its copies
  at = Day(at, kindLast, dayFrom, dayTo, dayMid, budget)
  return at == nil
end

STAGES[7] = function(In, budget)             -- its goings
  local Out = Evidence.Out
  local stood, noneUp, bands = Out.goingStood, Out.goingNone, Out.goingBand
  while dayAt <= dayLast do
    local g = order[dayAt] - copies
    local band, through, looked = Going(In, g, dayMid)
    bands[g] = band
    if through then
      stood[g], noneUp[g] = 1, 0
    else
      stood[g], noneUp[g] = Situation(gTime[g] - gWindow[g], gTime[g])
      looked = looked + rivals * K
    end
    dayAt, budget = dayAt + 1, budget - 8 - looked
    if budget <= 0 then
      break
    end
  end
  return dayAt > dayLast
end

function Chance.Pass(In, _, budget, isFirst)
  if isFirst then
    if not Chance.Measured(In) then
      return true
    end
    Begin(In)
  end
  if In.goings == 0 then
    return true                              -- (nothing to judge)
  end
  if STAGES[stage](In, budget) then
    if stage == 7 then
      stage, at = 5, dayLast + 1             -- (the next day's)
    elseif stage < 4 then
      stage, at = stage + 1, 1
    else
      stage = stage + 1                      -- (the sort's end and a day found say where the next begins)
    end
  end
  return stage == 5 and at > copies + In.goings
end

function Chance.Judge(In)
  Begin(In)
  while not Chance.Pass(In, nil, huge, false) do end
end

function Chance.Visits()
  return visits
end

function Chance.Situations(g)
  local Out = Evidence.Out
  local stood, none = Out.goingStood[g], Out.goingNone[g]
  local together = 1 - stood - none
  return stood, together > 0 and together or 0, none, Out.goingBand[g]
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
  local stood, together, none, band = Chance.Situations(g)
  local R = Chance.Rate
  return stood * R(how, 1, band, sold, known) + together * R(how, 2, band, sold, known)
    + none * R(how, 3, band, sold, known)
end

GM.Chance = Chance
