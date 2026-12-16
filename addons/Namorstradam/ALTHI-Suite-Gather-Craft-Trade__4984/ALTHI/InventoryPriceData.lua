-- Confirm new own sales only; never reinterpret an own listing as a sale.
local A=ALTHarvestItems
local function number(n,zero)
    return type(n)=='number' and n==n and n<math.huge and (n>0 or zero and n==0) and n or nil
end
function A:InventoryPriceState()
    self.db.inventoryPricing=self.db.inventoryPricing or {enabled=true,worlds={}}
    return self.db.inventoryPricing
end
function A:InventoryPriceWorld()
    local state=self:InventoryPriceState(); local world=GetWorldName()
    state.worlds[world]=state.worlds[world] or {items={}}
    local data=state.worlds[world]
    if not data.confirmSince then data.confirmSince=GetTimeStamp(); data.confirmedItems={} end
    return data
end
function A:InventoryPriceKey(link)
    if type(link)~='string' or not self.ValidId(GetItemLinkItemId(link)) then return end
    local payload=link:match('|H%d+:item:([%d:]+)|h')
    if not payload or #payload>512 then return end
    -- Preserve every variant field; omit only equivalent trailing zero defaults.
    while payload:sub(-2)==':0' do payload=payload:sub(1,-3) end
    return payload
end
function A:InventoryQuoteIdentity(link)
    local id=self.ValidId(GetItemLinkItemId(link))
    if id and self:CategoryFor(id,GetItemLinkItemType(link)) then
        return self:InventoryPriceKey(self.Link(id)),id
    end
    return self:InventoryPriceKey(link)
end
function A:InventoryConfirmedSale(link)
    local key=self:InventoryQuoteIdentity(link)
    return key and self:InventoryPriceWorld().confirmedItems[key]
end
function A:InventorySaleInfoLines(link)
    local sale=self:InventoryConfirmedSale(link)
    if not sale or not number(sale.at) or not number(sale.unit) then return end
    local days=math.max(0,math.floor((GetTimeStamp()-sale.at)/86400))
    local age=days==0 and self:T('IP_LAST_SALE_TODAY')
        or days==1 and self:T('IP_LAST_SALE_DAY')
        or string.format(self:T('IP_LAST_SALE_DAYS'),days)
    local _,source=self:InventoryGrossQuote(link)
    -- Green confirms only the currently selected price. The older evidence is
    -- still shown, explicitly historical, if today's own offer has changed.
    if source=='own' then age='|c8CE68C'..age..'|r' end
    return {age,string.format(self:T('IP_LAST_SALE_UNIT'),self.UnitGold(sale.unit))}
end
function A:AppendInventorySaleInfo(tooltip,link)
    local key=self:InventoryQuoteIdentity(link)
    if not key or tooltip.althiSaleInfoKey==key then return end
    local lines=self:InventorySaleInfoLines(link);if not lines then return end
    tooltip.althiSaleInfoKey=key
    for _,line in ipairs(lines) do
        tooltip:AddLine(line,'ZoFontGameSmall',1,1,1,LEFT,MODIFY_TEXT_TYPE_NONE,TEXT_ALIGN_LEFT,true)
    end
end
function A:RememberInventorySale(guild,info)
    local t=GetTimeStamp()
    local world=self:InventoryPriceWorld()
    if type(info)~='table' or info.isRedacted or info.eventType~=GUILD_HISTORY_TRADER_EVENT_ITEM_SOLD
        or not info.eventId or not number(info.price) or not number(info.quantity) or info.quantity~=math.floor(info.quantity)
        or not number(info.timestampS) or info.timestampS>t or info.timestampS<world.confirmSince
        or type(info.sellerDisplayName)~='string'
        or zo_strlower(info.sellerDisplayName:gsub('^@',''))~=zo_strlower(GetDisplayName():gsub('^@','')) then return false end
    if type(info.itemLink)~='string' then return false end
    local key=self:InventoryQuoteIdentity(info.itemLink); if not key then return false end
    local eventId=type(info.eventId)=='number' and number(info.eventId) and info.eventId==math.floor(info.eventId) and string.format('%.0f',info.eventId)
        or type(info.eventId)=='string' and info.eventId:match('^%d+$') and info.eventId
    if not eventId then return false end
    local event=tostring(guild)..':'..eventId
    local row=world.confirmedItems[key]
    if row and (row.event==event or row.at>info.timestampS or row.at==info.timestampS and (row.event or '')>event) then return false end
    -- One compact latest quote per exact variant, not another full sales log.
    -- It survives expiry/reset of the separate cash-accounting history.
    world.confirmedItems[key]={at=info.timestampS,unit=info.price/info.quantity,event=event}
    self:RefreshPrices()
    return true
end
-- The continuous trade-event path only. Manual historical Gold imports do not
-- call this wrapper, and older replayed events cannot cross confirmSince.
local trade=A.GoldTradeEvent
function A:GoldTradeEvent(guild,info)
    trade(self,guild,info)
    self:RememberInventorySale(guild,info)
end
function A:InventoryGrossQuote(link)
    local key,id=self:InventoryQuoteIdentity(link); if not key then return nil,'none' end
    if IsItemLinkBound(link) then return nil,'bound' end
    local price,source,sale=self:SharedGrossQuote(id and self.Link(id) or link,id)
    if source=='npc' then return nil,'none' end -- NPC is already the first row.
    return price,source,sale
end
function A:InventoryQuote(link)
    local gross,source,own=self:InventoryGrossQuote(link)
    return gross and self:DisplayMaterialValue(gross),source,own,gross
end
function A:InventoryPriceSource(source)
    local keys={manual='IP_MANUAL',ags='IP_AGS',own='IP_OWN',ttcSuggested='IP_TTC_SHORT',ttcAverage='IP_TTC_SHORT',att='IP_ATT_SHORT',mm='IP_MM_SHORT',none='IP_NONE',bound='IP_BOUND'}
    return self:T(keys[source] or 'IP_NONE')
end
function A:SetInventoryPrices(value)
    self:InventoryPriceState().enabled=value==true
    if self.RefreshInventoryPriceViews then self:RefreshInventoryPriceViews() end
    if self.mainSettings then self:RefreshMainSettings() end
end
