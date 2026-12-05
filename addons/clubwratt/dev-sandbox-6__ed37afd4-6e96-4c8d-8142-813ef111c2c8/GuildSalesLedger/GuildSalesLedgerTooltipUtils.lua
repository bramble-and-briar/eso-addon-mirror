-- GuildSalesLedgerTooltipUtils.lua: the ledger's words about an item or a sale (pure).
local GSL = GuildSalesLedger
local QueryUtils = GSL.QueryUtils

local TooltipUtils = {}

local GOLD = "|cDBC14D"   -- the gold TSC Price Fetcher writes its prices in
local OFF = "|r"

local function Gold(text)
    return GOLD .. text .. OFF
end

---@param days integer 0 for everything held
---@return string "24 hours", "7 days", "all kept"
function TooltipUtils.Stretch(days)
    if days <= 0 then
        return "all kept"
    elseif days == 1 then
        return "24 hours"
    end
    return tostring(days) .. " days"
end

---@param average number the ledger's average for one
---@param tscAverage number|nil TSC Price Fetcher's
---@return string|nil "4% above TSC", "level with TSC"; nil without a TSC price
function TooltipUtils.AgainstTsc(average, tscAverage)
    if type(tscAverage) ~= "number" or tscAverage <= 0 or average <= 0 then
        return nil
    end
    local percent = math.floor((average - tscAverage) / tscAverage * 100 + 0.5)
    if percent == 0 then
        return "level with TSC"
    end
    return string.format("%d%% %s TSC", math.abs(percent), percent > 0 and "above" or "below")
end

---The lines an item's tooltip gets.
---@param totals GuildSalesLedgerTotals over the tooltip's stretch
---@param item integer
---@param now integer seconds since 1970
---@param days integer the stretch
---@param tscAverage number|nil
---@return string[]|nil lines nil where the ledger never saw the item sold
function TooltipUtils.Lines(totals, item, now, days, tscAverage)
    local last = totals.last[item]
    if not last then
        return nil
    end
    local count = totals.count[item] or 0
    local lastLine = string.format("Last sold %s at %s", QueryUtils.Ago(now - last), Gold(QueryUtils.Each(totals.lastUnit[item] or 0)))
    if count == 0 then
        return { string.format("Guild sales: none in %s", TooltipUtils.Stretch(days)), lastLine }
    end
    local units = totals.units[item] or 0
    local sold = string.format("Guild sales, %s: %s %s", TooltipUtils.Stretch(days), Gold(QueryUtils.Number(count)), count == 1 and "sale" or "sales")
    if units ~= count then
        sold = sold .. string.format(", %s units", Gold(QueryUtils.Number(units)))
    end
    local average = QueryUtils.Average(totals, item)
    local lo, hi = totals.lo[item] or average, totals.hi[item] or average
    local price = "Guild avg: " .. Gold(QueryUtils.Each(average))
    if QueryUtils.Each(lo) ~= QueryUtils.Each(hi) then
        price = price .. string.format(" (%s - %s)", QueryUtils.Each(lo), QueryUtils.Each(hi))
    end
    local against = TooltipUtils.AgainstTsc(average, tscAverage)
    if against then
        price = price .. ", " .. against
    end
    return { sold, price, lastLine }
end

---What the ledger screen says beside an item row.
---@param totals GuildSalesLedgerTotals over the screen's stretch
---@param item integer
---@param now integer
---@param tscAverage number|nil
---@return string
function TooltipUtils.ItemDetails(totals, item, now, tscAverage)
    local count, units, gold = totals.count[item] or 0, totals.units[item] or 0, totals.gold[item] or 0
    local average = QueryUtils.Average(totals, item)
    local lines = {
        "Sales: " .. Gold(QueryUtils.Number(count)),
        "Units sold: " .. Gold(QueryUtils.Number(units)),
        "Gold paid: " .. Gold(QueryUtils.Number(gold)),
        "Average for one: " .. Gold(QueryUtils.Each(average)),
        "Lowest for one: " .. Gold(QueryUtils.Each(totals.lo[item] or 0)),
        "Highest for one: " .. Gold(QueryUtils.Each(totals.hi[item] or 0)),
    }
    if units > 0 and count > 0 then
        lines[#lines + 1] = "Average stack: " .. Gold(QueryUtils.Each(units / count))
    end
    local last = totals.last[item]
    if last then
        lines[#lines + 1] = string.format("Last sold: %s at %s", QueryUtils.Ago(now - last), Gold(QueryUtils.Each(totals.lastUnit[item] or 0)))
    end
    if type(tscAverage) == "number" and tscAverage > 0 then
        lines[#lines + 1] = string.format("TSC average: %s (%s)", Gold(QueryUtils.Each(tscAverage)), TooltipUtils.AgainstTsc(average, tscAverage) or "")
    end
    return table.concat(lines, "\n")
end

---What the ledger screen says beside a sale row.
---@param sale GuildSalesLedgerSale
---@param guildName string
---@param now integer
---@return string
function TooltipUtils.SaleDetails(sale, guildName, now)
    local quantity, price, time = sale[2], sale[3], sale[4]
    local lines = {
        "Quantity: " .. Gold(QueryUtils.Number(quantity)),
        "Price: " .. Gold(QueryUtils.Number(price)),
        "For one: " .. Gold(QueryUtils.Each(price / math.max(1, quantity))),
        "Sold: " .. QueryUtils.Ago(now - time),
        "Guild: " .. tostring(guildName),
    }
    if sale[5] == 1 then
        lines[#lines + 1] = "Your sale"
    end
    return table.concat(lines, "\n")
end

GSL.TooltipUtils = TooltipUtils
