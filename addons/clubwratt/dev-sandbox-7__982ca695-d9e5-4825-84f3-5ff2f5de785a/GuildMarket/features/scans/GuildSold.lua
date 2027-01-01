-- GuildSold: the view `guildSales`, a guild's Sales: X on a row of the Scans or of a district's Stalls, and the right
-- page of the guild's overlay (Nav's "guild": Guild Listings, Guild Sales). Given `guild` (its id). A row is an item that
-- sold there in the Period (the item's number, as the Market's row: the same row after the page is walked again),
-- with what sold of it added up: its slot in the engine's walk of every item's sales and goings for that guild
-- (GuildItems.Sales). The single sales are one press down: the item's Sales, given the guild and the Period on show
-- (Nav).
--
-- A guild of his own: its rows are its sales history's (Sold a plain count), and Gone counts the listings that
-- vanished from its trader while its history was not read for that time. Another's guild has no sales history: its
-- rows are the listings that vanished from its trader between two scans, each counted by the chance the pricing rule
-- gives it of having sold, every figure marked "~", and the Period's filter says "estimate from scans". Nothing of
-- this page is counted as a sale in any price, pace or total.
--
--   view "guildSales"   columns icon, name, sold, gone, price, total, last; first sorted by Last, newest first (as
--                       an item's Sales); Item sorts by its words. Filters: `period` (24 Hours, 3 Days, 7 Days,
--                       14 Days, 30 Days first: the 28 days of sales kept; ids of the item's Sales' Period, so a
--                       row hands its Period down)
--                       and `words` (the item's name holds every word typed)
--   get(row, name)      what ("item"), item, kind, link, name, guild, trader, period (the Period on show)
--   the tooltip beside a row   the game's own of the item, the tooltip lines under it, then the row's own words
--
-- The walk is made for a guild and a Period, and again where the facts changed since (`stale`) or the rows in hand
-- are older than KEPT_S; a sort, the search words, the shoulders to the guild's Listings and back, and Back from an
-- item's page order the rows in hand again and walk nothing. While it runs the page says so and the bar shows. The
-- Left, its rows are kept for his way back (Back from an item's page, the shoulders) and let go once they would not be shown
-- again: a fact changed, KEPT_S since the walk, or little room (work/Room). The
-- engine writes one "reading:" line a walk. The page walked again while it shows (a scan's end, a guild's days read) shows its
-- rows throughout, each its item's, with the figures of the walk before until its own are made again (GuildItems, spec.again). The Fair Price beside a row's price is the item's of now, made as the row is
-- drawn; an item too heavy for one frame (Readings.Long) is drawn without it and again once it is made (engine/Later).
local GM = GuildMarket
local Text = GM.Text
local Clock = GM.Clock
local Events = GM.Events
local Room = GM.Room
local Guard = GM.Guard
local Signal = GM.Signal
local Colours = GM.Colours
local ShoppingList = GM.ShoppingList
local Items = GM.Items
local Names = GM.Names
local Sales = GM.Sales
local Figures = GM.Figures
local Later = GM.Later
local GuildItems = GM.GuildItems
local Readings = GM.Readings
local HistoryHeld = GM.HistoryHeld
local Housekeeping = GM.Housekeeping
local Questions = GM.Questions
local ItemInfo = GM.ItemInfo
local Views = GM.Views
local Shell = GM.Shell
local Relevance = GM.Relevance

local GuildSold = {}

local VIEW, CALLER = "guildSales", "guildSales"
local DAY = 86400
local PERIODS = {
  { id = "24h", label = "24 Hours", seconds = DAY }, { id = "3d", label = "3 Days", seconds = 3 * DAY },
  { id = "7d", label = "7 Days", seconds = 7 * DAY }, { id = "14d", label = "14 Days", seconds = 14 * DAY },
  { id = "30d", label = "30 Days", seconds = 30 * DAY },
}
-- How long the rows in hand stand for the same guild and Period where no fact changed: the Period's start lags the
-- clock by that much, 1/96 of the shortest Period (a day).
local KEPT_S = 900
local ESTIMATE = "estimate from scans"
local FAILED = "This guild's sales could not be read: a fault that Guild Market's log names. Back and X reads them again."
local NO_GUILD = "This row adds up all your guilds. Open one guild's row to see what sold there."
local NOTHING_KEPT = "Nothing is kept of this guild: its trader was never scanned, and it is not a guild of yours whose sales history is read."

-- held.R: the walk's rows on show; held.guild, period, now: the guild and Period they were walked for, and when;
-- held.away: the page is not on show; held.stands: a walk under way is the one on show made again; held.stale: the facts changed since. held.fair, by item: the Fair Price of a heavy one, made since. held.order: the rows in the order asked, made again at each hand-over.
local held = { R = nil, away = true, guild = 0, period = nil, now = 0, stale = true, stands = false, fair = {}, rows = nil, order = {}, matched = {}, names = {},
  key = nil, down = true, kept = false }

local function Period(id)
  for i = 1, #PERIODS do
    if PERIODS[i].id == id then
      return PERIODS[i]
    end
  end
  return PERIODS[3]
end

-- The slot of a row (an item) in the walk on show; nil where it has none, and while a walk of another guild or Period runs
-- (a row of the walk before, still on show, is worded blank, never with another Period's figures): what
-- every cell asks first, since the table may still hold the rows of the place before as it asks.
local function Slot(row)
  local R = held.R
  return R ~= nil and (held.stands or not R.pending) and type(row) == "number" and R.slotOf[row] or nil
end

local function Sold(row)
  return held.R.sales[row] + held.R.likely[row]
end

local function Gold(row)
  return held.R.gold[row] + held.R.likelyGold[row]
end

-- The price for one over what sold; 0 where no unit is counted (listings gone that the rule gives no chance).
local function Each(row)
  local units = held.R.units[row] + held.R.likelyUnits[row]
  return units > 0 and Gold(row) / units or 0
end

local KEYS = { sold = Sold, gone = function(row) return held.R.went[row] end, price = Each, total = Gold,
  last = function(row) return held.R.last[row] end }

local function Before(a, b)
  local va, vb = held.key(a), held.key(b)
  if va ~= vb then
    if held.down then
      return va > vb
    end
    return va < vb
  end
  return held.R.item[a] < held.R.item[b]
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

-- Hands the walk's rows over in the order asked, those the words leave.
local function Order(rows, ask)
  local R, order = held.R, held.order
  local matched = Matching(ask.words)
  local n, of = 0, 0
  for position = 1, R.n do
    local slot = R.order[position]
    if not matched or matched[R.item[slot]] then
      of = of + 1
      -- (Relevant hides a row holding no relevant sale or going; a row's figures are the same either way)
      if ask.filters.relevant ~= true or R.relevant[slot] > 0 then
        n = n + 1
        order[n] = slot
      end
    end
  end
  for i = #order, n + 1, -1 do
    order[i] = nil
  end
  held.key, held.down = KEYS[ask.sort] or KEYS.last, ask.order ~= "up"
  table.sort(order, Before)
  for i = 1, n do
    rows:Add(R.item[order[i]])
  end
  rows:Counted("period", R.estimate and ESTIMATE or nil)
  rows:Counted("relevant", Relevance.Counted(n, of))
end

-- A heavy item in sight is made: its row again, with its Fair Price.
local heavy = Later.New("a Fair Price on a guild's Sales", function(item, F)
  held.fair[item] = F.price
  if held.rows and held.rows:Live() then
    held.rows:Changed(item)
  end
end)

-- The item's Fair Price at the walk's clock; nothing while a heavy one is being made.
local function Fair(item)
  if not Readings.Long(item) then
    return Figures.Of(item, held.now).price
  elseif not held.fair[item] then
    Later.Ask(heavy, item)
  end
  return held.fair[item]
end

-- The hand-over, guarded: a throw in it is logged once and the page still ends its reading (the console swallows a
-- throw inside a job's callback, which would leave the page on its reading text).
local function Hand(rows, ask)
  if held.R.failed then
    held.stale = true
  else
    Guard.Call("the rows of a guild's Sales", Order, rows, ask)
  end
  rows:Final()
end

local function Drop()
  if held.away and GuildItems.Let(CALLER) then
    held.R, held.order, held.matched, held.names, held.fair = nil, {}, {}, {}, {}
  end
end
local old, oldOff = Events.Timer("a guild's Sales: its rows are old", Drop)

local function Left()
  held.away, held.rows = true, nil
  if held.R and not held.R.pending and not held.stale and Room.Look() == Room.OPEN then
    old(math.max(0, held.now + KEPT_S - Clock.Seconds()) * 1000)
  else
    Drop()
  end
end

Signal.On("room changed", function(room)
  if room ~= Room.OPEN then
    Drop()
  end
end)

local function Stop()
  Readings.Cancel(CALLER)
  Later.Clear(heavy)
end

local function Read(ask, rows)
  local guild = ask.given and ask.given.guild
  held.away = false
  oldOff()
  if not guild then
    held.R = nil
    rows:Final()
    return nil
  end
  held.rows = rows
  local period, now = Period(ask.filters.period), Clock.Seconds()
  if held.R and not held.R.pending and not held.stale and held.guild == guild and held.period == period
      and now - held.now <= KEPT_S then
    Hand(rows, ask)                     -- (a sort, the words, a way back to the page: the rows in hand)
    return Stop
  end
  Later.Clear(heavy)
  for item in pairs(held.fair) do
    held.fair[item] = nil
  end
  -- (the rows of a walk cut short stand as those of one that ended do: a slot is its item's)
  held.stands = held.R ~= nil and not held.R.failed and held.guild == guild and held.period == period
  held.guild, held.period, held.now, held.stale = guild, period, now, false
  held.kept = false
  for i = 1, Sales.Guilds(held.names) do
    held.kept = held.kept or held.names[i] == guild
  end
  held.R = GuildItems.Sales(CALLER, { guild = guild, since = now - period.seconds, again = held.stands, covers = HistoryHeld.Covers }, function(R)
    if not R.pending and rows:Live() then
      Hand(rows, ask)
    end
  end)
  return Stop
end

local function Quality(row)
  local item, kind = held.R.item[row], held.R.kind[row]
  if kind < 1 or kind > Items.Kinds(item) then
    return nil
  end
  return (select(4, Items.Kind(kind)))
end

-- A figure as the page words it: "~" before an estimate from scans.
local function Figure(text)
  return held.R.estimate and "~" .. text or text
end

local CELLS = {}

function CELLS.icon(row)
  return Questions.Icon(held.R.item[row], held.R.kind[row])
end

-- The item's name. An item only a guild's history has met has no name kept (a sale's link carries none: facts/
-- Items.lua): the game is asked for its link's, for a row in sight alone.
local function NameOf(row)
  local item = held.R.item[row]
  if Items.Named(item) then
    return Items.Name(item)
  end
  local name = ItemInfo.Named(Items.Link(item, held.R.kind[row]))
  return name and ItemInfo.Title(name) or "Item not named yet"
end

function CELLS.name(row)
  return Colours.Marked(Colours.Quality(NameOf(row), Quality(row)), false, ShoppingList.Marked(held.R.item[row]),
    ShoppingList.HoldsShort(held.R.item[row]))
end

function CELLS.sold(row)
  local text = held.R.estimate and "~" .. Text.Gold(Sold(row)) or Text.Count(held.R.sales[row])
  return held.R.relevant[row] > 0 and text or Colours.Dim(text)     -- (dim: no relevant sale or going in it)
end

function CELLS.gone(row)
  local went = held.R.went[row]
  return went > 0 and Text.Count(went) or ""
end

function CELLS.price(row)
  local each = Each(row)
  if each <= 0 then
    return ""
  end
  local fair = Fair(held.R.item[row]) or 0
  return Figure(Text.Gold(each)) .. (fair > 0 and " / " .. Text.Gold(fair) or "")
end

function CELLS.total(row)
  local gold = Gold(row)
  return gold > 0 and Figure(Text.Gold(gold)) or ""
end

function CELLS.last(row)
  local ago = Clock.Seconds() - held.R.last[row]
  return Colours.Age(Text.Span(ago), ago)
end

-- A column's cell: the row is an item, its figures are read through its slot.
local function Cell(id)
  local cell = CELLS[id]
  return function(item, place)
    local row = Slot(item)
    if row then
      return cell(row, place)
    end
    return id ~= "icon" and "" or nil
  end
end

local function Get(item, name)
  local row = Slot(item)
  if not row then
    return nil
  end
  local R = held.R
  if name == "what" then return "item"
  elseif name == "item" then return R.item[row]
  elseif name == "kind" then return R.kind[row]
  elseif name == "link" then return Items.Link(R.item[row], R.kind[row])
  elseif name == "name" then return NameOf(row)
  elseif name == "guild" then return held.guild
  elseif name == "trader" then return R.trader
  elseif name == "period" then return held.period.id
  end
  return nil
end

-- The row's own words under the item's tooltip: what the figures are made of, in sentences.
local function Words(item, place, add)
  local row = Slot(item)
  if not row then
    return
  end
  local R, span = held.R, string.lower(held.period.label)
  if R.estimate then
    add(Text.Format("%s listing(s) of it vanished from this guild's trader between two scans in the last %s.",
      Text.Count(R.went[row]), span))
    add("The game does not say whether one sold or was taken down.")
    add(Text.Format("About %s of them likely sold, for about %s gold: an estimate, counted as no sale in any price.",
      Text.Gold(R.likely[row]), Text.Gold(R.likelyGold[row])))
    if R.sales[row] > 0 then
      add(Text.Format("You bought %s more there: counted as sold.", Text.Count(R.sales[row])))
    end
    return
  end
  add(Text.Format("Sold here in the last %s: %s sale(s), %s unit(s), %s gold.", span, Text.Count(R.sales[row]),
    Text.Count(R.units[row]), Text.Gold(R.gold[row])))
  if R.went[row] > 0 then
    add(Text.Format("%s more listing(s) vanished between two scans while the guild's sales history was not read for "
      .. "that time: sold or taken down.", Text.Count(R.went[row])))
  end
  if R.removed[row] > 0 then
    add(Text.Format("%s listing(s) were taken down or ran out unsold.", Text.Count(R.removed[row])))
  end
end

local function Empty(ask)
  local R = held.R
  if not (ask.given and ask.given.guild) or not R then
    return NO_GUILD
  elseif R.failed then
    return FAILED
  elseif R.n > 0 then
    return ask.filters.relevant and "No item matches. " .. Relevance.Shown(ask.filters, "the items with no sale and "
      .. "no listing gone that more likely sold") or "No item matches."
  elseif not R.trader and not held.kept then
    return NOTHING_KEPT
  end
  local span = string.lower(held.period.label)
  if R.estimate then
    return "No listing vanished from this guild's trader between two scans in the last " .. span
      .. ". Its sales are an estimate from scans: each full scan of its trader shows what went since the one before."
  end
  return "No sale of this guild is kept in the last " .. span .. ". A longer Period may show more."
end

Views.Declare({
  name = VIEW,
  columns = {
    { id = "icon", kind = "icon", header = "", width = 48, cell = Cell("icon"),
      about = "The item's picture." },
    { id = "name", kind = "name", header = "Item", sorts = "text", first = "up", cell = Cell("name"),
      text = function(item) return Slot(item) and NameOf(Slot(item)) or "" end,
      about = "The item's name, in the colour of its quality"
        .. (ShoppingList.Present() and "; a purple asterisk before it means it is on your Shopping List or one of its saved searches finds it" or "") .. "." },
    { id = "sold", header = "Sold", sorts = true, first = "down", cell = Cell("sold"),
      about = "How many sales of the item this guild's store made in the Period. For a guild that is not yours it is an estimate, marked \"~\": the listings that vanished between two scans, each counted by its chance of having sold." },
    { id = "gone", header = "Gone", sorts = true, first = "down", cell = Cell("gone"),
      about = "Listings of the item that vanished from this guild's trader between two scans, sold or taken down: the game does not say which. In a guild of yours, only those from a time its sales history was not read for." },
    { id = "price", header = "Price", sorts = true, first = "down", cell = Cell("price"),
      about = "What one sold for, over those sales; then after the slash the item's Fair Price: what it usually sells for." },
    { id = "total", header = "Total", sorts = true, first = "down", cell = Cell("total"),
      about = "The gold those sales brought in." },
    { id = "last", header = "Last", sorts = true, first = "down", cell = Cell("last"),
      about = "How long ago the newest of them sold: grey from a week. For a listing that vanished, when a scan found it gone." },
  },
  sort = { column = "last", order = "down" },
  filters = { Relevance.Tick("Shows only items with a sale or a likely sale in the Period: a sale the guild's history holds, a listing you bought, or a listing that vanished between two scans and more likely sold than not. Off, it also shows items whose listings only vanished and were more likely taken down. An item's figures are the same either way. The count is the items shown, of all."),
    { id = "period", kind = "choice", label = "Period", default = "30d", options = PERIODS,
      about = "How far back the sales counted go: the last 24 hours to the last 30 days. For a guild that is not yours it reads \"estimate from scans\": its sales are worked out from the listings that vanished between scans of its trader." },
    Views.SEARCH },
  read = Read,
  reading = "Reading this guild's sales: every item's sales are looked through.",
  empty = Empty,
  beside = function(row) return Get(row, "link") end,
  words = Words,
  get = Get,
  left = Left,
})

-- The facts changed: the rows in hand are of before. The page on show stays as it is (a walk at each item touched
-- would never end while a scan runs); its next opening, change of Period or return walks again.
local function Stale()
  held.stale = true
  Drop()
end
Signal.On("item touched", Stale)

-- A scan ended, a guild's days read came whole (what became of its gone listings may be known now), or the scans or
-- the sales were forgotten: the page on show is walked again, the cursor where it stands.
local function Again()
  Stale()
  local place = Shell.Place()
  if place and place.view == VIEW then
    Shell.Again()
  end
end
Signal.On("scan ended", Again)
Signal.On(HistoryHeld.WHOLE, Again)
Signal.On(Housekeeping.FORGOT, Again)

GM.GuildSold = GuildSold
