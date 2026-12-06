-- GuildSalesLedgerBrowseUtils.lua: what the ledger screen is set to, and its labels (pure).
local GSL = GuildSalesLedger
local QueryUtils = GSL.QueryUtils

local BrowseUtils = {}

BrowseUtils.MAX_ROWS = 300          -- rows a list shows; the header says how many matched
BrowseUtils.DAYS = { 1, 3, 7, 14, 30, 90, 0 }  -- the stretches on offer; 0 is everything held
-- What the screen lists. Two pairs, the view button moving within a pair: what sold (the ledger)
-- and what is for sale (the trader scans).
BrowseUtils.VIEWS = { "items", "sales", "deals", "listings", "market" }
-- "scans" is the wide screen's alone (TableUtils.VIEWS): the trader scans themselves, a row a trader.
-- "trade" too: the market as one table, an item a row (TableUtils.VIEW.trade). Beside it the old market is the one by price band.
BrowseUtils.VIEW_LABELS = { items = "Items", sales = "Sales", deals = "Deals", listings = "Listings", market = "Market", scans = "Scans", trade = "Market" }
BrowseUtils.WIDE_ONLY = { scans = true, trade = true }
-- What sold is two views, what the scans hold three: the view button goes round its own.
local OTHER_VIEW = { items = "sales", sales = "items", deals = "listings", listings = "market", market = "deals" }
local SCAN_VIEWS = { deals = true, market = true, listings = true }

---@param view string
---@return string the next view of its group
function BrowseUtils.OtherView(view)
    return OTHER_VIEW[view] or "items"
end

---@param view string
---@return boolean the view lists what the trader scans hold, not what sold
function BrowseUtils.IsScanView(view)
    return SCAN_VIEWS[view] == true
end

BrowseUtils.ITEM_SORT_LABELS = {
    units = "Units Sold",
    sales = "Sales",
    gold = "Gold Paid",
    average = "Highest Average",
    cheapest = "Lowest Average",
    recent = "Last Sold",
    name = "Name",
}
BrowseUtils.SALE_SORT_LABELS = {
    newest = "Newest",
    price = "Highest Price",
    unitHigh = "Highest Each",
    unitLow = "Lowest Each",
    quantity = "Largest Stack",
}

local function Has(list, value)
    for _, candidate in ipairs(list) do
        if candidate == value then
            return true
        end
    end
    return false
end

---@param list any[]
---@param current any
---@return any the value after `current`, the first after the last
function BrowseUtils.Next(list, current)
    for index, candidate in ipairs(list) do
        if candidate == current then
            return list[index % #list + 1]
        end
    end
    return list[1]
end

---The saved options, with anything unknown put back to its default.
---@param saved table|nil
---@return GuildSalesLedgerBrowseOptions
function BrowseUtils.Normalize(saved)
    saved = type(saved) == "table" and saved or {}
    return {
        view = (Has(BrowseUtils.VIEWS, saved.view) or saved.view == "trade") and saved.view or "items",
        itemSort = Has(QueryUtils.ITEM_SORTS, saved.itemSort) and saved.itemSort or "units",
        saleSort = Has(QueryUtils.SALE_SORTS, saved.saleSort) and saved.saleSort or "newest",
        days = Has(BrowseUtils.DAYS, saved.days) and saved.days or 7,
        guildId = type(saved.guildId) == "number" and saved.guildId or nil,
        -- The scan views' own (FinderUtils puts anything unknown back to its default).
        dealSort = saved.dealSort,
        marketSort = saved.marketSort,
        band = saved.band,
        bands = saved.bands,
        kinds = saved.kinds,
        prices = saved.prices,
        listingSort = saved.listingSort,
        category = saved.category,
        categories = saved.categories,
        gearSplit = saved.gearSplit,
        traderId = type(saved.traderId) == "number" and saved.traderId or nil,
        -- The wide screen's orders, a column and a direction a view (TableUtils does the same).
        tableSort = saved.tableSort,
        tableColumns = saved.tableColumns,
    }
end

---@param days integer
---@return string
function BrowseUtils.DaysLabel(days)
    if days <= 0 then
        return "All Kept"
    elseif days == 1 then
        return "24 Hours"
    end
    return tostring(days) .. " Days"
end

---@param now integer
---@param days integer
---@return integer since seconds since 1970; 0 for everything held
function BrowseUtils.Since(now, days)
    if days <= 0 then
        return 0
    end
    return now - days * 86400
end

---The guild after the current one: all guilds, then each guild in turn.
---@param guildIds integer[]
---@param current integer|nil
---@return integer|nil nil for all guilds
function BrowseUtils.NextGuild(guildIds, current)
    if current == nil then
        return guildIds[1]
    end
    for index, guildId in ipairs(guildIds) do
        if guildId == current then
            return guildIds[index + 1]
        end
    end
    return nil
end

---@param seconds number
---@return string "now", "5 min", "3 h", "2 d"
local function ShortAgo(seconds)
    return (string.gsub(QueryUtils.Ago(seconds), " ago$", ""))
end

---An item row: the figure the list is ordered by, then the name.
---@param mode string a member of QueryUtils.ITEM_SORTS
---@param totals GuildSalesLedgerTotals
---@param item integer
---@param name string
---@param now integer
---@return string
function BrowseUtils.ItemLabel(mode, totals, item, name, now)
    if mode == "name" then
        return name
    end
    local figure = QueryUtils.ItemFigure(mode, totals, item)
    local text
    if mode == "recent" then
        text = ShortAgo(now - figure)
    elseif mode == "average" or mode == "cheapest" then
        text = QueryUtils.Each(figure)
    elseif mode == "gold" then
        text = QueryUtils.Short(figure)
    else
        text = QueryUtils.Number(figure)
    end
    return text .. "  " .. name
end

---A sale row: the figure the list is ordered by, then the stack.
---@param mode string a member of QueryUtils.SALE_SORTS
---@param sale GuildSalesLedgerSale
---@param name string|nil the item's name; nil on a list of one item's sales
---@param now integer
---@return string
function BrowseUtils.SaleLabel(mode, sale, name, now)
    local quantity, price, time = sale[2], sale[3], sale[4]
    local unit = price / math.max(1, quantity)
    local stack
    if name then
        stack = QueryUtils.Number(quantity) .. " x " .. name
    else
        stack = QueryUtils.Number(quantity) .. " x " .. QueryUtils.Each(unit)
    end
    if mode == "price" then
        return QueryUtils.Number(price) .. "  " .. stack
    elseif mode == "unitHigh" or mode == "unitLow" then
        if name then
            return QueryUtils.Each(unit) .. "  " .. stack
        end
        return stack .. "  = " .. QueryUtils.Number(price)
    elseif mode == "quantity" then
        if name then
            return stack
        end
        return stack .. "  = " .. QueryUtils.Number(price)
    end
    return ShortAgo(now - time) .. "  " .. stack
end

---@param shown integer rows in the list
---@param matched integer rows that matched
---@param noun string "item" or "sale"
---@return string "412 items", "300 of 4,212 sales"
function BrowseUtils.CountText(shown, matched, noun)
    local plural = matched == 1 and noun or (noun .. "s")
    if shown < matched then
        return string.format("%s of %s %s", QueryUtils.Number(shown), QueryUtils.Number(matched), plural)
    end
    return string.format("%s %s", QueryUtils.Number(matched), plural)
end

GSL.BrowseUtils = BrowseUtils
