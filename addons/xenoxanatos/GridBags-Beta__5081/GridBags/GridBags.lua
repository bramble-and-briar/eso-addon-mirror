local ADDON = "GridBags"
local VERSION = "0.18.2"
local G = GridBags
G.panels = {}
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local ROWS, GAP, GRID_Y = 7, 5, 158
local PANEL_TOP, SUMMARY_HEIGHT = 52, 32
local UPPER_ACTION_BOTTOM, ACTION_HEIGHT = 87, 28
local BAG_UPGRADE_ICON = "EsoUI/Art/Inventory/inventory_upgradeBag_"
local QUICKSLOT_ICON = "EsoUI/Art/Inventory/inventory_tabIcon_quickslot_"
local DEFAULTS = { enabled = true, showGold = true, columns = 8, size = 48, sort = "name", externalFilters = true, embeddedFilters = true, snapshots = {} }
local C, S = GridBags.Compatibility, GridBags.Snapshots
local A = GridBags.AdvancedFilters

local function Label(parent, text, x, y, font)
    local c = WM:CreateControl(nil, parent, CT_LABEL)
    c:SetFont(font or "ZoFontGame")
    c:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    c:SetText(text)
    return c
end

local function Button(parent, text, x, y, width, callback)
    local c = WM:CreateControlFromVirtual(nil, parent, "ZO_DefaultButton")
    c:SetDimensions(width, 28)
    c:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    c:SetText(text)
    c:SetHandler("OnClicked", callback)
    GridBags.Help:Auto(c,text)
    return c
end

local function IconButton(parent, texture, size, callback)
    local control = WM:CreateControl(nil, parent, CT_BUTTON)
    control:SetDimensions(size, size)
    control:SetMouseEnabled(true)
    control:SetNormalTexture(texture .. "up.dds")
    control:SetPressedTexture(texture .. "down.dds")
    control:SetMouseOverTexture(texture .. "over.dds")
    control:SetHandler("OnClicked", callback)
    control:SetHidden(true)
    return control
end

local function Backdrop(parent)
    local c = WM:CreateControl(nil, parent, CT_BACKDROP)
    c:SetAnchorFill(parent)
    c:SetCenterColor(0.035, 0.04, 0.05, 0.99)
    c:SetEdgeColor(0.35, 0.31, 0.23, 1)
    c:SetEdgeTexture("", 1, 1, 1, 0)
    return c
end

function G:IsBankScene()
    return self.sceneName == "bank" and IsBankOpen() and GetBankingBag() == BAG_BANK
end

function G:IsQuickslotScene()
    return self.sceneName == "inventory" and KEYBOARD_QUICKSLOT_CIRCLE_FRAGMENT
        and KEYBOARD_QUICKSLOT_CIRCLE_FRAGMENT:IsShowing() and not IsInGamepadPreferredMode()
end

function G:IsSupportedScene()
    if self:IsQuickslotScene() then return true end
    if self.sceneName == "inventory" and INVENTORY_FRAGMENT and not INVENTORY_FRAGMENT:IsShowing() then return false end
    if self.sceneName == "inventory" and PLAYER_INVENTORY and PLAYER_INVENTORY.selectedTabType
        and PLAYER_INVENTORY.selectedTabType ~= INVENTORY_BACKPACK then return false end
    return not IsInGamepadPreferredMode()
        and (self.sceneName == "inventory" or self:IsBankScene())
end

function G:ToggleQuickslots()
    if self.sceneName ~= "inventory" or IsInGamepadPreferredMode() or not INVENTORY_MENU_BAR then return end
    self:ReleaseSearchFocus()
    self.nativeFiltersMode = false
    INVENTORY_MENU_BAR:ToggleQuickslotsTab()
end

function G:ShowQuickslotGrid(showing)
    local hidden = self.quickslotHidden or {}
    self.quickslotHidden = hidden
    if not showing then
        for control, original in pairs(hidden) do control:SetHidden(original) end
        self.quickslotHidden = {}
        return
    end
    local quickslot = QUICKSLOT_KEYBOARD
    if not quickslot or not quickslot.control or not quickslot.wheelControl then return end
    -- Keep the native wheel and its drag target active while replacing its item list.
    for index = 1, quickslot.control:GetNumChildren() do
        local child = quickslot.control:GetChild(index)
        if child ~= quickslot.wheelControl then
            if hidden[child] == nil then hidden[child] = child:IsHidden() end
            child:SetHidden(true)
        end
    end
end

function G:UpgradeInfo(panel)
    if panel == self.bank then
        if not self:IsBankScene() then return nil, "Visit a personal banker to buy bank space." end
        if not IsBankUpgradeAvailable or not GetNextBankUpgradePrice or not DisplayBankUpgrade then
            return nil, "Bank upgrades are unavailable."
        end
        if not IsBankUpgradeAvailable() then return nil, "No further bank upgrade is available here." end
        return GetNextBankUpgradePrice()
    end
    if self.sceneName ~= "inventory" or S:GetSelected(self) or self:IsQuickslotScene() then
        return nil, "Open your live backpack to buy bag space."
    end
    if not GetCurrentBackpackUpgrade or not GetMaxBackpackUpgrade or not GetNextBackpackUpgradePrice or not ZO_Dialogs_ShowDialog then
        return nil, "Backpack upgrades are unavailable."
    end
    if GetCurrentBackpackUpgrade() >= GetMaxBackpackUpgrade() then return nil, "Backpack upgrades are maxed out." end
    return GetNextBackpackUpgradePrice()
end

function G:OpenCapacityUpgrade(panel)
    if not self:IsActive() or self.nativeFiltersMode then return end
    local cost = self:UpgradeInfo(panel)
    if not cost or cost <= 0 or GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) < cost then return end
    self:ReleaseSearchFocus()
    if panel == self.bank then DisplayBankUpgrade()
    else ZO_Dialogs_ShowDialog("BUY_BAG_SPACE_FROM_INVENTORY", { cost = cost }) end
end

