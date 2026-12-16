TacticalDisplay = TacticalDisplay or {}
TacticalDisplay.Data = TacticalDisplay.Data or {}
TacticalDisplay.Data.Shield = TacticalDisplay.Data.Shield or {}
local _Shield = TacticalDisplay.Data.Shield
-------------------------------------------------------------------------------
-- Watch shielded damage events
--
-- Buffer those damages for pairing (pulling) later by damage event handlers
-------------------------------------------------------------------------------

local _HIDDEN_TARGET_NAMES = TacticalDisplay.Base.HIDDEN_TARGET_NAMES
local _LogDebug = TacticalDisplay.Utilities.LogDebug

local _debugLog -- boolean
local _testMode -- include monsters

local SHIELD_ACTION_RESULTS = {
    ACTION_RESULT_DAMAGE_SHIELDED,
}

-- use very short buffer to avoid matching excluded DoTs and excluded damage abilities that are absorbed by shields.
local SHIELD_BUFFER_DURATION_MS = 20

local _damageShieldBuffer = {} -- list of { timeMs, sourceUnitId, targetUnitId, hitValue }

-------------------------------------------------------------------------------

function _Shield.PullShieldedDamage(timeMs, sourceUnitId, targetUnitId)
    local totalDamage = 0
    local numPulled = 0
    for i = #_damageShieldBuffer, 1, -1 do
        local shieldTimeMs, shieldSourceUnitId, shieldTargetUnitId, shieldDamage = unpack(_damageShieldBuffer[i])
        if shieldSourceUnitId == sourceUnitId
            and shieldTargetUnitId == targetUnitId
            and timeMs - shieldTimeMs <= SHIELD_BUFFER_DURATION_MS
        then
            table.remove(_damageShieldBuffer, i)
            totalDamage = totalDamage + shieldDamage
            numPulled = numPulled + 1
        end
    end
    if numPulled > 0 and _debugLog then
        _LogDebug(string.format("Pulled shield damage at %d: num %d, total %d; remain: %d",
            timeMs, numPulled, totalDamage, #_damageShieldBuffer))
    end
    return totalDamage
end

local function PushShieldedDamage(timeMs, sourceUnitId, targetUnitId, hitValue)
    _damageShieldBuffer[#_damageShieldBuffer + 1] = { timeMs, sourceUnitId, targetUnitId, hitValue }

    if _debugLog then
        _LogDebug(string.format("Buffer shield damage at %d, from %d, to %d, damage %d; buffer %d",
            timeMs, sourceUnitId, targetUnitId, hitValue, #_damageShieldBuffer))
    end
end

local function ExpireShieldedDamage()
    local numExpired = 0
    local clockTimeMs = GetGameTimeMilliseconds()
    for i = #_damageShieldBuffer, 1, -1 do
        local shieldTimeMs, _, _, _ = unpack(_damageShieldBuffer[i])
        if clockTimeMs - shieldTimeMs > SHIELD_BUFFER_DURATION_MS then
            table.remove(_damageShieldBuffer, i)
            numExpired = numExpired + 1
        end
    end
    if numExpired > 0 and _debugLog then
        _LogDebug(string.format("Expired shield damage: num %d; remain: %d",
            numExpired, #_damageShieldBuffer))
    end
end

local function OnShieldCombatEvent(
    eventCode,
    result,
    isError,
    abilityName,
    abilityGraphic,
    abilityActionSlotType,
    sourceName,
    sourceType,
    targetName,
    targetType,
    hitValue,
    powerType,
    damageType,
    log,
    sourceUnitId,
    targetUnitId,
    abilityId,
    overflow
)
    if (targetType == COMBAT_UNIT_TYPE_PLAYER and sourceType == COMBAT_UNIT_TYPE_PLAYER)
        or not targetName or targetName == "" then
        return
    end

    if not _testMode and sourceType ~= COMBAT_UNIT_TYPE_OTHER and targetType ~= COMBAT_UNIT_TYPE_OTHER then
        return
    end

    if hitValue == 0 then
        return
    end

    if _HIDDEN_TARGET_NAMES[sourceName] or _HIDDEN_TARGET_NAMES[targetName] then
        return
    end

    local timeMs = GetGameTimeMilliseconds()
    PushShieldedDamage(timeMs, sourceUnitId, targetUnitId, hitValue)
end

function _Shield.ShieldEventHandlers()
    local handlers = {}
    for _, actionResult in ipairs(SHIELD_ACTION_RESULTS) do
        handlers[actionResult] = {
            OnShieldCombatEvent,
            OnShieldCombatEvent,
        }
    end
    return handlers
end

-------------------------------------------------------------------------------

function _Shield.Initialize(savedVars, debug)
    _debugLog = debug
end

local UPDATE_CLEANUP_NAME = "TacticalDisplay_Data_ExpireShieldDamage"
local UPDATE_CLEANUP_INTERVAL_MS = 1000

function _Shield.Enable()
    EVENT_MANAGER:RegisterForUpdate(UPDATE_CLEANUP_NAME, UPDATE_CLEANUP_INTERVAL_MS, ExpireShieldedDamage)
end

function _Shield.Disable()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE_CLEANUP_NAME)
end

function _Shield.UpdateParameters(debug, testMode)
    _debugLog = debug
    _testMode = testMode
end
