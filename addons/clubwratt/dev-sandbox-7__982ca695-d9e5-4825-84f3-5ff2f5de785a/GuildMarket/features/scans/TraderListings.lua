-- TraderListings: a trader's Listings (the specification's section 2), the press on a row of the Scans. A row is
-- one standing listing at the trader given (ask.given.trader): a slot of the engine's reading of that trader
-- (ItemReadings.Trader), good until the next ask. Its cells are worded as the Market words an item's row, for this
-- one listing, from the reading's columns and Figures.Of's record of its item.
--
--   view "traderListings"   columns name, age, price, profit, percent, sells; first sorted by Price, cheapest
--                           first; the filter `words` (the item's name holds every word typed)
--   get(row, name)          every name of a listing row: what ("listing"), item, kind, link, name, trader, guild,
--                           guildName, stack, total, each, ends, seller, level, quality
local GM = GuildMarket
local Text = GM.Text
local Clock = GM.Clock
local Items = GM.Items
local Names = GM.Names
local Traders = GM.Traders
local Sellers = GM.Sellers
local BuyList = GM.BuyList
local Evidence = GM.Evidence
local Figures = GM.Figures
local ItemReadings = GM.ItemReadings
local Readings = GM.Readings
local Views = GM.Views

local TraderListings = {}

local CALLER = "traderListings"
local GOLD, DIM, STAR = "FFD640", "999999", "|cFFD24A*|r "
-- The colours of the game's item qualities, normal to mythic: a name in its quality's colour.
local QUALITY = { [2] = "2DC50E", [3] = "3A92FF", [4] = "A02EF7", [5] = "EECA2A", [6] = "FF8000" }
-- The Sells tiers' words (engine/rule/Pace: 6 under an hour ... 1 beyond two weeks, 0 none); a deal's colour
-- from DAY_TIER up.
local TIERS = { [6] = "minutes", [5] = "hours", [4] = "day", [3] = "week", [2] = "2 wk", [1] = "month" }
local DAY_TIER = 4
-- The reading's sort for each column that sorts, and whether the column's "down" is the reading's down.
local SORTS = { price = "each", profit = "margin", percent = "percent", age = "ends" }
local SAME_WAY = { price = true, profit = true, percent = true, age = false }

local held = { R = nil, trader = 0, spec = {}, matched = {}, names = {} }

local function Paint(color, text)
  return color and ("|c" .. color .. text .. "|r") or text
end

local function Quality(item, kind)
  Items.Kinds(item)
  return (select(4, Items.Kind(kind)))
end

local function Of(slot, name)
  return held.R[name][slot]
end

local CELLS = {}

function CELLS.name(slot)
  local item, kind = Of(slot, "item"), Of(slot, "kind")
  local guildId = Traders.Guild(held.trader)
  local starred = BuyList.Find(item, kind, guildId, Of(slot, "stack"), Of(slot, "total")) and STAR or ""
  return starred .. Paint(QUALITY[Quality(item, kind)], Items.Name(item))
end

function CELLS.age(slot)
  local ends = Of(slot, "ends")
  if not ends or ends <= 0 then
    return ""
  end
  return Text.Span(Clock.Seconds() - (ends - Evidence.LISTING_S))
end

function CELLS.price(slot)
  local stack, price = Of(slot, "stack"), Of(slot, "price")
  return Text.Gold(Of(slot, "each")) .. (stack > 1 and (" (" .. Text.Count(stack) .. ")") or "")
    .. (price > 0 and (" / " .. Text.Gold(price)) or "")
end

function CELLS.profit(slot)
  local cost = Text.Gold(Of(slot, "total"))
  if Of(slot, "price") <= 0 then
    return cost
  end
  local margin = Of(slot, "margin")
  local signed = Text.SignedGold(margin)
  return cost .. " " .. (margin > 0 and Paint(GOLD, signed) or margin < 0 and Paint(DIM, signed) or signed)
end

function CELLS.percent(slot)
  if Of(slot, "price") <= 0 then
    return ""
  end
  return Paint(Of(slot, "deal") == 1 and GOLD or nil, Text.Percent(Of(slot, "percent")))
end

function CELLS.sells(slot)
  Figures.Of(Of(slot, "item"), Clock.Seconds())
  local level, quality = Figures.Kind(Of(slot, "kind"))
  local tier = select(4, Figures.Level(level, quality))
  local word = TIERS[tier] or ""
  return Paint(tier >= DAY_TIER and GOLD or nil, word)
end

local function Cell(id)
  return CELLS[id]
end

-- Fills `held.matched` with the items whose names hold every word; false where no word was typed.
local function Matching(words)
  local matched = held.matched
  for k in pairs(matched) do
    matched[k] = nil
  end
  if not words or words == "" then
    return false
  end
  local names = held.names
  for i = 1, Names.Match(words, names) do
    matched[names[i]] = true
  end
  return matched
end

local function Read(ask, rows)
  local trader = ask.given and ask.given.trader
  if not trader then
    rows:Final()
    return nil
  end
  held.trader = trader
  local spec = held.spec
  spec.sort = SORTS[ask.sort] or "each"
  local down = ask.order == "down"
  if SAME_WAY[ask.sort] == false then
    down = not down
  end
  spec.down = down
  local matched = Matching(ask.words)
  held.R = ItemReadings.Trader(CALLER, trader, spec, function(R)
    if R.pending or not rows:Live() then
      return
    end
    for p = 1, R.n do
      local slot = R.order[p]
      if not matched or matched[R.item[slot]] then
        rows:Add(slot)
      end
    end
    rows:Final()
  end)
  return function()
    Readings.Cancel(CALLER)
  end
end

local function Empty(ask)
  local trader = ask.given and ask.given.trader
  if not trader or Traders.Info(trader) <= 0 and Traders.Items(trader, held.names) == 0 then
    return "Never scanned whole: no scan of this trader is kept."
  end
  return "No listing matches."
end

local function Seller(slot)
  Sellers.Open(held.trader)
  local seller = Sellers.At(Of(slot, "seller"))
  return seller and Sellers.Name(seller) or nil
end

local NAMES = {
  what = function() return "listing" end,
  item = function(slot) return Of(slot, "item") end,
  kind = function(slot) return Of(slot, "kind") end,
  link = function(slot) return Items.Link(Of(slot, "item"), Of(slot, "kind")) end,
  name = function(slot) return Items.Name(Of(slot, "item")) end,
  trader = function() return held.trader end,
  guild = function() return (Traders.Guild(held.trader)) end,
  guildName = function() return (select(2, Traders.Guild(held.trader))) end,
  stack = function(slot) return Of(slot, "stack") end,
  total = function(slot) return Of(slot, "total") end,
  each = function(slot) return Of(slot, "each") end,
  ends = function(slot) return Of(slot, "ends") end,
  seller = Seller,
  level = function(slot) return Of(slot, "level") end,
  quality = function(slot) return Quality(Of(slot, "item"), Of(slot, "kind")) end,
}

Views.Declare({
  name = "traderListings",
  columns = {
    { id = "name", header = "Item", width = 501, align = "left", cell = Cell("name") },
    { id = "age", header = "Age", width = 83, sorts = true, first = "down", cell = Cell("age") },
    { id = "price", header = "Price", width = 200, sorts = true, first = "up", cell = Cell("price") },
    { id = "profit", header = "Profit", width = 138, sorts = true, first = "down", cell = Cell("profit") },
    { id = "percent", header = "%", width = 78, sorts = true, first = "down", cell = Cell("percent") },
    { id = "sells", header = "Sells", width = 80, cell = Cell("sells") },
  },
  sort = { column = "price", order = "up" },
  filters = { { id = "words", kind = "words", label = "Search" } },
  read = Read,
  empty = Empty,
  beside = function(slot) return Items.Link(Of(slot, "item"), Of(slot, "kind")) end,
  get = function(slot, name)
    local get = NAMES[name]
    return get and held.R and get(slot) or nil
  end,
})

GM.TraderListings = TraderListings
