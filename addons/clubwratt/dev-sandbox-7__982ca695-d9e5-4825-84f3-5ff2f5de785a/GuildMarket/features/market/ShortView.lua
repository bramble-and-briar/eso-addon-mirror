-- ShortView: the page of the Short List, the view "shortList" at the place of that name: what the trader open has of each
-- thing on it, ready to buy, as the live searches of this visit found it (capture/ShortFound; features/shortlist sends
-- them). A page of its own over the Market and no tick in its filter row: that row holds eight filters, its last box
-- beginning 28 px after the seventh by its own sum (ui/Filters.lua), and a ninth does not fit it. It opens by itself as
-- the Short List is searched, and by Open Short List in any row's Actions; Back is the place it was opened over.
--
-- Its rows, in the Short List's order:
--   at a trader where something was searched at this visit, for each thing its own line (a span row: its name and what came of
--   it: waiting, being searched, how many are here, not here, or why it could not be searched), and under it its listings here, the
--   cheapest for one first, each a Market row of that one listing: its cells are the Market's words (MarketWords,
--   Cells), its tooltip the listing's, and Buy buys it as on any page (`what` "listing")
--   anywhere else, an item's best listing known at any trader, as the Shopping List's rows show it (ShoppingRows.Of,
--   `what` "item"); a saved search, and an item no trader was seen to hold, by its line alone
-- Over the rows two lines (Views: status): what is searched now, or what came of it, or what a press would do; and that
-- the Short List can be searched by itself, by the setting's name, or that it is.
--
-- A row is a listing's number in ShortFound; an item's number with a minus sign; a line, the thing's key. The figures of
-- a listing's row are worked out as it is drawn, for the item at once, or for one too heavy behind its row (MarketHeavy).
-- It is read again at each page taken, each change of the Short List and each purchase (ShortFound.CHANGED); where its rows
-- are items' best listings known, as an item of it is touched and as a read of a trader ends.
local GM = GuildMarket
local Cells = GM.Cells
local Clock = GM.Clock
local Colours = GM.Colours
local Evidence = GM.Evidence
local Text = GM.Text
local Signal = GM.Signal
local Settings = GM.Settings
local TradingHouse = GM.TradingHouse
local TradeSearch = GM.TradeSearch
local ShoppingList = GM.ShoppingList
local ShortFound = GM.ShortFound
local Items = GM.Items
local Traders = GM.Traders
local Stands = GM.Stands
local BuyList = GM.BuyList
local Sellers = GM.Sellers
local Figures = GM.Figures
local Readings = GM.Readings
local Questions = GM.Questions
local Still = GM.Still
local Views = GM.Views
local Shell = GM.Shell
local Where = GM.Where
local Tree = GM.MarketTree
local Words = GM.MarketWords
local Heavy = GM.MarketHeavy
local Shopping = GM.ShoppingRows

local ShortView = {}

local VIEW = "shortList"
local ICON = "EsoUI/Art/Miscellaneous/Gamepad/gp_icon_search_64.dds"   -- the game's own search mark
local ABOUT = "Searched by itself at a guild trader, before the Buy List and the scan. A row's Actions take it off the Short List."

local lines = {}                -- by key: the thing its line stands for
local live = false              -- the rows are the trader's, as it was searched
local R = {}                    -- a listing's record, by the Market's column names, each at slot 1
local BLANK = { "kind", "level", "quality", "each", "stack", "total", "trader", "ends", "price", "conf", "margin", "percent",
  "deal", "tier", "count", "put", "seenAt" }
for i = 1, #BLANK do
  R[BLANK[i]] = { 0 }
end
local MADE = { "level", "quality", "price", "conf", "tier", "count", "margin", "percent", "deal" }
local made = {}                 -- by row: what the last making of a heavy item left for it

-- ---------------------------------------------------------------- a listing's figures

