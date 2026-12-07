NQOL = NQOL or {}
NQOL.Features = NQOL.Features or {}

local ReadyAlerts = {}
NQOL.Features.ReadyAlerts = ReadyAlerts

local NAMESPACE = "NQOL_ReadyAlerts"
local QUICKSLOT_WHEEL = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
local ULTIMATE_SLOT = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1
local ULTIMATE_POWER = COMBAT_MECHANIC_FLAGS_ULTIMATE
local ULTIMATE_RETRY_MS = 100
local ultimateBars = { ultimateFront = HOTBAR_CATEGORY_PRIMARY, ultimateBack = HOTBAR_CATEGORY_BACKUP }
local ultimateKeys = { [HOTBAR_CATEGORY_PRIMARY] = "ultimateFront", [HOTBAR_CATEGORY_BACKUP] = "ultimateBack" }
local listenerNamespaces = {
    potion = NAMESPACE,
    ultimateFront = NAMESPACE .. "_UltimateFront",
    ultimateBack = NAMESPACE .. "_UltimateBack",
}

ReadyAlerts.AppearanceLimits = {
    horizontalPosition = { 0, 100 },
    verticalPosition = { 0, 100 },
    fontSize = { 16, 100, step = 1 },
    borderSize = { 0, 6, step = 1 },
    duration = { 1, 15, step = 1 },
}

local function DefaultAppearance(horizontalPosition, verticalPosition, backgroundColor, borderColor)
    return {
        horizontalPosition = horizontalPosition,
        verticalPosition = verticalPosition,
        font = NQOL.Util.GetDefaultFont(),
        fontSize = 50,
        color = { r = 1, g = 1, b = 1, a = 1 },
        backgroundColor = backgroundColor,
        borderSize = 6,
        borderColor = borderColor,
        duration = 15,
        pulsate = true,
    }
end

local function DefaultUltimateSettings(verticalPosition, backgroundColor, borderColor)
    local appearance = DefaultAppearance(79, verticalPosition, backgroundColor, borderColor)
    appearance.showUltimateName = true
    return {
        enabled = false, alertType = "screen", alertSound = "ultimateReady", repeatSoundAlert = false,
        combatOnly = true, appearance = appearance,
    }
end

local defaults = {
    readyAlerts = {
        potion = {
            enabled = false, alertType = "screen", alertSound = "justiceBonus", repeatSoundAlert = false,
            combatOnly = true,
            appearance = DefaultAppearance(75, 6,
                { r = 0x07 / 255, g = 0x2E / 255, b = 0x0B / 255, a = 0.75 },
                { r = 0x0B / 255, g = 0x9E / 255, b = 0x06 / 255, a = 1 }),
        },
        ultimateFront = DefaultUltimateSettings(17,
            { r = 1, g = 0, b = 0x11 / 255, a = 0.75 },
            { r = 1, g = 0x45 / 255, b = 0x59 / 255, a = 1 }),
        ultimateBack = DefaultUltimateSettings(27,
            { r = 0x08 / 255, g = 0, b = 1, a = 0.75 },
            { r = 0, g = 0x24 / 255, b = 1, a = 1 }),
    },
}
defaults.readyAlerts.potion.appearance.color = { r = 0x91 / 255, g = 1, b = 0, a = 1 }

local savedVariables
local initialized = false
local playerActive = false
local listening = { shared = false, potion = false, ultimateFront = false, ultimateBack = false }
local nextCheckAt = {}
local potionCooldownEnd
local ultimate = { ultimateFront = {}, ultimateBack = {} }

local function GetSettings(key)
    return NQOL.Settings.GetSection(savedVariables, defaults, "readyAlerts")[key]
end

function ReadyAlerts.GetLabel(key)
    if key == "potion" then return NQOL.L("features.ready_alerts.potion") end
    return NQOL.L("features.ready_alerts.ultimate")
end

function ReadyAlerts.GetBarLabel(key)
    return NQOL.L(key == "ultimateFront" and "features.ultimate_countdown.front_bar" or "features.ultimate_countdown.back_bar")
end

function ReadyAlerts.GetTooltip(key)
    if key == "potion" then return NQOL.L("features.ready_alerts.potion_tooltip") end
    if ultimateBars[key] then return NQOL.L("features.ready_alerts.ultimate_bar_tooltip") end
    return NQOL.L("features.ready_alerts.ultimate_tooltip")
end

