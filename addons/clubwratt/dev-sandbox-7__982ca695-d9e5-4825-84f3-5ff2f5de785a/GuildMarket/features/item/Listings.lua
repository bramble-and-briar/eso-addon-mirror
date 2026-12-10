-- ItemListings: the view `itemListings`, an item's standing listings at every trader, his own among them. Given
-- `item`. A row is a slot of the reading's holder (ItemReadings.Listings, above 0) or a listing of his own, the
-- number Own.Next gives it negated (below 0), so the table holds numbers and a cell reads the holder's columns, or
-- his list (Own.Mine), as its row comes into sight. His listings are joined into the scans' order by cursor, with
-- no table made: each goes before the first scanned row it comes before by the sort's value (after those of an
-- equal value); Profit and % judge nothing of his, so there his come last. His prices nothing: the scans keep
-- none of his, and the figures are the scans'.
--
-- Columns: the item's icon, Item (the name in its quality's colour, the Buy List's star where the listing is on
-- it), Age (since it was put up: its end
-- less the 30 days a listing runs), Price ("600 (100) / 1.2K"), Profit ("1.2K +12K"), % (gold for a deal), Seen
-- (since it was last seen standing: the reading's `seen`), Guild (whose trader it stands at). Sorts: Profit (most
-- first, the default: the order the Market picks an item's row by, so the listing its row stands for comes
-- first; with no Fair Price, the cheapest for one first), Price (cheapest first), Age (oldest first), % (most
-- first), Seen (newest first) and Guild (A first) through the reading; Item by its words, in the rows in hand.
-- His own row: the Guild "<guild> (yours)", Profit his cost alone, % and the Fair Price after Price none, Seen
-- when his list at that guild was last read; no Buy List star; its words "Your listing" and when his list was read
-- and by which (ItemWords.Read) where a scanned row has its seller and "Scanned".
-- Row mark: the Market's gold frame of a deal on the listing the Market's row stands for, where the Market frames
-- it (Figures.Of's frame); no other row, and none of his, carries one.
-- Empty: the no-scan text where no trader was read, else "None of the scans kept lists this item."
-- The tooltip beside a row is the game's own of the listing's kind, with the tooltip lines under it, then the
-- row's own words: "Price: <stack's>", "For one: <each> (<stack>)" for a stack, "Seller: <name>", "Scanned <ago>,
-- <span> left", "Listed <ago>", "Guild avg: <each> (<n> sales)", then where the listing can be bought (Where: the
-- zone, district and guild of its guild's trader this week), his own for his guild.
-- The rows are read again when the item's facts or his list change while the page shows ("item touched", "own
-- listings read", "own listing posted", "read ended": a read of a trader hands his listings it shows to his list).
--
--   get(row, name) answers rule 23's names for the listing: what "listing" (his own: "own listing", which no
--   purchase takes), item, kind, link, name, trader, guild, guildName, stack, total, each, ends, seller, level,
--   quality.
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
local Colours = GM.Colours
local Questions = GM.Questions
local Own = GM.Own
local Stands = GM.Stands
local Where = GM.Where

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
-- The item on show, the reading's sort and its way, and the listing the Market's row of the item stands for
-- (Figures.Of's rep: its trader, kind, stack and price; trader 0 where none stands), and 1 where the Market frames
-- that row in gold (Figures.Of's frame).
local shown = { item = 0, by = "each", down = false, repTrader = 0, repKind = 0, repStack = 0, repTotal = 0,
  framed = 0 }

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

-- A row's value of one of the holder's columns. His own has no level, no Fair Price of its own (so no margin,
-- percent or deal), the trader of its guild (0: not known) and is seen when his list there was last read.
local function Value(row, key)
  if Has(row) then
    return R[key][row]
  end
  local guildId, kind, stack, price, ends = His(row)
  if not guildId then
    return nil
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
  return Has(row) and R.trader[row] == shown.repTrader and R.kind[row] == shown.repKind and R.stack[row] == shown.repStack
    and R.total[row] == shown.repTotal
end

-- The Market's gold frame of a deal, on the listing its row stands for, where the Market frames it.
local function Frame(row)
  return shown.framed == 1 and Represents(row) and "gold" or nil
end

local function Guild(row)
  local guildId = Traders.Guild(R.trader[row])
  return guildId
end

local function GuildCell(row)
  local name = ItemWords.Guild(Value(row, "trader"))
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

local function Name(row)
  if not Has(row) then
    return His(row) and Colours.Quality(ItemWords.Name(shown.item, 0), Quality(row)) or ""
  end
  local name = Colours.Quality(ItemWords.Name(shown.item, R.level[row]), Quality(row))
  if BuyList.Find(shown.item, R.kind[row], Guild(row), R.stack[row], R.total[row]) then
    return Colours.Starred(name)
  end
  return name
end

local function Words(row, place, add)
  local mine = His(row)
  if not Has(row) and not mine then
    return
  end
  local now, trader, stack, ends = Clock.Seconds(), Value(row, "trader"), Value(row, "stack"), Value(row, "ends")
  add("Price: " .. Text.Gold(Value(row, "total")))
  if stack > 1 then
    add("For one: " .. Text.Gold(Value(row, "each")) .. " (" .. Text.Whole(stack) .. ")")
  end
  if mine then
    add("Your listing")
    add(ItemWords.Read(Own.At(mine), Own.By(mine) == Own.SCAN, ends, now))
  else
    local seller = Seller(row)
    if seller then
      add("Seller: " .. seller)
    end
    add("Scanned " .. Text.Ago(now - R.seen[row]) .. ", " .. Text.Span(ends - now) .. " left")
  end
  add("Listed " .. Text.Ago(now - ends + LISTING_S))
  local F = Figures.Of(shown.item, now)
  if F.seen > 0 and F.seenEach > 0 then
    add("Guild avg: " .. Text.Gold(F.seenEach) .. " (" .. Text.Count(F.seen) .. (F.seen == 1 and " sale)" or " sales)"))
  end
  Where.Add(add, "item listings", ItemWords.Guild(trader), Stands.Place(mine or Guild(row), now))
end

-- A row's place in the order on show: the sort's value, then (by guild) the trader. His come last by Profit and %.
local function Key(row)
  if shown.by == "guildOrder" then
    local trader = Value(row, "trader")
    return ItemWords.Guild(trader), trader
  elseif row > 0 then
    return R[shown.by][row], 0
  elseif shown.by == "margin" or shown.by == "percent" then
    return shown.down and -math.huge or math.huge, 0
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

-- His listing of the item on show that comes first in the order after row `after` (nil: the first of all); a walk
-- of his lists by cursor, no table made.
local function NextHis(after)
  local best = nil
  local mine = Own.Next(shown.item, 0)
  while mine do
    if (not after or Before(after, -mine)) and (not best or Before(-mine, best)) then
      best = -mine
    end
    mine = Own.Next(shown.item, mine)
  end
  return best
end

local function Read(ask, rows)
  local item = ask.given and ask.given.item
  if not item then
    rows:Final()
    return nil
  end
  shown.item = item
  ItemAccount.Open(item)
  local F = Figures.Of(item, Clock.Seconds())
  shown.repTrader, shown.repKind, shown.repStack, shown.repTotal = F.repTrader, F.repKind, F.repStack, F.repTotal
  shown.framed = F.frame
  local by = SORTS[ask.sort] or SORTS.profit
  local down = ask.order == "down"
  if not by[2] then
    down = not down
  end
  -- Profit, most first, is how the Market picks the listing an item's row stands for (the cheapest unless another
  -- leaves more): that listing comes first, the rest by their profit. With no Fair Price there is no profit, and
  -- the Market's pick is the cheapest: the cheapest for one first.
  local first = by == SORTS.profit and down
  if first and F.price <= 0 then
    by, down, first = SORTS.price, false, false
  end
  shown.by, shown.down = by[1], down
  R = ItemReadings.Listings(ItemListings.VIEW, item, { sort = by[1], down = down }, function(holder, from, to)
    if holder.pending or not rows:Live() then
      return
    end
    local his, lead = NextHis(nil), nil
    for position = 1, first and holder.n or 0 do
      if Represents(holder.order[position]) then
        lead = holder.order[position]
        rows:Add(lead)
        break
      end
    end
    for position = 1, holder.n do
      local slot = holder.order[position]
      while his and Before(his, slot) do
        rows:Add(his)
        his = NextHis(his)
      end
      if slot ~= lead then
        rows:Add(slot)
      end
    end
    while his do
      rows:Add(his)
      his = NextHis(his)
    end
    rows:Final()
  end)
  return function()
    Readings.Cancel(ItemListings.VIEW)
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
  elseif name == "quality" then return Quality(row)
  end
  return nil
end

Views.Declare({
  name = ItemListings.VIEW,
  columns = {
    { id = "icon", kind = "icon", header = "", width = 48,
      cell = function(row, place) return Value(row, "kind") and Questions.Icon(shown.item, Value(row, "kind"), place.name) or nil end,
      about = "The item's picture." },
    { id = "name", kind = "name", header = "Item", sorts = "text", first = "up", cell = Name,
      text = function(row) return Value(row, "level") and ItemWords.Name(shown.item, Value(row, "level")) or "" end,
      about = "The item's name, in the colour of its quality, with its level for gear; a star before it means this listing is on your Buy List." },
    { id = "age", header = "Age", sorts = true, first = "down",
      cell = function(row) return Text.Span(Clock.Seconds() - Value(row, "ends") + LISTING_S) end,
      about = "How long this listing has been up." },
    { id = "price", header = "Price", sorts = true, first = "up",
      cell = function(row) return ItemWords.Price(Value(row, "each"), Value(row, "stack"), Value(row, "price")) end,
      about = "The price for one, the stack in brackets, then after the slash the item's Fair Price: what it usually sells for, worked out from sales and listings." },
    { id = "profit", header = "Profit", sorts = true, first = "down",
      cell = function(row) return ItemWords.Profit(Value(row, "total"), Value(row, "margin"), Value(row, "price")) end,
      about = "What the whole stack costs, then what you would make selling it again at the Fair Price after the trader's fee: gold for a gain, dim for a loss. Your own listing shows its price alone." },
    { id = "percent", header = "%", sorts = true, first = "down",
      cell = function(row) return ItemWords.Percent(Value(row, "percent"), Value(row, "deal"), Value(row, "price")) end,
      about = "That profit as a share of what you pay. Gold when the listing is a deal; empty on your own listing." },
    { id = "seen", header = "Seen", sorts = true, first = "down",
      cell = function(row) return ItemWords.Seen(Value(row, "seen"), Clock.Seconds()) end,
      about = "How long ago the listing was last seen standing, by a scan of its trader or a search: green within half an hour, grey after a day. Your own: when your listings there were last read." },
    { id = "guild", kind = "words", header = "Guild", sorts = true, first = "up",
      cell = GuildCell,
      about = "The guild whose trader holds this listing; \"(yours)\" after it on a listing of your own." },
  },
  sort = { column = "profit", order = "down" },
  read = Read,
  reading = "Reading the trader scans.",
  empty = function() return Traders.Count() == 0 and NO_SCAN or NONE end,
  frame = Frame,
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

-- His list at a guild changed: the page's rows of his are read again.
local function HisChanged()
  local place = Shell.Place()
  if place and place.view == ItemListings.VIEW then
    Shell.Again()
  end
end
Signal.On("own listings read", HisChanged)
Signal.On("own listing posted", HisChanged)
Signal.On("read ended", HisChanged)

GM.ItemListings = ItemListings