-- What its item, just made, says of the listing: the Fair Price of its own level, and its margin where the facts hold it.
local function Fill(out, F, kind, stack, total, trader)
  out.level, out.quality = Figures.Kind(kind)
  local _
  out.price, out.conf, _, out.tier = Figures.Level(out.level, out.quality)
  out.count, out.margin, out.percent, out.deal = F.count, 0, 0, 0
  local i = trader and Figures.Find(kind, trader, stack, total)
  if i then
    out.margin, out.percent, out.deal = select(8, Figures.Listing(i))
  end
end

local function Keep(row, F)
  local item, kind, stack, total = ShortFound.Listing(row)
  if item == F.item then
    made[row] = made[row] or {}
    Fill(made[row], F, kind, stack, total, Traders.Number(TradingHouse.Open() or 0))
    Heavy.Keep(made[row], item, F.now)
  end
end

local scratch = {}

local function Listing(row, now)
  local item, kind, stack, total, ends, seller, _, _, at = ShortFound.Listing(row)
  if not item then
    return nil
  end
  local trader = Traders.Number(TradingHouse.Open() or 0)
  local of = scratch
  if Readings.Long(item) then
    of = made[row]
    if not of or not Heavy.Fresh(of, item, now) then
      Heavy.Ask(item, row, Keep)
    end
  else
    Fill(scratch, Figures.Of(item, now), kind, stack, total, trader)
  end
  for i = 1, #MADE do
    R[MADE[i]][1] = of and of[MADE[i]] or 0
  end
  R.kind[1], R.stack[1], R.total[1], R.each[1] = kind, stack, total, total / stack
  R.trader[1], R.ends[1], R.put[1], R.seenAt[1] = trader or 0, ends, ends - Evidence.LISTING_S, at
  R.now, R.sellerName = now, seller
  return R, item
end

-- The record and the item of a row, its figures at slot 1; nothing for a line, or a listing that has left.
local function Of(row)
  if type(row) ~= "number" then
    return nil
  elseif row < 0 then
    return Shopping.Of(-row, Clock.Seconds()), -row
  end
  return Listing(row, Clock.Seconds())
end

-- ---------------------------------------------------------------- the lines

local STATES = {}

function STATES.due()
  return "not searched yet"
end

function STATES.now(thing)
  return thing.pages > 0 and "searching now, page " .. Text.Whole(thing.pages + 1) or "searching now"
end

function STATES.missed(thing)
  return "not searched: " .. tostring(thing.why)
end

function STATES.done(thing)
  if thing.here == 0 and thing.more then
    return "none among the " .. Text.Whole(thing.read) .. " cheapest found; the trader has more"
  elseif thing.here == 0 then
    return "not for sale here" .. (thing.others > 0 and " (" .. Text.Count(thing.others) .. " of another quality or trait)" or "")
  end
  return Text.Count(thing.here) .. " for sale here" .. (thing.more and ", the cheapest; the trader has more" or "")
end

local function Line(thing)
  local state = live and STATES[thing.state](thing) or thing.search and "a saved search" or "not seen at a trader yet"
  return ShortFound.Name(thing) .. ": " .. Colours.Dim(state)
end

local function Count(n, one, many)
  return Text.Whole(n) .. " " .. (n == 1 and one or many)
end

-- What came of the searches so far, in a sentence.
local function Came(things, n, due)
  local found, missed = 0, 0
  for i = 1, n do
    found = found + (things[i].here > 0 and 1 or 0)
    missed = missed + (things[i].state == ShortFound.MISSED and 1 or 0)
  end
  return Text.Whole(n - due - missed) .. " of " .. Text.Whole(n) .. " searched: " .. Text.Whole(found) .. " for sale here."
    .. (missed > 0 and " " .. Text.Whole(missed) .. " could not be searched." or "")
    .. (due > 0 and " " .. Text.Whole(due) .. " still to search." or "")
end

