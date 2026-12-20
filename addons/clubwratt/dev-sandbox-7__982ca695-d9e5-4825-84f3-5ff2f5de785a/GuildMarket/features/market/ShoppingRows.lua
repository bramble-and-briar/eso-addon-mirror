-- ShoppingRows: the Market's rows while its Shopping List tick is on: one row for each item of the active Shopping
-- List that a scan, a search or a sale has shown (ShoppingList.Items), whether a listing of it stands now or not, in
-- the list's order; with words, only the items whose name holds every word (Names.Match). The other filters are not
-- applied (the tick is alone: ui/Views.lua). A row is the item's number, as a Market row is. Its figures are the
-- item's own (Figures.Of) made as the row is worded, into one record of the reading's columns at slot 1, so the
-- Market words it with the cells it words a reading's row with; nothing is kept for a row.
--
--   Rows.Read(rows, words, sort, order) -> n, entries, unknown   hands the table the rows; n of them, of the
--                                 list's entries, of which `unknown` meet no item yet; in the order of the
--                                 Market's column `sort` ("name": by name, MarketByName; another that has a figure:
--                                 that figure, as the Market's reading orders by it, MarketByFigure), "up" or
--                                 "down"; else in the list's order
--   Rows.Holds(item)              true where a row handed over at the last Read is of that item
--   Rows.Of(item, now) -> R       the record of one row: R.<column>[1] for the columns of Readings.Market (kind,
--                                 level, quality, each, stack, total, trader, ends, seller, price, conf, margin,
--                                 percent, deal, frame, tier, count, put, seenAt), the listing that stands for the
--                                 item where one stands, zeros for the listing's own where none does (its kind then
--                                 the item's first, to name it by). The same
--                                 table at every call, filled anew (Figures.Of keeps its own memo of the item)
local GM = GuildMarket
local Names = GM.Names
local Figures = GM.Figures
local ShoppingList = GM.ShoppingList
local Items = GM.Items
local Clock = GM.Clock
local ByName = GM.MarketByName
local ByFigure = GM.MarketByFigure

local Rows = {}

local COLUMNS = { kind = "repKind", level = "level", quality = "quality", each = "repEach", stack = "repStack",
  total = "repTotal", trader = "repTrader", ends = "repEnds", seller = "repSeller", price = "price", conf = "conf",
  margin = "margin", percent = "percent", deal = "deal", frame = "frame", tier = "tier", count = "count", put = "put",
  seenAt = "seenAt" }

local listed = {}               -- the items of the list a scan has shown, by place: Read's scratch
local held = {}                 -- by item: true where a row of the last Read is of it
local matched, isMatch = {}, {} -- scratch of a Read with words
local R = {}
for column in pairs(COLUMNS) do
  R[column] = { 0 }
end

local function Level(item)
  return Figures.Of(item, Clock.Seconds()).level
end

-- By the Market's column, the figure an item is ordered by, as the reading's (engine/Readings' ValueOf); those of
-- its listing only where one stands (nil: it has none).
local function Figure(field, listing, sign)
  return function(item)
    local F = Figures.Of(item, Clock.Seconds())
    return (not listing or F.has == 1) and (sign or 1) * F[field] or nil
  end
end

local SORTS = { conf = Figure("conf"), count = Figure("count"), sells = Figure("sortSales"),
  age = Figure("put", true, -1), price = Figure("repEach", true), profit = Figure("margin", true),
  percent = Figure("percent", true), seen = Figure("seenAt", true) }

function Rows.Read(rows, words, sort, order)
  for item in pairs(held) do
    held[item] = nil
  end
  for item in pairs(isMatch) do
    isMatch[item] = nil
  end
  local filtered = words ~= nil and words ~= ""
  if filtered then
    for i = 1, Names.Match(words, matched) do
      isMatch[matched[i]] = true
    end
  end
  local count, entries, unknown = ShoppingList.Items(listed)
  local n = 0
  for i = 1, count do
    local item = listed[i]
    if not filtered or isMatch[item] then
      held[item] = true
      n = n + 1
      listed[n] = item          -- (n is never past i: the list is narrowed in place)
    end
  end
  for i = #listed, n + 1, -1 do
    listed[i] = nil
  end
  if sort == "name" then
    ByName.Sort(listed, n, order == "down", Items.Name, Level)
  elseif SORTS[sort] then
    ByFigure.Sort(listed, n, order ~= "up", SORTS[sort])
  end
  for i = 1, n do
    rows:Add(listed[i])
  end
  return n, entries, unknown
end

function Rows.Holds(item)
  return held[item] == true
end

function Rows.Of(item, now)
  local F = Figures.Of(item, now)
  for column, field in pairs(COLUMNS) do
    R[column][1] = F[field]
  end
  if F.repKind == 0 then
    R.kind[1] = 1               -- no listing stands: the item's first kind names it (its name's colour, its card)
  end
  R.now = now                   -- (the clock its cells read, as a reading's holder's)
  return R
end

GM.ShoppingRows = Rows
