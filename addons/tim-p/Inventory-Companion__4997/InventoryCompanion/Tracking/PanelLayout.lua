local this = InventoryCompanion
local layout = {}
this.PanelLayout = layout

local panels, order, positions, drag
local activeKey, activeProfile, ready, geometry
local storagePanel, storageGeometry, storageDragging
local storageDragContext, storageDragProfile
local SnapDrop
local sceneWindows = {
    { "inventory", "Layout_InventoryScene", "ZO_PlayerInventory" },
    { "bank", "Layout_BankScene", "ZO_PlayerBank" },
    { "houseBank", "Layout_HouseBankScene", "ZO_HouseBank" },
    { "guildBank", "Layout_GuildBankScene", "ZO_GuildBank" },
    { "furnitureVault", "Layout_FurnitureVaultScene", "ZO_FurnitureVault" },
    { "store", "Layout_MerchantScene", "ZO_PlayerInventory" },
    { "store_keyboard", "Layout_MerchantScene", "ZO_PlayerInventory" },
    { "fence_keyboard", "Layout_FenceScene", "ZO_PlayerInventory" },
}
local relatedWindows = {
    Layout_InventoryScene = { "ZO_PlayerInventory", "ZO_Character", "ZO_CharacterWindowStats",
        "ZO_PlayerProgress", "ZO_MainMenuCategoryBar" },
    Layout_BankScene = { "ZO_PlayerBank", "ZO_PlayerInventory", "ZO_PlayerBankMenu" },
    Layout_HouseBankScene = { "ZO_HouseBank", "ZO_PlayerInventory", "ZO_HouseBankMenu" },
    Layout_GuildBankScene = { "ZO_GuildBank", "ZO_PlayerInventory", "ZO_GuildBankMenu" },
    Layout_FurnitureVaultScene = { "ZO_FurnitureVault", "ZO_PlayerInventory", "ZO_FurnitureVaultMenu" },
    Layout_MerchantScene = { "ZO_PlayerInventory", "ZO_StoreWindow", "ZO_BuyBack",
        "ZO_RepairWindow", "ZO_StoreWindowMenu", "ZO_StorePanelTabContainer" },
    Layout_FenceScene = { "ZO_PlayerInventory", "ZO_Fence_Keyboard_WindowMenu" },
    Layout_SettingsScene = { "LAMAddonSettingsWindow", "ZO_OptionsWindow", "ZO_AddOns", "ZO_GameMenu_InGame" },
}
local rightBackdropWindows = {
    Layout_InventoryScene = "ZO_PlayerInventory",
    Layout_BankScene = "ZO_PlayerBank",
    Layout_HouseBankScene = "ZO_HouseBank",
    Layout_GuildBankScene = "ZO_GuildBank",
    Layout_FurnitureVaultScene = "ZO_FurnitureVault",
    Layout_MerchantScene = "ZO_PlayerInventory",
    Layout_FenceScene = "ZO_PlayerInventory",
}
local NORMAL = "Layout_NoScene"
-- One of the trackerPlaces is open with a gamepad. This isn't a saved layout: all panels but the tracker are as in NORMAL.
local GAMEPAD_PLACE = "GamepadPlace"
local SNAP_DISTANCE = 12
local SNAP_GAP = 5
local SETTINGS_RIGHT_CLEARANCE = 8
local Intersects, Clamp = LibTimsUtilities.Geometry.Intersects, LibTimsUtilities.Geometry.Clamp
-- With a gamepad, the tracker stays visible while one of these is open.
local trackerPlaces = {
    [LibTimsUtilities.Interactions.Bank] = true,
    [LibTimsUtilities.Interactions.Store] = true,
    [LibTimsUtilities.Interactions.Fence] = true,
    [LibTimsUtilities.Interactions.Inventory] = true,
}

local function IsTrackerPlaceOpen()
    return trackerPlaces[LibTimsUtilities.Interactions.GetActive()] == true
end

-- Whether panels keep clear of a window there, and have positions of their own.
local function IsWindowLayout(key)
    return key ~= NORMAL and key ~= GAMEPAD_PLACE
end

local function CopyPosition(position)
    return { offsetX = position.offsetX, offsetY = position.offsetY }
end

local function Rectangle(control, position)
    return { x = position.offsetX, y = position.offsetY,
        width = control:GetWidth(), height = control:GetHeight() }
end

