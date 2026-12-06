--[[
   Yudo's Power Stats v1.6.3
--]]

-- Localized API functions for high-frequency updates
local GetPlayerStat           = GetPlayerStat
local GetCriticalStrikeChance = GetCriticalStrikeChance
local GetAdvancedStatValue    = GetAdvancedStatValue
local GetUIMousePosition      = GetUIMousePosition
local IsUnitInCombat          = IsUnitInCombat
local zo_clamp                = zo_clamp
local zo_callLater            = zo_callLater

-- Localized math/string/table functions
local string_format = string.format
local math_floor    = math.floor
local table_concat  = table.concat
local newline       = string.char(10)

-- Constants used in calculations for faster lookup
local STAT_SPELL_POWER              = STAT_SPELL_POWER
local STAT_POWER                    = STAT_POWER
local STAT_SPELL_CRITICAL           = STAT_SPELL_CRITICAL
local STAT_CRITICAL_STRIKE          = STAT_CRITICAL_STRIKE
local STAT_PHYSICAL_RESIST          = STAT_PHYSICAL_RESIST
local STAT_SPELL_RESIST             = STAT_SPELL_RESIST
local STAT_CRITICAL_RESISTANCE      = STAT_CRITICAL_RESISTANCE
local STAT_PHYSICAL_PENETRATION     = STAT_PHYSICAL_PENETRATION
local STAT_SPELL_PENETRATION        = STAT_SPELL_PENETRATION
local STAT_BONUS_OPTION_APPLY_BONUS = STAT_BONUS_OPTION_APPLY_BONUS

-- Table for O(1) lookup mapping stat updates directly to their SavedVars toggle
local RELEVANT_STATS = {
    [STAT_SPELL_POWER]          = "showDamage",
    [STAT_POWER]                = "showDamage",
    [STAT_SPELL_CRITICAL]       = "showCC",
    [STAT_CRITICAL_STRIKE]      = "showCC",
    [STAT_PHYSICAL_RESIST]      = "showPR",
    [STAT_SPELL_RESIST]         = "showSR",
    [STAT_CRITICAL_RESISTANCE]  = "showCR",
    [STAT_PHYSICAL_PENETRATION] = "showPE",
    [STAT_SPELL_PENETRATION]    = "showPE",
}

local YPS_addonName = "YudosPowerStats"
local YPS = { name = YPS_addonName }

YPS.isLocked = false
YPS.isInitialized = false

local CRIT_DAMAGE_ID = 23
local BLOCK_MITIGATION_ID = 7

-- Performance Cache: Reusable tables outside update loops to minimize garbage generation
local tagsCache = {}
local valuesCache = {}

-- Throttling & event registration state
local isThrottled = false
local pendingUpdate = false
local eventsRegistered = false
local effectEventRegistered = false
local combatEventRegistered = false

-- Local gatekeeper caches for independent panel dirty-checking
local lastP, lastPE, lastC, lastD = -1, -1, -1, -1
local lastPR, lastSR, lastCR, lastBL = -1, -1, -1, -1

-- Peak tracking state (pre-allocated tables mutated in place)
local inCombat = false
local peaks = {
    power = 0,
    pe = 0,
    cc = 0,
    cd = 0,
}
local defPeaks = {
    pr = 0,
    sr = 0,
    cr = 0,
    bl = 0,
}

YPS.CombatData = {
    peaks = peaks,
    defPeaks = defPeaks,
}

local defaults = {
    left = 500,
    top = 500,
    defLeft = 600,
    defTop = 500,
    scale = 1.0,
    locked = false,
    opacity = 50,
    showDamage = true,
    showPE = false,
    showCC = true,
    showCD = true,
    showPeaksOnHover = true,
    thresholdPower = 0,
    thresholdPE = 0,
    thresholdCC = 0,
    thresholdCD = 0,
    -- Defense defaults
    showPR = true,
    showSR = true,
    showCR = true,
    showBL = false,
    showDefPeaksOnHover = true,
    thresholdPR = 0,
    thresholdSR = 0,
    thresholdCR = 0,
    thresholdBL = 0,
}

local function GetValueColor(current, threshold)
    if threshold > 0 and current >= threshold then
        return YPS.goldHex
    end
    return "FFFFFF"
end

-- Shared stat getters for consistent live display and combat-start peak baselining
local function GetPowerStat()
    local sd = GetPlayerStat(STAT_SPELL_POWER, STAT_BONUS_OPTION_APPLY_BONUS)
    local wd = GetPlayerStat(STAT_POWER, STAT_BONUS_OPTION_APPLY_BONUS)
    return (sd >= wd) and sd or wd
end

