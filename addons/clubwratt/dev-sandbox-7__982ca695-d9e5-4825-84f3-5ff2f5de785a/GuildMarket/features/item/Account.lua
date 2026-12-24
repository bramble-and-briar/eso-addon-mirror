-- ItemAccount: the account of one item's price in the log, written when the item's pages open: the inputs of the
-- price that weighed most as the rule read them, so a reader of an export can follow how the figures were made.
-- The log's buffer is shared by every add-on, so an account is at most forty-two lines and an item's is written once
-- a UI load.
--
--   ItemAccount.Open(item)   asks for the item's account. Written as a job of the queue (rank BACKGROUND), a line a
--                            piece while the frame's share lasts, the item's making its first pieces, never on a tooltip. Asked again for an item whose
--                            account was begun since the UI loaded, nothing. Asked for another item, the account
--                            under way stops. Asked where the support log is off (base/Log.On: LibConsoleLogger
--                            absent or switched off as the add-on loaded), nothing: no job, no figure worked out
--
-- The lines, each under the area "item" (base/Log.lua):
--   the item: name, number, kinds, the level and quality shown
--   its rows: the standing listings, the cheapest, the one that stands for it; then its Listings page's rows, those
--     from scans and his own (facts/Own, which price nothing), with the age of the oldest of his lists they are in
--   the price: the Fair Price, its confidence, what it stands on (how), its voices, spread and marks, whether its
--     sales held it down, and the one record it stands on (Price's `from`): its kind (a listing, a sale, a day's
--     sales at a guild, a going, the outside figure), price for one, units, age and where, and its weight as a
--     share of the weight its voices are read over; then, of that weight, the shares seen in the last day, from a
--     day to a week ago and longer ago, and the outside figure's (Price.Ages: a listing aged from its put-up, a sale
--     from its time, a going from the scan that found it gone; bands for reading only, they weigh nothing), and how
--     long ago the newest and the oldest record there with any weight were; the outside figure and whether it fits
--     (a figure that does not fit prices nothing)
--   the pace: tier and wait, the rate and what proves it; the deal: margin, percent, floor, verdict, frame
--   the lot of the listing that stands for it (its stack K): the Fair Price were every record weighed by its units
--     (Price.ByUnits), beside today's and the outside figure; the units standing under each (Depth.Units), and the
--     lot's margin at each (written where a listing stands for it and it has a price; of an item of more than LOT_MOST
--     facts the price by units is left out: working it out is one uncut piece, 44 ms on the console of his heaviest)
--   Sells against its goings: the wait beside how long the goings it counts as sold (chance above 0, of the level
--     shown) stood, as the Sales page's Duration column has them (from the hours each had left as found gone and
--     its window): how many, their chance, the median and the range, and the mean weighed by chance of the
--     reciprocals (the harmonic mean, which undoes a long stand's greater chance of being seen)
--   the TOP standing listings that weighed most in the price (Evidence.Out.listingWeight): price for one, stack,
--     level, trader with its guild and its rank (TraderTable.Rank, 0 to 1), when it ends, its weight in the
--     price, its margin and percent, deal or not
--   the TOP sales the rule read that weighed most (Evidence.In's sales of the item, a day's sums among them;
--     Evidence.Out.saleWeight), each with whether a cheaper listing of its level was within a buyer's reach at
--     that sale's minute: one that stood through it (put up, as its end says to the hour, at or before it, and
--     seen standing at or after it: a standing listing at Figures.Seen, a going as its window began) at the
--     sale's own trader, else at a trader of its place that week (Stands: "in its district" where both traders'
--     places name the same district, "in its place (district not known)" where one names none); "maybe" where it was last seen
--     before and found gone after; "across the weekly change" where its guild's place that week is not kept and
--     it was seen in another week; the cheapest, or the cheapest of those that give as many units for no more
--     gold. Where none: whether its trader, and how many other traders of its place, were watched across it (a
--     pair of whole reads, Traders.Line, on either side); with neither, not known. A day's sum keeps no hour
--   the TOP listings found gone that weighed most (Evidence.Out.goingWeight): price for one, stack, trader and
--     rank, when found gone, its window, how it went, how clear it stood of cheaper copies (0 to 9), the chance
--     the rule gives it of having been a sale, and the same test of cheaper copies through its window (from last
--     seen to found gone), at its trader and in its place
--   the end, with the counts of each, those left out among them
-- Numbers are whole gold (Text.Whole), shares to three places; spans compact (Text.Span).
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Log = GM.Log
local Work = GM.Work
local Items = GM.Items
local Traders = GM.Traders
local TraderTable = GM.TraderTable
local Evidence = GM.Evidence
local Figures = GM.Figures
local Own = GM.Own
local Listings = GM.Listings
local Runs = GM.Runs
local Sales = GM.Sales
local Goings = GM.Goings
local Stands = GM.Stands
local Price = GM.Price
local Depth = GM.Depth
local Deal = GM.Deal

