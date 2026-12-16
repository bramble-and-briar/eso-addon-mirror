-- Catalogue-only market acquisition values; never change global own-sale pricing.
local A=ALTHarvestItems
local function number(n) n=tonumber(n);return n and n==n and n>0 and n<math.huge and n or nil end
local function optional(fn,...)
    if type(fn)~='function' then return end
    local ok,result=pcall(fn,...);if ok then return result end -- external provider boundary
end
function A:RecipeMarketQuote(link)
    if IsItemLinkBound(link) then return nil,'bound' end
    self.recipeMarketCache=self.recipeMarketCache or {}
    local cached=self.recipeMarketCache[link]
    if cached and self.Now()-cached.at<60 then return cached.value,cached.source end
    local price,source
    if self.db.options.useTTC and TamrielTradeCentrePrice then
        local data=optional(TamrielTradeCentrePrice.GetPriceInfo,TamrielTradeCentrePrice,link)
        if type(data)=='table' then
            price=number(data.SuggestedPrice);source=price and 'ttcSuggested'
            if price==nil then price=number(data.Avg);source=price and 'ttcAverage' end
        end
    end
    if price==nil and self.db.options.useATT then
        local sales=ArkadiusTradeTools and ArkadiusTradeTools.Modules and ArkadiusTradeTools.Modules.Sales
        price=sales and number(optional(sales.GetAveragePricePerItem,sales,link,GetTimeStamp()-30*86400))
        if price~=nil then source='att' end
    end
    if price==nil and self.db.options.useMM and MasterMerchant then
        local data=optional(MasterMerchant.itemStats,MasterMerchant,link,false)
        price=type(data)=='table' and number(data.avgPrice) or nil
        if price~=nil then source='mm' end
    end
    source=source or 'none';self.recipeMarketCache[link]={at=self.Now(),value=price,source=source}
    return price,source
end
-- Sale averages and purchase estimates are deliberately separate. A cheap own
-- offer or TTC listing is not silently treated as a market's completed-sale mean.
function A:RecipeMarketSaleQuote(link)
    if IsItemLinkBound(link) then return nil,'bound' end
    self.recipeSaleCache=self.recipeSaleCache or {}
    local cached=self.recipeSaleCache[link]
    if cached and self.Now()-cached.at<60 then return cached.value,cached.source end
    local price,source,data
    if self.db.options.useTTC and TamrielTradeCentrePrice then
        data=optional(TamrielTradeCentrePrice.GetPriceInfo,TamrielTradeCentrePrice,link)
        if type(data)=='table' then
            price=number(data.SaleAvg)
            if data.SaleEntryCount~=nil and not number(data.SaleEntryCount) then price=nil end
            if data.SaleAmountCount~=nil and not number(data.SaleAmountCount) then price=nil end
            if price then source='ttcSales' end
        end
    end
    if price==nil and self.db.options.useATT then
        local sales=ArkadiusTradeTools and ArkadiusTradeTools.Modules and ArkadiusTradeTools.Modules.Sales
        price=sales and number(optional(sales.GetAveragePricePerItem,sales,link,GetTimeStamp()-30*86400))
        if price then source='att' end
    end
    if price==nil and self.db.options.useMM and MasterMerchant then
        local stats=optional(MasterMerchant.itemStats,MasterMerchant,link,false)
        price=type(stats)=='table' and number(stats.avgPrice) or nil
        if price then source='mm' end
    end
    -- Only when there is no sale history, retain an explicitly named estimate.
    if price==nil and type(data)=='table' then
        price=number(data.SuggestedPrice);source=price and 'ttcSuggested'
        if price==nil then price=number(data.Avg);source=price and 'ttcAverage' end
    end
    source=source or 'none';self.recipeSaleCache[link]={at=self.Now(),value=price,source=source}
    return price,source
end
function A:RecipePriceSource(source)
    if source=='ttcSales' then return self:T('RC_TTC_SALES') end
    if source=='ttcSuggested' or source=='ttcAverage' then return self:T('RC_TTC_OFFER') end
    return self:InventoryPriceSource(source)
end
function A:RecipeSaleQuote(link,result)
    if IsItemLinkBound(link) then return nil,'bound' end
    if self:RecipeCatalogOptions().priceMode=='own' then
        local value,source
        if result then value,source=self:SharedGrossQuote(link,self.ValidId(GetItemLinkItemId(link)))
        else value,source=self:InventoryGrossQuote(link) end
        if source=='manual' or source=='ags' or source=='own' then return value,source end
    end
    return self:RecipeMarketSaleQuote(link)
end
-- TTC count aggregates have no published start/end timestamp. Never call them
-- a seven-day window; keep missing counters distinct from a recorded zero.
function A:RecipeTTCCounts(link)
    if not self.db.options.useTTC or not TamrielTradeCentrePrice then return end
    self.recipeTTCCounterCache=self.recipeTTCCounterCache or {}
    local cached=self.recipeTTCCounterCache[link]
    if cached and self.Now()-cached.at<60 then return cached.data end
    local raw=optional(TamrielTradeCentrePrice.GetPriceInfo,TamrielTradeCentrePrice,link)
    local data
    if type(raw)=='table' then
        local function count(n) n=tonumber(n);if n and n==n and n>=0 and n<math.huge and n==math.floor(n) then return n end end
        data={sales=count(raw.SaleEntryCount),sold=count(raw.SaleAmountCount),offers=count(raw.EntryCount),offered=count(raw.AmountCount)}
    end
    self.recipeTTCCounterCache[link]={at=self.Now(),data=data};return data
end
local refresh=A.RefreshPrices
function A:RefreshPrices() self.recipeMarketCache={};self.recipeSaleCache={};self.recipeTTCCounterCache={};refresh(self) end
