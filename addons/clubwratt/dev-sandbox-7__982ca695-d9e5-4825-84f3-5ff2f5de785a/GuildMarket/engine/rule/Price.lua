-- Price: the Fair Price of an item, its confidence, and how it was made.
--
-- THE RULE IN WORDS
-- Everything known about what an item goes for is a point: a price for one, with a weight from 0 to 1.
--   A standing listing   weighs its trader's reach (its traffic as a share of a busy trader's: 1 at a busy one, near 0
--                        where nobody shops, and down to a fifth of its own where its guild may hold no trader this week) times
--                        e^(-turnover x days since it was put up): the longer an ask has stood where stock turns over,
--                        the less it says about what the item goes for; times the chance that it still stands for a
--                        shopper to buy, e^(-turnover x days since it was last seen standing), the turnover being its
--                        trader's, and faster by how fast the item sells (below) for the share of the sales seen that
--                        paid at least its price: of the cheap ones of what sells by the hour, four in ten are left after
--                        a day. A trader's
--                        listings share its one voice, the cheapest first, since that is the one a shopper there
--                        buys: a dearer one speaks with what the cheaper ones leave of it.
--   A sale the guilds saw  weighs e^(-the median trader's turnover x days ago): a buyer paid it; it only ages.
--   A listing found gone   is a guessed sale. It weighs as a sale seen then, times the chance that a buyer took it:
--                        nothing where the player bought it, or at one of the player's own guilds' traders (those
--                        sales are seen); else its chance of having been a sale (engine/rule/Chance: by how it went
--                        and what its cheaper copies in its district were doing when it went, at the rates his own
--                        traders' goings sold at), and for one that went free the greater of that and the share
--                        of the sales seen that paid at least its price (buyers are seen paying that), one sale's
--                        doubt added.
--   The outside figure   is one voice, as one sale seen today, where it is of this item; else it prices nothing.
--   How fast sales age     The sales, seen and guessed, age 1 + (their weight, so aged) / ENOUGH times as fast as that:
--                        newer ones push the older out. So a month of a slow seller's sales speaks, and what sells
--                        twenty a day is priced on its last days: at a steady pace, however brisk and however long
--                        kept, they weigh some ENOUGH in all.
--   A market that is over  A sale proves that a buyer pays at least so much, and says nothing against more. What a shopper
--                        pays now is the cheapest listing he finds: each listing is that with the chance that it stands
--                        there and none cheaper does. So a sale, seen or guessed, loses its say to every listing dearer
--                        than it, by that chance times how well buyers are SEEN paying the listing's price SINCE: the
--                        share, of the sales seen that are no older than it, that paid it or more, one sale's doubt taken
--                        from them and added to all, whole at a quarter (LOW_SHARE: as the price itself stands where a
--                        quarter of the weight does). So once the cheap stock is bought and buyers pay what stands, the
--                        old price goes; what was paid before a market fell sets none of its new sales aside; nor do dear
--                        listings nobody is seen paying, or a lone dear sale; and the longer the traders were not read,
--                        the less is found and the more the sales speak as they are. (Ages are told apart by steps of a
--                        quarter of the time in which a sale's weight falls to 1/e, sixteen of them: some five sales each
--                        where ENOUGH are known.)
--                        A trader's listings are found as one stock, by its reach and by how much of a usual purchase
--                        they hold (their stacks, each by its recency, over the usual units of a sale seen, 1 at the
--                        most): twenty-five of what is bought by the two hundred are not what he came for.
-- The points of what sells alike (a group: one level, and one quality where quality sets the price) are put in
-- order of price. A mark at a share is the point at which the running weight, from the cheapest up, reaches that
-- share of the whole.
--   The price is the mark at a quarter: the median of the lower half. So a wall of dear listings does not lift it
--   while a quarter of the weight stands under them, and cheap ones holding less than a quarter are not the price.
--   Listings never lift it above what sales bound: the middle one of what is left of the sales seen and guessed, with half a sale's
--   doubt standing above them all. The price is the lower of the two: a lone sale binds while half its weight is left.
-- The confidence is how well the price is known, 1 to 99: 100 x e^(-error / S0), where the error is the standard
-- error of the mark that made it, (the spread of the prices around the mark) / sqrt(the voices behind it), as a share
-- of the price. The spread is how far apart the marks an eighth of the weight either side stand; the voices are the
-- lesser of the weight they are read over (the low side of the quarter mark, every sale for the sales' middle) and the
-- number of independent voices there (the listings of one district
-- speak as one, each sale seen is its own). 70 means the price is known to within a tenth.
-- No count is a threshold anywhere: every step is a weight or a share of the weight.
--
-- AS PASSES. The rule is Price.PASSES (engine/rule/Passes), so the making of an item of thousands of facts can be left
-- between two pieces of it; Price.Of runs them whole. The points are put in order by engine/rule/Sorted; a group is then
-- worked out in five walks of its points: what is known of its sales; the weights; what is set aside (passed over where nothing
-- can be); the marks; the voices.
--
-- WHAT IT WRITES (Out.by.<name>[g] for each group g, and Out.<name> for the head group)
--   level, quality      the group's kind (quality 0 where quality is not told apart)
--   price               the Fair Price for one, gold; 0 with none
--   conf                1 to 99; 0 with no price
--   how                 the kind of point the price stands on: HOW_LISTING, HOW_SALE, HOW_GUESS, HOW_OUTSIDE; 0 none
--   bound               1 where the sales' middle held the price under the quarter mark
--   voices, spread      the voices behind the price; the spread around it as a share of it
--   markLow, markHigh   the prices an eighth of the weight under and over the price's mark
--   from, weightAt      the point the price stands on: its place in the array of its kind (`how`: In.listing*,
--                       In.sale*, In.going* or In.outside*), and its weight; 0 with no price
--   lowWeight           the weight its voices are read over (the low half; every sale where they bound it)
--   weightListings, weightSeen, weightGuessed, weightOutside   the weight of each kind of point
--   faster              how many times as fast as the median trader turns over its sales age (1 and up)
--   usual               the units of a usual purchase: the geometric mean of the sales seen, each at its age (one bulk
--                       sale among singles hardly moves it); 1 with none
--   finds               the chance that a shopper finds his purchase at any price, 0 to 1: how surely what stands is known; 0
--                       where one sale or fewer is seen, which can set none aside, and it is not worked out
--   aside               the weight the sales seen and guessed lost as of a market that is over
--   outside, outsideFits   the group's outside figure as given, to show
-- and by position: Out.listingGroup[i], Out.listingWeight[i], Out.saleGroup[i], Out.saleWeight[i], Out.goingGroup[i],
-- Out.goingChance[i] (the chance a going was a sale, 0 to 1), Out.goingWeight[i] (each fact's weight in the
-- price). The head is the group of the cheapest listing; with
-- no listing, the group with the most weight.
local GM = GuildMarket
local Evidence = GM.Evidence
local Chance = GM.Chance
local Sorted = GM.Sorted
local Passes = GM.Passes

local Price = {}

Price.HOW_LISTING, Price.HOW_SALE, Price.HOW_GUESS, Price.HOW_OUTSIDE = 1, 2, 3, 4

-- The price is the mark this far up the weight: the median of the lower half ("a median, but on one side of it"). And the
-- share of the sales seen that, paying a listing's price or more, back it whole (above): a price a quarter of the buyers pay
-- is one that sells. Over all items the replay tells no share from 0.15 to 0.5 apart; at a half the price follows a step later.
local LOW_SHARE = 0.25
-- The sales' bound is their middle: half of them went for no more. (Held to the next days' sales of 151 items of the
-- owner's logs, a bound at their quarter, as it was, read 3% under them, at their middle 1%.)
local SALES_SHARE = 0.5
-- The spread is read this far either side of the price's mark: half of LOW_SHARE, so the band stays on the low side.
local BAND = 0.125
-- A trader with no traffic figure weighs half a busy one: one read says nothing either way.
local UNKNOWN_REACH = 0.5
-- The outside figure is one voice: it weighs as one sale seen today.
local OUTSIDE_WEIGHT = 1
-- One point's worth of doubt, beside the sales seen where they back a guess or a listing, and against those that would set
-- cheaper ones aside: evidence must outweigh it to speak. And
-- the weight that stands above the sales in their bound: a lone sale binds while more than half of it is left.
local DOUBT, SALES_DOUBT = 1, 0.5
-- The sales that are enough to price an item by: past them the newer push out the older (above). Twenty of the usual
-- spread tell a price to within some 6%. The owner's logs (a replay of what was known against what sold next) do not
-- tell 10 from 40, but for the one item that rose for weeks, which 20 follows and 40 lags.
local ENOUGH = 20
-- The steps in which the ages of sales are told apart where one is held to those made since: so many to the time in which a
-- sale's weight falls to 1/e, and so many in all (a sale of the last weighs under a fortieth). The replay tells them from
-- the exact order of the sales, or from steps half as long, by nothing.
local STEPS_TO_E, STEPS = 4, 16
-- A chance too small to walk the steps for: it waits for the next listing's.
local NO_CHANCE = 1e-6
-- The usual spread around an item's price, as a share of it: what a price is taken to have before its own points
-- can show theirs. The median over the 72 items of the owner's log (test/engine/rule/proof.lua prints it).
local USUAL_SPREAD = 0.15
-- What a confidence of 70 means: the price is known to within this share of itself (one standard error).
local SURE, SURE_ERROR = 0.70, 0.10

local LISTING, SEEN, GUESS, OUTSIDE = Price.HOW_LISTING, Price.HOW_SALE, Price.HOW_GUESS, Price.HOW_OUTSIDE
local DAY, HOUR = 86400, 3600
local exp, floor, sqrt, log = math.exp, math.floor, math.sqrt, math.log
-- The standard error of a mark at LOW_SHARE and at SALES_SHARE, in spreads read over 2 x BAND of the weight, for one voice.
local LOW_ERROR = sqrt(LOW_SHARE * (1 - LOW_SHARE)) / (2 * BAND)
local SALES_ERROR = sqrt(SALES_SHARE * (1 - SALES_SHARE)) / (2 * BAND)
local S0 = SURE_ERROR / log(1 / SURE)

-- The points of the item under way, by position p: its listings (1 to `listed`), then its sales (to `sold`), its goings (to
-- `gone`) and its outside figures (to `points`), each in In's order. So what a point is, and its fact's place, follow from
-- p (PointOf) and are kept nowhere. The group's key and the price for one stand in Sorted's arrays, which put them in order;
-- `weigh` is that sort's spare array, free once it is over: the weight of the point at order[k], in order of price.
local listed, sold, gone, points = 0, 0, 0, 0
local order, keys, prices, weigh = Sorted.order, Sorted.first, Sorted.second, Sorted.spare

local function PointOf(p)
  if p <= listed then
    return LISTING, p
  elseif p <= sold then
    return SEEN, p - listed
  elseif p <= gone then
    return GUESS, p - sold
  end
  return OUTSIDE, p - gone
end

local function Lay(In)
  listed = In.listings
  sold = listed + In.sales
  gone = sold + In.goings
  points = gone + In.outsides
end

-- The key of the group a fact is of: its level, and its quality where quality sets the price. `of`: its Out.listingGroup,
-- saleGroup or goingGroup, which holds the fact's own level and quality until the item is priced, and its group's number
-- where a rule is run again on facts priced before (that group's key is then the fact's).
local function KeyOf(In, by, of)
  if of > 0 then
    return by.level[of] * 8 + by.quality[of]
  end
  local key = -1 - of
  return In.byQuality == 1 and key or key - key % 8
end

-- The days since a listing `age` seconds old was last seen standing, at age `seenAge`: by whole hours, so that a scan's own
-- minutes move no price.
local function Unseen(age, seenAge)
  local hours = floor((age - (seenAge > 0 and seenAge or 0)) / HOUR)
  return hours > 0 and hours / 24 or 0
end

-- A listing is put in with its trader's reach times its recency, its days unseen counting twice; Share finishes it.
local function AddListings(In, Out, from, to)
  local reach, turn, mid, now = In.traderReach, In.traderTurn, In.turnMid, In.now
  local by, groups, weights = Out.by, Out.listingGroup, Out.listingWeight
  for i = from, to do
    local trader, weight = In.listingTrader[i], 0
    if In.listingEnds[i] > now then
      local age = now - (In.listingEnds[i] - Evidence.LISTING_S)
      local days = (age > 0 and age or 0) / DAY + Unseen(age, In.listingAge[i])
      weight = (reach[trader] or UNKNOWN_REACH) * exp(-(turn[trader] or mid) * days)
    end
    weights[i], keys[i], prices[i] = weight, KeyOf(In, by, groups[i]), In.listingEach[i]
  end
end

-- A sale seen weighs as many sales as its record holds, each aged at the median trader's turnover (Age ages it on).
local function AddSales(In, Out, from, to)
  local mid, now = In.turnMid, In.now
  local by, groups, weights = Out.by, Out.saleGroup, Out.saleWeight
  for i = from, to do
    local days = (now - In.saleTime[i]) / DAY
    weights[i] = In.saleCount[i] * exp(-mid * (days > 0 and days or 0))
    keys[listed + i], prices[listed + i] = KeyOf(In, by, groups[i]), In.saleEach[i]
  end
end

-- A going is put in with its recency as its weight and, in Out.goingChance, its chance of having been a sale
-- (Chance.Of, by what Chance.Pass worked out before it); Age finishes both once the sales seen beside it are in order.
-- One that cannot be a sale weighs nothing.
local function AddGoings(In, Out, from, to)
  local mid, now = In.turnMid, In.now
  local by, groups = Out.by, Out.goingGroup
  for i = from, to do
    local weight, chance, how = 0, 0, In.goingHow[i]
    if how ~= Evidence.WENT_BOUGHT and how < Evidence.OWN then
      local days = (now - In.goingTime[i] + In.goingWindow[i] / 2) / DAY
      weight, chance = exp(-mid * (days > 0 and days or 0)), Chance.Of(In, i)
    end
    Out.goingChance[i], Out.goingWeight[i] = chance, weight
    keys[sold + i], prices[sold + i] = KeyOf(In, by, groups[i]), In.goingEach[i]
  end
end

local function OutsideKey(In, i)
  return In.outsideLevel[i] * 8 + (In.byQuality == 1 and In.outsideQuality[i] or 0)
end

local function AddOutsides(In)
  for i = 1, In.outsides do
    keys[gone + i], prices[gone + i] = OutsideKey(In, i), In.outsideEach[i]
  end
end

-- The points in order of group, then price, then position.
local function Ordered(_, _, budget, first)
  if first then
    Sorted.Begin(points)
  end
  return Sorted.Piece(budget)
end

-- The marks of a run of points in order, found in one walk of it from the cheapest up. The mark at a share is the place
-- in `order` of the point at which the running weight reaches that share of the total; where it never does, the last
-- point that weighs anything (0 where none does). A point of next to no weight is next to never a mark, so the marks
-- move by weight and not by how many points there are. Two sets are kept: of every point, and of the sales alone (the
-- sales seen and guessed), each at shares of its own total: a band under its price's, that, a band over it, and for every
-- point the end of the low half (the sales' voices are heard to the last). MarksOf begins the two for the run, Mark walks
-- it on, and MarksEnd gives the unreached their points: true where the sales' middle was reached.
local SHARES = { LOW_SHARE - BAND, LOW_SHARE, LOW_SHARE + BAND, 2 * LOW_SHARE }
local SALES_SHARES = { SALES_SHARE - BAND, SALES_SHARE, SALES_SHARE + BAND }
local UNDER, PRICE, OVER, SIDE = 1, 2, 3, 4
local mark, markTo, marked, markLast, reached = {}, {}, 0, 0, 0                -- of every point
local soldMark, soldTo, soldMarked, soldLast, soldReached = {}, {}, 0, 0, 0    -- of the sales alone

local function MarksOf(total, sold)
  for m = 1, SIDE do
    markTo[m], soldTo[m] = SHARES[m] * total, (SALES_SHARES[m] or 0) * sold
  end
  marked, markLast, reached, soldMarked, soldLast, soldReached = 0, 0, 0, 0, 0, 0
end

-- The points order[from..to] walked; true where nothing past them can move a mark that is read: every point's four
-- stand, and the sales' three with them or their middle still not reached (it is then no lower than every point's).
local function Mark(from, to)
  local m, whole, soldM, soldWhole = marked, reached, soldMarked, soldReached
  local isOver = false
  for k = from, to do
    local weight = weigh[k]
    if weight > 0 then
      markLast, whole = k, whole + weight
      while m < SIDE and whole >= markTo[m + 1] do
        m = m + 1
        mark[m] = k
      end
      local p = order[k]
      if p > listed and p <= gone then
        soldLast, soldWhole = k, soldWhole + weight
        while soldM < OVER and soldWhole >= soldTo[soldM + 1] do
          soldM = soldM + 1
          soldMark[soldM] = k
        end
      end
      if m == SIDE and (soldM == OVER or soldM < PRICE) then
        isOver = true
        break
      end
    end
  end
  marked, reached, soldMarked, soldReached = m, whole, soldM, soldWhole
  return isOver
end

local function MarksEnd(last)
  local bounds = soldMarked >= PRICE
  for m = marked + 1, SIDE do
    mark[m] = markLast
  end
  for m = soldMarked + 1, OVER do
    soldMark[m] = soldLast
  end
  soldMark[SIDE] = last
  return bounds
end

-- The voices among a run of points, over the sales alone where `salesOnly`: the lesser of their weight and of the number
-- of voices that weight is spread over, (sum)^2 / (sum of squares). The listings and goings of one district, or of one
-- trader standing alone, are one voice; each sale seen, and the outside figure, its own. Hear walks order[from..to] on;
-- Voices gives them and their weight, and empties what Hear keeps (as Hush does).
local voice, heard, spoke = {}, {}, 0
local stock = {}                -- by trader, while the listings are weighed: how much of a usual purchase it holds so far, 0 to 1
local voiceWeight, voiceSquares = 0, 0

local function Hush()
  for n = 1, spoke do
    voice[heard[n]], stock[heard[n]] = 0, 0
  end
  spoke, voiceWeight, voiceSquares = 0, 0, 0
end

local function Hear(In, from, to, salesOnly)
  local weight, squares = voiceWeight, voiceSquares
  for k = from, to do
    local w = weigh[k]
    if w > 0 then
      local kind, i = PointOf(order[k])
      if kind == SEEN or kind == OUTSIDE and not salesOnly then
        weight = weight + w
        squares = squares + w * w / (kind == SEEN and In.saleCount[i] or 1)
      elseif kind == GUESS or kind == LISTING and not salesOnly then
        local trader = kind == LISTING and In.listingTrader[i] or In.goingTrader[i]
        local place = kind == LISTING and (In.traderPlace[trader] or 0)
          or In.districtAt(trader, In.goingTime[i] - In.goingWindow[i] / 2)
        local key = place > 0 and -place or trader
        if (voice[key] or 0) == 0 then
          spoke = spoke + 1
          heard[spoke] = key
        end
        weight, voice[key] = weight + w, (voice[key] or 0) + w
      end
    end
  end
  voiceWeight, voiceSquares = weight, squares
end

local function Voices()
  local weight, squares = voiceWeight, voiceSquares
  for n = 1, spoke do
    local key = heard[n]
    squares, voice[key] = squares + voice[key] * voice[key], 0
  end
  spoke, voiceWeight, voiceSquares = 0, 0, 0
  if squares <= 0 then
    return 0, weight
  end
  local apart = weight * weight / squares
  return apart < weight and apart or weight, weight
end

-- The confidence in a price with `voices` behind it, `spread` around it (a share of the price) and its mark's error. One voice
-- shows no spread of its own, so the spread seen counts for the voices past the first and the usual spread for
-- DOUBT's one. Cut to a whole number, never rounded up: a figure never claims more than was computed (one voice
-- computes 39.59 and reads 39, below the first band).
local function Confidence(voices, spread, markError)
  if voices <= 0 then
    return 1
  end
  local free = voices > 1 and voices - 1 or 0
  local usual = (free * spread + USUAL_SPREAD * DOUBT) / (free + DOUBT)
  local conf = floor(100 * exp(-markError * usual / sqrt(voices) / S0))
  return conf < 1 and 1 or conf > 99 and 99 or conf
end

-- The group under way: its number, the points order[first..last] it holds (last 0 until they are walked), which of its
-- walks it is in and the next place in that; the weight of each kind of point, and of the sales seen and of the guessed
-- before they age on, and the units the seen ones bought, so weighed; Age's place among the prices; and of the item, the
-- heaviest group and its weight.
local group, first, last, walk, at = 0, 1, 0, 1, 1
local sum, seen, guessed, bought = { 0, 0, 0, 0 }, 0, 0, 0
local under, run, each, faster, usual = 0, 0, nil, 1, 1
local heaviest, most = 0, -1
-- Whether a sale of the group could be set aside: `asks`, more than DOUBT's one seen and a listing known; `parts`, a listing met that
-- more than DOUBT's one paid, over a sale. The chance that a shopper finds his purchase in none of the listings walked, from the
-- cheapest up. The weight of the sales, seen and guessed, before any is set aside.
local asks, parts, bare, soldAll = false, false, 1, 0
-- Walked back from the dearest: the weight of the sales seen that were met, and the chance of the listings met since the last
-- sale, not yet taken from any. By step of age: the weight of the sales seen of that step (once all are known, of it and the
-- newer), what of it was met, and the share the dearer listings take of the say of a sale so old.
local paid, asked = 0, 0
local since, met, lost = {}, {}, {}

-- How much sooner listing i is gone by the item's own pace (`pace`: `faster`) than by its trader's alone, while it was not
-- seen: the exponent. `backed`: the share of the sales seen that paid its price or more.
local function Sooner(In, i, backed, pace)
  local trader = In.listingTrader[i]
  return (In.traderTurn[trader] or In.turnMid) * (pace - 1) * backed * Unseen(In.now - (In.listingEnds[i] - Evidence.LISTING_S), In.listingAge[i])
end

-- What listing i weighs beside the cheaper ones of its trader, taken before it: its trader's one voice, less what they took. And,
-- where the group `asks`, the chance that it is what a shopper buys: that he finds it, and nothing cheaper. (`voice` holds what is
-- taken: none of it is heard yet.)
local function Share(In, Out, i, backed)
  local trader, weight = In.listingTrader[i], Out.listingWeight[i]
  local reach, taken = In.traderReach[trader] or UNKNOWN_REACH, voice[trader] or 0
  if weight <= 0 or reach <= 0 then
    return 0, 0
  elseif taken == 0 then
    spoke = spoke + 1
    heard[spoke] = trader
  end
  local sooner = backed > 0 and faster > 1 and Sooner(In, i, backed, faster) or 0
  local fresh = (sooner > 0 and weight * exp(-sooner) or weight) / reach
  voice[trader] = taken + (1 - taken) * fresh
  weight = reach * fresh * (1 - taken)
  Out.listingWeight[i] = weight
  if not asks then
    return weight, 0
  end
  local held, stack, was = stock[trader] or 0, In.listingStack[i], bare
  local holds = held + (stack < usual and fresh * stack / usual or fresh)
  holds = holds < 1 and holds or 1
  stock[trader] = holds
  local without = 1 - reach * held
  bare = without > 0 and was * (1 - reach * holds) / without or 0
  return weight, was - bare
end

-- The first walk: the group's points told their group, and the weight of each sale put in its place in the order, up to the
-- first point of another. Returns where it stopped, and whether the group ends there.
local function Weigh(In, Out, to)
  local g, key, by = group, keys[order[first]], Out.by
  local listingGroup, saleGroup, goingGroup = Out.listingGroup, Out.saleGroup, Out.goingGroup
  local saleWeight, goingWeight, chance, units, count = Out.saleWeight, Out.goingWeight, Out.goingChance, In.saleUnits, In.saleCount
  for k = at, to do
    local p = order[k]
    if keys[p] ~= key then
      return k, true
    end
    if p <= listed then
      listingGroup[p] = g
    elseif p <= sold then
      local i = p - listed
      local weight = saleWeight[i]
      saleGroup[i], weigh[k] = g, weight
      seen = seen + weight
      if units[i] > count[i] then
        bought = bought + weight * log(units[i] / count[i])
      end
    elseif p <= gone then
      local i = p - sold
      local weight = goingWeight[i]
      goingGroup[i], weigh[k] = g, weight
      guessed = guessed + weight * chance[i]
    else
      local fits = In.outsideFits[p - gone]
      weigh[k] = fits == 1 and OUTSIDE_WEIGHT or 0
      if fits == 1 or by.outsideFits[g] ~= 1 then         -- (shown: the one that fits, whatever a mismatch beside it costs)
        by.outside[g], by.outsideFits[g] = prices[p], fits
      end
    end
  end
  return to + 1, to == points
end

-- The step of age of a sale `seconds` old: `steps` of them a second at the item's own pace.
local function StepOf(seconds, steps)
  local step = floor(seconds * steps) + 1
  return step > STEPS and STEPS or step > 1 and step or 1
end

local function StepsASecond(In)
  return In.turnMid * faster * STEPS_TO_E / DAY
end

-- The second: each listing its share; each sale and going aged on by how much is known of the item (`faster`), each going its
-- chance; the weight of each kind of point into `sum`. The chance that a listing is what a shopper buys takes the place of its
-- key, which is read no more once its group is told. Going up in price, `under` (here `below`) is the weight of the sales seen
-- below the price under way, before they age on, so `seen` less it is what was paid at that price or more: a going that went
-- free takes that share where it is the greater, and a listing is gone the sooner by it.
local function Age(In, Out, to)
  local saleWeight, goingWeight, goingChance, counts, hows = Out.saleWeight, Out.goingWeight, Out.goingChance, In.saleCount, In.goingHow
  local times, now, steps, whole, fast = In.saleTime, In.now, StepsASecond(In), seen + DOUBT, faster
  local below, there, price = under, run, each             -- (kept in the file's own between two pieces)
  local standing, sales, guesses = sum[LISTING], sum[SEEN], sum[GUESS]
  for k = at, to do
    local p, weight = order[k], weigh[k]
    if prices[p] ~= price then
      below, there, price = below + there, 0, prices[p]
    end
    if p <= listed then
      weight, keys[p] = Share(In, Out, p, (seen - below) / whole)
      weigh[k], standing = weight, standing + weight
      parts = parts or asks and seen - below > DOUBT and sales + guesses > 0
    elseif p <= sold then
      local i = p - listed
      local count = counts[i]
      there = there + weight
      weight = count == 1 and weight ^ fast or count * (weight / count) ^ fast
      weigh[k], saleWeight[i], sales = weight, weight, sales + weight
      if asks then
        local step = StepOf(now - times[i], steps)
        since[step] = since[step] + weight
      end
    elseif p > gone then
      sum[OUTSIDE] = sum[OUTSIDE] + weight
    elseif weight > 0 then
      local i = p - sold
      local chance = goingChance[i]
      if hows[i] == Evidence.WENT_FREE then
        local backed = (seen - below) / whole
        chance = backed > chance and backed or chance
      end
      weight = weight ^ fast * chance
      goingChance[i], weigh[k], goingWeight[i], guesses = chance, weight, weight, guesses + weight
    end
  end
  under, run, each = below, there, price
  sum[LISTING], sum[SEEN], sum[GUESS] = standing, sales, guesses
end

-- What the listings met since the last sale take of the sales under them, by the step of age of the sale: their chance times how
-- well the sales made since are seen to pay as much.
local function Take()
  local run = 0
  for step = 1, paid > DOUBT and STEPS or 0 do
    run = run + met[step]
    if run > DOUBT then
      local share = (run - DOUBT) / ((since[step] + DOUBT) * LOW_SHARE)
      lost[step] = lost[step] + asked * (share < 1 and share or 1)
    end
  end
  asked = 0
end

-- The third, from the dearest back to the cheapest: each sale and going, seen or guessed, less what the listings dearer than it
-- take as of a market that is over (above). At one price the sales stand after the listings, so a listing meets every sale
-- that paid as much, and takes nothing of them.
local function SetAside(In, Out, to)
  local saleWeight, goingWeight = Out.saleWeight, Out.goingWeight
  local saleTime, goingTime, window, now, steps = In.saleTime, In.goingTime, In.goingWindow, In.now, StepsASecond(In)
  for n = at, to do
    local k = first + last - n
    local p, weight = order[k], weigh[k]
    if p <= listed then
      asked = asked + keys[p]
    elseif p <= gone and weight > 0 then
      if asked > NO_CHANCE then
        Take()
      end
      if p <= sold then
        local i = p - listed
        local step = StepOf(now - saleTime[i], steps)
        met[step], paid = met[step] + weight, paid + weight
        weight = lost[step] < 1 and weight * (1 - lost[step]) or 0
        saleWeight[i], sum[SEEN] = weight, sum[SEEN] + weight
      else
        local i = p - sold
        local taken = lost[StepOf(now - goingTime[i] + window[i] / 2, steps)]
        weight = taken < 1 and weight * (1 - taken) or 0
        goingWeight[i], sum[GUESS] = weight, sum[GUESS] + weight
      end
      weigh[k] = weight
    end
  end
end

-- The price is the quarter mark of all the group's points, or the sales' own bound where that is lower: the middle of the
-- sales seen and guessed with SALES_DOUBT's weight standing above them all. The spread and the voices are read in
-- whichever of the two made the price: true where the sales did.
local function Bound(Out)
  local salesOnly = MarksEnd(last) and prices[order[soldMark[PRICE]]] < prices[order[mark[PRICE]]]
  Out.by.bound[group] = salesOnly and 1 or 0
  return salesOnly
end

-- The group's figures, its voices heard.
local function Write(Out, marks)
  local by, g = Out.by, group
  local p = order[marks[PRICE]]
  local how, from = PointOf(p)
  local price, low, high = prices[p], prices[order[marks[UNDER]]], prices[order[marks[OVER]]]
  local voices, lowWeight = Voices()
  local spread = price > 0 and (high - low) / price or 0
  by.price[g], by.how[g], by.markLow[g], by.markHigh[g] = price, how, low, high
  by.from[g], by.weightAt[g], by.lowWeight[g] = from, weigh[marks[PRICE]], lowWeight
  by.voices[g], by.spread[g], by.conf[g] = voices, spread, Confidence(voices, spread, marks == soldMark and SALES_ERROR or LOW_ERROR)
end

local function Unpriced(Out)
  local by, g = Out.by, group
  by.price[g], by.how[g], by.conf[g], by.voices[g], by.spread[g], by.markLow[g], by.markHigh[g] = 0, 0, 0, 0, 0, 0, 0
  by.from[g], by.weightAt[g], by.lowWeight[g] = 0, 0, 0
end

-- The weight of each kind of point, once every one weighs what it does in the price; and the marks they make begun.
local function Kinds(Out)
  local by, g = Out.by, group
  local left = sum[SEEN] + sum[GUESS]
  local all = sum[LISTING] + left + sum[OUTSIDE]
  by.finds[g], by.aside[g] = 1 - bare, soldAll > left and soldAll - left or 0
  by.weightListings[g], by.weightSeen[g] = sum[LISTING], sum[SEEN]
  by.weightGuessed[g], by.weightOutside[g] = sum[GUESS], sum[OUTSIDE]
  if all > most then
    heaviest, most = g, all
  end
  MarksOf(all, left + SALES_DOUBT)
end

-- One walk of the group under way on, over the points up to `to`; true once that walk is over.
local WALKS = {}
WALKS[1] = function(In, Out, to)
  if at == first then
    local by, key = Out.by, keys[order[first]]
    by.level[group], by.quality[group] = (key - key % 8) / 8, key % 8
    by.outside[group], by.outsideFits[group] = 0, 0
    sum[LISTING], sum[SEEN], sum[GUESS], sum[OUTSIDE], seen, guessed, bought = 0, 0, 0, 0, 0, 0, 0
  end
  local ended
  at, ended = Weigh(In, Out, to < points and to or points)
  if ended then
    last, under, run, each, faster, bare = at - 1, 0, 0, nil, 1 + (seen + guessed) / ENOUGH, 1
    usual = bought > 0 and exp(bought / seen) or 1
    asks, parts = seen > DOUBT and listed > 0, false
    if asks then
      paid, asked = 0, 0
      for step = 1, STEPS do
        since[step], met[step], lost[step] = 0, 0, 0
      end
    end
    Out.by.faster[group], Out.by.usual[group] = faster, usual
  end
  return ended
end
WALKS[2] = function(In, Out, to)
  Age(In, Out, to)
  if to < last then
    return false
  end
  Hush()
  soldAll = sum[SEEN] + sum[GUESS]
  if not parts then
    walk = 3                      -- (nothing to set aside: that walk is passed over)
    Kinds(Out)
    return true
  end
  sum[SEEN], sum[GUESS] = 0, 0
  for step = 2, STEPS do
    since[step] = since[step] + since[step - 1]
  end
  return true
end
WALKS[3] = function(In, Out, to)
  SetAside(In, Out, to)
  if to < last then
    return false
  end
  Kinds(Out)
  return true
end
WALKS[4] = function(_, _, to)
  return Mark(at, to) or to == last
end
local salesOnly, marks = false, mark
WALKS[5] = function(In, Out, to)
  if at == first then
    salesOnly = Bound(Out)
    marks = salesOnly and soldMark or mark
  end
  if marks[PRICE] == 0 then
    Unpriced(Out)
    return true
  end
  local side = marks[SIDE]
  Hear(In, at, to < side and to or side, salesOnly)
  if to < side then
    return false
  end
  Write(Out, marks)
  return true
end

-- Every group in turn, about `budget` points walked.
local function Groups(In, Out, budget, begun)
  if begun then
    group, first, last, walk, at, heaviest, most = points > 0 and 1 or 0, 1, 0, 1, 1, 0, -1
  end
  while first <= points do
    local to = at + budget - 1
    to = walk > 1 and to > last and last or to
    local from, over = at, WALKS[walk](In, Out, to)
    budget = budget - (walk > 1 and to + 1 or over and last + 1 or at) + from
    if over then
      if walk == #WALKS then
        group, first, walk = last < points and group + 1 or group, last + 1, 0
      end
      walk, at = walk + 1, first
    elseif walk > 1 then
      at = to + 1
    end
    if budget <= 0 then
      break
    end
  end
  return first > points
end

-- The head: the group of the cheapest listing; with no listing, the group that weighs most.
local head, cheapest = 0, nil
local function Cheapest(In, Out, from, to)
  if from == 1 then
    head, cheapest = heaviest, nil
  end
  for i = from, to do
    local asked = In.listingEach[i]
    if not cheapest or asked < cheapest then
      head, cheapest = Out.listingGroup[i], asked
    end
  end
end

-- (The goings are judged first: the points then take the arrays their judging sorted in, engine/rule/Sorted.)
Price.PASSES = {
  { step = function(In)
    Lay(In)
    Hush()
    local judged = Chance.Measured(In) and Chance.Positions(In) or 0
    return Sorted.Room(judged > points and judged or points)
  end },
  { step = Chance.Pass },
  { over = "listings", run = AddListings },
  { over = "sales", run = AddSales },
  { over = "goings", run = AddGoings },
  { step = function(In)
    AddOutsides(In)
    return true
  end },
  { step = Ordered },
  { step = Groups },
  { over = "listings", run = Cheapest },
  { step = function(_, Out)
    Out.groups = group
    Evidence.Head(head)
    return true
  end },
}

-- For the item's account in the log (features/item/Account): the recency of listing i, by which it weighs and is found, `backed`
-- the share of the sales seen that paid its price or more, `pace` Out.by.faster of its group.
function Price.Recency(In, i, backed, pace)
  local age = In.now - (In.listingEnds[i] - Evidence.LISTING_S)
  local days = (age > 0 and age or 0) / DAY + Unseen(age, In.listingAge[i])
  return exp(-(In.traderTurn[In.listingTrader[i]] or In.turnMid) * days - Sooner(In, i, backed, pace))
end

function Price.Of(In, Out)
  Passes.Whole(Price.PASSES, In, Out)
end

GM.Price = Price
