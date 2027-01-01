-- TradesView: the Trades page's view, `trades`: an overview of the player's own trading. The filter at the top
-- picks what a row is (TradesReading.SHOWS): in All Trades each lot he traded, units that share one fate (the units
-- of a purchase listed nowhere, a sale or a listing on the market with the units it drew from his purchases, a
-- listing or sale of something he did not buy; Matching), in Purchases each purchase, in Sales
-- each sale, in Listings each listing on the market now, in Cancelled each listing he took down. Its reading is
-- TradesReading's; its cells and the lines under a row's tooltip are worded here, when the row comes into sight,
-- from the reading's numbers. Under the item's own tooltip a row has its thing's ledger: each step, oldest first,
-- then its profit and what the add-on cannot see, and where a listing of it on the market now stands (Where.Add:
-- the zone, the district, the guild); a lot that is part of a purchase, or drew on several, has its own: the
-- purchases it drew on ("3 of the 5 you bought for ..."), its own steps and its profit.
--
--   TradesView.Words(M, slot, add)  the row's lines under its tooltip, each through add(text)
--   TradesView.TEXTS               the view's fixed texts by name
-- While the page is on show it follows his trading: a record the journal writes (Trades.KEPT: a purchase, a sale,
-- a listing), his list of listings read anew, a listing of his taken down, make it read again (Shell.Again) once
-- in the frame after, the cursor kept on his row as every page keeps it.
-- Declares the view "trades" (Views.Declare) as this file loads. Its rows answer get(row, name) for what, item,
-- kind, link, name, trader, guild, guildName, stack, total, each, level, quality; ends and seller are nil.
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Where = GM.Where
local Colours = GM.Colours
local Cells = GM.Cells
local ShoppingList = GM.ShoppingList
local Room = GM.Room
local Settings = GM.Settings
local Items = GM.Items
local Journal = GM.Journal
local Traders = GM.Traders
local Stands = GM.Stands
local Deal = GM.Deal
local Views = GM.Views
local Signal = GM.Signal
local Events = GM.Events
local Shell = GM.Shell
local Trades = GM.Trades
local Questions = GM.Questions
local Matching = GM.Matching
local TradesReading = GM.TradesReading

local TradesView = {}

local TEXTS = {
  reading = "Reading your trades.",
  noRoom = "Add-on memory is at %s of the 90 MB the game switches every add-on off at, so your trades are not read. Close the game and start it again (a UI reload gives little back), then open Trades.",
  noneYet = "None yet. What you buy at any guild trader, list, and sell in your guilds shows here as it happens, kept %s days.",
  words = "None of your trades in this view matches the words in the search box.",
  none = { all = "None of your trades is kept yet.", purchases = "None of your purchases is kept yet.",
    sales = "None of your sales is kept yet: a sale shows once its mail has come or your guild's history has been read after it.",
    listings = "Nothing of yours is on the market as far as the add-on knows. Open Listings at a guild trader to read your list.",
    cancelled = "None of your listings was taken down, as far as the add-on knows." },
  bought = "Bought %s for %s (%s each) at %s, %s.",
  part = "%s of the %s you bought for %s (%s each) at %s, %s.",
  listed = "Listed %s for %s (%s each) in %s, %s: %s.",
  sold = "Sold %s for %s (%s each) in %s, %s; %s after the guild's fees%s.",
  ofThese = "; %s of them from this purchase",
  upNow = "on the market now, %s left",
  profit = "Made %s on %s paid for the %s sold (%s).",
  wouldMake = "Would make %s on the %s not sold yet, at %s.",
  atListed = "the listed price", atFair = "the Fair Price now", atBoth = "the listed price and the Fair Price now",
  rest = "%s of the %s not sold: with you, used or gone; the add-on cannot see which.",
  untouched = "Not listed or sold since, as far as the add-on knows.",
  notBought = "You did not buy it here: no cost is counted.",
  someNotBought = "You did not buy %s of them here: no cost is counted for those.",
  held = "%s of the %s listed nowhere and not sold: with you, used or gone; the add-on cannot see which.",
  fairNow = "Fair Price now: %s.",
  pending = "Pending",
  mailed = "Sold, as its mail says; the guild's history has not told it yet, and fills it in when it does.",
}
TradesView.TEXTS = TEXTS

