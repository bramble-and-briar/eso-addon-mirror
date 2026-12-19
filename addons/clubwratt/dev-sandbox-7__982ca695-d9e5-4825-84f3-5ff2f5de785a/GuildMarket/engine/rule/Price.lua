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
local exp, floor, sqrt, log = math.exp, math.floor, math.sqrt, math.log
local sort = table.sort
-- The standard error of a mark at LOW_SHARE, in spreads read over 2 x BAND of the weight, for one voice.
local QUARTER_ERROR = sqrt(LOW_SHARE * (1 - LOW_SHARE)) / (2 * BAND)
local S0 = SURE_ERROR / log(1 / SURE)

-- The points of the item under way, by position: price for one, weight, kind, the group's key, and the fact's place
-- in its own array. `order` holds the positions sorted by group and price.
local pointEach, pointWeight, pointKind, pointKey, pointFrom = {}, {}, {}, {}, {}
local points = 0
local order, ordered = {}, 0
local lowEnd = {}               -- by group: the point that ends the low half its voices are read over (Price.Ages)

local function Add(each, weight, kind, key, from)
  local k = points + 1
  points = k
  pointEach[k], pointWeight[k], pointKind[k], pointKey[k], pointFrom[k] = each, weight, kind, key, from
end

-- A group's key: its level, and its quality where quality sets the price.
local function KeyOf(In, level, quality)
  return level * 8 + (In.byQuality == 1 and quality or 0)
end

local function AddListings(In, Out)
  local rank, turn, mid, now = In.traderRank, In.traderTurn, In.turnMid, In.now
  for i = 1, In.listings do
    local trader, ends = In.listingTrader[i], In.listingEnds[i]
    local weight = 0
    if ends > now then
      local days = (now - (ends - Evidence.LISTING_S)) / DAY
      weight = (rank[trader] or UNKNOWN_RANK) * exp(-(turn[trader] or mid) * (days > 0 and days or 0))
    end
    Out.listingWeight[i] = weight
    Add(In.listingEach[i], weight, LISTING, KeyOf(In, In.listingLevel[i], In.listingQuality[i]), i)
  end
end

-- A sale seen weighs as many sales as its record holds, each aged at the median trader's turnover.
local function AddSales(In, Out)
  local mid, now = In.turnMid, In.now
  for i = 1, In.sales do
    local days = (now - In.saleTime[i]) / DAY
    local weight = In.saleCount[i] * exp(-mid * (days > 0 and days or 0))
    Out.saleWeight[i] = weight
    Add(In.saleEach[i], weight, SEEN, KeyOf(In, In.saleLevel[i], In.saleQuality[i]), i)
  end
end

-- A going is put in with its recency as its weight and, in Out.goingChance, its chance of having been a sale
-- (Chance.Of); Guess finishes both once the sales seen beside it are in order. One that cannot be a sale weighs
-- nothing.
local function AddGoings(In, Out)
  local mid, now, own = In.turnMid, In.now, In.goingOwn
  if Chance.Measured(In) then
    Chance.Judge(In)
  end
  for i = 1, In.goings do
    local weight, chance = 0, 0
    if In.goingHow[i] ~= Evidence.WENT_BOUGHT and own[i] ~= 1 then
      local days = (now - In.goingTime[i] + In.goingWindow[i] / 2) / DAY
      weight, chance = exp(-mid * (days > 0 and days or 0)), Chance.Of(In, i)
    end
    Out.goingChance[i], Out.goingWeight[i] = chance, weight
    Add(In.goingEach[i], weight, GUESS, KeyOf(In, In.goingLevel[i], In.goingQuality[i]), i)
  end
end

local function AddOutsides(In)
  for i = 1, In.outsides do
    Add(In.outsideEach[i], In.outsideFits[i] == 1 and OUTSIDE_WEIGHT or 0, OUTSIDE,
      KeyOf(In, In.outsideLevel[i], In.outsideQuality[i]), i)
  end
end

-- Positions in order of group, then price, then position: strict, so equal points keep one order.
local function Before(a, b)
  local keyA, keyB = pointKey[a], pointKey[b]
  if keyA ~= keyB then
    return keyA < keyB
  end
  local eachA, eachB = pointEach[a], pointEach[b]
  if eachA ~= eachB then
    return eachA < eachB
  end
  return a < b
end

local function Sort()
  for k = 1, points do
    order[k] = k
  end
  for k = points + 1, ordered do
    order[k] = nil
  end
  ordered = points
  sort(order, Before)
end

