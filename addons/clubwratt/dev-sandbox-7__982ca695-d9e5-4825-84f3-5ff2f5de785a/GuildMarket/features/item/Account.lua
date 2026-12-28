-- ItemAccount: the account of one item's price in the log, written as the item's pages open, for one question: does the Fair
-- Price stand at what the busy traders ask now, where buyers pay it (James, 2026-12-27: Columbine read 375 with the busy
-- traders at 495: "cannot be right")? Everything the answer needs is in one export: what was asked at each trader, what sold, what each
-- weighed, and what the rule before this one made of the same facts.
--
--   ItemAccount.Open(item)   asks for the item's account: a job of the queue (rank BACKGROUND), a piece of a walk at a time,
--                            the item's making its first pieces. Once an item a UI load; asked for another item, the one
--                            under way stops. With the support log off (base/Log.On), nothing: no job, no figure
--
-- The lines, all of the level shown but the first's counts, twenty-two at the most:
--   the item, and how many facts of it there are, of every level; the cheapest standing
--   the Fair Price, its confidence, the one record it stands on, whether its sales held it down; THE RULE BEFORE (1.0.108's)
--     on the same facts: nothing set aside, an unseen listing fading by its trader's pace alone, whatever its stack; the
--     outside figure; what his guilds' sales of the days counted averaged
--   the floor: the price at which a shopper more likely than not finds his purchase, and the three asks that do most to make it, each with the chance that it is the one he buys; what
--     of the sales seen (as they weighed before any was set aside) paid that or more; what was set aside as of
--     a market that is over, and the dearest of it; the units of a usual purchase
--   what weighs: each kind of evidence; how fast the sales age; of the sales' and goings' weight, the shares by age (the last
--     day, to three days, to a week, older), by this rule and by the one before
--   each trader's cheapest ask, cheapest first: price x stack, trader, what it sells a day (~, by scans), its reach and rank,
--     whether its place this week is known; the ask's age, when it was last seen standing, and what it weighs in the price
--   his guilds' sales of the last seven days, newest first: price x units, how long ago (a day's sum: its sales), weight
--   the listings gone in those days that count as sales, newest first: the same, with their trader and their chance
--   the end: what was left out of each list for its length
-- A list line holds a few records, so that a page of facts is some lines of the buffer every add-on shares.
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Log = GM.Log
local Work = GM.Work
local Items = GM.Items
local Traders = GM.Traders
local TraderTable = GM.TraderTable
local Evidence = GM.Evidence
local Sorted = GM.Sorted
local Price = GM.Price
local Figures = GM.Figures

local ItemAccount = {}

local WALK = 256                -- the facts a piece walks: about a millisecond of the console's
local DAY, WEEK = 86400, 7 * 86400
-- By list: the records written at the most, and how many a line holds.
local ASKS, SALES, GOINGS = { most = 35, line = 5 }, { most = 60, line = 10 }, { most = 24, line = 6 }
local AGES = { DAY, 3 * DAY, WEEK, math.huge }
local HOW = { [0] = "nothing", "an ask", "a sale", "a listing that went", "the outside figure" }
-- The rule before: its marks, its doubt, its unknown trader (engine/rule/Price at 1.0.108).
local WAS_SHARE, WAS_SOLD_SHARE, WAS_DOUBT, WAS_REACH = 0.25, 0.5, 0.5, 0.5
local FOUND = 0.5               -- the floor: more likely found than not, a definition
local MAKERS = 3                -- the asks named beside it

local In, Out, order = Evidence.In, Evidence.Out, Sorted.order
local exp, floor = math.exp, math.floor
local Whole, Span, Format = Text.Whole, Text.Span, Text.Format

local begun = {}                -- by item: true once its account was begun since the UI loaded
local job = nil
local makings = 0               -- the makings of any item: each fills the rules' arrays anew
Figures.Hear(function()
  makings = makings + 1
end)

local function Share(n)
  return Format("%.2f", n)
end

-- What sale i weighs before it ages by the item's own pace.
local function SaleSlow(i)
  local days = (In.now - In.saleTime[i]) / DAY
  return In.saleCount[i] * exp(-In.turnMid * (days > 0 and days or 0))
