-- Seven-day recorded own furnishing sales. This is separate from the last-price
-- receipt and gold ledger; no old totals/imports become invented item counts.
local A=ALTHarvestItems
local window=7*86400
local function valid(n) return type(n)=='number' and n==n and n>0 and n<math.huge end
function A:RecipeSaleCountsState()
    local world=self:InventoryPriceWorld()
    world.recipeRecentSales=world.recipeRecentSales or {since=GetTimeStamp(),events={}}
    return world.recipeRecentSales
end
function A:PruneRecipeSales(state)
    local t=GetTimeStamp()
    if self.recipeSalesPrunedAt and t-self.recipeSalesPrunedAt<3600 then return end
    for id,sale in pairs(state.events) do if sale.at<t-window then state.events[id]=nil end end
    self.recipeSalesPrunedAt=t
end
function A:RecordRecipeSale(guild,info)
    local state=self:RecipeSaleCountsState();local t=GetTimeStamp()
    if type(info)~='table' or info.isRedacted or info.eventType~=GUILD_HISTORY_TRADER_EVENT_ITEM_SOLD
        or not valid(info.timestampS) or info.timestampS<state.since or info.timestampS<t-window or info.timestampS>t
        or not valid(info.quantity) or info.quantity~=math.floor(info.quantity) or not valid(info.price)
        or type(info.sellerDisplayName)~='string' or zo_strlower(info.sellerDisplayName:gsub('^@',''))~=zo_strlower(GetDisplayName():gsub('^@',''))
        or type(info.itemLink)~='string' or GetItemLinkFurnitureDataId(info.itemLink)<=0 then return false end
    local item=self.ValidId(GetItemLinkItemId(info.itemLink));if not item then return false end
    local event=type(info.eventId)=='number' and valid(info.eventId) and info.eventId==math.floor(info.eventId) and string.format('%.0f',info.eventId)
        or type(info.eventId)=='string' and info.eventId:match('^%d+$') and info.eventId
    if not event or #event>32 or guild==nil then return false end
    self:PruneRecipeSales(state)
    local key=tostring(guild)..':'..event
    if state.events[key] then return false end
    state.events[key]={at=info.timestampS,item=item,quantity=info.quantity}
    return true
end
function A:RecipeOwnSales(item)
    local state=self:RecipeSaleCountsState();local t=GetTimeStamp();self:PruneRecipeSales(state)
    local sales,quantity=0,0
    for _,sale in pairs(state.events) do
        if sale.item==item and sale.at>=t-window and sale.at<=t then sales=sales+1;quantity=quantity+sale.quantity end
    end
    return {sales=sales,quantity=quantity,available=self.goldTradeSupported==true or sales>0,partial=t-state.since<window}
end
function A:RecipeSalesInfoLines(row)
    if row.mode~='housing' then return {} end
    local own=self:RecipeOwnSales(row.id);local lines={}
    lines[#lines+1]=own.available and string.format(self:T('RC_OWN_SALES_7'),own.sales,own.quantity) or self:T('RC_OWN_SALES_NONE')
    local ttc=self:RecipeTTCCounts(row.link)
    local function count(n) return n~=nil and self.Integer(n) or '—' end
    lines[#lines+1]=ttc and (ttc.sales~=nil or ttc.sold~=nil)
        and string.format(self:T('RC_TTC_SALES_COUNTS'),count(ttc.sales),count(ttc.sold)) or self:T('RC_TTC_SALES_NONE')
    if ttc and (ttc.offers~=nil or ttc.offered~=nil) then
        lines[#lines+1]=string.format(self:T('RC_TTC_OFFERS_COUNTS'),count(ttc.offers),count(ttc.offered))
    end
    if own.available and own.partial then lines[#lines+1]=self:T('RC_OWN_SALES_PARTIAL') end
    return lines
end
local trade=A.GoldTradeEvent
function A:GoldTradeEvent(guild,info)
    self:RecordRecipeSale(guild,info)
    trade(self,guild,info)
end
local initialize=A.Initialize
function A:Initialize()
    initialize(self)
    self:RecipeSaleCountsState()
end
