-- GuildSalesLedgerTableUtils.lua: the wide screen's columns, orders and cuts (pure).
--
-- The wide screen is one table for every view: a name and up to MAX_COLUMNS figures a row. A view
-- says what its columns are; a row of any view becomes an entry (TableUtils.Entry) holding the
-- value of each column, which is what the table is ordered by, and the text of a cell is made
-- from that value when the row comes into sight.
local GSL = GuildSalesLedger
local QueryUtils = GSL.QueryUtils
local BrowseUtils = GSL.BrowseUtils
local FinderUtils = GSL.FinderUtils
local DealsUtils = GSL.DealsUtils

local TableUtils = {}

TableUtils.MAX_COLUMNS = 8      -- figure columns the screen's row has; a view uses some of them
-- Rows the table holds at once. The table draws only the rows in sight, so this bounds the
-- entries held while the screen is open, not what a frame costs.
TableUtils.MAX_ROWS = 1000
-- The Market's rows: fewer, since each is a row of twenty figures made anew at every tick, word
-- and order, and a thousand of them were megabytes a reading that the console gives back slowly.
-- The header says how many match.
TableUtils.MAX_TRADE_ROWS = 300
TableUtils.NAME = 0             -- the name column's number, for an order
-- The views the shoulders step through. The market is one table ("trade": deals, fast sellers,
-- scalp candidates and everything else listed, an item a row), beside what sold and the scans
-- themselves. The three views it takes the place of (deals, listings, the market by price band)
-- are stepped through, in its place, only with the Old views setting on, until the one table is
-- proven in play.
TableUtils.VIEWS = { "items", "sales", "deals", "listings", "market", "scans", "trade" }      -- every view there is
TableUtils.OLD_VIEWS = { "items", "sales", "deals", "listings", "market", "scans" }
-- (0.28.0, the user, 2026-12-06: "In settings just have one page: just the market. Don't need to
-- have deals. I don't know what ledger even is, so remove that ... Scans is useful so keep
-- that": the Market and the scans are what the shoulders step through; what the guilds sold as
-- views of its own (items, sales) is with the old views, behind the same setting. One item's
-- sales are opened from its row as before.)
TableUtils.NEW_VIEWS = { "trade", "scans" }
TableUtils.NEW_VIEW = { trade = true, scans = true }
TableUtils.OLD_VIEW = { deals = true, listings = true, market = true }

local function Lower(text)
    return string.lower(tostring(text or ""))
end

---@param value number|nil
---@return string
local function Count(value)
    return value and QueryUtils.Number(value) or ""
end

---A price in a cell: whole to a million, three figures above, so a column 105 wide holds it.
---@param value number|nil
---@return string "342", "68,400", "1.25M"
function TableUtils.Gold(value)
    if not value then
        return ""
    end
    if value >= 1000000 then
        return string.format("%.2fM", value / 1000000)
    end
    return QueryUtils.Each(value)
end

local function Ago(value, _row, ctx)
    if not value or value <= 0 then
        return ""
    end
    return (string.gsub(QueryUtils.Ago(ctx.now - value), " ago$", ""))
end

local function Text(_value, _row, _ctx, shown)
    return shown or ""
end