local function GetPotionSlot()
    local slot = GetCurrentQuickslot()
    if not slot or slot <= 0 or GetSlotType(slot, QUICKSLOT_WHEEL) ~= ACTION_TYPE_ITEM then return end

    local link = GetSlotItemLink(slot, QUICKSLOT_WHEEL)
    if link and link ~= "" and GetItemLinkItemType(link) == ITEMTYPE_POTION then
        return slot
    end
end

local function GetActiveUltimateKey()
    return ultimateKeys[GetActiveHotbarCategory()]
end

function ReadyAlerts.IsGameplayShowing()
    return not IsUnitDead("player")
        and (SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui"))
end

local function CanAnnounce(key)
    return ReadyAlerts.IsGameplayShowing()
        and (not GetSettings(key).combatOnly or IsUnitInCombat("player"))
end

local function ShowAlert(key, name, abilityId)
    local settings = GetSettings(key)
    if settings.alertType ~= "screen" then NQOL.Util.PlayAlertSound(settings.alertSound) end
    if settings.alertType ~= "sound" or settings.repeatSoundAlert then ReadyAlerts.Hud.Show(key, name, abilityId) end
end

local function GetUltimateName(bar)
    return zo_strformat(SI_ABILITY_NAME, GetSlotName(ULTIMATE_SLOT, bar))
end

local function GetPreviewName(key)
    local bar = ultimateBars[key]
    if bar and IsSlotUsed and IsSlotUsed(ULTIMATE_SLOT, bar) then return GetUltimateName(bar) end
end

local function CheckPotion()
    local slot = GetPotionSlot()
    local now = GetFrameTimeMilliseconds()
    if slot then
        local remaining, _, global = GetSlotCooldownInfo(slot, QUICKSLOT_WHEEL)
        if remaining > 0 and not global then
            potionCooldownEnd = now + remaining
            return
        end
    end

    -- Keep the last cooldown while a different type of quickslot is selected.
    if not potionCooldownEnd or now < potionCooldownEnd then return end
    potionCooldownEnd = nil
    if slot and (GetSlotItemCount(slot, QUICKSLOT_WHEEL) or 0) > 0 and CanAnnounce("potion") then
        ShowAlert("potion")
    end
end

local function ResetUltimate(state)
    state.ability = nil
    state.ready = nil
    state.cooldownEnd = nil
    state.pending = false
end

local function CheckUltimate(key, silent, power)
    local bar, state = ultimateBars[key], ultimate[key]
    if not IsSlotUsed(ULTIMATE_SLOT, bar) then
        if state.ability then ReadyAlerts.Hud.ClearAlert(key) end
        ResetUltimate(state)
        return
    end

    local ability = GetSlotBoundId(ULTIMATE_SLOT, bar)
    if state.ability ~= ability then
        if state.ability then ReadyAlerts.Hud.ClearAlert(key) end
        ResetUltimate(state)
        state.ability = ability
    end

    local cost = GetSlotAbilityCost(ULTIMATE_SLOT, ULTIMATE_POWER, bar)
    local charged = cost > 0 and (power or GetUnitPower("player", ULTIMATE_POWER)) >= cost
    state.cooldownEnd = nil
    if charged then
        local remaining, _, global = GetSlotCooldownInfo(ULTIMATE_SLOT, bar)
        if remaining > 0 and not global then
            state.cooldownEnd = GetFrameTimeMilliseconds() + remaining
        end
    end
    local ready = charged and not state.cooldownEnd

    if not ready and state.ready then ReadyAlerts.Hud.ClearAlert(key) end
    if not ready or silent then
        state.pending = false
    elseif state.ready == false then
        state.pending = CanAnnounce(key)
    end
    state.ready = ready

    -- A temporary state failure can delay a new alert, but never rearms it.
    if state.pending then
        local activeKey = GetActiveUltimateKey()
        if not activeKey or not CanAnnounce(key) then
            state.pending = false
        -- The inactive bar's cast-state flags can reflect an earlier frame.
        elseif activeKey ~= key or not ActionSlotHasNonCostStateFailure(ULTIMATE_SLOT, bar) then
            state.pending = false
            ShowAlert(key, GetUltimateName(bar), ability)
        end
    end
end

local function CheckReadiness(key, silent, power)
    if key == "potion" then
        CheckPotion()
    else
        CheckUltimate(key, silent, power)
    end
end

local pendingChecks = {}
local function SchedulePendingCheck(key)
    local checkAt
    local now = GetFrameTimeMilliseconds()
    local scheduledAt = nextCheckAt[key]
    local namespace = listenerNamespaces[key]
    if playerActive and listening[key] then
        local state = ultimate[key]
        if state then
            checkAt = state.cooldownEnd
            if state.pending then
                local retryAt = now + ULTIMATE_RETRY_MS
                checkAt = math.min(scheduledAt or retryAt, retryAt)
            end
        else
            checkAt = potionCooldownEnd
        end
    end
    if scheduledAt == checkAt then return end
    if scheduledAt then EVENT_MANAGER:UnregisterForUpdate(namespace) end
    nextCheckAt[key] = checkAt
    if checkAt then
        EVENT_MANAGER:RegisterForUpdate(namespace, math.max(1, math.ceil(checkAt - now)), pendingChecks[key])
    end
end

local function RefreshReadiness(key, power)
    if not playerActive or not listening[key] then return end
    CheckReadiness(key, false, power)
    SchedulePendingCheck(key)
end

for key, namespace in pairs(listenerNamespaces) do
    pendingChecks[key] = function()
        EVENT_MANAGER:UnregisterForUpdate(namespace)
        nextCheckAt[key] = nil
        RefreshReadiness(key)
    end
end

local function SeedState()
    potionCooldownEnd = nil
    for _, state in pairs(ultimate) do ResetUltimate(state) end
    for key in pairs(listenerNamespaces) do
        if playerActive and listening[key] then CheckReadiness(key, true) end
        SchedulePendingCheck(key)
    end
end

local function OnPlayerActivated()
    playerActive = true
    SeedState()
end

local function OnPlayerDeactivated()
    playerActive = false
    SeedState()
    ReadyAlerts.Hud.ClearAlerts()
end

local function OnQuickslotChanged()
    RefreshReadiness("potion")
end

local function OnPotionSlotChanged(_, slot, bar)
    if bar == QUICKSLOT_WHEEL and slot == GetCurrentQuickslot() then
        OnQuickslotChanged()
    end
end

local function OnItemUsed(_, itemSoundCategory)
    if itemSoundCategory == ITEM_SOUND_CATEGORY_POTION then ReadyAlerts.Hud.ClearAlert("potion") end
end

local function OnAbilityUsed(key, slot)
    if slot ~= ULTIMATE_SLOT or GetActiveUltimateKey() ~= key then return end

    local abilityId = GetSlotBoundId(slot, ultimateBars[key])
    if abilityId and abilityId > 0 then ReadyAlerts.Hud.ClearAlert(key, abilityId) end
end

local dismissalCallbacks = {
    potion = OnItemUsed,
    ultimateFront = function(_, slot) OnAbilityUsed("ultimateFront", slot) end,
    ultimateBack = function(_, slot) OnAbilityUsed("ultimateBack", slot) end,
}

function ReadyAlerts.SetDismissalListening(key, enabled)
    local event = key == "potion" and EVENT_INVENTORY_ITEM_USED or EVENT_ACTION_SLOT_ABILITY_USED
    local namespace = listenerNamespaces[key]
    if enabled then
        EVENT_MANAGER:RegisterForEvent(namespace, event, dismissalCallbacks[key])
    else
        EVENT_MANAGER:UnregisterForEvent(namespace, event)
    end
end

local function UltimateEvents(key)
    local bar = ultimateBars[key]
    local function OnChanged() RefreshReadiness(key) end
    local function OnSlotChanged(_, slot, category)
        if slot == ULTIMATE_SLOT and category == bar then OnChanged() end
    end

    return {
        [EVENT_POWER_UPDATE] = function(_, _, _, _, power) RefreshReadiness(key, power) end,
        [EVENT_ACTION_UPDATE_COOLDOWNS] = OnChanged,
        [EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED] = OnChanged,
        [EVENT_ULTIMATE_ABILITY_COST_CHANGED] = OnChanged,
        [EVENT_HOTBAR_SLOT_UPDATED] = OnSlotChanged,
        [EVENT_HOTBAR_SLOT_STATE_UPDATED] = OnSlotChanged,
    }
end

local eventsByGroup = {
    shared = {
        [EVENT_PLAYER_ACTIVATED] = OnPlayerActivated,
        [EVENT_PLAYER_DEACTIVATED] = OnPlayerDeactivated,
    },
    potion = {
        [EVENT_ACTION_UPDATE_COOLDOWNS] = OnQuickslotChanged,
        [EVENT_ACTIVE_QUICKSLOT_CHANGED] = OnQuickslotChanged,
        [EVENT_HOTBAR_SLOT_UPDATED] = OnPotionSlotChanged,
    },
    ultimateFront = UltimateEvents("ultimateFront"),
    ultimateBack = UltimateEvents("ultimateBack"),
}

local function UpdateEventGroup(key, enabled)
    if enabled == listening[key] then return false end
    listening[key] = enabled

    local namespace = listenerNamespaces[key] or NAMESPACE
    for event, callback in pairs(eventsByGroup[key]) do
        if enabled then
            EVENT_MANAGER:RegisterForEvent(namespace, event, callback)
        else
            EVENT_MANAGER:UnregisterForEvent(namespace, event)
        end
    end
    return true
end

local function UpdateEventRegistration()
    local potionEnabled = GetSettings("potion").enabled == true
    local frontEnabled = GetSettings("ultimateFront").enabled == true
    local backEnabled = GetSettings("ultimateBack").enabled == true
    UpdateEventGroup("shared", potionEnabled or frontEnabled or backEnabled)
    UpdateEventGroup("potion", potionEnabled)
    if UpdateEventGroup("ultimateFront", frontEnabled) and frontEnabled then
        EVENT_MANAGER:AddFilterForEvent(listenerNamespaces.ultimateFront, EVENT_POWER_UPDATE,
            REGISTER_FILTER_UNIT_TAG, "player", REGISTER_FILTER_POWER_TYPE, ULTIMATE_POWER)
    end
    if UpdateEventGroup("ultimateBack", backEnabled) and backEnabled then
        EVENT_MANAGER:AddFilterForEvent(listenerNamespaces.ultimateBack, EVENT_POWER_UPDATE,
            REGISTER_FILTER_UNIT_TAG, "player", REGISTER_FILTER_POWER_TYPE, ULTIMATE_POWER)
    end
end

local function NormalizeAppearanceNumber(key, field, value)
    local limits = ReadyAlerts.AppearanceLimits[field]
    local default = defaults.readyAlerts[key].appearance[field]
    local clamped = NQOL.Util.Clamp(tonumber(value) or default, limits[1], limits[2])
    if limits.step then return NQOL.Util.Round(clamped / limits.step) * limits.step end
    return clamped
end

local function MigrateBackgroundOpacity(appearance)
    local oldOpacity = tonumber(appearance.backgroundOpacity)
    if oldOpacity and oldOpacity ~= 65 then
        local color = appearance.backgroundColor or {}
        if color.a == nil or color.a == 1 then
            color.a = NQOL.Util.Clamp(oldOpacity, 0, 100) / 100
            appearance.backgroundColor = color
        end
    end
    appearance.backgroundOpacity = nil
end

function ReadyAlerts.InitializeSavedVariables()
    local savedVariablesName = NQOL.Settings.SAVED_VARIABLES_NAME
    local account = ZO_SavedVars:NewAccountWide(savedVariablesName, 1, nil, {})
    if account.readyAlerts == nil then
        -- Older installations stored Ready alerts under a separate display-name key.
        local legacy = ZO_SavedVars:NewAccountWide(savedVariablesName, 1, nil, {}, nil, "ReadyAlerts")
        if type(legacy.readyAlerts) == "table" then
            account.readyAlerts = ZO_DeepTableCopy(legacy.readyAlerts)
        end
    end

    local readySettings = account.readyAlerts
    if type(readySettings) == "table" then
        if type(readySettings.ultimate) == "table" then
            for key in pairs(ultimateBars) do
                if readySettings[key] == nil then readySettings[key] = ZO_DeepTableCopy(readySettings.ultimate) end
            end
            readySettings.ultimate = nil
        end
        -- Migrate the old slider before defaults supply an alpha for the picker.
        for key in pairs(defaults.readyAlerts) do
            local settings = readySettings[key]
            if type(settings) == "table" and type(settings.appearance) == "table" then
                MigrateBackgroundOpacity(settings.appearance)
            end
        end
    end

    savedVariables = NQOL.Settings.NewAccountWide(defaults)
    for key in pairs(defaults.readyAlerts) do
        local settings = GetSettings(key)
        local legacySound = settings.sound
        if settings.visual ~= nil or legacySound ~= nil then
            -- ESO may omit values that match the old defaults from saved variables.
            if legacySound == nil and key == "potion" then legacySound = "abilityReady" end
            local usesSound = NQOL.Util.IsAlertSoundChoice(legacySound)
            if usesSound then
                settings.alertSound = legacySound
                settings.alertType = settings.visual == false and "sound" or "screenSound"
            else
                settings.alertType = "screen"
                if settings.visual == false then settings.enabled = false end
            end
            settings.visual, settings.sound = nil, nil
        end
        local appearance = settings.appearance
        appearance.showInSettings = nil
        appearance.showIcon = nil
        appearance.duration = NormalizeAppearanceNumber(key, "duration", appearance.duration)
    end
end

function ReadyAlerts.Initialize()
    initialized = true
    playerActive = true
    UpdateEventRegistration()
    SeedState()
end

function ReadyAlerts.GetEnabled(key) return GetSettings(key).enabled end
function ReadyAlerts.SetEnabled(key, value)
    local enabled = value == true
    GetSettings(key).enabled = enabled
    if not enabled then ReadyAlerts.Hud.ClearAlert(key) end
    ReadyAlerts.Hud.Refresh(key)
    if not initialized then return end

    UpdateEventRegistration()
    if key == "potion" then
        potionCooldownEnd = nil
    else
        ResetUltimate(ultimate[key])
    end
    if playerActive and enabled then CheckReadiness(key, true) end
    SchedulePendingCheck(key)
end

function ReadyAlerts.GetAlertType(key) return GetSettings(key).alertType end
function ReadyAlerts.GetAlertTypeDefault(key) return defaults.readyAlerts[key].alertType end
function ReadyAlerts.SetAlertType(key, value)
    if value ~= "screen" and value ~= "sound" and value ~= "screenSound" then return end

    local settings = GetSettings(key)
    if settings.alertType == value then return end
    settings.alertType = value
    ReadyAlerts.Hud.UpdateAlertTimer(key)
    ReadyAlerts.Hud.Refresh(key)
end
function ReadyAlerts.GetCombatOnly(key) return GetSettings(key).combatOnly end
function ReadyAlerts.GetCombatOnlyDefault(key) return defaults.readyAlerts[key].combatOnly end
function ReadyAlerts.SetCombatOnly(key, value) GetSettings(key).combatOnly = value == true end
function ReadyAlerts.GetSound(key) return GetSettings(key).alertSound end
function ReadyAlerts.GetSoundDefault(key) return defaults.readyAlerts[key].alertSound end
function ReadyAlerts.SetSound(key, value)
    local settings = GetSettings(key)
    if settings.alertSound == value or not NQOL.Util.IsAlertSoundChoice(value) then return false end

    settings.alertSound = value
    return true
end

function ReadyAlerts.GetRepeatSoundAlert(key) return GetSettings(key).repeatSoundAlert end
function ReadyAlerts.SetRepeatSoundAlert(key, value)
    local settings = GetSettings(key)
    local repeatSoundAlert = value == true
    if settings.repeatSoundAlert == repeatSoundAlert then return end
    settings.repeatSoundAlert = repeatSoundAlert
    ReadyAlerts.Hud.UpdateAlertTimer(key)
end

function ReadyAlerts.GetAppearance(key)
    return GetSettings(key).appearance
end

function ReadyAlerts.GetAppearanceDefault(key, field)
    return defaults.readyAlerts[key].appearance[field]
end

function ReadyAlerts.SetAppearance(key, field, value)
    if ReadyAlerts.AppearanceLimits[field] then
        value = NormalizeAppearanceNumber(key, field, value)
    elseif field == "font" then
        if not NQOL.Util.IsFontChoice(value) then value = NQOL.Util.GetDefaultFont() end
    else
        value = value == true
    end
    ReadyAlerts.GetAppearance(key)[field] = value
    ReadyAlerts.Hud.Refresh(key)
end

function ReadyAlerts.SetAppearanceColor(key, field, red, green, blue, alpha)
    ReadyAlerts.GetAppearance(key)[field] = {
        r = NQOL.Util.Clamp(red, 0, 1),
        g = NQOL.Util.Clamp(green, 0, 1),
        b = NQOL.Util.Clamp(blue, 0, 1),
        a = NQOL.Util.Clamp(alpha or 1, 0, 1),
    }
    ReadyAlerts.Hud.Refresh(key)
end

function ReadyAlerts.SetSettingsPanelVisible(key)
    if key then
        ReadyAlerts.Hud.SetPreview(key, GetPreviewName(key))
    else
        ReadyAlerts.Hud.SetPreview(nil)
    end
end