local function SameGeometry(previous, current)
    if previous == nil or #previous ~= #current then return false end
    for index, value in ipairs(current) do
        if previous[index] ~= value then return false end
    end
    return true
end

-- Pure geometry entry point, also used by the isolated placement tests.
function layout.PlaceDisplaced(displaced, window, zos, retained, width, height)
    local obstacles = {}
    for _, rect in ipairs(zos) do obstacles[#obstacles + 1] = rect end
    for _, rect in ipairs(retained) do obstacles[#obstacles + 1] = rect end
    local function TrySide(right)
        local result, cursor = {}, math.max(0, window.y)
        for _, panel in ipairs(displaced) do
            local x = right and window.x + window.width + 5 or window.x - 5 - panel.width
            local y = cursor
            if x < 0 or x + panel.width > width then return nil end
            while true do
                local nextY = y
                local rect = { x = x, y = y, width = panel.width, height = panel.height }
                for _, obstacle in ipairs(obstacles) do
                    if Intersects(rect, obstacle, 5) then
                        nextY = math.max(nextY, obstacle.y + obstacle.height + 5)
                    end
                end
                if nextY == y then break end
                y = nextY
            end
            if y + panel.height > height then return nil end
            result[panel.key] = { offsetX = x, offsetY = y }
            cursor = y + panel.height + 5
        end
        return result
    end
    local result = TrySide(true) or TrySide(false)
    if result then return result end
    local groupWidth, groupHeight = 0, 0
    for index, panel in ipairs(displaced) do
        groupWidth = math.max(groupWidth, (index - 1) * 20 + panel.width)
        groupHeight = math.max(groupHeight, (index - 1) * 20 + panel.height)
    end
    local candidates = {
        { window.x + window.width + 5, window.y },
        { window.x - 5 - groupWidth, window.y },
        { width - groupWidth, 0 }, { 0, 0 },
        { width - groupWidth, height - groupHeight }, { 0, height - groupHeight },
    }
    local first, firstZosClear
    for _, candidate in ipairs(candidates) do
        local baseX = Clamp(candidate[1], groupWidth, width)
        local baseY = Clamp(candidate[2], groupHeight, height)
        local clear = true
        result = {}
        for index, panel in ipairs(displaced) do
            local x = Clamp(baseX + (index - 1) * 20, panel.width, width)
            local y = Clamp(baseY + (index - 1) * 20, panel.height, height)
            result[panel.key] = { offsetX = x, offsetY = y }
            local rect = { x = x, y = y, width = panel.width, height = panel.height }
            for _, obstacle in ipairs(zos) do
                if Intersects(rect, obstacle, 5) then clear = false end
            end
        end
        first = first or result
        if clear then
            firstZosClear = firstZosClear or result
            for _, panel in ipairs(displaced) do
                local position = result[panel.key]
                local bounds = { x = position.offsetX, y = position.offsetY, width = panel.width, height = panel.height }
                for _, obstacle in ipairs(retained) do
                    if Intersects(bounds, obstacle, 5) then clear = false end
                end
            end
        end
        if clear then return result end
    end
    return firstZosClear or first
end

function layout.Initialize()
    panels, order, positions, drag = {}, {}, {}, nil
    activeKey, activeProfile, ready = NORMAL, this.GetSettingsProfile(), false
    geometry = nil
    storagePanel, storageGeometry, storageDragging = nil, nil, false
    storageDragContext, storageDragProfile = nil, nil
end

function layout.IsNormalContext()
    return activeKey == NORMAL
end

function layout.RegisterPanel(key, control)
    if panels[key] then
        assert(panels[key] == control, "Panel registered with a different control: " .. key)
        return
    end

    panels[key] = control
    order[#order + 1] = key
    positions[key] = CopyPosition(this.GetPanelLayout(key, NORMAL))
    control:SetHandler("OnMoveStart", function() layout.OnMoveStart(key) end)
    control:SetHandler("OnMoveStop", function() layout.OnMoveStop(key) end)
    layout.ApplyPanelPosition(key)
end

function layout.RegisterItemTransfersPanel(control)
    assert(storagePanel == nil or storagePanel == control, "Quick Transfers registered with a different control")
    storagePanel = control
    control:SetHandler("OnMoveStart", function()
        local context = this.GetItemTransferContext()
        assert(context ~= nil, "Quick Transfers drag requires open storage")
        storageDragContext, storageDragProfile = context.key, this.GetSettingsProfile()
        storageDragging = true
    end)
    control:SetHandler("OnMoveStop", function()
        if not storageDragging then return end
        layout.UpdateContext()
        if not storageDragging then return end
        local context = this.GetItemTransferContext()
        if not context or context.key ~= storageDragContext or this.GetSettingsProfile() ~= storageDragProfile then
            storageDragging = false
            storageDragContext, storageDragProfile = nil, nil
            layout.UpdateContext()
            return
        end
        local dropped = { offsetX = control:GetLeft(), offsetY = control:GetTop() }
        local position = not IsShiftKeyDown() and SnapDrop("ItemTransfers", dropped, control) or dropped
        this.SaveItemTransfersPanelPosition(storageDragContext, position.offsetX, position.offsetY)
        storageDragging = false
        storageDragContext, storageDragProfile = nil, nil
        storageGeometry = nil
        if position ~= dropped then
            control:ClearAnchors()
            control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, position.offsetX, position.offsetY)
        end
        layout.UpdateContext()
    end)
    layout.UpdateContext()
end

function layout.ApplyPanelPosition(key)
    local control, position = panels[key], positions[key]
    if control:GetLeft() == position.offsetX and control:GetTop() == position.offsetY then return end
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, position.offsetX, position.offsetY)
end

local function NormalVisible(key)
    if key == "Tracker" then return this.GetPanelSettings(key).showTrackedItemsPanel end
    if key == "Currency" then
        return this.HasVisibleCurrencyResources() or this.HasVisibleCapacityResources()
            or this.SettingsVersion >= 17 and this.HasVisibleSummaryGroups()
    end
    if not this.GetProgressBarSettings(key).showBar then return false end
    for _, resource in ipairs(this.GetProgressBarResources()) do
        if resource.key == key then return this.GetProgressBarResourceValues(resource) ~= nil end
    end
    return false
end

local function ResolveContext()
    local editor, window = this.IsEditorWindowOpen()
    if editor then return "Layout_EditorScene", window end
    -- With a gamepad, only the tracker has a place beside the game's windows.
    if IsInGamepadPreferredMode() then return IsTrackerPlaceOpen() and GAMEPAD_PLACE or NORMAL end
    if this.state.isCurrencySettingsOpen and SCENE_MANAGER:IsShowing("gameMenuInGame") then
        for _, name in ipairs(relatedWindows.Layout_SettingsScene) do
            local control = _G[name]
            if control and not control:IsHidden() then return "Layout_SettingsScene", control end
        end
    end
    for _, entry in ipairs(sceneWindows) do
        if SCENE_MANAGER:IsShowing(entry[1]) then
            for _, name in ipairs(relatedWindows[entry[2]] or { entry[3] }) do
                local control = _G[name]
                if control and not control:IsHidden() then return entry[2], control end
            end
        end
    end
    return NORMAL
end

local function CollectObstacles(key, window)
    local obstacles = {}
    local rightBackdropWindow = rightBackdropWindows[key]
    local function Add(control)
        local rect = Rectangle(control, { offsetX = control:GetLeft(), offsetY = control:GetTop() })
        if rightBackdropWindow and (control == _G[rightBackdropWindow] or control == ZO_PlayerInventory) then
            local background, texture = ZO_SharedRightPanelBackground, ZO_SharedRightPanelBackgroundLeft
            if background and not background:IsHidden() and texture and not texture:IsHidden() then
                -- Use the backdrop's left edge, not its vertically padded texture bounds.
                local left = math.min(rect.x, texture:GetLeft())
                rect.width = rect.width + rect.x - left
                rect.x = left
            end
        end
        if key == "Layout_SettingsScene" and control == LAMAddonSettingsWindow then
            rect.width = rect.width + SETTINGS_RIGHT_CLEARANCE
        end
        rect.control = control
        obstacles[#obstacles + 1] = rect
        return rect
    end
    Add(window)
    if relatedWindows[key] then
        for _, name in ipairs(relatedWindows[key]) do
            local control = _G[name]
            if control and control ~= window and not control:IsHidden() then
                Add(control)
            end
        end
    end
    -- Addon settings use inline controls, not the full-width scene footer.
    if key ~= "Layout_SettingsScene" and not IsInGamepadPreferredMode() then
        local strip = ZO_KeybindStripControl
        local backdrop, texture = ZO_KeybindStripMungeBackground, ZO_KeybindStripMungeBackgroundTexture
        local footer
        if strip and not strip:IsHidden() then footer = Add(strip) end
        if backdrop and not backdrop:IsHidden() and texture and not texture:IsHidden() then
            -- The texture extends above the keybind row and its background container.
            if not footer then footer = Add(backdrop) end
            local top = math.min(footer.y, texture:GetTop())
            footer.height = footer.height + footer.y - top
            footer.y = top
        end
        if footer then footer.isFooter = true end
    end
    if storagePanel and not storagePanel:IsHidden()
        and (key == "Layout_BankScene" or key == "Layout_HouseBankScene") then
        local saved = this.GetItemTransfersPanelPosition(key == "Layout_BankScene" and "bank" or "houseBank")
        local width, height = GuiRoot:GetWidth(), GuiRoot:GetHeight()
        for _, rect in ipairs(obstacles) do
            if rect.isFooter then height = math.min(height, rect.y - (saved and 0 or SNAP_GAP)) end
        end
        local bounds = obstacles[1]
        local panelWidth, panelHeight = storagePanel:GetWidth(), storagePanel:GetHeight()
        local snapshot = { key, width, height, panelWidth, panelHeight,
            saved and saved.offsetX or false, saved and saved.offsetY or false }
        for _, rect in ipairs(obstacles) do
            for _, value in ipairs({ rect.control, rect.x, rect.y, rect.width, rect.height }) do
                snapshot[#snapshot + 1] = value
            end
        end
        if not storageDragging and not SameGeometry(storageGeometry, snapshot) then
            local x = saved and saved.offsetX or bounds.x - panelWidth - SNAP_GAP
            local y = saved and saved.offsetY or math.max(0, math.min(bounds.y + bounds.height, height) - panelHeight)
            local preferred = { x = x, y = y, width = panelWidth, height = panelHeight }
            local clear = x >= 0 and y >= 0 and x + panelWidth <= width and y + panelHeight <= height
            for _, rect in ipairs(obstacles) do
                if Intersects(preferred, rect, saved and 0 or SNAP_GAP) then clear = false end
            end
            if not clear then
                local placed = layout.PlaceDisplaced({
                    { key = "ItemTransfers", width = panelWidth, height = panelHeight },
                }, bounds, obstacles, {}, width, height)
                x, y = placed.ItemTransfers.offsetX, placed.ItemTransfers.offsetY
            end
            storagePanel:ClearAnchors()
            storagePanel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
            storageGeometry = snapshot
        end
        Add(storagePanel)
    else
        storageGeometry = nil
    end
    return obstacles
end

-- Returns where a dropped panel should land. That is the same table when it can stay where it was dropped.
SnapDrop = function(key, position, movingControl)
    local context, window = ResolveContext()
    if context ~= activeKey then return position end
    -- First, as this can move Quick Transfers at a bank.
    local obstacles = window and CollectObstacles(context, window) or {}
    local others, keepFree = {}, {}
    local function AddPanel(control)
        others[#others + 1] = Rectangle(control, { offsetX = control:GetLeft(), offsetY = control:GetTop() })
    end
    for _, other in ipairs(order) do
        local control = panels[other]
        if other ~= key and not control:IsHidden() then AddPanel(control) end
    end
    if storagePanel and storagePanel ~= movingControl and not storagePanel:IsHidden() then AddPanel(storagePanel) end
    -- The library can't tell which rectangle is the panel being moved, and at a bank Quick Transfers is an obstacle itself.
    for _, obstacle in ipairs(obstacles) do
        if obstacle.control ~= movingControl then keepFree[#keepFree + 1] = obstacle end
    end
    local x, y = LibTimsUtilities.Geometry.SnapPanel(Rectangle(movingControl, position), {
        panels = others, keepFree = keepFree,
        screenWidth = GuiRoot:GetWidth(), screenHeight = GuiRoot:GetHeight(),
        distance = SNAP_DISTANCE, gap = SNAP_GAP,
    })
    if x == position.offsetX and y == position.offsetY then return position end
    return { offsetX = x, offsetY = y }
end

local function CaptureGeometry(obstacles)
    local snapshot = { GuiRoot:GetWidth(), GuiRoot:GetHeight() }
    for _, rect in ipairs(obstacles) do
        for _, value in ipairs({ rect.control, rect.x, rect.y, rect.width, rect.height }) do
            snapshot[#snapshot + 1] = value
        end
    end
    for _, key in ipairs(order) do
        if NormalVisible(key) then
            for _, value in ipairs({ key, panels[key]:GetWidth(), panels[key]:GetHeight() }) do
                snapshot[#snapshot + 1] = value
            end
        end
    end
    return snapshot
end

local function GeometryChanged(snapshot)
    return not SameGeometry(geometry, snapshot)
end

local function CorrectPositions(obstacles, onlyKey)
    local retained, displaced = {}, {}
    local width, height = GuiRoot:GetWidth(), GuiRoot:GetHeight()
    local footer
    for _, obstacle in ipairs(obstacles) do
        if obstacle.isFooter then footer = obstacle end
    end
    -- The keyboard keybind strip spans the bottom of GuiRoot, including between its labels.
    if footer then height = math.min(height, footer.y) end
    if onlyKey then
        for _, key in ipairs(order) do
            if key ~= onlyKey and NormalVisible(key) then
                retained[#retained + 1] = Rectangle(panels[key], positions[key])
            end
        end
    end
    for _, panelKey in ipairs(order) do
        if (onlyKey == nil or panelKey == onlyKey) and NormalVisible(panelKey) then
            local rect = Rectangle(panels[panelKey], positions[panelKey])
            local blocked = rect.x < 0 or rect.y < 0
                or rect.x + rect.width > width or rect.y + rect.height > height
            for _, obstacle in ipairs(obstacles) do
                if Intersects(rect, obstacle, 0) then blocked = true end
            end
            if not blocked then
                retained[#retained + 1] = rect
            else
                rect.key = panelKey
                displaced[#displaced + 1] = rect
            end
        end
    end
    if footer then
        local remaining = {}
        for _, rect in ipairs(displaced) do
            local y = height - rect.height - SNAP_GAP
            local candidate = { x = rect.x, y = y, width = rect.width, height = rect.height }
            local clear = Intersects(rect, footer, 0) and y >= 0
                and rect.x >= 0 and rect.x + rect.width <= width
            if clear then
                for _, obstacle in ipairs(obstacles) do
                    if Intersects(candidate, obstacle, SNAP_GAP) then clear = false; break end
                end
            end
            if clear then
                for _, panel in ipairs(retained) do
                    if Intersects(candidate, panel, SNAP_GAP) then clear = false; break end
                end
            end
            if clear then
                positions[rect.key] = { offsetX = rect.x, offsetY = y }
                retained[#retained + 1] = candidate
            else
                remaining[#remaining + 1] = rect
            end
        end
        displaced = remaining
    end
    if #displaced > 0 then
        local placed = layout.PlaceDisplaced(displaced, obstacles[1], obstacles, retained, width, height)
        for panelKey, position in pairs(placed) do positions[panelKey] = position end
    end
    for _, panelKey in ipairs(order) do layout.ApplyPanelPosition(panelKey) end
end

function layout.EnterContext(key, window)
    if storageDragging then
        storageDragging = false
        storageDragContext, storageDragProfile = nil, nil
        storagePanel:StopMoving()
    end
    storageGeometry = nil
    if drag then
        local canceled = drag
        drag = nil
        canceled.control:StopMoving()
    end
    activeKey, activeProfile = key, this.GetSettingsProfile()
    local ranked = { "Tracker", "Currency" }
    for _, resource in ipairs(this.GetProgressBarResources()) do ranked[#ranked + 1] = resource.key end
    order = {}
    for _, panelKey in ipairs(ranked) do
        if panels[panelKey] then order[#order + 1] = panelKey end
    end
    for _, panelKey in ipairs(order) do
        local saved
        if IsWindowLayout(key) then saved = this.GetPanelLayout(panelKey, key, GetCurrentCharacterId()) end
        positions[panelKey] = CopyPosition(saved or this.GetPanelLayout(panelKey, NORMAL))
    end
    geometry = nil
    if IsWindowLayout(key) then
        local obstacles = CollectObstacles(key, window)
        CorrectPositions(obstacles)
        geometry = CaptureGeometry(obstacles)
    else
        for _, panelKey in ipairs(order) do layout.ApplyPanelPosition(panelKey) end
    end
end

-- Puts the tracker between the item details and the comparison. Both count as open all the time, so that the tracker stays
-- put while the player browses. Returns false if it doesn't fit there.
local function PlaceTrackerInFreeMiddle()
    if drag and drag.key == "Tracker" then return true end
    local width, height = panels.Tracker:GetWidth(), panels.Tracker:GetHeight()
    local left = ZO_GAMEPAD_QUADRANT_2_RIGHT_OFFSET
    local right = GuiRoot:GetWidth() + ZO_GAMEPAD_QUADRANT_4_LEFT_OFFSET
    local bottom = GuiRoot:GetHeight() + ZO_GAMEPAD_QUADRANT_BOTTOM_OFFSET
    if width + 2 * SNAP_GAP > right - left or height > bottom then return false end
    positions.Tracker = {
        offsetX = math.floor((left + right - width) / 2),
        offsetY = Clamp(this.GetPanelLayout("Tracker", NORMAL).offsetY, height, bottom),
    }
    layout.ApplyPanelPosition("Tracker")
    return true
end

function layout.UpdateVisibility()
    if not ready then return end
    local inCutscene = ZO_CompassFrame and ZO_CompassFrame:IsHidden()
    local supported = IsWindowLayout(activeKey)
    local gamepad = IsInGamepadPreferredMode()
    local otherSettings = not this.state.isCurrencySettingsOpen and SCENE_MANAGER:IsShowing("gameMenuInGame")
    -- Keep observing input mode while the currency settings preview can appear.
    local needsTicker = this.state.isCurrencySettingsOpen == true
        or storagePanel ~= nil and not storagePanel:IsHidden()
    for _, key in ipairs(order) do
        local visible = NormalVisible(key)
        needsTicker = needsTicker or visible
        local exception = supported
        if gamepad then
            exception = key == "Tracker" and this.IsEditorWindowOpen()
            if key == "Tracker" and activeKey == GAMEPAD_PLACE then
                exception = PlaceTrackerInFreeMiddle()
                visible = visible and exception
            end
            if key == "Currency" and this.state.isCurrencySettingsOpen
                and this.GetPanelSettings("Currency").showCurrencyPanel ~= false then
                visible, exception = true, true
            end
        end
        panels[key]:SetHidden(this.accountWide.hideAllPanels
            or not (visible and not otherSettings and (not inCutscene or exception)))
    end
    this.SetVisibilityTickerNeeded(needsTicker)
    if this.SettingsVersion >= 17 then this.TrackingSnapshot.UpdateConsumers()
    else this.StartTrackerMarkerPolling() end
end

function layout.UpdateContext()
    if not ready then return end
    local key, window = ResolveContext()
    if key ~= activeKey or this.GetSettingsProfile() ~= activeProfile then
        layout.EnterContext(key, window)
    elseif IsWindowLayout(key) and not drag and not storageDragging then
        local obstacles = CollectObstacles(key, window)
        local snapshot = CaptureGeometry(obstacles)
        if GeometryChanged(snapshot) then
            CorrectPositions(obstacles)
            geometry = snapshot
        end
    end
    layout.UpdateVisibility()
end

function layout.CompleteInitialization()
    ready = true
    local key, window = ResolveContext()
    layout.EnterContext(key, window)
    layout.UpdateVisibility()
end

function layout.OnProfileChanged()
    if not ready then return end
    local key, window = ResolveContext()
    layout.EnterContext(key, window)
    layout.UpdateVisibility()
end

function layout.OnMoveStart(key)
    drag = { key = key, control = panels[key], profile = this.GetSettingsProfile(), layout = activeKey }
end

function layout.OnMoveStop(key)
    -- StopMoving during a context change cancels a user drag before restoring.
    if not drag then return end
    assert(drag.key == key and drag.profile == this.GetSettingsProfile() and drag.layout == activeKey,
        "Panel drag context changed")
    if activeKey == GAMEPAD_PLACE and key == "Tracker" then
        drag = nil
        PlaceTrackerInFreeMiddle()
        return
    end
    local control = panels[key]
    local dropped = { offsetX = control:GetLeft(), offsetY = control:GetTop() }
    local position = not IsShiftKeyDown() and SnapDrop(key, dropped, control) or dropped
    this.SavePanelLayout(key, activeKey == GAMEPAD_PLACE and NORMAL or activeKey, GetCurrentCharacterId(),
        position.offsetX, position.offsetY)
    positions[key] = position
    drag = nil
    if position ~= dropped then layout.ApplyPanelPosition(key) end
end

function layout.ResetPanelPosition(key)
    this.ResetPanelLayouts(key)
    positions[key] = CopyPosition(this.GetPanelLayout(key, NORMAL))
    local context, window = ResolveContext()
    if IsWindowLayout(context) then
        CorrectPositions(CollectObstacles(context, window), key)
    end
    layout.ApplyPanelPosition(key)
end
