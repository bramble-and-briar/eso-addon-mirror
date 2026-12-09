-- ItemSales: the view `itemSales`, an item's sales in his guilds and its listings that went between two reads.
-- Given `item`. Two readings (ItemReadings.Sales and .Goings) are taken whole, then their rows are put in the
-- order asked: a row is a sale's slot (above 0) or a going's slot negated (below 0) in its reading's holder.
--
-- Columns: Item (the name with its level's word), Price (for one, "(quantity)" where more than one), Total (the
-- whole gold), Sold (a sale: how long ago; a day's sum: the day's span, "2d-3d"; a listing that went: the window it
-- went in, "2h-15h"; one he bought: how long ago), Guild (a sale: the guild, " (yours)" for his own, a day's sum
-- "<guild> (<span>, <n> sales)"; a listing that went: "<guild> (<word>)", the word "you bought", "relisted" or "sold
-- or removed"). Sorts: Sold (newest first, the default), Price (cheapest first), Total (most first).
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
local KEYS = { price = "each", total = "total", sold = "time" }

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

local function Before(a, b)
  local va, vb = Value(a, order.key), Value(b, order.key)
  if va ~= vb then
    if order.down then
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
  for position = 1, S.n do
    local slot = S.order[position]
    if not since or S.time[slot] >= since then
      n = n + 1
      order[n] = slot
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

local function Name(row)
  return ItemWords.Name(shown.item, row > 0 and level[row] or G.level[-row])
end

local function Price(row)
  local each, stack = Value(row, "each"), row > 0 and S.quantity[row] or G.stack[-row]
  return ItemWords.Price(each, stack, 0)
end

local function Window(row)
  local now = Clock.Seconds()
  local at = G.time[-row]
  return Text.Span(now - at) .. "-" .. Text.Span(now - at + G.window[-row])
end

local function Sold(row)
  local now = Clock.Seconds()
  if row > 0 then
    if S.count[row] > 1 then
      return Text.Span(now - S.time[row] - DAY) .. "-" .. Text.Span(now - S.time[row])
    end
    return Text.Span(now - S.time[row])
  end
  if How(row) == BOUGHT then
    return Text.Span(now - G.time[-row])
  end
  return Window(row)
end

local function Guild(row)
  if row > 0 then
    if S.count[row] > 1 then
      return Text.Format("%s (%s, %s sales)", SaleGuild(row), Sold(row), Text.Count(S.count[row]))
    end
    return SaleGuild(row) .. (S.own[row] == 1 and " (yours)" or "")
  end
  local how = How(row)
  local word = how == BOUGHT and "you bought" or (how == RELISTED or how == BOTH) and "relisted" or "sold or removed"
  return ItemWords.Guild(G.trader[-row]) .. " (" .. word .. ")"
end

local GOLD, OFF = ItemWords.GOLD, ItemWords.OFF

local function SaleWords(row)
  local text = "Quantity: " .. GOLD .. Text.Count(S.quantity[row]) .. OFF
    .. "\nPrice: " .. GOLD .. Text.Gold(S.total[row]) .. OFF
    .. "\nFor one: " .. GOLD .. Text.Gold(S.each[row]) .. OFF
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

local function Has(row)
  return S ~= nil and type(row) == "number" and (row > 0 and row <= S.slots or row < 0 and -row <= G.slots)
end

local function Get(row, name)
  if not Has(row) then
    return nil
  end
  local sale = row > 0
  local kind = sale and S.kind[row] or G.kind[-row]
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
  elseif name == "quality" then
    if kind > Items.Kinds(shown.item) then return nil end
    return (select(4, Items.Kind(kind)))
  end
  return nil
end

local function Empty(ask)
  local period = Period(ask.filters and ask.filters.period)
  if period.seconds == 0 then
    return "No sale of it in your guilds and no listing of it sold or removed between scans, as far back as the ledger keeps."
  end
  return "No sale of it in your guilds and no listing of it sold or removed between scans in " .. string.lower(period.label) .. "."
end

Views.Declare({
  name = ItemSales.VIEW,
  columns = {
    { id = "name", header = "Item", width = 552, align = "left", cell = Name },
    { id = "price", header = "Price", width = 122, sorts = true, first = "up", cell = Price },
    { id = "total", header = "Total", width = 67, sorts = true, first = "down", cell = function(row) return Text.Gold(Value(row, "total")) end },
    { id = "sold", header = "Sold", width = 123, sorts = true, first = "down", cell = Sold },
    { id = "guild", header = "Guild", width = 230, align = "left", cell = Guild },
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