local ST = Matching.STATE
local LOT = Matching.LOT
local BOUGHT, SOLD, LISTED = Matching.BOUGHT, Matching.SOLD, Matching.LISTED
local STATE = { [ST.BOUGHT] = "Bought", [ST.RELISTED] = "Relisted", [ST.FLIPPED] = "Flipped", [ST.LISTED] = "Listed",
  [ST.SOLD] = "Sold", [ST.CANCELLED] = "Cancelled", [ST.EXPIRED] = "Expired" }
local LISTING_END = { [ST.SOLD] = "sold", [ST.CANCELLED] = "taken down", [ST.EXPIRED] = "its 30 days ran out" }
local Format, Gold, Count = Text.Format, Text.Gold, Text.Count

local function KindOf(M, row)
  local kind = M.kind[row]
  if kind <= 0 or Items.Kinds(M.item[row]) < kind then
    return nil
  end
  local _, _, level, quality = Items.Kind(kind)
  return level, quality
end

-- Whether a row is one of the reading's, matched: what every cell asks first.
local function Has(M, row)
  return M ~= nil and M.done and type(row) == "number" and row >= 1 and row <= M.n
end

local function Read(row)
  local M = TradesReading.Current()
  return Has(M, row) and M or nil
end

local function NameCell(row)
  local M = Read(row)
  if not M then
    return ""
  end
  local _, quality = KindOf(M, row)
  return Colours.Marked(Colours.Quality(Items.Name(M.item[row]) or "", quality), false, ShoppingList.Marked(M.item[row]),
    ShoppingList.HoldsShort(M.item[row]))
end

-- The icon of the row's kind of the item; of its first kind where the record's was folded into it (as Link).
local function IconCell(row, place)
  local M = Read(row)
  if not M then
    return nil
  end
  local kind = M.kind[row]
  return Questions.Icon(M.item[row], kind > 0 and kind or 1)
end

local function StateCell(row)
  local M = Read(row)
  if not M then
    return ""
  end
  local word = TradesReading.Mailed(M, row) and TEXTS.pending or STATE[TradesReading.State(M, row)]
  return Colours.State(word or "", TradesReading.Money(M, row))
end

-- The price its state speaks of for one, the units in brackets, then the item's Fair Price now: every page's
-- wording of a price (Cells.Price).
local function PriceCell(row)
  local M = Read(row)
  if not M then
    return ""
  end
  local each, units = TradesReading.Figures(M, row)
  return Cells.Price(each, units, TradesReading.FairNow(M, row))
end

-- What the units cost him, then the profit signed, coloured by the state of its money (Colours.Profit).
local function ProfitCell(row)
  local M = Read(row)
  if not M then
    return ""
  end
  local _, _, cost, profit, money = TradesReading.Figures(M, row)
  local signed = profit and Colours.Profit(Text.SignedGold(profit), Text.Round(profit), money) or nil
  if cost > 0 then
    return signed and Gold(cost) .. " " .. signed or Gold(cost)
  end
  return signed or ""
end

local function PercentCell(row)
  local M = Read(row)
  if not M then
    return ""
  end
  local _, _, cost, profit, money = TradesReading.Figures(M, row)
  if cost <= 0 or not profit then
    return ""
  end
  local percent = Deal.Return(profit, cost)
  return Colours.Profit(Text.Percent(percent), percent, money)
end

local function WhenCell(row)
  local M = Read(row)
  return M and Text.Span(M.now - TradesReading.When(M, row)) or ""
end

local function GuildCell(row)
  local M = Read(row)
  return M and TradesReading.GuildName(M, TradesReading.Guild(M, row)) or ""
