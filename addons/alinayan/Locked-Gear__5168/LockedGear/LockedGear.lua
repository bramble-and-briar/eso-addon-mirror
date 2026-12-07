-- Locked Gear v1.4.1
-- by alinayan
-- A visual filter ONLY: never unlocks, moves, equips, sells, or destroys items.
-- Keyboard backpack only. Bank/craft/trader lists are not filtered.

local ADDON_NAME = "LockedGear"
local FILTER_TAG = ADDON_NAME .. "_UnlockedBackpackOnly"
local FILTER_TYPE = LF_INVENTORY

-- Align the button's CENTER X with the name-column sort chevrons below.
-- On the user's latest screenshot the previous icon center was about 9 screen
-- pixels right and 8 pixels above the intended crosshair of the Advanced
-- Filters row and the name-sort arrow axis. Adjust offset from search box.
-- These are UI-space offsets; exact alignment depends on UI scaling.
local BUTTON_CENTER_X = 8
local BUTTON_CENTER_Y = 75
local BUTTON_WIDTH = 38
local BUTTON_HEIGHT = 38
local ICON_WIDTH = 34
local ICON_HEIGHT = 34

local libFilters
local saved
local button
local icon
local isInventoryVisible = false

local function CanShowItem(slotData)
    if type(slotData) ~= "table" then return true end
    local bagId, slotIndex = slotData.bagId, slotData.slotIndex
    if (bagId == nil or slotIndex == nil) and ZO_Inventory_GetBagAndIndex then
        bagId, slotIndex = ZO_Inventory_GetBagAndIndex(slotData)
    end
    if bagId ~= BAG_BACKPACK or slotIndex == nil then return true end
    return not IsItemPlayerLocked(bagId, slotIndex)
end

local function SyncFilter()
    if not saved then return end
    local shouldHide = isInventoryVisible and (not saved.showLocked)
    local isRegistered = libFilters:IsFilterRegistered(FILTER_TAG, FILTER_TYPE)

    if shouldHide and not isRegistered then
        libFilters:RegisterFilter(FILTER_TAG, FILTER_TYPE, CanShowItem)
    elseif (not shouldHide) and isRegistered then
        libFilters:UnregisterFilter(FILTER_TAG, FILTER_TYPE)
    else
        return
    end
    libFilters:RequestUpdate(FILTER_TYPE)
end

local function TooltipText()
    if saved.showLocked then
        return "Заблокированные предметы: показаны\nНажмите, чтобы скрыть их из списка."
    end
    return "Заблокированные предметы: скрыты\nНажмите, чтобы снова показать их."
end

local function UpdateIcon()
    if not icon then return end
    if saved.showLocked then
        icon:SetTexture("LockedGear/textures/lock_plus.dds")
    else
        icon:SetTexture("LockedGear/textures/lock_minus.dds")
    end
end

local function Toggle()
    saved.showLocked = not saved.showLocked
    UpdateIcon()
    SyncFilter()
end

local function OnInventoryShown(_, _, _, inGamepadMode)
    -- LibFilters supports both input modes; this button is only for keyboard UI.
    if inGamepadMode then
        isInventoryVisible = false
        button:SetHidden(true)
        SyncFilter()
        return
    end
    isInventoryVisible = true
    button:SetHidden(false)
    UpdateIcon()
    SyncFilter()
end

local function OnInventoryHidden()
    isInventoryVisible = false
    button:SetHidden(true)
    SyncFilter()
end

local function CreateButton()
    local wm = WINDOW_MANAGER
    button = wm:CreateControl("LockedGearButton", ZO_PlayerInventory, CT_BUTTON)
    button:SetDimensions(BUTTON_WIDTH, BUTTON_HEIGHT)
    -- Using CENTER as the anchor point keeps the icon aligned when resized.
    local searchBox = ZO_PlayerInventorySearchBox
    if searchBox then
        button:SetAnchor(CENTER, searchBox, BOTTOMLEFT, BUTTON_CENTER_X, BUTTON_CENTER_Y)
    else
        -- Fallback for inventory layouts that remove the search box.
        button:SetAnchor(TOPLEFT, ZO_PlayerInventory, TOPLEFT, 115, 145)
    end
    button:SetHidden(true)
    button:SetMouseEnabled(true)
    button:SetHandler("OnClicked", Toggle)
    button:SetHandler("OnMouseEnter", function(self)
        InitializeTooltip(InformationTooltip, self, BOTTOM, 0, 3)
        SetTooltipText(InformationTooltip, TooltipText())
    end)
    button:SetHandler("OnMouseExit", function()
        ClearTooltip(InformationTooltip)
    end)

    icon = wm:CreateControl("LockedGearButtonIcon", button, CT_TEXTURE)
    icon:SetDimensions(ICON_WIDTH, ICON_HEIGHT)
    icon:SetAnchor(CENTER, button, CENTER, 0, 0)
    UpdateIcon()
end

local function Initialize()
    libFilters = LibFilters3
    libFilters:InitializeLibFilters()

    saved = ZO_SavedVars:NewAccountWide(
        "LockedGearToggleSaved", 1, nil,
        { showLocked = true }, GetWorldName()
    )

    CreateButton()

    local shownCb = libFilters:RegisterCallbackName(ADDON_NAME, FILTER_TYPE, true, false)
    local hiddenCb = libFilters:RegisterCallbackName(ADDON_NAME, FILTER_TYPE, false, false)
    CALLBACK_MANAGER:RegisterCallback(shownCb, OnInventoryShown)
    CALLBACK_MANAGER:RegisterCallback(hiddenCb, OnInventoryHidden)

    -- Console fallback in case the button overlaps an element in a custom UI.
    SLASH_COMMANDS["/lgt"] = Toggle
end

local function OnAddonLoaded(_, name)
    if name ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    Initialize()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
