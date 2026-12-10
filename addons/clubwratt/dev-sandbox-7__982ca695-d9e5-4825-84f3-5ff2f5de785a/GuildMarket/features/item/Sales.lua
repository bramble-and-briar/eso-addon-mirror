-- ItemSales: the view `itemSales`, an item's sales in his guilds and its listings that went between two reads.
-- Given `item`. Two readings (ItemReadings.Sales and .Goings) are taken whole, then their rows are put in the
-- order asked: a row is a sale's slot (above 0) or a going's slot negated (below 0) in its reading's holder.
--
-- Columns: the item's icon, Item (the name with its level's word, in its quality's colour), Price (for one,
-- "(quantity)" where more than one, then " / <Fair Price>" of the row's own level, as the Market's Price), vs Fair
-- (that price for one against the Fair Price, ItemWords.Against), Total (the whole gold), Sold (a sale: how long
-- ago; a day's sum: the day's span, "2d-3d"; a listing that went: the window it went in, "2h-15h"; one he bought:
-- how long ago; coloured by its nearer end as the Market's Seen), Guild (a sale: the guild, "<guild> (yours)" for
-- his own (ItemWords.Yours), a day's sum "<guild> (<span>, <n> sales)"; a listing that went: "<guild> (<word>)",
-- the word "you bought", "relisted" or "sold or removed"), Duration (how long its listing stood before it sold:
-- the shortest and the longest it can have, "17h-21h", once where both word the same, "5d"; a listing that went:
-- from its age as it was last seen to its age as it was found gone, its age known from the hours it had left; one
-- he bought, or a sale of his whose listing his journal holds: one figure; anything else "-"). Sorts: Sold
-- (newest first, the default), Price (cheapest first), Total (most first), Duration (the middle of its range,
-- longest first; a "-" last either way).
-- Filter: `period`, a choice: 24 Hours, 3 Days, 7 Days (first), 14 Days, 30 Days, 90 Days, All Kept.
-- The words beside a row: a sale's quantity, price, price for one, when, guild and "Your sale"; a listing that
-- went: where, how it went, its window, and the chance the rule gives it of having been a sale.
-- The rows are read again when the item's facts change while the page shows ("item touched").
--
--   get(row, name): what "sale" or "going", item, kind, link, name, trader, guild, guildName, stack, total,
--   each, level, quality.   ItemSales.VIEW  "itemSales"
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Signal = GM.Signal
local Items = GM.Items
local Traders = GM.Traders
local Figures = GM.Figures
local Readings = GM.Readings
local ItemReadings = GM.ItemReadings
local Views = GM.Views
local Shell = GM.Shell
local ItemWords = GM.ItemWords
local ItemAccount = GM.ItemAccount
local Colours = GM.Colours
local Questions = GM.Questions

local ItemSales = {}

ItemSales.VIEW = "itemSales"
local SALES, GOINGS = "itemSales: sales", "itemSales: goings"

local DAY = 86400
local PERIODS = {
  { id = "24h", label = "24 Hours", seconds = DAY }, { id = "3d", label = "3 Days", seconds = 3 * DAY },
  { id = "7d", label = "7 Days", seconds = 7 * DAY }, { id = "14d", label = "14 Days", seconds = 14 * DAY },
  { id = "30d", label = "30 Days", seconds = 30 * DAY }, { id = "90d", label = "90 Days", seconds = 90 * DAY },
  { id = "all", label = "All Kept", seconds = 0 },
}
local BOUGHT, UNDERCUT, RELISTED, BOTH = 1, 3, 4, 5
-- By column: the value a row is put in order by; "down" puts the greatest first.
local KEYS = { price = "each", total = "total", sold = "time", duration = "duration" }
local HOUR, RUN_H = 3600, 720         -- a listing runs 30 days from when it was put up

local S, G = nil, nil                 -- the two holders on show
local shown = { item = 0, now = 0 }
local level = {}                      -- by sale slot: its kind's level, read as the reading ended
local order = {}                      -- the rows in the order asked, made again at each reading

local function Period(id)
  for i = 1, #PERIODS do
    if PERIODS[i].id == id then
      return PERIODS[i]
    end
  end
  return PERIODS[3]
end

-- A going's how without the mark of a search.
local function How(row)
  local how = G.how[-row]
  return how > 5 and how - 4 or how, how > 5
end

local function Value(row, key)
  if row > 0 then
    return S[key][row]
  end
  return G[key][-row]
end

-- The shortest and the longest a row's listing can have stood before it sold or went, in seconds; nothing where
-- that is not known: a guild's sale names no listing, nor does a day's sum (`listed` 0).
local function Stood(row)
  if row > 0 then
    local listed = S.listed[row]
    if listed == 0 then
      return nil
    end
    return S.time[row] - listed, S.time[row] - listed
  end
  local longest = (RUN_H - G.left[-row]) * HOUR          -- its age as it was found gone, or bought
  if longest < 0 then
    return nil
  elseif How(row) == BOUGHT then
    return longest, longest
  end
  return math.max(0, longest - G.window[-row]), longest
