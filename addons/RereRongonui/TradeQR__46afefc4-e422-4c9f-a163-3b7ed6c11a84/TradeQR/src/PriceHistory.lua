-- Price statistics of an item, computed from the guild store sales of every guild the account is in.
--
-- Reads only the local guild history cache: it never sends requests, so it cannot slow down SaleWatcher
-- (add-on requests share one low-priority queue). The cache grows by itself with SaleWatcher polls.
-- Nothing is saved: the cache is scanned when a price is asked for, which costs no SavedVariables space.
local PriceHistory = ZO_InitializingObject:Subclass()

local WRIT_FIRST_FIELD = 7
local WRIT_LAST_FIELD = 12

-- Returns statistics for the item, always with the size of the history that was read:
-- historySales, oldestSaleS (nil without sales), saleCount and, when saleCount > 0,
-- minUnitPrice, medianUnitPrice, maxUnitPrice, lastUnitPrice, lastSaleS.
function PriceHistory:GetStats(itemLink)
    local nowS = GetTimeStamp()
    local itemId = GetItemLinkItemId(itemLink)
    local itemKey = self:BuildItemKey(itemLink)
    local stats = { historySales = 0, saleCount = 0 }
    local unitPrices = {}

    for guildIndex = 1, GetNumGuilds() do
        self:ForEachSale(GetGuildId(guildIndex), nowS, function(timestampS, saleLink, quantity, price)
            stats.historySales = stats.historySales + 1
            if not stats.oldestSaleS or timestampS < stats.oldestSaleS then
                stats.oldestSaleS = timestampS
            end
            -- The id check is cheap and discards nearly every sale before the full key is built.
            if GetItemLinkItemId(saleLink) ~= itemId or self:BuildItemKey(saleLink) ~= itemKey then
                return
            end
            local unitPrice = price / quantity
            table.insert(unitPrices, unitPrice)
            if not stats.lastSaleS or timestampS > stats.lastSaleS then
                stats.lastSaleS = timestampS
                stats.lastUnitPrice = unitPrice
            end
        end)
    end

    self:AddPriceStats(stats, unitPrices)
    return stats
end

-- How much history a guild offers for prices (shown by "/tradeqr diag"): sales read, oldest timestamp.
function PriceHistory:GetGuildDepth(guildId)
    local saleCount, oldestSaleS = 0, nil
    self:ForEachSale(guildId, GetTimeStamp(), function(timestampS)
        saleCount = saleCount + 1
        if not oldestSaleS or timestampS < oldestSaleS then
            oldestSaleS = timestampS
        end
    end)
    return saleCount, oldestSaleS
end

function PriceHistory:AddPriceStats(stats, unitPrices)
    stats.saleCount = #unitPrices
    if stats.saleCount == 0 then
        return
    end
    table.sort(unitPrices)
    stats.minUnitPrice = unitPrices[1]
    stats.maxUnitPrice = unitPrices[#unitPrices]
    stats.medianUnitPrice = self:GetMedian(unitPrices)
end

function PriceHistory:GetMedian(sortedValues)
    local middle = math.floor(#sortedValues / 2)
    if #sortedValues % 2 == 1 then
        return sortedValues[middle + 1]
    end
    return (sortedValues[middle] + sortedValues[middle + 1]) / 2
end

-- Calls callback(timestampS, itemLink, quantity, price) for the cached sales in the price window, newest first.
function PriceHistory:ForEachSale(guildId, nowS, callback)
    local oldestS = nowS - TradeQR.priceWindowSeconds
    local newestIndex, oldestIndex = GetGuildHistoryEventIndicesForTimeRange(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER, nowS, oldestS)
    if not newestIndex then
        return
    end
    -- Index 1 is the newest event: the cap drops the oldest ones.
    local lastIndex = math.min(oldestIndex, newestIndex + TradeQR.maxPriceEventsPerGuild - 1)
    for eventIndex = newestIndex, lastIndex do
        local _, timestampS, isRedacted, eventType, _, _, itemLink, quantity, price = GetGuildHistoryTraderEventInfo(guildId, eventIndex)
        if not isRedacted and eventType == GUILD_HISTORY_TRADER_EVENT_ITEM_SOLD and quantity > 0 then
            callback(timestampS, itemLink, quantity, price)
        end
    end
end

-- Two links with the same key are the same goods for pricing. The whole link cannot be compared: it also
-- holds details that do not matter here (style, crafted flag, charges, enchantment).
function PriceHistory:BuildItemKey(itemLink)
    local parts = {
        GetItemLinkItemId(itemLink),
        GetItemLinkFunctionalQuality(itemLink),
        GetItemLinkRequiredLevel(itemLink),
        GetItemLinkRequiredChampionPoints(itemLink),
        GetItemLinkTraitType(itemLink),
    }
    local itemType = GetItemLinkItemType(itemLink)
    if itemType == ITEMTYPE_POTION or itemType == ITEMTYPE_POISON then
        -- The last link field holds the effects.
        local fields = self:GetLinkFields(itemLink)
        table.insert(parts, fields[#fields] or "")
    elseif itemType == ITEMTYPE_MASTER_WRIT then
        -- What to craft is in the writ fields, the voucher reward in the last one.
        local fields = self:GetLinkFields(itemLink)
        for fieldIndex = WRIT_FIRST_FIELD, WRIT_LAST_FIELD do
            table.insert(parts, fields[fieldIndex] or "")
        end
        table.insert(parts, fields[#fields] or "")
    end
    return table.concat(parts, ":")
end

-- "|H1:item:<id>:<subtype>:...|h|h" -> { "<id>", "<subtype>", ... }
function PriceHistory:GetLinkFields(itemLink)
    local fields = {}
    local data = string.match(itemLink, "|H%d:item:([^|]*)") or ""
    for field in string.gmatch(data, "[^:]+") do
        table.insert(fields, field)
    end
    return fields
end

TradeQR.PriceHistory = PriceHistory
