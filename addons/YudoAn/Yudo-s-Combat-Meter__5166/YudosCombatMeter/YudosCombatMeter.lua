--[[
   Yudo's Combat Meter v1.0.1
--]]

-- Localized API functions for high-frequency combat event handling
local GetGameTimeMilliseconds = GetGameTimeMilliseconds
local GetUIMousePosition      = GetUIMousePosition
local IsUnitInCombat          = IsUnitInCombat
local zo_clamp                = zo_clamp
local zo_callLater            = zo_callLater

-- Localized math/string functions
local string_format = string.format
local math_floor    = math.floor
local newline       = string.char(10)

-- Localized ESO Combat Constants
local COMBAT_UNIT_TYPE_PLAYER     = COMBAT_UNIT_TYPE_PLAYER
local COMBAT_UNIT_TYPE_PLAYER_PET = COMBAT_UNIT_TYPE_PLAYER_PET

local ACTION_RESULT_DAMAGE            = ACTION_RESULT_DAMAGE
local ACTION_RESULT_CRITICAL_DAMAGE   = ACTION_RESULT_CRITICAL_DAMAGE
local ACTION_RESULT_BLOCKED_DAMAGE    = ACTION_RESULT_BLOCKED_DAMAGE
local ACTION_RESULT_DOT_TICK          = ACTION_RESULT_DOT_TICK
local ACTION_RESULT_DOT_TICK_CRITICAL = ACTION_RESULT_DOT_TICK_CRITICAL
local ACTION_RESULT_DAMAGE_SHIELDED   = ACTION_RESULT_DAMAGE_SHIELDED

local ACTION_RESULT_HEAL              = ACTION_RESULT_HEAL
local ACTION_RESULT_CRITICAL_HEAL     = ACTION_RESULT_CRITICAL_HEAL
local ACTION_RESULT_HOT_TICK          = ACTION_RESULT_HOT_TICK
local ACTION_RESULT_HOT_TICK_CRITICAL = ACTION_RESULT_HOT_TICK_CRITICAL

local PRE_COMBAT_BUFFER_MS = 1000

-- O(1) lookup table for effective damage dealt
local DAMAGE_RESULTS = {
    [ACTION_RESULT_DAMAGE]            = true,
    [ACTION_RESULT_CRITICAL_DAMAGE]   = true,
    [ACTION_RESULT_BLOCKED_DAMAGE]    = true,
    [ACTION_RESULT_DOT_TICK]          = true,
    [ACTION_RESULT_DOT_TICK_CRITICAL] = true,
    [ACTION_RESULT_DAMAGE_SHIELDED]   = true,
}

-- O(1) lookup table for healing activity (effective HP restored plus player shield
-- absorptions contribute to HPS; genuine overheal ticks start and update the timer)
local HEAL_RESULTS = {
    [ACTION_RESULT_HEAL]              = true,
    [ACTION_RESULT_CRITICAL_HEAL]     = true,
    [ACTION_RESULT_HOT_TICK]          = true,
    [ACTION_RESULT_HOT_TICK_CRITICAL] = true,
}

local YCM_addonName = "YudosCombatMeter"
local YCM = { name = YCM_addonName }

YCM.isLocked = false
YCM.isInitialized = false

-- Throttling state for UI label updates
local isThrottled = false
local pendingUpdate = false

-- Combat state & event registration state
local inCombat = false
local healInCombat = false
local eventsRegistered = false
local shieldEventsRegistered = false

-- DPS tracking state
local dps = {
    active = false,
    firstTime = 0,
    lastTime = 0,
    total = 0,
    rate = 0,
    lastDisplayed = -1,
}

-- Pre-combat damage buffer (holds opening hits up to PRE_COMBAT_BUFFER_MS until real combat confirms)
local pendingDamage = 0
local pendingFirstHitTime = 0
local pendingLastHitTime = 0

