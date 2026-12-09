-- Depth: where a listing at a price would stand among those already up, how long it would wait, which way the
-- price is moving, and the item's listings by steps of price (the By Price page).
--
-- THE RULE IN WORDS (all of the head group: the level shown as the item's own)
--   Those ahead      at a price, every cheaper listing is ahead of a new one and every listing at the same price
--                    by half. A listing counts for what its trader's traffic lets it: whole at the median trader
--                    or busier, and in proportion below (twice its trader's rank); whole where the trader has no
--                    figure yet.
--   The wait there   24 hours x (those ahead + 1) / the proven rate a day, and never less than the wait at the
--                    front (Pace's). Not known where no rate is.
--   The trend        the sales of the last 48 hours against those of the 12 days before, each side's price the
--                    mean of its sales (a guessed sale weighing its chance): percent a day,
--                    100 x ((recent / older) ^ (1 / days between the two sides' middles) - 1), a day at the least
--                    between them. Known only where each side holds three sales' worth. Its arrow has a step:
--                    1 from half a percent a day, 2 from two, 3 from five; below zero when falling.
--   By Price         the listings in rows a step of price wide, the step the largest of 1, 2, 2.5 or 5 times a
--                    power of ten that is at most a twentieth of the Fair Price (of the cheapest listing where
--                    there is no price); from one and a half times that price up, one last row.
--
-- Against the old add-on: a listing's share ahead comes from its trader's rank, the one traffic figure the
-- engine has, where the old one kept a second figure for it.
--
-- WHAT IT WRITES
--   Depth.Of(In, Out, each):
--     ahead, cheaper, tied   those ahead at `each` by traffic; the listings cheaper; those at the same price
--     waitAt, tierAt         the wait there, hours (0: not known), and its Sells tier
--     trend, trendKnown      percent a day; 1 where it is known
--     trendStep              the arrow: -3 to 3, 0 for flat or not known
--   Depth.Steps(In, Out):
--     steps, stepWidth       how many rows; the width of a step, gold (0 with no rows)
--     stepDearer             the row that holds the dear ones; 0 with none
--     stepLow[k]             the row's lowest price
--     stepCount[k], stepUnits[k], stepTraders[k]   its listings, their units, the traders they are at
--     stepOldest[k]          how long its oldest listing has been up, seconds
--     stepAhead[k]           those ahead of a listing put at the row's lowest price
--     stepWait[k]            the wait there, hours (0: not known)
--   Depth.StepCounts(In, Out), after Depth.Steps:
--     stepCounted[k]         its listings as the wait counts them, by their traders' traffic (as stepAhead counts)
--     stepAheadCount[k]      the listings under the row, each one whole (stepAhead is them by traffic)
--     stepMarks[k]           what falls in the row, summed: Depth.MARK_FAIR 1 the Fair Price, Depth.MARK_OUTSIDE 2
--                            the outside figure where it fits the item
local GM = GuildMarket
local Evidence = GM.Evidence
local Pace = GM.Pace

local Depth = {}

Depth.MARK_FAIR, Depth.MARK_OUTSIDE = 1, 2

-- A listing counts whole from this share of the busiest rank: QUIET_K x rank, capped at 1 (the median trader 0.5).
local QUIET_K = 2
-- A trader with no traffic figure weighs as the median trader.
local UNKNOWN_RANK = 0.5
-- The trend's recent side reaches this far back, hours; its older side from there to REACH_H.
local RECENT_H = 48
local REACH_H = 14 * 24
-- A side of the trend says a price from this many sales' worth.
local TREND_SALES = 3
-- The two sides' middles are taken to stand at least this many days apart.
local APART_DAYS = 1
-- The arrow's steps, percent a day.
local ARROW = { 0.5, 2, 5 }
-- A By Price step is at most this share of the price the steps are made from,
local STEP_SHARE = 0.05
-- and rows run up to this many times that price; dearer listings share one last row.
local STEP_TOP = 1.5
-- A step is one of these times a power of ten; 2.5 only from 25 up, so a step of a gold or more is whole.
local ROUND = { 5, 2.5, 2, 1 }

local HOUR = 3600
local floor, ceil = math.floor, math.ceil
local sort = table.sort

local function ShareOf(In, trader)
  local share = QUIET_K * (In.traderRank[trader] or UNKNOWN_RANK)
  return share < 1 and share or 1
end

local function WaitAt(Out, ahead)
  if Out.wait <= 0 or Out.proven <= 0 then
    return 0
  end
  local wait = 24 * (ahead + 1) / Out.proven
  return wait > Out.wait and wait or Out.wait
end

-- The two sides of the trend: gold, sales and hours ago, each summed by the sales' weight.
local recentGold, recentSales, recentAge, olderGold, olderSales, olderAge = 0, 0, 0, 0, 0, 0

local function Side(each, weight, age)
  if weight <= 0 or each <= 0 or age > REACH_H then
    return
  end
  age = age > 0 and age or 0
  if age <= RECENT_H then
    recentGold, recentSales, recentAge = recentGold + each * weight, recentSales + weight, recentAge + age * weight
  else
    olderGold, olderSales, olderAge = olderGold + each * weight, olderSales + weight, olderAge + age * weight
  end
end

local function Trend(In, Out)
  local g, now = Out.group, In.now
  recentGold, recentSales, recentAge, olderGold, olderSales, olderAge = 0, 0, 0, 0, 0, 0
  for i = 1, In.sales do
    if Out.saleGroup[i] == g then
      Side(In.saleEach[i], In.saleCount[i], (now - In.saleTime[i]) / HOUR)
    end
  end
  for i = 1, In.goings do
    if Out.goingGroup[i] == g then
      Side(In.goingEach[i], Out.goingChance[i], (now - In.goingTime[i] + In.goingWindow[i] / 2) / HOUR)
    end
  end
  Out.trend, Out.trendKnown, Out.trendStep = 0, 0, 0
  if recentSales < TREND_SALES or olderSales < TREND_SALES then
    return
  end
  local days = (olderAge / olderSales - recentAge / recentSales) / 24
  days = days > APART_DAYS and days or APART_DAYS
  local speed = 100 * (((recentGold / recentSales) / (olderGold / olderSales)) ^ (1 / days) - 1)
  local size, step = speed < 0 and -speed or speed, 0
  for k = 1, #ARROW do
    if size >= ARROW[k] then
      step = k
    end
  end
  Out.trend, Out.trendKnown, Out.trendStep = speed, 1, speed < 0 and -step or step
end

function Depth.Of(In, Out, each)
  local g, now = Out.group, In.now
  local ahead, cheaper, tied = 0, 0, 0
  for i = 1, In.listings do
    if Out.listingGroup[i] == g and In.listingEnds[i] > now then
      local asked = In.listingEach[i]
      if asked < each then
        ahead, cheaper = ahead + ShareOf(In, In.listingTrader[i]), cheaper + 1
      elseif asked == each then
        ahead, tied = ahead + ShareOf(In, In.listingTrader[i]) / 2, tied + 1
      end
    end
  end
  Out.ahead, Out.cheaper, Out.tied = ahead, cheaper, tied
  Out.waitAt = WaitAt(Out, ahead)
  Out.tierAt = Pace.TierOf(Out.waitAt)
  Trend(In, Out)
end

-- The width of a step for rows made from the price `ref`: the largest round step at most STEP_SHARE of it. The
-- power of ten is found by steps of ten, so no logarithm is asked.
function Depth.StepOf(ref)
  local share = STEP_SHARE * ref * (1 + 1e-9)
  local k, unit = 0, 1
  while unit * 10 <= share and k < 12 do
    k, unit = k + 1, unit * 10
  end
  while unit > share and k > -6 do
    k, unit = k - 1, unit / 10
  end
  for n = 1, #ROUND do
    local times = ROUND[n]
    if (times ~= 2.5 or k >= 1) and times * unit <= share then
      return times * unit
    end
  end
  return unit
end

-- The lowest price of the step `price` stands in, to the thousandth (a step under one gold leaves binary dust).
function Depth.StepLow(price, step)
  return floor(floor(price / step + 1e-9) * step * 1000 + 0.5) / 1000
end

-- The head group's standing listings by position, cheapest first.
local line, lined = {}, 0
Depth.line = line
local lineIn = nil
local function Cheaper(a, b)
  local eachA, eachB = lineIn.listingEach[a], lineIn.listingEach[b]
  if eachA ~= eachB then
    return eachA < eachB
  end
  return a < b
end

-- Fills Depth.line with the head group's standing listings, cheapest first, and gives back how many.
function Depth.Line(In, Out)
  local n, g, now = 0, Out.group, In.now
  for i = 1, In.listings do
    if Out.listingGroup[i] == g and In.listingEnds[i] > now then
      n = n + 1
      line[n] = i
    end
  end
  for k = n + 1, lined do
    line[k] = nil
  end
  lined, lineIn = n, In
  sort(line, Cheaper)
  return n
end

-- A trader is counted once a row: `rowOf[trader]` holds the stamp of the row that counted it.
local rowOf, stamp = {}, 0

local function Row(Out, k, low, ahead)
  stamp = stamp + 1
  Out.stepLow[k], Out.stepCount[k], Out.stepUnits[k], Out.stepTraders[k], Out.stepOldest[k] = low, 0, 0, 0, 0
  Out.stepAhead[k], Out.stepWait[k] = ahead, WaitAt(Out, ahead)
end

function Depth.Steps(In, Out)
  local n = Depth.Line(In, Out)
  Out.steps, Out.stepWidth, Out.stepDearer = 0, 0, 0
  if n == 0 then
    return
  end
  local ref = Out.price > 0 and Out.price or In.listingEach[line[1]]
  local step = Depth.StepOf(ref)
  local top = floor(ceil(STEP_TOP * ref / step - 1e-9) * step * 1000 + 0.5) / 1000
  local rows, ahead, now = 0, 0, In.now
  for k = 1, n do
    local i = line[k]
    local low = Depth.StepLow(In.listingEach[i], step)
    low = low < top and low or top
    if rows == 0 or Out.stepLow[rows] ~= low then
      rows = rows + 1
      Row(Out, rows, low, ahead)
      Out.stepDearer = low == top and rows or 0
    end
    local trader = In.listingTrader[i]
    local stood = now - (In.listingEnds[i] - Evidence.LISTING_S)
    Out.stepCount[rows], Out.stepUnits[rows] = Out.stepCount[rows] + 1, Out.stepUnits[rows] + In.listingStack[i]
    if rowOf[trader] ~= stamp then
      rowOf[trader], Out.stepTraders[rows] = stamp, Out.stepTraders[rows] + 1
    end
    if stood > Out.stepOldest[rows] then
      Out.stepOldest[rows] = stood
    end
    ahead = ahead + ShareOf(In, trader)
  end
  Out.steps, Out.stepWidth = rows, step
end

-- The arrays StepCounts fills, made on an Out that has none.
local function Arrays(Out)
  if not Out.stepCounted then
    Out.stepCounted, Out.stepAheadCount, Out.stepMarks = {}, {}, {}
  end
  return Out.stepCounted, Out.stepAheadCount, Out.stepMarks
end

-- Whether a price falls in row k of Depth.Steps' rows: from its lowest price to under the next row's.
local function Holds(Out, k, price)
  return price > 0 and price >= Out.stepLow[k] and (k == Out.steps or price < Out.stepLow[k + 1])
end

-- After Depth.Steps, of the same Depth.line: each row's listings by traffic, the listings under it, and its marks.
function Depth.StepCounts(In, Out)
  local counted, aheadCount, marks = Arrays(Out)
  local at = 0
  for k = 1, Out.steps do
    local share = 0
    for p = at + 1, at + Out.stepCount[k] do
      share = share + ShareOf(In, In.listingTrader[line[p]])
    end
    counted[k], aheadCount[k] = share, at
    marks[k] = (Holds(Out, k, Out.price) and Depth.MARK_FAIR or 0)
      + ((Out.outsideFits == 1 and Holds(Out, k, Out.outside)) and Depth.MARK_OUTSIDE or 0)
    at = at + Out.stepCount[k]
  end
end

GM.Depth = Depth