local ItemAccount = {}

local TOP = 11                  -- of each kind: with the head's eight lines and the end's one, forty-two lines
local WALK = 256                -- the stored records a piece walks: about a millisecond of the console's
local LOT_MOST = 1000            -- some 11 ms of the console's, a frame's share
local HOW = { [0] = "nothing", "the listings standing", "the sales his guilds saw", "listings that went",
  "the outside figure" }
local WENT = { "he bought it", "gone, nothing cheaper left at its trader", "gone while a cheaper one stayed",
  "its seller put it up again", "a cheaper one stayed and it was put up again" }

local Whole, Span = Text.Whole, Text.Span
local In, Out = Evidence.In, Evidence.Out
local LISTING_S = Evidence.LISTING_S
local HOUR = 3600
local RUN_H = LISTING_S / HOUR
local WEEK_S = 7 * 86400        -- a trader week: the game's weekly change of traders (Stands)

local begun = {}                -- by item: true once its account was begun since the UI loaded
local picked = {}               -- the places of the heaviest of one kind, heaviest first (the job's scratch)
local left = {}                 -- by going's place: the hours it had left as found gone (Goings'), the job's scratch
local middles = {}              -- the middles of the counted goings' stands, the job's scratch
local placeRun, placeWeek, placeOf, placeNamed = {}, {}, {}, {}   -- by trader: its guild's place in a week, and
                                                                   -- whether it names a district, kept for one account
local run = 0
local job = nil

local function Share(n)
  return Text.Format("%.3f", n)
end

-- The places of the TOP heaviest of weights[1..n] into `picked`, heaviest first, the earlier first among equals;
-- returns how many.
local function Pick(weights, n)
  local count = 0
  for i = 1, n do
    local weight = weights[i]
    if count < TOP or weight > weights[picked[count]] then
      if count < TOP then
        count = count + 1
      end
      local at = count
      while at > 1 and weights[picked[at - 1]] < weight do
        picked[at] = picked[at - 1]
        at = at - 1
      end
      picked[at] = i
    end
  end
  return count
end

-- His listings of the item standing now (Listings.Stands), in all his guilds' lists, and when the oldest of those
-- lists was read (0: one never was).
local function His(item)
  local n, oldest, now = 0, nil, Clock.Seconds()
  local mine = Own.Next(item, 0)
  while mine do
    local guildId, _, _, _, _, ends = Own.Mine(mine)
    if Listings.Stands(ends, now) then
      local at = Own.At(guildId)
      n, oldest = n + 1, oldest and math.min(oldest, at) or at
    end
    mine = Own.Next(item, mine)
  end
  return n, oldest or 0
end

-- How many of In's sales are single sales: Figures puts them first, those of no quantity left out, then the days'
-- sums. The sales after J.sold, WALK at the most; true once all are walked.
local function Singles(J)
  local n = Sales.Open(J.item)
  local last = J.sold + WALK < n and J.sold + WALK or n
  for i = J.sold + 1, last do
    local _, _, quantity = Sales.Read(i)
    J.singles = J.singles + (quantity > 0 and 1 or 0)
  end
  J.sold = last
  return last == n