-- A column: its header, its width in the table, whether the first press on its header puts the
-- highest first, what a row is worth in it (the order) and how that reads in a cell. `shown`
-- gives a text column the words to show where the value is their lower case, for the order.
-- `gold`: the cell is in the deals' colour; `warn(row)`: the cell is in WARN_COLOR where true.
-- `accent(row, value, ctx)`: the cell in an accent where it names one (0.30.0; the user,
-- 2026-12-06: "suggestions for where to use green, blue, and purple accent colors ... White is a
-- good default"). The three are the game's item qualities, a ladder every player reads: green
-- good, blue better, purple best (the table paints them in the game's own colours). "dim" is
-- grey: what counts for less (a loss, a sighting over a day old).
TableUtils.WARN_COLOR = { 1, 0.6, 0.2 }
TableUtils.ACCENT_QUALITY = { green = 2, blue = 3, purple = 4 }
TableUtils.ACCENT_COLOR = { green = { 0.18, 0.77, 0.05 }, blue = { 0.23, 0.57, 1 }, purple = { 0.63, 0.18, 0.97 }, dim = { 0.6, 0.6, 0.6 } }
TableUtils.FRESH_S, TableUtils.STALE_S = 30 * 60, 24 * 3600

---The return of a row as a rung: a fifth of its price green, half blue, as much again purple; a loss dim.
---@param percent number|nil
---@return string|nil
function TableUtils.ReturnAccent(percent)
    if not percent then
        return nil
    elseif percent >= 100 then
        return "purple"
    elseif percent >= 50 then
        return "blue"
    elseif percent >= 20 then
        return "green"
    elseif percent < 0 then
        return "dim"
    end
    return nil
end

---When a row was seen as an accent: inside half an hour green (it is there), over a day dim.
---@param seen integer|nil
---@param now integer
---@return string|nil
function TableUtils.SeenAccent(seen, now)
    if not seen or seen <= 0 then
        return nil
    elseif now - seen <= TableUtils.FRESH_S then
        return "green"
    elseif now - seen > TableUtils.STALE_S then
        return "dim"
    end
    return nil
end
TableUtils.COLUMNS_VERSION = 2      -- the one table's columns as of 0.27.0 (TableUtils.Normalize)
-- After a deal's average, in grey: whose average it is.
TableUtils.FROM_TSC = " |c9A9A9ATSC|r"
TableUtils.FROM_GUILD = " |c9A9A9Aguild|r"
TableUtils.FROM_LISTED = " |c9A9A9Alisted|r"
local QTY = { label = "Qty", width = 60, down = true, value = function(row) return row.stack end, text = Count }
local EACH = { label = "Each", width = 105, down = false, value = function(row) return row.price / math.max(1, row.stack) end, text = TableUtils.Gold }
local PRICE = { label = "Price", width = 105, down = false, value = function(row) return row.price end, text = TableUtils.Gold }
-- The place its store was scanned in comes first ("Mournhold - Kiosk Kings"): it is where to go,
-- it is what a cell this wide keeps of a long name, and ordered by it a list is a route.
-- How long a listing has been up: a listing runs 30 days, so its end says when it began. The
-- first press puts the newest first.
local AGE = {
    label = "Age", width = 65, down = true,
    value = function(row) return row.expiry and FinderUtils.ListedAt(row.expiry) or nil end,
    text = function(value, _row, ctx)
        return value and (string.gsub(QueryUtils.Ago(math.max(0, ctx.now - value)), " ago$", "")) or ""
    end,
}
-- (The old views' column: the place first, then the guild.)
local TRADER = {
    label = "Trader", width = 180, down = false,
    value = function(row, ctx) return Lower(ctx.traderLabel(row.trader)) end,
    shown = function(row, ctx) return ctx.traderLabel(row.trader) end,
    text = Text,
}
-- The columns of the views in use are one set of words (the user, 2026-12-05: "all the columns,
-- no matter what the view is, I think, should be pretty much the same ... I don't care who the
-- seller is. I don't care about the actual city that it's in. I just care about the guild"):
--   Listed / Qty    how many
--   Lowest / Each   the price for one (the Market's with what the item goes for after it)
--   Price           a stack's
--   Profit, %       what it leaves sold at what the item goes for, and that against its price
--   Sells           how fast the item sells
--   Seen / Sold     when its trader was last scanned; when it was sold
--   Guild           the guild whose trader it is (the place is in the words beside the row)
-- What a column no longer holds is in the words beside the row.
local GUILD = {
    label = "Guild", width = 220, down = false,
    value = function(row, ctx) return Lower(ctx.traderName(row.trader)) end,
    shown = function(row, ctx) return ctx.traderName(row.trader) end,
    text = Text,
}
local function Short(value, _row, ctx)
    return value and (string.gsub(QueryUtils.Ago(math.max(0, ctx.now - value)), " ago$", "")) or ""
end
local function Percent(value)
    return value and (QueryUtils.Number(value) .. "%") or ""
end

local function ItemFigure(mode)
    return function(position, ctx)
        return QueryUtils.ItemFigure(mode, ctx.totals, position)
    end
end

---@class GuildSalesLedgerTableView
---@field noun string what a row is, for the count
---@field name integer the name column's width
---@field columns table[] the figure columns, left to right
---@field column integer the column the view is ordered by when first shown (TableUtils.NAME for the name)
---@field down boolean highest first

---@type table<string, GuildSalesLedgerTableView>
TableUtils.VIEW = {
    items = {
        noun = "item", name = 360, column = 1, down = true,
        columns = {
            { label = "Units", width = 80, down = true, value = ItemFigure("units"), text = Count },
            { label = "Sales", width = 70, down = true, value = ItemFigure("sales"), text = Count },
            { label = "Gold", width = 110, down = true, value = ItemFigure("gold"), text = TableUtils.Gold },
            { label = "Average", width = 105, down = true, value = ItemFigure("average"), text = TableUtils.Gold },
            { label = "Lowest", width = 105, down = false, value = function(position, ctx) return ctx.totals.lo[position] end, text = TableUtils.Gold },
            { label = "Highest", width = 105, down = true, value = function(position, ctx) return ctx.totals.hi[position] end, text = TableUtils.Gold },
            { label = "Last Sold", width = 100, down = true, value = ItemFigure("recent"), text = Ago },
        },
    },
    sales = {
        noun = "sale", name = 420, column = 4, down = true,
        columns = {
            { label = "Qty", width = 60, down = true, value = function(sale) return sale[2] end, text = Count },
            { label = "Each", width = 110, down = true, value = function(sale) return sale[3] / math.max(1, sale[2]) end, text = TableUtils.Gold },
            { label = "Price", width = 110, down = true, value = function(sale) return sale[3] end, text = TableUtils.Gold },
            { label = "Sold", width = 100, down = true, value = function(sale) return sale[4] end, text = Ago },
            -- A listing that went between scans is a row here too (Finder.GoneSales): its trader
            -- in the guild's place, and what was seen of its going (GoneUtils.Word).
            {
                label = "Guild", width = 230, down = false,
                value = function(sale, ctx) return Lower(sale.gone and sale.traderName or ctx.guildName(sale[6])) end,
                shown = function(sale, ctx)
                    if sale.gone then
                        return GSL.Fmt("%s (%s)", sale.traderName, GSL.GoneUtils.Word(sale.gone))
                    end
                    return ctx.guildName(sale[6]) .. (sale[5] == 1 and " (yours)" or "")
                end,
                text = Text,
            },
        },
    },
    -- A deal: what it costs for one, what it would sell at for one and whose figure that is (TSC's
    -- average, the guilds' own, or the cheapest other listing where the item is crowded:
    -- FinderUtils.SetAgainstOthers), what it leaves, how long it has been up and how many other
    -- listings of the item the scans hold. The price of the stack is in the tooltip.
    deals = {
        noun = "deal", name = 300, column = 6, down = true,
        columns = {
            { label = "Qty", width = 55, down = true, value = function(row) return row.stack end, text = Count },
            AGE,
            { label = "Each", width = 100, down = false, value = function(row) return row.price / math.max(1, row.stack) end, text = TableUtils.Gold },
            {
                label = "Resale", width = 145, down = true, value = function(row) return row.average end,
                text = function(value, row)
                    return value and (TableUtils.Gold(value) .. (row.fromListed and TableUtils.FROM_LISTED or row.fromGuild and TableUtils.FROM_GUILD or TableUtils.FROM_TSC)) or ""
                end,
            },
            { label = "Profit", width = 95, down = true, gold = true, value = function(row) return row.margin end, text = function(value) return value and DealsUtils.Signed(value) or "" end },
            {
                label = "%", width = 70, down = true, gold = true,     -- the return; "Return" did not fit its header
                value = function(row) return row.margin / math.max(1, row.price) end,
                text = function(value) return value and string.format("%d%%", math.floor(value * 100 + 0.5)) or "" end,
            },
            -- The other listings of the item in every scan; in orange where enough of them ask less than the average.
            {
                label = "Others", width = 65, down = false, value = function(row) return row.others end, text = Count,
                warn = function(row) return (row.othersUnder or 0) >= FinderUtils.CROWD end,
            },
            {
                label = "Trader", width = 165, down = false,
                value = function(row, ctx) return Lower(ctx.traderLabel(row.trader)) end,
                shown = function(row, ctx) return ctx.traderLabel(row.trader) end,
                text = Text,
            },
        },
    },
    listings = {
        noun = "listing", name = 380, column = 2, down = false,
        columns = {
            QTY, EACH, PRICE,
            AGE,
            {
                label = "Seller", width = 180, down = false,
                value = function(row, ctx) return Lower(ctx.sellerName(row)) end,
                shown = function(row, ctx) return ctx.sellerName(row) end,
                text = Text,
            },
            TRADER,
        },
    },
    market = {
        noun = "item", name = 420, column = 1, down = false,
        columns = {
            { label = "Listed", width = 80, down = false, value = function(row) return row.count end, text = Count },
            { label = "Units", width = 80, down = true, value = function(row) return row.units end, text = Count },
            { label = "Lowest", width = 110, down = false, value = function(row) return row.lo end, text = TableUtils.Gold },
            { label = "Average", width = 110, down = true, value = function(row) return row.avg end, text = TableUtils.Gold },
            { label = "Highest", width = 110, down = true, value = function(row) return row.hi end, text = TableUtils.Gold },
            { label = "Traders", width = 90, down = false, value = function(row) return row.traders end, text = Count },
            -- How long the listing up the longest has been up: an item that sits.
            {
                label = "Oldest", width = 75, down = false, value = function(row) return row.soonest and FinderUtils.ListedAt(row.soonest) or nil end,
                text = function(value, _row, ctx) return value and (string.gsub(QueryUtils.Ago(math.max(0, ctx.now - value)), " ago$", "")) or "" end,
            },
        },
    },
    -- The trader scans kept: a row is { guildId, name, record, own, resumePage, bytes } (Scan.Rows).
    scans = {
        noun = "trader", name = 270, column = 5, down = true,
        columns = {
            { label = "Listings", width = 90, down = true, value = function(row) return row.record.n end, text = Count },
            -- Where the store stood when it was scanned (a guild's store moves with the week's bids). Pages are in the tooltip.
            { label = "Where", width = 195, down = false, value = function(row) return Lower(row.where) end, shown = function(row) return row.where or "" end, text = Text },
            { label = "Items", width = 80, down = true, value = function(row) return #row.record.items end, text = Count },
            { label = "Sellers", width = 80, down = true, value = function(row) return #row.record.sellers end, text = Count },
            { label = "Scanned", width = 100, down = true, value = function(row) return row.record.at end, text = Ago },
            {
                label = "State", width = 190, down = false,
                value = function(row) return Lower(GSL.ScanUtils.StateText(row.record, row.resumePage)) end,
                shown = function(row) return GSL.ScanUtils.StateText(row.record, row.resumePage) end,
                text = Text,
                warn = function(row) return not row.record.done end,
            },
            { label = "MB", width = 70, down = true, value = function(row) return row.bytes end, text = function(value) return value and string.format("%.2f", value / (1024 * 1024)) or "" end },
        },
    },
}
-- The one table: an item of the scans a row (Finder.Trade). Its columns in FinderUtils.TRADE_SORTS'
-- order, since a header pressed asks the index for the items best by it. Gold marks what kind
-- an item is: its profit where a listing of it is a deal, its sales where it is a fast seller,
-- how many are listed where it is one to buy up.
TableUtils.VIEW.trade = {
    noun = "item", name = 370, column = 5, down = true,
    columns = {
        -- Gold where it is one to buy up: few enough listed (what they all cost is in the words beside the row).
        { label = "Listed", width = 80, down = false, value = function(row) return row.count end, text = Count, goldIf = function(row) return row.scalp == true end },
        -- The lowest price over what the item goes for, in one cell (the user, 2026-12-05: "you
        -- could honestly combine lowest and goes for, so it's just lowest and then a divided-by
        -- sign, and then the goes for is a denominator"). Ordered by the lowest price.
        -- Where its cheapest listing is a stack, how many it is of, after the price for one
        -- (0.30.0; the user, 2026-12-06: "should include a multiplier symbol if it's like a
        -- stack. For example: 500 x 200 /, and then have the goes-for amount").
        {
            label = "Lowest / Goes For", width = 260, down = false, value = function(row) return row.lo end,
            text = function(value, row)
                if not value then
                    return ""
                end
                local lowest = TableUtils.Gold(value)
                if (row.loStack or 1) > 1 then
                    lowest = GSL.Fmt("%s x %s", lowest, QueryUtils.Number(row.loStack))
                end
                return row.est and GSL.Fmt("%s / %s", lowest, TableUtils.Gold(row.est)) or lowest
            end,
        },
        -- Every item has both where its lowest price and what it goes for are known, a loss as
        -- well as a profit (Finder's ResaleOf: the fee and the trader's cut, 8% together, come
        -- off what it goes for). Profit: what a deal's listing leaves, in gold; else what one
        -- bought at the lowest would. %: the Lowest column against Goes For, for every row.
        {
            label = "Profit", width = 105, down = true, value = function(row) return row.deal and row.deal.margin or row.profit end,
            text = function(value) return value and DealsUtils.Signed(math.floor(value + 0.5)) or "" end, goldIf = function(row) return row.deal ~= nil end,
        },
        { label = "%", width = 75, down = true, value = function(row) return row.percent end, text = Percent, accent = function(row) return TableUtils.ReturnAccent(row.percent) end },
        -- How fast it sells (DealsUtils.Tier: two or more sales known inside a day, a week, two
        -- weeks, four). Its order is the one deals are worth having in: the fastest first, and
        -- among those the highest return (Finder's TRADE_VALUE.sales). The table opens in it.
        -- (Its accent is the pace: inside a day purple, a week blue, two weeks green. Through 0.29.0 a week or better was gold.)
        { label = "Sells", width = 80, down = true, value = function(row) return row.rank end, text = function(_value, row) return DealsUtils.TIER_LABELS[row.tier or 0] end,
            -- (A fast seller by its count whose pace has no accent keeps the gold it had: found in review, 2026-12-06.)
            goldIf = function(row) return row.fast == true and TableUtils.TIER_ACCENT[row.tier or 0] == nil end,
            accent = function(row) return TableUtils.TIER_ACCENT[row.tier or 0] end },
        -- (How long its oldest listing has been up is in the words beside the row: "Oldest".)
        -- When the newest scan that lists it was made (the user, 2026-12-05: "when we complete a
        -- scan, the column for when it was seen should always be just now"). Until 0.24.0 an
        -- item with a deal had the age of its deal's scan here; that is in the words beside the
        -- row now. The newest first.
        -- From 0.30.0 it is when the item's cheapest listing was seen (Finder's SeenOf).
        { label = "Seen", width = 110, down = true, value = function(row) return row.seen end, text = Short, accent = function(row, value, ctx) return TableUtils.SeenAccent(value, ctx.now) end },
    },
}
TableUtils.TIER_ACCENT = { [2] = "green", [3] = "blue", [4] = "purple" }
-- One item's sales are the sales' columns.
TableUtils.VIEW.itemSales = TableUtils.VIEW.sales
-- One item's listings over every scan, the cheapest for one first: where it is, what each asks,
-- and what each would leave bought and sold on at the average (in the deals' colour where that
-- makes it a deal: FinderUtils.JudgeListed).
TableUtils.VIEW.itemListings = {
    noun = "listing", name = 290, column = 2, down = false,
    columns = {
        QTY, EACH, PRICE,
        {
            label = "Profit", width = 105, down = true, value = function(row) return row.margin end,
            text = function(value) return value and DealsUtils.Signed(value) or "" end,
            goldIf = function(row) return row.deal == true end,
        },
        -- What it leaves against what it costs (the user, 2026-12-05: "percent should show when
        -- I'm looking at where it's listed everywhere").
        {
            label = "%", width = 75, down = true, value = function(row) return row.margin and math.floor(row.margin / math.max(1, row.price) * 100 + 0.5) or nil end,
            text = Percent, accent = function(_row, value) return TableUtils.ReturnAccent(value) end,
        },
        -- When its trader was last scanned: how far the listing can be trusted to be there.
        -- (A listing a scan under way has passed, Finder.LiveListings: when its page was read.)
        { label = "Seen", width = 110, down = true, value = function(row, ctx) return row.seenAt or ctx.scannedAt(row.trader) end, text = Short, accent = function(_row, value, ctx) return TableUtils.SeenAccent(value, ctx.now) end },
        -- (Its seller, the place its trader stands in and how long it has been up are in the words beside the row.)
        GUILD,
    },
}

-- The readings that hold only their best rows (sales, listings) are asked for the rows of an
-- order: a column and a direction that such an order answers to. Any other order of those two
-- views puts the rows in hand in order, which the count says are not all.
local READ_SORTS = {
    sales = { [1] = { down = "quantity" }, [2] = { down = "unitHigh", up = "unitLow" }, [3] = { down = "price" }, [4] = { down = "newest" } },
    listings = { [1] = { down = "quantity" }, [2] = { up = "unitLow" }, [3] = { up = "priceLow" } },
}
READ_SORTS.itemSales = READ_SORTS.sales

---@param view string
---@param column integer
---@param down boolean
---@return string|nil mode the reading's order for it, where it has one
function TableUtils.ReadSort(view, column, down)
    local byColumn = READ_SORTS[view] and READ_SORTS[view][column]
    return byColumn and (down and byColumn.down or (not down) and byColumn.up or nil) or nil
end

---@param view string
---@return integer column, boolean down the order a view is first shown in
function TableUtils.DefaultSort(view)
    local spec = TableUtils.VIEW[view]
    return spec.column, spec.down
end

---Put what the options hold of the table's orders back to a default where it is unknown.
---@param options table changed in place: options.tableSort[view] = { column, down }
function TableUtils.Normalize(options)
    local saved = type(options.tableSort) == "table" and options.tableSort or {}
    -- The one table had eight columns through 0.25.0 (Goes For and Oldest among them): the
    -- column a saved order names is found among the six, once.
    if options.tableColumns ~= TableUtils.COLUMNS_VERSION then
        local was = type(saved.trade) == "table" and tonumber(saved.trade[1]) or nil
        local now = was and ({ 1, 2, 2, 3, 4, 5, TableUtils.VIEW.trade.column, 6 })[was] or nil
        if now then
            saved.trade = { now, was == 7 and TableUtils.VIEW.trade.down or saved.trade[2] }
        end
        options.tableColumns = TableUtils.COLUMNS_VERSION
    end
    local sorts = {}
    for _, view in ipairs(TableUtils.VIEWS) do
        local spec, sort = TableUtils.VIEW[view], saved[view]
        local column = type(sort) == "table" and tonumber(sort[1]) or nil
        if column and column == math.floor(column) and column >= TableUtils.NAME and column <= #spec.columns and type(sort[2]) == "boolean" then
            sorts[view] = { column, sort[2] }
        else
            sorts[view] = { spec.column, spec.down }
        end
    end
    options.tableSort = sorts
end

---The Market as a scan puts it up over its trader: the deals, and no other tick, band or
---category (the user, 2026-12-06: "When scanning a trader and new deals come in, I'm thinking
---that just that market page that opens should be set to cleared filters except for deals, and
---that's it"). A table of its own, so the ticks the Market was left with elsewhere stand. Its
---orders are the saved ones themselves (tableSort is shared): a column ordered by there is the
---order everywhere, as it is from any other page. An order is no filter.
---@param saved table the screen's options (Browse.Options)
---@return table options for that page alone: a tick, a price or a category changed on it is not saved
function TableUtils.DealsOnly(saved)
    local options = {}
    for name, value in pairs(saved) do
        options[name] = value
    end
    options.view, options.kinds, options.prices, options.categories = "trade", { "deal" }, {}, {}
    options.seenWithin = nil
    return options
end

-- The tabs over the table's title: where the table is, in white capitals, and beside it the views
-- a button goes to, each after its button (the user, 2026-12-06: "the tabs should be clear at the
-- top somehow").
-- (The view on show in the colour of the game's titles and column names, 0.30.0; the user,
-- 2026-12-06: "Where it does say market at the top of the screen ... It's just plain white. It'd
-- be good if it's that same beige color title that's used". The title's own place has the filters.)
local TAB_ON, TAB_OFF, TAB_GAP = "C5C29E", "9A9A9A", "      "

---@param tabs table[] { label, on (the view on show), key (the button that goes there: its markup or name; nil where none does), after (the button stands after the name: a tab to the right) }
---@return string
function TableUtils.TabsText(tabs)
    local words = {}
    for _, tab in ipairs(tabs) do
        if tab.on then
            words[#words + 1] = string.format("|c%s%s|r", TAB_ON, string.upper(tab.label))
        elseif tab.after then
            words[#words + 1] = string.format("|c%s%s|r%s", TAB_OFF, tab.label, tab.key and (" " .. tab.key) or "")
        else
            words[#words + 1] = string.format("%s|c%s%s|r", tab.key and (tab.key .. " ") or "", TAB_OFF, tab.label)
        end
    end
    return table.concat(words, TAB_GAP)
end

---The Market and the scans as the two tabs they are (0.30.0; the user, 2026-12-06: "the very top
---bar ... is only supposed to show what tab you're on ... there are only two screens: L1 and R1 to
---tab between scans and market. You should only show those buttons if they can actually tab
---there, and they should be on the proper side. L1 should be on the left side of whatever is on
---the left. R1 should be to the right side of whatever text is to the right. I believe market
---should be the first tab, and scan should be the right tab"). A tab left of where the table is
---has the left shoulder before its name, one right of it the right shoulder after; the ends do
---not join. One item's listings or sales are a view over a tab, not a tab: opened from a row of
---the Market the Market is the tab still. Opened from a row of a trader's own results the table
---is on neither, and each shoulder goes to its end.
---@param view string|nil the tab on show; nil (or no tab's name): the table is on neither
---@param labels table<string, string>
---@param keys table { left, right } the shoulders' markup or names
---@return table[] TableUtils.TabsText's
function TableUtils.TwoTabs(view, labels, keys)
    local views = TableUtils.NEW_VIEWS
    local at = nil
    for index, name in ipairs(views) do
        if name == view then
            at = index
        end
    end
    local tabs = {}
    for index, name in ipairs(views) do
        local key, after = nil, index > 1
        if not at then
            key = (index == 1 and keys.left) or (index == #views and keys.right) or nil
        elseif index == at - 1 then
            key, after = keys.left, false
        elseif index == at + 1 then
            key, after = keys.right, true
        end
        tabs[#tabs + 1] = { label = labels[name], on = index == at, key = key, after = after }
    end
    return tabs
end

---The tab a shoulder goes to from one of the two; the ends do not join.
---@param view string|nil the tab on show; nil (or no tab's name): the table is on neither, and each shoulder goes to its end
---@param step integer -1 the left shoulder, 1 the right
---@return string|nil nil where that shoulder has nowhere to go
function TableUtils.StepTab(view, step)
    local views = TableUtils.NEW_VIEWS
    for index, name in ipairs(views) do
        if name == view then
            return views[index + step]
        end
    end
    return step < 0 and views[1] or views[#views]
end

---The views of a ring as tabs: the one on show, the next after the right shoulder, the one
---before after the left one (left out where it is the next as well: a ring of two).
---@param view string the view on show
---@param old boolean|nil the Old views setting
---@param labels table<string, string> a view's name on the screen
---@param keys table { left, right } the shoulders' markup or names
---@return table[] TableUtils.TabsText's
function TableUtils.ViewTabs(view, old, labels, keys)
    local views = old and TableUtils.OLD_VIEWS or TableUtils.NEW_VIEWS
    local next, before = TableUtils.StepView(view, 1, old), TableUtils.StepView(view, -1, old)
    local tabs = {}
    for _, name in ipairs(views) do
        local key = nil
        if name ~= view then
            key = name == next and keys.right or (name == before and keys.left) or nil
        end
        tabs[#tabs + 1] = { label = labels[name], on = name == view, key = key }
    end
    return tabs
end

---@param view string
---@param step integer 1 for the next view, -1 for the one before
---@param old boolean|nil the Old views setting: the three views the one table took the place of, and not it
---@return string
function TableUtils.StepView(view, step, old)
    local views = old and TableUtils.OLD_VIEWS or TableUtils.NEW_VIEWS
    for index, name in ipairs(views) do
        if name == view then
            return views[(index - 1 + step) % #views + 1]
        end
    end
    return views[1]
end

---A row of any view as the table holds it.
---@param view string
---@param row any the view's row: an item's position, a sale, a listing, an item of the market
---@param index integer where the reading had it, for rows that are otherwise equal
---@param ctx table { now, totals, item(position) -> key, quality, name; traderName(id); guildName(id); sellerName(row) }
---@return table entry { row, index, name, lower, quality, key, v = values by column, shown = words by column }
function TableUtils.Entry(view, row, index, ctx)
    local spec = TableUtils.VIEW[view]
    local key, quality, name
    if view == "items" then
        key, quality, name = ctx.item(row)
    elseif (view == "sales" or view == "itemSales") and row.gone then
        key, quality, name = row.key, row.quality, row.name     -- a listing that went: no item of the ledger's
    elseif view == "sales" or view == "itemSales" then
        key, quality, name = ctx.item(row[1])
    else
        key, quality, name = row.key, row.quality, row.name
    end
    name = tostring(name or "")
    local entry = { row = row, index = index, name = name, lower = string.lower(name), quality = quality or 1, key = key, v = {}, shown = nil }
    for number, column in ipairs(spec.columns) do
        entry.v[number] = column.value(row, ctx)
        if column.shown then
            entry.shown = entry.shown or {}
            entry.shown[number] = column.shown(row, ctx)
        end
    end
    return entry
end

---@param view string
---@param entry table
---@param number integer the column
---@param ctx table
---@return string the cell's text
function TableUtils.Cell(view, entry, number, ctx)
    local column = TableUtils.VIEW[view].columns[number]
    if not column then
        return ""
    end
    return column.text(entry.v[number], entry.row, ctx, entry.shown and entry.shown[number]) or ""
end

---Whether a row is among those a view shows: a deal of the category and trader, an item of the
---market at the trader, either with every word of the search in its name. The other views are
---cut by their reading. A trader of the scans' table matches by its name.
---@param view string
---@param entry table
---@param cut table { category: string|nil, traderId: integer|nil, words: string[]|nil }
---@return boolean
function TableUtils.Matches(view, entry, cut)
    local row = entry.row
    if view == "trade" then
        return true     -- cut by its reading: the index is asked with the ticks and the words
    end
    if view == "deals" then
        if cut.category and cut.category ~= "all" and row.category ~= cut.category then
            return false
        end
        -- The categories ticked; none ticked is every one. Fast Sellers ticked: those alone.
        if cut.categories and next(cut.categories) ~= nil and not cut.categories[row.category] then
            return false
        end
        if cut.fast and not row.fast then
            return false
        end
        if cut.traderId and row.trader ~= cut.traderId then
            return false
        end
    elseif view == "market" then
        if cut.traderId and not row.at[cut.traderId] then
            return false
        end
        if cut.categories and next(cut.categories) ~= nil and not cut.categories[row.category] then
            return false
        end
        -- The price bands ticked: the reading holds the one range that spans them.
        if cut.bands and not FinderUtils.InBands(row.avg, cut.bands) then
            return false
        end
    elseif view ~= "scans" then
        return true
    end
    return not cut.words or QueryUtils.NameMatches(entry.lower, cut.words)
end

---Put entries in a column's order. A row with nothing in the column comes last either way; rows
---equal in it go by name, then as the reading had them.
---@param entries table[] changed in place
---@param column integer TableUtils.NAME or a figure column
---@param down boolean highest first
function TableUtils.Sort(entries, column, down)
    table.sort(entries, function(a, b)
        local x, y
        if column == TableUtils.NAME then
            x, y = a.lower, b.lower
        else
            x, y = a.v[column], b.v[column]
        end
        if x ~= y then
            if x == nil then
                return false
            elseif y == nil then
                return true
            elseif down then
                return x > y
            end
            return x < y
        end
        if a.lower ~= b.lower then
            return a.lower < b.lower
        end
        return a.index < b.index
    end)
end

---The rows a table shows: the entries that match, in order, the first `limit` of them.
---@param view string
---@param entries table[] every row in hand (left as it is)
---@param cut table
---@param column integer
---@param down boolean
---@param limit integer
---@return table[] shown
---@return integer matched
function TableUtils.Show(view, entries, cut, column, down, limit)
    local matched = {}
    for _, entry in ipairs(entries) do
        if TableUtils.Matches(view, entry, cut) then
            matched[#matched + 1] = entry
        end
    end
    TableUtils.Sort(matched, column, down)
    local total = #matched
    for index = total, limit + 1, -1 do
        matched[index] = nil
    end
    return matched, total
end

---What the right-hand tooltip adds under the item's own, for a row.
---@param text string the row's details as the narrow list words them
---@return string[] lines
function TableUtils.Lines(text)
    local lines = {}
    for line in string.gmatch(tostring(text or "") .. "\n", "(.-)\n") do
        if line ~= "" then
            lines[#lines + 1] = line
        end
    end
    return lines
end

GSL.TableUtils = TableUtils