local function GetPenetrationStat()
    local sp = GetPlayerStat(STAT_SPELL_PENETRATION, STAT_BONUS_OPTION_APPLY_BONUS)
    local wp = GetPlayerStat(STAT_PHYSICAL_PENETRATION, STAT_BONUS_OPTION_APPLY_BONUS)
    return (sp >= wp) and sp or wp
end

local function GetCritChanceStat()
    local sc = GetPlayerStat(STAT_SPELL_CRITICAL, STAT_BONUS_OPTION_APPLY_BONUS)
    local wc = GetPlayerStat(STAT_CRITICAL_STRIKE, STAT_BONUS_OPTION_APPLY_BONUS)
    local ccRaw = GetCriticalStrikeChance((sc >= wc) and sc or wc)
    return math_floor(ccRaw * 10 + 0.5) / 10
end

local function GetCritDamageStat()
    local _, _, bonusPct = GetAdvancedStatValue(CRIT_DAMAGE_ID)
    return 50 + (bonusPct or 0)
end

local function GetBlockMitigationStat()
    local _, _, blPct = GetAdvancedStatValue(BLOCK_MITIGATION_ID)
    return blPct or 0
end

-- Zero-allocation in-place peak resets and combat-start baselining
local function ResetPowerPeaks()
    peaks.power = 0
    peaks.pe = 0
    peaks.cc = 0
    peaks.cd = 0
end

local function ResetDefensePeaks()
    defPeaks.pr = 0
    defPeaks.sr = 0
    defPeaks.cr = 0
    defPeaks.bl = 0
end

local function BaselinePowerPeaks(sv)
    peaks.power = sv.showDamage and GetPowerStat() or 0
    peaks.pe    = sv.showPE and GetPenetrationStat() or 0
    peaks.cc    = sv.showCC and GetCritChanceStat() or 0
    peaks.cd    = sv.showCD and GetCritDamageStat() or 0
end

local function BaselineDefensePeaks(sv)
    defPeaks.sr = sv.showSR and GetPlayerStat(STAT_SPELL_RESIST, STAT_BONUS_OPTION_APPLY_BONUS) or 0
    defPeaks.pr = sv.showPR and GetPlayerStat(STAT_PHYSICAL_RESIST, STAT_BONUS_OPTION_APPLY_BONUS) or 0
    defPeaks.cr = sv.showCR and GetPlayerStat(STAT_CRITICAL_RESISTANCE, STAT_BONUS_OPTION_APPLY_BONUS) or 0
    defPeaks.bl = sv.showBL and GetBlockMitigationStat() or 0
end

function YPS.ShowPeakTooltip(control)
    local sv = YPS.savedVars
    if not sv then return end

    local isDefense = (control == YPS.defenseControl)
    local showPeaks
    if isDefense then
        showPeaks = sv.showDefPeaksOnHover
    else
        showPeaks = sv.showPeaksOnHover
    end

    if not showPeaks then return end

    if type(InitializeTooltip) == "function" and InformationTooltip then
        InitializeTooltip(InformationTooltip, control, BOTTOM, 0, 0, TOP)

        -- Get the standard ESO "Normal" text color
        local r, g, b = ZO_NORMAL_TEXT:UnpackRGB()

        if isDefense then
            if sv.showSR then
                InformationTooltip:AddLine(string_format("Peak SR: %d", math_floor(defPeaks.sr)), "ZoFontGame", r, g, b)
            end
            if sv.showPR then
                InformationTooltip:AddLine(string_format("Peak PR: %d", math_floor(defPeaks.pr)), "ZoFontGame", r, g, b)
            end
            if sv.showCR then
                InformationTooltip:AddLine(string_format("Peak CR: %d", math_floor(defPeaks.cr)), "ZoFontGame", r, g, b)
            end
            if sv.showBL then
                InformationTooltip:AddLine(string_format("Peak BL: %d%%", defPeaks.bl), "ZoFontGame", r, g, b)
            end
        else
            if sv.showDamage then
                InformationTooltip:AddLine(string_format("Peak PO: %d", math_floor(peaks.power)), "ZoFontGame", r, g, b)
            end
            if sv.showPE then
                InformationTooltip:AddLine(string_format("Peak PE: %d", math_floor(peaks.pe)), "ZoFontGame", r, g, b)
            end
            if sv.showCC then
                local peakCCFormat = (peaks.cc >= 100) and "Peak CC: %d%%" or "Peak CC: %.1f%%"
                InformationTooltip:AddLine(string_format(peakCCFormat, peaks.cc), "ZoFontGame", r, g, b)
            end
            if sv.showCD then
                InformationTooltip:AddLine(string_format("Peak CD: %d%%", peaks.cd), "ZoFontGame", r, g, b)
            end
        end
    end
