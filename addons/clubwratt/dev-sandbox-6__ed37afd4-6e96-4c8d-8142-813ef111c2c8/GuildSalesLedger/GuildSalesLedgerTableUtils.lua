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

TableUtils.SCANS_ONE_FRAME_ROWS = 120   -- the Scans' rows laid out in the frame they are read in, at most; more, a frame later (gsl-scans2: TableActions' Screen:Read)
TableUtils.MAX_COLUMNS = 9      -- figure columns the screen's row has; a view uses some of them (9 from the Scans' Top-Up, gsl-scansview; 8 before)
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
TableUtils.NEW_VIEWS = { "trade", "scans", "trades" }
TableUtils.NEW_VIEW = { trade = true, scans = true, trades = true }
-- (gsl-trades, 2026-12-07, card 3: the third tab, Trades, the player's own sales and purchases, to the right of the
-- Scans. The owner, 2026-12-07: "I definitely agree that having a trades screen makes the most sense", which supersedes
-- his ruling of 2026-12-06 that there are only two screens. Through 0.40.3 the tabs were the Market and the Scans. It is
-- no view of the Old views setting's ring, and not in TableUtils.VIEWS: nothing of it is saved.)
TableUtils.OLD_VIEW = { deals = true, listings = true, market = true }

local function Lower(text)
    return string.lower(tostring(text or ""))
end

---@param value number|nil
---@return string
local function Count(value)
    return value and QueryUtils.Number(value) or ""
end

---A price in a cell: the one formatter of gold (QueryUtils.Gold, 2026-12-06, part D; the user,
---2026-12-06: "All the numbers should use the K symbol or the M symbol rather than having comma
---000 or whatever"). Through part C: whole to a million with thousands separators ("68,400"),
---"%.2fM" above.
---@param value number|nil
---@return string "342", "68.4K", "1.25M"; "" for nothing
function TableUtils.Gold(value)
    if not value then
        return ""
    end
    return QueryUtils.Gold(value)
end

local function Ago(value, _row, ctx)
    if not value or value <= 0 then
        return ""
    end
    -- (A cell's time by the one writer, QueryUtils.Span: gsl-same, 2026-12-07; the owner, 2026-12-07: "there should be a focus on consistency: pretty much looking for where values surface in different places, making sure all the values are correct and the same everywhere." Through 0.39.0
    -- each of this file's six time cells cut " ago" off QueryUtils.Ago's words itself.)
    return QueryUtils.Span(ctx.now - value)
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

-- (0.30.0 gave the % column the ladder too: a fifth green, a half blue, as much again purple, a
-- loss grey. Taken out in 0.31.0: the user, 2026-12-06: "Remove the non-gold color from percent
-- profits that was a bad change". It is as it was: gold on a deal where the view says so.)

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
-- The room a row has, and how a column's width is reckoned (the user, 2026-12-06, after 0.33.0: "the
-- column headers should be aligned the same way that their contents are ... the scene column is a little
-- bit cut off with the scroll bar"; "the price column has a lot of space on each side of it, where the
-- other columns are more regimented and normal"):
--   ROW_WIDTH   64 + name + sum(14 + width) of every view: the list's 1,248 (ZO_GAMEPAD_QUADRANT_1_2_3_
--               CONTAINER_WIDTH, esoui/libraries/zo_gamepad/zo_gamepadlayoutconstants.lua:116) less its
--               scroll bar's 16 (ZO_SCROLL_BAR_WIDTH, scrolltemplates.lua:33, anchored to the list's right:
--               scrolltemplates_gamepad.xml:26-28, the rows' Contents end at its left: 33-35) and the 18 of
--               the last header's sort arrow after its text (zo_sortheadergroup.lua:6, 58-59; 16 wide:
--               zo_sortheadergroup.xml). Through 0.33.0 a row had 1,240 and ran 8 into the scroll bar.
--   ARROW_ROOM  the 15 the game ends a right-aligned header's text short of the header, for the arrow
--               (zo_interactivesortfilterlist_gamepad.lua:3, 708-712). A figure's header is its column's
--               width and these 15 (Screen:ApplyView) and starts where the column does (the XML's -1 =
--               14 - 15), so its text ends where the column's contents do: right-aligned both. Through
--               0.33.0 the header was the column's width, its text 15 short of the contents' end, and read
--               as centred over them.
--   PAD         each figure column is the widest text it can show at the row's font (ZoFontGamepad27,
--               header or contents) and PAD, the same for every column, so the room beside each looks
--               alike; the name has the rest. 12 keeps the next header's arrow (2 to 18 past a column's
--               end, 4 into the next) 8 clear of the next column's widest text. Measured with macOS's
--               Futura Condensed Medium at 27, the stand-in the reviewers used for FTN57 (not in the
--               game's source): reports/ui-0331/measure27.out.
TableUtils.ROW_WIDTH = 1214
TableUtils.ARROW_ROOM = 15
TableUtils.PAD = 12
-- The Sales pages' columns (gsl-cols, 2026-12-07: Price, Total, Sold, Guild; through 2026-12-06 N, Each, Price,
-- Sold, Guild, which an options table with no mark was saved by): TableUtils.Normalize carries a saved order once.
TableUtils.SALES_COLUMNS = 2
-- The mark of a trader's Listings' columns (gsl-pages, 2026-12-07): an order saved before it is carried once (Normalize).
TableUtils.LISTINGS_COLUMNS = 2
TableUtils.COLUMNS_VERSION = 5      -- the one table's columns after 0.34.0, Age after Listings (4 after 0.33.3, Age before Seen; 3 from 2026-12-06, part E; 2 from 0.27.0: TableUtils.Normalize)
-- After a deal's average, in grey: whose average it is.
TableUtils.FROM_TSC = " |c9A9A9ATSC|r"
TableUtils.FROM_GUILD = " |c9A9A9Aguild|r"
TableUtils.FROM_LISTED = " |c9A9A9Alisted|r"
TableUtils.FROM_SOLD = " |c9A9A9Asold|r"       -- what listings of it at other traders probably sold for (0.31.0)

---The colour a cell is drawn in as a whole (Screen:SetupRow): "gold" (the deals' colour) where the
---column is gold or its goldIf holds, "warn" where its warn holds, else its accent ("green",
---"blue", "purple", "dim"), nil for white. (2026-12-06, part E: one function, so a check can pin a
---cell's colour without the screen.)
---@param column table a view's column
---@param row table
---@param value any the cell's value (entry.v)
---@param ctx table|nil
---@return string|nil
function TableUtils.CellTint(column, row, value, ctx)
    if column.gold or (column.goldIf and column.goldIf(row)) then
        return "gold"
    elseif column.warn and column.warn(row) then
        return "warn"
    end
    return column.accent and column.accent(row, value, ctx) or nil
end

-- ---------------------------------------------------------------- the Scans' colours of age, and the small table Here (gsl-scansview)
-- James, 2026-12-08: "I think it would also be good if the rows were colored to show the last time a full scan happened,
-- so that we know how outdated it might be. I think just color coding of the rows could be useful there." A scan's age
-- (ScanUtils.ScanTone) in the table's own palette (ARCHITECTURE.md, the screen's palette): fresh in the tables' green, a
-- scan of today in the row's white, older in the orange the table warns in, old in the game's error red, never in the
-- dim grey of what counts for less. The row's name and its Scanned cell carry it; the other cells keep their own colours.
TableUtils.SCAN_TONES = { fresh = "green", today = nil, older = "warn", old = "red", never = "dim" }
TableUtils.ACCENT_COLOR.red = { 1, 0.25, 0.25 }     -- (where the game's ZO_ERROR_COLOR is not had: TableActions' AccentColor asks it first)

---A figure in a colour of its own inside a cell's text: the game's colour markup, `|cRRGGBB...|r`,
---as FROM_TSC and the game's own ZO_ColorDef:Colorize write it (esoui/libraries/utility/zo_colordef.lua:
---100-108). (2026-12-06, part E.) The game draws such markup over a gamepad label's own colour
---(esoui/ingame/antiquities/gamepad/antiquityjournal_gamepad.lua:1706, on a label of the header
---font, esoui/common/gamepad/genericheaders/genericheaders.xml:6). The cell's own colour stays
---white, so were the markup's colour not drawn the cell would read in one colour, its text whole.
---@param text string
---@param color number[] { r, g, b } from 0 to 1
---@return string
function TableUtils.Paint(text, color)
    return string.format("|c%02X%02X%02X%s|r", math.floor(color[1] * 255 + 0.5), math.floor(color[2] * 255 + 0.5), math.floor(color[3] * 255 + 0.5), text)
end

