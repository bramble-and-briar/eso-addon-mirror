TacticalDisplay = TacticalDisplay or {}
TacticalDisplay.Data = TacticalDisplay.Data or {}
local _Data = TacticalDisplay.Data

local _HIDDEN_TARGET_NAMES = TacticalDisplay.Base.HIDDEN_TARGET_NAMES
local _HIDDEN_ABILITIES = TacticalDisplay.Base.HIDDEN_ABILITIES
local _TRACKED_DOT_ABILITIES = TacticalDisplay.Base.TRACKED_DOT_ABILITIES

local _ClearOpponentBuffs = TacticalDisplay.Data.Buffs.ClearOpponentBuffs
local _DoOpponentBuffsTick = TacticalDisplay.Data.Buffs.DoOpponentBuffsTick

local _EnsureOpponentDamages = TacticalDisplay.Data.Damages.EnsureOpponentDamages
local _UpdateOpponentDamages = TacticalDisplay.Data.Damages.UpdateOpponentDamages

local _UpdateOpponentMitigation = TacticalDisplay.Data.Mitigation.UpdateOpponentMitigation

local _ClearOpponentProcs = TacticalDisplay.Data.Procs.ClearOpponentProcs
local _DoOpponentProcsTick = TacticalDisplay.Data.Procs.DoOpponentProcsTick
local _RefillOpponentProcs = TacticalDisplay.Data.Procs.RefillOpponentProcs

local _ShieldEventHandlers = TacticalDisplay.Data.Shield.ShieldEventHandlers
local _PullShieldedDamage = TacticalDisplay.Data.Shield.PullShieldedDamage

local _EnsureOpponentSignature = TacticalDisplay.Data.Signature.EnsureOpponentSignature
local _UpdateOpponentSignature = TacticalDisplay.Data.Signature.UpdateOpponentSignature

local _IsTableEmpty = TacticalDisplay.Utilities.IsTableEmpty
local _InvokeCallbackList = TacticalDisplay.Utilities.InvokeCallbackList
local _GetAbilityIconCached = TacticalDisplay.Utilities.GetAbilityIconCached
local _LogError = TacticalDisplay.Utilities.LogError
local _LogDebug = TacticalDisplay.Utilities.LogDebug

local _debugLog               -- boolean
local _minDamage              -- skip tracking if lower than this
local _testMode               -- include monsters and mark all their attacks as signature
local _opponentTable          -- [source_or_target] = opponent data, see GetOrCreateOpponent()
local _onOpponentUpdated = {} -- [caller_id] = func callback(opponent, activate or deactivate)

local DAMAGE_ACTION_RESULTS = {
    [ACTION_RESULT_DAMAGE] = true,
    [ACTION_RESULT_CRITICAL_DAMAGE] = true,
    -- ACTION_RESULT_REFLECTED_DAMAGE, -- FIXME: how to handle this??
    [ACTION_RESULT_BLOCKED_DAMAGE] = true,
}

local KILLING_ACTION_RESULTS = {
    [ACTION_RESULT_KILLING_BLOW] = true,
    [ACTION_RESULT_DIED] = true,
    [ACTION_RESULT_DIED_XP] = true,
}

local DOT_ACTION_RESULTS = {
    [ACTION_RESULT_DOT_TICK] = true,
    [ACTION_RESULT_DOT_TICK_CRITICAL] = true,
}

local BLOCKED_ACTION_RESULTS = {
    [ACTION_RESULT_BLOCKED_DAMAGE] = true,
}

local CRITICAL_ACTION_RESULTS = {
    [ACTION_RESULT_CRITICAL_DAMAGE] = true,
    [ACTION_RESULT_DOT_TICK_CRITICAL] = true,
}

-------------------------------------------------------------------------------
-- Opponent updates
-------------------------------------------------------------------------------

local function GetOrCreateOpponent(key)
    local opponent = _opponentTable[key]
    if opponent then
        return opponent
    end

    opponent = {
        name = key,
        lastSeen = 0,
        lastDied = 0,
        lastDealtAttack = {
            abilityId = 0,
            abilityIcon = nil,
            abilityName = nil,
            damage = 0,
            isCritical = false,
            isBlocked = false,
            isShielded = false,
            sessionTimeMs = nil,
            updatedSignature = false, -- Data.Signature
            updatedBuff = false,      -- Data.Buffs
            updatedProc = false,      -- Data.Procs
        },
        -- Data.Damages module
        damages = nil,
        peakDps = 0,
        -- Data.Mitigation module
        lastMitigation = 0,
        -- Data.Buffs module
        buffs = {}, -- [abilityName] = {activeStartMs, activeEndMs}
        -- Data.Procs module
        procs = {}, -- [abilityName] = {def, numProc, updatedMs}
        -- Data.Signature module
        numAttacks = 0,
        signature = {}, -- [mainAbilityId] = {abilityName, abilityIcon, lastUsed}
    }
    _EnsureOpponentSignature(opponent)
    _EnsureOpponentDamages(opponent)
    _ClearOpponentBuffs(opponent)
    _ClearOpponentProcs(opponent)

    _opponentTable[key] = opponent
    return opponent