-- (Each is one line, 930 px of the 22 pt font: some 93 letters at 10 px a letter, ui/Filters.lua; the rest would be cut.)
local function Status(place)
  local things, n = ShortFound.Things()
  local setting = ShoppingList.SEARCH_SETTING
  local second = Settings.Get("shortListOnArrival") == true
    and setting .. " is on: each trader you talk to is searched."
    or "Turn on " .. setting .. " in settings to search it by itself."
  if n == 0 then
    return "Nothing on the Short List.", second
  end
  for i = 1, n do
    if things[i].state == ShortFound.NOW then
      return "Searching for " .. ShortFound.Name(things[i]) .. ". Back stops it and keeps what was found.", second
    end
  end
  if ShortFound.Live() then
    return Came(things, n, ShortFound.Due()), second
  elseif place.host and TradingHouse.Open() then
    return Count(n, "thing", "things") .. " on it. Search Short List looks for " .. (n == 1 and "it" or "them") .. " at this trader now.", second
  end
  return "The best listing your scans know of each. At a guild trader they are searched live.", second
end

-- ---------------------------------------------------------------- the rows

local function Read(_, rows)
  local things, n = ShortFound.Things()
  live = ShortFound.Live()
  for key in pairs(lines) do
    lines[key] = nil
  end
  Heavy.Begin(rows)
  local function Add(row)
    rows:Add(row)
    rows:Changed(row)
  end
  for i = 1, n do
    local thing = things[i]
    local item = not live and thing.link and Items.Find(thing.link) or nil
    if item and not lines[-item] then
      lines[-item] = thing
      Add(-item)
    else
      lines[thing.key] = thing
      Add(thing.key)
      if live then
        ShortFound.Each(thing, Add)
      end
    end
  end
  rows:Final()
  return Heavy.Till(function() end)
end

Signal.On(ShortFound.CHANGED, function()
  for row in pairs(made) do
    if not ShortFound.Listing(row) then
      made[row] = nil
    end
  end
  local place = Shell.Place()
  if place and place.view == VIEW then
    Shell.Again()
  end
end)

-- Away from a searched trader a row is its item's best listing known, read again as the facts of that item move.
local function Known(item)
  local place = Shell.Place()
  if place and place.view == VIEW and not live and (item == nil or lines[-item]) then
    Shell.Again()
  end
end
Signal.On("item touched", function(item) Known(item) end)
Signal.On("read ended", function() Known(nil) end)

-- A saved search whose categories no one category of the trader's stands for is run as one of the whole store
-- (MarketSearch.Saved): of what it finds, what the categories he chose hold.
local filed, cats = {}, {}
ShortFound.Takes(function(search, link)
  if not search[Tree.KEY] or not Tree.Filed(search[Tree.KEY], filed, cats) then
    return true
  end
  return filed[TradeSearch.Filed(link)] == true
end)

-- ---------------------------------------------------------------- the cells

local function Cell(word, blank)
  return function(row)
    local r, item = Of(row)
    if not r then
      return blank
    end
    return word(r, item, row)
  end
end

local function Name(r, item, row)
  local _, subtype, level, quality = nil, 0, 0, 0
  if r.kind[1] >= 1 and r.kind[1] <= Items.Kinds(item) then
    _, subtype, level, quality = Items.Kind(r.kind[1])
  end
  local gear = Items.Sort(item) == Items.GEAR and Cells.Level(GM.Answers.Rank(subtype * 51 + level)) or ""
  local starred
  if row < 0 then
    starred = BuyList.OfItem(item, 1) ~= nil
  else
    starred = BuyList.Marked(item, r.kind[1], TradingHouse.Open(), r.stack[1], r.total[1], r.ends[1],
      Sellers.Find(r.sellerName) or 0, 1) ~= nil
  end
  return Words.Name(Items.Name(item), gear, quality, starred, ShoppingList.Marked(item), ShoppingList.HoldsShort(item))
end

local function Column(id, word)
  return { id = id, header = Words.HEADERS[id], cell = Cell(word, ""), about = Words.ABOUT[id],
    kind = id == "conf" and "symbol" or "figure" }
end

