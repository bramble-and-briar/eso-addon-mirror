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
-- took 124 ms on the Mac (the console some 13 times that; Tempering Alloy has 748 listings and 672 goings on his).
-- So the copies are put in order of kind and price once a making, and the goings in order of kind, day and week: the
-- copies of a kind up that day (their weight at its moment, their district) are worked out once for all its goings
-- of that day; a going's band is then three searches in the day's running weight, and its rivals the cheaper end of
-- the day's copies, read from the cheapest up until one stood through its whole gap. Nothing is made: every list
-- is an array by position, kept and filled again.
local GM = GuildMarket
local Evidence = GM.Evidence
local Still = GM.Still

local Chance = {}

Chance.STOOD, Chance.TOGETHER, Chance.NONE = 1, 2, 3
Chance.UNDER_HALF, Chance.UNDER, Chance.OVER, Chance.OVER_TWICE, Chance.NONE_UP = 1, 2, 3, 4, 5
Chance.BANDS = 5
Chance.CELLS = 4 * 3 * Chance.BANDS

local FREE, BOTH = Evidence.WENT_FREE, Evidence.WENT_BOTH
local BANDS = Chance.BANDS
local LISTING_S = Evidence.LISTING_S
local DAY = 86400
local floor = math.floor
local K = 8                     -- moments a gap is read at: the middles of 8 equal slices (a resolution, a definition)
local DOUBT = 1                 -- one sale's doubt, as Price's DOUBT
local P0 = { [FREE] = 1, [FREE + 1] = 0, [FREE + 2] = 0, [BOTH] = 0 }   -- the chance with nothing known (above)

-- The item's copies by position (listings, then goings): kind, price for one, put-up, end (a gone one: found gone),
-- last seen (a gone one: its gap's start), 1 for a gone one, trader, and its going's place (0 for a listing).
local cKind, cEach, cPut, cEnds, cSeen, cGone, cTrader, cGoing = {}, {}, {}, {}, {}, {}, {}, {}
local copies = 0
local order, ordered = {}, 0              -- copies by kind, then price
local gOrder, gOrdered = {}, 0            -- goings by kind, then the day of their gap's middle
local gKind, gDay, gWeek, gFrom, gTo = {}, {}, {}, {}, {}
local visits = 0
-- A day's copies of the kind, in order of price: the copy, its up at the day's middle, the running weight, and its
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
  if cGone[c] == 1 then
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

local function Copy(kind, each, put, ends, seen, gone, trader, going)
  copies = copies + 1
  local c = copies
  cKind[c], cEach[c], cPut[c], cEnds[c], cSeen[c], cGone[c], cTrader[c], cGoing[c] = kind, each, put, ends, seen, gone,
    trader, going
end

local function CopyBefore(a, b)
  if cKind[a] ~= cKind[b] then
    return cKind[a] < cKind[b]
  end
  if cEach[a] ~= cEach[b] then
    return cEach[a] < cEach[b]
  end
  return a < b
end

local function GoingBefore(a, b)
  if gKind[a] ~= gKind[b] then
    return gKind[a] < gKind[b]
  end
  if gDay[a] ~= gDay[b] then
    return gDay[a] < gDay[b]
  end
  if gWeek[a] ~= gWeek[b] then
    return gWeek[a] > gWeek[b]
  end
  return a < b
end

local function Sort(list, n, before, was)
  for k = n + 1, was do
    list[k] = nil
  end
  table.sort(list, before)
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

-- The copies of the kind up at some moment from `from` to `to` into the q arrays, weighed at `mid`.
local function Day(kind, from, to, mid)
  q = 0
  for p = KindAt(kind), copies do
    local c = order[p]
    if cKind[c] ~= kind then
      break
    end
    visits = visits + 1
    if cPut[c] <= to and cEnds[c] > from then
      q = q + 1
      qC[q], qCum[q], qPlace[q] = c, qCum[q - 1] + UpAt(c, mid), -1
    end
  end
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

-- Going g (its copy c) against the day's copies weighed at `mid`: its band, its rivals into the r arrays, and
-- whether one stood through its whole gap.
local function Going(In, g, c, mid)
  local each, trader = cEach[c], cTrader[c]
  local place = In.districtAt(trader, mid)
  local own = UpAt(c, mid)
  local total = qCum[q] - own
  local half = total / 2
  local band = total <= 0 and Chance.NONE_UP or Under(2 * each) - own < half and Chance.UNDER_HALF
    or Under(each) < half and Chance.UNDER or Under(each / 2) < half and Chance.OVER or Chance.OVER_TWICE
  rivals = 0
  if place == 0 then
    return band, false
  end
  local from, to, at = gFrom[g], gTo[g], In.districtAt
  for k = 1, q do
    local r = qC[k]
    if cEach[r] >= each then
      break
    end
    if cTrader[r] ~= trader and cPut[r] <= to and cEnds[r] > from then
      if qPlace[k] < 0 then
        qPlace[k] = at(cTrader[r], mid)       -- (its district that day, asked once a day)
      end
      if qPlace[k] == place then
        if cPut[r] <= from and cSeen[r] >= to and cEnds[r] > to then
          return band, true
        end
        rivals = rivals + 1
        rival[rivals] = r
      end
    end
  end
  return band, false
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

function Chance.Judge(In)
  copies, visits = 0, 0
  for j = 1, In.listings do
    local ends = In.listingEnds[j]
    local put = ends - LISTING_S
    Copy(In.listingKind[j], In.listingEach[j], put, ends, put + In.listingAge[j], 0, In.listingTrader[j], 0)
  end
  local goings, weekAt = In.goings, In.weekAt
  for g = 1, goings do
    local to = In.goingTime[g]
    local from = to - In.goingWindow[g]
    gKind[g], gDay[g], gWeek[g] = In.goingKind[g], floor((from + to) / 2 / DAY), (weekAt((from + to) / 2))
    gFrom[g], gTo[g], gOrder[g] = from, to, g
    Copy(gKind[g], In.goingEach[g], In.goingPut[g], to, from, 1, In.goingTrader[g], g)
  end
  for c = 1, copies do
    order[c] = c
  end
  Sort(order, copies, CopyBefore, ordered)
  Sort(gOrder, goings, GoingBefore, gOrdered)
  ordered, gOrdered = copies, goings
  local k = 1
  while k <= goings do
    local first = gOrder[k]
    local kind, day, week = gKind[first], gDay[first], gWeek[first]
    local last, from, to = k, gFrom[first], gTo[first]
    while last < goings and gKind[gOrder[last + 1]] == kind and gDay[gOrder[last + 1]] == day
        and gWeek[gOrder[last + 1]] == week do
      last = last + 1
      local g = gOrder[last]
      from, to = gFrom[g] < from and gFrom[g] or from, gTo[g] > to and gTo[g] or to
    end
    local _, weekFrom, weekTo = weekAt((gFrom[first] + gTo[first]) / 2)
    local mid = (day + 0.5) * DAY
    mid = mid < weekFrom and weekFrom or mid >= weekTo and weekTo - 1 or mid
    Day(kind, from < mid and from or mid, to > mid and to or mid, mid)
    for at = k, last do
      local g = gOrder[at]
      local band, through = Going(In, g, In.listings + g, mid)
      oBand[g] = band
      if through then
        oStood[g], oTogether[g], oNone[g] = 1, 0, 0
      else
        oStood[g], oTogether[g], oNone[g] = Situation(gFrom[g], gTo[g])
      end
    end
    k = last + 1
  end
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
