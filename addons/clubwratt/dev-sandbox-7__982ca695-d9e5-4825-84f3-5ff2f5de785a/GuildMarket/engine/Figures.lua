-- Figures: the one function that makes an item's figures from its facts.
--
--   Figures.Of(item, now) -> F     reads the item's listings, sales and goings, the outside figure of each kind
--                                  met, the settings and the traders' table, runs the rules (Price, Pace, Deal)
--                                  and fills the one record F, which it returns. F is the same table for every
--                                  item and is good until the next call. A second call for the same item in the
--                                  same minute, with no fact, setting, outside table or trader figure changed
--                                  since, answers from what the first made. It makes no garbage once warm.
--
-- THE RECORD F: what a surface may read. Gold is for one unit unless a name says total; a time is seconds since
-- 1970; a span is seconds unless a name says hours; a flag is 1 or 0; "none" is 0, never nil.
--   item, now            the item the record is of, and the clock it was made at
--   has                  1 where the Market holds the item: a listing of it stands
--   bare                 1 where the game was never asked the item's category: `category` is then its sort's own
--   sort, category       Items.Sort's answer; its category, a place in Figures.CATEGORIES (the game's answer for
--                        the item's first kind, kept in facts/Answers; with none, gear for a gear name, else other)
--   filed                where a trader's Browse tab files the item's first kind: facts/Answers' filing code (0
--                        not asked, Answers.NOWHERE filed nowhere)
--   THE LEVEL SHOWN (the level of the listing that represents the item; with no listing, the level most is
--   known of): level, quality (0 where quality is not told apart), and of that level
--     price, conf, how   the Fair Price, its confidence 1 to 99, and what it stands on (Price.HOW_*)
--     bound              1 where the sales held the price under the listings' mark
--     voices, spread, markLow, markHigh     the voices behind it, its spread as a share, the prices either side
--     outside, outsideFits                  the outside figure as given, and 1 where it is of this item and quality
--     rate, proven       sales a day in the stretch that made the pace, and what they prove
--     sold, days         the sales that stretch holds and its length in days (3 or 28; 0 none)
--     wait, tier         hours a well-priced listing waits (0 not known); the Sells tier 0 to 6
--     known, seen, seenEach   sales known in 28 days; sales seen in the days counted and their price for one
--     fast, offer        1 for a fast seller; the traders it is on offer at
--   groups               how many levels the item has figures for (Figures.Level reads another's)
--   THE ITEM'S STANDING LISTINGS
--     count, units, total, traders          how many, their units, the gold they ask in all, the traders
--     lowEach, lowStack, lowTotal, lowTrader, lowEnds, lowKind, lowSeller
--                        the cheapest for one: its price for one, stack, price, trader (number), end, kind and
--                        the seller's place at that trader
--     soonest, newest    when the first of them runs out; when the latest read that saw one of them was
--     rep                the place of the listing that stands for the item (for Figures.Listing), and of it:
--     repEach, repStack, repTotal, repTrader, repEnds, repKind, repSeller
--     margin, percent    what it leaves sold again at the Fair Price, gold, and that as a percent of its price
--     floor, deal, why   the floor it was held to; 1 for a deal; why not (Deal.WHY_*)
--     frame, scalp       1 for the gold frame; 1 for a scalp candidate
--     put, age, seenAt   when it was put up, how long ago, when it was last seen standing
--     sortSales          the Sells sort's value
--   COUNTS OF FACTS
--     listings           the places Figures.Listing reads (the standing listings)
--     sales              the guilds' sales seen in the days counted, of every level
--     goings, gone       the goings kept (Figures.Going reads them); those neither bought nor put up again
--   AFTER Figures.Sell(stack, level, quality, trader): sellFair, sellFairTotal, sellQuick, sellQuickTotal, sellBeat,
--     sellBeatNear (trader: that of the store he lists into, Sell.Of); the level shown becomes the kind's. AFTER Figures.SellAt(total, stack): sellEach, sellBrings and Depth's figures:
--     ahead, cheaper, tied, waitAt (hours), tierAt, trend (percent a day), trendKnown, trendStep
--   AFTER Figures.Against(each): againstLow, againstOutside, againstGuild, againstFair: the price for one `each`
--     against lowEach, the outside figure where it fits (outsideFits 1), seenEach and price, as percents over (above
--     0) or under (below 0); 0 where that figure is 0 (Sell.Against)
--
-- All of these read the item last made, in the same step:
--   Figures.Level(level, quality) -> price, conf, how, tier, wait, outside, outsideFits
--                                  the figures of one level of a gear name (all 0 where nothing is known of it)
--   Figures.Kind(kind) -> level, quality    the level and quality of one of the item's kinds
--   Figures.Listing(i) -> kind, trader, stack, total, each, ends, seller, margin, percent, deal, why, weight, level, price
--                                  standing listing i with the rule's verdict on it (Deal.Listing), its weight
--                                  in the price, and the Fair Price of its own level
--   Figures.Judge(kind, stack, total) -> margin, percent, deal, price
--                                  a listing of those facts that no standing listing counts (his own) under the
--                                  same verdict (Deal.Judge) against its own level's group, and that Fair Price;
--                                  all 0 where no group of its level is priced
--   Figures.Find(kind, trader, stack, total, from) -> i or nothing    the standing listing of those facts (the first
--                                   at or after `from`, 1 where not given)
--   Figures.Going(i) -> kind, trader, stack, total, each, when, how, window, clear, chance, level
--                                  going i: how it went (1 to 5), its window in seconds, and the chance the
--                                  rule gives it of having been a sale
--   Figures.Sell(stack, level, quality, trader), Figures.SellAt(total, stack)
--                                  run the rule Sell (SellAt runs Depth through it) and copy what they wrote into F
--
--   Figures.Seen(i)                when standing listing i was last seen standing (facts/Still: Still.SeenAt, the
--                                  read open as the making began), seconds; F.seenAt is the representative's
--   Figures.Hear(fn)               fn(item, F) is called after each making, every fn in the order they were handed
--                                  in (the index writes its codes there first, as engine loads before features;
--                                  the tooltip's kept figures are refreshed there)
--   Figures.Standing(item, now) -> count, lowEach   the item's standing listings walked alone, with the rule's own
--                                  filter: what F.count and F.lowEach would be, for a fraction of a making's time
--                                  and no garbage (it reads no other fact)
--   Figures.Place(item) -> category, filed   what F.category and F.filed would be, from the kept answers of the
--                                  item's first kind alone: no figure is made and no garbage
--   Figures.SETTINGS               the names of the settings the rules read (below): a change of one of them moves
--                                  figures, a change of any other moves none
--   Figures.CATEGORIES             the names of the categories, by number (facts/Answers' list)
--
-- What sells alike. A plain item, and an item by its key, is one level (0) whatever the form. A gear name has a
-- level for each rank its kinds are of: the rank the game answered for the link's level code (facts/Answers:
-- the level, or 1,000 + the champion points); with no answer kept, the link's level under 50 and 1,000 + its
-- subtype at 50, so each subtype is a level of its own until the answer comes. Within a level a gear's
-- qualities are priced apart, but for a piece of the set collection (the game's answer), whose qualities pool.
--
-- The settings the rules read are declared here with Evidence's defaults: keep, dealGold, quickGold, fastSales,
-- minTier, frameConf, frameDays, frameGold, framePercent, daysCounted, listPercent, bumpPercent.
local GM = GuildMarket
local Signal = GM.Signal
local Settings = GM.Settings
local Outside = GM.Outside
local Answers = GM.Answers
local Items = GM.Items
local Listings = GM.Listings
local Sales = GM.Sales
local Goings = GM.Goings
local Reads = GM.Reads
local TraderTable = GM.TraderTable
local Evidence = GM.Evidence
local Price = GM.Price
local Pace = GM.Pace
local Deal = GM.Deal
local Sell = GM.Sell
local Still = GM.Still

local Figures = {}

Figures.CATEGORIES = Answers.CATEGORIES

local GEAR_CATEGORY, OTHER_CATEGORY = GM.Categories.CODE.gear, GM.Categories.CODE[GM.Categories.OTHER]
local LISTING_S = Evidence.LISTING_S
local DAY = 86400
local SETTINGS = { "keep", "dealGold", "quickGold", "fastSales", "minTier", "frameConf", "frameDays", "frameGold",
  "framePercent", "daysCounted", "listPercent", "bumpPercent" }
Figures.SETTINGS = SETTINGS

local floor = math.floor
local In, Out = Evidence.In, Evidence.Out

for i = 1, #SETTINGS do
  Settings.Default(SETTINGS[i], In[SETTINGS[i]])
end
In.traderRank, In.traderTurn, In.traderPlace, In.traderWatch3, In.traderWatch28, In.traderOwn = TraderTable.Arrays()
In.districtAt, In.weekAt = TraderTable.DistrictAt, TraderTable.WeekAt

local F = {
  item = 0, now = 0, has = 0, sort = 0, category = 0, filed = 0, bare = 0, groups = 0,
  level = 0, quality = 0, price = 0, conf = 0, how = 0, bound = 0, voices = 0, spread = 0, markLow = 0, markHigh = 0,
  outside = 0, outsideFits = 0, rate = 0, proven = 0, sold = 0, days = 0, wait = 0, tier = 0, known = 0, seen = 0,
  seenEach = 0, fast = 0, offer = 0,
  count = 0, units = 0, total = 0, traders = 0,
  lowEach = 0, lowStack = 0, lowTotal = 0, lowTrader = 0, lowEnds = 0, lowKind = 0, lowSeller = 0,
  soonest = 0, newest = 0, rep = 0,
  repEach = 0, repStack = 0, repTotal = 0, repTrader = 0, repEnds = 0, repKind = 0, repSeller = 0,
  margin = 0, percent = 0, floor = 0, deal = 0, why = 0, frame = 0, scalp = 0, put = 0, age = 0, seenAt = 0, sortSales = 0,
  listings = 0, sales = 0, goings = 0, gone = 0,
  ahead = 0, cheaper = 0, tied = 0, waitAt = 0, tierAt = 0, trend = 0, trendKnown = 0, trendStep = 0,
  sellFair = 0, sellFairTotal = 0, sellQuick = 0, sellQuickTotal = 0, sellBeat = 0, sellBeatNear = 0, sellEach = 0,
  sellBrings = 0,
  againstLow = 0, againstOutside = 0, againstGuild = 0, againstFair = 0,
}

-- Beside In's arrays, by the same places: what a listing and a going are that the rules do not read.
local listKind, listTotal, listSeller, listSeen = {}, {}, {}, {}
local goneKind, goneTotal = {}, {}
-- The item's kinds met in this making: each one's level, quality and item id, read once.
local kindRun, kindLevel, kindQuality, kindId = {}, {}, {}, {}
local used, usedCount, kindCount = {}, 0, 0
local run, gear = 0, false
local outsideKey = {}

local heard, hearers = {}, 0

-- The level a gear's kind is of.
local function LevelOf(subtype, level)
  local rank = Answers.Rank(subtype * 51 + level)
  if rank and rank > 0 then
    return rank
  end
  return level < 50 and level or 1000 + subtype
end

-- What a second ask of the same item is answered from.
local memoItem, memoMinute, memoTouches, memoSettings, memoOutside, memoTraders = nil, 0, 0, 0, 0, 0
local touches, settingsVersion = 0, -1

local function Touched()
  touches = touches + 1
end
Signal.On("item touched", Touched)
Signal.On("item folded", Touched)

function Figures.Hear(fn)
  hearers = hearers + 1
  heard[hearers] = fn
end

local function KindOf(kind)
  if kindRun[kind] ~= run then
    kindRun[kind] = run
    if kind >= 1 and kind <= kindCount then
      local id, subtype, level, quality = Items.Kind(kind)
      kindId[kind], kindQuality[kind], kindLevel[kind] = id, quality, gear and LevelOf(subtype, level) or 0
      usedCount = usedCount + 1
      used[usedCount] = kind
    else
      kindId[kind], kindQuality[kind], kindLevel[kind] = 0, 1, 0
    end
  end
  return kindLevel[kind], kindQuality[kind]
end

-- The read open (Reads.Began), as the making began: its trader (0 for none) and when it began.
local openTrader, openBegan = 0, 0

local function FillListings(item, now)
  local newest, n = 0, 0
  for i = 1, Listings.Open(item) do
    local kind, trader, stack, price, ends, seller = Listings.Read(i)
    if Listings.Stands(ends, now) and stack > 0 then
      local level, quality = KindOf(kind)
      local put = ends - LISTING_S
      local seen = Still.SeenAt(trader, put, openTrader, openBegan)
      TraderTable.Watch(trader)
      Evidence.Listing(price / stack, stack, level, quality, trader, ends, seen > put and seen - put or 0, kind)
      n = n + 1
      listKind[n], listTotal[n], listSeller[n], listSeen[n] = kind, price, seller, seen
      newest = seen > newest and seen or newest
    end
  end
  F.newest = newest
end

local function FillSales(item, now)
  local since, counted = now - In.daysCounted * DAY, 0
  for i = 1, Sales.Open(item) do
    local kind, guildId, quantity, price, time = Sales.Read(i)
    if quantity > 0 then
      local level, quality = KindOf(kind)
      Evidence.Sale(price / quantity, quantity, 1, time, guildId, level, quality)
      counted = counted + (time >= since and 1 or 0)
    end
  end
  for i = 1, Sales.OpenSums(item) do
    local kind, guildId, sales, units, gold, day = Sales.ReadSum(i)
    if units > 0 then
      local level, quality = KindOf(kind)
      Evidence.Sale(gold / units, units, sales, day + DAY / 2, guildId, level, quality)
      counted = counted + (day + DAY / 2 >= since and sales or 0)
    end
  end
  F.sales = counted
end

local function FillGoings(item)
  local n, gone = 0, 0
  for i = 1, Goings.Open(item) do
    local kind, trader, stack, price, when, how, left, window, clear = Goings.Read(i)
    if stack > 0 then
      local level, quality = KindOf(kind)
      how = how > Evidence.WENT_BOTH and how - Goings.SEARCH or how
      TraderTable.Watch(trader)
      local cut = TraderTable.Cut(trader)
      Evidence.Going(price / stack, stack, when, window * 3600, how, clear, trader, level, quality,
        TraderTable.DistrictAt(trader, when - window * 1800), cut and when - window * 1800 <= cut and 1 or nil, kind,
        when + left * 3600 - LISTING_S)
      n = n + 1
      goneKind[n], goneTotal[n] = kind, price
      if how == Evidence.WENT_FREE or how == Evidence.WENT_UNDERCUT then
        gone = gone + 1
      end
    end
  end
  F.goings, F.gone = n, gone
end

-- The outside figure of each kind met, once for an item id and quality.
local function FillOutside()
  local keys = 0
  for u = 1, usedCount do
    local kind = used[u]
    local key = kindId[kind] * 8 + kindQuality[kind]
    local known = false
    for k = 1, keys do
      known = known or outsideKey[k] == key
    end
    if not known then
      keys = keys + 1
      outsideKey[keys] = key
      local each, fits = Outside.Figure(kindId[kind], kindQuality[kind])
      if each and each > 0 then
        Evidence.Outside(each, fits == 1 and 1 or 0, kindLevel[kind], kindQuality[kind])
      end
    end
  end
end

-- The figures of the level shown, as the rules left them in Out.
local function CopyHead()
  F.groups, F.level, F.quality = Out.groups, Out.level, Out.quality
  F.price, F.conf, F.how, F.bound = Out.price, Out.conf, Out.how, Out.bound
  F.voices, F.spread, F.markLow, F.markHigh = Out.voices, Out.spread, Out.markLow, Out.markHigh
  F.outside, F.outsideFits = Out.outside, Out.outsideFits
  F.rate, F.proven, F.sold, F.days, F.wait, F.tier = Out.rate, Out.proven, Out.sold, Out.days, Out.wait, Out.tier
  F.known, F.seen, F.seenEach, F.fast, F.offer = Out.known, Out.seen, Out.seenEach, Out.fast, Out.offer
end

local function CopyListings()
  F.count, F.units, F.total, F.traders, F.soonest = Out.count, Out.units, Out.total, Out.traders, Out.soonest
  F.has, F.listings = Out.count > 0 and 1 or 0, In.listings
  local low, rep = Out.low, Out.rep
  if low > 0 then
    F.lowEach, F.lowStack, F.lowTotal, F.lowTrader = In.listingEach[low], In.listingStack[low], listTotal[low], In.listingTrader[low]
    F.lowEnds, F.lowKind, F.lowSeller = In.listingEnds[low], listKind[low], listSeller[low]
  else
    F.lowEach, F.lowStack, F.lowTotal, F.lowTrader, F.lowEnds, F.lowKind, F.lowSeller = 0, 0, 0, 0, 0, 0, 0
  end
  F.rep = rep
  if rep > 0 then
    F.repEach, F.repStack, F.repTotal, F.repTrader = In.listingEach[rep], In.listingStack[rep], listTotal[rep], In.listingTrader[rep]
    F.repEnds, F.repKind, F.repSeller = In.listingEnds[rep], listKind[rep], listSeller[rep]
    F.put = In.listingEnds[rep] - LISTING_S
  else
    F.repEach, F.repStack, F.repTotal, F.repTrader, F.repEnds, F.repKind, F.repSeller, F.put = 0, 0, 0, 0, 0, 0, 0, 0
  end
  F.margin, F.percent, F.floor, F.deal, F.why = Out.margin, Out.percent, Out.floor, Out.deal, Out.why
  -- (seen as Figures.Seen says it, so the Market's Seen and an item page's are one value)
  F.frame, F.scalp, F.age, F.seenAt, F.sortSales = Out.frame, Out.scalp, Out.age, rep > 0 and listSeen[rep] or 0, Out.sortSales
end

local function Settle(now)
  TraderTable.At(now)
  if Settings.Version() ~= settingsVersion then
    settingsVersion = Settings.Version()
    for i = 1, #SETTINGS do
      In[SETTINGS[i]] = Settings.Get(SETTINGS[i])
    end
  end
  In.turnMid, In.watched, In.recent, In.ownGuilds = TraderTable.Shared()
end

-- The item's place among the categories, as F holds it: its category, filing, whether the game was never asked its
-- category, whether its first kind is a set's piece, and its kinds (their run left open, for Items.Kind).
local function Placing(item, isGear)
  local count = Items.Kinds(item)
  local _, category, _, _, piece, filed = Answers.Of(count > 0 and Items.Kind(1) or 0)
  return category or (isGear and GEAR_CATEGORY or OTHER_CATEGORY), filed or 0, category == nil, piece, count
end

function Figures.Place(item)
  local category, filed = Placing(item, Items.Sort(item) == Items.GEAR)
  return category, filed
end

function Figures.Of(item, now)
  local minute = floor(now / 60)
  if item == memoItem and minute == memoMinute and touches == memoTouches and Settings.Version() == memoSettings
      and Outside.Version() == memoOutside and TraderTable.Version() == memoTraders then
    return F
  end
  Settle(now)
  Evidence.Begin(now)
  run, usedCount = run + 1, 0
  local sort = Items.Sort(item) or Items.UNKNOWN
  gear = sort == Items.GEAR
  local category, filed, bare, piece
  category, filed, bare, piece, kindCount = Placing(item, gear)
  In.byQuality = (gear and not piece) and 1 or 0
  F.item, F.now, F.sort = item, now, sort
  F.category, F.bare, F.filed = category, bare and 1 or 0, filed
  openTrader, openBegan = Reads.Began()
  FillListings(item, now)
  FillSales(item, now)
  FillGoings(item)
  FillOutside()
  Price.Of(In, Out)
  Pace.Of(In, Out)
  Deal.Of(In, Out)
  CopyHead()
  CopyListings()
  memoItem, memoMinute, memoTouches = item, minute, touches
  memoSettings, memoOutside, memoTraders = Settings.Version(), Outside.Version(), TraderTable.Version()
  for i = 1, hearers do
    heard[i](item, F)
  end
  return F
end

function Figures.Level(level, quality)
  local by = Out.by
  for g = 1, Out.groups do
    if by.level[g] == level and (In.byQuality ~= 1 or by.quality[g] == quality) then
      return by.price[g], by.conf[g], by.how[g], by.tier[g], by.wait[g], by.outside[g], by.outsideFits[g]
    end
  end
  return 0, 0, 0, 0, 0, 0, 0
end

function Figures.Kind(kind)
  kindCount = Items.Kinds(F.item)
  kindRun[kind] = nil
  return KindOf(kind)
end

function Figures.Listing(i)
  local margin, percent, deal, why = Deal.Listing(In, Out, i)
  return listKind[i], In.listingTrader[i], In.listingStack[i], listTotal[i], In.listingEach[i], In.listingEnds[i],
    listSeller[i], margin, percent, deal, why, Out.listingWeight[i], In.listingLevel[i], Out.by.price[Out.listingGroup[i]]
end

function Figures.Judge(kind, stack, total)
  kindCount = Items.Kinds(F.item)
  local level, quality = KindOf(kind)
  local by = Out.by
  for g = 1, Out.groups do
    if by.level[g] == level and (In.byQuality ~= 1 or by.quality[g] == quality) then
      local margin, percent, deal = Deal.Judge(In, Out, g, stack, total)
      return margin, percent, deal, by.price[g]
    end
  end
  return 0, 0, 0, 0
end

function Figures.Find(kind, trader, stack, total, from)
  for i = from or 1, In.listings do
    if listTotal[i] == total and In.listingStack[i] == stack and In.listingTrader[i] == trader and listKind[i] == kind then
      return i
    end
  end
  return nil
end

function Figures.Going(i)
  return goneKind[i], In.goingTrader[i], In.goingStack[i], goneTotal[i], In.goingEach[i], In.goingTime[i], In.goingHow[i],
    In.goingWindow[i], In.goingClear[i], Out.goingChance[i], In.goingLevel[i]
end

local function CopyDepth()
  F.ahead, F.cheaper, F.tied, F.waitAt, F.tierAt = Out.ahead, Out.cheaper, Out.tied, Out.waitAt, Out.tierAt
  F.trend, F.trendKnown, F.trendStep = Out.trend, Out.trendKnown, Out.trendStep
end

function Figures.Sell(stack, level, quality, trader)
  Sell.Of(In, Out, stack, level, quality, trader)
  CopyHead()
  F.sellFair, F.sellFairTotal, F.sellQuick, F.sellQuickTotal = Out.sellFair, Out.sellFairTotal, Out.sellQuick, Out.sellQuickTotal
  F.sellBeat, F.sellBeatNear = Out.sellBeat, Out.sellBeatNear
  memoItem = nil
end

function Figures.SellAt(total, stack)
  Sell.At(In, Out, total, stack)
  F.sellEach, F.sellBrings = Out.sellEach, Out.sellBrings
  CopyDepth()
end

function Figures.Against(each)
  local outside = F.outsideFits == 1 and F.outside or 0
  F.againstLow, F.againstOutside = Sell.Against(each, F.lowEach), Sell.Against(each, outside)
  F.againstGuild, F.againstFair = Sell.Against(each, F.seenEach), Sell.Against(each, F.price)
end

function Figures.Seen(i)
  return listSeen[i]
end

-- (FillListings' filter, then Deal's Walk: a listing stands where its end is past now and its stack is over 0; the
-- cheapest is the least price for one.)
function Figures.Standing(item, now)
  local count, low = 0, 0
  for i = 1, Listings.Open(item) do
    local _, _, stack, price, ends = Listings.Read(i)
    if Listings.Stands(ends, now) and stack > 0 then
      local each = price / stack
      count = count + 1
      low = (low == 0 or each < low) and each or low
    end
  end
  return count, low
end

GM.Figures = Figures