end

local function OnThrottledUpdate()
    isThrottled = false
    -- If stats changed again during the 200ms cooldown, sync to the final values
    if pendingUpdate then
        pendingUpdate = false
        YPS.RequestUpdate()
    end
end

-- Force immediate redraw (bypasses throttle for snappy settings changes)
function YPS.ForceUpdate()
    lastP, lastPE, lastC, lastD = -1, -1, -1, -1
    lastPR, lastSR, lastCR, lastBL = -1, -1, -1, -1
    pendingUpdate = false
    YPS.UpdateDisplay()
end

function YPS.RequestUpdate()
    local sv = YPS.savedVars
    if not sv then return end

    local powerActive = sv.showDamage or sv.showPE or sv.showCC or sv.showCD
    local defenseActive = sv.showPR or sv.showSR or sv.showCR or sv.showBL
    if not (powerActive or defenseActive) then
        return
    end

    if isThrottled then
        pendingUpdate = true
        return
    end

    local didChange = YPS.UpdateDisplay()
    if didChange then
        isThrottled = true
        zo_callLater(OnThrottledUpdate, 200)
    end
end

local function OnCombatStateChanged(_, combatState)
    inCombat = combatState

    local sv = YPS.savedVars
    if not sv then return end

    if combatState then
        if sv.showPeaksOnHover and (sv.showDamage or sv.showPE or sv.showCC or sv.showCD) then
            BaselinePowerPeaks(sv)
        end
        if sv.showDefPeaksOnHover and (sv.showPR or sv.showSR or sv.showCR or sv.showBL) then
            BaselineDefensePeaks(sv)
        end
    end

    YPS.RequestUpdate()
end

local function OnStatsUpdated(_, _, statId)
    local settingKey = RELEVANT_STATS[statId]
    if not settingKey then return end

    local sv = YPS.savedVars
    if not sv then return end
    if not sv[settingKey] and not sv.showCD and not sv.showBL then return end

    YPS.RequestUpdate()
end

local function OnStatTriggerEvent()
    YPS.RequestUpdate()
end

