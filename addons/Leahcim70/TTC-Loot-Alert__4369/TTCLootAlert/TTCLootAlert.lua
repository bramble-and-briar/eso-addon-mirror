local TTCLootAlert = {}
TTCLootAlert.name = "TTCLootAlert"
TTCLootAlert.author = "@Leahcim70"
TTCLootAlert.version = "1.0.15" -- keep in sync with TTCLootAlert.txt

local DEFAULT_THRESHOLD_GOLD = 1000
local DEFAULT_DEBUG_ENABLED = false
local MAX_THRESHOLD_GOLD = 999999999
local THRESHOLD_GOLD = DEFAULT_THRESHOLD_GOLD
local DEBUG_ENABLED = DEFAULT_DEBUG_ENABLED
local INVENTORY_VALUE_ICON_TEXTURE = "EsoUI/Art/Currency/currency_gold.dds"
local INVENTORY_VALUE_ICON_SIZE = 18
local GAMEPAD_VALUE_ICON_SIZE = 28
local DEBUG_PREFIX = "|cFFD700[LootAlert-DBG]|r "

-- Keyboard inventory lists that show the value icon (refreshed when the threshold changes).
local KEYBOARD_INVENTORY_LIST_NAMES = {
    "ZO_PlayerInventoryList",
    "ZO_PlayerBankBackpack",
    "ZO_HouseBankBackpack",
    "ZO_GuildBankBackpack",
    "ZO_CraftBagList",
}

local inventoryValueIconHooksRegistered = false
local inventoryDebugSeen = {}
local settingsPanelRegistered = false
local missingLibPriceWarned = false

local function Trim(text)
    return (tostring(text or ""):match("^%s*(.-)%s*$"))
end

local function FormatGold(n)
    return ZO_CommaDelimitNumber(zo_floor(tonumber(n) or 0))
end

local function Chat(msg)
    if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
        CHAT_ROUTER:AddSystemMessage(msg)
    end
end

local function Debug(msg)
    if not DEBUG_ENABLED then return end
    Chat(DEBUG_PREFIX .. tostring(msg))
end

local function DebugOnce(key, msg)
    if not DEBUG_ENABLED then return end
    if inventoryDebugSeen[key] then return end
    inventoryDebugSeen[key] = true
    Debug(msg)
end

local function GetLibPriceGold(itemLink)
    if not itemLink or itemLink == "" then return nil end
    if not LibPrice or not LibPrice.ItemLinkToPriceGold then
        if not missingLibPriceWarned then
            missingLibPriceWarned = true
            Debug("LibPrice missing or ItemLinkToPriceGold not available.")
        end
        return nil
    end

    -- LibPrice asks third-party price addons; never let their errors break loot or inventory.
    local ok, gold = pcall(LibPrice.ItemLinkToPriceGold, itemLink)
    if not ok then
        Debug("LibPrice error: " .. tostring(gold))
        return nil
    end
    return tonumber(gold)
end

local function IsItemLinkBoundOrBindOnPickup(itemLink)
    if IsItemLinkBound(itemLink) then
        return true
    end
    local bindType = GetItemLinkBindType(itemLink)
    return bindType == BIND_TYPE_ON_PICKUP or bindType == BIND_TYPE_ON_PICKUP_BACKPACK
end

local function RefreshInventoryValueIcons()
    for _, listName in ipairs(KEYBOARD_INVENTORY_LIST_NAMES) do
        local list = _G[listName]
        if list and not list:IsHidden() then
            ZO_ScrollList_RefreshVisible(list)
        end
    end
end

local function SetThresholdGold(value)
    local threshold = tonumber(value)
    -- reject non-numbers and NaN
    if not threshold or threshold ~= threshold then
        return false
    end

    threshold = zo_clamp(zo_floor(threshold), 0, MAX_THRESHOLD_GOLD)

    THRESHOLD_GOLD = threshold
    if TTCLootAlert.savedVars then
        TTCLootAlert.savedVars.threshold = threshold
    end
    RefreshInventoryValueIcons()
    return true
end

local function SetDebugEnabled(enabled)
    DEBUG_ENABLED = enabled
    if TTCLootAlert.savedVars then
        TTCLootAlert.savedVars.debug = enabled
    end
    inventoryDebugSeen = {}
end