end

local function TraderName(trader)
  return select(2, Traders.Guild(trader)) or "trader " .. Whole(trader)
end

local function GuildName(guildId)
  local trader = Traders.Number(guildId)
  return trader and select(2, Traders.Guild(trader)) or "guild " .. Whole(guildId)
end

-- Each going's hours left, beside Figures' goings: Goings' of the item less any of stack 0. Those stored after J.gone,
-- WALK at the most; true once all are walked.
local function Lefts(J)
  local n = Goings.Open(J.item)
  local last = J.gone + WALK < n and J.gone + WALK or n
  for i = J.gone + 1, last do
    local _, _, stack, _, _, _, hours = Goings.Read(i)
    if stack > 0 then
      J.lefts = J.lefts + 1
      left[J.lefts] = hours
    end
  end
  J.gone = last
  return last == n
end

-- The week `time` falls in, as weeks before the newest kept (0: that week); nothing where no week was noted.
local function WeekOf(time)
  local began = Stands.Began(time)
  if not began then
    return nil
  end
  return time >= began and 0 or math.ceil((began - time) / WEEK_S)
end

local function PlaceIn(guildId, week, time)
  if week == 0 then
    return Stands.Place(guildId, time)
  end
  return Stands.Past(guildId, week)
end

-- The place trader t's guild stood in that week, once an account, and whether it names a district.
local function TraderPlace(t, week, time)
  if placeRun[t] ~= run or placeWeek[t] ~= week then
    local guildId = Traders.Guild(t)
    local place, district = false, false
    if guildId then
      place, district = PlaceIn(guildId, week, time)
    end
    placeRun[t], placeWeek[t], placeOf[t], placeNamed[t] = run, week, place or false, district or false
  end
  return placeOf[t], placeNamed[t]
end

-- Whether trader t was watched across t1 to t2: a pair of its whole reads stands on either side of them.
local function Watched(t, t1, t2)
  for i = 1, Traders.Lines(t) do
    local at, window = Traders.Line(t, i)
    if at - window * HOUR <= t1 and t2 <= at then
      return true
    end
  end
  return false
end

-- The best cheaper copy found in each reach, by kind: 1 at its trader, 2 in its place, 3 maybe at its trader, 4
-- maybe in its place, 5 across the weekly change: price for one, stack, trader, whether it gives as many units for
-- no more gold (that one named before a merely cheaper one).
local reach = { each = {}, stack = {}, trader = {}, gives = {} }
local REACH = { "at its trader", "in its place (district not known)", "maybe at its trader",
  "maybe in its place (district not known)", "across the weekly change: not known" }
local DISTRICT = { [2] = "in its district", [4] = "maybe in its district" }   -- 2 and 4 where both name the district

local function Consider(scope, each, stack, trader, units, paid)
  local gives = stack >= units and stack * each <= units * paid
  local now = reach.each[scope]
  if not now or gives and not reach.gives[scope] or gives == reach.gives[scope] and each < now then
    reach.each[scope], reach.stack[scope], reach.trader[scope], reach.gives[scope] = each, stack, trader, gives
  end
end

-- One cheaper copy at `trader`, put up at `put` and seen standing until `seen` (gone by `gone`, 0 for one standing):
-- where it stood through t1 to t2, and in which reach of the record's trader `home`.
local function Copy(R, trader, put, seen, gone, each, stack)
  if put > R.t1 or gone > 0 and gone < R.t2 then
    return
  end
  local sure = seen >= R.t2
  local scope = trader == R.home and 1 or nil
  if not scope and R.place then
    local there = TraderPlace(trader, R.week, R.t1)
    if there == R.place then
      scope = R.week == WeekOf(R.t2) and 2 or 5
    elseif not there and WeekOf(seen) ~= R.week then
      scope = 5
    end
  end
  if scope then
    Consider(scope < 5 and not sure and scope + 2 or scope, each, stack, trader, R.units, R.paid)
  end