function YPS.UpdateEvents()
    local sv = YPS.savedVars
    if not sv then return end

    local powerActive = sv.showDamage or sv.showPE or sv.showCC or sv.showCD
    local defenseActive = sv.showPR or sv.showSR or sv.showCR or sv.showBL
    local shouldRegisterStats = powerActive or defenseActive

    if shouldRegisterStats and not eventsRegistered then
        eventsRegistered = true

        -- Register for Stat Updates (Filtered for player with O(1) enabled-stat check)
        EVENT_MANAGER:RegisterForEvent(YPS_addonName, EVENT_STATS_UPDATED, OnStatsUpdated)
        EVENT_MANAGER:AddFilterForEvent(YPS_addonName, EVENT_STATS_UPDATED, REGISTER_FILTER_UNIT_TAG, "player")

        -- Register for Weapon Swap
        EVENT_MANAGER:RegisterForEvent(YPS_addonName, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, OnStatTriggerEvent)
    elseif not shouldRegisterStats and eventsRegistered then
        eventsRegistered = false
        pendingUpdate = false

        EVENT_MANAGER:UnregisterForEvent(YPS_addonName, EVENT_STATS_UPDATED)
        EVENT_MANAGER:UnregisterForEvent(YPS_addonName, EVENT_ACTIVE_WEAPON_PAIR_CHANGED)
    end

    -- Effect changes are only needed for advanced stats (Crit Damage / Block Mitigation)
    local shouldRegisterEffect = sv.showCD or sv.showBL
    if shouldRegisterEffect and not effectEventRegistered then
        effectEventRegistered = true
        EVENT_MANAGER:RegisterForEvent(YPS_addonName, EVENT_EFFECT_CHANGED, OnStatTriggerEvent)
        EVENT_MANAGER:AddFilterForEvent(YPS_addonName, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    elseif not shouldRegisterEffect and effectEventRegistered then
        effectEventRegistered = false
        EVENT_MANAGER:UnregisterForEvent(YPS_addonName, EVENT_EFFECT_CHANGED)
    end

    local powerPeaksActive = powerActive and sv.showPeaksOnHover
    local defPeaksActive = defenseActive and sv.showDefPeaksOnHover
    local shouldRegisterCombat = powerPeaksActive or defPeaksActive

    if shouldRegisterCombat and not combatEventRegistered then
        combatEventRegistered = true
        inCombat = IsUnitInCombat("player")
        EVENT_MANAGER:RegisterForEvent(YPS_addonName, EVENT_PLAYER_COMBAT_STATE, OnCombatStateChanged)
        if inCombat then
            if powerPeaksActive then BaselinePowerPeaks(sv) end
            if defPeaksActive then BaselineDefensePeaks(sv) end
        end
    elseif not shouldRegisterCombat and combatEventRegistered then
        combatEventRegistered = false
        inCombat = false
        EVENT_MANAGER:UnregisterForEvent(YPS_addonName, EVENT_PLAYER_COMBAT_STATE)
    end
end

function YPS.Initialize()
    -- ALWAYS Initialize savedVars first to prevent nil errors in later calls
    YPS.savedVars = ZO_SavedVars:NewAccountWide("YudosPowerStatsVars", 1, nil, defaults, GetWorldName())

    local colorDef = GetItemQualityColor(ITEM_DISPLAY_QUALITY_LEGENDARY)
    YPS.goldHex = colorDef:ToHex()

    YPS.control = YudosPowerStatsControl
    YPS.tagsLabel = YudosPowerStatsControlTags
    YPS.valuesLabel = YudosPowerStatsControlValues
    YPS.resizeHandle = YudosPowerStatsControlResizeHandle
    YPS.bg = YudosPowerStatsControlBG

    YPS.defenseControl = YudosDefenseStatsControl
    YPS.defTagsLabel = YudosDefenseStatsControlTags
    YPS.defValuesLabel = YudosDefenseStatsControlValues
    YPS.defResizeHandle = YudosDefenseStatsControlResizeHandle
    YPS.defBg = YudosDefenseStatsControlBG

    YPS.control:SetHandler("OnMoveStop", YPS.OnMoveStop)
    YPS.defenseControl:SetHandler("OnMoveStop", YPS.OnMoveStop)

    YPS.resizeHandle:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then YPS.OnResizeStart() end
    end)
    YPS.defResizeHandle:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then YPS.OnResizeStart() end
    end)

    YPS.control:SetHandler("OnMouseEnter", function(self) YPS.ShowPeakTooltip(self) end)
    YPS.control:SetHandler("OnMouseExit", function()
        if type(ClearTooltip) == "function" then ClearTooltip(InformationTooltip) end
    end)

    YPS.defenseControl:SetHandler("OnMouseEnter", function(self) YPS.ShowPeakTooltip(self) end)
    YPS.defenseControl:SetHandler("OnMouseExit", function()
        if type(ClearTooltip) == "function" then ClearTooltip(InformationTooltip) end
    end)

    YPS.powerFragment = ZO_HUDFadeSceneFragment:New(YPS.control)
    SCENE_MANAGER:GetScene("hud"):AddFragment(YPS.powerFragment)
    SCENE_MANAGER:GetScene("hudui"):AddFragment(YPS.powerFragment)

    YPS.defFragment = ZO_HUDFadeSceneFragment:New(YPS.defenseControl)
    SCENE_MANAGER:GetScene("hud"):AddFragment(YPS.defFragment)
    SCENE_MANAGER:GetScene("hudui"):AddFragment(YPS.defFragment)

    YPS.control:ClearAnchors()
    YPS.control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, YPS.savedVars.left, YPS.savedVars.top)
    YPS.control:SetScale(YPS.savedVars.scale)

    YPS.defenseControl:ClearAnchors()
    YPS.defenseControl:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, YPS.savedVars.defLeft, YPS.savedVars.defTop)
    YPS.defenseControl:SetScale(YPS.savedVars.scale)

    YPS.isLocked = YPS.savedVars.locked

    YPS.UpdateLockState()
    YPS.UpdateOpacity()
    YPS.UpdateLayout()
    YPS.InitializeSettings()
    YPS.UpdateEvents()
    YPS.UpdateDisplay()
end