function G:RefreshCapacityUpgrade(panel, used, capacity, snapshot)
    local button = panel.upgrade
    local visible = not snapshot and not self:IsQuickslotScene()
        and ((panel == self.bank and self:IsBankScene()) or (panel == self.backpack and self.sceneName == "inventory"))
    button:SetHidden(not visible)
    if not visible then return end
    local cost = self:UpgradeInfo(panel)
    local available = cost and cost > 0 and GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) >= cost
    button:SetAlpha(available and 1 or 0.45)
    button.gridBagsCapacity = string.format("%d / %d slots used", used, capacity)
end

function G:IsActive()
    return self.saved.enabled and self:IsSupportedScene()
end

function G:ReleaseSearchFocus()
    for _, panel in ipairs(self.panels) do panel.search:LoseFocus() end
end

function G:QueueRefresh()
    EM:UnregisterForUpdate(ADDON .. "Refresh")
    if not self:IsActive() then self:Refresh(); return end
    EM:RegisterForUpdate(ADDON .. "Refresh", 60, function()
        EM:UnregisterForUpdate(ADDON .. "Refresh")
        self:Refresh()
    end)
end

function G:OpenInventoryTools(section)
    self.saved.enabled = true; self.nativeFiltersMode = false
    if SCENE_MANAGER.Show then SCENE_MANAGER:Show(IsBankOpen() and GetBankingBag() == BAG_BANK and "bank" or "inventory") end
    EM:RegisterForUpdate("GridBagsSettingsShortcut", 1, function()
        EM:UnregisterForUpdate("GridBagsSettingsShortcut")
        if section == "mark" then self.planMode = true end
        self:Refresh()
        if section == "planner" or section == "profiles" then
            GridBags.RoutingUI:Show()
            if section == "profiles" then GridBags.RoutingUI:Profiles(GridBags.RoutingUI.profileButton) end
        end
        if section == "gold" then GridBags.GoldUI:Show() end
        if section == "crafting" then GridBags.CraftingUI:Show() end
        if section == "deliveries" then GridBags.DeliveryUI:Show() end
        if section == "protected" then GridBags.ProtectionUI:Show() end
        if section == "gather" then GridBags.RecipeGatherUI:Show() end
        if section == "history" or section == "preview" or section == "report" or section == "backups" then
            GridBags.ToolsUI:Show(section == "backups" and "history" or section)
            if section == "backups" then GridBags.ToolsUI:ConfigMenu(GridBags.ToolsUI.configButton) end
        end
    end)
end

local function IsCurrent(cell)
    if cell.readOnly or not G:IsActive() or G.root:IsHidden() then return false end
    if cell.bagId == BAG_BACKPACK and S:GetSelected(G) then return false end
    if not cell.itemIdentity or cell:IsHidden() then return false end
    if cell.bagId ~= BAG_BACKPACK and not G:IsBankScene() then return false end
    return GetItemId(cell.bagId, cell.slotIndex) ~= 0
        and Id64ToString(GetItemUniqueId(cell.bagId, cell.slotIndex)) == cell.itemIdentity
end

function G:CreateCell(panel, index, readOnly)
    -- A real inventory row allows Research Assistant/CraftStore decorators to run.
    local row = WM:CreateControlFromVirtual(ADDON .. panel.key .. (readOnly and "SavedRow" or "Row") .. index,
        panel.control, "ZO_PlayerInventorySlot")
    row:SetMouseEnabled(false)
    row.isGrid = true
    local cell = row:GetNamedChild("Button")
    cell.row = row
    cell:SetMouseEnabled(true)
    -- Live action handlers belong to ESO's inherited template. Calling them from
    -- an addon wrapper taints PickupInventoryItem / UseItem. Never replace them.
    if readOnly then
        for _, event in ipairs({ "OnClicked", "OnMouseDoubleClick", "OnDragStart", "OnReceiveDrag" }) do
            cell:SetHandler(event, function() end)
        end
        cell:SetHandler("OnMouseEnter", function(c)
          if c.snapshotItem then
            InitializeTooltip(ItemTooltip, c, TOPRIGHT, 0, 0, TOPLEFT)
            ItemTooltip:SetLink(c.snapshotItem.link)
            ItemTooltip:AddLine("Read-only character snapshot")
            if c.snapshotItem.playerLocked or c.snapshotItem.locked then ItemTooltip:AddLine("Locked") end
            if c.snapshotItem.equipSlot then
                ItemTooltip:AddLine(GridBags.Equipment:SlotName(c.snapshotItem.equipSlot))
            end
            GridBags.Equipment:Show(self, c)
          end
        end)
        cell:SetHandler("OnMouseExit", function() ClearTooltip(ItemTooltip); GridBags.Equipment:Clear() end)
    end
    cell:SetHandler("OnMouseWheel", function(_, delta) self:Wheel(panel, delta) end)
    cell.frame = Backdrop(row)
    cell.frame:SetDrawLayer(DL_BACKGROUND)
    cell.status = Label(cell, "", 1, 0, "ZoFontGameSmall")
    cell.status:SetDrawLayer(DL_OVERLAY)
    cell.status:SetMouseEnabled(false)
    cell.padlock = WM:CreateControl(nil, cell, CT_TEXTURE)
    cell.padlock:SetTexture(ZO_KEYBOARD_LOCKED_ICON or "EsoUI/Art/Inventory/inventory_locked_set_piece_icon.dds")
    cell.padlock:SetDimensions(14, 14)
    cell.padlock:SetAnchor(TOPLEFT, cell, TOPLEFT, 2, 2)
    cell.padlock:SetDrawLayer(DL_OVERLAY)
    cell.padlock:SetMouseEnabled(false)
    cell.padlock:SetHidden(true)
    cell.planButton = Button(row, "P", 0, 0, 20, function()
        if cell.routingItem then GridBags.RoutingUI:Mark(panel, cell.routingItem) end
    end)
    cell.planButton:ClearAnchors()
    cell.planButton:SetAnchor(BOTTOMLEFT, row, BOTTOMLEFT, 0, 0)
    cell.planButton:SetDimensions(20, 20)
    cell.planButton:SetDrawLayer(DL_OVERLAY)
    cell.planButton:SetHidden(true)
    if GridBags.Vendor and not readOnly then
        cell.saleMark = Button(row, "S", 0, 0, 18, function()
            if IsCurrent(cell) and cell.bagId == BAG_BACKPACK then
                GridBags.Vendor:ToggleMark(cell.slotIndex, cell.itemIdentity)
            end
        end)
        cell.saleMark:ClearAnchors()
        cell.saleMark:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT)
        cell.saleMark:SetDimensions(18, 18)
        cell.saleMark:SetDrawLayer(DL_OVERLAY)
        cell.saleMark:SetHidden(true)
        GridBags.Help:Bind(cell.saleMark, "Mark or unmark this stack for individual review at a merchant.")
    end
    return cell
