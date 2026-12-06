-- GuildSalesLedgerListingUtils.lua: a listing's price for one, where it starts and how it steps (pure).
local GSL = GuildSalesLedger
local QueryUtils = GSL.QueryUtils

local ListingUtils = {}

-- From this price for one upward a start price is a whole number for one: rounding it down
-- moves it by under 1%. Below, the stack's total is rounded down instead.
ListingUtils.WHOLE_FROM = 100
ListingUtils.MAX_PERCENT = 20

local EPSILON = 1e-6

---@param price number a stack's price
---@param stack integer
---@return number the price for one
function ListingUtils.Each(price, stack)
    return price / math.max(1, stack)
end

---The price for one a listing starts at: the average less a percentage.
---@param average number the average for one
---@param percent number how far below it, in percent
---@return number
function ListingUtils.StartEach(average, percent)
    local each = average * (1 - math.max(0, math.min(ListingUtils.MAX_PERCENT, percent)) / 100)
    if each >= ListingUtils.WHOLE_FROM then
        each = math.floor(each + EPSILON)
    end
    return each
end

---@param each number the price for one
---@param stack integer
---@return integer the stack's price, at least 1
function ListingUtils.Total(each, stack)
    return math.max(1, math.floor(each * math.max(1, stack) + EPSILON))
end

---The stack's price one whole gold for one lower or higher: 348.5 steps down to 348 and up to 349.
---@param price number the stack's price now
---@param stack integer
---@param direction integer -1 or 1
---@return integer the stack's price after the step
function ListingUtils.Step(price, stack, direction)
    local each = ListingUtils.Each(price, stack)
    local stepped
    if direction < 0 then
        stepped = math.ceil(each - EPSILON) - 1
    else
        stepped = math.floor(each + EPSILON) + 1
    end
    return ListingUtils.Total(math.max(1, stepped), stack)
end

---@param price number the stack's price
---@param stack integer
---@return string "349" for a whole price for one, else cut to two decimals ("349.99")
function ListingUtils.EachText(price, stack)
    stack = math.max(1, stack)
    if price % stack == 0 then
        return QueryUtils.Number(price / stack)
    end
    local cut = math.floor(price / stack * 100 + EPSILON) / 100
    local whole = math.floor(cut)
    return QueryUtils.Number(whole) .. string.sub(string.format("%.2f", cut - whole), 2)
end

---@param each number the listing's price for one
---@param average number|nil the average it is set against
---@return string|nil "3.1% below", "0.4% above", "level"; nil without an average
function ListingUtils.Against(each, average)
    if type(average) ~= "number" or average <= 0 then
        return nil
    end
    local percent = (each - average) / average * 100
    if math.abs(percent) < 0.05 then
        return "level"
    end
    local figure = string.gsub(string.format("%.1f", math.abs(percent)), "%.0$", "")
    return figure .. "% " .. (percent > 0 and "above" or "below")
end

---The start price's button, naming what it starts from: "3% Under Listed", "3% Under Market",
---"3% Under Guild", "3% Under TSC".
---@param percent number
---@param base "listed"|"market"|"guild"|"tsc"
---@return string
function ListingUtils.StartLabel(percent, base)
    local name = base == "listed" and "Listed" or base == "market" and "Market" or base == "tsc" and "TSC" or "Guild"
    if percent <= 0 then
        return base == "listed" and "At Cheapest Listed" or base == "market" and "At Market Price" or "At " .. name .. " Avg"
    end
    return string.format("%d%% Under %s", math.floor(percent), name)
end

ListingUtils.MODE_LABELS = { fair = "Fair Price", quick = "Quick Sell" }

---@param mode "fair"|"quick"
---@return "fair"|"quick" the other of the two
function ListingUtils.OtherMode(mode)
    return mode == "quick" and "fair" or "quick"
end

---@param base "listed"|"market"|"guild"|"tsc"|nil
---@return string what a start price is under, for the log
function ListingUtils.BaseText(base)
    if base == "listed" then
        return "the cheapest listing seen"
    end
    if base == "market" then
        return "the third-cheapest listing over every trader known, a crowd under the average"
    end
    return base == "guild" and "the guild average" or "the TSC average"
end

GSL.ListingUtils = ListingUtils
