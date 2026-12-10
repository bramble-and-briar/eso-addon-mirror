-- TraderListings: a trader's Listings (the specification's section 2), the press on a row of the Scans. A row is
-- one standing listing at the trader given (ask.given.trader): a slot of the engine's reading of that trader
-- (ItemReadings.Trader), good until the next ask. Its cells are worded as the Market words an item's row, for this
-- one listing, from the reading's columns and Figures.Of's record of its item; its icon and every colour as every
-- page's item row has them (Questions.Icon, Colours).
--
--   view "traderListings"   columns icon, name, age, price, profit, percent, sells; first sorted by Price, cheapest
--                           first; the filter `words` (the item's name holds every word typed)
--   get(row, name)          every name of a listing row: what ("listing"), item, kind, link, name, trader, guild,
--                           guildName, stack, total, each, ends, seller, level, quality
--   the tooltip beside a row  the game's own of the listing's kind, with the tooltip lines under it, then where the
--                           listing can be bought (Where): the trader's guild's place this week and its name
local GM = GuildMarket
local Text = GM.Text
local Colours = GM.Colours
local Clock = GM.Clock
local Items = GM.Items
local Names = GM.Names
local Traders = GM.Traders
local Stands = GM.Stands
local Sellers = GM.Sellers
local BuyList = GM.BuyList
local Evidence = GM.Evidence
local Figures = GM.Figures
local ItemReadings = GM.ItemReadings
local Readings = GM.Readings
local Questions = GM.Questions
local Views = GM.Views
local Where = GM.Where

local TraderListings = {}

local CALLER = "traderListings"
-- The Sells tiers' words (engine/rule/Pace: 6 under an hour ... 1 beyond two weeks, 0 none); a deal's colour
-- from DAY_TIER up.
local TIERS = { [6] = "minutes", [5] = "hours", [4] = "day", [3] = "week", [2] = "2 wk", [1] = "month" }
local DAY_TIER = 4
-- The reading's sort for each column that sorts, and whether the column's "down" is the reading's down.
local SORTS = { price = "each", profit = "margin", percent = "percent", age = "ends" }
local SAME_WAY = { price = true, profit = true, percent = true, age = false }

local held = { R = nil, trader = 0, spec = {}, matched = {}, names = {} }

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
  local name = Colours.Quality(Items.Name(item), Quality(item, kind))
  return BuyList.Find(item, kind, guildId, Of(slot, "stack"), Of(slot, "total")) and Colours.Starred(name) or name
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
  return cost .. " " .. Colours.Signed(Text.SignedGold(Of(slot, "margin")))
end

function CELLS.percent(slot)
  if Of(slot, "price") <= 0 then
    return ""
  end
  return Colours.Deal(Text.Percent(Of(slot, "percent")), Of(slot, "deal") == 1)
end

function CELLS.sells(slot)
  Figures.Of(Of(slot, "item"), Clock.Seconds())
  local level, quality = Figures.Kind(Of(slot, "kind"))
  local tier = select(4, Figures.Level(level, quality))
  return Colours.Deal(TIERS[tier] or "", tier >= DAY_TIER)
end

function CELLS.icon(slot, place)
  return Questions.Icon(Of(slot, "item"), Of(slot, "kind"), place.name)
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

-- Under the tooltip beside a row: where the listing can be bought, by the trader's guild.
local function BesideWords(slot, place, add)
  local guildId, guildName = Traders.Guild(held.trader)
  Where.Add(add, "trader listings", guildName, Stands.Place(guildId, Clock.Seconds()))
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
    { id = "icon", kind = "icon", header = "", width = 48, cell = Cell("icon"),
      about = "The item's picture." },
    { id = "name", kind = "name", header = "Item", cell = Cell("name"),
      about = "The item's name, in the colour of its quality; a star before it means this listing is on your Buy List." },
    { id = "age", header = "Age", sorts = true, first = "down", cell = Cell("age"),
      about = "How long this listing has been up." },
    { id = "price", header = "Price", sorts = true, first = "up", cell = Cell("price"),
      about = "The price for one, the stack in brackets, then after the slash the item's Fair Price: what it usually sells for, worked out from sales and listings." },
    { id = "profit", header = "Profit", sorts = true, first = "down", cell = Cell("profit"),
      about = "What the whole stack costs, then what you would make selling it again at the Fair Price after the trader's fee: gold for a gain, dim for a loss." },
    { id = "percent", header = "%", sorts = true, first = "down", cell = Cell("percent"),
      about = "That profit as a share of what you pay. Gold when the listing is a deal." },
    { id = "sells", header = "Sells", cell = Cell("sells"),
      about = "About how long the item takes to sell: minutes, hours, a day, a week, two weeks or a month. Gold when it sells within a day." },
  },
  sort = { column = "price", order = "up" },
  filters = { { id = "words", kind = "words", label = "Search" } },
  read = Read,
  empty = Empty,
  beside = function(slot) return Items.Link(Of(slot, "item"), Of(slot, "kind")) end,
  words = BesideWords,
  get = function(slot, name)
    local get = NAMES[name]
    return get and held.R and get(slot) or nil
  end,
})

GM.TraderListings = TraderListings
