-- ItemListings: the view `itemListings`, an item's standing listings at every trader, his own among them. Given
-- `item`. A row is a slot of the reading's holder (ItemReadings.Listings, above 0) or a listing of his own, the
-- number Own.Next gives it negated (below 0), so the table holds numbers and a cell reads the holder's columns, or
-- his list (Own.Mine), as its row comes into sight. His listings are joined into the scans' order by cursor, with
-- no table made: each goes before the first scanned row it comes before by the sort's value (after those of an
-- equal value). His figures are what the rule makes of any listing at his price (Figures.Judge: what a buyer would
-- make of it), so by Profit and % his stand among the others; his prices nothing: the scans keep none of his.
-- The item is priced by the reading, over as many frames as it takes (an item of thousands of facts: a fifth of a
-- second), and what the page shows of it beside the scans' rows is taken in the step that has it whole (Took): the
-- listing the Market's row stands for, his listings' figures, the guilds' average. So no cell, card or order prices the
-- item again, and all of a page is of one making.
--
-- Columns: the item's icon, Item (the name in its quality's colour, the Buy List's star where the listing is on
-- it), Age (since it was put up: its end
-- less the 30 days a listing runs), Price ("600 (100) / 1.2K"), Profit ("1.2K +12K"), % (gold for a deal), Seen
-- (since it was last seen standing: the reading's `seen`, in the colour of its age, faded where it has more likely
-- gone: Cells.Seen, Still.There), Guild (whose trader it stands at). Sorts: Profit (most
-- first, the default: the order the Market picks an item's row by, so the listing its row stands for comes
-- first; with no Fair Price, the cheapest for one first), Price (cheapest first), Age (oldest first), % (most
-- first), Seen (newest first) and Guild (A first) through the reading; Item by its words, in the rows in hand.
-- His own row: one of his that stands at the reading's clock (Listings.Stands; one past its end is no row and in
-- no count); the Guild "<guild> (yours)", its % never in a deal's gold, Seen when his list at that guild was
-- last read; no Buy List star; its words "Your listing" and when his list was read
-- and by which (ItemWords.Read) where a scanned row has its seller and "Scanned".
-- A scanned row that is not relevant (the reading's `unfit`: engine/Relevance) says why first of its own words, so with the
-- Relevant tick off he sees what it would hide. The tick on, one line of the log an opening says what it hid and by what.
-- Row mark: the Market's gold frame of a deal on the listing the Market's row stands for, where the Market frames
-- it (Figures.Of's frame); no other row, and none of his, carries one.
-- Empty: the no-scan text where no trader was read, else "None of the scans kept lists this item."
-- The tooltip beside a row is the game's own of the listing's kind, with the tooltip lines under it, then the
-- row's own words: "Price: <stack's>", "For one: <each> (<stack>)" for a stack, "Seller: <name>", "Scanned <ago>,
-- <span> left", "Listed <ago>", "Guild avg: <each> (<n> sales)", then where the listing can be bought (Where: the
-- zone, district and guild of its guild's trader this week), his own for his guild.
-- The rows are read again when the item's facts or his list change while the page shows ("item touched", "own
-- listings read", "own listing posted", "own listing sold", "read ended": a read of a trader hands his listings it
-- shows to his list).
--
-- MEMORY. The page read again reads into a second holder while the rows on show stand on the first. The one not on show is let
-- go once SPARE_MS pass with no further re-reading (a scan makes one every few seconds, and would make its arrays anew each
-- time), and both once the page is left (ui/Left).
--
-- Given `guild` as well (opened from a guild's page, Nav): the rows are the listings at that guild's trader and his
-- own in that guild, for that visit; the reading and every figure are the same, the narrowing is in the hand-over.
-- All Guilds (the action `allGuilds`) opens the page of the item with no guild. One "ui:" line such an opening.
--
--   get(row, name) answers rule 23's names for the listing: what "listing" (his own: "own listing", which no
--   purchase takes), item, kind, link, name, trader, guild, guildName, stack, total, each, ends, seller, level,
--   quality, alike (which of the listings alike to it in everything the row knows it is: 1 and the alike rows
--   before it in the facts' order). The Buy List's star is BuyList.Marked's, by that `alike`, as every page's.
--   ItemListings.VIEW   "itemListings"
local GM = GuildMarket
local Clock = GM.Clock
local Events = GM.Events
local Text = GM.Text
local Signal = GM.Signal
local Items = GM.Items
local Traders = GM.Traders
local Figures = GM.Figures
local Sellers = GM.Sellers
local Saved = GM.Saved
local BuyList = GM.BuyList
local Evidence = GM.Evidence
local Readings = GM.Readings
local ItemReadings = GM.ItemReadings
local Rows = GM.Rows
local Views = GM.Views
local Shell = GM.Shell
local ItemWords = GM.ItemWords
local Cells = GM.Cells
local Still = GM.Still
local Relevance = GM.Relevance
local ItemAccount = GM.ItemAccount
local Colours = GM.Colours
local ShoppingList = GM.ShoppingList
local Questions = GM.Questions
local Own = GM.Own
local Listings = GM.Listings
local Stands = GM.Stands
local Where = GM.Where
local Log = GM.Log

local ItemListings = {}

ItemListings.VIEW = "itemListings"

local NO_SCAN = "No trader scan is kept. At a guild trader, or in a guild store of your own at a banker, search "
  .. "with nothing set and press Scan Trader: the listings it reads are what this list shows."
local NONE = "None of the scans kept lists this item."
local LISTING_S = Evidence.LISTING_S

-- By column: the reading's sort, and whether the column's "down" is the reading's greatest first.
local SORTS = { price = { "each", true }, age = { "ends", false }, profit = { "margin", true }, percent = { "percent", true },
  seen = { "seen", true }, guild = { "guildOrder", true } }

local R = nil                   -- the holder of the reading on show
local CALLERS = { ItemListings.VIEW, ItemListings.VIEW .. ", asked again" }
-- The item on show, the reading's sort and its way, and the listing the Market's row of the item stands for
-- (Figures.Of's rep: its trader, kind, stack, price, end and seller; trader 0 where none stands), and 1 where the Market frames
-- that row in gold (Figures.Of's frame).
local shown = { item = 0, told = false, by = "each", down = false, repTrader = 0, repKind = 0, repStack = 0, repTotal = 0,
  repEnds = 0, repSeller = 0, framed = 0, seen = 0, seenEach = 0,    -- (seen: the guilds' sales in the days counted, and
  guild = nil, trader = nil,       -- their price for one). guild, trader: those given; nil for every guild's
  filters = nil, shown = 0, of = 0 }    -- the filters' values asked; how many rows the filters show, of how many

-- His listings of the item on show under the rule, by their numbers (Own.Next), as the reading's making had them: the
-- terms judged (kind, stack, price) and what the rule said.
local judged = { kind = {}, stack = {}, total = {}, margin = {}, percent = {}, deal = {}, price = {} }

-- Whether a row is one of the holder's: what every function of the view asks first, since the table may hold
-- other rows as it asks (the rows of the place before, sorted as the page opens, before this view's reading).
local function Has(row)
  return R ~= nil and type(row) == "number" and row >= 1 and row <= R.slots
end

-- His listing a row stands for: its guild, kind, stack, price and end; nothing where the row is none of his
-- listings of the item on show.
local function His(row)
  if type(row) ~= "number" or row >= 0 then
    return nil
  end
  local guildId, item, kind, stack, price, ends = Own.Mine(-row)
  if item ~= shown.item then
    return nil
  end
  return guildId, kind, stack, price, ends
end

-- His listing `mine` of these terms judged, on the figures of the item last made.
local function Judge(mine, kind, stack, total)
  judged.kind[mine], judged.stack[mine], judged.total[mine] = kind, stack, total
  judged.margin[mine], judged.percent[mine], judged.deal[mine], judged.price[mine] = Figures.Judge(kind, stack, total)
end

-- A figure of his listing under the rule. One the making did not meet in these terms (his list moved since, and the page
-- is about to be read again) is judged now.
local function Verdict(mine, key, kind, stack, total)
  if judged.kind[mine] ~= kind or judged.stack[mine] ~= stack or judged.total[mine] ~= total then
    Figures.Of(shown.item, Clock.Seconds())
    Judge(mine, kind, stack, total)
  end
  return judged[key][mine]
end

-- A row's value of one of the holder's columns. His own has no level; its margin, percent, deal and Fair Price
-- are the rule's for any listing at its price (Figures.Judge, on the item's figures as the reading made them); it has the
-- trader of its guild (0: not known) and is seen when his list there was last read.
local function Value(row, key)
  if Has(row) then
    return R[key][row]
  end
  local guildId, kind, stack, price, ends = His(row)
  if not guildId then
    return nil
  elseif key == "margin" or key == "percent" or key == "deal" or key == "price" then
    return Verdict(-row, key, kind, stack, price)
  elseif key == "kind" then return kind
  elseif key == "stack" then return stack
  elseif key == "total" then return price
  elseif key == "each" then return price / stack
  elseif key == "ends" then return ends
  elseif key == "seen" then return Own.At(guildId)
  elseif key == "trader" then return Traders.Number(guildId) or 0
  end
  return 0
end

-- Whether a scanned row is the listing the Market's row of the item stands for.
local function Represents(row)
  if not Has(row) then
    return false
  end
  -- (both are read from the facts at one moment, so the same listing has the very end)
  local grade, apart = Listings.Match(shown.item, shown.repKind, shown.repTrader, shown.repStack, shown.repTotal,
    Saved.Hours(shown.repEnds), shown.repSeller,
    shown.item, R.kind[row], R.trader[row], R.stack[row], R.total[row], Saved.Hours(R.ends[row]), R.seller[row])
  return grade == Listings.SAME and apart == 0
end

-- The Market's gold frame of a deal, on the listing its row stands for, where the Market frames it.
local function Frame(row)
  return shown.framed == 1 and Represents(row) and "gold" or nil
end

local function Guild(row)
  local guildId = Traders.Guild(R.trader[row])
  return guildId
end

-- Seen by the reading's clock, in the colour of its age, dim where the listing has more likely gone (Still.There);
-- his own never dim: when his list there was read, in that age's colour.
local function SeenCell(row)
  local seen = Value(row, "seen")
  return Cells.Seen(seen, R.now, His(row) ~= nil or Still.There(Value(row, "ends") - LISTING_S, seen, R.now))
end

local function GuildCell(row)
  local name = ItemWords.GuildCell(Value(row, "trader"))
  return His(row) and ItemWords.Yours(name) or name
end

local function Seller(row)
  local trader, place = R.trader[row], R.seller[row]
  if place <= 0 or place > Sellers.Open(trader) then
    return nil
  end
  return Sellers.Name(Sellers.At(place))
end

local function Quality(row)
  local kind = Value(row, "kind")
  if kind > Items.Kinds(shown.item) then
    return nil
  end
  return (select(4, Items.Kind(kind)))
end

-- Which of the listings alike to it in everything the reading keeps a scanned row's is: 1 and the alike rows before
-- it (the reading's slots follow the facts' order, as BuyList counts a group).
local function Alike(row)
  local kind, trader, stack, total, ends, seller = R.kind[row], R.trader[row], R.stack[row], R.total[row], R.ends[row],
    R.seller[row]
  local n = 1
  for slot = 1, row - 1 do
    if R.total[slot] == total and R.stack[slot] == stack and R.kind[slot] == kind and R.trader[slot] == trader
        and R.ends[slot] == ends and R.seller[slot] == seller then
      n = n + 1
    end
  end
  return n
end

local function Name(row)
  if not Has(row) then
    return His(row) and Colours.Marked(Colours.Quality(ItemWords.Name(shown.item, 0), Quality(row)), false,
      ShoppingList.Marked(shown.item)) or ""
  end
  return Colours.Marked(Colours.Quality(ItemWords.Name(shown.item, R.level[row]), Quality(row)),
    BuyList.Marked(shown.item, R.kind[row], Guild(row), R.stack[row], R.total[row], R.ends[row],
      Sellers.Of(R.trader[row], R.seller[row]), Alike(row)), ShoppingList.Marked(shown.item))
end

local function Words(row, place, add)
  local mine = His(row)
  if not Has(row) and not mine then
    return
  end
  local why = Has(row) and Relevance.Why(R.unfit[row])
  if why then
    add(why)
  end
  local now, trader, stack, ends = Clock.Seconds(), Value(row, "trader"), Value(row, "stack"), Value(row, "ends")
  add("Price: " .. Text.Gold(Value(row, "total")))
  if stack > 1 then
    add("For one: " .. Text.Gold(Value(row, "each")) .. " (" .. Text.Count(stack) .. ")")
  end
  if mine then
    add("Your listing")
    add(ItemWords.Read(Own.At(mine), Own.By(mine) == Own.SCAN, ends, now))
  else
    local seller = Seller(row)
    if seller then
      add("Seller: " .. seller)
    end
    add("Scanned " .. Cells.Ago(R.seen[row], now, Still.There(ends - LISTING_S, R.seen[row], now)) .. ", "
      .. Text.Span(ends - now) .. " left")
    local followups = Still.Followups(trader, ends - LISTING_S)       -- (his item 9: never followed up)
    add("Seen by " .. Text.Count(followups) .. (followups == 1 and " scan" or " scans") .. " since it was put up"
      .. (Relevance.Followed(followups) and "" or ", never followed up"))
  end
  add("Listed " .. Text.Ago(now - ends + LISTING_S))
  if shown.seen > 0 and shown.seenEach > 0 then
    add("Guild avg: " .. Text.Gold(shown.seenEach) .. " (" .. Text.Count(shown.seen)
      .. (shown.seen == 1 and " sale)" or " sales)"))
  end
  Where.Add(add, ItemWords.Guild(trader), Stands.Place(mine or Guild(row), now))
end

-- A row's place in the order on show: the sort's value, then (by guild) the trader.
local function Key(row)
  if shown.by == "guildOrder" then
    local trader = Value(row, "trader")
    return ItemWords.Guild(trader), trader
  end
  return Value(row, shown.by), 0
end

-- Whether row `a` comes before row `b` in the order on show: by Key, a scanned row before his among equals, his
-- among themselves by number.
local function Before(a, b)
  local a1, a2 = Key(a)
  local b1, b2 = Key(b)
  if a1 ~= b1 then
    return (a1 > b1) == shown.down
  elseif a2 ~= b2 then
    return (a2 > b2) == shown.down
  elseif (a > 0) ~= (b > 0) then
    return a > 0
  end
  return a > b
end

-- Whether a row passes the filters asked (engine/Relevance: the rule every page hides a row by), counted where
-- `count` (the Relevant tick's "shown of all").
local function Passes(row, count)
  local ends = Value(row, "ends")
  local pass = Relevance.Listing(shown.filters, Has(row) and R.unfit[row] or 0, ends - LISTING_S, Value(row, "seen"), R.now, Value(row, "trader"),
    not Has(row))
  if count then
    shown.of, shown.shown = shown.of + 1, shown.shown + (pass and 1 or 0)
  end
  return pass
end

-- Whether his listing `mine` of the item on show is a row of this page: of this visit's guild (any, where none is
-- given), and standing at the reading's clock (Listings.Stands). One past its end is no row and in no count: his
-- list keeps it until the game's list says what became of it (his trades' "Expired").
local function Shows(mine)
  local guildId, _, _, _, _, ends = Own.Mine(mine)
  return (not shown.guild or guildId == shown.guild) and Listings.Stands(ends, R.now)
end

-- His listing of the item on show that passes the filters and comes first in the order after row `after` (nil: the
-- first of all); a walk of his lists by cursor, no table made.
local function NextHis(after)
  local best = nil
  local mine = Own.Next(shown.item, 0)
  while mine do
    if not Shows(mine) or not Passes(-mine, false) then
      -- (his listing in another guild: not of this visit; one past its end; or one the filters hide)
    elseif (not after or Before(after, -mine)) and (not best or Before(-mine, best)) then
      best = -mine
    end
    mine = Own.Next(shown.item, mine)
  end
  return best
end

-- What the Relevant tick hides of the scans' listings on show, by each part of its rule, and the bounds it hid by: written
-- once an opening of the page with the tick on (come back to within a minute it is the same opening: ui/Left).
local function Tell(holder)
  if shown.told or shown.filters.relevant ~= true or not Log.On() then
    return
  end
  shown.told = true
  local tally, of, J = {}, 0, holder.judged
  for slot = 1, holder.slots do
    if not shown.guild or holder.trader[slot] == shown.trader then
      local unfit = holder.unfit[slot]
      tally[unfit], of = (tally[unfit] or 0) + 1, of + 1
    end
  end
  Log.Add("item I02", "%s%s: Relevant shows %s of %s listing(s); hidden: %s. At the level shown one is too dear over %s, the Fair Price is %s and the cheapest at a busy trader %s",
    Items.Name(shown.item) or "", shown.guild and " at " .. ItemWords.Guild(shown.trader) or "", Text.Whole(tally[0] or 0), Text.Whole(of),
    Relevance.Tallied(tally), Text.Whole(J.bound), Text.Whole(J.fair), Text.Whole(J.low))
end

-- Hands the reading's rows over, his own woven in by the sort's value. Where `first`, the listing the Market's row
-- stands for leads the rows the order does not put before it (the scanned listings that leave as much: the Market's
-- pick among equals), and stands in the order like any other: one of his own that leaves more comes above it. Given
-- a guild, only the rows at its trader and his in that guild.
local function Hand(holder, rows, ask, first)
  local his, lead = NextHis(nil), nil
  local guild, trader = shown.guild, shown.trader
  shown.shown, shown.of = 0, 0
  for position = 1, first and holder.n or 0 do
    local slot = holder.order[position]
    if Represents(slot) and (not guild or shown.repTrader == trader) and Passes(slot, false) then
      lead = slot
      break
    end
  end
  local led = lead == nil
  for position = 1, holder.n do
    local slot = holder.order[position]
    local turn = not led and not Before(slot, lead)     -- (the first row the order does not put before the lead)
    while his and Before(his, turn and lead or slot) do
      rows:Add(his)
      his = NextHis(his)
    end
    if turn then
      rows:Add(lead)
      led = true
      while his and Before(his, slot) do
        rows:Add(his)
        his = NextHis(his)
      end
    end
    if (not guild or holder.trader[slot] == trader) and Passes(slot, true) and slot ~= lead then
      rows:Add(slot)
    end
  end
  while his do
    rows:Add(his)
    his = NextHis(his)
  end
  local mine = Own.Next(shown.item, 0)
  while mine do                 -- (his own, each once)
    if Shows(mine) then
      Passes(-mine, true)
    end
    mine = Own.Next(shown.item, mine)
  end
  rows:Counted("relevant", Relevance.Counted(shown.shown, shown.of))
  rows:Final()
end

-- What the page shows of the item beside the scans' rows, taken as the reading has it made.
local function Took(F)
  shown.repTrader, shown.repKind, shown.repStack, shown.repTotal = F.repTrader, F.repKind, F.repStack, F.repTotal
  shown.repEnds, shown.repSeller, shown.framed = F.repEnds, F.repSeller, F.frame
  shown.seen, shown.seenEach = F.seen, F.seenEach
  for old in pairs(judged.kind) do
    judged.kind[old] = nil
  end
  local mine = Own.Next(shown.item, 0)
  while mine do
    local _, _, kind, stack, price = Own.Mine(mine)
    Judge(mine, kind, stack, price)
    mine = Own.Next(shown.item, mine)
  end
end

-- The order asked for, of an item with a Fair Price or with none: the reading's sort, its way, and whether the listing
-- the Market's row stands for leads.
local function Order(ask, isPriced)
  local by = SORTS[ask.sort] or SORTS.profit
  local down = ask.order == "down"
  if not by[2] then
    down = not down
  end
  -- Profit, most first, is how the Market picks the listing an item's row stands for (the cheapest unless another
  -- leaves more): that listing comes first, the rest by their profit. With no Fair Price there is no profit, and
  -- the Market's pick is the cheapest: the cheapest for one first.
  local first = by == SORTS.profit and down
  if first and not isPriced then
    by, down, first = SORTS.price, false, false
  end
  return by[1], down, first
end

local side = 1                  -- which of the two holders the rows on show were read into
local SPARE_MS = 20000
local spare, spareOff = Events.Timer("an item's Listings: the rows before", function()
  ItemReadings.Let(CALLERS[3 - side])
end)

-- What a listing on show is numbered in the holder just read: the one of its very terms, of a batch the one of its rank;
-- nothing where it stands no more.
local TERMS = { "kind", "trader", "stack", "total", "ends", "seller" }
-- By holder, his own listings of the item as its rows were handed over: by its number (a place in a list of his, which
-- another listing takes as one before it goes), its guild and terms.
local hisTerms = { {}, {} }

local function KeepHis(at)
  local terms = {}
  local mine = Own.Next(shown.item, 0)
  while mine do
    terms[mine] = table.concat({ Own.Mine(mine) }, " ")
    mine = Own.Next(shown.item, mine)
  end
  hisTerms[at] = terms
end

-- The number the listing of his that was `was` in the holder before has now, of several alike the one of its rank.
local function SameHis(terms, was)
  local rank, found = 0, nil
  for mine, words in pairs(terms) do
    rank = rank + ((mine <= was and words == terms[was]) and 1 or 0)
  end
  local mine = Own.Next(shown.item, 0)
  while mine and rank > 0 do
    if table.concat({ Own.Mine(mine) }, " ") == terms[was] then
      rank, found = rank - 1, mine
    end
    mine = Own.Next(shown.item, mine)
  end
  return found
end

local function Same(from, into, terms)
  return function(row)
    if row < 1 then
      local mine = SameHis(terms, -row)
      return mine and -mine or nil
    end
    return Rows.Like(from, row, into, into.slots, TERMS)
  end
end

local function Read(ask, rows)
  local item = ask.given and ask.given.item
  if not item then
    rows:Final()
    return nil
  end
  shown.told = shown.told and item == shown.item and shown.guild == ask.given.guild
  if item ~= shown.item then
    shown.repTrader, shown.framed, shown.seen = 0, 0, 0      -- (none of the item before is this one's)
  end
  shown.item, shown.filters = item, ask.filters
  shown.guild = ask.given.guild
  shown.trader = shown.guild and Traders.Number(shown.guild) or nil
  ItemAccount.Open(item)
  local first
  local function Made(F)
    Took(F)
    shown.by, shown.down, first = Order(ask, F.price > 0)
    return shown.by, shown.down
  end
  -- (the page asked again: its rows stand, read from their own holder, until the new ones land out of the other)
  spareOff()
  local stands = ask.kept and R ~= nil and R or nil
  local into = stands and 3 - side or side
  local caller = CALLERS[into]
  Readings.Cancel(CALLERS[3 - into])
  local read = ItemReadings.Listings(caller, item, { made = Made, trader = shown.trader }, function(holder)
    if not holder.pending and rows:Live() then
      R, side = holder, into
      if stands then
        rows:Same(Same(stands, holder, hisTerms[3 - into]))
        stands = nil                 -- (this function stays with the holder now on show, and would keep the other)
      end
      spare(SPARE_MS)                -- (also after a sort, which called off the wait begun by the re-reading before it)
      KeepHis(into)
      Hand(holder, rows, ask, first)
      Tell(holder)
    end
  end)
  if not stands then
    R = read
  end
  return function()
    Readings.Cancel(caller)
  end
end

local function Left()
  shown.told = false
  spareOff()
  ItemReadings.Let(CALLERS[3 - side])
  if ItemReadings.Let(CALLERS[side]) then
    R = nil
  end
end

local function Get(row, name)
  local mine = His(row)
  if not Has(row) and not mine then
    return nil
  end
  if name == "what" then return mine and "own listing" or "listing"
  elseif name == "item" then return shown.item
  elseif name == "kind" then return Value(row, "kind")
  elseif name == "link" then return Items.Link(shown.item, Value(row, "kind"))
  elseif name == "name" then return Items.Name(shown.item)
  elseif name == "trader" then return Value(row, "trader")
  elseif name == "guild" then return mine or Guild(row)
  elseif name == "guildName" then return ItemWords.Guild(Value(row, "trader"))
  elseif name == "stack" or name == "total" or name == "each" or name == "ends" or name == "level" then
    return Value(row, name)
  elseif name == "seller" then return not mine and Seller(row) or nil
  elseif name == "alike" then return not mine and Alike(row) or nil
  elseif name == "quality" then return Quality(row)
  end
  return nil
end

Views.Declare({
  name = ItemListings.VIEW,
  columns = {
    { id = "icon", kind = "icon", header = "", width = 48,
      cell = function(row) return Value(row, "kind") and Questions.Icon(shown.item, Value(row, "kind")) or nil end,
      about = "The item's picture." },
    { id = "name", kind = "name", header = "Item", sorts = "text", first = "up", cell = Name,
      text = function(row) return Value(row, "level") and ItemWords.Name(shown.item, Value(row, "level")) or "" end,
      about = "The item's name, in the colour of its quality, with its level for gear; a star before it means this listing is on your Buy List"
        .. (ShoppingList.Present() and ", a purple asterisk that its item is on your Shopping List or one of its saved searches finds it" or "") .. "." },
    { id = "age", header = "Age", sorts = true, first = "down",
      cell = function(row) return Cells.Age(Value(row, "ends") - LISTING_S, R.now) end,
      about = "How long this listing has been up: green under a day, orange from a week, red from two weeks." },
    { id = "price", header = "Price", sorts = true, first = "up",
      cell = function(row) return Cells.Price(Value(row, "each"), Value(row, "stack"), Value(row, "price")) end,
      about = "The price for one, the stack in brackets, then after the slash the item's Fair Price: what it usually sells for, derived from sales and listings." },
    { id = "profit", header = "Profit", sorts = true, first = "down",
      cell = function(row) return Cells.Profit(Value(row, "total"), Value(row, "margin"), Value(row, "price")) end,
      about = "What the whole stack costs, then what you would make selling it again at the Fair Price after the trader's fee: gold for a gain, dim for a loss. Your own listing shows what a buyer would make of it." },
    { id = "percent", header = "%", sorts = true, first = "down",
      cell = function(row) return Cells.Percent(Value(row, "percent"), not His(row) and Value(row, "deal") or 0, Value(row, "price")) end,
      about = "That profit as a share of what you pay. Gold when the listing is a deal; never gold on your own listing." },
    { id = "seen", header = "Seen", sorts = true, first = "down",
      cell = SeenCell,
      about = "How long ago the listing was last seen standing, by a scan of its trader or a search: green within 6 hours, orange in 3 days, red older; faded where it has more likely gone than not. Your own: when your listings there were last read." },
    { id = "guild", kind = "words", header = "Guild", sorts = true, first = "up",
      cell = GuildCell,
      about = "The guild whose trader holds this listing; \"(yours)\" after it on a listing of your own." },
  },
  sort = { column = "profit", order = "down" },
  reset = { column = "profit", order = "down" },
  filters = { Relevance.Tick("Shows the listings worth a look: ones you can likely still buy, at a price people pay, or just the cheapest where all are dearer. With all guilds on show, one at a quiet trader must also be cheaper than at the busy ones. Deals you can likely still buy, and your own listings, always show. Untick it and each listing it hides says why."),
    Relevance.FILTERS.seen, Relevance.FILTERS.age, Relevance.FILTERS.busy, Relevance.FILTERS.seller },
  read = Read,
  reading = "Reading the trader scans.",
  empty = function(ask)
    if shown.of > 0 then
      return "The filters hide all " .. Text.Count(shown.of) .. " listings of this item. "
        .. Relevance.Shown(ask.filters, "those it hides, each with why")
    elseif ask.given and ask.given.guild and Traders.Count() > 0 then
      return "None of the scans kept lists this item at " .. (ask.given.guildName or "this guild") .. ". All Guilds shows every guild's."
    end
    return Traders.Count() == 0 and NO_SCAN or NONE
  end,
  frame = Frame,
  beside = function(row) return Get(row, "link"), Get(row, "stack") end,
  words = Words,
  get = Get,
  left = Left,
})

-- The item on show changed under the page: its rows are read again.
Signal.On("item touched", function(item)
  local place = Shell.Place()
  if place and place.view == ItemListings.VIEW and place.given and place.given.item == item then
    Shell.Again()
  end
end)

-- His list at a guild changed: the page's rows of his are read again.
local function HisChanged()
  local place = Shell.Place()
  if place and place.view == ItemListings.VIEW then
    Shell.Again()
  end
end
Signal.On("own listings read", HisChanged)
Signal.On("own listing posted", HisChanged)
Signal.On("own listing sold", HisChanged)
Signal.On("read ended", HisChanged)

GM.ItemListings = ItemListings