end

local function ResetOpponentSession(opponent)
    if opponent.lastDealtAttack then
        opponent.lastDealtAttack.sessionTimeMs = nil
    else
        opponent.lastDealtAttack = {
            abilityId = 0,
            abilityIcon = nil,
            abilityName = nil,
            damage = 0,
            isCritical = false,
            isBlocked = false,
            isShielded = false,
            sessionTimeMs = nil,
            updatedSignature = false,
            updatedBuff = false,
            updatedProc = false,
        }
    end
    opponent.lastSeen = opponent.lastSeen or 0
    opponent.lastDied = opponent.lastDied or 0
    _EnsureOpponentSignature(opponent)
    _EnsureOpponentDamages(opponent)
    _ClearOpponentBuffs(opponent)
    _ClearOpponentProcs(opponent)
end

local function DoOpponentTimeTick(opponent, timeMs)
    local changed = false
    if _DoOpponentBuffsTick(opponent, timeMs) then
        changed = true
    end
    if _DoOpponentProcsTick(opponent, timeMs) then
        changed = true
    end
    return changed
end

-------------------------------------------------------------------------------
-- Combat events
-------------------------------------------------------------------------------

local function OnIncomingCombatEvent(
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
        or not targetName or targetName == ""
        or not abilityName or abilityName == "" then
        return
    end

    if not _testMode and sourceType ~= COMBAT_UNIT_TYPE_OTHER then
        return
    end

    if _HIDDEN_TARGET_NAMES[sourceName] then
        return
    end

    local sessionTimeMs = GetGameTimeMilliseconds()
    local shieldedDamage = _PullShieldedDamage(sessionTimeMs, sourceUnitId, targetUnitId)
    local totalDamage = hitValue + overflow + shieldedDamage
    if totalDamage == 0 then
        if _debugLog then
            _LogDebug(string.format("Exclude zero incoming damage from [%s]: %d %s: %d %d %d",
                sourceName, abilityId, abilityName,
                result, sourceUnitId, targetUnitId))
        end
        return
    elseif totalDamage < _minDamage then
        return
    end

    local isBlocked = BLOCKED_ACTION_RESULTS[result]
    local isCritical = CRITICAL_ACTION_RESULTS[result]
    local isDoT = DOT_ACTION_RESULTS[result]
    local hideAttack = _HIDDEN_ABILITIES[abilityId] ~= nil
        or (isDoT and not _TRACKED_DOT_ABILITIES[abilityId])

    local opponentKey = zo_strformat(SI_UNIT_NAME, sourceName)
    local opponent = GetOrCreateOpponent(opponentKey)

    if not hideAttack then
        local timestamp = GetTimeStamp()
        _RefillOpponentProcs(opponent, timestamp, opponent.signature)
        opponent.lastSeen = timestamp

        local lastDealtAttack = opponent.lastDealtAttack
        if lastDealtAttack.abilityName == abilityName
            and lastDealtAttack.sessionTimeMs ~= nil
            and lastDealtAttack.sessionTimeMs <= sessionTimeMs
            and lastDealtAttack.sessionTimeMs >= sessionTimeMs - 100 then
            lastDealtAttack.abilityId = abilityId -- could be different id with the same name
            lastDealtAttack.abilityIcon = _GetAbilityIconCached(abilityId) or lastDealtAttack.abilityIcon
            lastDealtAttack.damage = lastDealtAttack.damage + totalDamage
        else
            lastDealtAttack.abilityId = abilityId
            lastDealtAttack.abilityName = abilityName
            lastDealtAttack.abilityIcon = _GetAbilityIconCached(abilityId)
            lastDealtAttack.damage = totalDamage
        end
        lastDealtAttack.isCritical = isCritical
        lastDealtAttack.isBlocked = isBlocked
        lastDealtAttack.isShielded = shieldedDamage > 0
        lastDealtAttack.sessionTimeMs = sessionTimeMs

        lastDealtAttack.updatedSignature, lastDealtAttack.updatedBuff, lastDealtAttack.updatedProc =
            _UpdateOpponentSignature(opponent, sourceType == COMBAT_UNIT_TYPE_NONE)
    end

    if not isBlocked and _IsTableEmpty(opponent.buffs) then
        _UpdateOpponentDamages(opponent, totalDamage, sessionTimeMs, not isDoT)
    end

    if not hideAttack then
        if _debugLog then
            _LogDebug(string.format("Incoming from [%s]: %d %s, %d+%d+%d %s: %d %d(%d) %d(%d)",
                opponentKey, abilityId, abilityName,
                hitValue, overflow, shieldedDamage,
                (isCritical and "C" or "") .. (isBlocked and "B" or ""),
                result, sourceUnitId, sourceType, targetUnitId, targetType))
        end
        _InvokeCallbackList(_onOpponentUpdated, opponent, true)
    end
end

local function OnOutgoingCombatEvent(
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
        or not targetName or targetName == ""
        or not abilityName or abilityName == "" then
        return
    end

    if not _testMode and targetType ~= COMBAT_UNIT_TYPE_OTHER then
        return
    end

    if _HIDDEN_TARGET_NAMES[targetName] then
        return
    end

    local shieldedDamage = _PullShieldedDamage(GetGameTimeMilliseconds(), sourceUnitId, targetUnitId)
    local totalDamage = hitValue + overflow + shieldedDamage
    if totalDamage == 0 then
        if _debugLog then
            _LogDebug(string.format("Exclude zero outgoing damage from [%s]: %d %s: %d %d %d",
                sourceName, abilityId, abilityName,
                result, sourceUnitId, targetUnitId))
        end
        return
    elseif totalDamage < _minDamage then
        return
    end

    if _HIDDEN_ABILITIES[abilityId] ~= nil then
        -- There is no use of outgoing damage except calculating mitigation
        return
    end

    local isBlocked = BLOCKED_ACTION_RESULTS[result]
    local isCritical = CRITICAL_ACTION_RESULTS[result]

    local opponentKey = zo_strformat(SI_UNIT_NAME, targetName)
    local opponent = GetOrCreateOpponent(opponentKey)

    local timestamp = GetTimeStamp()
    _RefillOpponentProcs(opponent, timestamp, opponent.signature)
    opponent.lastSeen = timestamp

    if not isBlocked
        and not isCritical
        and shieldedDamage == 0
        and overflow == 0 then
        _UpdateOpponentMitigation(opponent, abilityId, abilityName, totalDamage)
    end

    if _debugLog then
        _LogDebug(string.format("Outgoing to [%s]: %d %s, %d+%d+%d %s(%d%%): %d %d(%d) %d(%d)",
            opponentKey, abilityId, abilityName,
            hitValue, overflow, shieldedDamage,
            (isCritical and "C" or "") .. (isBlocked and "B" or ""),
            opponent.lastMitigation,
            result, sourceUnitId, sourceType, targetUnitId, targetType))
    end

    _InvokeCallbackList(_onOpponentUpdated, opponent, true)
end

local function OnOutgoingKillingEvent(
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
        or not targetName or targetName == ""
        or not abilityName or abilityName == "" then
        return
    end

    if not _testMode and targetType ~= COMBAT_UNIT_TYPE_OTHER then
        return
    end

    if _HIDDEN_TARGET_NAMES[targetName] then
        return
    end

    local opponentKey = zo_strformat(SI_UNIT_NAME, targetName)
    local opponent = GetOrCreateOpponent(opponentKey)
    opponent.lastDied = GetTimeStamp()
    _ClearOpponentBuffs(opponent)
    _ClearOpponentProcs(opponent)

    if _debugLog then
        _LogDebug(string.format("Killed [%s]: %d %s", opponentKey, abilityId, abilityName))
    end

    _InvokeCallbackList(_onOpponentUpdated, opponent, false)
end

-------------------------------------------------------------------------------
-- Combat event registrations
-------------------------------------------------------------------------------

local INCOMING_COMBAT_EVENT_PREFIX = "TacticalDisplay_Data_Combat_In_"
local OUTGOING_COMBAT_EVENT_PREFIX = "TacticalDisplay_Data_Combat_Out_"

local _combatEventRegistrations = {}

local function RegisterForCombatEvents()
    local handlers = {}
    for actionResult, callbackPair in pairs(_ShieldEventHandlers()) do
        handlers[actionResult] = callbackPair
    end
    for actionResult in pairs(DAMAGE_ACTION_RESULTS) do
        handlers[actionResult] = { OnIncomingCombatEvent, OnOutgoingCombatEvent }
    end
    for actionResult in pairs(DOT_ACTION_RESULTS) do
        handlers[actionResult] = { OnIncomingCombatEvent, nil }
    end
    for actionResult in pairs(KILLING_ACTION_RESULTS) do
        handlers[actionResult] = { nil, OnOutgoingKillingEvent }
    end

    for actionResult, callbackPair in pairs(handlers) do
        local onIncoming, onOutgoing = unpack(callbackPair)

        if onIncoming then
            local inReg = INCOMING_COMBAT_EVENT_PREFIX .. tostring(actionResult)
            EVENT_MANAGER:RegisterForEvent(inReg, EVENT_COMBAT_EVENT, onIncoming)
            if not EVENT_MANAGER:AddFilterForEvent(
                    inReg, EVENT_COMBAT_EVENT,
                    REGISTER_FILTER_IS_ERROR, false,
                    ---@diagnostic disable-next-line: redundant-parameter
                    REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
                    ---@diagnostic disable-next-line: redundant-parameter
                    REGISTER_FILTER_COMBAT_RESULT, actionResult
                ) then
                _LogError(string.format("Failed to apply filter for %s", inReg))
            end
            _combatEventRegistrations[#_combatEventRegistrations + 1] = inReg
        end

        if onOutgoing then
            local outReg = OUTGOING_COMBAT_EVENT_PREFIX .. tostring(actionResult)
            EVENT_MANAGER:RegisterForEvent(outReg, EVENT_COMBAT_EVENT, onOutgoing)
            if not EVENT_MANAGER:AddFilterForEvent(
                    outReg, EVENT_COMBAT_EVENT,
                    REGISTER_FILTER_IS_ERROR, false,
                    ---@diagnostic disable-next-line: redundant-parameter
                    REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
                    ---@diagnostic disable-next-line: redundant-parameter
                    REGISTER_FILTER_COMBAT_RESULT, actionResult
                ) then
                _LogError(string.format("Failed to apply filter for %s", outReg))
            end
            _combatEventRegistrations[#_combatEventRegistrations + 1] = outReg
        end
    end

    if _debugLog then
        _LogDebug(string.format("Made %d combat event registrations", #_combatEventRegistrations))
    end
end

local function UnregisterForCombatEvents()
    if _debugLog then
        _LogDebug(string.format("Unregistering %d combat event registrations", #_combatEventRegistrations))
    end

    for i = #_combatEventRegistrations, 1, -1 do
        EVENT_MANAGER:UnregisterForEvent(_combatEventRegistrations[i], EVENT_COMBAT_EVENT)
        table.remove(_combatEventRegistrations, i)
    end
end

-------------------------------------------------------------------------------
-- Public functions
-------------------------------------------------------------------------------

_Data.DoOpponentTimeTick = DoOpponentTimeTick
_Data.OnOpponentUpdated = _onOpponentUpdated

function _Data.Initialize(savedVars, debug)
    _debugLog = debug

    local serverName = GetWorldName()
    savedVars.data = savedVars.data or {}
    savedVars.data[serverName] = savedVars.data[serverName] or {}
    savedVars.data[serverName].opponentTable = savedVars.data[serverName].opponentTable or {}

    _opponentTable = savedVars.data[serverName].opponentTable
    _Data.OpponentTable = _opponentTable

    _Data.Buffs.Initialize(savedVars, debug)
    _Data.Damages.Initialize(savedVars, debug)
    _Data.Mitigation.Initialize(savedVars, debug)
    _Data.Procs.Initialize(savedVars, debug)
    _Data.Shield.Initialize(savedVars, debug)
    _Data.Signature.Initialize(savedVars, debug)

    for _, opponent in pairs(_opponentTable) do
        ResetOpponentSession(opponent)
    end
end

local _enabled = false

function _Data.Enable()
    if _enabled then
        return
    end
    RegisterForCombatEvents()
    _Data.Buffs.Enable()
    _Data.Damages.Enable()
    _Data.Mitigation.Enable()
    _Data.Procs.Enable()
    _Data.Shield.Enable()
    _Data.Signature.Enable()
    _enabled = true
end

function _Data.Disable()
    if not _enabled then
        return
    end
    UnregisterForCombatEvents()
    _Data.Buffs.Disable()
    _Data.Damages.Disable()
    _Data.Mitigation.Disable()
    _Data.Procs.Disable()
    _Data.Shield.Disable()
    _Data.Signature.Disable()
    _enabled = false
end

function _Data.UpdateParameters(debug, minDamage, testMode, signatureTTL)
    _debugLog = debug
    _minDamage = minDamage
    _testMode = testMode

    _Data.Buffs.UpdateParameters(debug)
    _Data.Damages.UpdateParameters(debug)
    _Data.Mitigation.UpdateParameters(debug)
    _Data.Procs.UpdateParameters(debug)
    _Data.Shield.UpdateParameters(debug, testMode)
    _Data.Signature.UpdateParameters(debug, testMode, signatureTTL)
end
