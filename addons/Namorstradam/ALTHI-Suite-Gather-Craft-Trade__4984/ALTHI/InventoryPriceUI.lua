-- Keyboard backpack/craft-bag augmentation. Native prices and sort data stay intact.
local A=ALTHarvestItems
local function supported(bag) return bag==BAG_BACKPACK or bag==BAG_VIRTUAL end
function A:RefreshInventoryPriceViews()
    if self.inventoryPriceRefreshPending then return end
    local visible=false
    for _,view in ipairs(self.inventoryPriceViews or {}) do if not view:IsHidden() then visible=true; break end end
    if not visible then return end
    self.inventoryPriceRefreshPending=true
    EVENT_MANAGER:RegisterForUpdate('ALTHIInventoryPriceRefresh',100,function()
        EVENT_MANAGER:UnregisterForUpdate('ALTHIInventoryPriceRefresh'); self.inventoryPriceRefreshPending=nil
        for _,view in ipairs(self.inventoryPriceViews or {}) do
            if not view:IsHidden() then
                if not self.RefreshInventoryPriceSorting or not self:RefreshInventoryPriceSorting(view) then
                    ZO_ScrollList_RefreshVisible(view)
                end
            end
        end
    end)
end
function A:InventoryPriceLines(link,count,npcTotal)
    local unit,source=self:InventoryQuote(link)
    local lines={string.format(self:T('IP_NPC_TOTAL'),self.Gold(npcTotal))}
    lines[#lines+1]=self:InventoryPriceSource(source)..': '..(unit and self.Gold(unit*count) or '—')
    local detail=unit and string.format(self:T('IP_UNIT'),self.UnitGold(unit))..' · '..self:PriceFeeLabel()..'\n'..self:QuoteSourceText(source) or self:InventoryPriceSource(source)
    local saleLines=self:InventorySaleInfoLines(link)
    if saleLines then detail=detail..'\n'..table.concat(saleLines,'\n') end
    return table.concat(lines,'\n'),detail,source
end
function A:RestoreInventoryPriceRow(control)
    if control.althiInventoryPrice then control.althiInventoryPrice:SetHidden(true) end
    if control.althiInventoryNPC then control.althiInventoryNPC:SetHidden(true) end
    local original=control:GetNamedChild('SellPriceText')
    if original and control.althiInventoryPriceHidden~=nil then
        original:SetHidden(control.althiInventoryPriceHidden); control.althiInventoryPriceHidden=nil
    end
end
function A:DrawInventoryPriceRow(control,data)
    if not self:InventoryPriceState().enabled or not data or not supported(data.bagId) or type(data.slotIndex)~='number' then return end
    local original=control:GetNamedChild('SellPriceText'); if not original then return end
    local link=GetItemLink(data.bagId,data.slotIndex,LINK_STYLE_DEFAULT)
    if not self:InventoryPriceKey(link) then return end
    local count=tonumber(data.stackCount)
    if not count or count<=0 or count~=math.floor(count) or count==math.huge then return end
    local npc=GetItemSellValueWithBonuses(data.bagId,data.slotIndex)*count
    local label=control.althiInventoryPrice
    if not label then
        label=self:Label(control,'ZoFontGameSmall'); label:SetDimensions(210,20)
        label:SetAnchor(RIGHT,original,RIGHT,0,9); label:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        label:SetMouseEnabled(true)
        label:SetHandler('OnMouseEnter',function(c) self:ShowSuiteTip(c,TOP,c.althiDetail) end)
        label:SetHandler('OnMouseExit',function() self:HideSuiteTip() end)
        control.althiInventoryPrice=label
        local npcLabel=self:Label(control,'ZoFontGameSmall'); npcLabel:SetDimensions(210,20)
        npcLabel:SetAnchor(RIGHT,original,RIGHT,0,-9); npcLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        npcLabel:SetColor(1,1,1,1); control.althiInventoryNPC=npcLabel
    end
    local text,detail,source=self:InventoryPriceLines(link,count,npc)
    local npcText,tradeText=text:match('^(.-)\n(.*)$')
    control.althiInventoryNPC:SetText(npcText); control.althiInventoryNPC:SetHidden(false)
    label:SetText(tradeText); label.althiDetail=detail
    if source=='own' then label:SetColor(.55,.9,.55,1) else label:SetColor(.95,.83,.5,1) end
    control.althiInventoryPriceHidden=original:IsHidden()
    original:SetHidden(true); label:SetHidden(false)
end
function A:InventoryPriceChatText(link)
    local unit,source,_,gross=self:InventoryQuote(link)
    if not unit then return end
    local name=zo_strformat(SI_TOOLTIP_ITEM_NAME,GetItemLinkName(link))
    if name=='' then return end
    local label=source=='own' and self:T('IP_CHAT_CONFIRMED')
        or (source=='manual' or source=='ags') and self:QuoteSourceText(source)
        or string.format(self:T('IP_CHAT_ESTIMATE'),self:QuoteSourceText(source))
    local text=string.format(self:T('IP_CHAT_TEXT'),name,unit,label,self:PriceFeeLabel())
    -- If fees are enabled, clearly distinguish the historical gross sale from
    -- the estimated net amount. Neither text is sent automatically.
    if source=='own' and self.db.options.guildTrader then text=text..' · '..string.format(self:T('IP_SOLD_GROSS'),gross) end
    return text
end
function A:InsertInventoryPriceChat(link)
    local text=self:InventoryPriceChatText(link); if not text then return end
    CHAT_SYSTEM:StartTextEntry(nil,nil,nil,true)
    if not CHAT_SYSTEM:IsTextEntryOpen() then return end
    CHAT_SYSTEM.textEntry.editControl:InsertText(text)
end
function A:InitializeInventoryPrices()
    self:InventoryPriceWorld()
    self.inventoryPriceViews=self.inventoryPriceViews or {}
    for _,kind in ipairs({INVENTORY_BACKPACK,INVENTORY_CRAFT_BAG}) do
        local inventory=PLAYER_INVENTORY.inventories[kind]
        local view=inventory and inventory.listView
        if view and view.dataTypes and not view.althiInventoryPriceHooks then
            view.althiInventoryPriceHooks=true; self.inventoryPriceViews[#self.inventoryPriceViews+1]=view
            -- ESO can reopen the list with cached rows and no setup callback.
            -- Catch fee/source changes made while it (or its parent) was hidden.
            ZO_PostHookHandler(view,'OnEffectivelyShown',function() self:RefreshInventoryPriceViews() end)
            for _,dataType in pairs(view.dataTypes) do
                if type(dataType.setupCallback)=='function' then
                    -- Native setup binds bag/slot data used by protected actions.
                    -- Let it finish securely; only decorate the finished row.
                    SecurePostHook(dataType,'setupCallback',function(c,data)
                        self:RestoreInventoryPriceRow(c)
                        self:DrawInventoryPriceRow(c,data)
                    end)
                end
            end
        end
    end
    if not self.inventoryChatHook then
        self.inventoryChatHook=true
        -- Use the library's inventory extension phase, before its single native
        -- ShowMenu. Never hook/reopen ESO's finished inventory context menu.
        LibCustomMenu:RegisterContextMenu(function(slot)
            if not self:InventoryPriceState().enabled then return end
            local bag,index=ZO_Inventory_GetBagAndIndex(slot)
            if not supported(bag) or type(index)~='number' then return end
            local link=GetItemLink(bag,index,LINK_STYLE_DEFAULT)
            if self:InventoryQuote(link) then
                AddCustomMenuItem(self:T('IP_CHAT_MENU'),function() self:InsertInventoryPriceChat(link) end)
            end
        end)
    end
    if not self.inventoryTooltipHook and ItemTooltip and type(ItemTooltip.SetBagItem)=='function' then
        self.inventoryTooltipHook=true
        ZO_PostHook(ItemTooltip,'SetBagItem',function(tooltip,bag,index)
            if not self:InventoryPriceState().enabled or not supported(bag) then return end
            local link=GetItemLink(bag,index,LINK_STYLE_DEFAULT)
            -- MaterialInfo already adds this exact shared quote and source.
            if tooltip.althiMaterialInfoId==GetItemLinkItemId(link) then return end
            local unit,source= self:InventoryQuote(link)
            if unit then
                tooltip:AddLine('ALTHI: '..string.format(self:T('IP_UNIT'),self.UnitGold(unit))..' · '..self:InventoryPriceSource(source)..' · '..self:PriceFeeLabel(),
                    'ZoFontGameSmall',1,1,1,LEFT,MODIFY_TEXT_TYPE_NONE,TEXT_ALIGN_LEFT,true)
            end
        end)
    end
    self:RefreshInventoryPriceViews()
end
local refresh=A.RefreshPrices
function A:RefreshPrices()
    refresh(self); self.inventoryQuoteCache=nil; self:RefreshInventoryPriceViews()
    if self.surveyValueWindow then self:RefreshSurveyCaptureDisplay() end
end
local initialize=A.Initialize
function A:Initialize()
    initialize(self); self:InitializeInventoryPrices()
end