end

local function SoldIn(M, slot)
  local guild = TradesReading.GuildName(M, M.guild[slot])
  return guild ~= "" and guild or "a guild of yours"
end

-- One step of a thing: a line of its ledger. `units`: what a sale took of the purchase heading it.
local function Step(M, head, slot, units, add)
  local sort, n, gold = M.sort[slot], M.units[slot], M.price[slot]
  local each, ago = Gold(gold / n), Text.Ago(M.now - M.time[slot])
  if sort == BOUGHT then
    local guild = TradesReading.GuildName(M, M.guild[slot])
    add(Format(TEXTS.bought, Count(n), Gold(gold), each, guild ~= "" and (guild .. "'s trader") or "a guild trader",
      ago))
  elseif sort == LISTED then
    local state = M.listing[slot]
    local how = LISTING_END[state] or Format(TEXTS.upNow, Text.Span(M.ends[slot] - M.now))
    add(Format(TEXTS.listed, Count(n), Gold(gold), each, SoldIn(M, slot), ago, how))
  else
    local share = M.sort[head] == BOUGHT and units > 0 and units < n and Format(TEXTS.ofThese, Count(units)) or ""
    add(Format(TEXTS.sold, Count(n), Gold(gold), each, SoldIn(M, slot), ago, Gold(M.net[slot]), share))
  end
end

-- Whether a row is a lot that is not the whole of one purchase's thing: in All Trades a part of a purchase whose
-- units went more than one way, a lot drawn on several purchases or on none; in Sales, Listings and Cancelled a
-- record that drew on none in the thing of a purchase. Its tooltip is the lot's own.
local function Parted(M, row)
  local lot = TradesReading.Lot(M, row)
  if lot == nil then
    return M.covered[row] == 0 and M.head[row] ~= row and M.sort[M.head[row]] == BOUGHT
  elseif lot == LOT.THING then
    return false
  end
  local p = Matching.Draws(M, row, 1)
  return not p or p ~= M.head[row] or Matching.Draws(M, row, 2) ~= nil or M.parts[p] > 1
end

-- A lot's tooltip: the purchases it drew on ("3 of the 5 you bought for ..."), its own steps, its profit.
local function LotWords(M, row, add)
  local i = 1
  while true do
    local p, c = Matching.Draws(M, row, i)
    if not p then
      break
    end
    local n, gold = M.units[p], M.price[p]
    local guild = TradesReading.GuildName(M, M.guild[p])
    local at, ago = guild ~= "" and (guild .. "'s trader") or "a guild trader", Text.Ago(M.now - M.time[p])
    add(c < n and Format(TEXTS.part, Count(c), Count(n), Gold(gold), Gold(gold / n), at, ago)
      or Format(TEXTS.bought, Count(n), Gold(gold), Gold(gold / n), at, ago))
    i = i + 1
  end
  local _, units, cost, profit = TradesReading.Figures(M, row)
  if M.lot[row] == LOT.HELD then
    if profit then
      add(Format(TEXTS.wouldMake, Text.SignedGold(profit), Count(units), TEXTS.atFair))
    end
    add(Format(TEXTS.held, Count(units), Count(M.units[row])))
    return
  end
  if M.sort[row] == SOLD and M.listing[row] ~= 0 then
    Step(M, row, M.listing[row], 0, add)
  end
  Step(M, row, row, 0, add)
  local c = M.covered[row]
  if c == 0 then
    add(TEXTS.notBought)
    return
  elseif M.sort[row] == SOLD then
    add(Format(TEXTS.profit, Text.SignedGold(profit), Gold(cost), Count(c), Text.Percent(Deal.Return(profit, cost))))
  elseif profit then
    add(Format(TEXTS.wouldMake, Text.SignedGold(profit), Count(c), TEXTS.atListed))
  end
  if c < units then
    add(Format(TEXTS.someNotBought, Count(units - c)))
  end
end