-- EVENT_LOOT_RECEIVED (eventCode, receivedBy, itemName, quantity, soundCategory, lootType, self,
--                      isPickpocketLoot, questItemIcon, itemId, isStolen)
local function OnLootReceived(eventCode, receivedBy, itemLink, quantity, soundCategory, lootType, lootedBySelf, isPickpocketLoot, questItemIcon, itemId, isStolen)
    if not lootedBySelf then return end
    if lootType ~= LOOT_TYPE_ITEM then return end
    if not itemLink or itemLink == "" then return end
    Debug(string.format("EVENT_LOOT_RECEIVED: item=%s qty=%s stolen=%s", tostring(itemLink), tostring(quantity), tostring(isStolen)))

    if IsItemLinkBoundOrBindOnPickup(itemLink) then
        Debug("Skipped: item is bound / binds on pickup.")
        return
    end

    local suggested = GetLibPriceGold(itemLink)
    if not suggested then
        Debug("No LibPrice value for item.")
        return
    end
    if suggested <= 0 or suggested < THRESHOLD_GOLD then
        Debug(string.format("Below threshold: %s < %s", tostring(suggested), tostring(THRESHOLD_GOLD)))
        return
    end

    quantity = tonumber(quantity) or 1
    local total = suggested * quantity

    Chat(string.format(GetString(TTCLootAlert_LOOT_MESSAGE), itemLink, FormatGold(suggested), quantity, FormatGold(total)))
end

local function ShouldShowInventoryValueIcon(bagId, slotIndex)
    if type(bagId) ~= "number" or type(slotIndex) ~= "number" then
        return false, "missing_bag_or_slot", 0
    end
    if slotIndex < 0 then
        return false, "invalid_slot_index", 0
    end
    if IsItemBound(bagId, slotIndex) then
        return false, "bound_item", 0
    end

    local itemLink = GetItemLink(bagId, slotIndex)
    local price = GetLibPriceGold(itemLink) or 0
    if price <= 0 then
        return false, "libprice_missing_or_zero", price
    end
    if price < THRESHOLD_GOLD then
        return false, "below_alert_threshold", price
    end

    return true, "show", price
end

local function DebugDecision(source, bagId, slotIndex, shouldShow, reason, price)
    if not DEBUG_ENABLED then return end
    local itemLink = type(bagId) == "number" and type(slotIndex) == "number" and GetItemLink(bagId, slotIndex) or "?"
    DebugOnce(
        string.format("%s|%s|%s|%s", source, tostring(bagId), tostring(slotIndex), tostring(reason)),
        string.format(
            "%s: item=%s bag=%s slot=%s libPrice=%s threshold=%s -> %s (%s)",
            source,
            tostring(itemLink),
            tostring(bagId),
            tostring(slotIndex),
            tostring(price),
            tostring(THRESHOLD_GOLD),
            tostring(shouldShow),
            tostring(reason)
        )
    )
end

----------------------------------------------------------------------------------------------------
-- Keyboard / mouse inventory
----------------------------------------------------------------------------------------------------

local function EnsureInventoryValueIcon(rowControl)
    if rowControl.ttcLootAlertValueIcon then return rowControl.ttcLootAlertValueIcon end

    local valueIcon = WINDOW_MANAGER:CreateControl(nil, rowControl, CT_TEXTURE)
    valueIcon:SetTexture(INVENTORY_VALUE_ICON_TEXTURE)
    valueIcon:SetDimensions(INVENTORY_VALUE_ICON_SIZE, INVENTORY_VALUE_ICON_SIZE)
    valueIcon:SetDrawLayer(DL_CONTROLS)
    valueIcon:SetDrawTier(DT_HIGH)
    valueIcon:SetMouseEnabled(false)
    valueIcon:SetHidden(true)

    rowControl.ttcLootAlertValueIcon = valueIcon
    return valueIcon
end

-- ZO_PlayerInventorySlot_SetupSlot(slotControl, stackCount, iconFile, meetsUsageRequirement, locked)
-- slotControl is normally the inventory row itself (it carries dataEntry.data with bagId/slotIndex
-- and has a "Name" label); fall back to its parent in case a caller passes the row's button.
local function GetInventoryRow(slotControl)
    local candidate = slotControl
    for _ = 1, 2 do
        if not candidate then return nil end
        local slotData = candidate.dataEntry and candidate.dataEntry.data
        local nameControl = candidate:GetNamedChild("Name")
        if slotData and nameControl then
            return candidate, slotData, nameControl
        end
        candidate = candidate:GetParent()
    end
    return nil
end

local function UpdateKeyboardInventoryValueIcon(slotControl)
    if not slotControl then return end
    local rowControl, slotData, nameControl = GetInventoryRow(slotControl)
    if not rowControl then
        -- not an inventory list row (e.g. trade or mail attachment slot)
        if slotControl.ttcLootAlertValueIcon then
            slotControl.ttcLootAlertValueIcon:SetHidden(true)
        end
        DebugOnce("norow|" .. tostring(slotControl:GetName()), "Keyboard: no inventory row for " .. tostring(slotControl:GetName()))
        return
    end

    local bagId, slotIndex = slotData.bagId, slotData.slotIndex
    local shouldShow, reason, price = ShouldShowInventoryValueIcon(bagId, slotIndex)
    DebugDecision("Keyboard", bagId, slotIndex, shouldShow, reason, price)

    if not shouldShow then
        if rowControl.ttcLootAlertValueIcon then
            rowControl.ttcLootAlertValueIcon:SetHidden(true)
        end
        return
    end

    local valueIcon = EnsureInventoryValueIcon(rowControl)
    valueIcon:ClearAnchors()
    valueIcon:SetAnchor(LEFT, nameControl, RIGHT, 6, 0)
    valueIcon:SetHidden(false)