function YPS.UpdateDisplay()
    local sv = YPS.savedVars
    if not sv then return false end

    local showDamage = sv.showDamage
    local showPE     = sv.showPE
    local showCC     = sv.showCC
    local showCD     = sv.showCD
    local powerActive = showDamage or showPE or showCC or showCD

    local showSR = sv.showSR
    local showPR = sv.showPR
    local showCR = sv.showCR
    local showBL = sv.showBL
    local defenseActive = showSR or showPR or showCR or showBL

    if not (powerActive or defenseActive) then
        return false
    end

    local didChange = false

    -- Offensive Power: lazy-fetch enabled stats and redraw only if offensive values changed
    if powerActive then
        local power = showDamage and GetPowerStat() or lastP
        local pe    = showPE and GetPenetrationStat() or lastPE
        local cc    = showCC and GetCritChanceStat() or lastC
        local cd    = showCD and GetCritDamageStat() or lastD

        if (showDamage and power ~= lastP) or
           (showPE and pe ~= lastPE) or
           (showCC and cc ~= lastC) or
           (showCD and cd ~= lastD) then
            didChange = true

            if showDamage then lastP = power end
            if showPE then lastPE = pe end
            if showCC then lastC = cc end
            if showCD then lastD = cd end

            if inCombat and sv.showPeaksOnHover then
                if showDamage and power > peaks.power then peaks.power = power end
                if showPE and pe > peaks.pe then peaks.pe = pe end
                if showCC and cc > peaks.cc then peaks.cc = cc end
                if showCD and cd > peaks.cd then peaks.cd = cd end
            end

            local count = 0

            if showDamage then
                local color = GetValueColor(power, sv.thresholdPower)
                count = count + 1
                valuesCache[count] = string_format("|c%s%d|r", color, power)
            end
            if showPE then
                local color = GetValueColor(pe, sv.thresholdPE)
                count = count + 1
                valuesCache[count] = string_format("|c%s%d|r", color, pe)
            end
            if showCC then
                local color = GetValueColor(cc, sv.thresholdCC)
                local formatStr = (cc >= 100) and "|c%s%d%%|r" or "|c%s%.1f%%|r"
                count = count + 1
                valuesCache[count] = string_format(formatStr, color, cc)
            end
            if showCD then
                local color = GetValueColor(cd, sv.thresholdCD)
                count = count + 1
                valuesCache[count] = string_format("|c%s%d%%|r", color, cd)
            end

            YPS.valuesLabel:SetText(table_concat(valuesCache, newline, 1, count))
        end
    end

    -- Defensive Power: lazy-fetch enabled stats and redraw only if defensive values changed
    if defenseActive then
        local sr = showSR and GetPlayerStat(STAT_SPELL_RESIST, STAT_BONUS_OPTION_APPLY_BONUS) or lastSR
        local pr = showPR and GetPlayerStat(STAT_PHYSICAL_RESIST, STAT_BONUS_OPTION_APPLY_BONUS) or lastPR
        local cr = showCR and GetPlayerStat(STAT_CRITICAL_RESISTANCE, STAT_BONUS_OPTION_APPLY_BONUS) or lastCR
        local bl = showBL and GetBlockMitigationStat() or lastBL

        if (showSR and sr ~= lastSR) or
           (showPR and pr ~= lastPR) or
           (showCR and cr ~= lastCR) or
           (showBL and bl ~= lastBL) then
            didChange = true

            if showSR then lastSR = sr end
            if showPR then lastPR = pr end
            if showCR then lastCR = cr end
            if showBL then lastBL = bl end

            if inCombat and sv.showDefPeaksOnHover then
                if showSR and sr > defPeaks.sr then defPeaks.sr = sr end
                if showPR and pr > defPeaks.pr then defPeaks.pr = pr end
                if showCR and cr > defPeaks.cr then defPeaks.cr = cr end
                if showBL and bl > defPeaks.bl then defPeaks.bl = bl end
            end

            local count = 0

            if showSR then
                local color = GetValueColor(sr, sv.thresholdSR)
                count = count + 1
                valuesCache[count] = string_format("|c%s%d|r", color, sr)
            end
            if showPR then
                local color = GetValueColor(pr, sv.thresholdPR)
                count = count + 1
                valuesCache[count] = string_format("|c%s%d|r", color, pr)
            end
            if showCR then
                local color = GetValueColor(cr, sv.thresholdCR)
                count = count + 1
                valuesCache[count] = string_format("|c%s%d|r", color, cr)
            end
            if showBL then
                local color = GetValueColor(bl, sv.thresholdBL)
                count = count + 1
                valuesCache[count] = string_format("|c%s%d%%|r", color, bl)
            end

            YPS.defValuesLabel:SetText(table_concat(valuesCache, newline, 1, count))
        end
    end

    return didChange
end

