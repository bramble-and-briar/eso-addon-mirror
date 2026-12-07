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

---How a listing's price for one lies against an average, by the one writer of a price against another
---(QueryUtils.Against; gsl-same, 2026-12-07; the owner, 2026-12-07: "there should be a focus on consistency:
---pretty much looking for where values surface in different places, making sure all the values are correct and
---the same everywhere."): whole percent, a half away from zero, under and over. Through 0.39.0 this screen alone
---wrote one decimal and "below" / "above" ("3.1% below"), where a tooltip said "20% under".
---@param each number the listing's price for one
---@param average number|nil the average it is set against
---@return string|nil "3% under", "2% over", "level"; nil without an average
function ListingUtils.Against(each, average)
    return QueryUtils.Against(each, average)
end

---The start price's button, naming what it starts from: "3% Under Listed", "3% Under Fair Price",
---"3% Under Guild", "3% Under TSC".
---(gsl-same, 2026-12-07: the base "market" is the Fair Price, and is named so here as on every tooltip, the card and
---this screen's own first row; through 0.39.0 "3% Under Market" and "At Market Price", the one place that called the
---Fair Price "Market". The owner, 2026-12-07: "making sure all the values are correct and the same everywhere.")
---@param percent number
---@param base "listed"|"market"|"guild"|"tsc"
---@return string
function ListingUtils.StartLabel(percent, base)
    -- ("sales": the median of its known sales, sales first; "3% Under Sales", "At Sales Price". The merge of 0.35.0 into sales-first, gap 2.)
    local name = base == "listed" and "Listed" or base == "market" and "Fair Price" or base == "tsc" and "TSC" or base == "sold" and "Sold" or base == "sales" and "Sales" or "Guild"
    if percent <= 0 then
        return base == "listed" and "At Cheapest Listed" or base == "market" and "At Fair Price" or base == "sales" and "At Sales Price" or "At " .. name .. " Avg"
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
    -- (2026-12-06, part C: the Fair Price is the Market's price, from the current listings over every
    -- trader known, and the Quick Sell the price to beat among them. Through part B "market" was "the
    -- third-cheapest listing over every trader known, a crowd under the average" and "listed" "the
    -- cheapest listing seen".)
    if base == "listed" then
        return "the price to beat among the current listings"
    end
    if base == "market" then
        return "the Market's price, from the current listings over every trader known"
    end
    if base == "sold" then
        return "what listings of it at other traders probably sold for"
    end
    if base == "sales" then
        return "the median of its known sales"
    end
    return base == "guild" and "the guild average" or "the TSC average"
end

GSL.ListingUtils = ListingUtils