-- The mark at `share` of the weight `total` among order[first..last], over the sales alone where `salesOnly`: the
-- place in `order` of the point at which the running weight reaches that share, and true. Where it never does:
-- the last point that weighs anything (0 where none does), and false. A point of next to no weight is next to
-- never a mark, so the marks move by weight and not by how many points there are.
local function MarkAt(first, last, total, share, salesOnly)
  local target, reached, at = share * total, 0, 0
  for k = first, last do
    local p = order[k]
    local weight = pointWeight[p]
    if weight > 0 and not (salesOnly and pointKind[p] ~= SEEN and pointKind[p] ~= GUESS) then
      at, reached = k, reached + weight
      if reached >= target then
        return k, true
      end
    end
  end
  return at, false
end

-- The voices among order[first..last], over the sales alone where `salesOnly`: the lesser of their weight and of
-- the number of voices that weight is spread over, (sum)^2 / (sum of squares). The listings and goings of one
-- district, or of one trader standing alone, are one voice; each sale seen, and the outside figure, its own.
local voice, heard = {}, {}
local function Voices(In, first, last, salesOnly)
  local weight, squares, spoke = 0, 0, 0
  for k = first, last do
    local p = order[k]
    local w, kind = pointWeight[p], pointKind[p]
    if w > 0 and (kind == SEEN or kind == OUTSIDE and not salesOnly) then
      weight = weight + w
      squares = squares + w * w / (kind == SEEN and In.saleCount[pointFrom[p]] or 1)
    elseif w > 0 and (kind == GUESS or kind == LISTING and not salesOnly) then
      local trader = kind == LISTING and In.listingTrader[pointFrom[p]] or In.goingTrader[pointFrom[p]]
      local place = kind == LISTING and (In.traderPlace[trader] or 0) or In.goingPlace[pointFrom[p]]
      local key = place > 0 and -place or trader
      if (voice[key] or 0) == 0 then
        spoke = spoke + 1
        heard[spoke] = key
      end
      weight, voice[key] = weight + w, (voice[key] or 0) + w
    end
  end
  for n = 1, spoke do
    local key = heard[n]
    squares, voice[key] = squares + voice[key] * voice[key], 0
  end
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

-- Gives each going of order[first..last] its chance and its weight. Going up in price, `under` is the weight of
-- the sales seen below the price under way, so `seen - under` is what was paid at that price or more: a going that
-- went free takes that share where it is the greater.
local function Guess(In, Out, first, last, seen)
  local under, run, each = 0, 0, nil
  for k = first, last do
    local p = order[k]
    if pointEach[p] ~= each then
      under, run, each = under + run, 0, pointEach[p]
    end
    local kind, weight = pointKind[p], pointWeight[p]
    if kind == SEEN then
      run = run + weight
    elseif kind == GUESS and weight > 0 then
      local i = pointFrom[p]
      local chance, backed = Out.goingChance[i], (seen - under) / (seen + DOUBT)
      if backed > chance and In.goingHow[i] == Evidence.WENT_FREE then
        chance = backed
      end
      Out.goingChance[i], pointWeight[p], Out.goingWeight[i] = chance, weight * chance, weight * chance
    end
  end
end

-- The weight of each kind of point in order[first..last], kept in `sum`; tells each fact its group g on the way.
local sum = { 0, 0, 0, 0 }
local function Weigh(In, Out, g, first, last)
  local seen = 0
  for k = first, last do
    local p = order[k]
    local kind, from = pointKind[p], pointFrom[p]
    if kind == LISTING then
      Out.listingGroup[from] = g
    elseif kind == SEEN then
      Out.saleGroup[from] = g
      seen = seen + pointWeight[p]
    elseif kind == GUESS then
      Out.goingGroup[from] = g
    else
      Out.by.outside[g], Out.by.outsideFits[g] = pointEach[p], In.outsideFits[from]
    end
  end
  Guess(In, Out, first, last, seen)
  sum[LISTING], sum[SEEN], sum[GUESS], sum[OUTSIDE] = 0, 0, 0, 0
  for k = first, last do
    local p = order[k]
    sum[pointKind[p]] = sum[pointKind[p]] + pointWeight[p]
  end
end

