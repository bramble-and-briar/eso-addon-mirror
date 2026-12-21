-- Garage Sale pricing module
-- Suggest(itemLink, stack, adjustPct) -> totalPrice, info   (or nil, reasonString)
--
-- Source order: Tamriel Trade Centre, then Master Merchant.
-- Base price = the source's average (capped for TTC), per unit.
-- Then we apply a discount made of:
--   * a demand undercut (slow sellers get undercut more),
--   * a stack-size discount (bigger listings get a lower unit price),
--   * a per-item adjustment you set in the marked-items window.
-- The total discount is clamped to [0, MAX_TOTAL_DISCOUNT], so we never price
-- above the base price (and therefore never above the TTC cap).

GarageSale = GarageSale or {}
local GS = GarageSale
GS.Pricing = GS.Pricing or {}
local P = GS.Pricing

-------------------------------------------------------------------------------
-- Tunables. These numbers are starting guesses; adjust after watching what
-- actually sells.
-------------------------------------------------------------------------------
-- Each tier is { minimum, discount }, checked from highest to lowest.

-- TTC demand = sales count / listing count (higher means it sells faster).
P.TTC_DEMAND_TIERS = {
    { 1.0, 0.03 },
    { 0.3, 0.08 },
    { 0.1, 0.15 },
}

-- MM demand = sales per day over MM's recorded history.
P.MM_DEMAND_TIERS = {
    { 2.0, 0.03 },
    { 0.5, 0.08 },
    { 0.1, 0.15 },
}

-- Discount when demand falls below every tier (or there is no sales data).
P.NO_DEMAND_DISCOUNT = 0.25

-- Stack-size discount: { minimum stack size, discount }, highest first.
-- ESO listings have one flat unit price, so this is a lower unit price for
-- bigger listings (which also sorts better in unit-price searches).
P.STACK_TIERS = {
    { 200, 0.08 },
    { 100, 0.06 },
    { 50,  0.04 },
    { 25,  0.02 },
    { 10,  0.01 },
}

-- Upper limit on demand + stack + adjustment discounts combined.
P.MAX_TOTAL_DISCOUNT = 0.40

-- TTC's Avg can be dragged up by a few absurd listings, so we never base our
-- price on anything above SuggestedPrice * this multiplier. TTC documents its
-- suggested HIGH price as SuggestedPrice * 1.25, so 1.25 caps at that high
-- price (use 1.0 for the stricter cap at the suggested price itself).
-- The cap applies to the base price, so the final price is the cap minus the
-- discounts. It only applies to TTC data, and only when TTC reports a
-- suggested price.
P.SUGGESTED_PRICE_CAP = 1.25

-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------
local function Pct(x)
    return math.floor(x * 100 + 0.5)
end

local function TierDiscount(value, tiers, fallback)
    for _, tier in ipairs(tiers) do
        if value >= tier[1] then return tier[2] end
    end
    return fallback
end

-------------------------------------------------------------------------------
-- Source adapters. Each returns nil if it has no usable data, otherwise
-- { source, base (per unit), demand, demandText, tiers }
-------------------------------------------------------------------------------
local function FromTTC(itemLink)
    if not (TamrielTradeCentrePrice and TamrielTradeCentrePrice.GetPriceInfo) then
        return nil
    end
    -- pcall: this calls into another addon; a bug there shouldn't stop our posting run.
    local ok, info = pcall(TamrielTradeCentrePrice.GetPriceInfo, TamrielTradeCentrePrice, itemLink)
    if not ok or type(info) ~= "table" then return nil end

    local suggested = info.SuggestedPrice
    local base = info.Avg
    if not base or base <= 0 then
        base = suggested
    end
    if not base or base <= 0 then return nil end

    if suggested and suggested > 0 and base > suggested * P.SUGGESTED_PRICE_CAP then
        base = suggested * P.SUGGESTED_PRICE_CAP
    end

    local sales = info.SaleEntryCount or 0
    local listings = info.EntryCount or 0
    return {
        source = "TTC",
        base = base,
        demand = sales / math.max(listings, 1),
        demandText = string.format("%d sales / %d listings", sales, listings),
        tiers = P.TTC_DEMAND_TIERS,
    }
end

local function FromMM(itemLink)
    if not MasterMerchant or not MasterMerchant.isInitialized then return nil end
    if LibGuildStore and not LibGuildStore.guildStoreReady then return nil end

    -- pcall: this calls into another addon; a bug there shouldn't stop our posting run.
    local ok, stats = pcall(MasterMerchant.itemStats, MasterMerchant, itemLink, false)
    if not ok or type(stats) ~= "table" then return nil end
    if not stats.avgPrice or stats.avgPrice <= 0 then return nil end

    local sales = stats.numSales or 0
    local days = math.max(stats.numDays or 1, 1)
    return {
        source = "MM",
        base = stats.avgPrice,
        demand = sales / days,
        demandText = string.format("%d sales over %.0f days", sales, days),
        tiers = P.MM_DEMAND_TIERS,
    }
end

-------------------------------------------------------------------------------
-- Public API
--   adjustPct: per-item price adjustment in percent. Negative = cheaper,
--   positive = pricier (but never above the base price, see header).
-------------------------------------------------------------------------------
function P.Suggest(itemLink, stack, adjustPct)
    stack = stack or 1
    adjustPct = adjustPct or 0

    local data = FromTTC(itemLink) or FromMM(itemLink)
    if not data then
        return nil, "no price data from TTC or Master Merchant"
    end

    local demandDisc = TierDiscount(data.demand, data.tiers, P.NO_DEMAND_DISCOUNT)
    local stackDisc = TierDiscount(stack, P.STACK_TIERS, 0)
    local discount = demandDisc + stackDisc - adjustPct / 100
    discount = math.min(math.max(discount, 0), P.MAX_TOTAL_DISCOUNT)

    local unit = data.base * (1 - discount)
    local total = math.max(1, math.floor(unit * stack + 0.5))

    -- If the market price is no better than vendoring it, don't bother listing.
    local vendorUnit = GetItemLinkValue(itemLink)
    if total <= vendorUnit * stack then
        return nil, string.format(
            "market price (~%dg total) is at or below vendor value (%dg); vendor it instead",
            total, vendorUnit * stack)
    end

    local parts = { string.format("-%d%% demand", Pct(demandDisc)) }
    if stackDisc > 0 then
        table.insert(parts, string.format("-%d%% stack", Pct(stackDisc)))
    end
    if adjustPct ~= 0 then
        table.insert(parts, string.format("%+d%% adj", math.floor(adjustPct + 0.5)))
    end

    return total, {
        source = data.source,
        unit = unit,
        base = data.base,
        discountPct = Pct(discount),
        summary = string.format("%s avg %.1fg/unit (%s): %s => -%d%% total",
            data.source, data.base, data.demandText, table.concat(parts, ", "), Pct(discount)),
    }
end