-- HPS tracking state (combat-only, independent first-heal-to-last-heal timer)
local hps = {
    active = false,
    firstTime = 0,
    lastTime = 0,
    total = 0,
    rate = 0,
    lastDisplayed = -1,
}

local defaults = {
    left = 700,
    top = 500,
    scale = 1.0,
    locked = false,
    opacity = 50,
    showDPS = true,
    showHPS = true,
    thresholdDPS = 0,
    thresholdHPS = 0,
}

local function ResetPendingDamage()
    pendingDamage = 0
    pendingFirstHitTime = 0
    pendingLastHitTime = 0
end

local function ResetMetric(metric)
    metric.active = false
    metric.firstTime = 0
    metric.lastTime = 0
    metric.total = 0
    metric.rate = 0
end

local function GetValueColor(current, threshold)
    if threshold > 0 and current >= threshold then
        return YCM.goldHex
    end
    return "FFFFFF"
end

local function CalculateRate(totalAmount, startTime, endTime)
    local elapsedMs = endTime - startTime
    -- Display raw total during the first second without dividing by <= 1
    if elapsedMs <= 1000 then
        return totalAmount
    end
    return math_floor((totalAmount * 1000 / elapsedMs) + 0.5)
end

local function FinishMetric(metric)
    metric.active = false
    metric.rate = CalculateRate(metric.total, metric.firstTime, metric.lastTime)
end

local function OnThrottledUpdate()
    isThrottled = false
    if pendingUpdate then
        pendingUpdate = false
        YCM.RequestUpdate()
    end
end

function YCM.ForceUpdate()
    dps.lastDisplayed = -1
    hps.lastDisplayed = -1
    pendingUpdate = false
    YCM.UpdateDisplay()
end

function YCM.RequestUpdate()
    if not YCM.savedVars or (not YCM.savedVars.showDPS and not YCM.savedVars.showHPS) then
        return
    end

    if isThrottled then
        pendingUpdate = true
        return
    end

    local didChange = YCM.UpdateDisplay()
    if didChange then
        isThrottled = true
        zo_callLater(OnThrottledUpdate, 1000)
    end
end

function YCM.UpdateDisplay()
    if not YCM.savedVars then return false end

    local showDPS = YCM.savedVars.showDPS
    local showHPS = YCM.savedVars.showHPS
    if not showDPS and not showHPS then
        return false
    end

    if showDPS and dps.active then
        dps.rate = CalculateRate(dps.total, dps.firstTime, dps.lastTime)
    end
    if showHPS and hps.active then
        hps.rate = CalculateRate(hps.total, hps.firstTime, hps.lastTime)
    end

    if (not showDPS or dps.rate == dps.lastDisplayed) and (not showHPS or hps.rate == hps.lastDisplayed) then
        return false
    end

    if showDPS and showHPS then
        local dpsColor = GetValueColor(dps.rate, YCM.savedVars.thresholdDPS)
        local hpsColor = GetValueColor(hps.rate, YCM.savedVars.thresholdHPS)
        dps.lastDisplayed = dps.rate
        hps.lastDisplayed = hps.rate
        YCM.valuesLabel:SetText(string_format("|c%s%d|r%s|c%s%d|r", dpsColor, dps.rate, newline, hpsColor, hps.rate))
    elseif showDPS then
        local dpsColor = GetValueColor(dps.rate, YCM.savedVars.thresholdDPS)
        dps.lastDisplayed = dps.rate
        YCM.valuesLabel:SetText(string_format("|c%s%d|r", dpsColor, dps.rate))
    else
        local hpsColor = GetValueColor(hps.rate, YCM.savedVars.thresholdHPS)
        hps.lastDisplayed = hps.rate
        YCM.valuesLabel:SetText(string_format("|c%s%d|r", hpsColor, hps.rate))
    end

    return true
end

