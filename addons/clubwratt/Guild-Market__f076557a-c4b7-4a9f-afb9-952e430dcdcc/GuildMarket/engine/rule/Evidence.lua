-- Evidence: one item's facts as plain numbers, and the one record of the figures the rules make of them.
--
-- This file is the contract between the item function (which fills `In` from the facts) and the rules under
-- engine/rule (which read `In` and write `Out`). Both tables are made once and reused for every item: a rule makes no
-- table, and what it wrote is good until the next item is begun.
--
-- HOW AN ITEM IS RUN
--   Evidence.Begin(now)                    empties the counts; the arrays keep their room
--   Evidence.Room(NAME, n) -> true or false   the arrays of In[NAME] ("listings", "sales", "goings") given room for n
--                                          facts, one array a call: true once all have it (THE ROOM, below)
--   Evidence.Listing(...) / Sale(...) / Going(...) / Outside(...)   one call a fact, in any order
--   Price.Of(In, Out)                      the Fair Price of every group, the weight of every listing and going
--   Pace.Of(In, Out)                       how fast every group sells
--   Deal.Of(In, Out)                       the row's figures, the listing that represents the item, the deal
--   (each of those three also as Price.PASSES, Pace.PASSES, Deal.PASSES, run a piece at a time: engine/rule/Passes)
--   Sell.Of(In, Out, stack, level, quality, trader)   on demand: the Create Listing figures for the kind held
--   Depth.Stand(In, Out)                   on demand: what a price of the head group is held against, and the trend
--   Sell.At(In, Out, total, stack)         on demand: what a price in the box brings, those ahead of it and its wait,
--                                          against what Stand took, whatever item was made since
--
-- GROUPS. Evidence is pooled only over what sells alike. A group is the listings, sales and goings of one level
-- (and, where `In.byQuality` is 1, of one quality). A plain item gives every fact level 0 and has one group; a gear
-- name has a group for each level it is seen at. Each group has its own price, confidence and pace, in `Out.by`;
-- the group shown as the item's own (its figures copied to `Out.price`, `Out.conf` ...) is the head: the group of the
-- listing that represents the item.
--
-- UNITS. Gold is for one unit unless a name says total. A time is the game's timestamp in seconds; a span is
-- seconds unless a name says hours or days. A share is 0 to 1. A flag is 1 or 0. "None" is 0, never nil.
--
-- THE ROOM. Every array here stays as long as the longest item made it, for the whole UI load, in a pool of memory all
-- add-ons share (16 bytes a number on the console: his heaviest item has 4,081 facts). So a number is kept once: what
-- follows from others is worked out where it is read (a listing's price in all, its level from its group), and nothing is
-- kept beside these that they hold. And Lua doubles an array as it fills, handing back the smaller one each time: grown all
-- at once, side by side, they would leave as much again in blocks that no later one fits. So arrays are grown one after
-- another, before the facts come (Room, Grown), each through the blocks the one before it left.
--   Evidence.Grown(arrays, n) -> true or false   the first of `arrays` shorter than n made that long; true once none is
--
-- IN: what the item function fills
--   now                 the clock, seconds
--   SETTINGS (they stay between items; the item function writes them when the settings change)
--   keep                the share of a sale's price the seller keeps after the trader's fee and cut (0.92)
--   dealGold            the least profit that makes a deal, gold (5,000)
--   quickGold           the same for a fast seller, gold (3,000)
--   fastSales           sales seen in the days counted that make a fast seller; 0 switches it off (20)
--   minTier             the least Sells tier of a deal, 0 to 6 (1)
--   frameConf           the least confidence of a gold frame's price, 1 to 99 (40)
--   frameDays           a gold frame's item sells within this many days: its wait under it (7, a week)
--   frameGold           the least profit of a gold frame, gold (10,000)
--   framePercent        the least return of a gold frame, percent; 0 for any (10)
--   daysCounted         the days the sales figures of a row count (7)
--   listPercent         how far under its base a start price is put, percent (3)
--   bumpPercent         how far one press moves a start price, percent of its base (1)
--   byQuality           1 where the item's quality sets its price (gear outside sets, glyphs, companion gear); set before
--                       the item is priced, which lets a quality that sets nothing go
--   THE TRADERS (arrays by trader number, owned by the traders' table and only referenced here; a trader with no
--   figure yet holds nil in rank, reach and turn, but for the reach of one whose guild may hold no trader this week)
--   traderRank[t]       its traffic as a share of the traders it is at or above, 0 to 1 (the busiest 1)
--   traderReach[t]      its traffic as a share of a busy trader's, 0 to 1 (facts/TraderTable: Reach)
--   traderTurn[t]       the share of its listings that turn over in a day (went and new, halved, over those held)
--   traderPlace[t]      the number of the district it stands in this week; 0 where it stands alone or is not known
--   traderWatch3[t]     the hours it was under watch in the last 72, each weighed by e^(-age / 48 h)
--   traderWatch28[t]    the hours it was under watch in the last 28 days
--   traderOwn[t]        1 for a trader of one of the player's own guilds
--   turnMid             the turnover of the median trader, a day
--   watched             traders of other guilds with a watch figure
--   recent              those of them watched in the last 72 hours
--   ownGuilds           the player's guilds (1 at the least)
--   STANDING LISTINGS of other sellers, not past their end (listings = how many)
--   listingEach[i]      asked for one, gold
--   listingStack[i]     units
--                       (its level and quality: Out.listingGroup)
--   listingTrader[i]    its trader's number
--   listingEnds[i]      when it runs out
--   listingAge[i]       the age it had when it was last seen standing, seconds; under 0, by half an hour at the most,
--                       where that was before the hour its end says it was put up: the rules take it as 0
--   listingKind[i]      its kind's number (facts/Items): which copies are of one kind (engine/rule/Chance)
--   listingSeller[i]    its seller's place at that trader, 0 where none is handed in; no rule reads it
--   SALES the guilds saw, the player's own purchases left out (sales = how many records)
--   saleEach[i]         paid for one, gold (a day's sum: its gold over its units)
--   saleUnits[i]        units sold
--   saleCount[i]        sales the record holds: 1, or the sales of a day's sum
--   saleTime[i]         when (a day's sum: the middle of its day)
--   saleGuild[i]        the guild's number
--                       (its level and quality: Out.saleGroup)
--   GOINGS: listings found gone between two reads (goings = how many)
--   goingEach[i]        asked for one, gold
--   goingStack[i]       units
--   goingTime[i]        when it was found gone
--   goingWindow[i]      how long before that it was last seen standing, seconds
--   goingHow[i]         how it went: one of the WENT codes below, and Evidence.OWN more where the guilds' own history
--                       speaks for what went: its trader is of one of his guilds, or of a guild he has left and the
--                       middle of its window lies at or before the cut (the guild's newest sale read: TraderTable.Cut).
--                       Such a going weighs nothing: its sale, if it was one, is among the sales seen
--   goingClear[i]       0 to 9, written when it was found gone: how clear it stood of cheaper copies, as nine
--                       times the chance that a shopper met none worth the walk: 9 / (1 + C) rounded, where C adds
--                       up the cheaper listings of its kind then standing at other traders, each counting its
--                       trader's rank (0.5 where it has none; 1 where that trader stands in the going's own
--                       district) times how much cheaper it was, as a share of the going's price. 9 where nothing
--                       cheaper stood elsewhere.
--   goingTrader[i]      its trader's number
--                       (its district: districtAt, the middle of its window. For a window astride the weekly change
--                       that is the week of its longer part. Its level and quality: Out.goingGroup)
--   goingKind[i]        its kind's number (facts/Items), as listingKind
--   goingPut[i]         when it was put up (its hours left as it went, and the 30 days a listing runs)
--   districtAt(trader, time)   the district a trader stood in at a time, numbered as traderPlace, 0 where it stood
--                       alone (TraderTable.DistrictAt); by default its traderPlace
--   THE SALE CHANCE (engine/rule/Chance)
--   weekAt(time) -> k, from, to   the trader week a time falls in (TraderTable.WeekAt); by default one week always
--   chanceSold[c], chanceKnown[c]   by Chance.Cell, the 60 cells this UI load prices with: of his own traders'
--                       goings with a known fate, the sold and the known, each going by its situation's share
--                       (engine/SaleRates, read from the saved tree as the load opens; 0 with none)
--   THE OUTSIDE FIGURES, one for each kind it is known for (outsides = how many)
--   outsideEach[i]      the figure for one, gold
--   outsideFits[i]      1 where it is of this item and this quality; 0 where it is of another quality or of a mixed
--                       population (it is then shown and prices nothing)
--   outsideLevel[i], outsideQuality[i]   the kind it is for
--
-- OUT: what the rules write (the file of each rule lists its own fields)
--   groups, group       how many groups; the head group (0 with none)
--   by.<name>[g]        every figure of a group; Evidence.Head(g) copies each to Out.<name>
--   listingGroup[i], listingWeight[i], saleGroup[i], saleWeight[i], goingGroup[i], goingChance[i], goingWeight[i]
--                       by position, beside In's arrays. A group, as the fact is handed in, is its level and quality in
--                       one number under 0 (OfKind); Price puts the group's number, 1 up, in its place, and from then on
--                       the fact's level is Out.by.level[group]
--   goingStood[i], goingNone[i], goingBand[i]   what Chance judged a going by (Chance.Situations)
--   and the item's own figures that Deal, Depth and Sell write, each a plain field or an array by row
local GM = GuildMarket

local Evidence = {}

-- A listing runs this long from when it is put up (the game's own term), so `ends` tells when it was put up.
Evidence.LISTING_S = 30 * 86400

-- How a listing went.
Evidence.WENT_BOUGHT = 1    -- the player bought it: no sale to anyone else
Evidence.WENT_FREE = 2      -- gone, and nothing cheaper of it was left at its trader
Evidence.WENT_UNDERCUT = 3  -- gone while a cheaper one stayed at its trader
Evidence.WENT_REPOSTED = 4  -- its seller put it up again
Evidence.WENT_BOTH = 5      -- a cheaper one stayed and it was put up again
Evidence.OWN = 8            -- added to any of them (goingHow, above)

local In = {
  now = 0,
  keep = 0.92, dealGold = 5000, quickGold = 3000, fastSales = 20, minTier = 1, frameConf = 40, frameDays = 7,
  frameGold = 10000, framePercent = 10, daysCounted = 7, listPercent = 3, bumpPercent = 1, byQuality = 0,
  traderRank = {}, traderReach = {}, traderTurn = {}, traderPlace = {}, traderWatch3 = {}, traderWatch28 = {}, traderOwn = {},
  turnMid = 0.08, watched = 0, recent = 0, ownGuilds = 1,
  listings = 0, listingEach = {}, listingStack = {}, listingTrader = {}, listingEnds = {}, listingAge = {},
  listingKind = {}, listingSeller = {},
  sales = 0, saleEach = {}, saleUnits = {}, saleCount = {}, saleTime = {}, saleGuild = {},
  goings = 0, goingEach = {}, goingStack = {}, goingTime = {}, goingWindow = {}, goingHow = {}, goingClear = {},
  goingTrader = {}, goingKind = {}, goingPut = {},
  chanceSold = {}, chanceKnown = {},
  outsides = 0, outsideEach = {}, outsideFits = {}, outsideLevel = {}, outsideQuality = {},
}
for c = 1, 60 do                -- (Chance.CELLS: 4 hows, 3 situations, 5 bands)
  In.chanceSold[c], In.chanceKnown[c] = 0, 0
end
In.districtAt = function(trader)
  return In.traderPlace[trader] or 0
end
In.weekAt = function()
  return 0, -math.huge, math.huge
end

local Out = {
  groups = 0, group = 0,
  by = {},
  listingGroup = {}, listingWeight = {}, saleGroup = {}, saleWeight = {},
  goingGroup = {}, goingChance = {}, goingWeight = {}, goingStood = {}, goingNone = {}, goingBand = {},
  -- Deal
  count = 0, units = 0, total = 0, traders = 0, low = 0, soonest = 0, rep = 0, margin = 0, percent = 0, floor = 0,
  deal = 0, why = 0, frame = 0, scalp = 0, age = 0, seenAt = 0, sortSales = 0,
  -- Depth
  ahead = 0, cheaper = 0, tied = 0, waitAt = 0, tierAt = 0, trend = 0, trendKnown = 0, trendStep = 0,
  -- Sell
  sellFair = 0, sellFairTotal = 0, sellQuick = 0, sellQuickTotal = 0, sellBeat = 0, sellBeatAt = 0, sellBeatNear = 0,
  sellEach = 0, sellBrings = 0,
}

Evidence.In, Evidence.Out = In, Out

-- Every figure a group has. A rule writes Out.by.<name>[g]; Head copies the head group's to Out.<name>.
local BY = {
  -- Price
  "level", "quality", "price", "conf", "how", "bound", "voices", "spread", "markLow", "markHigh",
  "weightListings", "weightSeen", "weightGuessed", "weightOutside", "outside", "outsideFits", "from", "weightAt",
  "lowWeight", "faster", "usual", "finds", "aside",
  -- Pace
  "rate", "proven", "sold", "wait", "tier", "days", "offer", "known", "seen", "seenEach", "fast",
}
for i = 1, #BY do
  Out.by[BY[i]] = {}
  Out[BY[i]] = 0
end

function Evidence.Begin(now)
  In.now = now
  In.listings, In.sales, In.goings, In.outsides = 0, 0, 0, 0
end

function Evidence.Grown(arrays, n)
  for a = 1, #arrays do
    local array = arrays[a]
    local from = #array
    if from < n then
      for i = from + 1, n do
        array[i] = 0
      end
      return false
    end
  end
  return true
end

-- By the count's name: the arrays that hold a number for each such fact, and the facts they all have room for.
local BESIDE = {
  listings = { In.listingEach, In.listingStack, In.listingTrader, In.listingEnds, In.listingAge, In.listingKind,
    In.listingSeller, Out.listingGroup, Out.listingWeight },
  sales = { In.saleEach, In.saleUnits, In.saleCount, In.saleTime, In.saleGuild, Out.saleGroup, Out.saleWeight },
  goings = { In.goingEach, In.goingStack, In.goingTime, In.goingWindow, In.goingHow, In.goingClear, In.goingTrader,
    In.goingKind, In.goingPut, Out.goingGroup, Out.goingChance, Out.goingWeight, Out.goingStood, Out.goingNone,
    Out.goingBand },
}
local room = { listings = 0, sales = 0, goings = 0 }

function Evidence.Room(name, n)
  if n > room[name] then
    if not Evidence.Grown(BESIDE[name], n) then
      return false
    end
    room[name] = n
  end
  return true
end

-- A fact's level and quality as one number under 0, which stands where its group's number will.
local function OfKind(level, quality)
  return -1 - level * 8 - quality
end

function Evidence.Listing(each, stack, level, quality, trader, ends, age, kind, seller)
  local i = In.listings + 1
  In.listings = i
  In.listingEach[i], In.listingStack[i], In.listingTrader[i], In.listingEnds[i] = each, stack, trader, ends
  In.listingAge[i], In.listingKind[i], In.listingSeller[i] = age, kind or 0, seller or 0
  Out.listingGroup[i] = OfKind(level, quality)
end

function Evidence.Sale(each, units, count, time, guild, level, quality)
  local i = In.sales + 1
  In.sales = i
  In.saleEach[i], In.saleUnits[i], In.saleCount[i], In.saleTime[i] = each, units, count, time
  In.saleGuild[i], Out.saleGroup[i] = guild, OfKind(level, quality)
end

-- `own`: 1 where the guilds' history speaks for it (Evidence.OWN); nothing hands in its trader's traderOwn. `kind`:
-- goingKind, 0 where none is handed in. `put`: goingPut; nothing hands in its time less the 30 days a listing runs (the
-- earliest it can have been put up).
function Evidence.Going(each, stack, time, window, how, clear, trader, level, quality, own, kind, put)
  local i = In.goings + 1
  In.goings = i
  In.goingEach[i], In.goingStack[i], In.goingTime[i], In.goingWindow[i] = each, stack, time, window
  In.goingHow[i] = (own or In.traderOwn[trader]) == 1 and how + Evidence.OWN or how
  In.goingClear[i], In.goingTrader[i], In.goingKind[i] = clear, trader, kind or 0
  In.goingPut[i], Out.goingGroup[i] = put or time - Evidence.LISTING_S, OfKind(level, quality)
end

function Evidence.Outside(each, fits, level, quality)
  local i = In.outsides + 1
  In.outsides = i
  In.outsideEach[i], In.outsideFits[i], In.outsideLevel[i], In.outsideQuality[i] = each, fits, level, quality
end

-- Shows group g as the item's own: each of its figures is copied to Out.<name>. With g = 0 every one reads 0.
function Evidence.Head(g)
  Out.group = g
  for name, values in pairs(Out.by) do
    Out[name] = g > 0 and values[g] or 0
  end
end

GM.Evidence = Evidence
