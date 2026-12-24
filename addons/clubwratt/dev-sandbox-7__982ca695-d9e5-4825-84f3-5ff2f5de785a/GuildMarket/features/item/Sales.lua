-- ItemSales: the view `itemSales`, an item's sales in his guilds and its listings that went between two reads.
-- Given `item`. Two readings (ItemReadings.Sales and .Goings) are taken whole, then their rows are put in the
-- order asked: a row is a sale's slot (above 0) or a going's slot negated (below 0) in its reading's holder. That is
-- done in the step the second reading ends in where they are few (LIGHT), else by a job of its own over as many frames
-- as it takes (his heaviest item has three thousand rows); the rows on show stand until all are in order.
--
-- Columns: the item's icon, Item (the name with its level's word, in its quality's colour), Price (for one,
-- "(quantity)" where more than one, then " / <Fair Price>" of the row's own level, by the Market's Price words
-- (ItemWords.Price); a day's sum: the average for one over that day's sales and the units sold that day, James
-- 2026-12-12: "I'm not seeing (4) on the price cell"), vs Fair
-- (that price for one against the Fair Price, ItemWords.Against), Total (the whole gold), Duration (how long its
-- listing stood before it sold: the shortest and the longest it can have, "17h-21h", once where both word the
-- same, "5d"; a listing that went: from its age as it was last seen to its age as it was found gone, its age known
-- from the hours it had left; one he bought, or a sale of his whose listing his journal holds: one figure; anything
-- else "-"), Sold (a sale: how long ago; a day's sum: the day's span, "9d-10d"; a listing that went: the window it
-- went in, "2h-15h"; one he bought: how long ago; dim from a week, as a sale's age: Colours.Age), Guild (a sale:
-- the guild, "<guild> (yours)" for his own (ItemWords.Yours), a day's sum "<guild> (<n> sales that day)"; a
-- listing that went: "<guild> (<word>)", the word "you bought", "relisted" or "sold or removed"). Duration stands
-- left of Sold (James, 2026-12-11: "duration should be to the left of sold"). Sorts: Sold
-- (newest first, the default), Price (cheapest first), Total (most first), Duration (the middle of its range,
-- longest first; a "-" last either way).
-- Filter: `period`, a choice: 24 Hours, 3 Days, 7 Days, 14 Days, 30 Days (first: the 28 days of sales kept),
-- 90 Days, All Kept.
-- Beside a row: the item's own tooltip, as on every page whose rows are items (its price lines with it), and under
-- it the row's words (`words`), a line each: a sale's quantity, price, price for one, when, guild and "Your sale"; a day's sum: its
-- sales that day, units, gold, price for one on average, the day and guild; a listing that went: where, how it
-- went, its window, and the chance the rule gives it of having been a sale.
-- What a row stands for decides what it says (the reading's `summed`, never its count): a sale whose time is known
-- shows that time; a day's sum, whatever its count (one left after his own are taken out included), shows the day's
-- span and says it is that day's sales; a listing that went shows the window it went in.
-- The rows are read again when the item's facts change while the page shows ("item touched").
-- The page read again reads into a second set of holders while the rows on show stand on the first; the set not on show is let
-- go once SPARE_MS pass with no further re-reading, as an item's Listings does (features/item/Listings.lua, MEMORY), and both
-- once the page is left: at his heaviest item a set is over two megabytes of the console's.
-- A listing that went from a trader of one of his own guilds is told apart by that guild's sales history
-- (features/item/Fates.lua): one that sold is not a row of its own, its sale's row has the Duration its listing
-- gives (one figure); one the history holds no sale of reads "<guild> (removed)"; "sold or removed" stays only where
-- the guild's history is not read for its time. One "ui:" line a reading whose counts of these moved.
-- Given `guild` as well (opened from a guild's page, Nav): the rows are that guild's sales and the listings that went
-- from its trader, for that visit; the readings and every figure are the same, the narrowing is in the hand-over.
-- All Guilds (the action `allGuilds`) opens the page of the item with no guild. One "ui:" line such an opening.
--
--   get(row, name): what "sale" or "going", item, kind, link, name, trader, guild, guildName, stack, total,
--   each, level, quality.   ItemSales.VIEW  "itemSales"
--   ItemSales.Day(reading, slot, now) -> day, ago, sales   a day's sum of a sales reading (ItemReadings.Sales, its
--                         `summed` 1) in words: its day as the span ago of its two ends, "9d-10d", how long ago
--                         the nearer end was, and its count, "12 sales that day". The Sold cell, the words beside
--                         a sum and the item card's Sales Latest word a sum by it
local GM = GuildMarket
local Clock = GM.Clock
local Events = GM.Events
local Work = GM.Work
local Ordered = GM.Ordered
local Text = GM.Text
local Signal = GM.Signal
local Items = GM.Items
local Traders = GM.Traders
local Figures = GM.Figures
local Readings = GM.Readings
local ItemReadings = GM.ItemReadings
local Rows = GM.Rows
local Views = GM.Views
local Shell = GM.Shell
local ItemWords = GM.ItemWords
local Relevance = GM.Relevance
local LeftOut = GM.Filters.LeftOut
local Cells = GM.Cells
local ItemAccount = GM.ItemAccount
local Colours = GM.Colours
local ShoppingList = GM.ShoppingList
local Questions = GM.Questions
local Log = GM.Log
local HistoryHeld = GM.HistoryHeld
local ItemFates = GM.ItemFates

local ItemSales = {}

ItemSales.VIEW = "itemSales"
-- The two sets of holders' callers: a page asked again reads into the set not on show.
local CALLERS = { { "itemSales: sales", "itemSales: goings" }, { "itemSales: sales, asked again", "itemSales: goings, asked again" } }

local DAY = 86400
local PERIODS = {
  { id = "24h", label = "24 Hours", seconds = DAY }, { id = "3d", label = "3 Days", seconds = 3 * DAY },
  { id = "7d", label = "7 Days", seconds = 7 * DAY }, { id = "14d", label = "14 Days", seconds = 14 * DAY },
  { id = "30d", label = "30 Days", seconds = 30 * DAY }, { id = "90d", label = "90 Days", seconds = 90 * DAY },
  { id = "all", label = "All Kept", seconds = 0 },
}
local BOUGHT, UNDERCUT, RELISTED, BOTH = 1, 3, 4, 5
-- By column: the value a row is put in order by; "down" puts the greatest first.
local DURATION = "duration"           -- (worked out a row, no column of either holder)
local KEYS = { price = "each", total = "total", sold = "time", duration = DURATION }
local LIGHT = 100                     -- rows of the two readings put in order at once: some 3 ms of the console's
local HOUR, RUN_H = 3600, 720         -- a listing runs 30 days from when it was put up

-- What a page of rows stands on: S and G, the two holders of its reading; `level` and `fair` by kind of the item, as the
-- reading's making had them: its level, and the Fair Price of that level (0: of a kind the item no longer has), so no cell
-- prices the item again; `fates`, what became of the goings. `on` is the set on show and `to` the one being read: the same,
-- but where the page is asked again, whose rows stand until the new ones land.
local function Set()
  return { S = nil, G = nil, level = {}, fair = {}, fates = ItemFates.New() }
end
local sets = { Set(), Set() }
local side = 1                        -- which of them is on show
local on, to = sets[1], sets[1]
local shown = { item = 0, now = 0, guild = nil, trader = nil, told = nil,    -- guild, trader: those given; nil for all
  of = 0 }                      -- the rows of the Period, before the other filters
-- The rows on their way to the table: in the order asked, made again at each reading; by what and which way; each one's
-- middle duration where that is it (by a sale's slot, and a going's after the last of those).
local order, sorter, sortBy, sortDown, middle = {}, Ordered.New(), "time", true, {}
local handing = nil                   -- the job that hands the rows of a heavy item over

-- The set's holders are let go where they are of many rows: true where one was.
local function Let(i)
  local X = sets[i]
  local sales, goings = ItemReadings.Let(CALLERS[i][1]), ItemReadings.Let(CALLERS[i][2])
  if sales or goings then             -- (the two stand or go together: a row is of either)
    X.S, X.G, X.fates = nil, nil, ItemFates.New()
  end
  return sales or goings
end

local SPARE_MS = 20000
local spare, spareOff = Events.Timer("an item's Sales: the rows before", function()
  Let(3 - side)
end)
local SOLD, REMOVED, UNKNOWN = ItemFates.SOLD, ItemFates.REMOVED, ItemFates.UNKNOWN
local told = { item = 0, sold = 0, removed = 0, unknown = 0 }     -- the fates last written to the log

local function Period(id)
  for i = 1, #PERIODS do
    if PERIODS[i].id == id then
      return PERIODS[i]
    end
  end
  return PERIODS[3]
end

-- A going's how without the mark of a search. (X, here and below: the set the row is of, `on` or `to`.)
local function How(X, row)
  local how = X.G.how[-row]
  return how > 5 and how - 4 or how, how > 5
end

-- A row's status (engine/Relevance): a sale or a day's sum Sold; a going by how it went, its fate at his own guild's
-- trader and the rule's chance.
local function Status(X, row)
  if row > 0 then
    return Relevance.SOLD
  end
  local how = How(X, row)
  return Relevance.Status(false, how == BOUGHT, how == RELISTED or how == BOTH, ItemFates.Of(X.fates, -row) == REMOVED,
    X.G.chance[-row])
end

-- Whether a row to come, of the Period, passes the filters asked, counted among the Period's (shown.of): the rule every
-- sales page hides a row by (Relevance.Sale).
local function Passes(values, row)
  shown.of = shown.of + 1
  local status = Status(to, row)
  local trader = row > 0 and (Traders.Number(to.S.guild[row]) or 0) or to.G.trader[-row]
  local listed = not (values.status and LeftOut(values.status, status))
  return Relevance.Sale(values, status, listed, trader, row > 0 and to.S.own[row] == 1)
end

local function Value(row, key)
  if row > 0 then
    return on.S[key][row]
  end
  return on.G[key][-row]
end

-- The shortest and the longest a row's listing can have stood before it sold or went, in seconds; nothing where
-- that is not known: a guild's sale names no listing, nor does a day's sum (`listed` 0).
local function Stood(X, row)
  local S, G = X.S, X.G
  if row > 0 then
    local listed, going = S.listed[row], ItemFates.Listing(X.fates, row)
    if listed ~= 0 then
      return S.time[row] - listed, S.time[row] - listed
    elseif not going or RUN_H < G.left[going] then
      return nil
    end
    -- (the listing a scan saw, which this sale ended: its age as it was found gone, less the time since the sale)
    local stood = math.max(0, (RUN_H - G.left[going]) * HOUR - (G.time[going] - S.time[row]))
    return stood, stood
  end
  local longest = (RUN_H - G.left[-row]) * HOUR          -- its age as it was found gone, or bought
  if longest < 0 then
    return nil
  elseif How(X, row) == BOUGHT then
    return longest, longest
  end
  return math.max(0, longest - G.window[-row]), longest
end

-- The value a row to come is put in order by; nothing for a row of no duration.
local function Key(row)
  if sortBy ~= DURATION then
    return row > 0 and to.S[sortBy][row] or to.G[sortBy][-row]
  end
  return middle[row > 0 and row or to.S.slots - row] or nil
end

local function Before(a, b)
  local va, vb = Key(a), Key(b)
  if va ~= vb then
    if not va or not vb then
      return not vb                   -- a row of no duration goes last either way
    elseif sortDown then
      return va > vb
    end
    return va < vb
  end
  return a < b
end

-- THE HAND-OVER, in phases, each on from job.at and left at the deadline after any row: phase(job, deadline) -> whether
-- it is done. job.n rows are in `order` so far.

-- The sales of the Period that pass.
local function TakeSales(job, deadline)
  local S = to.S
  for position = job.at, S.n do
    local slot = S.order[position]
    if job.guild and S.guild[slot] ~= job.guild then
      -- (another guild's sale: not of this visit)
    elseif not job.since or S.time[slot] >= job.since then
      if Passes(job.ask.filters, slot) then
        job.n = job.n + 1
        order[job.n] = slot
      end
    else
      shown.older, shown.olderHis = shown.older + 1, shown.olderHis + S.own[slot]
    end
    job.at = position + 1
    if deadline and Clock.Ms() >= deadline then
      return false
    end
  end
  return true
end

-- What became of each listing that went from his own guilds' traders.
local function Settle(job, deadline)
  job.sold, job.removed, job.unknown = ItemFates.Settle(to.fates, to.S, to.G, HistoryHeld.Covers, deadline)
  return job.sold ~= nil
end

-- The listings that went. One from his own guild's trader that sold is its sale's row, not a row of its own.
local function TakeGoings(job, deadline)
  local G = to.G
  for position = job.at, G.n do
    local slot = G.order[position]
    if (not job.guild or G.trader[slot] == job.trader) and (not job.since or G.time[slot] >= job.since)
        and ItemFates.Of(to.fates, slot) ~= SOLD and Passes(job.ask.filters, -slot) then
      job.n = job.n + 1
      order[job.n] = -slot
    end
    job.at = position + 1
    if deadline and Clock.Ms() >= deadline then
      return false
    end
  end
  return true
end

-- The rows' durations, where they are put in order by them.
local function Middles(job, deadline)
  for k = job.at, sortBy == DURATION and job.n or 0 do
    local row = order[k]
    local shortest, longest = Stood(to, row)
    middle[row > 0 and row or to.S.slots - row] = shortest and (shortest + longest) / 2 or false
    job.at = k + 1
    if deadline and Clock.Ms() >= deadline then
      return false
    end
  end
  Ordered.Begin(sorter, order, job.n, Before)
  return true
end

local function Arrange(_, deadline)
  local list = Ordered.Step(sorter, deadline)
  order = list or order
  return list ~= nil
end

local function Give(job, deadline)
  for k = job.at, job.n do
    job.rows:Add(order[k])
    job.at = k + 1
    if deadline and k < job.n and Clock.Ms() >= deadline then
      return false
    end
  end
  return true
end

-- What a row on show is numbered among those just read: the sale or the listing of its very terms (Rows.Like).
local SALE = { "kind", "guild", "quantity", "total", "time", "own", "summed" }
local GOING = { "kind", "trader", "stack", "total", "time", "how", "left", "window" }

local function Same(from, into)
  return function(row)
    if row > 0 then
      return Rows.Like(from.S, row, into.S, into.S.slots, SALE)
    end
    local slot = Rows.Like(from.G, -row, into.G, into.G.slots, GOING)
    return slot and -slot
  end
end

-- The page's lines, and the rows are the table's: what they stand on is the set on show.
local function Land(job)
  local sold, removed, unknown = job.sold, job.removed, job.unknown
  if sold + removed + unknown > 0 and (told.item ~= shown.item or told.sold ~= sold or told.removed ~= removed
      or told.unknown ~= unknown) then
    told.item, told.sold, told.removed, told.unknown = shown.item, sold, removed, unknown
    Log.Add("ui U03", "item sales: item %.0f: %.0f listing(s) gone at his guilds' traders: %.0f sold (its sale's row), %.0f "
      .. "removed, %.0f not known (the guild's history not read for its time, or only a day's sum kept of it)",
      shown.item, sold + removed + unknown, sold, removed, unknown)
  end
  if job.guild and shown.told ~= job.ask.place then
    shown.told = job.ask.place
    Log.Add("ui U03", "item sales: item %.0f at guild %.0f alone: %.0f row(s) of the %.0f sale(s) and %.0f gone listing(s) kept",
      shown.item, job.guild, job.n, to.S.n, to.G.n)
  end
  if on ~= to then
    job.rows:Same(Same(on, to))
    on, side = to, 3 - side
  end
  spare(SPARE_MS)                     -- (also after a sort, which called off the wait begun by the re-reading before it)
  handing = nil
  job.rows:Counted("relevant", Relevance.Counted(job.n, shown.of))
  job.rows:Final()
  return true
end

local PHASES = { TakeSales, Settle, TakeGoings, Middles, Arrange, Give, Land }

local function Step(job, deadline)
  while job.phase <= #PHASES do
    if not job.rows:Live() then
      return true
    elseif not PHASES[job.phase](job, deadline) then
      return false
    end
    job.phase, job.at = job.phase + 1, 1
    if deadline and job.phase <= #PHASES and Clock.Ms() >= deadline then
      return false
    end
  end
  return true
end

-- Both readings are whole: their rows are handed over, at once where they are few.
local function Hand(rows, ask)
  if to.S.pending or to.G.pending or not rows:Live() then
    return
  end
  local period = Period(ask.filters.period)
  shown.older, shown.olderHis, shown.of = 0, 0, 0
  sortBy, sortDown = KEYS[ask.sort] or "time", ask.order ~= "up"
  ItemFates.Begin(to.fates)
  local job = { name = "an item's sales put in order", rank = Work.SCREEN, step = Step, phase = 1, at = 1, n = 0, rows = rows,
    ask = ask, since = period.seconds > 0 and shown.now - period.seconds or nil, guild = shown.guild, trader = shown.trader }
  if to.S.n + to.G.n <= LIGHT then
    Step(job, nil)
  else
    handing = Work.Add(job)
  end
end

-- What the page shows of the item beside its rows, taken as the goings' reading has it made.
local function Took()
  local level, fair = to.level, to.fair
  for kind in pairs(level) do
    level[kind], fair[kind] = nil, nil
  end
  level[0], fair[0] = 0, (Figures.Level(0, nil))
  for kind = 1, Items.Kinds(shown.item) do
    local itsLevel, quality = Figures.Kind(kind)
    level[kind], fair[kind] = itsLevel, (Figures.Level(itsLevel, quality))
  end
end

local function Read(ask, rows)
  local item = ask.given and ask.given.item
  if not item then
    rows:Final()
    return nil
  end
  spareOff()
  shown.item, shown.now = item, Clock.Seconds()
  shown.guild = ask.given.guild
  shown.trader = shown.guild and Traders.Number(shown.guild) or nil
  ItemAccount.Open(item)
  local function Changed()
    Hand(rows, ask)
  end
  -- (the page asked again: its rows stand on their own set until the new ones land out of the other)
  local into = ask.kept and on.S ~= nil and 3 - side or side
  to = sets[into]
  local callers = CALLERS[into]
  to.S = ItemReadings.Sales(callers[1], item, Changed)
  to.G = ItemReadings.Goings(callers[2], item, Changed, Took)
  return function()
    Readings.Cancel(callers[1])
    Readings.Cancel(callers[2])
    if handing then
      Work.Cancel(handing)
      handing = nil
    end
  end
end

local function Left()
  spareOff()
  local other, own = Let(3 - side), Let(side)
  if other or own then
    order, middle, sorter = {}, {}, Ordered.New()
  end
end

-- A sale's guild's name; as a cell shows it (the busy colour) where `cell`.
local function SaleGuild(row, cell)
  local trader = Traders.Number(on.S.guild[row])
  return trader and (cell and ItemWords.GuildCell(trader) or ItemWords.Guild(trader)) or ""
end

-- Whether a row is one of the two holders': what the cells naming the item ask first, since the table may hold
-- other rows as it asks.
local function Has(row)
  return on.S ~= nil and type(row) == "number" and (row > 0 and row <= on.S.slots or row < 0 and -row <= on.G.slots)
end

local function Kind(row)
  return row > 0 and on.S.kind[row] or on.G.kind[-row]
end

local function Level(row)
  return row > 0 and (on.level[on.S.kind[row]] or 0) or on.G.level[-row]
end

local function Quality(kind)
  if kind < 1 or kind > Items.Kinds(shown.item) then
    return nil
  end
  return (select(4, Items.Kind(kind)))
end

local function Name(row)
  if not Has(row) then
    return ""
  end
  return Colours.Marked(Colours.Quality(ItemWords.Name(shown.item, Level(row)),
    Quality(Kind(row))), false, ShoppingList.Marked(shown.item))
end

-- The Fair Price of a row's own level and quality, from the item's figures as the reading saw them (Took).
local function Fair(row)
  return on.fair[Kind(row)] or on.fair[0] or 0
end

local function Price(row)
  return Cells.Price(Value(row, "each"), row > 0 and on.S.quantity[row] or on.G.stack[-row], Fair(row))
end

local function Against(row)
  return ItemWords.Against(Value(row, "each"), Fair(row))
end

-- A stretch of time in words, each end by `word`: "2h-15h"; one word where both ends word the same.
local function Range(word, from, to)
  local a, b = word(from), word(to)
  if a == b then
    return a
  end
  return a .. "-" .. b
end

local function Window(row)
  local now = Clock.Seconds()
  local at = on.G.time[-row]
  return Range(Text.Span, now - at, now - at + on.G.window[-row])
end

-- How long a listing stood before it sold, from the shortest and the longest it can have: "-" where either is
-- unknown. In the colours of a listing's Age where the range is surely of one (Colours.Stood): a quick sale green,
-- one that stood a week orange, two weeks red.
local function Duration(shortest, longest)
  if not shortest or not longest then
    return "-"
  end
  return Colours.Stood(Range(Text.Long, shortest, longest), shortest, longest)
end

function ItemSales.Day(reading, slot, now)
  local ago, n = now - reading.time[slot], reading.count[slot]      -- (its time is its day's first second)
  return Text.Span(ago - DAY) .. "-" .. Text.Span(ago), ago - DAY,
    n == 1 and "1 sale that day" or Text.Count(n) .. " sales that day"
end

-- When a row sold or went, in words, and how long ago its nearer end was.
local function When(row)
  local now = Clock.Seconds()
  if row > 0 then
    if on.S.summed[row] == 1 then
      local day, ago = ItemSales.Day(on.S, row, now)
      return day, ago
    end
    return Text.Span(now - on.S.time[row]), now - on.S.time[row]
  end
  if How(on, row) == BOUGHT then
    return Text.Span(now - on.G.time[-row]), now - on.G.time[-row]
  end
  return Window(row), now - on.G.time[-row]
end

local function Sold(row)
  return Colours.Age(When(row))
end

-- A day's sum's count in words: "1 sale that day", "12 sales that day".
local function DaySales(row)
  return (select(3, ItemSales.Day(on.S, row, Clock.Seconds())))
end

local function Guild(row)
  if row > 0 then
    if on.S.summed[row] == 1 then
      return SaleGuild(row, true) .. " (" .. DaySales(row) .. ")"
    end
    return on.S.own[row] == 1 and ItemWords.Yours(SaleGuild(row, true)) or SaleGuild(row, true)
  end
  local how = How(on, row)
  local word = how == BOUGHT and "you bought" or (how == RELISTED or how == BOTH) and "relisted"
    or ItemFates.Of(on.fates, -row) == REMOVED and "removed" or "sold or removed"
  -- (the word dim where the row is not relevant: the colour and the filter are one predicate)
  return ItemWords.GuildCell(on.G.trader[-row]) .. " (" .. (Relevance.Relevant(Status(on, row)) and word or Colours.Dim(word)) .. ")"
end

local function SumWords(row)
  return DaySales(row) .. ", kept as one sum: the time of each is not kept."
    .. "\nUnits: " .. Colours.Gold(Text.Count(on.S.quantity[row]))
    .. "\nGold: " .. Colours.Gold(Text.Gold(on.S.total[row]))
    .. "\nFor one, on average: " .. Colours.Gold(Text.Gold(on.S.each[row]))
    .. "\nThe day: " .. (When(row)) .. " ago"
    .. "\nGuild: " .. SaleGuild(row)
end

local function SaleWords(row)
  if on.S.summed[row] == 1 then
    return SumWords(row)
  end
  local text = "Quantity: " .. Colours.Gold(Text.Count(on.S.quantity[row]))
    .. "\nPrice: " .. Colours.Gold(Text.Gold(on.S.total[row]))
    .. "\nFor one: " .. Colours.Gold(Text.Gold(on.S.each[row]))
    .. "\nSold: " .. Text.Ago(Clock.Seconds() - on.S.time[row])
    .. "\nGuild: " .. SaleGuild(row)
  if ItemFates.Listing(on.fates, row) and Stood(on, row) then
    text = text .. "\nIts listing stood " .. Text.Long((Stood(on, row))) .. " before it sold."
  end
  if on.S.own[row] == 1 then
    return text .. "\nYour sale"
  end
  return text
end

local function GoingWords(row)
  local where = ItemWords.Guild(on.G.trader[-row])
  local how, search = How(on, row)
  if how == BOUGHT then
    return "You bought this listing at " .. where .. "."
  end
  local fate = ItemFates.Of(on.fates, -row)
  local text = "A listing at " .. where .. " that " .. (search and "a search" or "the next scan") .. " no longer found"
    .. (fate == REMOVED and "." or fate == UNKNOWN and ": sold or taken down."
      or ": sold or taken down. The game does not say which.")
    .. "\nIt went " .. Window(row) .. " ago (between the two looks)."
  if how == RELISTED or how == BOTH then
    text = text .. "\nIts seller has the item up in a new listing: likely taken down and priced anew."
  end
  if fate then      -- (a trader of his own guild: the guild's sales history says, where it is read for that time)
    return text .. (fate == REMOVED
      and "\nYour guild's sales history holds no sale of it in that time: its seller took it down, or it ran out."
      or "\nYour guild's sales history is not read for that time yet: once it is, this row says which.")
      .. "\nCounts for nothing in the Fair Price: your own guilds' sales are known, and those count."
  end
  if how == UNDERCUT or how == BOTH then
    text = text .. "\nA cheaper listing of the item stayed: a buyer takes the cheapest first."
  end
  return text .. "\nCounts toward the Fair Price by its chance of having sold: " .. Text.Percent(100 * on.G.chance[-row]) .. "."
end

-- The row's own words under the item's tooltip, a line each, as every page whose rows are items has them.
local function Words(row, _, add)
  if not Has(row) then
    return
  end
  for line in string.gmatch(row > 0 and SaleWords(row) or GoingWords(row), "[^\n]+") do
    add(line)
  end
end

local function Get(row, name)
  if not Has(row) then
    return nil
  end
  local sale = row > 0
  local kind = Kind(row)
  local trader = sale and Traders.Number(on.S.guild[row]) or (not sale and on.G.trader[-row]) or nil
  if name == "what" then return sale and "sale" or "going"
  elseif name == "item" then return shown.item
  elseif name == "kind" then return kind
  elseif name == "link" then return Items.Link(shown.item, kind)
  elseif name == "name" then return Items.Name(shown.item)
  elseif name == "trader" then return trader
  elseif name == "guild" then return sale and on.S.guild[row] or (Traders.Guild(trader))
  elseif name == "guildName" then return trader and ItemWords.Guild(trader) or nil
  elseif name == "stack" then return sale and on.S.quantity[row] or on.G.stack[-row]
  elseif name == "total" then return Value(row, "total")
  elseif name == "each" then return Value(row, "each")
  elseif name == "level" then return Level(row)
  elseif name == "quality" then return Quality(kind)
  end
  return nil
end

-- The card beside a row: the item, and the count the row stands for (a sale's quantity, a gone listing's stack);
-- a day's sum is many sales, so no one count.
local function Beside(row)
  local summed = row > 0 and Has(row) and on.S.summed[row] == 1
  return Get(row, "link"), not summed and Get(row, "stack") or nil
end

-- The empty text of a visit given a guild: it names the guild and the way to every guild's.
local function EmptyAt(ask, period)
  local where = ask.given.guildName or "this guild"
  return "No sale of it in " .. where .. " and no listing of it sold or removed there between scans"
    .. (period.seconds == 0 and ", as far back as Guild Market has kept." or " in " .. string.lower(period.label) .. ".")
    .. " All Guilds shows every guild's."
end

local function Empty(ask)
  local period = Period(ask.filters and ask.filters.period)
  if shown.of > 0 then
    return "The filters hide all " .. Text.Count(shown.of) .. " rows of " .. string.lower(period.label) .. ". "
      .. Relevance.Shown(ask.filters, "the listings that went and more likely did not sell")
  elseif ask.given and ask.given.guild then
    return EmptyAt(ask, period)
  elseif period.seconds == 0 then
    return "No sale of it in your guilds and no listing of it sold or removed between scans, as far back as Guild Market has kept."
  end
  local text = "No sale of it in your guilds and no listing of it sold or removed between scans in " .. string.lower(period.label) .. "."
  if (shown.older or 0) > 0 then
    text = text .. " " .. Text.Count(shown.older) .. " older sale(s)" .. (shown.olderHis > 0 and (", "
      .. Text.Count(shown.olderHis) .. " of them yours,") or "") .. " show under a longer Period."
  end
  return text
end

Views.Declare({
  name = ItemSales.VIEW,
  columns = {
    { id = "icon", kind = "icon", header = "", width = 48,
      cell = function(row) return Has(row) and Questions.Icon(shown.item, Kind(row)) or nil end,
      about = "The item's picture." },
    { id = "name", kind = "name", header = "Item", cell = Name,
      about = "The item's name, in the colour of its quality, with its level for gear"
        .. (ShoppingList.Present() and "; a purple asterisk before it means it is on your Shopping List or one of its saved searches finds it" or "") .. "." },
    { id = "price", header = "Price", sorts = true, first = "up", cell = Price,
      about = "What it sold for, for one; the quantity sold in brackets where more than one; then after the slash the item's Fair Price at that level: what it usually sells for. For older sales kept as one sum a day, their average for one and the units sold that day." },
    { id = "against", header = "vs Fair", cell = Against,
      about = "How far that price for one was from the Fair Price: gold above it, dim below. Empty where the item has no Fair Price yet." },
    { id = "total", header = "Total", sorts = true, first = "down", cell = function(row) return Text.Gold(Value(row, "total")) end,
      about = "The whole gold of the sale." },
    { id = "duration", header = "Duration", sorts = true, first = "down", cell = function(row) return Duration(Stood(on, row)) end,
      about = "How long the listing stood before it sold: the shortest and longest it can have been, from the two scans it went between. Coloured as a listing's Age where that is sure: green sold within a day, orange stood a week or more, red two weeks or more." },
    { id = "sold", header = "Sold", sorts = true, first = "down", cell = Sold,
      about = "How long ago it sold: grey from a week. For a listing that vanished between two scans, the stretch of time it went in, such as 2h-15h. For older sales kept as one sum a day, that day, such as 9d-10d." },
    { id = "guild", kind = "words", header = "Guild", cell = Guild,
      about = "The guild it sold in, \"(yours)\" for your own sale; for a listing that vanished, the trader's guild and what became of it. In your own guilds the sales history says which: one that sold is its sale's row, one that did not reads removed." },
  },
  sort = { column = "sold", order = "down" },
  filters = { Relevance.Tick("Shows what sold or likely sold: a sale your guilds' history holds, a listing you bought, and a listing that vanished between two scans and more likely sold than not. Hides a vanished listing that more likely was taken down, one your guild's history shows did not sell, and one put up again. The count is the rows shown, of all in the Period."),
    { id = "period", kind = "choice", label = "Period", default = "30d", options = PERIODS,
      about = "How far back the rows go: the last 24 hours to the last 90 days, or everything kept." },
    Relevance.FILTERS.status, Relevance.FILTERS.busy, Relevance.FILTERS.seller },
  reset = { column = "sold", order = "down" },
  read = Read,
  reading = "Reading what Guild Market has kept.",
  empty = Empty,
  beside = Beside,
  words = Words,
  get = Get,
  left = Left,
})

Signal.On("item touched", function(item)
  local place = Shell.Place()
  if place and place.view == ItemSales.VIEW and place.given and place.given.item == item then
    Shell.Again()
  end
end)

-- A guild's days read came whole: what became of its listings that went may be known now.
Signal.On(HistoryHeld.WHOLE, function()
  local place = Shell.Place()
  if place and place.view == ItemSales.VIEW then
    Shell.Again()
  end
end)

GM.ItemSales = ItemSales