end

-- Whether a cheaper listing of group g stood within a buyer's reach through t1 to t2 (a sale's minute, or a going's
-- window) at trader `home` of guild `guildId`, or in its place that week; `self` a going's own place, left out.
local R = {}
local function ReachWords(t1, t2, paid, units, g, home, guildId, self)
  R.t1, R.t2, R.paid, R.units, R.home, R.week = t1, t2, paid, units, home, WeekOf(t1)
  R.place, R.district = false, false
  if R.week and guildId then
    R.place, R.district = PlaceIn(guildId, R.week, t1)
  end
  for scope = 1, #REACH do
    reach.each[scope] = nil
  end
  for j = 1, In.listings do
    if In.listingEach[j] < paid and Out.listingGroup[j] == g and In.listingEnds[j] - LISTING_S <= t1 then
      Copy(R, In.listingTrader[j], In.listingEnds[j] - LISTING_S, Figures.Seen(j), 0, In.listingEach[j], In.listingStack[j])
    end
  end
  for j = 1, In.goings do
    if j ~= self and In.goingEach[j] < paid and Out.goingGroup[j] == g and left[j] <= RUN_H then
      Copy(R, In.goingTrader[j], In.goingTime[j] + left[j] * HOUR - LISTING_S, In.goingTime[j] - In.goingWindow[j],
        In.goingTime[j], In.goingEach[j], In.goingStack[j])
    end
  end
  for scope = 1, #REACH do
    if reach.each[scope] then
      local named = R.district and DISTRICT[scope] and select(2, TraderPlace(reach.trader[scope], R.week, t1))
      return Text.Format("%s %s for %s each%s%s", named and DISTRICT[scope] or REACH[scope], Whole(reach.stack[scope]),
        Whole(reach.each[scope]),
        scope ~= 1 and scope ~= 3 and " at " .. TraderName(reach.trader[scope]) or "",
        reach.gives[scope] and ", as many units for no more gold" or "")
    end
  end
  local others, watched, named = 0, 0, R.district
  for t = 1, R.place and Traders.Count() or 0 do
    local there, district = TraderPlace(t, R.week, t1)
    if t ~= home and there == R.place then
      others, watched, named = others + 1, watched + (Watched(t, t1, t2) and 1 or 0), named and district
    end
  end
  local mine = home > 0 and Watched(home, t1, t2)
  if not mine and watched == 0 then
    return "not known (no scan of that place near that hour)"
  end
  return Text.Format("no (watched across it: its trader %s; %s)", mine and "yes" or "no", R.place
    and Text.Format("%s of %s other(s) %s", Whole(watched), Whole(others), named and "in its district"
    or "in its place (district not known)")
    or "its place not known")
end

local function SaleReach(J, i)
  if i > J.singles then
    return "not kept (a day's sum keeps no hour)"
  end
  local time = In.saleTime[i]
  return ReachWords(time, time, In.saleEach[i], In.saleUnits[i], Out.saleGroup[i],
    Traders.Number(In.saleGuild[i]) or 0, In.saleGuild[i], 0)
end

local function GoingReach(i)
  local trader = In.goingTrader[i]
  return ReachWords(In.goingTime[i] - In.goingWindow[i], In.goingTime[i], In.goingEach[i], In.goingStack[i],
    Out.goingGroup[i], trader, (Traders.Guild(trader)), i)
end