function YPS.InitializeSettings()
    local LAM = LibAddonMenu2
    if not LAM then return end

    local panelData = {
        type = "panel",
        name = "Yudo's Power Stats",
        displayName = "Yudo's Power Stats",
        author = "YudoAn",
        version = "1.6.3",
        website = "https://www.esoui.com/downloads/info4323-YudosPowerStats.html",
        registerForRefresh = true,
    }

    local optionsTable = {
        { type = "header", name = "Display Settings" },
        {
            type = "checkbox",
            name = "Lock UI",
            getFunc = function() return YPS.savedVars.locked end,
            setFunc = function(value)
                YPS.savedVars.locked = value
                YPS.isLocked = value
                YPS.UpdateLockState()
            end,
        },
        {
            type = "slider",
            name = "UI Scale",
            min = 0.5, max = 2.0, step = 0.1, decimals = 1,
            getFunc = function() return YPS.savedVars.scale end,
            setFunc = function(value)
                YPS.savedVars.scale = value
                YPS.control:SetScale(value)
                YPS.defenseControl:SetScale(value)
            end,
        },
        {
            type = "slider",
            name = "Opacity",
            min = 0, max = 100, step = 1,
            getFunc = function() return YPS.savedVars.opacity end,
            setFunc = function(value)
                YPS.savedVars.opacity = value
                YPS.UpdateOpacity()
            end,
        },
        {
            type = "submenu",
            name = "Offensive Power",
            controls = {
                {
                    type = "checkbox",
                    name = "Show Power",
                    getFunc = function() return YPS.savedVars.showDamage end,
                    setFunc = function(value)
                        YPS.savedVars.showDamage = value
                        if not value then peaks.power = 0 end
                        YPS.UpdateEvents()
                        YPS.UpdateLayout()
                        YPS.ForceUpdate()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Show Penetration",
                    getFunc = function() return YPS.savedVars.showPE end,
                    setFunc = function(value)
                        YPS.savedVars.showPE = value
                        if not value then peaks.pe = 0 end
                        YPS.UpdateEvents()
                        YPS.UpdateLayout()
                        YPS.ForceUpdate()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Show Crit Chance",
                    getFunc = function() return YPS.savedVars.showCC end,
                    setFunc = function(value)
                        YPS.savedVars.showCC = value
                        if not value then peaks.cc = 0 end
                        YPS.UpdateEvents()
                        YPS.UpdateLayout()
                        YPS.ForceUpdate()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Show Crit Damage",
                    getFunc = function() return YPS.savedVars.showCD end,
                    setFunc = function(value)
                        YPS.savedVars.showCD = value
                        if not value then peaks.cd = 0 end
                        YPS.UpdateEvents()
                        YPS.UpdateLayout()
                        YPS.ForceUpdate()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Show Peaks on Hover",
                    getFunc = function() return YPS.savedVars.showPeaksOnHover end,
                    setFunc = function(value)
                        YPS.savedVars.showPeaksOnHover = value
                        if not value then
                            ResetPowerPeaks()
                        elseif IsUnitInCombat("player") then
                            BaselinePowerPeaks(YPS.savedVars)
                        end
                        YPS.UpdateEvents()
                    end,
                    disabled = function() return not (YPS.savedVars.showDamage or YPS.savedVars.showPE or YPS.savedVars.showCC or YPS.savedVars.showCD) end,
                },
                {
                    type = "description",
                    text = "Crit Damage and Penetration values are based on direct bonuses applied to your character and exclude other conditional modifiers.",
                },
            },
        },
        {
            type = "submenu",
            name = "Offensive Thresholds",
            controls = {
                {
                    type = "description",
                    text = "Stats will turn Gold when reaching these values. Set to 0 to disable.",
                },
                {
                    type = "slider",
                    name = "Power Threshold",
                    min = 0, max = 15000, step = 100,
                    getFunc = function() return YPS.savedVars.thresholdPower end,
                    setFunc = function(value)
                        YPS.savedVars.thresholdPower = value
                        YPS.ForceUpdate()
                    end,
                },
                {
                    type = "slider",
                    name = "Penetration Threshold",
                    min = 0, max = 33100, step = 100,
                    getFunc = function() return YPS.savedVars.thresholdPE end,
                    setFunc = function(value)
                        YPS.savedVars.thresholdPE = value
                        YPS.ForceUpdate()
                    end,
                },
                {
                    type = "slider",
                    name = "Crit Chance Threshold",
                    min = 0, max = 100, step = 1,
                    getFunc = function() return YPS.savedVars.thresholdCC end,
                    setFunc = function(value)
                        YPS.savedVars.thresholdCC = value
                        YPS.ForceUpdate()
                    end,
                },
                {
                    type = "slider",
                    name = "Crit Damage Threshold",
                    min = 0, max = 155, step = 1,
                    getFunc = function() return YPS.savedVars.thresholdCD end,
                    setFunc = function(value)
                        YPS.savedVars.thresholdCD = value
                        YPS.ForceUpdate()
                    end,
                },
            },
        },
        {
            type = "submenu",
            name = "Defensive Power",
            controls = {
                {
                    type = "checkbox",
                    name = "Show Spell Resistance",
                    getFunc = function() return YPS.savedVars.showSR end,
                    setFunc = function(value)
                        YPS.savedVars.showSR = value
                        if not value then defPeaks.sr = 0 end
                        YPS.UpdateEvents()
                        YPS.UpdateLayout()
                        YPS.ForceUpdate()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Show Physical Resistance",
                    getFunc = function() return YPS.savedVars.showPR end,
                    setFunc = function(value)
                        YPS.savedVars.showPR = value
                        if not value then defPeaks.pr = 0 end
                        YPS.UpdateEvents()
                        YPS.UpdateLayout()
                        YPS.ForceUpdate()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Show Crit Resistance",
                    getFunc = function() return YPS.savedVars.showCR end,
                    setFunc = function(value)
                        YPS.savedVars.showCR = value
                        if not value then defPeaks.cr = 0 end
                        YPS.UpdateEvents()
                        YPS.UpdateLayout()
                        YPS.ForceUpdate()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Show Block Mitigation",
                    getFunc = function() return YPS.savedVars.showBL end,
                    setFunc = function(value)
                        YPS.savedVars.showBL = value
                        if not value then defPeaks.bl = 0 end
                        YPS.UpdateEvents()
                        YPS.UpdateLayout()
                        YPS.ForceUpdate()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Show Peaks on Hover",
                    getFunc = function() return YPS.savedVars.showDefPeaksOnHover end,
                    setFunc = function(value)
                        YPS.savedVars.showDefPeaksOnHover = value
                        if not value then
                            ResetDefensePeaks()
                        elseif IsUnitInCombat("player") then
                            BaselineDefensePeaks(YPS.savedVars)
                        end
                        YPS.UpdateEvents()
                    end,
                    disabled = function() return not (YPS.savedVars.showPR or YPS.savedVars.showSR or YPS.savedVars.showCR or YPS.savedVars.showBL) end,
                },
            },
        },
        {
            type = "submenu",
            name = "Defensive Thresholds",
            controls = {
                {
                    type = "description",
                    text = "Stats will turn Gold when reaching these values. Set to 0 to disable.",
                },
                {
                    type = "slider",
                    name = "Spell Resistance Threshold",
                    min = 0, max = 33100, step = 100,
                    getFunc = function() return YPS.savedVars.thresholdSR end,
                    setFunc = function(value)
                        YPS.savedVars.thresholdSR = value
                        YPS.ForceUpdate()
                    end,
                },
                {
                    type = "slider",
                    name = "Physical Resistance Threshold",
                    min = 0, max = 33100, step = 100,
                    getFunc = function() return YPS.savedVars.thresholdPR end,
                    setFunc = function(value)
                        YPS.savedVars.thresholdPR = value
                        YPS.ForceUpdate()
                    end,
                },
                {
                    type = "slider",
                    name = "Crit Resistance Threshold",
                    min = 0, max = 8250, step = 50,
                    getFunc = function() return YPS.savedVars.thresholdCR end,
                    setFunc = function(value)
                        YPS.savedVars.thresholdCR = value
                        YPS.ForceUpdate()
                    end,
                },
                {
                    type = "slider",
                    name = "Block Mitigation Threshold",
                    min = 0, max = 90, step = 1,
                    getFunc = function() return YPS.savedVars.thresholdBL end,
                    setFunc = function(value)
                        YPS.savedVars.thresholdBL = value
                        YPS.ForceUpdate()
                    end,
                },
            },
        },
    }

    local panel = LAM:RegisterAddonPanel(YPS_addonName .. "Options", panelData)
    LAM:RegisterOptionControls(YPS_addonName .. "Options", optionsTable)

    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(openedPanel)
        if openedPanel == panel then
            SCENE_MANAGER:GetScene("gameMenuInGame"):AddFragment(YPS.powerFragment)
            SCENE_MANAGER:GetScene("gameMenuInGame"):AddFragment(YPS.defFragment)
        end
    end)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function(closedPanel)
        if closedPanel == panel then
            SCENE_MANAGER:GetScene("gameMenuInGame"):RemoveFragment(YPS.powerFragment)
            SCENE_MANAGER:GetScene("gameMenuInGame"):RemoveFragment(YPS.defFragment)
        end
    end)
