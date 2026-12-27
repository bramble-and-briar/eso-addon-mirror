-- GuildListings: a guild's Listings, Square held on a row of the Scans or of a district's Stalls, and the left page
-- of the guild's overlay (Nav's "guild": Guild Listings, Guild Sales). Given `guild` (its id). A row is an item the
-- guild's trader lists, standing for its best listing there with a count of its listings there, as the Market's row
-- stands for an item (James: "a row is represented by, I think, the most profitable listing that we've seen"): a
-- slot of the engine's reading of that trader (ItemReadings.Trader). The page read again, a row on show stands for its listing
-- until the new rows land, in the one holder (a second would be over a megabyte at his largest trader), and
-- Buy pressed meanwhile asks about the listing drawn; the cursor stays on its item. Its cells are worded
-- as the Market words an item's row, from the reading's columns alone (no cell prices an item again); its icon and
-- every colour as every page's item row has them (Questions.Icon, Colours). The single listings are one press
-- down: the item's Listings, given the guild (Nav).
--
--   view "guildListings"    columns icon, name, count, age, price, profit, percent, sells; first sorted by Price,
--                           cheapest first; the filters Relevant (ticked: a row stands for the best relevant
--                           listing, and an item with none is hidden; engine/Relevance judges this trader's listings
--                           alone, so a quiet trader's need not beat the busy ones here: he looks at it on purpose; its count the rows shown of the items
--                           listed), Seen and Age (engine/Relevance, the rule an item's Listings hides a listing by), and
--                           `words` (the item's name holds every word typed). Read again when a read ends
--                           and when a listing leaves the trader between reads (below)
--   get(row, name)          every name of a listing row, for the listing the row stands for: what ("listing"),
--                           item, kind, link, name, trader, guild, guildName, stack, total, each, ends, seller,
--                           level, quality, alike (1: the reading's pick is the first of the listings alike to it
--                           in the facts' order). The Buy List's star is BuyList.Marked's for that listing
--   the tooltip beside a row  the game's own of the listing's kind, with the tooltip lines under it, then why the
--                           listing is not relevant, where it is not, and where the
--                           listing can be bought (Where): the trader's guild's place this week and its name
-- A guild no trader of which was ever read (a guild never scanned, his own among them) has no row: the empty text
-- says so.
local GM = GuildMarket
local Text = GM.Text
local Guard = GM.Guard
local Log = GM.Log
local Colours = GM.Colours
local Cells = GM.Cells
local Relevance = GM.Relevance
local Signal = GM.Signal
local Shell = GM.Shell
local ShoppingList = GM.ShoppingList
local Clock = GM.Clock
local Items = GM.Items
local Names = GM.Names
local Reads = GM.Reads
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

local GuildListings = {}

local CALLER = "guildListings"
local NEVER = "Never scanned whole: no scan of this trader is kept."
-- The reading's sort for each column that sorts, and whether the column's "down" is the reading's down.
local SORTS = { price = "each", profit = "margin", percent = "percent", age = "ends", count = "count" }
local SAME_WAY = { price = true, profit = true, percent = true, age = false, count = true }

-- held.trader is the trader of the guild on show, 0 where none was ever read;
-- held.standing how many listings the facts held there as its rows were last asked.
local held = { told = false, R = nil, trader = 0, guild = 0, standing = 0, spec = {}, matched = {}, names = {}, filters = nil }
local In, LISTING_S = Evidence.In, Evidence.LISTING_S

-- Whether standing listing i of the item last made passes the filters asked (engine/Relevance, the rule every page
-- hides a listing by): a row stands for the best listing that passes.
function held.spec.pass(i, now, unfit)
  return Relevance.Listing(held.filters, unfit, In.listingEnds[i] - LISTING_S, Figures.Seen(i), now, held.trader, false)
end

-- Whether a row is one of the reading on show: what a cell asks first, since the table may still hold the rows of
-- the place before as it asks.
local function Has(slot)
  return held.R ~= nil and type(slot) == "number" and slot >= 1 and slot <= held.R.slots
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
  local name = Colours.Quality(Items.Name(item), Quality(item, kind))
  return Colours.Marked(name, BuyList.Marked(item, kind, held.guild, Of(slot, "stack"), Of(slot, "total"), Of(slot, "ends"),
    Sellers.Of(held.trader, Of(slot, "seller")), 1), ShoppingList.Marked(item))
end

function CELLS.count(slot)
  return Text.Count(Of(slot, "count"))
end

function CELLS.age(slot)
  local ends = Of(slot, "ends")
  return Cells.Age(ends > 0 and ends - Evidence.LISTING_S or 0, held.R.now)
end

function CELLS.price(slot)
  return Cells.Price(Of(slot, "each"), Of(slot, "stack"), Of(slot, "price"))
end

function CELLS.profit(slot)
  return Cells.Profit(Of(slot, "total"), Of(slot, "margin"), Of(slot, "price"))
end

function CELLS.percent(slot)
  return Cells.Percent(Of(slot, "percent"), Of(slot, "deal"), Of(slot, "price"))
end

function CELLS.sells(slot)
  return Cells.Sells(Of(slot, "tier"))
end

function CELLS.icon(slot)
  return Questions.Icon(Of(slot, "item"), Of(slot, "kind"))
end

local function Cell(id)
  local cell = CELLS[id]
  return function(slot, place)
    if Has(slot) then
      return cell(slot, place)
    end
    return id ~= "icon" and "" or nil
  end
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
  local guild = ask.given and ask.given.guild
  local trader = guild and Traders.Number(guild)
  held.told = held.told and held.guild == guild
  held.guild, held.trader = guild or 0, trader or 0
  held.standing = trader and select(3, Traders.Info(trader)) or 0
  if not trader then
    held.R = nil
    rows:Final()
    return nil
  end
  local spec = held.spec
  held.filters = ask.filters
  spec.sort = SORTS[ask.sort] or "each"
  local down = ask.order == "down"
  if SAME_WAY[ask.sort] == false then
    down = not down
  end
  spec.down = down
  local matched = Matching(ask.words)
  local function Hand(R)
    local shown = 0
    for p = 1, R.n do
      local slot = R.order[p]
      if not matched or matched[R.item[slot]] then
        rows:Add(slot)
        shown = shown + 1
      end
    end
    rows:Counted("relevant", Relevance.Counted(shown, R.all))
    if held.filters.relevant == true and not held.told and Log.On() then      -- (once an opening of the page)
      held.told = true
      Log.Add("item I02", "%s: with Relevant and the other filters %s of %s item(s) show; of all its listings %s relevant, hidden: %s",
        select(2, Traders.Guild(held.trader)) or "", Text.Whole(shown), Text.Whole(R.all), Text.Whole(R.tally[0] or 0),
        Relevance.Tallied(R.tally))
    end
  end
  held.R = ItemReadings.Trader(CALLER, trader, spec, function(R)
    if R.pending or not rows:Live() then
      return
    end
    if ask.kept then
      rows:Same(function(row)                                  -- (its item's row now, whichever listing it stands for)
        return ItemReadings.Slot(R, R.item[row])
      end)
    end
    Guard.Call("the rows of a guild's Listings", Hand, R)      -- (a throw is logged, and the reading still ends)
    rows:Final()
  end)
  return function()
    Readings.Cancel(CALLER)
  end
end

local function Left()
  held.told = false
  if ItemReadings.Let(CALLER) then
    held.R, held.names, held.matched = nil, {}, {}
  end
end

local function Empty(ask)
  local trader = ask.given and ask.given.guild and Traders.Number(ask.given.guild)
  if not trader or Traders.Info(trader) <= 0 and Traders.Items(trader, held.names) == 0 then
    return NEVER
  end
  if held.R and held.R.all > 0 and held.R.n == 0 then
    return "The filters hide every one of the " .. Text.Count(held.R.all) .. " items this guild lists. "
      .. Relevance.Shown(ask.filters, "those it hides, each with why")
  end
  return "No listing matches."
end

local function Seller(slot)
  local seller = Sellers.Of(held.trader, Of(slot, "seller") or 0)
  return seller > 0 and Sellers.Name(seller) or nil
end

-- Under the tooltip beside a row: why its listing is not relevant, where it is not (with Relevant off), then where the listing
-- can be bought, by the trader's guild.
local function BesideWords(slot, place, add)
  local why = Has(slot) and Relevance.Why(Of(slot, "unfit"))
  if why then
    add(why)
  end
  local guildId, guildName = Traders.Guild(held.trader)
  Where.Add(add, guildName, Stands.Place(guildId, Clock.Seconds()))
end

local NAMES = {
  what = function() return "listing" end,
  item = function(slot) return Of(slot, "item") end,
  kind = function(slot) return Of(slot, "kind") end,
  link = function(slot) return Items.Link(Of(slot, "item"), Of(slot, "kind")) end,
  name = function(slot) return Items.Name(Of(slot, "item")) end,
  trader = function() return held.trader end,
  guild = function() return held.guild end,
  guildName = function() return (select(2, Traders.Guild(held.trader))) end,
  stack = function(slot) return Of(slot, "stack") end,
  total = function(slot) return Of(slot, "total") end,
  each = function(slot) return Of(slot, "each") end,
  ends = function(slot) return Of(slot, "ends") end,
  seller = Seller,
  alike = function() return 1 end,
  level = function(slot) return Of(slot, "level") end,
  quality = function(slot) return Quality(Of(slot, "item"), Of(slot, "kind")) end,
}

local function Get(slot, name)
  local get = NAMES[name]
  if not (get and Has(slot)) then
    return nil
  end
  return get(slot)
end

Views.Declare({
  name = "guildListings",
  columns = {
    { id = "icon", kind = "icon", header = "", width = 48, cell = Cell("icon"),
      about = "The item's picture." },
    { id = "name", kind = "name", header = "Item", cell = Cell("name"),
      about = "The item's name, in the colour of its quality; a star before it means this listing is on your Buy List"
        .. (ShoppingList.Present() and ", a purple asterisk that its item is on your Shopping List or one of its saved searches finds it" or "") .. "." },
    { id = "count", header = "Listings", sorts = true, first = "down", cell = Cell("count"),
      about = "How many listings of the item this guild's trader holds. The row shows the best of them: the cheapest, or the one that leaves the most profit. View Listings shows each one." },
    { id = "age", header = "Age", sorts = true, first = "down", cell = Cell("age"),
      about = "How long this listing has been up." },
    { id = "price", header = "Price", sorts = true, first = "up", cell = Cell("price"),
      about = "The price for one, the stack in brackets, then after the slash the item's Fair Price: what it usually sells for, derived from sales and listings." },
    { id = "profit", header = "Profit", sorts = true, first = "down", cell = Cell("profit"),
      about = "What the whole stack costs, then what you would make selling it again at the Fair Price after the trader's fee: gold for a gain, dim for a loss." },
    { id = "percent", header = "%", sorts = true, first = "down", cell = Cell("percent"),
      about = "That profit as a share of what you pay. Gold when the listing is a deal." },
    { id = "sells", header = "Sells", cell = Cell("sells"),
      about = "About how long the item takes to sell: minutes, hours, a day, a week, two weeks or a month. Gold when it sells within a day." },
  },
  sort = { column = "price", order = "up" },
  filters = { Relevance.Tick("Shows each item by its best listing that you can likely still buy at a price people pay, and hides an item with none. A deal you can likely still buy always shows. Untick it and a listing it passes over says why."),
    Relevance.FILTERS.seen, Relevance.FILTERS.age, Views.SEARCH },
  read = Read,
  empty = Empty,
  beside = function(slot) return Get(slot, "link"), Get(slot, "stack") end,
  words = BesideWords,
  get = Get,
  left = Left,
})

-- What this page shows is every listing of a trader, and to read it again prices every item listed there: 494 ms on
-- the Mac, JIT off, at the owner world's largest (5,005 items), some 6 s of a console's. So it is not read at each
-- item touched, as an item's Listings are, whose one item is one making: a scan's page touches a hundred. It is read again,
-- the cursor where it stands, at what moves the listings themselves:
local function Again()
  local place = Shell.Place()
  if place and place.view == "guildListings" then
    Shell.Again()
  end
end

-- A read of a trader ended: what its listings' Seen and the filters read moved.
Signal.On("read ended", Again)

-- He bought a listing here, a scan of this trader under way or not.
Signal.On("purchase booked", function(trader)
  if trader == held.trader then
    Again()
  end
end)

-- A listing left the trader with no read of it (a sale his guild's history told, the scans forgotten): an item was
-- touched and the trader's count of listings is another. A read under way there moves it page by page, and ends.
Signal.On("item touched", function()
  if held.trader > 0 and Reads.Open() ~= held.guild then
    local standing = select(3, Traders.Info(held.trader))
    if standing ~= held.standing then
      held.standing = standing
      Again()
    end
  end
end)

GM.GuildListings = GuildListings