-- The record the price stands on, and its weight's share of the weight its voices are read over.
local function OnWords(J)
  local from, how, what = Out.from, Out.how, nil
  if from <= 0 then
    return ""
  elseif how == Price.HOW_LISTING then
    what = Text.Format("a listing at %s: %s for %s each, put up %s ago", TraderName(In.listingTrader[from]),
      Whole(In.listingStack[from]), Whole(In.listingEach[from]), Span(J.now - In.listingEnds[from] + LISTING_S))
  elseif how == Price.HOW_SALE then
    what = Text.Format("%s at %s: %s sale(s), %s unit(s) at %s each, %s ago", from > J.singles and "a day's sales"
      or "a sale", GuildName(In.saleGuild[from]), Whole(In.saleCount[from]), Whole(In.saleUnits[from]),
      Whole(In.saleEach[from]), Span(J.now - In.saleTime[from]))
  elseif how == Price.HOW_GUESS then
    what = Text.Format("a going from %s: %s for %s each, found gone %s ago, chance %s", TraderName(In.goingTrader[from]),
      Whole(In.goingStack[from]), Whole(In.goingEach[from]), Span(J.now - In.goingTime[from]), Share(Out.goingChance[from]))
  else
    what = "the outside figure"
  end
  return Text.Format("; it stands on %s; weight %s of the %s its voices are read over (%s)", what, Share(Out.weightAt),
    Share(Out.lowWeight), Share(Out.lowWeight > 0 and Out.weightAt / Out.lowWeight or 0))
end

-- Of the weight its voices are read over, the shares by the age of what was seen (Price.Ages).
local function AgesWords()
  local low = Out.lowWeight
  if Out.from <= 0 or low <= 0 then
    return ""
  end
  local day, week, older, outside, newest, oldest = Price.Ages(In, Out)
  return Text.Format("; by age, of that weight: the last day %s, a day to a week %s, older %s%s; newest %s ago, "
    .. "oldest %s ago", Share(day / low), Share(week / low), Share(older / low),
    outside > 0 and ", the outside figure " .. Share(outside / low) or "",
    newest and Span(newest) or "-", oldest and Span(oldest) or "-")
end

local function Hours(seconds)
  return Whole(seconds / HOUR) .. "h"
end

-- The lot of the listing that stands for it, judged by James's rule measured (2026-12-09: "the stack of 200 should
-- count pretty much 200 times the other listings"): the Fair Price were every record weighed by its units
-- (Price.ByUnits), beside today's and the outside figure, the units standing under each and the lot's margin at each.
local function LotLine(J, F)
  if F.rep == 0 or F.price <= 0 then
    return
  end
  local byUnits, bound = 0, 0
  local isLeftOut = In.listings + In.sales + In.goings > LOT_MOST
  if not isLeftOut then
    byUnits, bound = Price.ByUnits(In, Out)
  end
  local stack, outside = F.repStack, F.outside
  local function Under(each)
    return each > 0 and Whole(Depth.Units(In, Out, each)) or "-"
  end
  local function Margin(each)
    return each > 0 and Whole(Deal.Margin(F.repTotal, stack, each, In.keep)) or "-"
  end
  Log.Add("item I01", "%s: a lot of %s: by units the Fair Price would be %s (held down by its sales: %s), today %s, the "
    .. "outside figure %s (its units not kept: left out of the price by units); units standing under each %s, %s, %s; "
    .. "this lot's margin at each %s, %s, %s", J.called, Whole(stack), isLeftOut and "not worked out" or Whole(byUnits), bound == 1 and "yes" or "no",
    Whole(F.price), Whole(outside), Under(byUnits), Under(F.price), Under(outside), Margin(byUnits), Margin(F.price),
    Margin(outside))
end


