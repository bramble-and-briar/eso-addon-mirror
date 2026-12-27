-- Sell: the Create Listing figures for the kind of item held.
--
-- THE RULE IN WORDS
--   The fair base     the Fair Price of the held kind's own group (its level, and its quality where quality sets
--                     the price). With no price but listings standing, the listing to beat.
--   The listing to beat   the cheapest standing listing that competes for his buyer, the store he lists into
--                     being his trader. Under half the Fair Price none competes: a give-away that a buyer takes
--                     first. Near (at his trader, or in its district this week) every other one competes: it stands
--                     where his buyer looks, out of line with the rest or not, old or not (James, 2026-12-11: "if
--                     it's a district with high traffic, those are the ones that matter. Especially within the
--                     same district, and even more especially within the exact same trader"). Elsewhere, going up
--                     from the cheapest, one is passed over where it is under the listings' own fence (read once
--                     five stand) or, where a Fair Price stands, at a quiet trader (under the median's traffic,
--                     QUIET_RANK: few buyers pass it); the first one left is it, unless it stands above the Fair
--                     Price and is either more than a day old (a price that did not sell) or over one and a half
--                     times it (a hope, no guide): then none elsewhere. The cheaper of the near one and the one
--                     elsewhere is it.
--   The fence         the lower quartile times the lesser of (lower / upper quartile) ^ 1.5 and keep (what the
--                     trader leaves a seller). Under it a listing is both out of line with the rest (Tukey's fence
--                     on the prices' logarithms) and cheap enough that buying it to sell again at the lower
--                     quartile pays: a reseller takes it, so a buyer will not find it. One within the trader's
--                     take of the lower quartile pays no reseller and stands until a buyer finds it, so it is one
--                     to beat however tight the rest: where most listings stand at one price the quartiles meet,
--                     and Tukey's fence alone would stand at that price and pass over every undercut.
--   The quick base    the listing to beat where that is under the fair base; else the fair base.
--   A start price     its base less the setting listPercent (20 at the most), whole gold from 100 up, moved to
--                     the nearest price ending in 9 where that is within 2 percent, times the stack.
--   One press         moves the price for one by the setting bumpPercent of the base, on to the next price ending
--                     in 9 in that direction from 100 up, and always by at least one gold of the stack's price.
--   A price in the box   brings the seller the price less the trader's fee and cut; its wait and those ahead are
--                     Depth's, at that price for one.
--
-- WHAT IT WRITES
--   Sell.Of(In, Out, stack, level, quality, trader), which makes the held kind's group the head; trader: the
--   number of the trader of the store he lists into (nil or 0: not known, so nothing is near):
--     sellFair, sellFairTotal     the fair base for one and its start price for the stack (0: none)
--     sellQuick, sellQuickTotal   the quick base and its start price
--     sellBeat, sellBeatAt        the listing to beat, for one, and its place in In's listing arrays (0: none)
--     sellBeatNear                where it stands: 2 at his trader, 1 in its district, 0 elsewhere or none
--   Sell.At(In, Out, total, stack): sellEach (for one), sellBrings (gold after fee and cut), and Depth.At's figures,
--     against what Depth.Stand took last: of the item it reads nothing, so another may have been made since
--
-- PURE, for the screen's presses and lines:
--   Sell.Step(total, stack, direction) -> total   the stack's price with its price for one moved to the next whole
--                     gold up (1) or down (-1): "+1 Each" and "-1 Each"; a gold for one at the least
--   Sell.Against(each, figure) -> percent   a price for one against a figure: over it above 0, under it below
--                     0; 0 where the figure is 0 (Figures.Against reads it for the Create Listing rows)
local GM = GuildMarket
local Evidence = GM.Evidence
local Deal = GM.Deal
local Depth = GM.Depth

local Sell = {}

-- The listings' own spread says what is out of line once this many stand.
local MIN_SPREAD = 5
-- Tukey's fence: how many spreads of the middle half under the lower quartile.
local FENCE = 1.5
-- Under this share of the Fair Price a listing is no price to beat.
local BARGAIN_SHARE = 0.5
-- A cheapest listing over this share of the Fair Price is no guide.
local HOPEFUL_SHARE = 1.5
-- A listing above the Fair Price, up longer than this, is a price that did not sell.
local STALE_S = 86400
-- Elsewhere, a trader under this traffic rank is quiet (the median trader 0.5); one with no figure is the median.
local QUIET_RANK, UNKNOWN_RANK = 0.5, 0.5
-- A start price is put at most this many percent under its base.
local MAX_PERCENT = 20
-- From this price for one up, a start price is whole gold and may end in 9.
local WHOLE_FROM = 100
-- A price moves to the nearest one ending in 9 where that is within this share of it.
local NINE_SHARE = 0.02
-- Gold is whole: a product that is a whole number but for binary dust is that number.
local EPSILON = 1e-6

local floor, ceil = math.floor, math.ceil

function Sell.StartEach(base, percent)
  local under = percent < 0 and 0 or percent > MAX_PERCENT and MAX_PERCENT or percent
  local each = base * (1 - under / 100)
  if each >= WHOLE_FROM then
    each = floor(each + EPSILON)
  end
  return each
end

function Sell.Total(each, stack)
  local total = floor(each * (stack > 1 and stack or 1) + EPSILON)
  return total > 1 and total or 1
end

-- The price ending in 9 at or under `each`.
local function NineUnder(each)
  return floor((each + 1 + EPSILON) / 10) * 10 - 1
end

function Sell.Nine(each)
  if each < WHOLE_FROM then
    return each
  end
  local under = NineUnder(each)
  local nine = (each - under <= under + 10 - each + EPSILON) and under or under + 10
  local off = nine < each and each - nine or nine - each
  if off <= each * NINE_SHARE + EPSILON then
    return nine
  end
  return each
end

-- The stack's price after one press up (direction 1) or down (-1) from `total`.
function Sell.Bump(total, stack, direction, base, percent)
  stack = stack > 1 and stack or 1
  local now = total / stack
  local step = base * percent / 100
  step = step > 1 / stack and step or 1 / stack
  local each = now + (direction < 0 and -step or step)
  each = each > 1 / stack and each or 1 / stack
  if each >= WHOLE_FROM then
    local under = NineUnder(each)
    local below, above = each - under, under + 10 - each
    local nine
    if below - above <= EPSILON and above - below <= EPSILON then
      nine = direction > 0 and under or under + 10
    else
      nine = below < above and under or under + 10
    end
    if direction < 0 and nine >= now - EPSILON then
      nine = nine - 10
    elseif direction > 0 and nine <= now + EPSILON then
      nine = nine + 10
    end
    each = nine
  end
  local after = Sell.Total(each, stack)
  if direction < 0 and after >= total then
    after = total - 1 > 1 and total - 1 or 1
  elseif direction > 0 and after <= total then
    after = total + 1
  end
  return after
end

-- The price `share` of the way up the n prices of Depth.line, on the line between its two neighbours.
local function Quantile(In, n, share)
  local at = 1 + (n - 1) * share
  local below = floor(at)
  local above = below + 1 < n and below + 1 or n
  local low, high = In.listingEach[Depth.line[below]], In.listingEach[Depth.line[above]]
  return low + (high - low) * (at - below)
end

-- Where listing i stands from his trader `mine`: 2 at it, 1 in its district this week, 0 elsewhere.
local function Near(In, i, mine, district)
  local trader = In.listingTrader[i]
  if trader == mine then
    return 2
  end
  return (district > 0 and In.traderPlace[trader] == district) and 1 or 0
end

-- The first listing elsewhere, going up from the cheapest, that the rule takes; 0 at the first that ends the look.
local function Elsewhere(In, n, fair, mine, district, fence)
  for k = 1, n do
    local i = Depth.line[k]
    local each = In.listingEach[i]
    local busy = fair <= 0 or (In.traderRank[In.listingTrader[i]] or UNKNOWN_RANK) >= QUIET_RANK
    if Near(In, i, mine, district) == 0 and busy and each >= fence and each >= fair * BARGAIN_SHARE then
      if fair > 0 and each > fair then
        local stale = In.now - (In.listingEnds[i] - Evidence.LISTING_S) > STALE_S
        if stale or each > fair * HOPEFUL_SHARE then
          return 0
        end
      end
      return k
    end
  end
  return 0
end

-- The listing to beat among the head group's standing listings, against the Fair Price `fair` (0: none known),
-- for a listing put up at the trader `mine` (nil or 0: not known). Its price for one, its place in In's listing
-- arrays and where it stands (Near); 0, 0, 0 where there is none.
function Sell.Beat(In, Out, fair, mine)
  local n = Depth.Line(In, Out)
  mine = mine or 0
  local district = mine > 0 and In.traderPlace[mine] or 0
  local fence = 0
  if n >= MIN_SPREAD then
    local lower = Quantile(In, n, 0.25)
    local tukey = (lower / Quantile(In, n, 0.75)) ^ FENCE
    fence = lower * (tukey < In.keep and tukey or In.keep)
  end
  local far = Elsewhere(In, n, fair, mine, district, fence)
  for k = 1, far > 0 and far or n do       -- (a near one cheaper than the one elsewhere, the line being cheapest first)
    local i = Depth.line[k]
    local near = Near(In, i, mine, district)
    if near > 0 and In.listingEach[i] >= fair * BARGAIN_SHARE then
      return In.listingEach[i], i, near
    end
  end
  if far > 0 then
    return In.listingEach[Depth.line[far]], Depth.line[far], 0
  end
  return 0, 0, 0
end

-- The group of a kind; 0 where nothing of it is known.
local function GroupOf(In, Out, level, quality)
  local told = In.byQuality == 1 and quality or 0
  for g = 1, Out.groups do
    if Out.by.level[g] == level and Out.by.quality[g] == told then
      return g
    end
  end
  return 0
end

local function Start(In, base, stack)
  if base <= 0 then
    return 0
  end
  return Sell.Total(Sell.Nine(Sell.StartEach(base, In.listPercent)), stack)
end

-- Reads what Price.Of and Pace.Of wrote for the same item.
function Sell.Of(In, Out, stack, level, quality, trader)
  Evidence.Head(GroupOf(In, Out, level, quality))
  local beat, at, near = 0, 0, 0
  if Out.group > 0 then
    beat, at, near = Sell.Beat(In, Out, Out.price, trader)
  end
  local fair = Out.price > 0 and Out.price or beat
  local quick = (beat > 0 and beat < fair) and beat or fair
  Out.sellBeat, Out.sellBeatAt, Out.sellBeatNear, Out.sellFair, Out.sellQuick = beat, at, near, fair, quick
  Out.sellFairTotal, Out.sellQuickTotal = Start(In, fair, stack), Start(In, quick, stack)
end

function Sell.At(In, Out, total, stack)
  local each = total / (stack > 1 and stack or 1)
  Out.sellEach, Out.sellBrings = each, Deal.Net(total, In.keep)
  Depth.At(Out, each)
end

-- The stack's price after its price for one moved to the next whole gold up (direction 1) or down (-1), a gold
-- for one at the least.
function Sell.Step(total, stack, direction)
  stack = stack > 1 and stack or 1
  local each = total / stack
  local stepped = direction < 0 and ceil(each - EPSILON) - 1 or floor(each + EPSILON) + 1
  return Sell.Total(stepped > 1 and stepped or 1, stack)
end

-- A price for one against another figure: percent over it (above 0) or under it (below 0); 0 where the figure
-- is 0 (not known).
function Sell.Against(each, figure)
  if figure <= 0 then
    return 0
  end
  return 100 * (each - figure) / figure
end

GM.Sell = Sell