local function RecordMetric(metric, amount, startTime, endTime, otherMetric, otherEnabled)
    if not metric.active then
        metric.active = true
        metric.firstTime = startTime
        metric.lastTime = endTime
        metric.total = amount

        -- Reset stale counterpart from previous fight if new combat starts with it inactive
        if otherEnabled and not otherMetric.active and otherMetric.firstTime > 0 then
            ResetMetric(otherMetric)
        end
    else
        metric.total = metric.total + amount
        metric.lastTime = endTime
    end

    YCM.RequestUpdate()
end

local function RecordHealEvent(hitValue, overflow)
    -- Ignore empty zero-value events; allow full-HP overheals (overflow > 0) to start and advance the timer
    if hitValue == 0 and (overflow or 0) <= 0 then
        return
    end

    local now = GetGameTimeMilliseconds()
    RecordMetric(hps, hitValue, now, now, dps, YCM.savedVars.showDPS)
end

local function OnCombatEvent(_, result, _, _, _, _, _, _, _, targetType, hitValue, _, _, _, _, _, _, overflow)
    if not YCM.savedVars then return end
    local showDPS = YCM.savedVars.showDPS
    local showHPS = YCM.savedVars.showHPS
    if not showDPS and not showHPS then return end
    if not hitValue or hitValue < 0 then return end

    if showDPS and DAMAGE_RESULTS[result] then
        if hitValue == 0 then return end

        -- Exclude self-damage or damage dealt to player/pet
        if targetType == COMBAT_UNIT_TYPE_PLAYER or targetType == COMBAT_UNIT_TYPE_PLAYER_PET then
            return
        end

        local now = GetGameTimeMilliseconds()

        if not inCombat and not IsUnitInCombat("player") then
            -- Ignore 1-damage critter hits and out-of-combat DoT ticks
            if hitValue <= 1
                or result == ACTION_RESULT_DOT_TICK
                or result == ACTION_RESULT_DOT_TICK_CRITICAL then
                return
            end

            -- Buffer opening direct hits up to PRE_COMBAT_BUFFER_MS until real combat state confirms
            if pendingDamage == 0 or (now - pendingFirstHitTime) > PRE_COMBAT_BUFFER_MS then
                pendingDamage = hitValue
                pendingFirstHitTime = now
            else
                pendingDamage = pendingDamage + hitValue
            end
            pendingLastHitTime = now
            return
        end

        if not inCombat then
            inCombat = true
        end

        local startTime = now
        local amount = hitValue
        if not dps.active and pendingDamage > 0 then
            if (now - pendingFirstHitTime) <= PRE_COMBAT_BUFFER_MS then
                startTime = pendingFirstHitTime
                amount = pendingDamage + hitValue
            end
            ResetPendingDamage()
        end

        RecordMetric(dps, amount, startTime, now, hps, showHPS)
    elseif showHPS and HEAL_RESULTS[result] then
        if not healInCombat then return end
        RecordHealEvent(hitValue, overflow)
    end
end

local function OnPlayerShieldAbsorb(_, _, _, _, _, _, _, _, _, _, hitValue)
    if not YCM.savedVars or not YCM.savedVars.showHPS then return end
    if not healInCombat then return end
    if not hitValue or hitValue <= 0 then return end

    RecordHealEvent(hitValue, 0)
end

local function OnCombatStateChanged(_, combatState)
    inCombat = combatState
    healInCombat = combatState
    if not YCM.savedVars then return end

    local showDPS = YCM.savedVars.showDPS
    local showHPS = YCM.savedVars.showHPS
    if not showDPS and not showHPS then return end

    if combatState then
        if showDPS and not dps.active and pendingDamage > 0 then
            local now = GetGameTimeMilliseconds()
            if (now - pendingFirstHitTime) <= PRE_COMBAT_BUFFER_MS then
                RecordMetric(dps, pendingDamage, pendingFirstHitTime, pendingLastHitTime, hps, showHPS)
            end
        end
        ResetPendingDamage()
        return
    end

    ResetPendingDamage()

    if (showDPS and dps.active) or (showHPS and hps.active) then
        if showDPS and dps.active then
            FinishMetric(dps)
        end
        if showHPS and hps.active then
            FinishMetric(hps)
        end
        pendingUpdate = false
        YCM.UpdateDisplay()
    end