end

----------------------------------------------------------------------------------------------------
-- Gamepad / controller inventory
----------------------------------------------------------------------------------------------------

-- ZO_SharedGamepadEntry_OnSetup(control, data, selected, reselectingDuringRebuild, enabled, active)
-- Entry controls are pooled and shared with non-item lists, so the coin (an own texture pinned to the
-- top-left corner of the item icon) is hidden first and only shown for valuable inventory items.
local function UpdateGamepadInventoryValueIcon(control, data)
    if not control then return end
    DebugOnce("gamepad_hook", "Gamepad: entry setup hook is running.")

    local valueIcon = control.ttcLootAlertValueIcon
    if valueIcon then
        valueIcon:SetHidden(true)
    end
    if type(data) ~= "table" then return end

    local bagId, slotIndex = data.bagId, data.slotIndex
    if type(bagId) ~= "number" or type(slotIndex) ~= "number" then return end

    local shouldShow, reason, price = ShouldShowInventoryValueIcon(bagId, slotIndex)
    DebugDecision("Gamepad", bagId, slotIndex, shouldShow, reason, price)
    if not shouldShow then return end

    local anchorControl = control.icon or control.label
    if not anchorControl then
        DebugOnce("gamepad_noanchor", "Gamepad: entry has no icon/label to anchor to: " .. tostring(control:GetName()))
        return
    end

    if not valueIcon then
        valueIcon = WINDOW_MANAGER:CreateControl(nil, control, CT_TEXTURE)
        valueIcon:SetTexture(INVENTORY_VALUE_ICON_TEXTURE)
        valueIcon:SetDimensions(GAMEPAD_VALUE_ICON_SIZE, GAMEPAD_VALUE_ICON_SIZE)
        valueIcon:SetDrawLayer(DL_OVERLAY)
        valueIcon:SetDrawTier(DT_HIGH)
        valueIcon:SetMouseEnabled(false)
        control.ttcLootAlertValueIcon = valueIcon
    end

    valueIcon:ClearAnchors()
    valueIcon:SetAnchor(CENTER, anchorControl, TOPLEFT, 2, 2)
    valueIcon:SetHidden(false)
end

local function RegisterInventoryValueIconHooks()
    if inventoryValueIconHooksRegistered then return end
    inventoryValueIconHooksRegistered = true

    SecurePostHook("ZO_PlayerInventorySlot_SetupSlot", function(slotControl)
        UpdateKeyboardInventoryValueIcon(slotControl)
    end)
    SecurePostHook("ZO_SharedGamepadEntry_OnSetup", function(control, data)
        UpdateGamepadInventoryValueIcon(control, data)
    end)
end

----------------------------------------------------------------------------------------------------
-- Slash commands
----------------------------------------------------------------------------------------------------

local function RegisterSlashCommands()
    SLASH_COMMANDS["/ttcalert"] = function(text)
        local trimmed = Trim(text)
        if trimmed == "" then
            Chat(string.format(GetString(TTCLootAlert_THRESHOLD_CURRENT), FormatGold(THRESHOLD_GOLD)))
            return
        end

        if not SetThresholdGold(trimmed) then
            Chat(GetString(TTCLootAlert_INVALID_VALUE))
            return
        end
        Chat(string.format(GetString(TTCLootAlert_THRESHOLD_SET), FormatGold(THRESHOLD_GOLD)))
    end

    SLASH_COMMANDS["/ttcalertdebug"] = function(text)
        local trimmed = Trim(text):lower()
        if trimmed == "" then
            Chat(DEBUG_PREFIX .. "Debug " .. (DEBUG_ENABLED and "enabled." or "disabled."))
        elseif trimmed == "on" or trimmed == "1" or trimmed == "true" then
            SetDebugEnabled(true)
            Chat(DEBUG_PREFIX .. "Debug enabled.")
        elseif trimmed == "off" or trimmed == "0" or trimmed == "false" then
            SetDebugEnabled(false)
            Chat(DEBUG_PREFIX .. "Debug disabled.")
        else
            Chat(DEBUG_PREFIX .. "Usage: /ttcalertdebug [on|off]")
        end
    end
end

