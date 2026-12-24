-- Depth: where a listing at a price would stand among those already up, how long it would wait, and which way the
-- price is moving.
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
--
-- Against the old add-on: a listing's share ahead comes from its trader's rank, the one traffic figure the
-- engine has, where the old one kept a second figure for it.
--
-- WHAT IT WRITES
--   Depth.Stand(In, Out)   what every price of the head group is held against, taken once: its standing listings, the
--                          wait at its front and its proven rate, in arrays of this file's own, and the trend. It
--                          outlasts the item in In and Out: a price he dials (engine/Selling) is answered from it while
--                          other items are made
--   Depth.At(Out, each)    a price for one against what Stand took last:
--     ahead, cheaper, tied   those ahead at `each` by traffic; the listings cheaper; those at the same price
--     waitAt, tierAt         the wait there, hours (0: not known), and its Sells tier
--     trend, trendKnown      percent a day; 1 where it is known
--     trendStep              the arrow: -3 to 3, 0 for flat or not known
--   Depth.Units(In, Out, each) -> units   writes nothing: the units of the head group's listings standing under
--                          `each`
local GM = GuildMarket
local Pace = GM.Pace

local Depth = {}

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

local HOUR = 3600
local sort = table.sort

local function ShareOf(In, trader)
  local share = QUIET_K * (In.traderRank[trader] or UNKNOWN_RANK)
  return share < 1 and share or 1
end

-- What Stand took: by place, in the listings' own order, each standing listing's price for one and what it counts for; how
-- many; the wait at the front and the proven rate. (The order holds: a sum of shares hangs on it in its last digit.)
local stoodEach, stoodShare, stood, front, proven = {}, {}, 0, 0, 0

local function WaitAt(ahead)
  if front <= 0 or proven <= 0 then
    return 0
  end
  local wait = 24 * (ahead + 1) / proven
  return wait > front and wait or front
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

function Depth.Stand(In, Out)
  local g, now, n = Out.group, In.now, 0
  for i = 1, In.listings do
    if Out.listingGroup[i] == g and In.listingEnds[i] > now then
      n = n + 1
      stoodEach[n], stoodShare[n] = In.listingEach[i], ShareOf(In, In.listingTrader[i])
    end
  end
  stood, front, proven = n, Out.wait, Out.proven
  Trend(In, Out)
end

function Depth.At(Out, each)
  local ahead, cheaper, tied = 0, 0, 0
  for k = 1, stood do
    local asked = stoodEach[k]
    if asked < each then
      ahead, cheaper = ahead + stoodShare[k], cheaper + 1
    elseif asked == each then
      ahead, tied = ahead + stoodShare[k] / 2, tied + 1
    end
  end
  Out.ahead, Out.cheaper, Out.tied = ahead, cheaper, tied
  Out.waitAt = WaitAt(ahead)
  Out.tierAt = Pace.TierOf(Out.waitAt)
end

function Depth.Units(In, Out, each)
  local g, now = Out.group, In.now
  local units = 0
  for i = 1, In.listings do
    if Out.listingGroup[i] == g and In.listingEnds[i] > now and In.listingEach[i] < each then
      units = units + In.listingStack[i]
    end
  end
  return units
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

GM.Depth = Depth
