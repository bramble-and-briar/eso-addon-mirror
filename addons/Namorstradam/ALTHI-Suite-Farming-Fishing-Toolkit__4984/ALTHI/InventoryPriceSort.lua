-- Optional trade-total order for native keyboard backpack/craft-bag lists.
-- Keep native sort keys, NPC fields, filters and all other sort columns intact.
local A=ALTHarvestItems
local VALUE_KEY='stackSellPrice'
function A:InventoryTradeSortActive(inventory)
    return self:InventoryPriceState().enabled and self:InventoryPriceState().sortTrade==true
        and inventory.currentSortKey==VALUE_KEY
end
function A:UpdateInventoryPriceSortButton(inventory)
    local row=inventory.althiPriceSortRow
    if not row then return end
    local enabled=self:InventoryPriceState().enabled
    row:SetHidden(not enabled)
    row.caption:SetText(self:T('IP_SORT_BY'))
    inventory.althiPriceTradeButton:SetText(self:T('IP_SORT_TRADE_PRICE'))
    inventory.althiPriceNPCButton:SetText(self:T('IP_SORT_NPC_PRICE'))
    local sortingValue=enabled and inventory.currentSortKey==VALUE_KEY
    local trade=sortingValue and self:InventoryPriceState().sortTrade==true
    local npc=sortingValue and not trade
    local function color(button,active)
        if active then
            button:SetNormalFontColor(.55,.9,.55,1);button:SetMouseOverFontColor(.65,1,.65,1)
            button:SetPressedFontColor(.55,.9,.55,1)
        else
            button:SetNormalFontColor(.85,.85,.8,1);button:SetMouseOverFontColor(1,1,.9,1)
            button:SetPressedFontColor(.85,.85,.8,1)
        end
    end
    color(inventory.althiPriceTradeButton,trade)
    color(inventory.althiPriceNPCButton,npc)
end
function A:SelectInventoryPriceSort(kind,trade)
    self:InventoryPriceState().sortTrade=trade==true
    for _,other in pairs(self.inventoryPriceSortLists or {}) do self:UpdateInventoryPriceSortButton(other) end
    local inventory=PLAYER_INVENTORY.inventories[kind]
    local order=inventory.currentSortKey==VALUE_KEY and inventory.currentSortOrder or ZO_SORT_ORDER_DOWN
    -- The existing Value header still controls direction and the native arrow.
    inventory.sortHeaders:SelectHeaderByKey(VALUE_KEY,false,true,order)
    self:RefreshInventoryPriceViews()
end
function A:PrepareInventoryPriceSort(manager,kind)
    kind=kind or manager.selectedTabType
    local inventory=self.inventoryPriceSortLists and self.inventoryPriceSortLists[kind]
    if not inventory then return end
    local active=self:InventoryTradeSortActive(inventory)
    self:UpdateInventoryPriceSortButton(inventory)
    inventory.althiLastTradeSort=active
    inventory.althiPriceSortValues=nil
    if not active then return end
    -- Snapshot all filtered stacks together at the first comparison. Reuse this
    -- immutable snapshot for every comparison until native ApplySort completes.
    local values={}
    for _,entry in ipairs(ZO_ScrollList_GetDataList(inventory.listView)) do
        local data=entry.data
        if data and (data.bagId==BAG_BACKPACK or data.bagId==BAG_VIRTUAL)
            and type(data.slotIndex)=='number' and type(data.stackCount)=='number'
            and data.stackCount>0 and data.stackCount<math.huge then
            local unit=self:InventoryQuote(GetItemLink(data.bagId,data.slotIndex,LINK_STYLE_DEFAULT))
            local total=unit and unit*data.stackCount
            if total and total==total and total<math.huge then values[data]=total end
        end
    end
    inventory.althiPriceSortValues=values
end
function A:RefreshInventoryPriceSorting(view)
    for kind,inventory in pairs(self.inventoryPriceSortLists or {}) do
        if inventory.listView==view then
            self:UpdateInventoryPriceSortButton(inventory)
            if self:InventoryTradeSortActive(inventory) or inventory.althiLastTradeSort then
                PLAYER_INVENTORY:ApplySort(kind)
                return true
            end
        end
    end
    return false