end

function YPS.UpdateLayout()
    local sv = YPS.savedVars
    if not sv then return end

    -- Power Stats Layout & Static Tags
    local powerActiveCount = 0
    if sv.showDamage then powerActiveCount = powerActiveCount + 1; tagsCache[powerActiveCount] = "PO" end
    if sv.showPE then powerActiveCount = powerActiveCount + 1; tagsCache[powerActiveCount] = "PE" end
    if sv.showCC then powerActiveCount = powerActiveCount + 1; tagsCache[powerActiveCount] = "CC" end
    if sv.showCD then powerActiveCount = powerActiveCount + 1; tagsCache[powerActiveCount] = "CD" end

    -- Use the Fragment system to handle visibility. This prevents the window
    -- from "flickering" back into existence when returning from menus if it's disabled.
    if YPS.powerFragment then
        YPS.powerFragment:SetHiddenForReason("Settings", powerActiveCount == 0)
    end
    if powerActiveCount > 0 then
        YPS.control:SetDimensions(88, 12 + (powerActiveCount * 22))
        YPS.tagsLabel:SetText(table_concat(tagsCache, newline, 1, powerActiveCount))
    end

    -- Defense Stats Layout & Static Tags
    local defenseActiveCount = 0
    if sv.showSR then defenseActiveCount = defenseActiveCount + 1; tagsCache[defenseActiveCount] = "SR" end
    if sv.showPR then defenseActiveCount = defenseActiveCount + 1; tagsCache[defenseActiveCount] = "PR" end
    if sv.showCR then defenseActiveCount = defenseActiveCount + 1; tagsCache[defenseActiveCount] = "CR" end
    if sv.showBL then defenseActiveCount = defenseActiveCount + 1; tagsCache[defenseActiveCount] = "BL" end

    if YPS.defFragment then
        YPS.defFragment:SetHiddenForReason("Settings", defenseActiveCount == 0)
    end
    if defenseActiveCount > 0 then
        YPS.defenseControl:SetDimensions(88, 12 + (defenseActiveCount * 22))
        YPS.defTagsLabel:SetText(table_concat(tagsCache, newline, 1, defenseActiveCount))
    end
