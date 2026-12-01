-- LibGuildWeekStats - item pricing
-- Order: Master Merchant (average) -> Master Merchant (Bonanza) -> TTC -> vendor value (NPC)

local lib = LibGuildWeekStats
local internal = lib.internal

lib.PRICE_SOURCE_MM = "MM"
lib.PRICE_SOURCE_MM_BONANZA = "MM-Bonanza"
lib.PRICE_SOURCE_TTC = "TTC"
lib.PRICE_SOURCE_VENDOR = "NPC"
lib.PRICE_SOURCE_NONE = "none"

local priceCache = {}

function lib:ClearPriceCache()
    ZO_ClearTable(priceCache)
end

function lib:IsMasterMerchantReady()
    return MasterMerchant ~= nil and MasterMerchant.isInitialized == true and MasterMerchant.GetTooltipStats ~= nil
end

local function GetMasterMerchantPrice(itemLink)
    if not lib:IsMasterMerchantReady() then return nil end
    local ok, stats = pcall(MasterMerchant.GetTooltipStats, MasterMerchant, itemLink, true, false)
    if ok and stats and stats.avgPrice and stats.avgPrice > 0 then
        return stats.avgPrice, lib.PRICE_SOURCE_MM
    end
    ok, stats = pcall(MasterMerchant.GetTooltipStats, MasterMerchant, itemLink, false, false)
    if ok and stats then
        if stats.avgPrice and stats.avgPrice > 0 then
            return stats.avgPrice, lib.PRICE_SOURCE_MM
        end
        if stats.bonanzaPrice and stats.bonanzaPrice > 0 then
            return stats.bonanzaPrice, lib.PRICE_SOURCE_MM_BONANZA
        end
    end
    return nil
end

local function GetTTCPrice(itemLink)
    if not TamrielTradeCentrePrice or not TamrielTradeCentrePrice.GetPriceInfo then return nil end
    local ok, info = pcall(TamrielTradeCentrePrice.GetPriceInfo, TamrielTradeCentrePrice, itemLink)
    if not ok or not info then return nil end
    local price = (info.SaleAvg and info.SaleAvg > 0 and info.SaleAvg)
        or (info.SuggestedPrice and info.SuggestedPrice > 0 and info.SuggestedPrice)
        or (info.Avg and info.Avg > 0 and info.Avg)
    if price then
        return price, lib.PRICE_SOURCE_TTC
    end
    return nil
end

local function GetVendorPrice(itemLink)
    local value = GetItemLinkValue(itemLink, false)
    if value and value > 0 then
        return value, lib.PRICE_SOURCE_VENDOR
    end
    return nil
end

--- Unit price of an item.
--- @return number price unit price (0 if unknown)
--- @return string source one of the lib.PRICE_SOURCE_* constants
function lib:GetItemPrice(itemLink)
    if not itemLink or itemLink == "" then return 0, lib.PRICE_SOURCE_NONE end
    local cached = priceCache[itemLink]
    if cached then return cached[1], cached[2] end

    local price, source = GetMasterMerchantPrice(itemLink)
    if not price then price, source = GetTTCPrice(itemLink) end
    if not price then price, source = GetVendorPrice(itemLink) end
    if not price then price, source = 0, lib.PRICE_SOURCE_NONE end

    -- only cache if MM was ready (otherwise try MM again later)
    if lib:IsMasterMerchantReady() or not MasterMerchant then
        priceCache[itemLink] = { price, source }
    end
    return price, source
end