end

local function Middle(row)
  local shortest, longest = Stood(row)
  return shortest and (shortest + longest) / 2
end

local function Key(row)
  if order.key == "duration" then
    return Middle(row)
  end
  return Value(row, order.key)
end

local function Before(a, b)
  local va, vb = Key(a), Key(b)
  if va ~= vb then
    if not va or not vb then
      return not vb                   -- a row of no duration goes last either way
    elseif order.down then
      return va > vb
    end
    return va < vb
  end
  return a < b
end

local function Hand(rows, ask)
  if S.pending or G.pending or not rows:Live() then
    return
  end
  local period = Period(ask.filters.period)
  local since = period.seconds > 0 and shown.now - period.seconds or nil
  local n = 0
  shown.older, shown.olderHis = 0, 0
  for position = 1, S.n do
    local slot = S.order[position]
    if not since or S.time[slot] >= since then
      n = n + 1
      order[n] = slot
    else
      shown.older, shown.olderHis = shown.older + 1, shown.olderHis + S.own[slot]
    end
  end
  for position = 1, G.n do
    local slot = G.order[position]
    if not since or G.time[slot] >= since then
      n = n + 1
      order[n] = -slot
    end
  end
  for i = #order, n + 1, -1 do
    order[i] = nil
  end
  Figures.Of(shown.item, shown.now)
  for slot = 1, S.slots do
    level[slot] = (Figures.Kind(S.kind[slot]))
  end
  order.key, order.down = KEYS[ask.sort] or "time", ask.order ~= "up"
  table.sort(order, Before)
  for i = 1, n do
    rows:Add(order[i])
  end
  rows:Final()
end

local function Read(ask, rows)
  local item = ask.given and ask.given.item
  if not item then
    rows:Final()
    return nil
  end
  shown.item, shown.now = item, Clock.Seconds()
  ItemAccount.Open(item)
  local function Changed()
    Hand(rows, ask)
  end
  S = ItemReadings.Sales(SALES, item, Changed)
  G = ItemReadings.Goings(GOINGS, item, Changed)
  return function()
    Readings.Cancel(SALES)
    Readings.Cancel(GOINGS)
  end
end

local function SaleGuild(row)
  local trader = Traders.Number(S.guild[row])
  return trader and ItemWords.Guild(trader) or ""
end

-- Whether a row is one of the two holders': what the cells naming the item ask first, since the table may hold
-- other rows as it asks.
local function Has(row)
  return S ~= nil and type(row) == "number" and (row > 0 and row <= S.slots or row < 0 and -row <= G.slots)
end

local function Kind(row)
  return row > 0 and S.kind[row] or G.kind[-row]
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
  return Colours.Quality(ItemWords.Name(shown.item, row > 0 and level[row] or G.level[-row]), Quality(Kind(row)))
end

-- The Fair Price of a row's own level and quality, from the item's figures as the reading saw them.
local function Fair(row)
  Figures.Of(shown.item, shown.now)
  return (Figures.Level(row > 0 and level[row] or G.level[-row], Quality(Kind(row))))
end

local function Price(row)
  local each, stack = Value(row, "each"), row > 0 and S.quantity[row] or G.stack[-row]
  return ItemWords.Price(each, stack, Fair(row))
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
  local at = G.time[-row]
  return Range(Text.Span, now - at, now - at + G.window[-row])
end

-- How long a listing stood before it sold, from the shortest and the longest it can have: "-" where either is
-- unknown.
local function Duration(shortest, longest)
  if not shortest or not longest then
    return "-"
  end
  return Range(Text.Long, shortest, longest)
end

-- When a row sold or went, in words, and how long ago its nearer end was.
local function When(row)
  local now = Clock.Seconds()
  if row > 0 then
    local ago = now - S.time[row]
    if S.count[row] > 1 then
      return Text.Span(ago - DAY) .. "-" .. Text.Span(ago), ago - DAY
    end
    return Text.Span(ago), ago
  end
  if How(row) == BOUGHT then
    return Text.Span(now - G.time[-row]), now - G.time[-row]
  end
  return Window(row), now - G.time[-row]
end

local function Sold(row)
  return Colours.Seen(When(row))
end

local function Guild(row)
  if row > 0 then
    if S.count[row] > 1 then
      return Text.Format("%s (%s, %s sales)", SaleGuild(row), (When(row)), Text.Count(S.count[row]))
    end
    return S.own[row] == 1 and ItemWords.Yours(SaleGuild(row)) or SaleGuild(row)
  end
  local how = How(row)
  local word = how == BOUGHT and "you bought" or (how == RELISTED or how == BOTH) and "relisted" or "sold or removed"
  return ItemWords.Guild(G.trader[-row]) .. " (" .. word .. ")"