end

function YPS.UpdateOpacity()
    YPS.bg:SetAlpha(YPS.savedVars.opacity / 100)
    YPS.defBg:SetAlpha(YPS.savedVars.opacity / 100)
end

function YPS.OnMoveStop(control)
    if control == YPS.control then
        YPS.savedVars.left = control:GetLeft()
        YPS.savedVars.top = control:GetTop()
    elseif control == YPS.defenseControl then
        YPS.savedVars.defLeft = control:GetLeft()
        YPS.savedVars.defTop = control:GetTop()
    end
end

function YPS.UpdateLockState()
    YPS.control:SetMovable(not YPS.isLocked)
    YPS.defenseControl:SetMovable(not YPS.isLocked)
    YPS.resizeHandle:SetHidden(YPS.isLocked)
    YPS.defResizeHandle:SetHidden(YPS.isLocked)
    YPS.savedVars.locked = YPS.isLocked
end

function YPS.OnResizeStart()
    if YPS.isLocked then return end
    local mouseX, _ = GetUIMousePosition()
    YPS.resizeStartX = mouseX
    YPS.resizeStartScale = YPS.control:GetScale()
    EVENT_MANAGER:RegisterForUpdate(YPS_addonName .. "Resize", 0, YPS.OnResizeUpdate)
    EVENT_MANAGER:RegisterForEvent(YPS_addonName .. "ResizeStop", EVENT_GLOBAL_MOUSE_UP, YPS.OnResizeStop)
end

function YPS.OnResizeUpdate()
    local mouseX, _ = GetUIMousePosition()
    local deltaX = mouseX - YPS.resizeStartX
    local startWidth = 88 * YPS.resizeStartScale
    local newWidth = startWidth + deltaX
    local newScale = zo_clamp(newWidth / 88, 0.5, 2.0)
    YPS.control:SetScale(newScale)
    YPS.defenseControl:SetScale(newScale)
end

function YPS.OnResizeStop()
    EVENT_MANAGER:UnregisterForUpdate(YPS_addonName .. "Resize")
    EVENT_MANAGER:UnregisterForEvent(YPS_addonName .. "ResizeStop", EVENT_GLOBAL_MOUSE_UP)
    YPS.savedVars.scale = YPS.control:GetScale()
end

-- This fires when the player is actually standing in the world
function YPS.OnPlayerActivated()
    -- Unregister immediately so zone changes don't re-run initialization
    EVENT_MANAGER:UnregisterForEvent(YPS_addonName, EVENT_PLAYER_ACTIVATED)

    if not YPS.isInitialized then
        YPS.isInitialized = true
        YPS.Initialize()
    end
end

-- This fires when the game loads your files into memory
function YPS.OnAddOnLoaded(_, loadedAddonName)
    -- Security check: only proceed if the addon being loaded is THIS one
    if loadedAddonName ~= YPS_addonName then return end

    -- Clean up the loader event
    EVENT_MANAGER:UnregisterForEvent(YPS_addonName, EVENT_ADD_ON_LOADED)

    -- Now that we know our files are loaded, wait for the player to be active
    EVENT_MANAGER:RegisterForEvent(YPS_addonName, EVENT_PLAYER_ACTIVATED, YPS.OnPlayerActivated)
end

-- The only global registration needed to kick things off
EVENT_MANAGER:RegisterForEvent(YPS_addonName, EVENT_ADD_ON_LOADED, YPS.OnAddOnLoaded)