end

-- What sale i, and going i, weighed by the rule before, which is what they weigh by this one before any is set aside.
local function SaleWas(i)
  local days = (In.now - In.saleTime[i]) / DAY
  return In.saleCount[i] * exp(-In.turnMid * Out.faster * (days > 0 and days or 0))
end

local function GoingWas(i)
  local days = (In.now - In.goingTime[i] + In.goingWindow[i] / 2) / DAY
  return Out.goingChance[i] * exp(-In.turnMid * Out.faster * (days > 0 and days or 0))
end

-- What listing i weighed by the rule before: its trader's voice, less what the cheaper ones there took (`left`, by trader, for
-- a walk from the cheapest up).
local function ListingWas(left, i)
  local trader, put, now = In.listingTrader[i], In.listingEnds[i] - Evidence.LISTING_S, In.now
  if In.listingEnds[i] <= now then
    return 0
  end
  local unseen, days = floor((now - math.max(put, Figures.Seen(i))) / 3600) / 24, (now - put) / DAY
  local fresh = exp(-(In.traderTurn[trader] or In.turnMid) * ((days > 0 and days or 0) + (unseen > 0 and unseen or 0)))
  local voice = left[trader] or 1
  left[trader] = voice * (1 - fresh)
  return (In.traderReach[trader] or WAS_REACH) * voice * fresh
end

-- Fact p of the item in the price's own numbering (engine/rule/Price: listings, sales, goings, outside figures): its kind and
-- place there, its price for one, and what it weighs by this rule and by the one before; nothing where it is of another level.
-- `left`: ListingWas's, for a walk from the cheapest up.
local function Fact(p, left)
  local g, now = Out.group, In.now
  if p <= In.listings then
    if Out.listingGroup[p] == g then
      return 1, p, In.listingEach[p], Out.listingWeight[p], ListingWas(left, p)
    end
    return nil
  end
  p = p - In.listings
  if p <= In.sales then
    if Out.saleGroup[p] == g then
      return 2, p, In.saleEach[p], Out.saleWeight[p], SaleWas(p), now - In.saleTime[p]
    end
    return nil
  end
  p = p - In.sales
  if p <= In.goings then
    if Out.goingGroup[p] == g then
      return 3, p, In.goingEach[p], Out.goingWeight[p], GoingWas(p), now - In.goingTime[p] + In.goingWindow[p] / 2
    end
    return nil
  end
  p = p - In.goings
  if In.outsideFits[p] == 1 and In.outsideLevel[p] == Out.level and (In.byQuality ~= 1 or In.outsideQuality[p] == Out.quality) then
    return 4, p, In.outsideEach[p], 1, 1
  end
end

local function Points()
  return In.listings + In.sales + In.goings + In.outsides
end

-- THE WALKS, each over places from..to of its facts, what it finds kept in J; the first two from the cheapest up.
local function Weigh(J, from, to)
  for k = from, to do
    local kind, p, each, weight, was, age = Fact(order[k], J.left)
    if kind then
      J.was = J.was + was
      if age then
        J.wasSold = J.wasSold + was
        J.asideTo = was - weight > 0.005 and each or J.asideTo
        J.slow = J.slow + (kind == 2 and SaleSlow(p) or 0)
        local band = 1
        while age >= AGES[band] do band = band + 1 end
        J.aged[band], J.wasAged[band] = J.aged[band] + weight, J.wasAged[band] + was
      end
    end
  end
end

-- Ask i met from the cheapest up: the chance that it is what a shopper buys (engine/rule/Price: A market that is over), and the
-- floor once those come to more than FOUND, with the MAKERS that do most of it.
local function Meet(J, i, each)
  local trader = In.listingTrader[i]
  if In.listingEnds[i] <= In.now then
    return
  end
  local reach, held = In.traderReach[trader] or WAS_REACH, J.stock[trader] or 0
  local backed = (J.slow - J.slowUnder) / (J.slow + 1)
  local holds = math.min(1, held + Price.Recency(In, i, backed, Out.faster) * math.min(1, In.listingStack[i] / Out.usual))
  local bare = reach * held < 1 and J.bare * (1 - reach * holds) / (1 - reach * held) or 0
  local buys, at = J.bare - bare, #J.makers + 1
  J.stock[trader], J.bare = holds, bare
  if J.floor or buys <= 0 then
    return
  end
  J.floor = bare <= 1 - FOUND and each or nil
  while at > 1 and J.makes[at - 1] < buys do
    at = at - 1
  end
  if at <= MAKERS then
    table.insert(J.makers, at, i)
    table.insert(J.makes, at, buys)
    J.makers[MAKERS + 1], J.makes[MAKERS + 1] = nil, nil
  end
