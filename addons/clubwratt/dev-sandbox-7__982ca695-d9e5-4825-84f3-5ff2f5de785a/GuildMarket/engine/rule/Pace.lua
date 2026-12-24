-- Pace: how fast an item sells, and its Sells tier.
--
-- THE RULE IN WORDS
-- The evidence of sale is the sales the guilds saw, each counting as the sales its record holds, and the listings
-- found gone at other guilds' traders, each counting as its chance of having been a sale (Out.goingChance, the
-- Price rule's figure): a guessed sale counts as its weight, not as one.
-- Two stretches are read, and each gives a rate in sales a day:
--   the last 72 hours, each sale weighing e^(-hours ago / 48): a sale seen adds 24 x its weight / 37.3 (the
--     weighted length of 72 hours); a going adds 24 x its weight / the hours its trader was watched (never less
--     than its own window, nor than 12 hours of that weight), so one short look cannot claim a fast rate;
--   the last 28 days, flat: a sale seen adds 1 / 28; a going adds 24 / the hours its trader was watched (never
--     less than its own window, nor than 12 hours).
-- A stretch says a rate once its sales weigh one sale or more. What it says is what its sales prove: the rate times
-- (the lowest mean that would give so many sales one time in five) / (the sales), which nears 1 as they grow.
-- The wait is how long one well-priced listing stands at a busy trader before it sells:
--   24 hours / (the proven rate x (0.6 + 0.4 / the traders it is on offer at)),
-- six buyers in ten taking the best price wherever it stands and four the one at the trader they are at. Where
-- both stretches say a rate, the shorter wait stands: each is a bound the evidence proves, so the faster is true.
-- The tier is the wait's step: 6 under an hour, 5 under a day, 4 under two days, 3 under a week, 2 under two
-- weeks, 1 beyond; 0 where no rate is said.
--
-- Against the old add-on, which read the 28 days only where the 72 hours held under two sales: here the faster
-- proven rate stands, so setting a guessed sale aside can only slow the pace, never quicken it. And where it
-- wanted two sales counted whole before it said a rate, here one sale's weight says the slowest: goings count by
-- their chance, and two that were each as likely a sale as not are one sale's worth.
--
-- WHAT IT WRITES (Out.by.<name>[g], and Out.<name> for the head group)
--   rate, sold, days    the stretch that made the pace: its rate a day, the sales it is of, 3 or 28 (0: none)
--   proven              of that rate, what the sales prove, a day
--   offer               the traders the item is on offer at
--   wait                hours; 0 where no rate is said
--   tier                0 to 6
--   known               the sales known in 28 days: those seen and the weight of those guessed
--   seen, seenEach      the sales seen in the days counted, and their price for one (gold over units)
--   fast                1 for a fast seller: `seen` at or over the setting fastSales
local GM = GuildMarket
local Evidence = GM.Evidence
local Passes = GM.Passes

local Pace = {}

-- An hour this long ago weighs 1/e of one now, in the weighted stretch.
local TAU_H = 48
-- The weighted stretch reaches this far back.
local HORIZON_H = 72
-- The flat stretch.
local FLAT_H = 28 * 24
-- A trader watched less than this counts as watched this long: one short window cannot claim a fast rate.
local LEAST_H = 12
-- The rate said is the one the sales prove four times in five.
local PROVEN = 0.8
-- Sales weighing less than one sale prove no rate: evidence must outweigh one sale's doubt to speak.
local MIN_SALES = 1
-- The share of buyers who take the best price wherever it stands; the rest buy at the trader they are at.
local SEARCH = 0.6
-- The Sells tiers: a wait under WAITS[k] hours is tier TIERS[k]; any longer wait is tier 1.
local WAITS = { 1, 24, 48, 7 * 24, 14 * 24, 28 * 24 }
local TIERS = { 6, 5, 4, 3, 2, 1 }
-- Proven is worked out for whole sales up to this many; more prove their rate as this many do.
local MOST = 31

