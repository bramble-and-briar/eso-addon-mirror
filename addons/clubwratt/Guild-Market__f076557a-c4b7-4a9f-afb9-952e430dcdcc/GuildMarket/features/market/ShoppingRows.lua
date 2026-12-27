-- ShoppingRows: the Market's rows while its Shopping List tick is on: one row for each item of the active Shopping
-- List that a scan, a search or a sale has shown (ShoppingList.Items), whether a listing of it stands now or not, in
-- the list's order. No filter is applied, the words neither (the tick is alone: ui/Views.lua). A row is the item's
-- number, as a Market row is. Its figures are the
-- item's own (Figures.Of) made as the row is worded, into one record of the reading's columns at slot 1, so the
-- Market words it with the cells it words a reading's row with; nothing is kept for a row.
--
--   Rows.Read(rows, sort, order, heading) -> n, entries, unknown   hands the table the rows, under the heading
--                                 row `heading` where one is given and an item stands; n of them, of the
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
--                                 table at every call, filled anew (Figures.Of keeps its own memo of the item). Of a
--                                 heavy item (Readings.Long) what its last making left, made again as its facts move
--                                 (MarketHeavy); nothing until its first
local GM = GuildMarket
local Figures = GM.Figures
local ShoppingList = GM.ShoppingList
local Items = GM.Items
local Clock = GM.Clock
local ByName = GM.MarketByName
local ByFigure = GM.MarketByFigure
local Readings = GM.Readings
local Heavy = GM.MarketHeavy

local Rows = {}

local COLUMNS = { kind = "repKind", level = "level", quality = "quality", each = "repEach", stack = "repStack",
  total = "repTotal", trader = "repTrader", ends = "repEnds", seller = "repSeller", price = "price", conf = "conf",
  margin = "margin", percent = "percent", deal = "deal", frame = "frame", tier = "tier", count = "count", put = "put",
  seenAt = "seenAt" }
local FIELDS = { "sortSales", "has", "now" }      -- (the fields of a making the rows read: these and the columns')
for _, field in pairs(COLUMNS) do
  FIELDS[#FIELDS + 1] = field
end

local listed = {}               -- the items of the list a scan has shown, by place: Read's scratch
local held = {}                 -- by item: true where a row of the last Read is of it
local R = {}
for column in pairs(COLUMNS) do
  R[column] = { 0 }
end

-- The heavy items' last makings, by item: the fields a row reads, and what they rest on.
local kept = {}

local function Keep(item, F)
  local k = kept[item] or {}
  kept[item] = k
  for i = 1, #FIELDS do
    k[FIELDS[i]] = F[FIELDS[i]]
  end
  Heavy.Keep(k, item, F.now)
end

-- The item's figures by the record's names: made now, or a heavy item's kept (nil with none), made again where they are of
-- other facts than now's.
local function Made(item, now)
  if not Readings.Long(item) then
    return Figures.Of(item, now)
  end
  local k = kept[item]
  if not k or not Heavy.Fresh(k, item, now) then
    Heavy.Ask(item, item, Keep)
  end
  return k
end

local function Level(item)
  local F = Made(item, Clock.Seconds())
  return F and F.level or 0
end

-- By the Market's column, the figure an item is ordered by, as the reading's (engine/Readings' ValueOf); those of
-- its listing only where one stands (nil: it has none).
local function Figure(field, listing, sign)
  return function(item)
    local F = Made(item, Clock.Seconds())
    return F and (not listing or F.has == 1) and (sign or 1) * F[field] or nil
  end
end

local SORTS = { conf = Figure("conf"), count = Figure("count"), sells = Figure("sortSales"),
  age = Figure("put", true, -1), price = Figure("repEach", true), profit = Figure("margin", true),
  percent = Figure("percent", true), seen = Figure("seenAt", true) }

function Rows.Read(rows, sort, order, heading)
  for item in pairs(held) do
    held[item] = nil
  end
  local n, entries, unknown = ShoppingList.Items(listed)
  for i = 1, n do
    held[listed[i]] = true
  end
  for i = #listed, n + 1, -1 do
    listed[i] = nil
  end
  if sort == "name" then
    ByName.Sort(listed, n, order == "down", Items.Name, Level)
  elseif SORTS[sort] then
    ByFigure.Sort(listed, n, order ~= "up", SORTS[sort])
  end
  Heavy.Begin(rows)
  if heading and n > 0 then rows:Add(heading) end
  for i = 1, n do
    rows:Add(listed[i])
  end
  return n, entries, unknown
end

function Rows.Holds(item)
  return held[item] == true
end

function Rows.Of(item, now)
  local F = Made(item, now)
  if not F then
    return nil
  end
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
