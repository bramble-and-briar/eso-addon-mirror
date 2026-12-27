-- Selling: the figures of the item he is putting up for sale, held while he sets its price (features/sell/CreateListing).
--
-- What a price he dials changes is that price's own figures alone: its price for one, those ahead of it, its wait, how it
-- stands to the others. All it is held against (the kind's Fair Price, the start prices, its standing listings, the
-- trend) is of the item, and a making of an item of thousands of facts takes a fifth of a second of the console's. So the
-- item is made once (Figures.Of), what a price is held against is copied out, and every price after is answered from the
-- copy, whatever other item was made since: the arrays of a making are every item's.
--
--   Selling.Make(item, kind, stack, trader, now, deadlineMs) -> H or nothing
--                                 the item's figures made and held for `stack` units of that kind, put up at the trader
--                                 `trader` (its number, 0 not known). With a deadline (a job's step) nothing where the
--                                 clock came first, and H is as it was: the next ask goes on, with the same `now`
--   Selling.At(total, stack) -> H     the figures of that price for the stack, against what is held: no item is read
--   Selling.Holds() -> true or false   an item's figures are held (Selling.At answers from them)
--   Selling.Stands(now) -> true or false    whether what is held is what a making at `now` would give: of the same
--                                 minute, with all it rests on as it was (Figures.Rests), as a second Figures.Of
--
-- THE RECORD H, one table, good until the next Make. Gold is for one unit unless a name says total; "none" is 0:
--   price                         the Fair Price of the kind's level
--   sellFair, sellFairTotal, sellQuick, sellQuickTotal     the two bases and the start prices for the stack (rule/Sell)
--   sellBeat, sellBeatNear, beatTrader     the listing Quick Sell beats, where it stands (rule/Sell) and its trader
--   lowEach, lowSeen, lowPut      the item's cheapest standing listing, when it was last seen and when it was put up
--   outside, outsideFits          the outside figure of the kind's level, and 1 where it is of this item and quality
--   seen, seenEach                the guilds' sales of the level in the days counted, and their price for one
--   trend, trendKnown             percent a day (rule/Depth)
--   AFTER Selling.At: each, ahead, waitAt (hours), tierAt; againstLow, againstOutside, againstGuild, againstFair: the
--     price for one against lowEach, outside where it fits, seenEach and price, as percents over (above 0) or under
--     (below 0); 0 where that figure is 0
local GM = GuildMarket
local Clock = GM.Clock
local Evidence = GM.Evidence
local Depth = GM.Depth
local Sell = GM.Sell
local Figures = GM.Figures

local Selling = {}

local floor = math.floor
local In, Out = Evidence.In, Evidence.Out

local H = {
  price = 0, sellFair = 0, sellFairTotal = 0, sellQuick = 0, sellQuickTotal = 0, sellBeat = 0, sellBeatNear = 0,
  beatTrader = 0, lowEach = 0, lowSeen = 0, lowPut = 0, outside = 0, outsideFits = 0, seen = 0, seenEach = 0,
  trend = 0, trendKnown = 0,
  each = 0, ahead = 0, waitAt = 0, tierAt = 0, againstLow = 0, againstOutside = 0, againstGuild = 0, againstFair = 0,
}
local heldItem, heldKind, heldMinute, heldFacts, heldShared = nil, 0, 0, 0, 0

-- What the rules just left in Out for the kind's level, its head for the while.
local function Hold(F)
  H.price, H.outside, H.outsideFits, H.seen, H.seenEach = Out.price, Out.outside, Out.outsideFits, Out.seen, Out.seenEach
  H.sellFair, H.sellFairTotal, H.sellQuick, H.sellQuickTotal = Out.sellFair, Out.sellFairTotal, Out.sellQuick, Out.sellQuickTotal
  H.sellBeat, H.sellBeatNear = Out.sellBeat, Out.sellBeatNear
  H.beatTrader = Out.sellBeatAt > 0 and In.listingTrader[Out.sellBeatAt] or 0
  H.trend, H.trendKnown = Out.trend, Out.trendKnown
  local low = Out.low
  H.lowEach = F.lowEach
  H.lowSeen, H.lowPut = low > 0 and Figures.Seen(low) or 0, low > 0 and In.listingEnds[low] - Evidence.LISTING_S or 0
end

-- (The clock is looked at after the making and after the start prices, whose order of the listings is one sort. Where it
-- came first the step's time is spent, so no other job of the frame undoes the making, and the next step finds it made.)
function Selling.Make(item, kind, stack, trader, now, deadlineMs)
  if item ~= heldItem or kind ~= heldKind then
    heldItem = nil              -- (what is held is another item's or kind's: none of it stands, should this making throw)
  end
  local F = Figures.Of(item, now, deadlineMs)
  if not F or deadlineMs and Clock.Ms() >= deadlineMs then
    return nil
  end
  local shown = Out.group
  local level, quality = Figures.Kind(kind)
  Sell.Of(In, Out, stack, level, quality, trader)
  local isTime = not deadlineMs or Clock.Ms() < deadlineMs
  if isTime then
    Depth.Stand(In, Out)
    Hold(F)
    heldItem, heldKind, heldMinute = item, kind, floor(F.now / 60)
    heldFacts, heldShared = Figures.Rests(item, now)
  end
  Evidence.Head(shown)          -- (the item's own level again: the making stands for whoever asks for it next)
  return isTime and H or nil
end

function Selling.Holds()
  return heldItem ~= nil
end

function Selling.Stands(now)
  if not heldItem or floor(now / 60) ~= heldMinute then
    return false
  end
  local facts, shared = Figures.Rests(heldItem, now)
  return facts == heldFacts and shared == heldShared
end

function Selling.At(total, stack)
  Sell.At(In, Out, total, stack)
  local each = Out.sellEach
  H.each, H.ahead, H.waitAt, H.tierAt = each, Out.ahead, Out.waitAt, Out.tierAt
  H.againstLow, H.againstOutside = Sell.Against(each, H.lowEach), Sell.Against(each, H.outsideFits == 1 and H.outside or 0)
  H.againstGuild, H.againstFair = Sell.Against(each, H.seenEach), Sell.Against(each, H.price)
  return H
end

GM.Selling = Selling
