TacticalDisplay = TacticalDisplay or {}
TacticalDisplay.Utilities = TacticalDisplay.Utilities or {}
local _Utilities = TacticalDisplay.Utilities

-------------------------------------------------------------------------------
-- Basics
-------------------------------------------------------------------------------

function _Utilities.IsTableEmpty(tbl)
    return next(tbl) == nil
end

function _Utilities.ClearTable(tbl)
    for key in pairs(tbl) do
        tbl[key] = nil
    end
end

function _Utilities.CopyTable(orig)
    local copy = {}
    for k, v in pairs(orig) do
        copy[k] = v
    end
    return copy
end

function _Utilities.CountTable(tbl)
    local count = 0
    for _ in pairs(tbl) do
        count = count + 1
    end
    return count
end

function _Utilities.FillDefaults(tbl, defaults)
    for key, value in pairs(defaults) do
        if tbl[key] == nil then
            tbl[key] = value
        end
    end
end

function _Utilities.SortedKeys(tbl)
    local keyTable = {}
    for key in pairs(tbl) do
        keyTable[#keyTable + 1] = key
    end
    table.sort(keyTable)
    return keyTable
end

-------------------------------------------------------------------------------
-- Callbacks
-------------------------------------------------------------------------------

function _Utilities.InvokeCallbackList(callbackList, ...)
    for _, callback in pairs(callbackList) do
        if callback then
            callback(...)
        end
    end
end

-------------------------------------------------------------------------------
-- ESO UI
-------------------------------------------------------------------------------

local _abilityIconCache = {}

function _Utilities.GetAbilityIconCached(abilityId)
    if not abilityId or abilityId == 0 then
        return nil
    end

    local icon = _abilityIconCache[abilityId]
    if icon == nil then
        icon = GetAbilityIcon(abilityId) or false
        _abilityIconCache[abilityId] = icon
    end
    return icon or nil
end

-------------------------------------------------------------------------------
-- Logging
-------------------------------------------------------------------------------

local ON_PLAYER_ACTIVATED_NAME = "TacticalDisplay_Utilities_OnPlayerActivated"

local _isActivated = false
local _startupLogs = {}

local function Log(msg)
    if _isActivated then
        d(msg)
    else
        _startupLogs[#_startupLogs + 1] = msg
    end
end

local function OnPlayerActivated(eventCode)
    EVENT_MANAGER:UnregisterForEvent(ON_PLAYER_ACTIVATED_NAME, EVENT_PLAYER_ACTIVATED)
    _isActivated = true

    for i = 1, #_startupLogs do
        d(_startupLogs[i])
    end
    _startupLogs = {}
end

function _Utilities.LogDebug(message)
    Log("[TacticalDisplay] |cCCCCCC" .. string.format(" %d: ", GetGameTimeMilliseconds()) .. message .. "|r")
end

function _Utilities.LogInfo(message)
    Log("[TacticalDisplay] |cFFFFCC" .. string.format(" %d: ", GetGameTimeMilliseconds()) .. message .. "|r")
end

function _Utilities.LogError(message)
    Log("[TacticalDisplay] |cFF3030" .. string.format(" %d: ", GetGameTimeMilliseconds()) .. message .. "|r")
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------

function _Utilities.SlideWindowAverage(sample, window, cap)
    while #window >= cap do
        table.remove(window, #window)
    end

    table.insert(window, 1, sample)

    local total = 0
    for _, v in ipairs(window) do
        total = total + v
    end

    return math.floor(total / #window + 0.5)
end

-------------------------------------------------------------------------------
-- Init
-------------------------------------------------------------------------------

function _Utilities.Initialize(savedVars, debug)
    EVENT_MANAGER:RegisterForEvent(ON_PLAYER_ACTIVATED_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end