local function SellsLine(J, F)
  local count, chance, inverse, shortest, longest, unknown = 0, 0, 0, nil, 0, 0
  for i = 1, In.goings do
    local c = Out.goingChance[i]
    if c > 0 and Out.goingGroup[i] == Out.group then
      if left[i] > RUN_H then
        unknown = unknown + 1
      else
        local long = (RUN_H - left[i]) * HOUR
        local short = long - In.goingWindow[i]
        short = short > 0 and short or 0
        local middle = (short + long) / 2
        count, chance = count + 1, chance + c
        middles[count] = middle
        inverse = inverse + (middle > 0 and c / middle or 0)
        shortest = (not shortest or short < shortest) and short or shortest
        longest = long > longest and long or longest
      end
    end
  end
  for k = count + 1, #middles do
    middles[k] = nil
  end
  table.sort(middles)
  local stood = "none has a known stand"
  if count > 0 then
    local median = count % 2 == 1 and middles[(count + 1) / 2] or (middles[count / 2] + middles[count / 2 + 1]) / 2
    stood = Text.Format("stood: median %s, from %s to %s, harmonic mean weighed by chance %s", Hours(median),
      Hours(shortest), Hours(longest), inverse > 0 and Hours(chance / inverse) or "0h")
  end
  Log.Add("item I01", "%s: sells against its goings: wait %sh (tier %s); %s going(s) it counts as sold (chance %s) %s%s",
    J.called, Share(F.wait), Whole(F.tier), Whole(count), Share(chance), stood,
    unknown > 0 and Text.Format("; %s more whose hours left are not known", Whole(unknown)) or "")
end

-- The head's lines, a piece each (the price's and the last two walk every fact of the item).
local HEAD = {
  function(J, F)
    Log.Add("item I01", "%s (item %s, %s kind(s)), shown at level %s quality %s", J.called, Whole(J.item),
      Whole(Items.Kinds(J.item)), Whole(F.level), Whole(F.quality))
    local his, at = His(J.item)
    Log.Add("item I01", "%s: rows: %s listing(s), %s unit(s), at %s trader(s); cheapest %s for one (stack %s, trader %s); "
      .. "standing for it %s for one (stack %s, trader %s); on its Listings %s from scans, %s his own%s", J.called, Whole(F.count),
      Whole(F.units), Whole(F.traders), Whole(F.lowEach), Whole(F.lowStack), Whole(F.lowTrader), Whole(F.repEach),
      Whole(F.repStack), Whole(F.repTrader), Whole(F.listings), Whole(his), his == 0 and ""
      or at <= 0 and ", one of his lists not read yet" or ", his list read " .. Span(J.now - at) .. " ago at the oldest")
  end,
  function(J, F)
    Log.Add("item I01", "%s: Fair Price %s, confidence %s, standing on %s; %s voice(s), spread %s, marks %s to %s; held down "
      .. "by its sales: %s%s", J.called, Whole(F.price), Whole(F.conf), HOW[F.how] or Whole(F.how), Share(F.voices),
      Share(F.spread), Whole(F.markLow), Whole(F.markHigh), F.bound == 1 and "yes" or "no", OnWords(J) .. AgesWords())
  end,
  function(J, F)
    local name = J.called
    Log.Add("item I01", "%s: outside figure %s, %s", name, Whole(F.outside), F.outside <= 0 and "none"
      or F.outsideFits == 1 and "of this item and quality: one voice" or "of another quality or a mixed lot: shown, prices nothing")
    Log.Add("item I01", "%s: sells: tier %s, wait %sh; rate %s a day over %s day(s) of %s sale(s), proven %s; known in 28 "
      .. "days %s, seen in the days counted %s at %s for one, fast %s", name, Whole(F.tier), Share(F.wait), Share(F.rate),
      Whole(F.days), Share(F.sold), Share(F.proven), Share(F.known), Whole(F.seen), Whole(F.seenEach), Whole(F.fast))
    Log.Add("item I01", "%s: deal: margin %s, %s percent, floor %s, deal %s (why %s), frame %s, scalp %s", name,
      Whole(F.margin), Whole(F.percent), Whole(F.floor), Whole(F.deal), Whole(F.why), Whole(F.frame), Whole(F.scalp))
  end,
  LotLine, SellsLine,
}

local function ListingLine(J, i)
  local _, trader, stack, total, each, ends, _, margin, percent, deal, _, weight, level = Figures.Listing(i)
  Log.Add("item I01", "%s: listing %s: %s for one, stack %s (%s), level %s, trader %s %s rank %s, ends in %s, weight %s, "
    .. "margin %s, %s percent, deal %s", J.called, Whole(i), Whole(each), Whole(stack), Whole(total), Whole(level),
    Whole(trader), select(2, Traders.Guild(trader)) or "", Share(TraderTable.Rank(trader)), Span(ends - J.now),
    Share(weight), Whole(margin), Whole(percent), Whole(deal))