-- Prices the group whose points are order[first..last], as group g. Gives back the group's whole weight.
-- The price is the quarter mark of all its points, or the sales' own bound where that is lower: the quarter mark
-- among the sales seen and guessed with DOUBT's weight standing above them all. The spread and the voices are
-- read in whichever of the two made the price.
local function Group(In, Out, g, first, last)
  local by = Out.by
  by.outside[g], by.outsideFits[g] = 0, 0
  Weigh(In, Out, g, first, last)
  local whole = sum[LISTING] + sum[SEEN] + sum[GUESS] + sum[OUTSIDE]
  local total, salesOnly = whole, false
  local at = MarkAt(first, last, total, LOW_SHARE, false)
  local bound, reached = MarkAt(first, last, sum[SEEN] + sum[GUESS] + DOUBT, LOW_SHARE, true)
  if reached and pointEach[order[bound]] < pointEach[order[at]] then
    at, total, salesOnly = bound, sum[SEEN] + sum[GUESS] + DOUBT, true
  end
  by.bound[g] = salesOnly and 1 or 0
  by.weightListings[g], by.weightSeen[g] = sum[LISTING], sum[SEEN]
  by.weightGuessed[g], by.weightOutside[g] = sum[GUESS], sum[OUTSIDE]
  if at == 0 then
    by.price[g], by.how[g], by.conf[g], by.voices[g], by.spread[g], by.markLow[g], by.markHigh[g] = 0, 0, 0, 0, 0, 0, 0
    by.from[g], by.weightAt[g], by.lowWeight[g] = 0, 0, 0
    return whole
  end
  local price = pointEach[order[at]]
  local low = pointEach[order[MarkAt(first, last, total, LOW_SHARE - BAND, salesOnly)]]
  local high = pointEach[order[MarkAt(first, last, total, LOW_SHARE + BAND, salesOnly)]]
  local side = MarkAt(first, last, total, 2 * LOW_SHARE, salesOnly)
  local voices, lowWeight = Voices(In, first, side, salesOnly)
  lowEnd[g] = order[side]
  local spread = price > 0 and (high - low) / price or 0
  by.price[g], by.how[g], by.markLow[g], by.markHigh[g] = price, pointKind[order[at]], low, high
  by.from[g], by.weightAt[g], by.lowWeight[g] = pointFrom[order[at]], pointWeight[order[at]], lowWeight
  by.voices[g], by.spread[g], by.conf[g] = voices, spread, Confidence(voices, spread)
  return whole
end

-- The group of the cheapest listing; with no listing, the group that weighs most.
local function HeadOf(In, Out, heaviest)
  local best, cheapest = heaviest, nil
  for i = 1, In.listings do
    local each = In.listingEach[i]
    if not cheapest or each < cheapest then
      best, cheapest = Out.listingGroup[i], each
    end
  end
  return best
end

function Price.Of(In, Out)
  points = 0
  AddListings(In, Out)
  AddSales(In, Out)
  AddGoings(In, Out)
  AddOutsides(In)
  Sort()
  local g, first, heaviest, most = 0, 1, 0, -1
  while first <= points do
    local key, last = pointKey[order[first]], first
    while last < points and pointKey[order[last + 1]] == key do
      last = last + 1
    end
    g = g + 1
    Out.by.level[g] = (key - key % 8) / 8
    Out.by.quality[g] = key % 8
    local total = Group(In, Out, g, first, last)
    if total > most then
      heaviest, most = g, total
    end
    first = last + 1
  end
  Out.groups = g
  Evidence.Head(HeadOf(In, Out, heaviest))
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
      and KeyOf(In, In.outsideLevel[i], In.outsideQuality[i]) == key then
      aged.outside = aged.outside + OUTSIDE_WEIGHT
    end
  end
  return aged.day, aged.week, aged.older, aged.outside, aged.newest, aged.oldest
end

function Price.ByUnits(In, Out)
  local g, units, sales = Out.group, 0, 0
  points = 0
  for i = 1, In.listings do
    if Out.listingGroup[i] == g then
      Add(In.listingEach[i], Out.listingWeight[i] * In.listingStack[i], LISTING, 0, i)
    end
  end
  for i = 1, In.sales do
    if Out.saleGroup[i] == g then
      Add(In.saleEach[i], Out.saleWeight[i] / In.saleCount[i] * In.saleUnits[i], SEEN, 0, i)
      units, sales = units + In.saleUnits[i], sales + In.saleCount[i]
    end
  end
  for i = 1, In.goings do
    if Out.goingGroup[i] == g then
      Add(In.goingEach[i], Out.goingWeight[i] * In.goingStack[i], GUESS, 0, i)
    end
  end
  Sort()
  local whole, sold = 0, 0
  for k = 1, points do
    whole = whole + pointWeight[k]
    sold = sold + (pointKind[k] == LISTING and 0 or pointWeight[k])
  end
  local at = MarkAt(1, points, whole, LOW_SHARE, false)
  local bound, reached = MarkAt(1, points, sold + DOUBT * (sales > 0 and units / sales or 1), LOW_SHARE, true)
  if reached and at > 0 and pointEach[order[bound]] < pointEach[order[at]] then
    return pointEach[order[bound]], 1
  end
  return at > 0 and pointEach[order[at]] or 0, 0
end

GM.Price = Price