end

function YCM.UpdateCombatEvents()
    if not YCM.savedVars then return end
    local shouldRegisterSource = YCM.savedVars.showDPS or YCM.savedVars.showHPS
    local shouldRegisterShield = YCM.savedVars.showHPS

    if shouldRegisterSource and not eventsRegistered then
        eventsRegistered = true
        local unitInCombat = IsUnitInCombat("player")
        inCombat = unitInCombat
        healInCombat = unitInCombat

        -- Register C-side filtered combat events exclusively for Player and Player Pets (excludes group)
        EVENT_MANAGER:RegisterForEvent(YCM_addonName .. "Player", EVENT_COMBAT_EVENT, OnCombatEvent)
        EVENT_MANAGER:AddFilterForEvent(YCM_addonName .. "Player", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
        EVENT_MANAGER:AddFilterForEvent(YCM_addonName .. "Player", EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)

        EVENT_MANAGER:RegisterForEvent(YCM_addonName .. "Pet", EVENT_COMBAT_EVENT, OnCombatEvent)
        EVENT_MANAGER:AddFilterForEvent(YCM_addonName .. "Pet", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_PET)
        EVENT_MANAGER:AddFilterForEvent(YCM_addonName .. "Pet", EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)

        -- Register for Combat State transitions to snap final DPS/HPS when combat ends
        EVENT_MANAGER:RegisterForEvent(YCM_addonName, EVENT_PLAYER_COMBAT_STATE, OnCombatStateChanged)
    elseif not shouldRegisterSource and eventsRegistered then
        eventsRegistered = false
        inCombat = false
        healInCombat = false

        EVENT_MANAGER:UnregisterForEvent(YCM_addonName .. "Player", EVENT_COMBAT_EVENT)
        EVENT_MANAGER:UnregisterForEvent(YCM_addonName .. "Pet", EVENT_COMBAT_EVENT)
        EVENT_MANAGER:UnregisterForEvent(YCM_addonName, EVENT_PLAYER_COMBAT_STATE)
    end

    if shouldRegisterShield and not shieldEventsRegistered then
        shieldEventsRegistered = true

        -- Register C-side filtered shield absorption events targeting the Player
        EVENT_MANAGER:RegisterForEvent(YCM_addonName .. "PlayerShield", EVENT_COMBAT_EVENT, OnPlayerShieldAbsorb)
        EVENT_MANAGER:AddFilterForEvent(YCM_addonName .. "PlayerShield", EVENT_COMBAT_EVENT, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
        EVENT_MANAGER:AddFilterForEvent(YCM_addonName .. "PlayerShield", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DAMAGE_SHIELDED)
        EVENT_MANAGER:AddFilterForEvent(YCM_addonName .. "PlayerShield", EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)
    elseif not shouldRegisterShield and shieldEventsRegistered then
        shieldEventsRegistered = false

        EVENT_MANAGER:UnregisterForEvent(YCM_addonName .. "PlayerShield", EVENT_COMBAT_EVENT)
    end

    if not shouldRegisterSource and not shouldRegisterShield then
        pendingUpdate = false
    end
end

function YCM.Initialize()
    YCM.savedVars = ZO_SavedVars:NewAccountWide("YudosCombatMeterVars", 1, nil, defaults, GetWorldName())

    local colorDef = GetItemQualityColor(ITEM_DISPLAY_QUALITY_LEGENDARY)
    YCM.goldHex = colorDef:ToHex()

    YCM.control = YudosCombatMeterControl
    YCM.tagsLabel = YudosCombatMeterControlTags
    YCM.valuesLabel = YudosCombatMeterControlValues
    YCM.resizeHandle = YudosCombatMeterControlResizeHandle
    YCM.bg = YudosCombatMeterControlBG

    YCM.control:SetHandler("OnMoveStop", YCM.OnMoveStop)
    YCM.resizeHandle:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then YCM.OnResizeStart() end
    end)

    YCM.fragment = ZO_HUDFadeSceneFragment:New(YCM.control)
    SCENE_MANAGER:GetScene("hud"):AddFragment(YCM.fragment)
    SCENE_MANAGER:GetScene("hudui"):AddFragment(YCM.fragment)

    YCM.control:ClearAnchors()
    YCM.control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, YCM.savedVars.left, YCM.savedVars.top)
    YCM.control:SetScale(YCM.savedVars.scale)

    YCM.isLocked = YCM.savedVars.locked

    YCM.UpdateLockState()
    YCM.UpdateOpacity()
    YCM.UpdateLayout()
    YCM.InitializeSettings()
    YCM.UpdateCombatEvents()
    YCM.UpdateDisplay()
