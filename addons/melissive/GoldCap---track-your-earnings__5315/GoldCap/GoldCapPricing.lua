GoldCap = GoldCap or {}
local GoldCap = GoldCap

function GoldCap:IsTTCAvailable()
    return TamrielTradeCentrePrice ~= nil
        and TamrielTradeCentrePrice.GetPriceInfo ~= nil
        and TamrielTradeCentrePrice.PriceTable ~= nil
end

function GoldCap:GetTTCUnitPrice(itemLink)
    if not self:IsTTCAvailable() then
        return nil, nil
    end

    local priceInfo = TamrielTradeCentrePrice:GetPriceInfo(itemLink)
    if not priceInfo then
        return nil, nil
    end

    local source = self.sv and self.sv.priceSource or "suggested"
    local unitPrice = nil

    if source == "saleAvg" then
        unitPrice = priceInfo.SaleAvg or priceInfo.SuggestedPrice or priceInfo.Avg
    elseif source == "avg" then
        unitPrice = priceInfo.Avg or priceInfo.SuggestedPrice or priceInfo.SaleAvg
    elseif source == "min" then
        unitPrice = priceInfo.Min or priceInfo.SuggestedPrice or priceInfo.Avg
    else
        -- Default: "suggested"
        unitPrice = priceInfo.SuggestedPrice or priceInfo.SaleAvg or priceInfo.Avg
    end

    return unitPrice, priceInfo
end

function GoldCap:GetItemKey(itemLink)
    if not itemLink or itemLink == "" then
        return nil
    end

    local itemId = GetItemLinkItemId(itemLink)
    if not itemId or itemId == 0 then
        return itemLink:match("|H%d:(item:[^|]+)|h") or itemLink
    end

    local quality = GetItemLinkQuality(itemLink)
    local reqLevel = GetItemLinkRequiredLevel(itemLink)
    local reqCP = GetItemLinkRequiredChampionPoints(itemLink)
    local traitType = GetItemLinkTraitInfo(itemLink)
    local armorType = GetItemLinkArmorType(itemLink)
    local itemType = GetItemLinkItemType(itemLink)

    -- Include potion/poison effect payload so different crafted potions stay distinct
    local extra = 0
    if itemType == ITEMTYPE_POTION or itemType == ITEMTYPE_POISON then
        local params = { ZO_LinkHandler_ParseLink(itemLink) }
        extra = params[24] or 0
    end

    return string.format("%d:%d:%d:%d:%d:%d:%s", itemId, quality, reqLevel, reqCP, traitType, armorType, tostring(extra))
end

function GoldCap:IsItemUntradeable(itemLink, isStolen)
    if isStolen then
        return true
    end
    if IsItemLinkBound(itemLink) then
        return true
    end
    local bindType = GetItemLinkBindType(itemLink)
    if bindType == BIND_TYPE_ON_PICKUP or bindType == BIND_TYPE_ON_PICKUP_BACKPACK then
        return true
    end
    return false
end

function GoldCap:EvaluateItem(itemLink, quantity, isStolen)
    if not itemLink or itemLink == "" then
        return nil
    end

    quantity = quantity or 1

    -- Native ESO vendor sell price (per unit)
    local vendorUnit = GetItemLinkValue(itemLink, false)
    local vendorTotal = vendorUnit * quantity

    local isUntradeable = self:IsItemUntradeable(itemLink, isStolen)
    local ttcUnit = nil
    local priceInfo = nil

    if not (self.sv.vendorBoundAndStolen and isUntradeable) then
        ttcUnit, priceInfo = self:GetTTCUnitPrice(itemLink)
    end

    local marketGross = nil
    local usedMarket = false

    if ttcUnit and ttcUnit > 0 then
        local gross = ttcUnit * quantity
        local threshold = self.sv.minMarketThreshold or 0
        if gross >= threshold and gross > vendorTotal then
            marketGross = gross
            usedMarket = true
        end
    end

    local potentialTotal = usedMarket and (marketGross * self:GetTraderFeeMultiplier()) or vendorTotal

    return {
        itemLink = itemLink,
        quantity = quantity,
        vendorUnit = vendorUnit,
        vendorTotal = vendorTotal,
        ttcUnit = ttcUnit,
        priceInfo = priceInfo,
        marketGross = marketGross,
        potentialTotal = potentialTotal,
        usedMarket = usedMarket,
        isUntradeable = isUntradeable,
    }
end