end

local function SaleWords(row)
  local text = "Quantity: " .. Colours.Gold(Text.Count(S.quantity[row]))
    .. "\nPrice: " .. Colours.Gold(Text.Gold(S.total[row]))
    .. "\nFor one: " .. Colours.Gold(Text.Gold(S.each[row]))
    .. "\nSold: " .. Text.Ago(Clock.Seconds() - S.time[row])
    .. "\nGuild: " .. SaleGuild(row)
  if S.own[row] == 1 then
    return text .. "\nYour sale"
  end
  return text
end

local function GoingWords(row)
  local where = ItemWords.Guild(G.trader[-row])
  local how, search = How(row)
  if how == BOUGHT then
    return "You bought this listing at " .. where .. "."
  end
  local text = "A listing at " .. where .. " that " .. (search and "a search" or "the next scan")
    .. " no longer found: sold or taken down. The game does not say which."
    .. "\nIt went " .. Window(row) .. " ago (between the two looks)."
  if how == RELISTED or how == BOTH then
    text = text .. "\nIts seller has the item up in a new listing: likely taken down and priced anew."
  end
  if how == UNDERCUT or how == BOTH then
    text = text .. "\nA cheaper listing of the item stayed: a buyer takes the cheapest first."
  end
  return text .. "\nCounts toward the Fair Price by its chance of having sold: " .. Text.Percent(100 * G.chance[-row]) .. "."
end

local function Get(row, name)
  if not Has(row) then
    return nil
  end
  local sale = row > 0
  local kind = Kind(row)
  local trader = sale and Traders.Number(S.guild[row]) or (not sale and G.trader[-row]) or nil
  if name == "what" then return sale and "sale" or "going"
  elseif name == "item" then return shown.item
  elseif name == "kind" then return kind
  elseif name == "link" then return Items.Link(shown.item, kind)
  elseif name == "name" then return Items.Name(shown.item)
  elseif name == "trader" then return trader
  elseif name == "guild" then return sale and S.guild[row] or (Traders.Guild(trader))
  elseif name == "guildName" then return trader and ItemWords.Guild(trader) or nil
  elseif name == "stack" then return sale and S.quantity[row] or G.stack[-row]
  elseif name == "total" then return Value(row, "total")
  elseif name == "each" then return Value(row, "each")
  elseif name == "level" then return sale and level[row] or G.level[-row]
  elseif name == "quality" then return Quality(kind)
  end
  return nil
end

local function Empty(ask)
  local period = Period(ask.filters and ask.filters.period)
  if period.seconds == 0 then
    return "No sale of it in your guilds and no listing of it sold or removed between scans, as far back as the ledger keeps."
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
      cell = function(row, place) return Has(row) and Questions.Icon(shown.item, Kind(row), place.name) or nil end,
      about = "The item's picture." },
    { id = "name", kind = "name", header = "Item", cell = Name,
      about = "The item's name, in the colour of its quality, with its level for gear." },
    { id = "price", header = "Price", sorts = true, first = "up", cell = Price,
      about = "What it sold for, for one; the quantity in brackets where more than one; then after the slash the item's Fair Price at that level: what it usually sells for." },
    { id = "against", header = "vs Fair", cell = Against,
      about = "How far that price for one was from the Fair Price: gold above it, dim below. Empty where the item has no Fair Price yet." },
    { id = "total", header = "Total", sorts = true, first = "down", cell = function(row) return Text.Gold(Value(row, "total")) end,
      about = "The whole gold of the sale." },
    { id = "sold", header = "Sold", sorts = true, first = "down", cell = Sold,
      about = "How long ago it sold: green within half an hour, grey after a day. For a listing that vanished between two scans, the stretch of time it went in, such as 2h-15h." },
    { id = "duration", header = "Duration", sorts = true, first = "down", cell = function(row) return Duration(Stood(row)) end,
      about = "How long the listing stood before it sold: the shortest and longest it can have been, from the two scans it went between." },
    { id = "guild", kind = "words", header = "Guild", cell = Guild,
      about = "The guild it sold in, \"(yours)\" for your own sale; for a listing that vanished, the trader's guild and what became of it." },
  },
  sort = { column = "sold", order = "down" },
  filters = { { id = "period", kind = "choice", label = "Period", default = "7d", options = PERIODS } },
  read = Read,
  reading = "Reading the ledger.",
  empty = Empty,
  beside = function(row)
    if not Has(row) then return nil end
    return nil, Items.Name(shown.item), row > 0 and SaleWords(row) or GoingWords(row)
  end,
  get = Get,
})

Signal.On("item touched", function(item)
  local place = Shell.Place()
  if place and place.view == ItemSales.VIEW and place.given and place.given.item == item then
    Shell.Again()
  end
end)

GM.ItemSales = ItemSales