-- The confidence column's header: a symbol, not a word (the user, 2026-12-06: "I think you should
-- use a symbol for confidence. I don't know if there are any check marks or some sort of symbol,
-- because it'll be a two-digit percentage"). The game's own check mark, ZO_CHECK_ICON's file
-- (esoui/publicallingames/globals/sharedtextures.lua:597), drawn in the header's text by the game's
-- texture markup as zo_iconFormat writes it (esoui/libraries/globals/globalapi.lua:209-211), 32 by
-- 32 as the game's gamepad screens put an icon in a label's text (esoui/ingame/group/gamepad/
-- zo_grouplist_gamepad.lua:75, a row of a sortable list; esoui/ingame/mainmenu/gamepad/
-- zo_mainmenu_gamepad.lua:86, a header in capitals as this one is). Whether the header's font has
-- a check mark of its own cannot be told from the game's source (FTN57.slug is not in it). Should
-- the mark not draw on the console, the letter C stands in: make CONF_HEADER CONF_LETTER.
-- The mark takes the header's own colour, as its words do in each state (the sort header group sets
-- the label's colour: zo_sortheadergroup.lua:124, 136, 360): the markup's "inheritcolor", as the
-- game's zo_iconFormatInheritColor writes it (esoui/libraries/globals/globalapi.lua:213-215; a
-- gamepad label's icon in its text's colour: esoui/ingame/globals/zo_championrankutils.lua:52; a
-- colour put over such an icon: esoui/ingame/tooltip/maptooltips.lua:309). (The user, 2026-12-06,
-- after 0.33.0: "The checkmark does render and looks pretty good, but it needs the same coloring
-- treatment as everything else. Right now, it's a white checkmark, but it should be slightly beige
-- or whatever." Through 0.33.0 the markup had no inheritcolor and the mark drew in its own white.)
TableUtils.CONF_ICON = "|t32:32:EsoUI/Art/Miscellaneous/check_icon_32.dds:inheritcolor|t"
TableUtils.CONF_LETTER = "C"
TableUtils.CONF_HEADER = TableUtils.CONF_ICON
-- A confidence figure's colour by its band (FinderUtils.ConfidenceBand): none grey, under 40 white,
-- 40 to 69 green, 70 to 89 blue, 90 and over purple: the accents the table already paints.
TableUtils.CONF_ACCENT = { [0] = "dim", [2] = "green", [3] = "blue", [4] = "purple" }
-- How many a listing or a sale is of, headed N in every view as the Market's N is (2026-12-06, part
-- E; the user, 2026-12-06: "Quantity can just be the letter N"). Qty through part D.
TableUtils.QTY_LABEL = "N"
-- (Widths after 0.33.0 by TableUtils.PAD: the widest text and 12. Through 0.33.0: N 60, Each 105, Price 105, Age 65.)
-- (Through 0.37.2 a trader's Listings had N, Each and Price (the stack's) here, 46, 67 and 67 wide, and a Trader column,
-- the place its store was scanned in first ("Mournhold - Kiosk Kings"), 180: gone with those columns, gsl-pages,
-- 2026-12-07; TableUtils.VIEW.listings.)
-- How long a listing has been up as of now: a listing runs 30 days, so its end says when it began.
-- The first press puts the oldest first, as the Market's Age does (gsl-cols; the owner, 2026-12-07:
-- "I've noticed the age column is inconsistent. If I'm looking at listings, it's the reverse of what
-- the age should be." Through 2026-12-06 its value was when the listing was put up, so the same
-- first press put the newest first here and the oldest first on the Market; the figure shown was
-- the same.)
local AGE = {
    label = "Age", width = 73, down = true,
    value = function(row, ctx) return row.expiry and math.max(0, ctx.now - FinderUtils.ListedAt(row.expiry)) or nil end,
    text = function(value)
        return value and QueryUtils.Span(value) or ""
    end,
}
-- The columns of the views in use are one set of words (the user, 2026-12-05: "all the columns,
-- no matter what the view is, I think, should be pretty much the same ... I don't care who the
-- seller is. I don't care about the actual city that it's in. I just care about the guild"):
--   Listings        how many listings (the old Market view, the scans; Listed through 0.31.0; the user, 2026-12-06: "The column for "listed" should be "listings".")
--   N               how many one listing or sale is of (Qty through part D, 2026-12-06; the user, 2026-12-06: "Quantity can just be the letter N")
--   Each            the price for one; the Market's Price is its most profitable listing's price for one over the item's fair price ("500 / 700")
--   Price           a stack's, outside the Market (in the Market the stack's price is the entry price at the head of Profit)
--   Profit, %       what it leaves sold at the item's fair price, and that against its price
--   Sells           how fast the item sells
--   Seen / Sold     when its trader was last scanned; when it was sold
--   Guild           the guild whose trader it is (the place is in the words beside the row)
-- (2026-12-06, part E: the Market's count of listings left its table for the confidence column; the
-- count is in the tooltip and the words beside the row. Through part D "Listings / Qty" and "Lowest /
-- Each" stood here.)
-- What a column no longer holds is in the words beside the row.
local GUILD = {
    label = "Guild", width = 220, down = false,
    value = function(row, ctx) return Lower(ctx.traderName(row.trader)) end,
    shown = function(row, ctx) return ctx.traderName(row.trader) end,
    text = Text,
}
local function Short(value, _row, ctx)
    return value and QueryUtils.Span(ctx.now - value) or ""
end
-- An age in seconds as View Listings' Age writes it ("27 d", "5 h", "just now"), "" where none is known: the one
-- function both Age columns write with (after 0.33.3, when the Market gained its own).
local function AgeText(value)
    return value and QueryUtils.Span(value) or ""
end
-- (The one writer of a percent, QueryUtils.Percent: whole, a half away from zero as gold rounds; gsl-same, 2026-12-07.)
local function Percent(value)
    return QueryUtils.Percent(value)
end

-- The Market's Price and Profit cells, written by one function each so one item's Listings writes the
-- same figures the same way (gsl-cols; the owner, 2026-12-07: "The columns should pretty much be the
-- same as the market page. The layout should be the same ... Use the same formatting for the price and
-- stuff like that.").
---A price for one, the stack in brackets where it is more than one, over the fair price where one is known: "600 (2) / 800".
---@param each number|nil
---@param stack integer|nil
---@param fair number|nil
---@return string
local function PriceCell(each, stack, fair)
    if not each then
        return ""
    end
    -- (The one writer of a stack, QueryUtils.Stack, whose notation is this cell's: gsl-same, 2026-12-07.)
    local price = QueryUtils.Stack(TableUtils.Gold(each), stack)
    return fair and GSL.Fmt("%s / %s", price, TableUtils.Gold(fair)) or price
end

---What buying costs, then what it leaves with its sign: "+12K" in the deals' gold, a loss "-3K" dim, "0" white.
---@param cost number|nil the entry price
---@param profit number|nil
---@return string
local function ProfitCell(cost, profit)
    if not cost then
        return ""
    end
    local entry = TableUtils.Gold(cost)
    if not profit then
        return entry
    end
    local signed = QueryUtils.SignedGold(profit)
    local first = string.sub(signed, 1, 1)
    if first == "+" then
        signed = TableUtils.Paint(signed, DealsUtils.DEAL_COLOR)
    elseif first == "-" then
        signed = TableUtils.Paint(signed, TableUtils.ACCENT_COLOR.dim)
    end
    return entry .. " " .. signed
end

TableUtils.PriceCell, TableUtils.ProfitCell = PriceCell, ProfitCell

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
        -- (Widths after 0.33.0 by TableUtils.PAD; through 0.33.0 the name 360, then 80 70 110 105 105 105 100.)
        noun = "item", name = 487, column = 1, down = true,
        columns = {
            { label = "Units", width = 74, down = true, value = ItemFigure("units"), text = Count },
            { label = "Sales", width = 63, down = true, value = ItemFigure("sales"), text = Count },
            { label = "Gold", width = 67, down = true, value = ItemFigure("gold"), text = TableUtils.Gold },
            { label = "Average", width = 87, down = true, value = ItemFigure("average"), text = TableUtils.Gold },
            { label = "Lowest", width = 79, down = false, value = function(position, ctx) return ctx.totals.lo[position] end, text = TableUtils.Gold },
            { label = "Highest", width = 85, down = true, value = function(position, ctx) return ctx.totals.hi[position] end, text = TableUtils.Gold },
            { label = "Last Sold", width = 110, down = true, value = ItemFigure("recent"), text = Ago },
        },
    },
    sales = {
        -- (Widths after 0.33.0 by TableUtils.PAD; through 0.33.0 the name 420, then 60 110 110 100 230.)
        -- The Market's layout (gsl-cols, 2026-12-07): no N; Price is the Market's cell, the price for one with how
        -- many in brackets where more than one ("600 (2)"; a sale has no fair price to stand after a slash); Total
        -- the sale's gold; Sold as wide as the Market's Seen, the same short words. The owner, 2026-12-07: "Same
        -- with the sales page. The market page looks the best, but the listings on the sales page, I use them all the time. I just think that the column for N doesn't
        -- need to be there. Use the same formatting for the price and stuff like that. Just try to make it more
        -- consistent.")
        -- Through 2026-12-06: N 46, Each 67, Price 67 (the sale's gold), Sold 110, Guild 230, the name 560. Price is
        -- "99.9M (200)", 109.5 at the row's font (the Market's 187.4 less "/ 99.9M"'s 77.9, reports/ui-0331/measure27.out)
        -- and 12: 122. The name has the rest: 592. Nothing is dropped: N is Price's brackets. Its order by N goes: the
        -- reading's "quantity" order stays for the narrow list.
        noun = "sale", name = 552, column = 3, down = true,
        columns = {
            { label = "Price", width = 122, down = false, value = function(sale) return sale[3] / math.max(1, sale[2]) end, text = function(value, sale) return PriceCell(value, sale[2], nil) end },
            { label = "Total", width = 67, down = true, value = function(sale) return sale[3] end, text = TableUtils.Gold },
            -- A listing found gone says the window it went in, made once a row as the page is read (`shown`), and orders by
            -- when it was found gone as before; his purchase and his guilds' sales say their moment (GoneUtils.WhenCell;
            -- gsl-scansview, James, 2026-12-08: "the history for it on the sale said that it had happened 51 minutes
            -- ago. I don't know how we would have known that"). Its room, 40 more for "51 min-12 h", from the name's.
            {
                label = "Sold", width = 123, down = true, value = function(sale) return sale[4] end,
                shown = function(sale, ctx) return GSL.GoneUtils.WhenCell(sale, ctx.now) end,
                text = function(value, sale, ctx, shown) return shown or Ago(value, sale, ctx) end,
            },
            -- A listing that went between scans is a row here too (Finder.GoneSales): its trader
            -- in the guild's place, and what was seen of its going (GoneUtils.Word).
            {
                label = "Guild", width = 230, down = false,
                value = function(sale, ctx) return Lower(sale.gone and sale.traderName or ctx.guildName(sale[6])) end,
                shown = function(sale, ctx)
                    if sale.gone then
                        return GSL.Fmt("%s (%s)", sale.traderName, GSL.GoneUtils.Word(sale.gone))
                    end
                    if sale.line then
                        -- A line of the guild's sales folded (QueryUtils.AddSalesBlock): its span in the
                        -- words a gone listings' line has (QueryUtils.SpanWords), and how many sales.
                        return GSL.Fmt("%s (%s, %s sales)", ctx.guildName(sale[6]), QueryUtils.SpanWords(sale.line.from, sale.line.to, ctx.now), QueryUtils.Number(sale.line.sales))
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
        -- (Widths after 0.33.0 by TableUtils.PAD; through 0.33.0 the name 300, then 55 65 100 145 95 70 65 165.)
        noun = "deal", name = 335, column = 6, down = true,
        columns = {
            { label = TableUtils.QTY_LABEL, width = 46, down = true, value = function(row) return row.stack end, text = Count },
            AGE,
            { label = "Each", width = 67, down = false, value = function(row) return row.price / math.max(1, row.stack) end, text = TableUtils.Gold },
            {
                label = "Resale", width = 118, down = true, value = function(row) return row.average end,
                text = function(value, row)
                    return value and (TableUtils.Gold(value) .. (row.fromListed and TableUtils.FROM_LISTED or row.fromGuild and TableUtils.FROM_GUILD or row.fromWent and TableUtils.FROM_SOLD or TableUtils.FROM_TSC)) or ""
                end,
            },
            { label = "Profit", width = 78, down = true, gold = true, value = function(row) return row.margin end, text = function(value) return value and QueryUtils.SignedGold(value) or "" end },
            {
                label = "%", width = 78, down = true, gold = true,     -- the return; "Return" did not fit its header
                value = function(row) return row.margin / math.max(1, row.price) end,
                text = function(value, row) return value and QueryUtils.Percent(DealsUtils.Return(row.margin, math.max(1, row.price))) or "" end,     -- (the one return, the one percent writer: gsl-same, 2026-12-07)
            },
            -- The other listings of the item in every scan; in orange where enough of them ask less than the average.
            {
                label = "Others", width = 78, down = false, value = function(row) return row.others end, text = Count,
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
    -- (A trader's Listings, `listings`: below VIEW.trade, from gsl-pages, 2026-12-07.)
    market = {
        -- Its count of listings is headed as the one table's is, and as wide (0.32.0, at TableUtils.VIEW.trade
        -- below; Listed and 80 through 0.31.0). The name gave the 10 (420 through 0.31.0): the row is 1,237 of 1,240.
        -- (Widths after 0.33.0 by TableUtils.PAD; through 0.33.0 the name 410, then 90 80 110 110 110 90 75.)
        noun = "item", name = 476, column = 1, down = false,
        columns = {
            { label = "Listings", width = 88, down = false, value = function(row) return row.count end, text = Count },
            { label = "Units", width = 74, down = true, value = function(row) return row.units end, text = Count },
            { label = "Low Price", width = 79, down = false, value = function(row) return row.lo end, text = TableUtils.Gold },      -- (gsl-close, 2026-12-07, V8: the cheapest listing by its one name; "Lowest" through 0.40.0)
            { label = "Average", width = 87, down = true, value = function(row) return row.avg end, text = TableUtils.Gold },
            { label = "Highest", width = 85, down = true, value = function(row) return row.hi end, text = TableUtils.Gold },
            { label = "Traders", width = 87, down = false, value = function(row) return row.traders end, text = Count },
            -- How long the listing up the longest has been up: an item that sits.
            {
                label = "Oldest", width = 76, down = false, value = function(row) return row.soonest and FinderUtils.ListedAt(row.soonest) or nil end,
                text = function(value, _row, ctx) return value and QueryUtils.Span(ctx.now - value) or "" end,
            },
        },
    },
    -- The trader scans kept and the traders on record this week of no scan kept: a row is { guildId, name, record (nil:
    -- no scan kept), own, resumePage, bytes, where } (Scan.Rows, Scan.ReadHere). One shape for every row, pinned or not
    -- (gsl-scans2; James, 2026-12-08 about 17:36: "Pretty much, the rows should be identical to the regular scans that
    -- we have at the bottom."): a row of no scan has its figures blank and "never" under Full.
    scans = {
        -- (Widths after 0.33.0 by TableUtils.PAD; through 0.33.0 the name 270, then 90 195 80 80 100 190 70.)
        noun = "trader", name = 262, column = 5, down = true,
        columns = {
            { label = "Listings", width = 88, down = true, value = function(row) return row.record and GSL.ScanUtils.ReadCount(row.record) or nil end, text = Count },
            -- Where the trader stands this week, as Smart Trader answers (Scan.Rows; a guild's store moves with the week's bids). Pages are in the tooltip.
            { label = "Where", width = 195, down = false, value = function(row) return row.where and Lower(row.where) or nil end, shown = function(row) return row.where or "" end, text = Text },
            { label = "Items", width = 63, down = true, value = function(row) return row.record and GSL.ScanUtils.ItemCount(row.record) or nil end, text = Count },
            { label = "Sellers", width = 81, down = true, value = function(row) return row.record and GSL.ScanUtils.SellerCount(row.record) or nil end, text = Count },
            -- (gsl-scansview: in the colour of its age, ScanUtils.ScanTone by TableUtils.SCAN_TONES, as the row's name.)
            -- Full: when the store was last read whole, the scan kept's own time; Top-Up: when a scan stopped early last
            -- added its new listings to it, blank where none did or where that is older than the scan kept. James,
            -- 2026-12-08 about 16:25: "If we topped it up a few times, probably just need to have a column for "Last Full
            -- Scan" and a column for "Last Top Up" or something like that." (Through 0.54.1 one column, Scanned.)
            -- (gsl-scans2: the State column gone, a scan stopped early or under way is told by its Full cell,
            -- ScanUtils.FullText: "4 h, stopped", "4 h, resume", "scanning"; a row of no scan "never", ordered as the
            -- oldest of all. Its words are made once a row as the Scans are read, not as a row comes into sight.)
            { label = "Full", width = 110, down = true, value = function(row) return row.record and row.record.at or 0 end,
                shown = function(row, ctx) return GSL.ScanUtils.FullText(row.record, row.resumePage, ctx and ctx.now or 0) end, text = Text,
                accent = function(_row, value, ctx) return TableUtils.SCAN_TONES[GSL.ScanUtils.ScanTone(value, ctx and ctx.now or 0)] end },
            -- Updated (Top-Up through 0.54.4; James, 2026-12-08 about 18:01: "Instead of "top up," I would prefer that we
            -- use the word "updated" throughout everything."): when its new listings were last read, the later of the whole scan and the last top-up
            -- (ScanUtils.NewAt; James, 2026-12-08 about 17:51); blank only where no scan is kept. White: Full carries the age's colour.
            { label = "Updated", width = 83, down = true, value = function(row) return GSL.ScanUtils.NewAt(row.live and row.kept or row.record) end, text = Ago },
            { label = "MB", width = 63, down = true, value = function(row) return row.bytes end, text = function(value) return value and string.format("%.2f", value / (1024 * 1024)) or "" end },
        },
    },
}
-- The one table: an item of the scans a row (Finder.Trade). Its columns in FinderUtils.TRADE_SORTS'
-- order, since a header pressed asks the index for the items best by it.
-- (2026-12-06, part E: the columns are the user's of 2026-12-06, 15:00: "Okay, as far as the
-- columns, I think you should use a symbol for confidence. I don't know if there are any check marks
-- or some sort of symbol, because it'll be a two-digit percentage. Quantity can just be the letter N,
-- and I think we actually do want to keep the bargain price divided by the price in just one column.
-- Just call that column "Price". The profit column should show the actual entry price, and then, in
-- gold text, it should be the plus and the number. The entry price would be like the cost of the item
-- times the number of items that there are. All the numbers should use the K symbol or the M symbol
-- rather than having comma 000 or whatever." They replace the list in his words of earlier that day,
-- "1. confidence 2. quantity 3. a dollar sign, which is for that most profitable item, what the unit
-- price is 4. a column that should say price ... Then everything else, I think, is the same", and the
-- columns through part D: Listings, Price / Goes For, Profit, %, Sells, Seen.)
-- Gold marks what kind an item is: the % of a deal, the pace of a fast seller; a profit is gold, a
-- loss dim. (Through 0.33.0 a scalp candidate's price for one was gold too: the user, 2026-12-06,
-- after 0.33.0: "In the table view, the enumerator is sometimes gold, very rarely, and I don't know
-- why. Can you please tell me? Feeling that should be removed." The Scalp Candidates tick and the
-- judging stand.) The widths: the confidence 60, N 55, Price
-- 185 and Profit 175 (each two figures of the one formatter, five characters at most, and a slash or
-- a sign between), %, Sells and Seen as before; the name has the rest of the row's 1,240: 338 (370
-- through part D, when Listings and Price / Goes For had 350 between them and Profit one figure).
TableUtils.VIEW.trade = {
    -- (Widths after 0.33.0 by TableUtils.PAD, the widest text each column can show and 12: the mark
    -- 32, LISTINGS 75.2, "99.9M (200) / 99.9M" 187.4, "99.9M +99.9M" 125.8, "9,999%" 66.0, "month"
    -- 54.8 (from the storage rework "minutes" 67.6), "just now" 70.8; the name the rest of 1,214. Through 0.33.0: the name 338 (303 with
    -- Listings), then 60 55 185 175 75 80 110, the price column 50 wider than its widest text without a
    -- stack, the profit column 49.)
    -- (After 0.33.3 the name gave Age its 83 and 14: 257 on 0.33.4, where it was 354; here 244, Sells being 13
    -- wider for the storage rework's `minutes`.)
    -- (After 0.34.0 Age stands after Listings, so Sells, which the table opens on, is the seventh: 6 before.)
    noun = "item", name = 244, column = 7, down = true,
    columns = {
        -- The confidence figure (FinderUtils.Confidence, 1 to 99) of the row's price, in its band's
        -- colour, "-" in grey where there is no price; the surest first (2026-12-06, part E; the user,
        -- 2026-12-06: "I also think the listed/the listings column should be transformed into a
        -- confidence level, which is based on the number of sales we've seen or inferred, and also the
        -- number of listings that we've seen recently, as well as our historical averages", and at
        -- 15:00: "I think you should use a symbol for confidence ... because it'll be a two-digit
        -- percentage"). The figure is whole and has no "%" after it: the % column beside it is the
        -- return, and two "%" figures side by side would read as two returns; the check mark over it
        -- says what it is. 60 wide: the mark (32) and the header's arrow (15, ZO_GAMEPAD_INTERACTIVE_
        -- FILTER_ARROW_PADDING, esoui/libraries/zo_sortfilterlist/gamepad/zo_interactivesortfilterlist_gamepad.lua:3).
        -- (It takes the place of the count of listings, headed Listings from 0.32.0 (the user,
        -- 2026-12-06: "The column for "listed" should be "listings"."; Listed through 0.31.0), in gold
        -- on a scalp candidate: that count stays in the tooltip and the words beside the row; the
        -- scalp gold is on the price.)
        {
            label = TableUtils.CONF_HEADER, width = 44, down = true, value = function(row) return row.conf end,
            text = function(value) return value and string.format("%d", value) or "-" end,
            accent = function(row) return TableUtils.CONF_ACCENT[FinderUtils.ConfidenceBand(row.conf)] end,
        },
        -- Listings: how many listings of the item the scans kept hold now (row.count: Finder's
        -- held.count, one for every listing read into the index, one less for every listing seen
        -- bought or gone since), the most first: the figure the Market's Listings column showed through
        -- 0.32.0 (the user, 2026-12-06, after 0.33.0: "I'm not really a fan of the N column ... Instead
        -- of the N column, I kind of miss seeing the number of listings. If you could replace it with
        -- that, that would be great."). Through 0.33.0 this column was N, the representative listing's
        -- stack (the user, 2026-12-06: "Quantity can just be the letter N", superseded by those words;
        -- the stack is in the price cell again).
        { label = "Listings", width = 88, down = true, value = function(row) return row.count end, text = Count },
        -- Age: how long the row's listing (the one that represents it) has been up for sale as of now: the age it had
        -- when its scan saw it, which View Listings shows (FinderUtils.AgeOf), and the time since that scan; that is, now
        -- less when it was put up (FinderUtils.ListedAt of its end: row.repExpiry where a scan under way gave the row its
        -- listing, else ctx.repExpiry(row), Finder.RepExpiry, from the index's loEnds / rivalEnds). Written by View Listings' own function (AgeText); empty where its end is not
        -- known; ordered by "age" through the index, the oldest first. (After 0.33.3; the user, 2026-12-06, about 21:25: "I think that we should add a column on the market table for age, which shows the age of that listing."
        -- He had read an item's pace as "sells in a day" and found its listing up "for 15 days, pretty much" in View
        -- Listings.) 83: "just now" 70.8 at the row's font and 12 (reports/ui-0331/measure27.out); the name gave the 97.
        -- (Right after Listings from 2026-12-06, about 23:15; the user: "I want the age column to be right after the
        -- listings column." Through 0.34.0 it stood between Sells and Seen. The same column, width and words, moved.)
        {
            label = "Age", width = 83, down = true,
            value = function(row, ctx)
                local expiry = row.repExpiry or (ctx.repExpiry and ctx.repExpiry(row))
                return expiry and math.max(0, ctx.now - FinderUtils.ListedAt(expiry)) or nil
            end,
            text = AgeText,
        },
        -- Price: the representative listing's price for one, a slash, the one fair price for one (the
        -- user, 2026-12-06: "I think we actually do want to keep the bargain price divided by the price
        -- in just one column. Just call that column "Price""; and 2026-12-05: "you could honestly
        -- combine lowest and goes for, so it's just lowest and then a divided-by sign, and then the goes
        -- for is a denominator"). Where there is no price, the first figure alone. Drawn in one colour,
        -- a scalp candidate's as well (the user, 2026-12-06, after 0.33.0: "the enumerator is sometimes
        -- gold ... Feeling that should be removed."; through 0.33.0 a scalp candidate's first figure was
        -- gold, TableUtils.Paint, and through part D its Listings cell). The listing is the one that leaves the most (the user, 2026-12-06: "the one
        -- that represents the stack should actually be the most profitable. The largest lump-sum profit
        -- item should be the one representing it"; through 0.31.0 the cheapest, superseded by those
        -- words). Ordered by that listing's price for one, as "Price / Goes For" was (through part D,
        -- with the stack after the price).
        {
            label = "Price", width = 200, down = false, value = function(row) return row.rep end,
            -- The listing's quantity, where it is more than one, in brackets right after its price
            -- for one: "600 (100) / 1.2K" (the user, 2026-12-06, after 0.33.0: "I think the quantity, if
            -- it's more than one, should be part of the price column, and it should just be right
            -- after the numerator in parentheses"). Ordered by the price for one still. (PriceCell from
            -- gsl-cols, 2026-12-07, shared with one item's Listings; the same text.)
            text = function(value, row)
                return PriceCell(value, row.repStack, row.est)
            end,
        },
        -- Profit: the entry price, what buying the listing costs (its price for one times its stack),
        -- in white, then what it leaves with its sign (the user, 2026-12-06: "The profit column should
        -- show the actual entry price, and then, in gold text, it should be the plus and the number. The
        -- entry price would be like the cost of the item times the number of items that there are"):
        -- "+12K" in gold above zero, a loss "-3K" in the dim colour losses have, "0" white. The colour
        -- goes by the sign the figure shows (QueryUtils.SignedGold), so the two never disagree. Every
        -- item with a price has one, a loss as well as a profit (the user, 2026-12-05: "there should
        -- always be a number there ... it's fine for there to be negative numbers"); where there is no
        -- price, the entry price alone. What it leaves: the fair price less the fee and the trader's cut
        -- (8% together), less its price, for the whole of its stack. Ordered by the profit. (Through
        -- part D the profit alone, "+35.2K", the whole cell gold on a deal.)
        {
            label = "Profit", width = 138, down = true, value = function(row) return row.profit end,
            -- (ProfitCell from gsl-cols, 2026-12-07, shared with one item's Listings; the same text.)
            text = function(value, row)
                return ProfitCell(row.rep and row.rep * (row.repStack or 1) or nil, value)
            end,
        },
        -- What it leaves against its price, in gold where the deal rule calls it a deal, so a deal is
        -- told from a mere profit (2026-12-06, part E: through part D the deal's gold was on the
        -- Profit cell and this one was white).
        { label = "%", width = 78, down = true, value = function(row) return row.percent end, text = Percent, goldIf = function(row) return row.deal ~= nil end },
        -- How fast it sells (DealsUtils.Tier: two or more sales known inside a day, a week, two
        -- weeks, four). Its order is the one deals are worth having in: the fastest first, and
        -- among those the highest return (Finder's TRADE_VALUE.sales). The table opens in it.
        -- (Its accent was the pace from 0.30.0: inside a day purple, a week blue, two weeks green. Through 0.29.0 a week or better was gold.)
        -- From 2026-12-06 19:00 it is in gold only where the pace is a day or faster, plain otherwise, a fast
        -- seller too (DealsUtils.PaceHighlighted; the user: "The pace cadence should be only highlighted if
        -- it's day, hour, or minute."; this supersedes the accents above and the fast seller's gold below).
        -- The rule goes by rank, so the storage rework's `hours` and `minutes` (the paces above a day) are gold by it.
        -- 90 wide from the storage rework, step 4, for the word `minutes` (80 through 0.32.0; the
        -- design study: "Give it 90 and look at it on console"); Seen gave the 10.
        { label = "Sells", width = 80, down = true, value = function(row) return row.rank end, text = function(_value, row) return DealsUtils.TIER_LABELS[row.tier or 0] end,
            -- (Until then a fast seller by its count whose pace had no accent kept the gold it had: found in review, 2026-12-06.)
            goldIf = function(row) return DealsUtils.PaceHighlighted(row.tier) end },
        -- (How long its oldest listing has been up is in the words beside the row: "Oldest".)
        -- When the newest scan that lists it was made (the user, 2026-12-05: "when we complete a
        -- scan, the column for when it was seen should always be just now"). Until 0.24.0 an
        -- item with a deal had the age of its deal's scan here; that is in the words beside the
        -- row now. The newest first.
        -- From 0.30.0 it is when the item's cheapest listing was seen (Finder's SeenOf); from 0.32.0
        -- when the listing the row shows, the most profitable, was seen (the user, 2026-12-06:
        -- "all the rest of the data should also be correct ... for the most profitable one").
        { label = "Seen", width = 83, down = true, value = function(row) return row.seen end, text = Short, accent = function(row, value, ctx) return TableUtils.SeenAccent(value, ctx.now) end },
    },
}
-- One item's sales are the sales' columns.
TableUtils.VIEW.itemSales = TableUtils.VIEW.sales
-- One item's listings over every scan, the cheapest for one first: where it is, what each asks,
-- and what each would leave bought and sold on at the average (in the deals' colour where that
-- makes it a deal: FinderUtils.JudgeListed).
-- (2026-12-06, part G. The user: "Also think the listings page needs an Age column". Age is how
-- long the listing had stood when its scan saw it (a scan under way: when its page was read),
-- FinderUtils.AgeOf, the one age the price rule weighs a listing by, so he can see why a price came
-- out as it did: the first press puts the oldest first. Its 65 is the deals' Age column's width;
-- the name gave 40 (290 through 0.31.0: one item's name is in the title as well), Profit 10 and %
-- 5 (the deals' widths for the same figures, 95 and 70), the Guild 16 (220): the row is 1,240 of
-- the 1,240 a row has. Through 2026-12-06 how long a listing had been up was in the words beside
-- the row only.) (Superseded 2026-12-07, gsl-cols: Age counts to now, as the Market's, and the
-- columns are the Market's; below.)
TableUtils.VIEW.itemListings = {
    -- (gsl-cols, 2026-12-07: the Market's columns, widths and order, less its count of listings and its
    -- confidence, with the guild trader each listing stands at last; the owner, 2026-12-07: "The columns for
    -- the listing page are pretty bad, as far as I can tell, just by glancing at it. The columns should pretty
    -- much be the same as the market page. The layout should be the same. It is useful to see where the item
    -- is listed, though. Obviously, you don't need to show the column for the amount of listings. You don't
    -- need to show the confidence score either, because we can just look at the listings from there and see.
    -- ... we do want to see the guild trader in the column there." Through 2026-12-06: N, Each, Price, Age,
    -- Profit, %, Seen, Guild, the name 342 and the figures 46 67 67 73 78 78 83 204. Nothing is dropped: N
    -- is in Price's brackets, Each is Price's first figure, the stack's price Profit's first, as on the
    -- Market. Sells, the item's pace, is the Market's but one figure for every row here: it is left out, as
    -- is the slash's fair price a column of its own (the header's Fair Price says it once more).) The name
    -- has the rest of the row: 280.
    noun = "listing", name = 280, column = 2, down = false,
    columns = {
        -- Age: how long the listing has been up as of now, as the Market's (part 1 of gsl-cols).
        -- (gsl-cols, 2026-12-07: the Market's figure, how long the listing has been up as of now; the owner:
        -- "I've noticed the age column is inconsistent. If I'm looking at listings, it's the reverse of what
        -- the age should be.", and at about 02:40: "The age in the market table is correct and shows the age
        -- of the listing, but when I open up the listings view, the age is the amount of time left on the
        -- listing. I think that it was backwards. I could be wrong about that, but I'm pretty sure it was the
        -- opposite: how long it's been listed and how long it has left to be listed." Through 2026-12-06 it
        -- was not the time left but the age the listing had when its scan saw it, FinderUtils.AgeOf, which
        -- the price rule still weighs: a listing seen by a scan days old read that many days younger here
        -- than on the Market. The time left is in the words beside the row, "Scanned ..., ... left".)
        -- (Part G, 2026-12-06, the user: "Also think the listings page needs an Age column".)
        {
            label = "Age", width = 83, down = true,
            value = function(row, ctx) return row.expiry and math.max(0, ctx.now - FinderUtils.ListedAt(row.expiry)) or nil end,
            text = AgeText,
        },
        -- Price: its price for one, its stack in brackets, over the item's fair price (ctx.fair, the page's
        -- one figure: the header's Fair Price), the Market's cell; ordered by the price for one, the cheapest
        -- first when the page opens (as Each was through 2026-12-06).
        {
            label = "Price", width = 200, down = false, value = function(row) return row.price / math.max(1, row.stack) end,
            text = function(value, row, ctx) return PriceCell(value, row.stack, ctx.fair) end,
        },
        -- Profit: what buying the listing costs (the stack's price), then what it leaves sold at the fair
        -- price, the Market's cell; ordered by what it leaves. The player's own listing: its cost alone.
        {
            label = "Profit", width = 138, down = true, value = function(row) return row.margin end,
            text = function(value, row) return ProfitCell(row.price, value) end,
        },
        -- What it leaves against what it costs, in gold on a deal (the user, 2026-12-05: "percent should show when
        -- I'm looking at where it's listed everywhere").
        {
            label = "%", width = 78, down = true, value = function(row) return row.margin and DealsUtils.Return(row.margin, math.max(1, row.price)) or nil end,     -- (the Market's own return, DealsUtils.Return, so the two pages cannot show two percents for one listing: gsl-same, 2026-12-07; through 0.39.0 the same sum written out here)
            text = Percent, goldIf = function(row) return row.deal == true end,
        },
        -- When its trader was last scanned: how far the listing can be trusted to be there.
        -- (A listing a scan under way has passed, Finder.LiveListings: when its page was read.)
        { label = "Seen", width = 83, down = true, value = function(row, ctx) return row.seenAt or ctx.scannedAt(row.trader) end, text = Short, accent = function(_row, value, ctx) return TableUtils.SeenAccent(value, ctx.now) end },
        -- The guild trader it stands at: the guild whose trader it is (the place, which moves every week, and
        -- the seller are in the words beside the row).
        { label = GUILD.label, width = 204, down = GUILD.down, value = GUILD.value, shown = GUILD.shown, text = GUILD.text },
    },
}

-- A trader's Listings (Scans, then View Listings on a trader's row; the old views' Listings): the Market's columns,
-- widths and cells, as one item's Listings above (gsl-pages, 2026-12-07; the owner, 2026-12-07 02:35: "The columns for the listing page are pretty bad, as far as I can tell, just by
-- glancing at it. The columns should pretty much be the same as the market page. The layout should be the same. It is
-- useful to see where the item is listed, though. Obviously, you don't need to show the column for the amount of
-- listings. You don't need to show the confidence score either, because we can just look at the listings from there and
-- see. ... we do want to see the guild trader in the column there. ... Use the same formatting for the price and stuff
-- like that. Just try to make it more consistent. I guess that's the summary: try to add the columns that are actually
-- relevant. Try to keep the layouts kind of consistent.").
-- Of the Market's columns: Age, Price, Profit and % are one item's Listings' own (the same column tables); Sells is the
-- Market's, since every row here is another item, with a pace of its own. Left out: the Market's count of listings and
-- its confidence (his words), and Seen, the time of the one scan every row is of (its row on the Scans says it, and each
-- row's words beside it; through 0.46.0 the line under the title did too).
-- The Guild column of one item's Listings is left out too, every row being at the one trader the page is of (named in
-- the dropdown at the top and in each row's words); the item's name takes its room (a call made for him: the
-- alternative is the Guild column at 204, the name 297). Each listing is set against its own item's fair price and pace
-- as the index holds them (TableUtils.JudgeListings; the rows' fair, margin, deal, tier).
-- Through 0.37.2: N, Each, Price (the stack's), Age, Seller, Trader; the name 453, the figures 46 67 67 73 180 180.
-- Nothing is dropped: N is in Price's brackets, Each is Price's first figure, the stack's price Profit's first, as on
-- the Market; the seller and the trader with its place are in the words beside the row (Finder.Details).
TableUtils.VIEW.listings = {
    noun = "listing", name = 501, column = 2, down = false,
    columns = {
        TableUtils.VIEW.itemListings.columns[1],      -- Age: how long the listing has been up as of now
        -- Price: its price for one, its stack in brackets, over its own item's fair price where the index has one.
        {
            label = "Price", width = 200, down = false, value = function(row) return row.price / math.max(1, row.stack) end,
            text = function(value, row) return PriceCell(value, row.stack, row.fair) end,
        },
        TableUtils.VIEW.itemListings.columns[3],      -- Profit: what it costs, then what it leaves sold at that fair price
        TableUtils.VIEW.itemListings.columns[4],      -- %: that against what it costs, gold on a deal
        -- Sells: its item's pace, the Market's words and gold; the fastest first.
        {
            label = "Sells", width = TableUtils.VIEW.trade.columns[7].width, down = true, value = function(row) return row.tier end,
            text = TableUtils.VIEW.trade.columns[7].text, goldIf = TableUtils.VIEW.trade.columns[7].goldIf,
        },
    },
}

---Each listing of a trader's Listings set against its own item's fair price, as the Market's row is: what it leaves
---bought and sold on at that price (the fee and the trader's cut off, DealsUtils.Margin), a deal from the rule's floor
---(a price made by a few listings marks none, as on the Market), and its item's pace (gsl-pages, 2026-12-07).
---The floor is the one the Market asks, DealsUtils.Floor of the item's sales as the index counts them, so a fast
---seller's listing is a deal here where it is one on the Market (merge-0373, fix 2; the owner, 2026-12-07: "Just try to
---make it more consistent."). Through gsl-pages it was the rule's plain floor, the guilds' count of sales not asked per
---row, and such a listing between the two floors was gold on the Market and white here.
---@param rows table[] Finder.Listings' rows: each gets fair, margin, deal, tier
---@param lookup fun(row: table): number|nil, string|nil, integer|nil, integer|nil the item's fair price for one, how it was made, its pace tier, its sales
---@param rule table Deals.Rule's
function TableUtils.JudgeListings(rows, lookup, rule)
    for _, row in ipairs(rows) do
        local fair, how, tier, sales = lookup(row)
        row.fair, row.tier = fair, tier or 0
        row.margin = fair and DealsUtils.Margin(row.price, math.max(1, row.stack), fair, DealsUtils.DEFAULT_KEEP_SHARE) or nil
        row.deal = row.margin ~= nil and how ~= FinderUtils.FEW and row.margin >= DealsUtils.Floor(sales, rule)
    end
end

-- The readings that hold only their best rows (sales, listings) are asked for the rows of an
-- order: a column and a direction that such an order answers to. Any other order of those two
-- views puts the rows in hand in order, which the count says are not all.
local READ_SORTS = {
    -- (gsl-cols, 2026-12-07: Price, Total, Sold; through 2026-12-06 [1] N "quantity", [2] Each, [3] Price, [4] Sold.)
    sales = { [1] = { down = "unitHigh", up = "unitLow" }, [2] = { down = "price" }, [3] = { down = "newest" } },
    -- (gsl-pages, 2026-12-07: Age, Price, Profit, %, Sells; Price, the second, asks for the cheapest for one, as Each did.
    -- Through 0.37.2 [1] N "quantity", [2] Each "unitLow", [3] Price "priceLow".)
    listings = { [2] = { up = "unitLow" } },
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

-- The Scans' saved order (the release gate's S2, gsl-scans2): 0.55.0 and before saved it by the column's number among
-- these nine; gsl-scans2 took State away and headed Top-Up Updated, so a number names the column it named then, carried
-- to the column of the same label now (State, gone, to the page's own order). From gsl-scans2 the order is saved by the
-- column's label (the same slot, a string for a number: no saved data added), so a column added or taken away later
-- leaves it on its column. A number is only ever 0.55.0's: it is carried once, and saved by its label after.
TableUtils.SCANS_LABELS_0550 = { "Listings", "Where", "Items", "Sellers", "Full", "Updated", "State", "MB", "Sold/Day" }   -- (6th: "Top-Up" then)

---@param column integer
---@return string the Scans column's label as its order is saved ("name" for the name column)
function TableUtils.ScansLabel(column)
    if column == TableUtils.NAME then
        return "name"
    end
    local spec = TableUtils.VIEW.scans.columns[column]
    return spec and spec.label or "name"
end

---@param view string
---@param sort table the order as saved, { column (a number; the Scans: its label, or 0.55.0's number), down }
---@return integer|nil column the column's number now, nil where it is gone
---@return boolean|nil down
function TableUtils.SortColumn(view, sort)
    local key = sort[1]
    if view ~= "scans" then
        return tonumber(key), sort[2]
    end
    if type(key) == "number" then
        key = key == TableUtils.NAME and "name" or TableUtils.SCANS_LABELS_0550[key]
    end
    if key == "name" then
        return TableUtils.NAME, sort[2]
    end
    local columns = TableUtils.VIEW.scans.columns
    for number = 1, #columns do
        if columns[number].label == key then
            return number, sort[2]
        end
    end
    return nil, nil
end

---Put what the options hold of the table's orders back to a default where it is unknown.
---@param options table changed in place: options.tableSort[view] = { column, down }
function TableUtils.Normalize(options)
    -- The Trades tab's ticks (gsl-trades round 2, card B2): the kinds known, in their order; all three where none is saved.
    options.tradeKinds = TableUtils.TradeKinds(options.tradeKinds)
    -- How far back it shows (gsl-trades2): one of its choices, else Any Time (nil).
    options.tradesWithin = TableUtils.TradesWithin(options.tradesWithin)
    local saved = type(options.tableSort) == "table" and options.tableSort or {}
    -- The one table had eight columns through 0.25.0 (Goes For and Oldest among them) and six from
    -- 0.27.0 (COLUMNS_VERSION 2): the column a saved order names is found among the seven, once.
    -- (2026-12-06, part E: the six were Listings, Price / Goes For, Profit, %, Sells, Seen; the seven
    -- are the confidence, N, Price, Profit, %, Sells, Seen. The count of listings has no column now:
    -- an order by it lands on the confidence figure, which took its place, the surest first. Through
    -- part D an order saved by the eight was carried to the six only.)
    if options.tableColumns ~= TableUtils.COLUMNS_VERSION then
        local was = type(saved.trade) == "table" and tonumber(saved.trade[1]) or nil
        local down = saved.trade and saved.trade[2]
        if was and options.tableColumns == nil then
            -- the eight: Oldest, which is gone, opens as the table first did, on Sells, the fastest first
            was, down = ({ 1, 2, 2, 3, 4, 5, 5, 6 })[was], was == 7 or down
        end
        -- (After 0.33.3 the seven are eight, Age before Seen: an order saved by the seven keeps its column but Seen's,
        -- which moves to 8, and keeps its direction; one saved by an earlier form is carried to the seven and then on.)
        -- (After 0.34.0, COLUMNS_VERSION 5, Age stands after Listings (the user, 2026-12-06, about 23:15: "I want the age
        -- column to be right after the listings column."): an order saved by version 4's eight keeps its column, Price,
        -- Profit, %, and Sells one to the right, Age from 7 to 3, and its direction; an earlier one is carried to 4 and on.)
        local now, keep, four = nil, options.tableColumns == 3, options.tableColumns == 4
        if keep or four then
            now = was
        elseif was then
            now = ({ 1, 3, 4, 5, 6, 7 })[was]
        end
        if not four then
            now = now and ({ 1, 2, 3, 4, 5, 6, 8 })[now] or nil
        end
        now = now and ({ 1, 2, 4, 5, 6, 7, 3, 8 })[now] or nil
        if now then
            saved.trade = { now, (now == 1 and not keep and not four) or down }
        end
        options.tableColumns = TableUtils.COLUMNS_VERSION
    end
    -- (gsl-cols, 2026-12-07.) An order of the Sales pages saved by their five columns (N, Each, Price, Sold, Guild)
    -- lands once on the column of the same meaning among the four (Price, Total, Sold, Guild): Each on Price, Price
    -- on Total; by N, which has no column now, on the page's own order.
    if options.salesColumns ~= TableUtils.SALES_COLUMNS then
        local was = type(saved.sales) == "table" and tonumber(saved.sales[1]) or nil
        if was then
            local now = ({ [0] = 0, [2] = 1, [3] = 2, [4] = 3, [5] = 4 })[was]
            saved.sales = now and { now, saved.sales[2] } or nil
        end
        options.salesColumns = TableUtils.SALES_COLUMNS
    end
    -- (gsl-pages, 2026-12-07.) An order of a trader's Listings saved by their six columns (N, Each, Price, Age, Seller,
    -- Trader) lands once on the column of the same meaning among the five (Age, Price, Profit, %, Sells): Each on Price,
    -- Age on Age; by N, the stack's price, the seller or the trader, which have no column now, on the page's own order.
    if options.listingsColumns ~= TableUtils.LISTINGS_COLUMNS then
        local was = type(saved.listings) == "table" and tonumber(saved.listings[1]) or nil
        if was then
            local now = ({ [0] = 0, [2] = 2, [4] = 1 })[was]
            saved.listings = now and { now, saved.listings[2] } or nil
        end
        options.listingsColumns = TableUtils.LISTINGS_COLUMNS
    end
    local sorts = {}
    for _, view in ipairs(TableUtils.VIEWS) do
        local spec, sort = TableUtils.VIEW[view], saved[view]
        if view == "scans" then
            -- (The gate's S2: the Scans' order is saved by its column's label, below.)
            local column = type(sort) == "table" and type(sort[2]) == "boolean" and TableUtils.SortColumn(view, sort) or nil
            sorts[view] = column and { TableUtils.ScansLabel(column), sort[2] } or { TableUtils.ScansLabel(spec.column), spec.down }
        else
            local column = type(sort) == "table" and tonumber(sort[1]) or nil
            if column and column == math.floor(column) and column >= TableUtils.NAME and column <= #spec.columns and type(sort[2]) == "boolean" then
                sorts[view] = { column, sort[2] }
            else
                sorts[view] = { spec.column, spec.down }
            end
        end
    end
    options.tableSort = sorts
end

-- (0.29.0 and 0.30.0 put the Market up over a scan as a page of its own, the deals ticked and
-- nothing else, its changes not saved: TableUtils.DealsOnly. From 0.31.0 a scan's page is the
-- Market as it was left, like every other opening: the user, 2026-12-06: "When opening the market
-- at a trader, show the same filters that were previously selected, eg when I view listings they
-- should preserve the last seen selection filter or not gear filters".)
-- (gsl-ux, 2026-12-07, Y1: those words stand for the ticks, the categories, Seen and the orders. Through 0.37.3
-- they were read to cover the word in the search box too; that reading is superseded: the words are of one opening
-- (TableActions, SetWords, with the owner's words of 2026-12-07 and his log's "nowhere").)

-- The Old views setting's line of tabs over the table's title: where the table is, in capitals, and beside it the
-- views a button goes to, each after its button (the user, 2026-12-06: "the tabs should be clear at the top
-- somehow"). The one table's tabs are the strip (TableUtils.Strip, below) from gsl-trades round 2.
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

-- The strip of tabs: the table's one title, on every tab (gsl-trades round 2, card A, 2026-12-07; the plan's E1 and E2).
-- The owner, 2026-12-07, on 0.41.0: "the tabs at the top should be the only real title on the page, and whatever is in
-- the center should be the current page that we're on"; "L1/R1 should just show at the end of what the edges are ... it
-- should pretty much slide over to show what the current page is ... when I tab over to one, it should become the
-- center title on the page by just sliding that top strip over." The look is the game's own gamepad tab bar (every
-- name in capitals, the one on show bright, the others dim: zo_gamepadtemplatescommon.xml, ZO_GamepadTabBarTemplate;
-- the shoulders' icons at the divider's two ends: genericheaders.xml, ZO_GamepadHeaderHorizontalDividerWithTabs).
-- This supersedes the tabs' text of 0.30.0 to 0.41.1 (TabsText over TwoTabs: every name in one line, a shoulder's mark
-- beside each neighbour, the one on show in capitals), which the Old views setting's ring keeps (ViewTabs).
TableUtils.STRIP_LIT = { 0xC5 / 255, 0xC2 / 255, 0x9E / 255, 1 }     -- the colour of the game's titles (TAB_ON)
TableUtils.STRIP_DIM = { 0x9A / 255, 0x9A / 255, 0x9A / 255, 1 }     -- (TAB_OFF)
TableUtils.STRIP_GAP = 60           -- between two names
TableUtils.STRIP_MARK_GAP = 24      -- between a shoulder's mark and the nearest name

---What the strip says: every tab's name, which one stands in the centre and is lit, and which marks stand.
---@param over string|nil the tab the page on show stands over (a tab itself, or one a view was opened over); nil: none
---@param under string|nil the tab the shoulders step from (Screen:TabUnder; nil or no tab's name: each goes to its end)
---@param labels table<string, string> a tab's name on the screen
---@param views string[]|nil the tabs in order (TableUtils.NEW_VIEWS by default)
---@return table { names (in capitals, in order), centre (an index: over's, else the middle one), lit (over's index or nil), left, right (a shoulder goes somewhere) }
function TableUtils.Strip(over, under, labels, views)
    views = views or TableUtils.NEW_VIEWS
    local at, from = nil, nil
    local names = {}
    for index, name in ipairs(views) do
        names[index] = string.upper(labels[name] or name)
        if name == over then
            at = index
        end
        if name == under then
            from = index
        end
    end
    return { names = names, centre = at or math.floor((#views + 1) / 2), lit = at, left = from == nil or from > 1, right = from == nil or from < #views }
end

---Where each name of the strip stands: the centre one in the middle (moved by `offset` while the strip slides), the
---others out from it in order, a gap apart. A name stands only where the whole of it fits between the marks (or the
---ends where no mark stands): off the edge it is left out, never overlapped or squeezed. Pure: any number of tabs.
---@param widths number[] each name's width, in order
---@param centre integer the name in the centre
---@param width number the strip's width
---@param marks table { left, right } each mark's width; nil where that mark is away
---@param offset number|nil how far the strip is moved from its rest, to the right (a slide); 0 at rest
---@return table { tabs = { { x (left edge from the strip's left), width, shown } }, lo, hi (the room for names), left, right ({ x, width } of each mark standing) }
function TableUtils.StripLayout(widths, centre, width, marks, offset)
    local gap = TableUtils.STRIP_GAP
    local lo = marks.left and (marks.left + TableUtils.STRIP_MARK_GAP) or 0
    local hi = width - (marks.right and (marks.right + TableUtils.STRIP_MARK_GAP) or 0)
    local xs = { [centre] = (width - widths[centre]) / 2 + (offset or 0) }
    for index = centre + 1, #widths do
        xs[index] = xs[index - 1] + widths[index - 1] + gap
    end
    for index = centre - 1, 1, -1 do
        xs[index] = xs[index + 1] - gap - widths[index]
    end
    local tabs = {}
    for index, w in ipairs(widths) do
        tabs[index] = { x = xs[index], width = w, shown = xs[index] >= lo and xs[index] + w <= hi }
    end
    return {
        tabs = tabs, lo = lo, hi = hi,
        left = marks.left and { x = 0, width = marks.left } or nil,
        right = marks.right and { x = width - marks.right, width = marks.right } or nil,
    }
end

---The tab a shoulder goes to from one of the tabs (TableUtils.NEW_VIEWS, any number); the ends do not join.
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
    -- (gsl-scansview: a scan's row carries the age of its whole scan, `tone`, for its name's colour: Screen:SetupRow; a
    -- trader of no scan kept, the never tone: gsl-scans2.)
    local tone = view == "scans" and type(row) == "table" and GSL.ScanUtils.ScanTone(type(row.record) == "table" and row.record.at or nil, ctx.now or 0) or nil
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
    local entry = { row = row, index = index, name = name, lower = string.lower(name), quality = quality or 1, key = key, v = {}, shown = nil, tone = tone }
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
---@param blanksLowest boolean|nil a row with nothing in the column is the lowest (first ascending, last descending)
---rather than last either way: the Scans (gsl-scansview's list of every trader this week; James, 2026-12-08 about
---18:10: "I would still want the sort to work from zero upward. Even though we have a ton, we'll have a ton of blank
---kiosks in there.")
function TableUtils.Sort(entries, column, down, blanksLowest)
    table.sort(entries, function(a, b)
        local x, y
        if column == TableUtils.NAME then
            x, y = a.lower, b.lower
        else
            x, y = a.v[column], b.v[column]
        end
        if x ~= y then
            if x == nil then
                return blanksLowest == true and not down
            elseif y == nil then
                return not (blanksLowest == true and not down)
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
    TableUtils.Sort(matched, column, down, view == "scans")
    local total = #matched
    for index = total, limit + 1, -1 do
        matched[index] = nil
    end
    return matched, total
end

-- ---------------------------------------------------------------- gsl-views (2026-12-07): one item's Listings by price
-- The market depth view of one item (the views design's part P1; GuildSalesLedgerViewsActions.lua makes the rows).
-- The owner, 2026-12-07: "Something else that might be interesting with the flow rates and stuff is having different
-- metrics about the time of day or having a sort of market depth order book." A row is a price step of the item's
-- line: Views.Depth's { name (the step's lowest price), low, n, units, ahead, wait, aheadWords, waitWords, oldest,
-- marks }. Standing: the listings that stand in the step (headed so, beside Ahead, since a column headed Listings is
-- everywhere the plain count, 88 wide: test/run.lua holds that), with the units in brackets, as the Market's Price cell brackets a stack (his rule,
-- 2026-12-07: "sales are about the listing, no matter how many are in the stack."); Ahead and Sells In are the
-- Create Listing screen's own words at the step's price (DealsUtils.FlowRows: one function writes both); Age is the
-- oldest listing in the step, in the Age columns' words; Marks names what stands in the step: Fair Price, Now (what
-- it goes for now), TSC, Yours (the router's call, 2026-12-07: words in a column of their own; no bar is drawn).
-- The name column is the step's price, headed Price, ordered as a number (the entry's `lower` is set so by
-- TableActions); the page opens cheapest step first. Widths: the name 150, then 160 180 215 83 292: the row's 1,150
-- with the 14 between columns, as the other pages'. From the game's source and the offline stand-in; not seen on a console.
TableUtils.VIEW.itemDepth = {
    noun = "price step", name = 150, nameLabel = "Price", column = TableUtils.NAME, down = false,
    columns = {
        {
            -- ("29 (5.8K)": the listings the wait counts, their units. Where every listing kept of the item is in hand
            -- and more are listed in the step than count, "29 of 34 (5.8K)", "0 of 4": found in review, S2.)
            label = "Standing", width = 160, down = true, value = function(row) return row.n end,
            text = function(value, row)
                local n = value or 0
                local of = row.listed and row.listed ~= n and GSL.Fmt(" of %s", Count(row.listed)) or ""
                if n > 0 then
                    return GSL.Fmt("%s%s (%s)", Count(n), of, Count(row.units))
                end
                return of ~= "" and ("0" .. of) or ""
            end,
        },
        { label = "Ahead", width = 180, down = false, value = function(row) return not row.dearer and row.ahead or nil end, text = function(value, row) return value and row.aheadWords or "" end },
        { label = "Sells In", width = 215, down = false, value = function(row) return not row.dearer and row.wait or nil end, text = function(_value, row) return not row.dearer and row.waitWords or "" end },
        { label = "Age", width = 83, down = true, value = function(row) return row.oldest end, text = AgeText },
        { label = "Marks", width = 292, down = false, value = function(row) return row.marks ~= "" and Lower(row.marks) or nil end, text = function(_value, row) return row.marks end },
    },
}

-- ---------------------------------------------------------------- gsl-views (2026-12-07): the Scans page's Sold/Day
-- A trader's traffic as a column of the Scans page to sort by, the busiest first (the views design's part P5; the
-- demand build left it "to the table pages' builder: the row carries `traffic` for it"). The owner, 2026-12-07 about
-- 03:30: "Ultimately, we want to determine which cities have the highest amount of traffic." And: "I really think the
-- rates for the demand and the traffic and stuff like that (whether it's by item or by trader location, or just total
-- volume of sales) are what's going to matter the most".
--   The figure is the model's and no other: `Gone.Traffic(guildId)`, the listings that went from the trader and count
--   as sold, a day (Scan.Rows puts it on the row as `traffic`). The cell writes it as Status writes it
--   (GoneUtils.TrafficNumber, "~" before a figure that is in part an estimate); gold where the model says the trader is
--   one of the busiest third, as a fast seller's pace is gold on the Market; empty where the trader was not rescanned
--   in four weeks, and such a row stands last either way (TableUtils.Sort). Where the trader stands this week is the
--   Where column beside it. Its first press puts the busiest first; the order is kept as the page's other orders are
--   (options.tableSort.scans, which Normalize keeps for any of the page's columns).
--   The eighth column, after the seven there were, so an order saved by those seven names the column it named.
--   Its room, 88 and the 14 between columns, is taken from the name (262 to 220), Where (195 to 165), Scanned (110 to
--   95) and State (190 to 175): the row is the 1,150 it was. The cell's words are made once a row when the page is
--   read (`shown`), not as a row comes into sight.
-- No count of deals a trader: no figure for it is kept today (what a scan's end works out is said in the log and
-- dropped; the views builder's report has the hand-off). From the game's source and the offline stand-in; not seen
-- on a console.
do
    local scans = TableUtils.VIEW.scans
    local columns = scans.columns
    -- (gsl-scansview, the Top-Up column: its 83 and 14 from the name, 220 to 191; Where, 165 to 130; Full, Scanned's 95
    -- to 83, the widest it shows being "just now" (70.8 at the row's font) and its heading shorter; and State, 175 to
    -- 154, whose words no longer hold "whole store" and spell a page "p.". Estimated from the widths measured for
    -- 0.33.1 (reports/ui-0331/measure27.out), not measured again; not seen on a console.)
    -- (gsl-scans2: the State column gone, its 154 and the 14 before it given back: 52 to Full, whose words now say a scan
    -- stopped early, "30 min, stopped" (estimated near 125 at the row's font from the 0.33.1 measures: "just now" 70.8),
    -- 58 to the name, 191 to 249, and 58 to Where, 130 to 188. Not measured; not seen on a console.)
    -- (And Updated, headed so from 18:01 that day, 83 to 100 from the name, 249 to 232. Measured afterwards as PAD says,
    -- Futura Condensed Medium 27 by AppKit: "Updated" 71, "Top-Up" 57; Full's widest, "30m, stopped", 117 (since 0.54.6's
    -- compact spans); "Mournhold" 93, "Mournhold Outlaws Refuge" 231: each within its column less PAD but the last,
    -- which Where's 188 cuts. Not seen on a console.)
    scans.name = 232
    columns[2].width, columns[5].width, columns[6].width = 188, 135, 100
    columns[#columns + 1] = {
        label = "Sold/Day", width = 88, down = true,
        value = function(row) return row.traffic end,
        shown = function(row)
            if not row.record then
                return ""      -- (a trader of no scan kept: no traffic is had of it)
            end
            local perDay, est = GSL.Gone.Traffic(row.guildId)
            return perDay and ((est and "~" or "") .. GSL.GoneUtils.TrafficNumber(perDay)) or ""
        end,
        text = Text,
        goldIf = function(row)
            if not row.record then
                return false
            end
            local perDay, _est, busy = GSL.Gone.Traffic(row.guildId)
            return perDay ~= nil and busy == true
        end,
    }
end

-- ---------------------------------------------------------------- gsl-views (2026-12-07): Your Guilds
-- What each of the player's own guilds' traders sold and took (the views design's part P2a; Views.GuildsRead makes the
-- rows: { name, sales, gold (of the Days counted, 7), salesKept, goldKept (of everything the ledger keeps), days }).
-- The owner, 2026-12-07: "Just different metrics that would be interesting, because, again, we have a ton of data."
-- His guilds' sales only, and no rate, price or deal reads them. Sales are listings sold, whatever their stacks (his
-- rule, 2026-12-07); a day's figures are the 7 days' over 7, the sales in the words Sold/Day is written in on the
-- Scans (GoneUtils.TrafficNumber), the gold by the one formatter of gold. The page opens the most sold first. Widths:
-- the name 406, then six columns of 110: the row's 1,150 with the 14 between columns. Not seen on a console.
TableUtils.VIEW.guilds = {
    noun = "guild", name = 406, nameLabel = "Guild", column = 1, down = true,
    columns = {
        { label = "Sales 7D", width = 110, down = true, value = function(row) return row.sales end, text = function(value) return value and Count(math.floor(value + 0.5)) or "" end },
        { label = "Gold 7D", width = 110, down = true, value = function(row) return row.gold end, text = TableUtils.Gold },
        { label = "Sales/Day", width = 110, down = true, value = function(row) return row.sales and row.sales / row.days or nil end, text = function(value) return value and GSL.GoneUtils.TrafficNumber(value) or "" end },
        { label = "Gold/Day", width = 110, down = true, value = function(row) return row.gold and row.gold / row.days or nil end, text = TableUtils.Gold },
        { label = "Sales Kept", width = 110, down = true, value = function(row) return row.salesKept end, text = function(value) return value and Count(math.floor(value + 0.5)) or "" end },
        { label = "Gold Kept", width = 110, down = true, value = function(row) return row.goldKept end, text = TableUtils.Gold },
    },
}

-- ---------------------------------------------------------------- gsl-trades (2026-12-07, card 3): the Trades tab
-- The player's own purchases and sales in one list (kind "trades"), a row a record of the journal, newest first
-- (Views.TradesRead makes the rows with the matching's figures). The owner, 2026-12-07: "It would just be good to start
-- tracking our data and to have a trade screen so we can see the stuff that we've sold in the past." From gsl-trades
-- round 2, card B2 (the plan's E10; the owner, 2026-12-07: "Maybe you could have that toggle between purchases, sales,
-- and flips ... if all three are checked, then we would show all three of them in the same list"): a row is of one
-- kind of three that do not overlap, each a tick of the filter row's dropdown (TRADE_KINDS):
--   bought  a purchase record
--   flip    an own sale a purchase covers wholly or in part (the matching gives it a cost)
--   sold    an own sale no purchase covers
-- One set of columns for every kind: State (the kind and its state in one phrase, gsl-trades2), Price, Profit, %, When, Guild. Price is the Market's own cell
-- (PriceCell): the price for one (a sale's or a flip's net, a purchase's price paid), the quantity in brackets, over
-- what the item goes for now where the Market's index has it in hand (Views.TradesRead's `fairNow`); ordered by the
-- price for one. Profit is the Market's (ProfitCell): a flip's cost then its profit; a purchase's cost of its units
-- resold then the profit they made so far (MatchUtils' resoldCost, resoldProfit), blank where none is resold; a plain
-- sale's one + and its net, in the deals' gold, and 100% (TradeProfitCell, TradePercent). State: a purchase's Sold,
-- Listed, Part Listed or Not Listed, its units left in brackets where some are; a plain sale's Sold; a flip's Flipped
-- with its units flipped, "Flipped (15)", or of those sold where a purchase covers only some, "Flipped (10 of 15)". Guild:
-- the trader bought at, the guild sold in. The figures of their time and how far under them are the row's tooltip's
-- (Views.TradeTimeLines), not columns. Widths: at VIEW.trades. Through card
-- B the tab had two forms on its second button, Sold (Price, Profit, %, Sold, Guild) and Bought (Price, Left, State,
-- Bought, Trader; kind "tradesBought"), and a period on its dropdown. Offline tests only (test/trades_tab.lua,
-- test/trades_columns.lua, test/trades_ticks.lua); not seen on a console.

-- The kinds, in the order of their ticks: the ticks are saved in the browse options as the
-- Market's are (options.tradeKinds; all three at first, none ticked is every one: TableUtils.TradeKinds).
TableUtils.TRADE_KINDS = { "bought", "sold", "flip" }
TableUtils.TRADE_KIND_TICKS = { bought = "Purchases", sold = "Sales", flip = "Flips" }
-- The tab a page belongs to where its kind is not the tab's own name (none now; the Bought form through card B).
TableUtils.TAB_OF = { trades = "trades" }
-- A purchase's State in the order of what is still to be done: not listed, part listed, listed, resold; then a plain
-- sale (PLAIN_SALE_ORDER) and a flip, whole or in part (FLIP_ORDER).
TableUtils.STATE_ORDER = { unlisted = 1, part = 2, listed = 3, sold = 4, gone = 5 }
local FLIP_ORDER = 7

-- How far back the Trades tab shows (gsl-trades2; James, 2026-12-08 about 16:40: "The trades tab needs to have a
-- filter at the top for \"within the last amount of time,\" kind of similar to the market, so that I can see the last
-- few days or whatever and sort from those"): a dropdown beside its ticks, saved as options.tradesWithin (seconds; nil,
-- Any Time, at first). The Market's own choice of when last seen runs from 30 minutes to a week; a journal of his own
-- trades runs 180 days and is read by the day, so: a day, three days, a week, thirty days. A row shows where its own
-- time (the purchase's, the sale's; a flip's is its sale's) falls inside the span (Views.TradesRead's `since`).
TableUtils.TRADES_WITHIN = { 86400, 259200, 604800, 2592000 }
TableUtils.TRADES_WITHIN_LABELS = { [86400] = "Last 24 Hours", [259200] = "Last 3 Days", [604800] = "Last 7 Days", [2592000] = "Last 30 Days" }
TableUtils.TRADES_ANY_TIME = "Any Time"

---@param saved any
---@return integer|nil one of TRADES_WITHIN, else nil (Any Time)
function TableUtils.TradesWithin(saved)
    if type(saved) == "number" and TableUtils.TRADES_WITHIN_LABELS[saved] then
        return saved
    end
    return nil
end

---@param within integer|nil
---@return string the choice as its dropdown says it
function TableUtils.TradesWithinLabel(within)
    return within and TableUtils.TRADES_WITHIN_LABELS[within] or TableUtils.TRADES_ANY_TIME
end

---The kinds ticked, as saved (options.tradeKinds), in the kinds' own order with anything unknown let go; all three
---where nothing is saved yet. An empty list stays empty: none ticked shows every kind.
---@param saved any
---@return string[]
function TableUtils.TradeKinds(saved)
    if type(saved) ~= "table" then
        return { "bought", "sold", "flip" }
    end
    local ticked = {}
    for _, kind in ipairs(TableUtils.TRADE_KINDS) do
        for _, one in ipairs(saved) do
            if one == kind then
                ticked[#ticked + 1] = kind
                break
            end
        end
    end
    return ticked
end

---A trade's Price cell, of the one record (any kind): its price for one (`each`), its units in brackets, over what it
---goes for now (`fairNow`), by the Market's PriceCell.
---@param row table a row of Views.TradesRead's
---@return string
function TableUtils.TradePriceCell(row)
    return PriceCell(row.each, row.units, row.fairNow)
end

-- A plain sale (kind "sold": no purchase covers it) on the Profit, % and State columns (gsl-ux4; James, 2026-12-08
-- about 14:10: "on the trades screen, when I sell something that wasn't a flip, it was just a regular sale. The profit
-- column should show ++ and however much I sold it for, and then the percent should be like 100% profit. Also, the
-- state should say sold. Same with the ones that are kind of flipped: the state should be flipped, and the number that
-- were flipped."; about 14:12: "Sorry, I had a little bit of a typo there, but the profit should just show one + and
-- then the amount that it sold for, not two pluses"). The gold is the sale's net, what it left him after the trader's
-- cut and the listing fee (MatchUtils.Figures' `net`, the Price cell's figure for one): nothing was paid for it, so all
-- of it is gain. Through 0.54.0 a plain sale's three cells were blank and a whole flip's State too.
local PLAIN_SALE_PERCENT = 100

---A trade's Profit cell, of the one record: what its matched units cost, then what they left, by the Market's
---ProfitCell (a flip's covered units; a purchase's units resold); a plain sale's net with its sign, in the deals' gold
---as a gain is ("+4.6K"); "" where none is matched (no cost).
---@param row table
---@return string
function TableUtils.TradeProfitCell(row)
    if row.kind == "sold" and row.net then
        local signed = QueryUtils.SignedGold(row.net)
        return string.sub(signed, 1, 1) == "+" and TableUtils.Paint(signed, DealsUtils.DEAL_COLOR) or signed
    end
    return ProfitCell(row.cost, row.profit)
end

---@param row table
---@return number|nil the Profit column's order value: what its cell shows (a plain sale's net)
local function TradeProfitOrder(row)
    if row.kind == "sold" then
        return row.net
    end
    return row.profit
end

---@param row table
---@return number|nil the % column's value: a plain sale's 100, else the row's percent
local function TradePercent(row)
    if row.kind == "sold" and row.net then
        return PLAIN_SALE_PERCENT
    end
    return row.percent
end

-- The one State column says what the row is and how it stands (gsl-trades2; James, 2026-12-08 about 16:30: "On that
-- trades tab, the percentage column is sometimes cut off because it could be in the thousands or even possibly the ten
-- thousands. I'm thinking that you might be able to combine the kind column with the state column, and that you could
-- be a little bit more concise about it, potentially."). Each word belongs to one kind, so the kind needs no column:
--   a purchase   Not listed 4 (its units left)   Listed 9/10 (listed of left)   Listed 10 (all left listed)   Resold
--                Gone (every unit not sold left his hands by a road the journal never sees: MatchUtils.Match's `held`)
--   a sale       Sold (no purchase covers it)    Flipped 15 (all covered)       Flipped 10/15 (covered of sold)
-- Through 0.54.1 a Kind column (Bought, Sold, Flip) stood beside a State of Not Listed (4), Part Listed (10),
-- Listed (10), Sold, Flipped (15), Flipped (10 of 15); a purchase all resold read Sold there, beside Kind Bought.
TableUtils.TRADE_STATE_WORDS = { unlisted = "Not listed", part = "Listed", listed = "Listed", sold = "Resold", gone = "Gone" }

---A trade's State cell: what the row is and how it stands, in one short phrase (above).
---@param row table
---@return string
function TableUtils.TradeStateCell(row)
    local Number = QueryUtils.Number
    if row.kind == "bought" then
        -- (Its units left are those not sold and not gone from his hands unseen: MatchUtils.Match's `held`.)
        local word, left = TableUtils.TRADE_STATE_WORDS[row.state] or "", (row.left or 0) - (row.gone or 0)
        if row.state == "part" then
            return GSL.Fmt("%s %s/%s", word, Number(row.listed or 0), Number(left))
        elseif left > 0 then
            return GSL.Fmt("%s %s", word, Number(left))     -- (one left says so too: not QueryUtils.Stack's)
        end
        return word
    elseif row.kind == "flip" then
        local covered, units = row.covered or 0, row.units or 0
        if covered < units then
            return GSL.Fmt("Flipped %s/%s", Number(covered), Number(units))
        end
        return GSL.Fmt("Flipped %s", Number(covered))
    elseif row.kind == "sold" then
        return GSL.MatchUtils.STATE_WORDS[GSL.MatchUtils.STATE.SOLD]
    end
    return ""
end

-- The State column's order: like with like, in the order of what is still to be done: a purchase not listed, part
-- listed, listed, resold, gone; a plain sale; every flip together.
local PLAIN_SALE_ORDER = 6

---@param row table
---@return integer|nil the State column's order value
local function TradeStateOrder(row)
    if row.kind == "bought" then
        return TableUtils.STATE_ORDER[row.state]
    elseif row.kind == "flip" then
        return FLIP_ORDER
    elseif row.kind == "sold" then
        return PLAIN_SALE_ORDER
    end
    return nil
end

-- Widths (gsl-trades2): the % column holds "+99,999%" (88.3 at the row's font) and PAD, the State column "Flipped
-- 199/200" (145.2) and PAD, a stack being 200 at most; the name has the rest. Measured with the Mac's stand-in font
-- (TableUtils.PAD's note): an estimate. Through 0.54.1: Kind 74, Price 190, Profit 130, % 56, State 150, When 70,
-- Guild 132, the name 250; "12,740%" did not fit 56.
TableUtils.VIEW.trades = {
    noun = "trade", name = 285, column = 5, down = true,
    columns = {
        { label = "State", width = 158, down = false, value = TradeStateOrder, shown = function(row) return TableUtils.TradeStateCell(row) end, text = Text },
        { label = "Price", width = 190, down = true, value = function(row) return row.each end, text = function(_value, row) return TableUtils.TradePriceCell(row) end },
        { label = "Profit", width = 130, down = true, value = TradeProfitOrder, text = function(_value, row) return TableUtils.TradeProfitCell(row) end },
        { label = "%", width = 101, down = true, value = TradePercent, text = Percent },
        { label = "When", width = 70, down = true, value = function(row) return row.time end, text = Ago },
        { label = "Guild", width = 132, down = false, value = function(row) return Lower(row.guild) end, shown = function(row) return row.guild end, text = Text },
    },
}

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

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("TableUtils")
end