-- The thing's ledger: its first record, then its links, oldest first; its profit and what is left.
local function ThingWords(M, row, add)
  local head = M.head[row]
  local standing = M.sort[head] == LISTED and M.listing[head] == ST.LISTED and head or nil
  Step(M, head, head, 0, add)
  local k = M.linkFirst[head]
  while k ~= 0 do
    local slot = M.kRec[k]
    local onMarket = M.sort[slot] == LISTED and M.listing[slot] == ST.LISTED
    local own
    if M.sort[head] == BOUGHT then
      own = M.kUnits[k] == 0 and (onMarket or M.sort[slot] == SOLD)
    else
      own = M.lot[slot] == LOT.DRAWN
    end
    if not own then   -- (else its own row)
      Step(M, head, slot, M.kUnits[k], add)
      standing = onMarket and slot or standing
    end
    k = M.kNext[k]
  end
  if M.sort[head] == BOUGHT then
    local sold, units = M.sold[head], M.units[head]
    if sold > 0 then
      add(Format(TEXTS.profit, Text.SignedGold(M.profit[head]), Gold(M.cost[head]), Count(sold),
        Text.Percent(Deal.Return(M.profit[head], M.cost[head]))))
    end
    local pending = sold < units and TradesReading.Pending(M, head)
    if pending then
      local up = M.up[head]
      local at = up == 0 and TEXTS.atFair or (sold + up >= units and TEXTS.atListed or TEXTS.atBoth)
      add(Format(TEXTS.wouldMake, Text.SignedGold(pending), Count(units - sold), at))
    end
    if sold > 0 and sold < units then
      add(Format(TEXTS.rest, Count(units - sold), Count(units)))
    elseif sold == 0 and M.state[head] == ST.BOUGHT then
      add(TEXTS.untouched)
    end
  else
    add(TEXTS.notBought)
  end
  return standing
end

function TradesView.Words(M, row, add)
  local standing
  if Parted(M, row) then
    LotWords(M, row, add)
    standing = M.sort[row] == LISTED and M.listing[row] == ST.LISTED and row or nil
  else
    standing = ThingWords(M, row, add)
  end
  if TradesReading.Mailed(M, row) then
    add(TEXTS.mailed)
  end
  local now = TradesReading.FairNow(M, row)
  if now > 0 then
    add(Format(TEXTS.fairNow, Gold(now)))
  end
  if standing then
    local guildId = M.guild[standing]
    Where.Add(add, TradesReading.GuildName(M, guildId), Stands.Place(guildId, Clock.Seconds()))
  end
end

local function Link(M, row)
  local kind = M.kind[row]
  return Items.Link(M.item[row], kind > 0 and kind or 1)
end

local GET = {
  what = function() return "trade" end,
  item = function(M, row) return M.item[row] end,
  kind = function(M, row) return M.kind[row] > 0 and M.kind[row] or nil end,
  link = Link,
  name = function(M, row) return Items.Name(M.item[row]) end,
  trader = function(M, row) return Traders.Number(M.guild[row]) end,
  guild = function(M, row) return M.guild[row] end,
  guildName = function(M, row) return TradesReading.GuildName(M, M.guild[row]) end,
  stack = function(M, row) return select(2, TradesReading.Figures(M, row)) end,
  total = function(M, row)
    local each, units = TradesReading.Figures(M, row)
    return each * units
  end,
  each = function(M, row) return (TradesReading.Figures(M, row)) end,
  level = function(M, row) return (KindOf(M, row)) end,
  quality = function(M, row) return select(2, KindOf(M, row)) end,
}

local function Get(row, name)
  local M = Read(row)
  local read = GET[name]
  if not (M and read) then
    return nil
  end
  return read(M, row)
end

local function Empty(ask)
  if not Room.For(TradesReading.ROOM_MB) then
    return Format(TEXTS.noRoom, Text.Whole(Room.Pool() or 0))
  end
  if not Journal.Newest() then
    return Format(TEXTS.noneYet, Text.Whole(Journal.DAYS))
  end
  if ask.words and ask.words ~= "" then
    return TEXTS.words
  end
  local show = (ask.filters or {}).show
  return TEXTS.none[TradesReading.SHOWS[show] and show or "all"]