end

-- The price of the rule before, the floor and what paid it, and each trader's cheapest ask.
local function Climb(J, from, to)
  for k = from, to do
    local kind, i, each, weight, was, age = Fact(order[k], J.leftAgain)
    if kind then
      if kind == 1 then
        Meet(J, i, each)
      elseif kind == 2 then
        J.slowUnder = J.slowUnder + SaleSlow(i)
        J.seen, J.paid = J.seen + was, J.paid + (J.floor and was or 0)
      end
      J.run, J.runSold = J.run + was, J.runSold + (age and was or 0)
      J.mark = J.mark or was > 0 and J.run >= WAS_SHARE * J.was and each or nil
      J.bound = J.bound or age and was > 0 and J.runSold >= WAS_SOLD_SHARE * (J.wasSold + WAS_DOUBT) and each or nil
      if kind == 1 and weight > 0 and not J.met[In.listingTrader[i]] then
        J.met[In.listingTrader[i]], J.traders = true, J.traders + 1
        if #J.asks < ASKS.most then
          J.asks[#J.asks + 1] = i
        end
      end
    end
  end
end

-- Place i by its age into a list of the newest, newest first; how many of the week there are is counted by whoever asks.
local function Put(list, most, i, times)
  local at = #list < most and #list + 1 or most
  if #list == most and times[i] <= times[list[most]] then
    return
  end
  while at > 1 and times[list[at - 1]] < times[i] do
    list[at] = list[at - 1]
    at = at - 1
  end
  list[at] = i
end

local function Sold(J, from, to)
  for i = from, to do
    if Out.saleGroup[i] == Out.group and In.now - In.saleTime[i] < WEEK then
      J.sold = J.sold + In.saleCount[i]
      J.soldRecords = J.soldRecords + 1
      Put(J.sales, SALES.most, i, In.saleTime)
    end
  end
end

local function Went(J, from, to)
  for i = from, to do
    if Out.goingGroup[i] == Out.group and Out.goingChance[i] > 0 and In.now - In.goingTime[i] < WEEK then
      J.went = J.went + 1
      Put(J.goings, GOINGS.most, i, In.goingTime)
    end
  end
end

-- THE LINES.
local function Name(trader)
  return select(2, Traders.Guild(trader)) or "trader " .. Whole(trader)
end

local function At(trader)
  local traffic = TraderTable.Traffic(trader)
  return Format("%s (%s, %s, %s, %s)", Name(trader), traffic and "~" .. Whole(floor(traffic + 0.5)) or "-",
    Share(TraderTable.Reach(trader)), Share(TraderTable.Rank(trader)), TraderTable.Placed(trader) and "placed" or "no place")
end

local function StandsOn()
  local how, i = Out.how, Out.from
  if how == Price.HOW_LISTING then
    return Format("%s of %s at %s, put up %s ago", HOW[how], Whole(In.listingEach[i]), Name(In.listingTrader[i]),
      Span(In.now - In.listingEnds[i] + Evidence.LISTING_S))
  elseif how == Price.HOW_SALE then
    return Format("%s for %s, %s ago", HOW[how], Whole(In.saleEach[i]), Span(In.now - In.saleTime[i]))
  elseif how == Price.HOW_GUESS then
    return Format("%s from %s, %s, found gone %s ago", HOW[how], Name(In.goingTrader[i]), Whole(In.goingEach[i]),
      Span(In.now - In.goingTime[i]))
  end
  return HOW[how]
end

local function Bands(aged)
  local whole = aged[1] + aged[2] + aged[3] + aged[4]
  whole = whole > 0 and whole or 1
  return Format("%s, %s, %s, %s", Share(aged[1] / whole), Share(aged[2] / whole), Share(aged[3] / whole), Share(aged[4] / whole))
end

local function HeadLines(J, F)
  Log.Add("item I01", "%s (item %s): level %s quality %s: %s listing(s) at %s trader(s), %s record(s) of sales, %s gone; the cheapest %s x%s at %s",
    J.called, Whole(J.item), Whole(F.level), Whole(F.quality), Whole(F.count), Whole(F.traders), Whole(In.sales), Whole(F.goings),
    Whole(F.lowEach), Whole(F.lowStack), F.lowTrader > 0 and Name(F.lowTrader) or "none")
  local was = J.bound and J.mark and J.bound < J.mark and J.bound or J.mark or 0
  Log.Add("item I01", "%s: Fair Price %s, confidence %s, on %s; marks %s to %s; held down by its sales: %s; the rule before would say %s; "
    .. "the outside figure %s%s; his guilds sold %s in %s day(s) at %s on average", J.called, Whole(F.price), Whole(F.conf), StandsOn(),
    Whole(F.markLow), Whole(F.markHigh), F.bound == 1 and "yes" or "no", Whole(was), Whole(F.outside),
    F.outside > 0 and F.outsideFits ~= 1 and " (of another quality: prices nothing)" or "", Whole(F.seen), Whole(In.daysCounted), Whole(F.seenEach))
  Log.Add("item I01", "%s: what weighs: asks %s, sales %s, gone ones %s, the outside figure %s; its sales age %s times as fast as the median "
    .. "trader turns over (%s a day); of the sales' and gone ones' weight the last day, to 3 days, to 7, older: %s; by the rule before: %s",
    J.called, Share(Out.weightListings), Share(Out.weightSeen), Share(Out.weightGuessed), Share(Out.weightOutside), Share(Out.faster),
    Format("%.3f", In.turnMid), Bands(J.aged), Bands(J.wasAged))
end

local function FloorLine(J)
  local makers = {}
  for m, i in ipairs(J.makers) do
    makers[m] = Format("%s x%s %s (%s)", Whole(In.listingEach[i]), Whole(In.listingStack[i]), Name(In.listingTrader[i]), Share(J.makes[m]))
  end
  Log.Add("item I01", "%s: the floor, where a shopper more likely than not finds a usual purchase: %s, by %s; that any is found: %s; of the sales seen, "
    .. "weighing %s, %s paid it or more; set aside as of a market that is over: %s, up to a price of %s; a usual purchase: %s unit(s)", J.called,
    J.floor and Whole(J.floor) or "none", #makers > 0 and table.concat(makers, ", ") or "no ask", Share(1 - J.bare), Share(J.seen),
    Share(J.paid), Share(Out.aside), Whole(J.asideTo), Whole(floor(Out.usual + 0.5)))
end

local function AskWords(i)
  return Format("%s x%s %s %s, seen %s: %s", Whole(In.listingEach[i]), Whole(In.listingStack[i]), At(In.listingTrader[i]),
    Span(In.now - In.listingEnds[i] + Evidence.LISTING_S), Span(In.now - Figures.Seen(i)), Share(Out.listingWeight[i]))
end

-- A sale's or a going's weight, and what it was where some of it was set aside.
local function Kept(weight, was)
  return was - weight > 0.005 and Share(weight) .. " of " .. Share(was) or Share(weight)
end

local function SaleWords(i)
  return Format("%s x%s %s%s (%s)", Whole(In.saleEach[i]), Whole(In.saleUnits[i]), Span(In.now - In.saleTime[i]),
    In.saleCount[i] > 1 and " " .. Whole(In.saleCount[i]) .. " sales" or "", Kept(Out.saleWeight[i], SaleWas(i)))
end

local function GoingWords(i)
  return Format("%s x%s %s %s, chance %s (%s)", Whole(In.goingEach[i]), Whole(In.goingStack[i]), Name(In.goingTrader[i]),
    Span(In.now - In.goingTime[i]), Share(Out.goingChance[i]), Kept(Out.goingWeight[i], GoingWas(i)))
end

-- A line of a list from its place J.at on; true once the list is written.
local function ListLine(J, list, rule, what, Words)
  local words = {}
  for k = J.at, math.min(J.at + rule.line - 1, #list) do
    words[#words + 1] = Words(list[k])
  end
  if #words > 0 then
    Log.Add("item I01", "%s: %s: %s", J.called, what, table.concat(words, "; "))
  end
  J.at = J.at + rule.line
  return J.at > #list
end

-- THE STAGES, in order: a walk (over `n` facts, a piece at a time) or lines (one a piece; true once all are written).
local STAGES = {
  { walk = Weigh, n = Points },
  { walk = Climb, n = Points },
  { walk = Sold, n = function() return In.sales end },
  { walk = Went, n = function() return In.goings end },
  { lines = function(J, F) HeadLines(J, F) return true end },
  { lines = function(J) FloorLine(J) return true end },
  { lines = function(J) return ListLine(J, J.asks, ASKS, "each trader's cheapest ask (its sales a day, reach, rank, place this week), age, last seen: weight", AskWords) end },
  { lines = function(J) return ListLine(J, J.sales, SALES, "sold in 7 days (weight)", SaleWords) end },
  { lines = function(J) return ListLine(J, J.goings, GOINGS, "gone in 7 days, counted as sold (weight)", GoingWords) end },
  { lines = function(J)
    Log.Add("item I01", "%s: the account ends: %s trader(s)' asks, %s sale(s) in %s record(s) and %s gone in 7 days; left out for length %s, %s, %s",
      J.called, Whole(J.traders), Whole(J.sold), Whole(J.soldRecords), Whole(J.went), Whole(J.traders - #J.asks),
      Whole(J.soldRecords - #J.sales), Whole(J.went - #J.goings))
    return true
  end },
}

local function Begin(J)
  J.stage, J.at = 1, 1
  J.was, J.wasSold, J.run, J.runSold, J.mark, J.bound = 0, 0, 0, 0, nil, nil
  J.aged, J.wasAged = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
  J.left, J.leftAgain, J.asideTo, J.floor, J.bare, J.paid, J.seen, J.makers, J.makes = {}, {}, 0, nil, 1, 0, 0, {}, {}
  J.slow, J.slowUnder, J.stock = 0, 0, {}
  J.met, J.traders, J.sold, J.soldRecords, J.went = {}, 0, 0, 0, 0
  J.asks, J.sales, J.goings = {}, {}, {}
end

-- One piece: the record made on until the deadline (an answer kept where nothing changed), then a walk of its facts or a line.
-- A fact that moved since the last piece begins the walks again; once a line is written, it ends the account.
local function Piece(J, deadline)
  -- (taken up again in another hour, as after a rest while he was away: of the clock's time, never of the time it was asked at)
  if floor(Clock.Seconds() / 3600) ~= floor(J.now / 3600) then
    J.now = Clock.Seconds()
  end
  local F = Figures.Of(J.item, J.now, deadline)
  J.midway = F == nil
  if J.midway then
    return false
  end
  if J.made ~= makings then
    -- (made again for another item between: with nothing it rests on moved, the same figures in the same places)
    local facts, shared = Figures.Rests(J.item, J.now)
    if J.made and J.isWritten and (facts ~= J.facts or shared ~= J.shared) then
      Log.Add("item I01", "%s: the account stops here: a fact it rests on moved while it was written", J.called)
      return true
    elseif facts ~= J.facts or shared ~= J.shared then
      Begin(J)
    end
    J.made, J.facts, J.shared = makings, facts, shared
  end
  local stage = STAGES[J.stage]
  local isOver
  if stage.walk then
    local n = stage.n()
    local to = math.min(J.at + WALK - 1, n)
    stage.walk(J, J.at, to)
    J.at, isOver = to + 1, to >= n
  else
    J.isWritten, isOver = true, stage.lines(J, F)
  end
  if isOver then
    J.stage, J.at = J.stage + 1, 1
  end
  return STAGES[J.stage] == nil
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
  job = Work.Add({ name = "item: account", rank = Work.BACKGROUND, each = Piece, done = Done,
    item = item, now = Clock.Seconds(), called = Items.Name(item) or "" })
end

GM.ItemAccount = ItemAccount