end

function YCM.InitializeSettings()
    local LAM = LibAddonMenu2
    if not LAM then return end

    local panelData = {
        type = "panel",
        name = "Yudo's Combat Meter",
        displayName = "Yudo's Combat Meter",
        author = "YudoAn",
        version = "1.0.1",
        website = "https://www.esoui.com/downloads/info5166-YudosCombatMeter.html",
        registerForRefresh = true,
    }

    local optionsTable = {
        { type = "header", name = "Display Settings" },
        {
            type = "checkbox",
            name = "Lock UI",
            getFunc = function() return YCM.savedVars.locked end,
            setFunc = function(value)
                YCM.savedVars.locked = value
                YCM.isLocked = value
                YCM.UpdateLockState()
            end,
        },
        {
            type = "slider",
            name = "UI Scale",
            min = 0.5, max = 2.0, step = 0.1, decimals = 1,
            getFunc = function() return YCM.savedVars.scale end,
            setFunc = function(value)
                YCM.savedVars.scale = value
                YCM.control:SetScale(value)
            end,
        },
        {
            type = "slider",
            name = "Opacity",
            min = 0, max = 100, step = 1,
            getFunc = function() return YCM.savedVars.opacity end,
            setFunc = function(value)
                YCM.savedVars.opacity = value
                YCM.UpdateOpacity()
            end,
        },
        {
            type = "submenu",
            name = "Meters",
            controls = {
                {
                    type = "checkbox",
                    name = "Show DPS",
                    getFunc = function() return YCM.savedVars.showDPS end,
                    setFunc = function(value)
                        YCM.savedVars.showDPS = value
                        if not value then
                            ResetMetric(dps)
                            ResetPendingDamage()
                        end
                        YCM.UpdateCombatEvents()
                        YCM.UpdateLayout()
                        YCM.ForceUpdate()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Show HPS",
                    getFunc = function() return YCM.savedVars.showHPS end,
                    setFunc = function(value)
                        YCM.savedVars.showHPS = value
                        if not value then ResetMetric(hps) end
                        YCM.UpdateCombatEvents()
                        YCM.UpdateLayout()
                        YCM.ForceUpdate()
                    end,
                },
            },
        },
        {
            type = "submenu",
            name = "Thresholds",
            controls = {
                {
                    type = "description",
                    text = "Numbers will turn Gold when reaching these values. Set to 0 to disable.",
                },
                {
                    type = "slider",
                    name = "DPS Threshold",
                    min = 0, max = 200000, step = 1000,
                    getFunc = function() return YCM.savedVars.thresholdDPS end,
                    setFunc = function(value)
                        YCM.savedVars.thresholdDPS = value
                        YCM.ForceUpdate()
                    end,
                },
                {
                    type = "slider",
                    name = "HPS Threshold",
                    min = 0, max = 20000, step = 500,
                    getFunc = function() return YCM.savedVars.thresholdHPS end,
                    setFunc = function(value)
                        YCM.savedVars.thresholdHPS = value
                        YCM.ForceUpdate()
                    end,
                },
            },
        },
    }

    local panel = LAM:RegisterAddonPanel(YCM_addonName .. "Options", panelData)
    LAM:RegisterOptionControls(YCM_addonName .. "Options", optionsTable)

    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(openedPanel)
        if openedPanel == panel then
            SCENE_MANAGER:GetScene("gameMenuInGame"):AddFragment(YCM.fragment)
        end
    end)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function(closedPanel)
        if closedPanel == panel then
            SCENE_MANAGER:GetScene("gameMenuInGame"):RemoveFragment(YCM.fragment)
        end
    end)
