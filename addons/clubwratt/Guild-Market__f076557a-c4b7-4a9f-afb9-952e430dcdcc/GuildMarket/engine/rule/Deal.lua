-- Deal: what buying a listing and selling it again at the Fair Price would leave, which listing stands for an item
-- in the Market, and whether it is a deal.
--
-- THE RULE IN WORDS
--   What a sale brings   the price less the trader's fee and cut: floor(price x keep).
--   The margin           what selling the whole stack at its Fair Price for one brings, less what the listing asks.
--                        A listing is set against the price of its own group (its level, and its quality where
--                        quality sets the price), never another's.
--   The return           the margin as a percent of what the listing asks, a half rounding away from zero.
--   The floor            the least margin of a deal: the setting dealGold, or for a fast seller the lower of that
--                        and quickGold.
--   A deal               a margin at or over the floor, on an item whose group sells at the setting minTier or
--                        faster. An item nothing is known to have sold of has tier 0 and is never a deal, however
--                        many listings price it: listings alone are a queue.
--   The gold frame       a deal, on a price whose confidence is at least the setting frameConf, of a group that
--                        sells within the setting frameDays (its wait, Pace's, under that many days), leaving at
--                        least the setting frameGold and, where framePercent is set, at least that return.
--   The representative   every listing is judged, and the one that leaves the most stands for the item where
--                        that is a profit and more than the cheapest leaves; else the cheapest for one stands.
--                        Its group becomes the head: the item shows that group's price, confidence and pace.
--   A scalp candidate    one to five listings of an item priced 10,000 or more, known to have sold; or, with no
--                        sale known but an outside figure of its own, put up within the last 14 days.
--
-- Against the old add-on: one verdict (a margin and a pace, the trader page's rule) where the Market's own had no
-- pace in it; one margin, against the Fair Price; and no shortlist of would-be deals before the judging, since
-- every listing is judged.
--
-- WHAT IT WRITES (Out.<name>; positions are places in In's listing arrays, 0 for none)
--   count, units, total   the item's listings, their units, the gold they ask in all
--   traders               the traders that list it
--   low                   the cheapest listing for one (the Low Price is In.listingEach[low])
--   soonest               when the first of them runs out; 0 with none
--   rep                   the listing that represents the item
--   margin, percent       the representative's margin, gold, and return, percent
--   floor                 the floor it was held to, gold
--   deal, why             1 for a deal; why: WHY_DEAL, WHY_NOTHING (no listing or no price), WHY_FLOOR, WHY_PACE
--   near                  1 for a deal, and where it would be one were its price the item's own next mark up
--   frame                 1 for the gold frame
--   scalp                 1 for a scalp candidate
--   age, seenAt           how long ago the representative was put up, seconds; when it was last seen standing
--   sortSales             the Sells sort's value: the tier, then a deal's return
-- The other sorts read what is already there: conf, count, age, In.listingEach[rep], margin, percent, seenAt.
local GM = GuildMarket
local Evidence = GM.Evidence
local Passes = GM.Passes

local Deal = {}

Deal.WHY_DEAL, Deal.WHY_NOTHING, Deal.WHY_FLOOR, Deal.WHY_PACE = 0, 1, 2, 3

-- A wait is in hours, the frame's setting frameDays in days.
local HOURS_A_DAY = 24
-- A scalp candidate has at most this many listings,
local SCALP_MAX_LISTED = 5
-- is priced at least this for one,
local SCALP_MIN_EACH = 10000
-- and, where no sale of it is known, was put up within this many days: one that sat for weeks says it does not sell.
local SCALP_FRESH_DAYS = 14
-- The Sells sort puts the tier above any return: a return is held under this.
local RANK_STEP = 1000000
-- Gold is whole: a product that is a whole number but for binary dust is that number.
local EPSILON = 1e-6

local floor = math.floor

-- What a sale at `gold` brings its seller.
function Deal.Net(gold, keep)
  return floor(gold * keep + EPSILON)
end

-- What a listing asking `total` for `stack` units leaves, sold again at `each` for one.
function Deal.Margin(total, stack, each, keep)
  return Deal.Net(each * stack, keep) - total
end

-- A margin as a whole percent of what was paid; 0 where nothing was.
function Deal.Return(margin, total)
  if total <= 0 then
    return 0
  end
  local percent = margin / total * 100
  if percent < 0 then
    local whole = floor(-percent + 0.5)
    return whole == 0 and 0 or -whole
  end
  return floor(percent + 0.5)
end

-- The Sells sort's value of a row: its tier, then its return where it is a deal (give 0 where it is not).
function Deal.Rank(tier, percent)
  return tier * RANK_STEP + (percent < 0 and 0 or percent >= RANK_STEP and RANK_STEP - 1 or percent)
end

local function FloorOf(In, fast)
  if fast == 1 and In.quickGold < In.dealGold then
    return In.quickGold
  end
  return In.dealGold
end

-- Judges listing i against its own group: its margin, its return, 1 where it is a deal, why, and its floor.
function Deal.Listing(In, Out, i)
  local stack = In.listingStack[i]
  return Deal.Judge(In, Out, Out.listingGroup[i], stack, floor(In.listingEach[i] * stack + 0.5))
end

-- Judges a listing of `stack` units asking `total` against group g, as Deal.Listing judges a standing one: a listing
-- of his own, which no standing listing counts, is judged by this one rule too.
function Deal.Judge(In, Out, g, stack, total)
  local each = Out.by.price[g]
  local limit = FloorOf(In, Out.by.fast[g])
  if each <= 0 then
    return 0, 0, 0, Deal.WHY_NOTHING, limit
  end
  local margin = Deal.Margin(total, stack, each, In.keep)
  local percent = Deal.Return(margin, total)
  if margin < limit then
    return margin, percent, 0, Deal.WHY_FLOOR, limit
  end
  if Out.by.tier[g] < In.minTier or Out.by.tier[g] < 1 then
    return margin, percent, 0, Deal.WHY_PACE, limit
  end
  return margin, percent, 1, Deal.WHY_DEAL, limit
end

-- A trader is counted once: `seenRun[trader]` holds the run that counted it.
local seenRun, run = {}, 0
-- What the walk of the listings has found so far: the row's counts, its cheapest listing, and the one that leaves the
-- most with what it leaves.
local count, units, total, traders, soonest, low, best, most = 0, 0, 0, 0, 0, 0, 0, 0

-- Listings past their end are passed over.
local function Walk(In, Out, from, to)
  if from == 1 then
    run = run + 1
    count, units, total, traders, soonest, low, best, most = 0, 0, 0, 0, 0, 0, 0, 0
  end
  for i = from, to do
    local ends = In.listingEnds[i]
    if ends > In.now then
      local each, stack, trader = In.listingEach[i], In.listingStack[i], In.listingTrader[i]
      count, units, total = count + 1, units + stack, total + floor(each * stack + 0.5)
      if seenRun[trader] ~= run then
        seenRun[trader], traders = run, traders + 1
      end
      if soonest == 0 or ends < soonest then
        soonest = ends
      end
      if low == 0 or each < In.listingEach[low] then
        low = i
      end
      local margin = Deal.Listing(In, Out, i)
      if margin > most then
        best, most = i, margin
      end
    end
  end
end

local function Scalp(In, Out)
  if Out.count < 1 or Out.count > SCALP_MAX_LISTED or Out.price < SCALP_MIN_EACH then
    return 0
  end
  if Out.known >= 1 then
    return 1
  end
  local fresh = In.now - (Out.soonest - Evidence.LISTING_S) < SCALP_FRESH_DAYS * 86400
  return (Out.weightOutside > 0 and fresh) and 1 or 0
end

local function Judged(In, Out)
  Out.count, Out.units, Out.total, Out.traders, Out.soonest, Out.low = count, units, total, traders, soonest, low
  local rep = low
  if best > 0 and best ~= low and most > Deal.Listing(In, Out, low) then
    rep = best
  end
  Out.rep = rep
  if rep == 0 then
    Out.margin, Out.percent, Out.deal, Out.why, Out.floor = 0, 0, 0, Deal.WHY_NOTHING, FloorOf(In, Out.fast)
    Out.frame, Out.scalp, Out.age, Out.seenAt, Out.sortSales, Out.near = 0, 0, 0, 0, Deal.Rank(Out.tier, 0), 0
    return
  end
  Evidence.Head(Out.listingGroup[rep])
  local margin, percent, deal, why, limit = Deal.Listing(In, Out, rep)
  Out.margin, Out.percent, Out.deal, Out.why, Out.floor = margin, percent, deal, why, limit
  -- (near a deal: it is one, or would be were the price the item's own next mark up. A price is one of the item's own
  -- prices and moves by jumping to the next, so this is what a kept record misses first: engine/IndexRecords' NEAR)
  local stack = In.listingStack[rep]
  local jumps = Deal.Margin(floor(In.listingEach[rep] * stack + 0.5), stack, Out.markHigh, In.keep) >= limit
  Out.near = (deal == 1 or jumps and Out.tier >= In.minTier and Out.tier >= 1) and 1 or 0
  local framed = deal == 1 and Out.conf >= In.frameConf and Out.wait > 0 and Out.wait < In.frameDays * HOURS_A_DAY
    and margin >= In.frameGold and (In.framePercent <= 0 or percent >= In.framePercent)
  Out.frame = framed and 1 or 0
  Out.scalp = Scalp(In, Out)
  local put = In.listingEnds[rep] - Evidence.LISTING_S
  local age = In.listingAge[rep]
  Out.age, Out.seenAt = In.now - put, put + (age > 0 and age or 0)
  Out.sortSales = Deal.Rank(Out.tier, deal == 1 and percent or 0)
end

-- The rule as passes (engine/rule/Passes); Deal.Of runs them whole. They read what Price and Pace wrote, so they run
-- after them for the same item.
Deal.PASSES = {
  { over = "listings", run = Walk },
  { step = function(In, Out)
    Judged(In, Out)
    return true
  end },
}

function Deal.Of(In, Out)
  Passes.Whole(Deal.PASSES, In, Out)
end

GM.Deal = Deal