end

local function Beside(row)
  local M = Read(row)
  if not M then
    return nil
  end
  return Link(M, row), select(2, TradesReading.Figures(M, row))
end

local function Words(row, _, add)
  local M = Read(row)
  if M then
    TradesView.Words(M, row, add)
  end
end

Views.Declare({
  name = "trades",
  columns = {
    { id = "icon", kind = "icon", header = "", width = 48, cell = IconCell,
      about = "The item's picture." },
    { id = "name", kind = "name", header = "Item", sorts = true, first = "up", cell = NameCell,
      about = "The item's name, in the colour of its quality"
        .. (ShoppingList.Present() and "; a purple asterisk before it means it is on your Shopping List or one of its saved searches finds it" or "") .. "." },
    { id = "state", kind = "words", header = "State", sorts = true, first = "up", cell = StateCell,
      about = "One word for what became of it: Bought, still yours; Relisted, on the market now; Flipped, sold; Listed and Sold, the same for what you did not buy; Cancelled, taken down; Expired, ran its 30 days. A purchase whose units went different ways has a row for each way. Green on the market, gold sold." },
    { id = "price", header = "Price", sorts = true, first = "down", cell = PriceCell,
      about = "The price for one (paid, listed at or sold for, as its state says), the units in brackets, then the item's Fair Price now." },
    { id = "profit", header = "Profit", sorts = true, first = "down", cell = ProfitCell,
      about = "What it cost you, then the profit after the guild's fees: gold made, red lost; green waiting on the market (at its listed price), grey not listed (at the Fair Price)." },
    { id = "percent", header = "%", sorts = true, first = "down", cell = PercentCell,
      about = "That profit as a share of what it cost, in the same colours; blank where you did not buy it." },
    { id = "when", header = "When", sorts = true, first = "down", cell = WhenCell,
      about = "How long ago its latest step was: bought, listed or sold." },
    { id = "guild", kind = "words", header = "Guild", sorts = true, first = "up", cell = GuildCell,
      about = "The guild of that latest step." },
  },
  sort = { column = "when", order = "down" },
  filters = {
    { id = "show", kind = "choice", default = "all", title = "Show", options = {
      { id = "all", label = "All Trades" }, { id = "purchases", label = "Purchases" }, { id = "sales", label = "Sales" },
      { id = "listings", label = "Listings" }, { id = "cancelled", label = "Cancelled" } },
      about = "Which of your trades show. All Trades: everything you bought, listed or sold. Purchases: what you bought. Sales: what you sold. Listings: what you have on the market now. Cancelled: listings you took down." },
    { id = "when", kind = "choice", label = "When", default = "any", options = {
      { id = "any", label = "Any Time" }, { id = "day", label = "Last 24 Hours" }, { id = "days3", label = "Last 3 Days" },
      { id = "days7", label = "Last 7 Days" }, { id = "days30", label = "Last 30 Days" } },
      about = "Shows only trades whose latest step (bought, listed or sold) was within that long." },
    Views.SEARCH,
  },
  read = TradesReading.Start,
  empty = Empty,
  reading = TEXTS.reading,
  beside = Beside,
  words = Words,
  get = Get,
  left = TradesReading.Left,
})

local function AgainNow()
  local place = Shell.Place()
  if place and place.view == "trades" then
    Shell.Again()
  end
end

local again = Events.Timer("trades: read again", AgainNow)
local function Changed()
  local place = Shell.Place()
  if place and place.view == "trades" then
    again(0)
  end
end

Signal.On(Trades.KEPT, Changed)
Signal.On("own listings read", Changed)
Signal.On("read ended", Changed)
Signal.On("own listing cancelled", Changed)

GM.TradesView = TradesView