local NAMES = {
  what = function(_, _, row) return row < 0 and "item" or "listing" end,
  item = function(_, item) return item end,
  name = function(_, item) return Items.Name(item) end,
  link = function(r, item) return Items.Link(item, r.kind[1]) end,
  guild = function(r) return r.trader[1] > 0 and (Traders.Guild(r.trader[1])) or nil end,
  guildName = function(r) return r.trader[1] > 0 and (select(2, Traders.Guild(r.trader[1]))) or nil end,
  seller = function(r, _, row)
    if row > 0 then
      return r.sellerName
    end
    local seller = r.trader[1] > 0 and Sellers.Of(r.trader[1], r.seller[1]) or 0
    return seller > 0 and Sellers.Name(seller) or nil
  end,
  alike = function() return 1 end,
  cheapest = function(_, _, row) return row > 0 end,
}
for _, name in ipairs({ "kind", "trader", "stack", "total", "each", "ends", "level", "quality" }) do
  NAMES[name] = function(r) return r[name][1] end
end

-- What a line answers: its thing, and where it is an item that is known, the item.
local function LineGet(thing, name)
  if name == "what" then
    return "thing"
  elseif name == "short" then
    return thing.key
  elseif name == "shortSearch" then
    return thing.searchId
  elseif name == "name" then
    return ShortFound.Name(thing)
  elseif name == "link" then
    return thing.link
  elseif (name == "item" or name == "kind") and thing.link then
    return select(name == "item" and 1 or 2, Items.Find(thing.link))
  end
  return nil
end

local function Get(row, name)
  if type(row) ~= "number" then
    return lines[row] and LineGet(lines[row], name) or nil
  end
  local r, item = Of(row)
  return r and NAMES[name] and NAMES[name](r, item, row) or nil
end

local function Beside(row)
  local thing = lines[row]
  if type(row) ~= "number" then
    if thing and thing.link then
      return thing.link
    end
    return nil, "Short List", (thing and ShortFound.Name(thing) .. "\n\n" or "") .. ABOUT
  end
  return Get(row, "link"), Get(row, "stack")
end

local function BesideWords(row, _, add)
  local guildId = type(row) == "number" and Get(row, "guild")
  if guildId then
    Where.Add(add, Get(row, "guildName"), Stands.Place(guildId, Clock.Seconds()))
  end
end

Views.Declare({
  name = VIEW,
  columns = {
    { id = "icon", kind = "icon", header = "", width = 48, about = Words.ABOUT.icon,
      cell = Cell(function(r, item) return Questions.Icon(item, r.kind[1]) end, nil) },
    { id = "name", kind = "name", header = Words.HEADERS.name, cell = Cell(Name, ""), about = Words.ABOUT.nameShopping },
    Column("conf", function(r) return Words.Conf(r.price[1], r.conf[1]) end),
    Column("count", function(r) return Words.Count(r.count[1]) end),
    Column("age", function(r) return Cells.Age(r.put[1], r.now) end),
    Column("price", function(r) return Cells.Price(r.each[1], r.stack[1], r.price[1]) end),
    Column("profit", function(r) return Cells.Profit(r.total[1], r.margin[1], r.price[1]) end),
    Column("percent", function(r) return Cells.Percent(r.percent[1], r.deal[1], r.total[1] > 0 and r.price[1] or 0) end),
    Column("sells", function(r) return Cells.Sells(r.tier[1]) end),
    Column("seen", function(r) return Cells.Seen(r.seenAt[1], r.now, Still.There(r.put[1], r.seenAt[1], r.now)) end),
  },
  read = Read,
  status = Status,
  empty = "Nothing on the Short List yet. Add to Short List, in a row's Actions, puts its item here.",
  span = function(row)
    local thing = type(row) ~= "number" and lines[row]
    return thing and Line(thing), thing and (thing.search and ICON or Questions.Icon(Items.Find(thing.link))) or nil
  end,
  group = function(row)
    local thing = lines[row] or type(row) == "number" and select(8, ShortFound.Listing(row))
    return thing and thing.key or nil
  end,
  beside = Beside,
  words = BesideWords,
  get = Get,
})

-- The setting turned while the page stands says so at once.
Signal.On(Settings.CHANGED, function(name)
  local place = Shell.Place()
  if name == "shortListOnArrival" and place and place.view == VIEW then
    Shell.Again()
  end
end)

GM.ShortView = ShortView