local HOUR, DAY = 3600, 86400
local exp, floor = math.exp, math.floor
local WHOLE_H = TAU_H * (1 - exp(-HORIZON_H / TAU_H))

-- LOW[n]: the lowest mean of a Poisson count that gives n or more with a chance of 1 - PROVEN, found by halving.
local LOW = { [0] = 0 }
for n = 1, MOST do
  local lo, hi = 0, n
  for _ = 1, 50 do
    local mid = (lo + hi) / 2
    local term, below = exp(-mid), 0
    for k = 0, n - 1 do
      below = below + term
      term = term * mid / (k + 1)
    end
    if 1 - below < 1 - PROVEN then
      lo = mid
    else
      hi = mid
    end
  end
  LOW[n] = lo
end

-- The share of a rate that n sales prove; between whole numbers of sales, on the line between its neighbours.
local function Proven(n)
  if n >= MOST then
    return LOW[MOST] / MOST
  end
  if n <= 0 then
    return 0
  end
  local whole = floor(n)
  return (LOW[whole] + (LOW[whole + 1] - LOW[whole]) * (n - whole)) / n
end

function Pace.TierOf(wait)
  if wait <= 0 then
    return 0
  end
  for k = 1, #WAITS do
    if wait < WAITS[k] then
      return TIERS[k]
    end
  end
  return 1
end

-- What each group has gathered, by group: the two stretches' rates and sales, whether the guilds sold it, the
-- traders it went from and those that list it now, and the sales seen in the days counted.
local rate3, sold3, rate28, sold28, own, went, carry = {}, {}, {}, {}, {}, {}, {}
local seen, seenUnits, seenGold = {}, {}, {}
-- A trader is counted once a group: `mark[trader x SPAN + group]` holds the run that counted it among those it went from,
-- and one more than the run once it is counted among those that list it (which are walked after): runs go up by two.
local mark, run = {}, 0
local SPAN = 4096

local function Clear(groups)
  for g = 1, groups do
    rate3[g], sold3[g], rate28[g], sold28[g], own[g], went[g], carry[g] = 0, 0, 0, 0, 0, 0, 0
    seen[g], seenUnits[g], seenGold[g] = 0, 0, 0
  end
  run = run + 2
end

local function AddSales(In, Out, from, to)
  local now, since = In.now, In.now - In.daysCounted * DAY
  for i = from, to do
    local g, count, time = Out.saleGroup[i], In.saleCount[i], In.saleTime[i]
    local age = (now - time) / HOUR
    age = age > 0 and age or 0
    if age <= HORIZON_H then
      rate3[g], sold3[g] = rate3[g] + count * 24 * exp(-age / TAU_H) / WHOLE_H, sold3[g] + count
    end
    if age <= FLAT_H then
      rate28[g], sold28[g], own[g] = rate28[g] + count / (FLAT_H / 24), sold28[g] + count, 1
    end
    if time >= since then
      seen[g], seenUnits[g] = seen[g] + count, seenUnits[g] + In.saleUnits[i]
      seenGold[g] = seenGold[g] + In.saleEach[i] * In.saleUnits[i]
    end
  end
end

-- A going's age is taken at the middle of the window it went in. Its trader is one the item was on offer at,
-- whatever its chance; its chance is what it adds to the rates.
local function AddGoings(In, Out, from, to)
  local now = In.now
  for i = from, to do
    local g, trader, window = Out.goingGroup[i], In.goingTrader[i], In.goingWindow[i] / HOUR
    window = window > 1 and window or 1
    local age = (now - In.goingTime[i]) / HOUR + window / 2
    age = age > 0 and age or 0
    local chance = Out.goingChance[i]
    if age <= HORIZON_H and chance > 0 then
      local weight = exp(-age / TAU_H)
      local watched = In.traderWatch3[trader] or 0
      watched = watched > window * weight and watched or window * weight
      watched = watched > LEAST_H * weight and watched or LEAST_H * weight
      rate3[g], sold3[g] = rate3[g] + chance * 24 * weight / watched, sold3[g] + chance
    end
    if age <= FLAT_H and In.goingHow[i] < Evidence.OWN then
      local watched = In.traderWatch28[trader] or 0
      watched = watched > window and watched or window
      watched = watched > LEAST_H and watched or LEAST_H
      rate28[g], sold28[g] = rate28[g] + chance * 24 / watched, sold28[g] + chance
      if (mark[trader * SPAN + g] or 0) < run then
        mark[trader * SPAN + g], went[g] = run, went[g] + 1
      end
    end
  end
