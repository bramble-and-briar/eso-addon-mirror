local A = ALTHarvestItems
local function L(key) return A:T(key) end
local function Number(value, zeroAllowed)
    value = tonumber(value)
    if value and value == value and value < math.huge and (value > 0 or zeroAllowed and value == 0) then
        return value
    end
end
-- Optional external price providers may fail; the native fallback below is called directly.
local function Safe(method, ...)
    if type(method) ~= "function" then return nil end
    local ok, value = pcall(method, ...)
    if ok then return value end
end
function A:AGSPrice(id)
    if type(AwesomeGuildStore_Data) ~= "table" then return end
    local account = AwesomeGuildStore_Data[GetWorldName() .. GetDisplayName()]
    if type(account) ~= "table" or type(account.lastSoldPricePerUnit) ~= "table" then return end
    -- Verified in AGS SellTabWrapper: material identifiers are plain item-ID strings.
    return Number(account.lastSoldPricePerUnit[tostring(id)])
end
-- All displays select the same gross quote. Only native materials use an ID;
-- equipment and other variants retain their complete link identity.
function A:SharedGrossQuote(link,id)
    local sale=self.InventoryConfirmedSale and self:InventoryConfirmedSale(link)
    local price=id and Number(self.db.manualPrices[id],true)
    local source=price~=nil and 'manual' or nil
    if price==nil and id and self.db.options.useAGS then
        price = self:AGSPrice(id)
        if price then source = 'ags' end
    end
    if price~=nil then
        if sale and math.abs(sale.unit-price)<.000001 then return price,'own',sale end
        return price,source
    end
    if sale then return sale.unit,'own',sale end
    local key=id or link
    local cached=self.priceCache[key]
    if cached and self.Now()-cached.at<60 then return cached.value,cached.source end
    if not price and self.db.options.useTTC and TamrielTradeCentrePrice then
        local data = Safe(TamrielTradeCentrePrice.GetPriceInfo, TamrielTradeCentrePrice, link)
        if type(data) == "table" then
            price = Number(data.SuggestedPrice)
            if price then source = 'ttcSuggested'
            else
                price = Number(data.Avg)
                if price then source = 'ttcAverage' end
            end
        end
    end
    if not price and self.db.options.useATT then
        local sales = ArkadiusTradeTools and ArkadiusTradeTools.Modules and ArkadiusTradeTools.Modules.Sales
        if sales then
            price = Number(Safe(sales.GetAveragePricePerItem, sales, link, GetTimeStamp() - 30 * 86400))
            if price then source = 'att' end
        end
    end
    if not price and self.db.options.useMM and MasterMerchant then
        local data = Safe(MasterMerchant.itemStats, MasterMerchant, link, false)
        if type(data) == "table" then
            price = Number(data.avgPrice)
            if price then source = 'mm' end
        end
    end
    if price == nil and id then
        price = Number(GetItemLinkValue(link, false), true)
        if price ~= nil then source = 'npc' end
    end
    source = source or 'none'
    self.priceCache[key] = { value = price, source = source, at = self.Now() }
    return price, source
end
function A:QuoteSourceText(source)
    local keys={manual='CUSTOM_UNIT_PRICE',ags='AGS_LAST_OWN_LISTING_PRICE',own='IP_CONFIRMED_PRICE',
        ttcSuggested='TTC_SUGGESTED_PRICE',ttcAverage='TTC_AVERAGE_LISTING_PRICE',att='ATT_AVERAGE_SALES_30_DAYS',
        mm='MM_AVERAGE_SALES_PER_MM_SETTINGS',npc='NPC_VENDOR_PRICE_FALLBACK',none='NO_PRICE_AVAILABLE'}
    return L(keys[source] or 'NO_PRICE_AVAILABLE')
end
function A:GrossPrice(id)
    local price,source,sale=self:SharedGrossQuote(self.Link(id),id)
    return price,self:QuoteSourceText(source),source,sale
end
function A:RefreshPrices()
    self.settingsDirty = true
    self.priceCache = {}
    self:QueueRefresh()
end
function A:SetManualPrice(id, text)
    text = text:match("^%s*(.-)%s*$")
    if text == "" then self.db.manualPrices[id] = nil
    else
        local value = Number((text:gsub(",", ".")), true)
        if not value then return false end
        self.db.manualPrices[id] = value
    end
    self:RefreshPrices()
    return true
end

function A:Price(id)
    local gross,source=self:GrossPrice(id)
    return self:DisplayMaterialValue(gross),source
end
function A:DisplayMaterialValue(gross)
    if gross==nil then return end
    return self.db.options.guildTrader and gross*.93 or gross
end
function A:PriceFeeLabel()
    return self:T(self.db.options.guildTrader and 'IP_AFTER_FEES' or 'IP_BEFORE_FEES')
end
function A:SetGuildTrader(enabled)
    self.db.options.guildTrader=enabled==true
    self:RefreshPrices()
    if self.mainSettings then self:RefreshMainSettings() end
end