----------------------------------------------------------------------------------------------------
-- Settings (LibAddonMenu-2.0 for keyboard, LibHarvensAddonSettings for gamepad; both optional)
----------------------------------------------------------------------------------------------------

local function GetThresholdText()
    return tostring(THRESHOLD_GOLD)
end

local function SetThresholdFromSettings(value)
    if not SetThresholdGold(Trim(value)) then
        Chat(GetString(TTCLootAlert_INVALID_VALUE))
    end
end

local function RegisterLibAddonMenuPanel()
    local LAM = LibAddonMenu2
    if not LAM then return false end

    local panelName = TTCLootAlert.name .. "_SettingsPanel"
    LAM:RegisterAddonPanel(panelName, {
        type = "panel",
        name = GetString(TTCLootAlert_SETTINGS_PANEL_NAME),
        displayName = GetString(TTCLootAlert_SETTINGS_PANEL_NAME),
        author = TTCLootAlert.author,
        version = TTCLootAlert.version,
        slashCommand = "/ttcalertsettings",
        registerForRefresh = true,
        registerForDefaults = true,
    })
    LAM:RegisterOptionControls(panelName, {
        {
            type = "description",
            text = GetString(TTCLootAlert_SETTINGS_PANEL_DESC),
            width = "full",
        },
        {
            type = "editbox",
            name = GetString(TTCLootAlert_SETTINGS_THRESHOLD_NAME),
            tooltip = GetString(TTCLootAlert_SETTINGS_THRESHOLD_TOOLTIP),
            isMultiline = false,
            textType = TEXT_TYPE_NUMERIC_UNSIGNED_INT,
            maxChars = 9,
            width = "half",
            default = tostring(DEFAULT_THRESHOLD_GOLD),
            getFunc = GetThresholdText,
            setFunc = SetThresholdFromSettings,
        },
    })
    return true
end

local function RegisterLibHarvensAddonSettingsPanel()
    local LHAS = LibHarvensAddonSettings
    if not LHAS then return false end

    local panel = LHAS:AddAddon(GetString(TTCLootAlert_SETTINGS_PANEL_NAME), {
        allowDefaults = true,
        allowRefresh = true,
    })
    if not panel then return false end

    panel:AddSetting({
        type = LHAS.ST_LABEL,
        label = GetString(TTCLootAlert_SETTINGS_PANEL_DESC),
    })
    panel:AddSetting({
        type = LHAS.ST_EDIT,
        label = GetString(TTCLootAlert_SETTINGS_THRESHOLD_NAME),
        tooltip = GetString(TTCLootAlert_SETTINGS_THRESHOLD_TOOLTIP),
        textType = TEXT_TYPE_NUMERIC_UNSIGNED_INT,
        maxChars = 9,
        default = tostring(DEFAULT_THRESHOLD_GOLD),
        getFunction = GetThresholdText,
        setFunction = SetThresholdFromSettings,
    })
    return true
end

local function RegisterSettingsPanels()
    if settingsPanelRegistered then return end
    settingsPanelRegistered = true

    local hasKeyboardPanel = RegisterLibAddonMenuPanel()
    local hasGamepadPanel = RegisterLibHarvensAddonSettingsPanel()
    Debug(string.format("Settings panels: LibAddonMenu=%s LibHarvensAddonSettings=%s", tostring(hasKeyboardPanel), tostring(hasGamepadPanel)))
end

----------------------------------------------------------------------------------------------------
-- Init
----------------------------------------------------------------------------------------------------

local function OnAddOnLoaded(event, addonName)
    if addonName ~= TTCLootAlert.name then return end
    EVENT_MANAGER:UnregisterForEvent(TTCLootAlert.name, EVENT_ADD_ON_LOADED)

    TTCLootAlert.savedVars = ZO_SavedVars:NewAccountWide("TTCLootAlertSavedVariables", 1, nil, {
        threshold = DEFAULT_THRESHOLD_GOLD,
        debug = DEFAULT_DEBUG_ENABLED,
    })
    THRESHOLD_GOLD = tonumber(TTCLootAlert.savedVars.threshold) or DEFAULT_THRESHOLD_GOLD
    DEBUG_ENABLED = TTCLootAlert.savedVars.debug == true

    RegisterSlashCommands()
    RegisterSettingsPanels()
    RegisterInventoryValueIconHooks()
    EVENT_MANAGER:RegisterForEvent(TTCLootAlert.name, EVENT_LOOT_RECEIVED, OnLootReceived)

    Debug(string.format("Loaded %s. Threshold=%s LibPrice=%s", TTCLootAlert.version, tostring(THRESHOLD_GOLD), tostring(LibPrice ~= nil)))
end

EVENT_MANAGER:RegisterForEvent(TTCLootAlert.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