end

-- The watched traders of other guilds that list each group now.
local function AddListings(In, Out, from, to)
  for i = from, to do
    local g, trader = Out.listingGroup[i], In.listingTrader[i]
    if In.traderOwn[trader] ~= 1 and (In.traderWatch28[trader] or 0) > 0 and (mark[trader * SPAN + g] or 0) <= run then
      mark[trader * SPAN + g], carry[g] = run + 1, carry[g] + 1
    end
  end
end

-- The wait a stretch gives group g, and the traders it is on offer at; 0 where its sales prove no rate. The
-- traders of other guilds are those that list it now and those it went from, joined as two sets that overlap by
-- chance; in the 72 hours, scaled to the traders watched in them.
local function WaitOf(In, g, rate, sold, recentOnly)
  if sold < MIN_SALES or rate <= 0 then
    return 0, 0, 0
  end
  local watched = In.watched
  local others = carry[g] + went[g] * (1 - (watched > 0 and (carry[g] < watched and carry[g] / watched or 1) or 0))
  if recentOnly and watched > 0 and In.recent < watched then
    others = others * In.recent / watched
    if went[g] > 0 and others < 1 then
      others = 1
    end
  end
  local offer = (own[g] == 1 and (In.ownGuilds > 1 and In.ownGuilds or 1) or 0) + others
  offer = offer > 1 and offer or 1
  local proven = rate * Proven(sold)
  return 24 / (proven * (SEARCH + (1 - SEARCH) / offer)), proven, offer
end

local function Write(In, Out, g)
  local by = Out.by
  local wait, proven, offer = WaitOf(In, g, rate3[g], sold3[g], true)
  local wait28, proven28, offer28 = WaitOf(In, g, rate28[g], sold28[g], false)
  local rate, sold, days = rate3[g], sold3[g], 3
  if wait == 0 or wait28 > 0 and wait28 < wait then
    wait, proven, offer, rate, sold, days = wait28, proven28, offer28, rate28[g], sold28[g], 28
  end
  if wait == 0 then
    rate, sold, days = 0, sold3[g] > sold28[g] and sold3[g] or sold28[g], 0
  end
  by.wait[g], by.proven[g], by.offer[g], by.rate[g], by.sold[g], by.days[g] = wait, proven, offer, rate, sold, days
  by.tier[g] = Pace.TierOf(wait)
  by.known[g], by.seen[g] = sold28[g], seen[g]
  by.seenEach[g] = seenUnits[g] > 0 and seenGold[g] / seenUnits[g] or 0
  by.fast[g] = (In.fastSales > 0 and seen[g] >= In.fastSales) and 1 or 0
end

-- The rule as passes (engine/rule/Passes); Pace.Of runs them whole. They read the groups Price made, so they run after
-- it for the same item.
Pace.PASSES = {
  { step = function(_, Out)
    Clear(Out.groups)
    return true
  end },
  { over = "sales", run = AddSales },
  { over = "goings", run = AddGoings },
  { over = "listings", run = AddListings },
  { step = function(In, Out)
    for g = 1, Out.groups do
      Write(In, Out, g)
    end
    Evidence.Head(Out.group)
    return true
  end },
}

function Pace.Of(In, Out)
  Passes.Whole(Pace.PASSES, In, Out)
end

GM.Pace = Pace