end

local function SaleLine(J, i)
  Log.Add("item I01", "%s: sale %s: %s for one, %s unit(s), %s sale(s), %s ago, guild %s, level %s; cheaper within reach: %s",
    J.called, Whole(i), Whole(In.saleEach[i]), Whole(In.saleUnits[i]), Whole(In.saleCount[i]),
    Span(J.now - In.saleTime[i]), Whole(In.saleGuild[i]), Whole(Out.by.level[Out.saleGroup[i]]), SaleReach(J, i))
end

local function GoingLine(J, i)
  local _, trader, stack, _, each, when, how, window, clear, chance, level = Figures.Going(i)
  Log.Add("item I01", "%s: going %s: %s for one, stack %s, level %s, trader %s rank %s, found gone %s ago, window %s, "
    .. "%s, clear %s of 9, chance %s; cheaper within reach through its window: %s", J.called, Whole(i), Whole(each),
    Whole(stack), Whole(level), Whole(trader), Share(TraderTable.Rank(trader)), Span(J.now - when), Span(window),
    WENT[how > 5 and how - 4 or how] or Whole(how), Whole(clear), Share(chance), GoingReach(i))
end

-- What the lines read beside Figures' arrays, walked by pieces, and again only where the item's stores moved. True once
-- it stands.
local function Beside(J)
  local version = Goings.Version(J.item) + Runs.Version(Sales.Store(), J.item)
  if J.version ~= version then
    J.version, J.isWalked, J.isCounted, J.sold, J.singles, J.gone, J.lefts = version, false, false, 0, 0, 0, 0
  end
  if J.isWalked then
    return true
  elseif not J.isCounted then
    J.isCounted = Singles(J)
  else
    J.isWalked = Lefts(J)
  end
  return false
end

-- One piece: the record made on until the deadline (an answer kept where nothing changed), then a walk of what stands
-- beside it, or a line. Stages: 0 the head, 1 the listings, 2 the sales, 3 the goings, 4 the end; each of 1 to 3 picks
-- its heaviest as it begins (J.at 0).
local function Piece(J, deadline)
  local F = Figures.Of(J.item, J.now, deadline)
  J.midway = F == nil
  if J.midway or not Beside(J) then
    return false
  end
  local n = J.stage == 1 and F.listings or J.stage == 2 and In.sales or F.goings
  if J.stage == 0 then
    J.at = J.at + 1
    HEAD[J.at](J, F)
    if J.at == #HEAD then
      J.stage, J.at = 1, 0
    end
  elseif J.stage == 4 then
    Log.Add("item I01", "%s: the account ends: %s listing(s), %s sale(s), %s going(s); the %s weightiest of each written",
      J.called, Whole(F.listings), Whole(In.sales), Whole(F.goings), Whole(TOP))
    return true
  elseif J.at == 0 then
    J.count = Pick(J.stage == 1 and Out.listingWeight or J.stage == 2 and Out.saleWeight or Out.goingWeight, n)
    J.at = 1
  elseif J.at <= J.count and picked[J.at] <= n then
    local line = J.stage == 1 and ListingLine or J.stage == 2 and SaleLine or GoingLine
    line(J, picked[J.at])
    J.at = J.at + 1
  else
    J.stage, J.at = J.stage + 1, 0
  end
  return false
end

local function Done()
  job = nil
end

function ItemAccount.Open(item)
  if begun[item] or not Log.On() then
    return
  end
  if job then
    Work.Cancel(job)
  end
  begun[item] = true
  run = run + 1
  job = Work.Add({ name = "item: account", rank = Work.BACKGROUND, each = Piece, done = Done,
    item = item, now = Clock.Seconds(), called = Items.Name(item) or "", stage = 0, at = 0, count = 0 })
end

GM.ItemAccount = ItemAccount