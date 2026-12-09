-- ItemListings: the view `itemListings`, an item's standing listings at every trader. Given `item`. A row is a
-- slot of the reading's holder (ItemReadings.Listings), so the table holds numbers and a cell reads the holder's
-- columns as its row comes into sight.
--
-- Columns: Item (the name, the Buy List's star where the listing is on it), Age (since it was put up: its end
-- less the 30 days a listing runs), Price ("600 (100) / 1.2K"), Profit ("1.2K +12K"), % (gold for a deal), Seen
-- (since it was last seen standing: the reading's `seen`), Guild (whose trader it stands at). Sorts: Price
-- (cheapest first, the default), Age (oldest first), Profit and % (most first), Seen (newest first) and Guild (A
-- first) through the reading; Item by its words, in the rows in hand.
-- Empty: the no-scan text where no trader was read, else "None of the scans kept lists this item."
-- The tooltip beside a row is the game's own of the listing's kind, with the tooltip lines under it, then the
-- row's own words: "Price: <stack's>", "For one: <each> (<stack>)" for a stack, where its trader stands and its
-- guild, "Seller: <name>", "Scanned <ago>, <span> left", "Listed <ago>", "Guild avg: <each> (<n> sales)".
-- The rows are read again when the item's facts change while the page shows ("item touched").
--
--   get(row, name) answers rule 23's names for the listing: what "listing", item, kind, link, name, trader,
--   guild, guildName, stack, total, each, ends, seller, level, quality.
--   ItemListings.VIEW   "itemListings"
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Signal = GM.Signal
local Items = GM.Items
local Traders = GM.Traders
local Figures = GM.Figures
local Sellers = GM.Sellers
local BuyList = GM.BuyList
local Evidence = GM.Evidence
local Readings = GM.Readings
local ItemReadings = GM.ItemReadings
local Views = GM.Views
local Shell = GM.Shell
local ItemWords = GM.ItemWords
local ItemAccount = GM.ItemAccount

local ItemListings = {}

ItemListings.VIEW = "itemListings"

local NO_SCAN = "No trader scan is kept. At a guild trader, or in a guild store of your own at a banker, search "
  .. "with nothing set and press Scan Trader: the listings it reads are what this list shows."
local NONE = "None of the scans kept lists this item."
local STAR = "|cFFD24A*|r "
local LISTING_S = Evidence.LISTING_S

-- By column: the reading's sort, and whether the column's "down" is the reading's greatest first.
local SORTS = { price = { "each", true }, age = { "ends", false }, profit = { "margin", true }, percent = { "percent", true },
  seen = { "seen", true }, guild = { "guildOrder", true } }

local R = nil                   -- the holder of the reading on show
local shown = { item = 0 }      -- the item on show

local function Guild(row)
  local guildId = Traders.Guild(R.trader[row])
  return guildId
end

local function Seller(row)
  local trader, place = R.trader[row], R.seller[row]
  if place <= 0 or place > Sellers.Open(trader) then
    return nil
  end
  return Sellers.Name(Sellers.At(place))
end

local function Quality(row)
  local kinds = Items.Kinds(shown.item)
  if R.kind[row] > kinds then
    return nil
  end
  return (select(4, Items.Kind(R.kind[row])))
end

local function Name(row)
  local name = ItemWords.Name(shown.item, R.level[row])
  if BuyList.Find(shown.item, R.kind[row], Guild(row), R.stack[row], R.total[row]) then
    return STAR .. name
  end
  return name
end

local function Words(row, place, add)
  if not R or type(row) ~= "number" or row < 1 or row > R.slots then
    return
  end
  local now, trader, stack = Clock.Seconds(), R.trader[row], R.stack[row]
  add("Price: " .. Text.Gold(R.total[row]))
  if stack > 1 then
    add("For one: " .. Text.Gold(R.each[row]) .. " (" .. Text.Whole(stack) .. ")")
  end
  local where, seller = Traders.Place(trader), Seller(row)
  if where then
    add(where)
  end
  add(ItemWords.Guild(trader))
  if seller then
    add("Seller: " .. seller)
  end
  add("Scanned " .. Text.Ago(now - R.seen[row]) .. ", " .. Text.Span(R.ends[row] - now) .. " left")
  add("Listed " .. Text.Ago(now - R.ends[row] + LISTING_S))
  local F = Figures.Of(shown.item, now)
  if F.seen > 0 and F.seenEach > 0 then
    add("Guild avg: " .. Text.Gold(F.seenEach) .. " (" .. Text.Count(F.seen) .. (F.seen == 1 and " sale)" or " sales)"))
  end
end

local function Read(ask, rows)
  local item = ask.given and ask.given.item
  if not item then
    rows:Final()
    return nil
  end
  shown.item = item
  ItemAccount.Open(item)
  local by = SORTS[ask.sort] or SORTS.price
  local down = ask.order == "down"
  if not by[2] then
    down = not down
  end
  R = ItemReadings.Listings(ItemListings.VIEW, item, { sort = by[1], down = down }, function(holder, from, to)
    if holder.pending or not rows:Live() then
      return
    end
    for position = 1, holder.n do
      rows:Add(holder.order[position])
    end
    rows:Final()
  end)
  return function()
    Readings.Cancel(ItemListings.VIEW)
  end
end

local function Get(row, name)
  if not R or type(row) ~= "number" or row < 1 or row > R.slots then
    return nil
  end
  if name == "what" then return "listing"
  elseif name == "item" then return shown.item
  elseif name == "kind" then return R.kind[row]
  elseif name == "link" then return Items.Link(shown.item, R.kind[row])
  elseif name == "name" then return Items.Name(shown.item)
  elseif name == "trader" then return R.trader[row]
  elseif name == "guild" then return Guild(row)
  elseif name == "guildName" then return ItemWords.Guild(R.trader[row])
  elseif name == "stack" then return R.stack[row]
  elseif name == "total" then return R.total[row]
  elseif name == "each" then return R.each[row]
  elseif name == "ends" then return R.ends[row]
  elseif name == "seller" then return Seller(row)
  elseif name == "level" then return R.level[row]
  elseif name == "quality" then return Quality(row)
  end
  return nil
end

Views.Declare({
  name = ItemListings.VIEW,
  columns = {
    { id = "name", header = "Item", width = 280, align = "left", sorts = "text", first = "up", cell = Name,
      text = function(row) return ItemWords.Name(shown.item, R.level[row]) end },
    { id = "age", header = "Age", width = 83, sorts = true, first = "down",
      cell = function(row) return Text.Span(Clock.Seconds() - R.ends[row] + LISTING_S) end },
    { id = "price", header = "Price", width = 200, sorts = true, first = "up",
      cell = function(row) return ItemWords.Price(R.each[row], R.stack[row], R.price[row]) end },
    { id = "profit", header = "Profit", width = 138, sorts = true, first = "down",
      cell = function(row) return ItemWords.Profit(R.total[row], R.margin[row], R.price[row]) end },
    { id = "percent", header = "%", width = 78, sorts = true, first = "down",
      cell = function(row) return ItemWords.Percent(R.percent[row], R.deal[row], R.price[row]) end },
    { id = "seen", header = "Seen", width = 83, sorts = true, first = "down",
      cell = function(row) return ItemWords.Seen(R.seen[row], Clock.Seconds()) end },
    { id = "guild", header = "Guild", width = 204, align = "left", sorts = true, first = "up",
      cell = function(row) return ItemWords.Guild(R.trader[row]) end },
  },
  sort = { column = "price", order = "up" },
  read = Read,
  reading = "Reading the trader scans.",
  empty = function() return Traders.Count() == 0 and NO_SCAN or NONE end,
  beside = function(row) return Get(row, "link") end,
  words = Words,
  get = Get,
})

-- The item on show changed under the page: its rows are read again.
Signal.On("item touched", function(item)
  local place = Shell.Place()
  if place and place.view == ItemListings.VIEW and place.given and place.given.item == item then
    Shell.Again()
  end
end)

GM.ItemListings = ItemListings