end

function YCM.UpdateLayout()
    local showDPS = YCM.savedVars.showDPS
    local showHPS = YCM.savedVars.showHPS
    local activeCount = (showDPS and 1 or 0) + (showHPS and 1 or 0)

    if YCM.fragment then
        YCM.fragment:SetHiddenForReason("Settings", activeCount == 0)
    end

    if activeCount > 0 then
        YCM.control:SetDimensions(108, 12 + (activeCount * 22))
        if showDPS and showHPS then
            YCM.tagsLabel:SetText("DPS" .. newline .. "HPS")
        elseif showDPS then
            YCM.tagsLabel:SetText("DPS")
        else
            YCM.tagsLabel:SetText("HPS")
        end
    end
end

function YCM.UpdateOpacity()
    YCM.bg:SetAlpha(YCM.savedVars.opacity / 100)
end

function YCM.OnMoveStop(control)
    if control == YCM.control then
        YCM.savedVars.left = control:GetLeft()
        YCM.savedVars.top = control:GetTop()
    end
end

function YCM.UpdateLockState()
    YCM.control:SetMovable(not YCM.isLocked)
    YCM.resizeHandle:SetHidden(YCM.isLocked)
    YCM.savedVars.locked = YCM.isLocked
end

function YCM.OnResizeStart()
    if YCM.isLocked then return end
    local mouseX, _ = GetUIMousePosition()
    YCM.resizeStartX = mouseX
    YCM.resizeStartScale = YCM.control:GetScale()
    EVENT_MANAGER:RegisterForUpdate(YCM_addonName .. "Resize", 0, YCM.OnResizeUpdate)
    EVENT_MANAGER:RegisterForEvent(YCM_addonName .. "ResizeStop", EVENT_GLOBAL_MOUSE_UP, YCM.OnResizeStop)
end

function YCM.OnResizeUpdate()
    local mouseX, _ = GetUIMousePosition()
    local deltaX = mouseX - YCM.resizeStartX
    local startWidth = 108 * YCM.resizeStartScale
    local newWidth = startWidth + deltaX
    local newScale = zo_clamp(newWidth / 108, 0.5, 2.0)
    YCM.control:SetScale(newScale)
end

function YCM.OnResizeStop()
    EVENT_MANAGER:UnregisterForUpdate(YCM_addonName .. "Resize")
    EVENT_MANAGER:UnregisterForEvent(YCM_addonName .. "ResizeStop", EVENT_GLOBAL_MOUSE_UP)
    YCM.savedVars.scale = YCM.control:GetScale()
end

function YCM.OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(YCM_addonName, EVENT_PLAYER_ACTIVATED)

    if not YCM.isInitialized then
        YCM.isInitialized = true
        YCM.Initialize()
    end
end

function YCM.OnAddOnLoaded(_, loadedAddonName)
    if loadedAddonName ~= YCM_addonName then return end

    EVENT_MANAGER:UnregisterForEvent(YCM_addonName, EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(YCM_addonName, EVENT_PLAYER_ACTIVATED, YCM.OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(YCM_addonName, EVENT_ADD_ON_LOADED, YCM.OnAddOnLoaded)