end

function G:CreatePanel(key, title)
    local p = { key = key, title = title, scrollRow = 0, cells = {}, liveCells = {}, savedCells = {}, filter = nil, query = "" }
    p.control = WM:CreateControl(ADDON .. key, self.root, CT_CONTROL)
    p.upgrade = IconButton(p.control, BAG_UPGRADE_ICON, 32, function() self:OpenCapacityUpgrade(p) end)
    GridBags.Help:Bind(p.upgrade, function()
        local cost, reason = self:UpgradeInfo(p)
        local label = p.key == "Bank" and "Buy bank space" or "Buy backpack space"
        if cost and cost > 0 then
            reason = string.format("Next upgrade costs %d gold.", cost)
            if GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) < cost then
                reason = reason .. " Not enough carried gold."
            end
        end
        return label .. "\n" .. (p.upgrade.gridBagsCapacity or "") .. "\n" .. (reason or "No upgrade is available.")
    end)
    p.control:SetMouseEnabled(true)
    p.control:SetHandler("OnMouseWheel", function(_, delta) self:Wheel(p, delta) end)
    p.titleLabel = Label(p.control, title, 4, 0, "ZoFontWinH2")
    p.titleLabel:SetMaxLineCount(1)
    p.titleLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    p.count = Label(p.control, "", 4, 30)
    p.goldLabel = Label(p.control, "", 0, 0, "ZoFontGameSmall")
    p.sourceLabel = Label(p.control, "", 4, 126, "ZoFontGameSmall")
    p.sourceLabel:SetMaxLineCount(1)
    p.sourceLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    if key == "Backpack" then
        p.characterButton = Button(p.control, "Character...", 270, 0, 126, function(c) S:ShowSelector(self, c) end)
        p.compareButton = Button(p.control, "Compare...", 300, 58, 112, function(c) GridBags.Equipment:Menu(self, c) end)
    end
    Label(p.control, "Search", 4, 63)
    local searchBG = WM:CreateControl(nil, p.control, CT_BACKDROP)
    searchBG:SetDimensions(230, 28)
    searchBG:SetAnchor(TOPLEFT, p.control, TOPLEFT, 64, 58)
    searchBG:SetCenterColor(0.1, 0.11, 0.13, 1)
    searchBG:SetEdgeColor(0.4, 0.4, 0.4, 1)
    searchBG:SetEdgeTexture("", 1, 1, 1, 0)
    -- Native edit controls manage typing focus separately from raw keyboard
    -- capture. SetKeyboardEnabled(true) swallows scene keys even when unfocused.
    p.search = WM:CreateControlFromVirtual(ADDON .. key .. "Search", searchBG, "ZO_DefaultEditForBackdrop")
    p.search:SetAnchor(TOPLEFT, searchBG, TOPLEFT, 6, 2)
    p.search:SetAnchor(BOTTOMRIGHT, searchBG, BOTTOMRIGHT, -6, -2)
    p.search:SetFont("ZoFontGame")
    p.search:SetMaxInputChars(100)
    p.search:SetMouseEnabled(true)
    p.search:SetEditEnabled(true)
    GridBags.Help:Bind(p.search,"Search names in this panel, including saved snapshots. Click to type; Escape or Enter releases typing focus. Search changes the view, not routing rules or inventory contents.")
    p.search:LoseFocus()
    -- Clicking the padding should focus the input too.
    searchBG:SetMouseEnabled(true)
    searchBG:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            self:ReleaseSearchFocus()
            p.search:TakeFocus()
        end
    end)
    p.searchBackground = searchBG
    p.search:SetHandler("OnTextChanged", function(c)
        p.query = zo_strlower(c:GetText())
        p.scrollRow = 0
        self:QueueRefresh()
    end)
    p.search:SetHandler("OnEscape", function(c) c:LoseFocus() end)
    p.search:SetHandler("OnEnter", function(c) c:LoseFocus() end)

    local filters = {
        { "All" }, { "Weapons", ITEMFILTERTYPE_WEAPONS },
        { "Armor", ITEMFILTERTYPE_ARMOR }, { "Use", ITEMFILTERTYPE_CONSUMABLE },
        { "Craft", ITEMFILTERTYPE_CRAFTING }, { "Junk", "junk" },
    }
    p.filters = {}
    for i, entry in ipairs(filters) do
        local filter = entry[2]
        p.filters[i] = Button(p.control, entry[1], (i - 1) * 66, 94, 64, function()
            p.filter = filter
            p.scrollRow = 0
            self:Refresh()
        end)
    end
    p.rangeLabel = Label(p.control, "", 4, 0)
    p.scrollbar = WM:CreateControl(ADDON .. key .. "ScrollBar", p.control, CT_SLIDER)
    p.scrollbar:SetOrientation(ORIENTATION_VERTICAL)
    p.scrollbar:SetValueStep(1)
    p.scrollbar:SetThumbTexture("EsoUI/Art/Miscellaneous/scrollbox_elevator.dds",
        "EsoUI/Art/Miscellaneous/scrollbox_elevator.dds", "EsoUI/Art/Miscellaneous/scrollbox_elevator.dds", 14, 32, 0, 0, 1, 1)
    Backdrop(p.scrollbar)
    p.scrollbar:SetHandler("OnValueChanged", function(_, value)
        if p.syncingScroll then return end
        self:ScrollRows(p, math.floor(value + 0.5) - p.scrollRow)
    end)
    p.scrollbar:SetHandler("OnMouseWheel", function(_, delta) self:Wheel(p, delta) end)
    self.panels[#self.panels + 1] = p
    if key == "Backpack" then p.savedFilterUI = GridBags.SnapshotFilters:CreateUI(self, p.control) end
    return p
end

function G:ScrollRows(panel, direction)
    panel.scrollRow = zo_clamp(panel.scrollRow + direction, 0, panel.maxScrollRow or 0)
    self:Refresh()
end

function G:Wheel(panel, delta)
    if delta == 0 then return end
    self:ScrollRows(panel, delta > 0 and -1 or 1)
end

local function Matches(panel, item)
    if panel.query ~= "" and not string.find(item.name, panel.query, 1, true) then return false end
    if panel.filter == "junk" then return item.junk end
    if panel.filter == nil then return true end
    for _, filter in ipairs(item.filters) do
        if filter == panel.filter then return true end
    end
    return false
end

local function CanDisplayInQuickslots(item)
    if IsCurrentCampaignVengeanceRuleset and IsCurrentCampaignVengeanceRuleset()
        and IsItemVisuallyDisabledInVengeance and IsItemVisuallyDisabledInVengeance(item.bag, item.slot) then
        return false
    end
    for _, filter in ipairs(item.filters) do
        if filter == ITEMFILTERTYPE_QUICKSLOT then return true end
    end
    return false
end

function G:ReadItems(panel, bags)
    local items, used, capacity = {}, 0, 0
    panel.filterError = false
    local snapshot = panel.key == "Backpack" and S:GetSelected(self)
    local quickslots = self:IsQuickslotScene()
    if snapshot then
        if snapshot.afFilters then GridBags.SnapshotFilters:Normalize(snapshot, panel) end
        used, capacity = snapshot.used, snapshot.capacity
        for _, stored in ipairs(snapshot.items) do
            if Matches(panel, stored) and GridBags.SnapshotFilters:Matches(stored, panel.snapshotSelection) then
                -- Sorting and rendering must never mutate the saved record.
                local copy = {}
                for k, v in pairs(stored) do copy[k] = v end
                copy.snapshot = true
                items[#items + 1] = copy
            end
        end
    else
      for _, bag in ipairs(bags) do
        used = used + GetNumBagUsedSlots(bag)
        capacity = capacity + GetBagUseableSize(bag)
        for slot = 0, GetBagSize(bag) - 1 do
            if GetItemId(bag, slot) ~= 0 then
                local name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemName(bag, slot))
                local icon, stack, _, usable, locked, _, _, _, quality = GetItemInfo(bag, slot)
                local item = { bag = bag, slot = slot, name = zo_strlower(name),
                        icon = icon, stack = stack, usable = usable, locked = locked,
                        quality = quality, identity = Id64ToString(GetItemUniqueId(bag, slot)),
                        junk = IsItemJunk(bag, slot), playerLocked = IsItemPlayerLocked(bag, slot),
                        stolen = IsItemStolen(bag, slot), filters = { GetItemFilterTypeInfo(bag, slot) } }
                if Matches(panel, item) and ((quickslots and CanDisplayInQuickslots(item))
                    or (not quickslots and C:Matches(self, panel, bag, slot))) then
                    items[#items + 1] = item
                end
            end
        end
      end
    end
    table.sort(items, function(a, b)
        if self.saved.sort == "stack" and a.stack ~= b.stack then return a.stack > b.stack end
        if self.saved.sort == "type" and a.filters[1] ~= b.filters[1] then return (a.filters[1] or 0) < (b.filters[1] or 0) end
        if self.saved.sort == "quality" and a.quality ~= b.quality then return a.quality > b.quality end
        if self.saved.sort ~= "slot" and a.name ~= b.name then return a.name < b.name end
        if a.snapshot then return a.order < b.order end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
    return items, used, capacity
end

function G:RefreshPanel(panel, bags)
    local items, used, capacity = self:ReadItems(panel, bags)
    local pageSize = self.saved.columns * ROWS
    panel.maxScrollRow = math.max(0, math.ceil(#items / self.saved.columns) - ROWS)
    panel.scrollRow = zo_clamp(panel.scrollRow, 0, panel.maxScrollRow)
    local first = panel.scrollRow * self.saved.columns
    panel.syncingScroll = true
    panel.scrollbar:SetMinMax(0, panel.maxScrollRow)
    panel.scrollbar:SetValue(panel.scrollRow)
    panel.scrollbar:SetHidden(panel.maxScrollRow == 0)
    panel.syncingScroll = false
    panel.count:SetText(string.format("%d / %d slots used   |   %d matching", used, capacity, #items))
    local snapshot = panel.key == "Backpack" and S:GetSelected(self)
    local quickslots = self:IsQuickslotScene()
    self:RefreshCapacityUpgrade(panel, used, capacity, snapshot)
    local gold
    if snapshot then gold = snapshot.gold else gold = S:ReadGold(panel.key == "Bank") end
    local amount = gold ~= nil and string.format("%.0f", gold):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "") or "not captured"
    panel.goldLabel:SetText("Gold: " .. amount .. (snapshot and " (saved)" or ""))
    panel.goldLabel:SetHidden(self.saved.showGold == false)
    if snapshot then
        panel.titleLabel:SetText(snapshot.name .. " (snapshot)")
        local minutes = math.max(0, math.floor((GetTimeStamp() - snapshot.updatedAt) / 60))
        panel.sourceLabel:SetText(string.format("READ ONLY | Updated %s | %d min ago", GetDateStringFromTimestamp(snapshot.updatedAt), minutes))
    elseif quickslots then
        panel.titleLabel:SetText("Quickslots")
        panel.sourceLabel:SetText("Drag an item to the wheel or right-click for actions")
    else
        panel.titleLabel:SetText(panel.title .. " (LIVE)")
        panel.sourceLabel:SetText(panel.filterError and "External filter error - see chat" or
            (self.saved.externalFilters and "LIVE | Native / addon filters enabled" or "LIVE | Grid filters only"))
    end
    panel.rangeLabel:SetText(string.format("%d-%d of %d", #items == 0 and 0 or first + 1, math.min(first + pageSize, #items), #items))
    for i, control in ipairs(panel.filters) do
        local active = (i == 1 and panel.filter == nil) or
            (i == 2 and panel.filter == ITEMFILTERTYPE_WEAPONS) or
            (i == 3 and panel.filter == ITEMFILTERTYPE_ARMOR) or
            (i == 4 and panel.filter == ITEMFILTERTYPE_CONSUMABLE) or
            (i == 5 and panel.filter == ITEMFILTERTYPE_CRAFTING) or
            (i == 6 and panel.filter == "junk")
        control:SetAlpha(active and 1 or 0.55)
    end
    local pool = snapshot and panel.savedCells or panel.liveCells
    for _, c in ipairs(panel.cells) do c:SetHidden(true); c.row:SetHidden(true) end
    panel.cells = pool
    for i = 1, pageSize do
        local c = panel.cells[i]
        if not c then c = self:CreateCell(panel, i, snapshot ~= nil and snapshot ~= false); pool[i] = c end
        c.row:SetDimensions(self.saved.size, self.saved.size)
        c.row:ClearAnchors()
        c.row:SetAnchor(TOPLEFT, panel.control, TOPLEFT,
            ((i - 1) % self.saved.columns) * (self.saved.size + GAP),
            (self.gridY or GRID_Y) + math.floor((i - 1) / self.saved.columns) * (self.saved.size + GAP))
        local item = items[first + i]
        c:SetHidden(item == nil)
        c.row:SetHidden(item == nil)
        if item then
            c.routingItem = item
            c.planButton:SetHidden(quickslots or not self.planMode or item.equipSlot ~= nil)
            c.readOnly = item.snapshot or false
            c:SetMouseEnabled(true)
            c.snapshotItem = item.snapshot and item or nil
            c.itemIdentity = item.identity
            if c.saleMark then
                local saleItem = item.bag == BAG_BACKPACK and self.sceneName == "inventory" and not quickslots
                    and GridBags.Vendor:Read(item.slot)
                local marked = saleItem and GridBags.Vendor:IsMarked(saleItem)
                c.saleMark:SetHidden(not saleItem or not (self.planMode or marked))
                c.saleMark:SetText(marked and "S*" or "S")
            end
            C:HideDecorations(c)
            if item.snapshot then
                c.bagId, c.slotIndex, c.slotType, c.dataEntry = nil, nil, nil, nil
                local cooldown = c:GetNamedChild("Cooldown")
                if cooldown then cooldown:ResetCooldown(); cooldown:SetHidden(true) end
                ZO_ItemSlot_SetupSlot(c, item.stack, item.icon, true, false)
            else
                C:SetupRow(self, panel, c, item)
                ZO_Inventory_BindSlot(c, item.bag == BAG_BACKPACK and SLOT_TYPE_ITEM or SLOT_TYPE_BANK_ITEM,
                    item.slot, item.bag)
                ZO_Inventory_SetupSlot(c, item.stack, item.icon, item.usable, item.locked)
            end
            c:ClearAnchors()
            c:SetAnchorFill(c.row)
            c:SetDimensions(self.saved.size, self.saved.size)
            local r, g, b = GetInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS, item.quality)
            c.frame:SetEdgeColor(r, g, b, 1)
            local status = ""
            local locked = item.playerLocked or item.locked
            c.padlock:SetHidden(not locked)
            c.status:ClearAnchors()
            c.status:SetAnchor(TOPLEFT, c, TOPLEFT, locked and 17 or 1, 0)
            if item.stolen then status = status .. "S" end
            if item.junk then status = status .. "J" end
            c.status:SetText(status)
        else
            c.routingItem = nil
            c.padlock:SetHidden(true)
            c.planButton:SetHidden(true)
            if c.saleMark then c.saleMark:SetHidden(true) end
            c.itemIdentity = nil
            c.snapshotItem = nil
            C:HideDecorations(c)
        end
    end
    for i = pageSize + 1, #panel.cells do
        panel.cells[i]:SetHidden(true)
        panel.cells[i].row:SetHidden(true)
        panel.cells[i].itemIdentity = nil
    end
end

function G:ClearHover()
    GridBags.Equipment:Clear()
    for _, panel in ipairs(self.panels) do
        for _, cell in ipairs(panel.cells) do
            if ItemTooltip:GetOwner() == cell or ItemTooltip:GetOwner() == cell.row or WM:GetMouseOverControl() == cell then
                cell:GetHandler("OnMouseExit")(cell)
            end
        end
    end
end

function G:UpdateTransferControls()
    if not self.continueTransfers then return end
    local routing = GridBags.Routing
    local visit = routing.data and routing.data.visit
    local banking = self:IsBankScene()
    local status = routing.notice or (visit and visit.open and visit.status) or ""
    if GridBags.Activity:IsPaused() then status = "Transfers paused"
    elseif routing.pending then status = "Verifying item transfer..."
    elseif routing.current then status = "Waiting for confirmation"
    elseif GridBags.Gold and GridBags.Gold:IsBusy() then status = "Waiting for gold transfer" end
    self.continueTransfers:SetHidden(not banking)
    self.continueTransfers:SetEnabled(routing:CanContinue() and true or false)
    self.transferStatus:SetHidden(not banking)
    self.transferStatus:SetText(status)
end

function G:Refresh()
    local quickslots = self:IsQuickslotScene()
    self:ShowQuickslotGrid(quickslots and self:IsActive() and not self.nativeFiltersMode)
    if not self:IsActive() then
        if GridBags.Layout.owner then GridBags.Layout:Stop() end
        if GridBags.GoldUI.window then GridBags.GoldUI:Close() end
        if GridBags.ToolsUI.window then GridBags.ToolsUI:Close() end
        if GridBags.RoutingUI.window then GridBags.RoutingUI:Close() end
        if GridBags.CraftingUI.window then GridBags.CraftingUI:Close() end
        if GridBags.DeliveryUI.window then GridBags.DeliveryUI:Close() end
        if GridBags.ProtectionUI.window then GridBags.ProtectionUI:Close() end
        if GridBags.RecipeGatherUI.window and not GridBags.RecipeGatherUI.allowCrafting then GridBags.RecipeGatherUI:Close() end
        A:Restore()
        C:NativeVisibility(self, true)
        self:ClearHover()
        self.root:SetHidden(true)
        self:ReleaseSearchFocus()
        self.returnToGrid:SetHidden(not (not self.saved.enabled and self:IsSupportedScene()))
        return
    end
    if self.nativeFiltersMode then
        GridBags.Layout:Stop()
        GridBags.GoldUI:Close()
        GridBags.ToolsUI:Close()
        GridBags.RoutingUI:Close()
        GridBags.CraftingUI:Close()
        GridBags.DeliveryUI:Close()
        GridBags.ProtectionUI:Close()
        if not GridBags.RecipeGatherUI.allowCrafting then GridBags.RecipeGatherUI:Close()end
        A:Restore()
        C:NativeVisibility(self, true)
        self:ClearHover()
        self.root:SetHidden(true)
        self:ReleaseSearchFocus()
        self.returnToGrid:SetHidden(false)
        return
    end
    self.returnToGrid:SetHidden(true)
    C:NativeVisibility(self, false)
    -- Keep native context-menu action closures bound to their original cells.
    if ZO_Menu and not ZO_Menu:IsHidden() then self:QueueRefresh(); return end
    self:ClearHover()
    local banking = self:IsBankScene()
    self.markButton:SetText(self.planMode and "Mark items: ON" or "Mark items: off")
    self.pauseButton:SetText(GridBags.Activity:IsPaused() and "Resume transfers" or "Pause transfers")
    self:UpdateTransferControls()
    if banking then self.selectedCharacter = S.characterId end
    local selectedSnapshot = S:GetSelected(self)
    self.filtersButton:SetEnabled(not quickslots)
    self.quickslotButton:SetHidden(banking or not INVENTORY_MENU_BAR or not KEYBOARD_QUICKSLOT_CIRCLE_FRAGMENT)
    self.quickslotButton:SetNormalTexture(QUICKSLOT_ICON .. (quickslots and "down.dds" or "up.dds"))
    if quickslots then
        self.hintLabel:SetText("Quickslot wheel: drag to assign   |   Standard view: collectibles and quest items")
    elseif selectedSnapshot then
        self.hintLabel:SetText(selectedSnapshot.afFilters and "Read-only snapshot | Filter saved classifications and search saved item names" or
            "Detailed snapshot filters need a fresh capture with Advanced Filters enabled. Log into the character or revisit the banker.")
    else
        self.hintLabel:SetText("Double-click: use / transfer   |   Right-click: actions   |   Wheel: scroll   |   S: stolen  J: junk")
    end
    local panelWidth = math.max(422, self.saved.columns * (self.saved.size + GAP) + 17)
    local filterHeight = A:ShouldShow(self) and 176 or 0
    self.gridY = GRID_Y + (selectedSnapshot and 170 or 0)
    local footerY = self.gridY + ROWS * (self.saved.size + GAP) + 8
    local summaryBottom = PANEL_TOP + filterHeight + footerY + SUMMARY_HEIGHT
    local actionArea = 8 + ACTION_HEIGHT + UPPER_ACTION_BOTTOM
    self.root:SetDimensions(panelWidth * (banking and 2 or 1) + (banking and 64 or 40), summaryBottom + actionArea)
    if banking then
        local statusRight = self.root:GetWidth() - 16 - self.sortButton:GetWidth() - self.continueTransfers:GetWidth() - 24
        local logRight = 278 + self.logButton:GetWidth()
        self.transferStatus:SetDimensions(math.min(250, statusRight - logRight - 12), ACTION_HEIGHT)
    end
    -- Fit smaller displays and larger UI scaling while retaining all controls.
    self.root:SetScale(math.min(1, (GuiRoot:GetWidth() - 50) / self.root:GetWidth(),
        (GuiRoot:GetHeight() - 90) / self.root:GetHeight()))
    GridBags.Layout:Apply()
    self.depositCurrency:SetHidden(not banking); self.withdrawCurrency:SetHidden(not banking)
    for i, panel in ipairs(self.panels) do
        panel.control:ClearAnchors()
        panel.control:SetAnchor(TOPLEFT, self.root, TOPLEFT, 20 + (i - 1) * (panelWidth + 24), PANEL_TOP + filterHeight)
        panel.control:SetDimensions(panelWidth, footerY + SUMMARY_HEIGHT)
        local detailedSnapshot = selectedSnapshot ~= nil and selectedSnapshot.afFilters ~= nil
        for _, control in ipairs(panel.filters) do control:SetHidden(quickslots or filterHeight > 0 or detailedSnapshot) end
        if quickslots or filterHeight > 0 or detailedSnapshot then panel.filter = nil end
        if panel.savedFilterUI then
            panel.savedFilterUI.control:SetHidden(not selectedSnapshot)
            if selectedSnapshot then GridBags.SnapshotFilters:UpdateUI(self, panel.savedFilterUI, selectedSnapshot, panelWidth) end
        end
        panel.sourceLabel:SetDimensions(panelWidth - 8, 24)
        panel.titleLabel:SetDimensions(panelWidth - (panel.characterButton and 144 or 8), 30)
        if panel.characterButton then
            panel.characterButton:SetHidden(quickslots)
            panel.compareButton:SetHidden(quickslots)
            panel.characterButton:SetEnabled(not banking)
            panel.characterButton:ClearAnchors()
            panel.characterButton:SetAnchor(TOPRIGHT, panel.control, TOPRIGHT, -4, 0)
            panel.compareButton:SetText(self.compareCharacter and "Compare: ON" or "Compare...")
        end
        panel.scrollbar:ClearAnchors()
        panel.scrollbar:SetAnchor(TOPRIGHT, panel.control, TOPRIGHT, -2, self.gridY)
        panel.scrollbar:SetDimensions(14, ROWS * (self.saved.size + GAP) - GAP)
        panel.rangeLabel:ClearAnchors()
        panel.rangeLabel:SetAnchor(TOPLEFT, panel.control, TOPLEFT, 4, footerY + 7)
        panel.goldLabel:ClearAnchors()
        panel.goldLabel:SetAnchor(TOPLEFT, panel.control, TOPLEFT, 164, footerY + 7)
        panel.goldLabel:SetDimensions(panelWidth - 204, 23)
        panel.upgrade:ClearAnchors()
        panel.upgrade:SetAnchor(TOPRIGHT, panel.control, TOPRIGHT, -4, footerY)
    end
    A:Update(self, math.min(650, self.root:GetWidth() - 40))
    self.bank.control:SetHidden(not banking)
    self:RefreshPanel(self.backpack, { BAG_BACKPACK })
    if banking then self:RefreshPanel(self.bank, { BAG_BANK, BAG_SUBSCRIBER_BANK }) end
    self.root:SetHidden(false)
    local hovered = WM:GetMouseOverControl()
    if hovered and hovered.itemIdentity and IsCurrent(hovered) then
        ZO_InventorySlot_OnMouseEnter(hovered)
    elseif hovered and hovered.readOnly and hovered.snapshotItem and not hovered:IsHidden() then
        hovered:GetHandler("OnMouseEnter")(hovered)
    end
end

function G:Initialize()
    GridBags.Equipment:Initialize(self)
    self.saved = ZO_SavedVars:NewAccountWide("GridBagsSavedVariables", 1, nil, DEFAULTS)
    self.version = VERSION
    self.root = WM:CreateTopLevelWindow("GridBagsWindow")
    self.root:SetHidden(true)
    self.root:SetMouseEnabled(true)
    self.root:SetDrawTier(DT_MEDIUM)
    Backdrop(self.root)
    GridBags.Layout:Initialize(self)
    Label(self.root, "GRIDBAGS " .. VERSION, 20, 12, "ZoFontWinH3")
    local close = Button(self.root, "Standard view", 0, 0, 140, function()
        self.saved.enabled = false
        self:Refresh()
        d("GridBags hidden. Type /gridbags to enable it again.")
    end)
    close:ClearAnchors()
    close:SetAnchor(TOPRIGHT, self.root, TOPRIGHT, -16, 8)
    self.backpack = self:CreatePanel("Backpack", "Backpack")
    self.bank = self:CreatePanel("Bank", "Personal bank")
    local filters = Button(self.root, "Filters", 0, 0, 110, function(button)
        local snapshot = S:GetSelected(self)
        if snapshot then
            if snapshot.afFilters then GridBags.SnapshotFilters:Menu(self, button, "category")
            else d("GridBags: refresh this character's snapshot by logging into it, or visit a banker to refresh the saved account bank.") end
            return
        end
        if A:IsAvailable() then
            if not self.saved.externalFilters then
                self.saved.externalFilters = true
                self.saved.embeddedFilters = true
            else
                self.saved.embeddedFilters = not self.saved.embeddedFilters
            end
        else
            self.nativeFiltersMode = true
        end
        self:Refresh()
    end)
    self.filtersButton = filters
    filters:ClearAnchors()
    filters:SetAnchor(TOPRIGHT, self.root, TOPRIGHT, -162, 8)
    self.quickslotButton = IconButton(self.root, QUICKSLOT_ICON, 30, function() self:ToggleQuickslots() end)
    self.quickslotButton:SetAnchor(RIGHT, filters, LEFT, -3, 0)
    GridBags.Help:Bind(self.quickslotButton, function()
        return self:IsQuickslotScene() and "Return to the backpack grid" or "Set up the quickslot wheel"
    end)
    self.returnToGrid = WM:CreateTopLevelWindow("GridBagsReturnWindow")
    self.returnToGrid:SetDimensions(160, 36)
    self.returnToGrid:SetMouseEnabled(true)
    self.returnToGrid:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -35, 55)
    self.returnToGrid:SetHidden(true)
    self.returnButton = Button(self.returnToGrid, "GridBags view", 0, 0, 160, function()
        self.saved.enabled = true
        self.nativeFiltersMode = false
        self:Refresh()
    end)
    local hint = Label(self.root, "", 0, 0, "ZoFontGameSmall")
    self.hintLabel = hint
    hint:ClearAnchors()
    hint:SetAnchor(BOTTOMLEFT, self.root, BOTTOMLEFT, 16, -12)
    hint:SetAnchor(BOTTOMRIGHT, self.root, BOTTOMRIGHT, -16, -12)
    local planner = Button(self.root, "Planner", 0, 0, 100, function() GridBags.RoutingUI:Show() end)
    planner:ClearAnchors(); planner:SetAnchor(BOTTOMLEFT, self.root, BOTTOMLEFT, 16, -51)
    self.markButton = Button(self.root, "Mark items: off", 0, 0, 150, function()
        self.planMode = not self.planMode; self:Refresh()
    end)
    self.markButton:ClearAnchors(); self.markButton:SetAnchor(BOTTOMLEFT, self.root, BOTTOMLEFT, 122, -51)
    self.logButton = Button(self.root, "Log", 0, 0, 60, function() GridBags.ToolsUI:Show("history") end)
    self.logButton:ClearAnchors(); self.logButton:SetAnchor(BOTTOMLEFT, self.root, BOTTOMLEFT, 278, -51)
    local sort = Button(self.root, "Sort...", 0, 0, 100, function(button)
        ClearMenu()
        for _, value in ipairs({ "name", "quality", "type", "stack", "slot" }) do
            local mode = value
            AddMenuItem(mode, function() self.saved.sort = mode; ClearMenu(); self:Refresh() end)
        end
        ShowMenu(button)
    end)
    self.sortButton = sort
    sort:ClearAnchors(); sort:SetAnchor(BOTTOMRIGHT, self.root, BOTTOMRIGHT, -16, -51)
    self.lockButton = Button(self.root, "Locked", 0, 0, 100, function()
        local layout = GridBags.Layout:Get(GridBags.Layout:Mode())
        GridBags.Layout:SetLocked(GridBags.Layout:Mode(), not layout.locked)
    end)
    self.lockButton:ClearAnchors(); self.lockButton:SetAnchor(BOTTOMLEFT, self.root, BOTTOMLEFT, 16, -UPPER_ACTION_BOTTOM)
    local goldRules = Button(self.root, "Gold rules...", 0, 0, 130, function() GridBags.GoldUI:Show() end)
    goldRules:ClearAnchors(); goldRules:SetAnchor(BOTTOMLEFT, self.root, BOTTOMLEFT, 122, -UPPER_ACTION_BOTTOM)
    self.depositCurrency = Button(self.root, "Deposit currency", 0, 0, 160, function() GridBags.Gold:Manual("deposit") end)
    self.depositCurrency:ClearAnchors(); self.depositCurrency:SetAnchor(BOTTOMLEFT, self.root, BOTTOMLEFT, 268, -UPPER_ACTION_BOTTOM)
    self.withdrawCurrency = Button(self.root, "Withdraw currency", 0, 0, 160, function() GridBags.Gold:Manual("withdraw") end)
    self.withdrawCurrency:ClearAnchors(); self.withdrawCurrency:SetAnchor(BOTTOMLEFT, self.root, BOTTOMLEFT, 438, -UPPER_ACTION_BOTTOM)
    self.pauseButton = Button(self.root, "Pause transfers", 0, 0, 140, function() GridBags.Activity:SetPaused(not GridBags.Activity:IsPaused()) end)
    self.pauseButton:ClearAnchors(); self.pauseButton:SetAnchor(BOTTOMRIGHT, self.root, BOTTOMRIGHT, -16, -UPPER_ACTION_BOTTOM)
    self.continueTransfers = Button(self.root, "Start / Continue transfers", 0, 0, 215, function()
        GridBags.Routing:Continue()
    end)
    self.continueTransfers:ClearAnchors()
    self.continueTransfers:SetAnchor(BOTTOMRIGHT, sort, BOTTOMLEFT, -12, 0)
    self.transferStatus = Label(self.root, "", 0, 0, "ZoFontGameSmall")
    self.transferStatus:ClearAnchors()
    self.transferStatus:SetAnchor(RIGHT, self.continueTransfers, LEFT, -12, 0)
    self.transferStatus:SetDimensions(250, 28)
    for _, name in ipairs({ "inventory", "bank" }) do
        local scene = SCENE_MANAGER:GetScene(name)
        scene:RegisterCallback("StateChange", function(_, state)
            if state == SCENE_SHOWING or state == SCENE_SHOWN then
                self.sceneName = name
                if state == SCENE_SHOWING then self.afInventoryType = nil end
                if state == SCENE_SHOWING then self:ReleaseSearchFocus() end
                self:Refresh()
            elseif self.sceneName == name and (state == SCENE_HIDING or state == SCENE_HIDDEN) then
                self.sceneName = nil
                self.nativeFiltersMode = false
                self:Refresh()
            end
        end)
    end
    for _, fragment in pairs({ INVENTORY_FRAGMENT, KEYBOARD_QUICKSLOT_CIRCLE_FRAGMENT }) do
        fragment:RegisterCallback("StateChange", function()
            if self.sceneName == "inventory" then self:QueueRefresh() end
        end)
    end
    for _, event in pairs({ EVENT_INVENTORY_SLOT_LOCKED, EVENT_INVENTORY_SLOT_UNLOCKED,
        EVENT_INVENTORY_BAG_CAPACITY_CHANGED, EVENT_INVENTORY_BANK_CAPACITY_CHANGED, EVENT_MONEY_UPDATE }) do
        EM:RegisterForEvent(ADDON, event, function() self:QueueRefresh() end)
    end
    G.RegisterBagEvent(ADDON, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_, bag, slot)
        -- Block interaction with stale pooled rows until the pending rebind.
        for _, panel in ipairs(self.panels) do
            for _, cell in ipairs(panel.liveCells) do
                if cell.bagId == bag and cell.slotIndex == slot then cell:SetMouseEnabled(false) end
            end
        end
        self:QueueRefresh()
    end, BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_WORN)
    EM:RegisterForEvent(ADDON, EVENT_INVENTORY_FULL_UPDATE, function() self:QueueRefresh() end)
    EM:RegisterForEvent(ADDON, EVENT_CLOSE_BANK, function() self:Refresh() end)
    EM:RegisterForEvent(ADDON, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function() self:Refresh() end)
    GridBags.Activity:Initialize(self)
    S:Initialize(self)
    GridBags.Routing:Initialize(self)
    GridBags.RoutingUI:Initialize(self)
    GridBags.CraftingUI:Initialize(self)
    GridBags.Gold:Initialize(self)
    GridBags.GoldUI:Initialize(self)
    GridBags.ToolsUI:Initialize(self)
    GridBags.DeliveryUI:Initialize(self)
    GridBags.ProtectionUI:Initialize(self)
    GridBags.RecipeGatherUI:Initialize()
    C:Initialize(self)
    A:Initialize(self)
    if GridBags.Vendor then GridBags.Vendor:Initialize(self, Label, Button, Backdrop) end
    SLASH_COMMANDS["/gridbags"] = function(text)
        local command, value = string.match(text or "", "^%s*(%S*)%s*(%S*)")
        if command == "status" then
            local snapshot = S:GetSelected(self)
            local ui = self.backpack.savedFilterUI
            d(string.format("GridBags %s | view=%s | categories=%d | snapshot panel=%s | grid=%s | live filters=%s/%s",
                VERSION, snapshot and snapshot.name or "LIVE", snapshot and snapshot.afFilters and #snapshot.afFilters.categories or 0,
                ui and not ui.control:IsControlHidden() and "shown" or "hidden", self.root:IsHidden() and "hidden" or "shown",
                tostring(self.saved.externalFilters), tostring(self.saved.embeddedFilters)))
            return
        elseif command == "size" and tonumber(value) then
            self.saved.size = zo_clamp(math.floor(tonumber(value)), 36, 64)
        elseif command == "columns" and tonumber(value) then
            self.saved.columns = zo_clamp(math.floor(tonumber(value)), 6, 12)
        elseif command == "planner" then GridBags.RoutingUI:Show(); return
        elseif command == "crafting" then self:OpenInventoryTools("crafting"); return
        elseif command == "deliveries" then self:OpenInventoryTools("deliveries"); return
        elseif command == "protected" then self:OpenInventoryTools("protected"); return
        elseif command == "gather" then self:OpenInventoryTools("gather"); return
        elseif command == "sort" and (value == "name" or value == "quality" or value == "type" or value == "stack" or value == "slot") then
            self.saved.sort = value
        elseif command == "" then
            self.saved.enabled = not self.saved.enabled
        else
            d("GridBags: /gridbags | status | planner | crafting | deliveries | protected | gather | size 36-64 | columns 6-12 | sort name/quality/type/stack/slot")
            return
        end
        self:Refresh()
        if GridBags.Vendor and GridBags.Vendor.window then GridBags.Vendor:Refresh() end
        d("GridBags " .. (self.saved.enabled and "enabled. Open inventory or your personal bank." or "disabled."))
    end
end

EM:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= ADDON then return end
    EM:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)
    G:Initialize()
end)
