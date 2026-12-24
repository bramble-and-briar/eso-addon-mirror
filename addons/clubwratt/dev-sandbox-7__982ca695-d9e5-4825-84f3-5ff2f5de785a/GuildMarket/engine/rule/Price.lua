-- Price: the Fair Price of an item, its confidence, and how it was made.
--
-- THE RULE IN WORDS
-- Everything known about what an item goes for is a point: a price for one, with a weight from 0 to 1.
--   A standing listing   weighs its trader's rank (the busiest trader 1, the median 0.5, one nobody visits near 0)
--                        times e^(-turnover x days since it was put up): the longer an ask has stood where stock
--                        turns over, the less it says about what the item goes for.
--   A sale the guilds saw  weighs e^(-the median trader's turnover x days ago): a buyer paid it; it only ages.
--   A listing found gone   is a guessed sale. It weighs as a sale seen then, times the chance that a buyer took it:
--                        nothing where the player bought it, or at one of the player's own guilds' traders (those
--                        sales are seen); else its chance of having been a sale (engine/rule/Chance: by how it went
--                        and what its cheaper copies in its district were doing when it went, at the rates his own
--                        traders' goings sold at), and for one that went free the greater of that and the share
--                        of the sales seen that paid at least its price (buyers are seen paying that), one sale's
--                        doubt added.
--   The outside figure   is one voice, as one sale seen today, where it is of this item; else it prices nothing.
-- The points of what sells alike (a group: one level, and one quality where quality sets the price) are put in
-- order of price. A mark at a share is the point at which the running weight, from the cheapest up, reaches that
-- share of the whole.
--   The price is the mark at a quarter: the median of the lower half. So a wall of dear listings does not lift it
--   while a quarter of the weight stands under them, and cheap ones holding less than a quarter are not the price.
--   Listings never lift it above what sales bound: the sales seen and guessed, with one sale's worth of doubt
--   standing above them all, have a quarter mark of their own, and the price is the lower of the two.
-- The confidence is how well the price is known, 1 to 99: 100 x e^(-error / S0), where the error is the standard
-- error of a quarter mark, (the spread of the prices around the mark) / sqrt(the voices behind it), as a share of
-- the price. The spread is how far apart the marks an eighth of the weight either side stand; the voices are the
-- lesser of the weight on the low side and the number of independent voices there (the listings of one district
-- speak as one, each sale seen is its own). 70 means the price is known to within a tenth.
-- No count is a threshold anywhere: every step is a weight or a share of the weight.
--
-- AS PASSES. The rule is Price.PASSES (engine/rule/Passes), so the making of an item of thousands of facts can be left
-- between two pieces of it; Price.Of runs them whole. The points are put in order by engine/rule/Sorted; a group is then
-- worked out in four walks of its points: their weights, the goings' chances, the marks, the voices.
--
-- WHAT IT WRITES (Out.by.<name>[g] for each group g, and Out.<name> for the head group)
--   level, quality      the group's kind (quality 0 where quality is not told apart)
--   price               the Fair Price for one, gold; 0 with none
--   conf                1 to 99; 0 with no price
--   how                 the kind of point the price stands on: HOW_LISTING, HOW_SALE, HOW_GUESS, HOW_OUTSIDE; 0 none
--   bound               1 where the sales' bound held the price under the listings' quarter mark
--   voices, spread      the voices behind the price; the spread around it as a share of it
--   markLow, markHigh   the prices an eighth of the weight under and over the price's mark
--   from, weightAt      the point the price stands on: its place in the array of its kind (`how`: In.listing*,
--                       In.sale*, In.going* or In.outside*), and its weight; 0 with no price
--   lowWeight           the weight its voices are read over (the low half, of the sales alone where they bound it)
--   weightListings, weightSeen, weightGuessed, weightOutside   the weight of each kind of point
--   outside, outsideFits   the group's outside figure as given, to show
-- Price.Ages(In, Out) -> day, week, older, outside, newest, oldest   for the figures study's log alone (James,
-- 2026-12-09, 23:58: "we need to make sure that we're not using outdated data in our weights for what a fair price
-- is"): of the weight the head group's voices are read over (lowWeight), the weight of the points seen in the last
-- day, from a day to a week ago and longer ago, and the outside figure's (it has no age); and the age in seconds of
-- the newest and of the oldest point there with any weight (nil with none). A listing is aged from its put-up, as
-- the rule weighs it; a sale from its time (a day's sum: the middle of its day); a going from the scan that found it
-- gone. The bands weigh nothing. Reads what Price.Of left for the item; writes nothing; feeds no figure.
-- Price.ByUnits(In, Out) -> price, bound   for the figures study's log alone (James, 2026-12-09: "the stack of 200
-- should count pretty much 200 times the other listings"): the head group's price by the same two marks, were
-- every point also weighed by its units: a listing and a going by their stack, a sale and a day's sum by their
-- units over their sales; the outside figure, whose units are not kept, left out; the sales' bound with one sale's
-- doubt in units (the group's units a sale seen, 1 with none); bound 1 where it made the price. Reads the weights
-- Price.Of left; writes nothing of Out; feeds no figure.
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

-- The price is the mark this far up the weight: the median of the lower half ("a median, but on one side of it").
local LOW_SHARE = 0.25
-- The spread is read this far either side of the price's mark: half of LOW_SHARE, so the band stays on the low side.
local BAND = 0.125
-- A trader with no traffic figure weighs as the median trader: one read says nothing either way.
local UNKNOWN_RANK = 0.5
-- The outside figure is one voice: it weighs as one sale seen today.
local OUTSIDE_WEIGHT = 1
-- One point's worth of doubt: the weight that stands above the sales in their bound, and beside the sales seen
-- where they back a guess. Evidence must outweigh it to speak.
local DOUBT = 1
-- The usual spread around an item's price, as a share of it: what a price is taken to have before its own points
-- can show theirs. The median over the 72 items of the owner's log (test/engine/rule/proof.lua prints it).
local USUAL_SPREAD = 0.15
-- What a confidence of 70 means: the price is known to within this share of itself (one standard error).
local SURE, SURE_ERROR = 0.70, 0.10

local LISTING, SEEN, GUESS, OUTSIDE = Price.HOW_LISTING, Price.HOW_SALE, Price.HOW_GUESS, Price.HOW_OUTSIDE
local DAY = 86400
local exp, floor, sqrt, log, huge = math.exp, math.floor, math.sqrt, math.log, math.huge
-- The standard error of a mark at LOW_SHARE, in spreads read over 2 x BAND of the weight, for one voice.
local QUARTER_ERROR = sqrt(LOW_SHARE * (1 - LOW_SHARE)) / (2 * BAND)
local S0 = SURE_ERROR / log(1 / SURE)

-- The points of the item under way, by position p: its listings (1 to `listed`), then its sales (to `sold`), its goings (to
-- `gone`) and its outside figures (to `points`), each in In's order. So what a point is, and its fact's place, follow from
-- p (PointOf) and are kept nowhere. The group's key and the price for one stand in Sorted's arrays, which put them in order;
-- `weigh` is that sort's spare array, free once it is over: the weight of the point at order[k], in order of price.
local listed, sold, gone, points = 0, 0, 0, 0
local order, keys, prices, weigh = Sorted.order, Sorted.first, Sorted.second, Sorted.spare
local lowEnd = {}               -- by group: the point that ends the low half its voices are read over (Price.Ages)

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

local function AddListings(In, Out, from, to)
  local rank, turn, mid, now = In.traderRank, In.traderTurn, In.turnMid, In.now
  local by, groups, weights = Out.by, Out.listingGroup, Out.listingWeight
  for i = from, to do
    local trader, ends = In.listingTrader[i], In.listingEnds[i]
    local weight = 0
    if ends > now then
      local days = (now - (ends - Evidence.LISTING_S)) / DAY
      weight = (rank[trader] or UNKNOWN_RANK) * exp(-(turn[trader] or mid) * (days > 0 and days or 0))
    end
    weights[i], keys[i], prices[i] = weight, KeyOf(In, by, groups[i]), In.listingEach[i]
  end
end

-- A sale seen weighs as many sales as its record holds, each aged at the median trader's turnover.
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
-- (Chance.Of, by what Chance.Pass worked out before it); Guess finishes both once the sales seen beside it are in order.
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
-- sales seen and guessed), each at SHARES of its own total. MarksOf begins the two for the run, Mark walks it on, and
-- MarksEnd gives the unreached their points: true where the sales' quarter was reached.
local SHARES = { LOW_SHARE - BAND, LOW_SHARE, LOW_SHARE + BAND, 2 * LOW_SHARE }
local UNDER, PRICE, OVER, SIDE = 1, 2, 3, 4
local mark, markTo, marked, markLast, reached = {}, {}, 0, 0, 0                -- of every point
local soldMark, soldTo, soldMarked, soldLast, soldReached = {}, {}, 0, 0, 0    -- of the sales alone

local function MarksOf(total, sold)
  for m = 1, SIDE do
    markTo[m], soldTo[m] = SHARES[m] * total, SHARES[m] * sold
  end
  marked, markLast, reached, soldMarked, soldLast, soldReached = 0, 0, 0, 0, 0, 0
end

-- The points order[from..to] walked; true where nothing past them can move a mark that is read: every point's four
-- stand, and the sales' four with them or their quarter still not reached (it is then no lower than every point's).
local function Mark(from, to)
  for k = from, to do
    local weight = weigh[k]
    if weight > 0 then
      markLast, reached = k, reached + weight
      while marked < SIDE and reached >= markTo[marked + 1] do
        marked = marked + 1
        mark[marked] = k
      end
      local p = order[k]
      if p > listed and p <= gone then
        soldLast, soldReached = k, soldReached + weight
        while soldMarked < SIDE and soldReached >= soldTo[soldMarked + 1] do
          soldMarked = soldMarked + 1
          soldMark[soldMarked] = k
        end
      end
      if marked == SIDE and (soldMarked == SIDE or soldMarked < PRICE) then
        return true
      end
    end
  end
  return false
end

local function MarksEnd()
  local bounds = soldMarked >= PRICE
  for m = marked + 1, SIDE do
    mark[m] = markLast
  end
  for m = soldMarked + 1, SIDE do
    soldMark[m] = soldLast
  end
  return bounds
end

-- The voices among a run of points, over the sales alone where `salesOnly`: the lesser of their weight and of the number
-- of voices that weight is spread over, (sum)^2 / (sum of squares). The listings and goings of one district, or of one
-- trader standing alone, are one voice; each sale seen, and the outside figure, its own. Hear walks order[from..to] on;
-- Voices gives them and their weight, and empties what Hear keeps (which Fresh does for an item let go half way).
local voice, heard, spoke = {}, {}, 0
local voiceWeight, voiceSquares = 0, 0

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

-- The confidence in a price with `voices` behind it and `spread` around it (a share of the price). One voice
-- shows no spread of its own, so the spread seen counts for the voices past the first and the usual spread for
-- DOUBT's one. Cut to a whole number, never rounded up: a figure never claims more than was computed (one voice
-- computes 39.59 and reads 39, below the first band).
local function Confidence(voices, spread)
  if voices <= 0 then
    return 1
  end
  local free = voices > 1 and voices - 1 or 0
  local usual = (free * spread + USUAL_SPREAD * DOUBT) / (free + DOUBT)
  local conf = floor(100 * exp(-QUARTER_ERROR * usual / sqrt(voices) / S0))
  return conf < 1 and 1 or conf > 99 and 99 or conf
end

-- The group under way: its number, the points order[first..last] it holds (last 0 until they are walked), which of its
-- walks it is in and the next place in that; the weight of each kind of point and of the sales seen; Guess's place among
-- the prices; and of the item, the heaviest group and its weight.
local group, first, last, walk, at = 0, 1, 0, 1, 1
local sum, seen = { 0, 0, 0, 0 }, 0
local under, run, each = 0, 0, nil
local heaviest, most = 0, -1

-- The first walk: the group's points told their group, and the weight of each put in its place in the order, up to the first
-- of another. Returns where it stopped, and whether the group ends there.
local function Weigh(In, Out, to)
  local g, key = group, keys[order[first]]
  for k = at, to do
    local p = order[k]
    if keys[p] ~= key then
      return k, true
    end
    if p <= listed then
      Out.listingGroup[p], weigh[k] = g, Out.listingWeight[p]
    elseif p <= sold then
      local weight = Out.saleWeight[p - listed]
      Out.saleGroup[p - listed], weigh[k] = g, weight
      seen = seen + weight
    elseif p <= gone then
      Out.goingGroup[p - sold], weigh[k] = g, Out.goingWeight[p - sold]
    else
      local fits = In.outsideFits[p - gone]
      weigh[k] = fits == 1 and OUTSIDE_WEIGHT or 0
      if fits == 1 or Out.by.outsideFits[g] ~= 1 then     -- (shown: the one that fits, whatever a mismatch beside it costs)
        Out.by.outside[g], Out.by.outsideFits[g] = prices[p], fits
      end
    end
  end
  return to + 1, to == points
end

-- The second: each going its chance and its weight, and the weight of each kind of point into `sum`. Going up in price,
-- `under` is the weight of the sales seen below the price under way, so `seen - under` is what was paid at that price or
-- more: a going that went free takes that share where it is the greater.
local function Guess(In, Out, to)
  for k = at, to do
    local p, weight = order[k], weigh[k]
    if prices[p] ~= each then
      under, run, each = under + run, 0, prices[p]
    end
    if p <= listed then
      sum[LISTING] = sum[LISTING] + weight
    elseif p <= sold then
      run, sum[SEEN] = run + weight, sum[SEEN] + weight
    elseif p > gone then
      sum[OUTSIDE] = sum[OUTSIDE] + weight
    elseif weight > 0 then
      local i = p - sold
      local chance, backed = Out.goingChance[i], (seen - under) / (seen + DOUBT)
      if backed > chance and In.goingHow[i] == Evidence.WENT_FREE then
        chance = backed
      end
      weight = weight * chance
      Out.goingChance[i], weigh[k], Out.goingWeight[i] = chance, weight, weight
      sum[GUESS] = sum[GUESS] + weight
    end
  end
end

-- The price is the quarter mark of all the group's points, or the sales' own bound where that is lower: the quarter mark
-- among the sales seen and guessed with DOUBT's weight standing above them all. The spread and the voices are read in
-- whichever of the two made the price: true where the sales did.
local function Bound(Out)
  local salesOnly = MarksEnd() and prices[order[soldMark[PRICE]]] < prices[order[mark[PRICE]]]
  Out.by.bound[group] = salesOnly and 1 or 0
  return salesOnly
end

-- The group's figures, its voices heard over the low half that ends at `side`.
local function Write(Out, marks)
  local by, g = Out.by, group
  local p = order[marks[PRICE]]
  local how, from = PointOf(p)
  local price, low, high = prices[p], prices[order[marks[UNDER]]], prices[order[marks[OVER]]]
  local voices, lowWeight = Voices()
  lowEnd[g] = order[marks[SIDE]]
  local spread = price > 0 and (high - low) / price or 0
  by.price[g], by.how[g], by.markLow[g], by.markHigh[g] = price, how, low, high
  by.from[g], by.weightAt[g], by.lowWeight[g] = from, weigh[marks[PRICE]], lowWeight
  by.voices[g], by.spread[g], by.conf[g] = voices, spread, Confidence(voices, spread)
end

local function Unpriced(Out)
  local by, g = Out.by, group
  by.price[g], by.how[g], by.conf[g], by.voices[g], by.spread[g], by.markLow[g], by.markHigh[g] = 0, 0, 0, 0, 0, 0, 0
  by.from[g], by.weightAt[g], by.lowWeight[g] = 0, 0, 0
end

-- One walk of the group under way on, over the points up to `to`; true once that walk is over.
local WALKS = {}
WALKS[1] = function(In, Out, to)
  if at == first then
    local by, key = Out.by, keys[order[first]]
    by.level[group], by.quality[group] = (key - key % 8) / 8, key % 8
    by.outside[group], by.outsideFits[group] = 0, 0
    sum[LISTING], sum[SEEN], sum[GUESS], sum[OUTSIDE], seen = 0, 0, 0, 0, 0
  end
  local ended
  at, ended = Weigh(In, Out, to < points and to or points)
  if ended then
    last, under, run, each = at - 1, 0, 0, nil
  end
  return ended
end
WALKS[2] = function(In, Out, to)
  Guess(In, Out, to)
  if to < last then
    return false
  end
  local by, g = Out.by, group
  local whole = sum[LISTING] + sum[SEEN] + sum[GUESS] + sum[OUTSIDE]
  by.weightListings[g], by.weightSeen[g] = sum[LISTING], sum[SEEN]
  by.weightGuessed[g], by.weightOutside[g] = sum[GUESS], sum[OUTSIDE]
  if whole > most then
    heaviest, most = g, whole
  end
  MarksOf(whole, sum[SEEN] + sum[GUESS] + DOUBT)
  return true
end
WALKS[3] = function(_, _, to)
  return Mark(at, to) or to == last
end
local salesOnly, marks = false, mark
WALKS[4] = function(In, Out, to)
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
    for n = 1, spoke do
      voice[heard[n]] = 0
    end
    spoke, voiceWeight, voiceSquares = 0, 0, 0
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

function Price.Of(In, Out)
  Passes.Whole(Price.PASSES, In, Out)
end

-- Price.Ages' sums: the weight in each band of age, the outside figure's, and the newest and oldest age.
local aged = { day = 0, week = 0, older = 0, outside = 0, newest = nil, oldest = nil }

local function Aged(weight, age)
  age = age > 0 and age or 0
  if age < DAY then
    aged.day = aged.day + weight
  elseif age < 7 * DAY then
    aged.week = aged.week + weight
  else
    aged.older = aged.older + weight
  end
  aged.newest = (not aged.newest or age < aged.newest) and age or aged.newest
  aged.oldest = (not aged.oldest or age > aged.oldest) and age or aged.oldest
end

function Price.Ages(In, Out)
  local g, last = Out.group, lowEnd[Out.group]
  aged.day, aged.week, aged.older, aged.outside, aged.newest, aged.oldest = 0, 0, 0, 0, nil, nil
  if Out.price <= 0 or not last then
    return 0, 0, 0, 0, nil, nil
  end
  local L, S, G = In.listings, In.sales, In.goings
  local lastEach = last <= L and In.listingEach[last] or last <= L + S and In.saleEach[last - L]
    or last <= L + S + G and In.goingEach[last - L - S] or In.outsideEach[last - L - S - G]
  -- A point stands in the low half that ends at point `last` (priced lastEach) where it is cheaper, or as cheap and
  -- no later in Price.Of's points: listings, then sales, goings and outsides, each in its own order.
  local salesOnly, now = Out.bound == 1, In.now
  for i = 1, salesOnly and 0 or L do
    local each = In.listingEach[i]
    if (each < lastEach or each == lastEach and i <= last) and Out.listingGroup[i] == g and Out.listingWeight[i] > 0 then
      Aged(Out.listingWeight[i], now - In.listingEnds[i] + Evidence.LISTING_S)
    end
  end
  for i = 1, S do
    local each = In.saleEach[i]
    if (each < lastEach or each == lastEach and L + i <= last) and Out.saleGroup[i] == g and Out.saleWeight[i] > 0 then
      Aged(Out.saleWeight[i], now - In.saleTime[i])
    end
  end
  for i = 1, G do
    local each = In.goingEach[i]
    if (each < lastEach or each == lastEach and L + S + i <= last) and Out.goingGroup[i] == g
      and Out.goingWeight[i] > 0 then
      Aged(Out.goingWeight[i], now - In.goingTime[i])
    end
  end
  local key = Out.level * 8 + Out.quality
  for i = 1, salesOnly and 0 or In.outsides do
    local each = In.outsideEach[i]
    if (each < lastEach or each == lastEach and L + S + G + i <= last) and In.outsideFits[i] == 1
      and OutsideKey(In, i) == key then
      aged.outside = aged.outside + OUTSIDE_WEIGHT
    end
  end
  return aged.day, aged.week, aged.older, aged.outside, aged.newest, aged.oldest
end

-- (The points as Price.Of lays them, ordered by price alone; one of another group weighs nothing.)
local function UnitWeight(In, Out, g, p)
  local kind, i = PointOf(p)
  if kind == LISTING then
    return Out.listingGroup[i] == g and Out.listingWeight[i] * In.listingStack[i] or 0
  elseif kind == SEEN then
    return Out.saleGroup[i] == g and Out.saleWeight[i] / In.saleCount[i] * In.saleUnits[i] or 0
  end
  return Out.goingGroup[i] == g and Out.goingWeight[i] * In.goingStack[i] or 0
end

function Price.ByUnits(In, Out)
  local g, units, sales, whole, seenOrGone = Out.group, 0, 0, 0, 0
  Lay(In)
  for i = 1, In.sales do
    if Out.saleGroup[i] == g then
      units, sales = units + In.saleUnits[i], sales + In.saleCount[i]
    end
  end
  for p = 1, gone do
    local weight = UnitWeight(In, Out, g, p)
    whole, seenOrGone = whole + weight, seenOrGone + (p > listed and weight or 0)
    keys[p] = 0
    prices[p] = p <= listed and In.listingEach[p] or p <= sold and In.saleEach[p - listed] or In.goingEach[p - sold]
  end
  Sorted.Begin(gone)
  while not Sorted.Piece(huge) do end
  for k = 1, gone do
    weigh[k] = UnitWeight(In, Out, g, order[k])
  end
  MarksOf(whole, seenOrGone + DOUBT * (sales > 0 and units / sales or 1))
  Mark(1, gone)
  local bounds, price = MarksEnd(), mark[PRICE]
  if bounds and price > 0 and prices[order[soldMark[PRICE]]] < prices[order[price]] then
    return prices[order[soldMark[PRICE]]], 1
  end
  return price > 0 and prices[order[price]] or 0, 0
end

GM.Price = Price
