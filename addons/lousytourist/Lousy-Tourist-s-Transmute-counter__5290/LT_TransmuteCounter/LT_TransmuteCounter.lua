LT_TransmuteCounter = {}
local LT_TransmuteCounter = LT_TransmuteCounter

LT_TransmuteCounter.name = "LT_TransmuteCounter"

-- Localized globals & constants
local EVENT_MANAGER = EVENT_MANAGER
local SCENE_MANAGER = SCENE_MANAGER
local WINDOW_MANAGER = WINDOW_MANAGER
local GetCurrencyAmount = GetCurrencyAmount
local GetCurrencyName = GetCurrencyName
local GetMaxPossibleCurrency = GetMaxPossibleCurrency
local PlaySound = PlaySound
local ZO_PostHook = ZO_PostHook
local string_format = string.format
local GuiRoot = GuiRoot
local SOUNDS = SOUNDS
local SMITHING = SMITHING
local ENCHANTING = ENCHANTING
local ZO_SimpleSceneFragment = ZO_SimpleSceneFragment

local CT_LABEL = CT_LABEL
local CT_TOPLEVELCONTROL = CT_TOPLEVELCONTROL
local CURT_CHAOTIC_CREATIA = CURT_CHAOTIC_CREATIA
local CURRENCY_LOCATION_ACCOUNT = CURRENCY_LOCATION_ACCOUNT
local ENCHANTING_MODE_EXTRACTION = ENCHANTING_MODE_EXTRACTION
local EVENT_ADD_ON_LOADED = EVENT_ADD_ON_LOADED
local EVENT_CURRENCY_UPDATE = EVENT_CURRENCY_UPDATE
local SCENE_FRAGMENT_HIDDEN = SCENE_FRAGMENT_HIDDEN
local SCENE_FRAGMENT_SHOWN = SCENE_FRAGMENT_SHOWN
local SMITHING_MODE_DECONSTRUCTION = SMITHING_MODE_DECONSTRUCTION
local TEXT_ALIGN_CENTER = TEXT_ALIGN_CENTER
local TOPRIGHT = TOPRIGHT

local counterControl
local counterLabel
local currencyName
local alertedCap = false

local function CreateControls()
    local tlc = WINDOW_MANAGER:CreateControl("LT_TransmuteCounter_TLC", GuiRoot, CT_TOPLEVELCONTROL)
    tlc:SetDimensions(260, 36)
    tlc:SetClampedToScreen(true)
    tlc:SetHidden(true)

    local label = WINDOW_MANAGER:CreateControl("LT_TransmuteCounter_TLCLabel", tlc, CT_LABEL)
    label:SetAnchorFill()
    label:SetFont("ZoFontWinH3")
    label:SetColor(0.77, 0.76, 0.62, 1)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)

    return tlc, label
end

local function UpdateCounter()
    if not counterLabel then return end

    local current = GetCurrencyAmount(CURT_CHAOTIC_CREATIA, CURRENCY_LOCATION_ACCOUNT)
    local cap = GetMaxPossibleCurrency(CURT_CHAOTIC_CREATIA, CURRENCY_LOCATION_ACCOUNT)
    counterLabel:SetText(string_format("%s: %d / %d", currencyName, current, cap))

    if current >= cap then
        counterLabel:SetColor(1, 0.25, 0.25, 1)
        if not alertedCap then
            PlaySound(SOUNDS.GENERAL_ALERT_ERROR)
            alertedCap = true
        end
    elseif current >= (cap - 100) then
        counterLabel:SetColor(1, 0.65, 0.1, 1)
        alertedCap = false
    else
        counterLabel:SetColor(0.77, 0.76, 0.62, 1)
        alertedCap = false
    end
end

local function OnCurrencyUpdate(_, currencyType)
    if currencyType == CURT_CHAOTIC_CREATIA then
        UpdateCounter()
    end
end

local function UpdateStationVisibility(sceneName)
    if sceneName == "smithing" then
        local isDecon = (SMITHING.mode == SMITHING_MODE_DECONSTRUCTION)
        counterControl:SetHidden(not isDecon)
        if isDecon then
            UpdateCounter()
        end
    elseif sceneName == "enchanting" then
        local isExtract = (ENCHANTING.enchantingMode == ENCHANTING_MODE_EXTRACTION)
        counterControl:SetHidden(not isExtract)
        if isExtract then
            UpdateCounter()
        end
    else
        counterControl:SetHidden(false)
        UpdateCounter()
    end
end

local function AddAnchoredFragment(sceneName, anchorControl, point, relativePoint, offsetX, offsetY)
    local scene = SCENE_MANAGER:GetScene(sceneName)
    if not scene then return end

    local fragment = ZO_SimpleSceneFragment:New(counterControl)
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWN then
            counterControl:ClearAnchors()
            counterControl:SetAnchor(point, anchorControl, relativePoint, offsetX, offsetY)
            UpdateStationVisibility(sceneName)
            EVENT_MANAGER:RegisterForEvent(LT_TransmuteCounter.name, EVENT_CURRENCY_UPDATE, OnCurrencyUpdate)
        elseif newState == SCENE_FRAGMENT_HIDDEN then
            EVENT_MANAGER:UnregisterForEvent(LT_TransmuteCounter.name, EVENT_CURRENCY_UPDATE)
        end
    end)

    scene:AddFragment(fragment)
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= LT_TransmuteCounter.name then return end
    EVENT_MANAGER:UnregisterForEvent(LT_TransmuteCounter.name, EVENT_ADD_ON_LOADED)

    counterControl, counterLabel = CreateControls()
    currencyName = GetCurrencyName(CURT_CHAOTIC_CREATIA, true, false)

    AddAnchoredFragment("retrait_keyboard_root", ZO_RetraitStation_KeyboardTopLevelRetraitPanelInventory, TOPRIGHT, TOPRIGHT, -200, 15)
    AddAnchoredFragment("smithing", ZO_SmithingTopLevelDeconstructionPanelInventory, TOPRIGHT, TOPRIGHT, -200, 15)
    AddAnchoredFragment("enchanting", ZO_EnchantingTopLevelInventory, TOPRIGHT, TOPRIGHT, -200, 15)

    ZO_PostHook(SMITHING, "SetMode", function()
        if SCENE_MANAGER:IsShowing("smithing") then
            UpdateStationVisibility("smithing")
        end
    end)

    ZO_PostHook(ENCHANTING, "SetEnchantingMode", function()
        if SCENE_MANAGER:IsShowing("enchanting") then
            UpdateStationVisibility("enchanting")
        end
    end)
end

EVENT_MANAGER:RegisterForEvent(LT_TransmuteCounter.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)