end
function A:InitializeInventoryPriceSorting()
    self.inventoryPriceSortLists=self.inventoryPriceSortLists or {}
    for _,kind in ipairs({INVENTORY_BACKPACK,INVENTORY_CRAFT_BAG}) do
        local inventory=PLAYER_INVENTORY.inventories[kind]
        local headers=inventory and inventory.sortHeaders
        local header=headers and headers:HeaderForKey(VALUE_KEY)
        if header and not inventory.althiPriceSortRow then
            local nativeSort=inventory.sortFn
            local keys=ZO_Inventory_GetDefaultHeaderSortKeys()
            local function fallback(left,right)
                if nativeSort then return nativeSort(left,right) end
                return ZO_TableOrderingFunction(left.data,right.data,inventory.currentSortKey,keys,inventory.currentSortOrder)
            end
            inventory.sortFn=function(left,right)
                -- Snapshot once at the first comparison, without wrapping native
                -- ApplySort (which also commits bank rows and binds slot data).
                if inventory.althiPriceSortValues==nil and self:InventoryTradeSortActive(inventory) then
                    self:PrepareInventoryPriceSort(PLAYER_INVENTORY,kind)
                end
                local values=inventory.althiPriceSortValues
                if values and left.typeId==right.typeId then
                    local a,b=values[left.data],values[right.data]
                    -- Missing quotes last in both directions; real zero is data.
                    if (a==nil)~=(b==nil) then return a~=nil end
                    if a~=nil and a~=b then
                        if inventory.currentSortOrder==ZO_SORT_ORDER_UP then return a<b end
                        return a>b
                    end
                end
                return fallback(left,right)
            end
            -- Separate line in the free area left of native search, above the
            -- sort headers. No control is placed over the trait/sort arrows.
            -- Still a Value-header child, so hidden columns hide this row too.
            local row=WINDOW_MANAGER:CreateControl(nil,header,CT_CONTROL)
            row:SetDimensions(300,26)
            row:SetAnchor(BOTTOMLEFT,headers.headerContainer,TOPLEFT,8,-8)
            local caption=self:Label(row,'ZoFontGameSmall')
            caption:SetText(self:T('IP_SORT_BY'));caption:SetDimensions(100,26)
            caption:SetAnchor(LEFT,row,LEFT,0,0)
            row.caption=caption
            local function choice(key,x,width,trade)
                local button=self:Button(row,self:T(key),width,function() self:SelectInventoryPriceSort(kind,trade) end)
                button:SetHeight(26);button:SetFont('ZoFontGameSmall')
                button:SetAnchor(LEFT,row,LEFT,x,0)
                button:SetHandler('OnMouseEnter',function(c) self:ShowSuiteTip(c,TOP,self:T('IP_SORT_HELP')) end)
                button:SetHandler('OnMouseExit',function() self:HideSuiteTip() end)
                return button
            end
            inventory.althiPriceTradeButton=choice('IP_SORT_TRADE_PRICE',100,96,true)
            local divider=self:Label(row,'ZoFontGameSmall');divider:SetText('/')
            divider:SetDimensions(12,26);divider:SetAnchor(LEFT,row,LEFT,196,0)
            inventory.althiPriceNPCButton=choice('IP_SORT_NPC_PRICE',208,92,false)
            inventory.althiPriceSortRow=row
            self.inventoryPriceSortLists[kind]=inventory
            self:UpdateInventoryPriceSortButton(inventory)
        end
    end
    if not self.inventoryPriceSortHooks and next(self.inventoryPriceSortLists) then
        self.inventoryPriceSortHooks=true
        SecurePostHook(PLAYER_INVENTORY,'ApplySort',function()
            for _,inventory in pairs(self.inventoryPriceSortLists) do
                inventory.althiPriceSortValues=nil
                inventory.althiLastTradeSort=self:InventoryTradeSortActive(inventory)
                self:UpdateInventoryPriceSortButton(inventory)
            end
        end)
    end
end
local initialize=A.Initialize
function A:Initialize()
    initialize(self);self:InitializeInventoryPriceSorting()
end
