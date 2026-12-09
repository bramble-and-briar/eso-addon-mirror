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

-- A price for one ends in 9 (0.50.0; James, 2026-12-07: "determine how to use the number 9, like selling something for
-- 249 is better than 250 ... if the unit price can account for that, I think it could help sales and for me to list
-- items easier and quicker."): from NINE_FROM for one up, a start price and a bumped price go to the nearest whole
-- number that ends in 9, down where two are as near, where that moves a start price NINE_SHARE of itself or less (250
-- to 249, 258 to 259, 1,000 to 999; 105 stays: 109, its nearest, is 3.8% away). The share is under the start price's
-- percentage (GSL.Fixed.listPercent, 3), so a start price never comes out over what it is under. A bumped price
-- always lands on one (Bump, below).
ListingUtils.NINE_FROM = 100
ListingUtils.NINE_SHARE = 0.02

---@param each number a price for one
---@return number the nearest whole price ending in 9, where that is NINE_SHARE of it or less away; else the price as given
function ListingUtils.Nine(each)
    if each < ListingUtils.NINE_FROM then
        return each
    end
    local under = math.floor((each + 1 + EPSILON) / 10) * 10 - 1
    local nine = (each - under <= under + 10 - each + EPSILON) and under or under + 10
    if math.abs(nine - each) <= each * ListingUtils.NINE_SHARE + EPSILON then
        return nine
    end
    return each
end

---The stack's price a step down or up, the step a share of a base price (the listing's Fair Price where it has one), as
---TSC Price Fetcher's bumpers step by a share of its average (the owner, 2026-12-07: "I want the bumpers to be able to
---go up and down a certain percentage, similar to what the TSE price fetcher lets you do."). From NINE_FROM for one the
---price always lands on one that ends in 9: the nearest to the stepped price, the nearer to where it came from where
---two are as near, and the next such one in the step's direction where the step is too small to reach another. So
---with a base given (the step the same both ways; with none it is a share of the price now and changes with it),
---from a price that ends in 9, as many presses up as down come back to it (the tie rule is what makes that hold: 299
---up by 15 is 314, between 309 and 319, and goes to 309; 309 down by 15 is 294, between 289 and 299, and goes to 299).
---A price that does not end in 9 (a start price more than NINE_SHARE from one, a typed one) is on one after its first
---press. Under NINE_FROM for one the step is exact.
---@param price number the stack's price now
---@param stack integer
---@param direction integer -1 or 1
---@param baseEach number|nil the base's price for one; nil: the price now
---@param percent number the step, in percent of the base
---@return integer the stack's price after the step, at least 1
function ListingUtils.Bump(price, stack, direction, baseEach, percent)
    stack = math.max(1, stack)
    local now = price / stack
    local step = math.max(1 / stack, (baseEach or now) * percent / 100)
    local each = math.max(1 / stack, now + (direction < 0 and -step or step))
    if each >= ListingUtils.NINE_FROM then
        local under = math.floor((each + 1 + EPSILON) / 10) * 10 - 1
        local below, above = each - under, under + 10 - each
        local nine
        if math.abs(below - above) <= EPSILON then
            nine = direction > 0 and under or under + 10       -- as near to both: the one nearer to where it came from
        else
            nine = below < above and under or under + 10
        end
        if direction < 0 and nine >= now - EPSILON then
            nine = nine - 10
        elseif direction > 0 and nine <= now + EPSILON then
            nine = nine + 10
        end
        each = nine
    end
    local total = ListingUtils.Total(each, stack)
    if direction < 0 and total >= price then
        total = math.max(1, price - 1)
    elseif direction > 0 and total <= price then
        total = price + 1
    end
    return total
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

-- The Create Listing screen's palette (gsl-ux2; James, 2026-12-08 about 02:20: "Listing fee should be a negative red
-- number, house cut should be a negative red number, and profit should be a plus gold number." and "feel free to use more
-- colors throughout that UI. Whatever you think will be useful, like if things are good or bad, or if they're worth a lot,
-- you could use gold, purple, and green. ... I don't think we want to disincentivize a user if they're trying to sell it
-- quickly"). One meaning a tone; ListingActions turns a tone into the game's colour:
--   cost  red    gold that leaves the player's purse: Listing Fee, House Cut, a flip's loss
--   gain  gold   gold he keeps: Profit, a flip's gain
--   ahead green  his price stands first in line: the price for one at or under the cheapest listing seen (Low Price)
-- Every other figure is the row's own white: a price under the Fair Price, chosen to sell fast, is never painted as bad.
ListingUtils.TONES = { cost = "cost", gain = "gain", ahead = "ahead" }

---A sum of gold as the screen writes it with its sign: by the one writer of signed gold (QueryUtils.SignedGold), and
---its tone, a gain or a cost; none for nothing.
---@param amount number gold, below 0 where it leaves the purse
---@return string "+6.99K", "-76", "0"
---@return string|nil tone "gain", "cost"; nil for 0
function ListingUtils.Signed(amount)
    local text = QueryUtils.SignedGold(amount)
    local first = string.sub(text, 1, 1)
    return text, first == "+" and ListingUtils.TONES.gain or first == "-" and ListingUtils.TONES.cost or nil
end

ListingUtils.MODE_LABELS = { fair = "Fair Price", quick = "Quick Sell" }

---Beside the start price's name on the Create Listing screen's first row: what it is under; for a Quick Sell
---that comes to the Fair Price (nothing to beat under it), that it is the same.
---@param mode "fair"|"quick"
---@param percent number
---@param base "listed"|"market"|"guild"|"tsc"
---@param same boolean the two start prices come to the same
---@return string
function ListingUtils.UnderLabel(mode, percent, base, same)
    if mode == "quick" and same then
        return "Same As Fair Price"
    end
    return ListingUtils.StartLabel(percent, base)
end

---Beside the start price's name once the price shown is no longer that start price (a bumper, a step, a typed price):
---how the price for one lies against the listing's Fair Price, "5% over Fair Price", "At Fair Price".
---@param each number the price shown, for one
---@param fairEach number the listing's Fair Price for one
---@return string
function ListingUtils.AgainstFair(each, fairEach)
    local against = QueryUtils.Against(each, fairEach)
    if not against or against == "level" then
        return "At Fair Price"
    end
    return against .. " Fair Price"
end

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

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("ListingUtils")
end
