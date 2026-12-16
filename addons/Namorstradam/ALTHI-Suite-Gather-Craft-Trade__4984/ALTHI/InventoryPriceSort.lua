-- Optional trade-total order for native keyboard backpack/craft-bag lists.
-- Keep native sort keys, NPC fields, filters and all other sort columns intact.
local A=ALTHarvestItems
local VALUE_KEY='stackSellPrice'
function A:InventoryTradeSortActive(inventory)
    return self:InventoryPriceState().enabled and self:InventoryPriceState().sortTrade==true
        and inventory.currentSortKey==VALUE_KEY
end
function A:LayoutInventoryPriceSortRow(inventory)
    local row=inventory.althiPriceSortRow;local headers=inventory.sortHeaders
    local name=headers:HeaderForKey('name');local value=headers:HeaderForKey(VALUE_KEY)
    local text=name and name:GetNamedChild('Name')
    local inline=false;local left,right
    if text and value and not name:IsHidden() then
        local width=text:GetTextDimensions()
        left=text:GetLeft()+width+24 -- room for native name-sort arrow
        right=value:GetLeft()-8
        for _,key in ipairs({'traitInformationSortOrder','sellInformationSortOrder'}) do
            local icon=headers:HeaderForKey(key)
            if icon and not icon:IsHidden() then right=math.min(right,icon:GetLeft()-8) end
        end
        inline=right-left>=200
    end
    row:ClearAnchors()
    if inline then
        row:SetDimensions(200,26)
        row:SetAnchor(LEFT,name,LEFT,left-name:GetLeft()+(right-left-200)/2,0)
    else
        row:SetDimensions(300,26)
        row:SetAnchor(TOPRIGHT,inventory.listView,BOTTOMRIGHT,0,6)
    end
    row.caption:SetHidden(inline)
    local offset=inline and 0 or 100
    local trade,npc=inventory.althiPriceTradeButton,inventory.althiPriceNPCButton
    trade:ClearAnchors();trade:SetAnchor(LEFT,row,LEFT,offset,0)
    row.divider:ClearAnchors();row.divider:SetAnchor(LEFT,row,LEFT,offset+96,0)
    npc:ClearAnchors();npc:SetAnchor(LEFT,row,LEFT,offset+108,0)
    row.althiInline=inline
    -- Deliberately never reanchor/resize native item lists or filter controls.
end
function A:UpdateInventoryPriceSortButton(inventory)
    local row=inventory.althiPriceSortRow
    if not row then return end
    local enabled=self:InventoryPriceState().enabled
    row:SetHidden(not enabled)
    self:LayoutInventoryPriceSortRow(inventory)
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
            -- Prefer the measured name/value gap; fall back below the list at right.
            -- Still a Value-header child, so hidden columns hide this row too.
            local row=WINDOW_MANAGER:CreateControl(nil,header,CT_CONTROL)
            row:SetDimensions(300,26)
            row:SetAnchor(TOPLEFT,headers.headerContainer,BOTTOMLEFT,8,2)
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
            divider:SetDimensions(12,26);divider:SetAnchor(LEFT,row,LEFT,196,0);row.divider=divider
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
