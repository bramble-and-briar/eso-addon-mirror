-- A read-only observer after the native mouse-enter completes; no tooltip/native
-- action factory is replaced. Keyboard results/listings and backpack slots qualify.
local A=ALTHarvestItems
local namespace='ALTHarvestItemsRecipeTradingIndex'
-- Only identity/plan data is needed for economics; avoid full catalogue metadata
-- (categories, translated search text, icon and quality) for every scanned plan.
function A:RecipeTradingPlanRow(id)
    local plan=self.Link(id);local link=GetItemLinkRecipeResultItemLink(plan,LINK_STYLE_DEFAULT)
    local result=link and self.ValidId(GetItemLinkItemId(link))
    if not result or GetItemLinkFurnitureDataId(link)<=0 then return end
    local row={id=result,planId=id,plan=plan,plans={id},link=link,mode='housing'}
    local metadata={name=true,search=true,category=true,categoryName=true,parentName=true,icon=true,quality=true}
    return setmetatable(row,{__index=function(target,key)
        if not metadata[key] then return nil end
        local full=self:RecipeCatalogEntry(id,'housing')
        if full then for k,v in pairs(full) do if rawget(target,k)==nil then rawset(target,k,v) end end end
        return rawget(target,key)
    end})
end
function A:EnsureRecipeTradingIndex()
    if self.recipeTradingIndex or self.recipeTradingLoading or not self:RecipeCatalogLibraryReady() then return end
    local lib=LibCharacterKnowledge;local supplied=lib.GetItemIdsForCategory(lib.ITEM_CATEGORY_PLAN)
    if #supplied==0 then return end
    local ids={};for _,id in ipairs(supplied) do ids[#ids+1]=id end
    self.recipeTradingLoading=true;local index={};self.recipeTradingPartial=index;local cursor=1
    EVENT_MANAGER:RegisterForUpdate(namespace,30,function()
        for i=cursor,math.min(cursor+23,#ids) do
            local row=self:RecipeTradingPlanRow(ids[i])
            if row then
                local existing=index[row.id]
                if existing then existing.plans[#existing.plans+1]=row.planId;index[row.planId]=existing
                else index[row.id]=row;index[row.planId]=row end
            end
        end
        cursor=cursor+24
        if cursor>#ids then
            self.recipeTradingIndex=index;self.recipeTradingPartial=nil;self.recipeTradingLoading=nil
            EVENT_MANAGER:UnregisterForUpdate(namespace)
        end
    end)
end
function A:RecipeTradingRow(link)
    local id=self.ValidId(GetItemLinkItemId(link));if not id then return end
    local index=self.recipeTradingIndex or self.recipeTradingPartial
    if index and index[id] then return index[id] end
    -- Learned result items can resolve through native recipes without waiting
    -- for optional library readiness or the rest of the background scan.
    if GetItemLinkFurnitureDataId(link)>0 then
        local _,list,recipe=GetRecipeInfoFromItemId(id)
        if list and list>0 and recipe and recipe>0 then
            local row=self:RecipeCraftingRow(list,recipe)
            if row and row.mode=='housing' and row.id==id then return row end
        end
    end
    -- A plan link resolves immediately, including when the library is absent.
    local row=self:RecipeTradingPlanRow(id);if row then return row end
    self:EnsureRecipeTradingIndex()
end
function A:RecipeTradingPanel(tooltip,row,e)
    local panel=tooltip.althiRecipeMaterialPanel
    if not panel then
        panel=WINDOW_MANAGER:CreateControl(nil,tooltip,CT_CONTROL)
        panel:SetMouseEnabled(false);panel.rows={};tooltip.althiRecipeMaterialPanel=panel
        -- Named native handler coexists with ESO's own tooltip-clearing handler.
        tooltip:SetHandler('OnCleared',function() panel:SetHidden(true) end,'ALTHarvestItemsRecipeMaterialPanel')
    end
    local width=math.max(240,math.min(380,tooltip:GetWidth()-40))
    local lines=self:RecipeCostLines(row,e)
    local y=0
    for i,line in ipairs(lines) do
        local control=panel.rows[i]
        if not control then
            control=WINDOW_MANAGER:CreateControl(nil,panel,CT_CONTROL);control:SetMouseEnabled(false);control.labels={}
            for col=1,3 do
                local label=self:Label(control,'ZoFontGameSmall');label:SetColor(1,1,1,1);label:SetMouseEnabled(false);control.labels[col]=label
            end
            control.rule=WINDOW_MANAGER:CreateControl(nil,control,CT_TEXTURE)
            control.rule:SetColor(.65,.65,.6,.35);control.rule:SetMouseEnabled(false)
            panel.rows[i]=control
        end
        control:ClearAnchors();control:SetAnchor(TOPLEFT,panel,TOPLEFT,0,y);control:SetHidden(false)
        local height=line.heading and 28 or 26
        local widths=line.summary and {width*.65-4,width*.35} or {width-190,74,108}
        local x=0
        for col,label in ipairs(control.labels) do
            local text=line.cells and line.cells[col] or col==1 and line.text
            label:SetHidden(not text)
            if text then
                label:ClearAnchors();label:SetAnchor(TOPLEFT,control,TOPLEFT,x,0)
                label:SetFont(line.heading and 'ZoFontWinH4' or 'ZoFontGameSmall')
                label:SetMaxLineCount((line.wrap or line.summary and col==1) and 2 or 1)
                label:SetHorizontalAlignment(col>1 and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
                label:SetDimensions(line.cells and widths[col] or width,26)
                label:SetText((line.heading or line.header) and self:GoldText(text) or text)
                if line.wrap or line.summary and col==1 then height=math.max(height,math.min(44,label:GetTextHeight())) end
                x=x+(line.cells and widths[col] or width)+4
            end
        end
        for _,label in ipairs(control.labels) do if not label:IsHidden() then label:SetHeight(height) end end
        control:SetDimensions(width,height)
        control.rule:SetHidden(not line.material)
        control.rule:ClearAnchors();control.rule:SetAnchor(TOPLEFT,control,TOPLEFT,0,height-1);control.rule:SetDimensions(width,1)
        if line.summary then control.rule:SetHidden(true) end
        y=y+height
    end
    for i=#lines+1,#panel.rows do panel.rows[i]:SetHidden(true) end
    panel:SetDimensions(width,y);panel:ClearAnchors()
    tooltip:AddControl(panel);panel:SetAnchor(CENTER);panel:SetHidden(false)
    return panel
end
function A:AppendRecipeTradingTooltip(tooltip,link)
    local row=self:RecipeTradingRow(link);if not row then return false end
    local e=self:RecipeEstimate(row)
    tooltip:AddLine(self:T('INFO_TITLE'),'ZoFontWinH4',1,.82,.15,CENTER,MODIFY_TEXT_TYPE_NONE,TEXT_ALIGN_CENTER,true)
    tooltip:AddLine('|t280:2:EsoUI/Art/Miscellaneous/horizontalDivider.dds|t','ZoFontGameSmall')
    self:RecipeTradingPanel(tooltip,row,e)
    return true
end
function A:RecipeTradingSlotLink(button)
    local kind=ZO_InventorySlot_GetType(button);local link
    if kind==SLOT_TYPE_TRADING_HOUSE_ITEM_RESULT then link=GetTradingHouseSearchResultItemLink(ZO_Inventory_GetSlotIndex(button),LINK_STYLE_DEFAULT)
    elseif kind==SLOT_TYPE_TRADING_HOUSE_ITEM_LISTING then link=GetTradingHouseListingItemLink(ZO_Inventory_GetSlotIndex(button),LINK_STYLE_DEFAULT)
    elseif kind~=nil and (kind==SLOT_TYPE_ITEM or kind==SLOT_TYPE_TRADING_HOUSE_POST_ITEM) then
        -- Normal backpack tooltips also show the shared economic summary.
        -- The pending-post slot still belongs exclusively to the guild store.
        if kind==SLOT_TYPE_TRADING_HOUSE_POST_ITEM and not TRADING_HOUSE_SEARCH:IsAtTradingHouse() then return end
        local bag,index=ZO_Inventory_GetBagAndIndex(button)
        if bag~=BAG_BACKPACK or type(index)~='number' or index<0 or index~=math.floor(index) or index==math.huge then return end
        link=GetItemLink(bag,index,LINK_STYLE_DEFAULT)
    else return end
    return link
end
function A:CancelRecipeTradingWait()
    self.recipeTradingWait=nil
    EVENT_MANAGER:UnregisterForUpdate('ALTHarvestItemsRecipeTooltipWait')
end
function A:WaitForRecipeTradingRow(slot,button,link)
    if not self.recipeTradingLoading or GetItemLinkFurnitureDataId(link)<=0 then return end
    local started=self.Now();self.recipeTradingWait=slot
    EVENT_MANAGER:RegisterForUpdate('ALTHarvestItemsRecipeTooltipWait',200,function()
        local mouse=WINDOW_MANAGER:GetMouseOverControl();local over=false
        while mouse do
            if mouse==slot or mouse==button then over=true;break end
            mouse=mouse:GetParent()
        end
        if not over or IsInGamepadPreferredMode() or ItemTooltip:IsHidden() or self.Now()-started>30
            or self:RecipeTradingSlotLink(button)~=link then self:CancelRecipeTradingWait();return end
        if self:AppendRecipeTradingTooltip(ItemTooltip,link) then
            self:CancelRecipeTradingWait()
            ZO_Tooltips_SetupDynamicTooltipAnchors(ItemTooltip,button.tooltipAnchor or button,ComparativeTooltip1,ComparativeTooltip2)
        elseif not self.recipeTradingLoading then self:CancelRecipeTradingWait() end
    end)
end
function A:RecipeTradingMouseEnter(slot)
    self:CancelRecipeTradingWait()
    if slot.isBuildingTooltip or IsInGamepadPreferredMode() or ItemTooltip:IsHidden() then return end
    local button=ZO_InventorySlot_GetInventorySlotComponents(slot)
    local link=self:RecipeTradingSlotLink(button);if not link then return end
    if self:AppendRecipeTradingTooltip(ItemTooltip,link) then
        ZO_Tooltips_SetupDynamicTooltipAnchors(ItemTooltip,button.tooltipAnchor or button,ComparativeTooltip1,ComparativeTooltip2)
    else self:WaitForRecipeTradingRow(slot,button,link) end
end
local initialize=A.Initialize
function A:Initialize()
    initialize(self)
    self:EnsureRecipeTradingIndex()
    EVENT_MANAGER:RegisterForEvent('ALTHarvestItemsRecipeTooltipWait',EVENT_PLAYER_DEACTIVATED,function() self:CancelRecipeTradingWait() end)
    if type(ZO_InventorySlot_OnMouseEnter)=='function' then
        SecurePostHook(_G,'ZO_InventorySlot_OnMouseEnter',function(slot) self:RecipeTradingMouseEnter(slot) end)
    end
end
