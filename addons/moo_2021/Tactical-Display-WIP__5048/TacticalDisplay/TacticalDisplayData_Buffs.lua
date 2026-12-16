TacticalDisplay = TacticalDisplay or {}
TacticalDisplay.Data = TacticalDisplay.Data or {}
TacticalDisplay.Data.Buffs = TacticalDisplay.Data.Buffs or {}
local _Buffs = TacticalDisplay.Data.Buffs
-------------------------------------------------------------------------------
-- Track opponent buffs
--
-- opponent = {
--     buffs = {}, -- [abilityName] = {activeStartMs, activeEndMs}
-- }
-------------------------------------------------------------------------------

local _SIGNATURE_BUFFS = TacticalDisplay.Base.SIGNATURE_BUFFS
local _LogDebug = TacticalDisplay.Utilities.LogDebug

local _debugLog -- boolean

-------------------------------------------------------------------------------

function _Buffs.ClearOpponentBuffs(opponent)
    opponent.buffs = {}
end

function _Buffs.DoOpponentBuffsTick(opponent, timeMs)
    local changed = false

    for name, buff in pairs(opponent.buffs) do
        if buff.activeEndMs < timeMs then
            opponent.buffs[name] = nil
            changed = true
            if _debugLog then
                _LogDebug(string.format("expire buff %s on %s at %d", name, opponent.name, timeMs))
            end
        end
    end

    return changed
end

-- Returns buffUpdated
function _Buffs.UpdateOpponentBuff(opponent, mainAbilityId, timeMs)
    local buffDef = _SIGNATURE_BUFFS[mainAbilityId]
    if not buffDef then
        return false
    end

    local ongoingBuff = opponent.buffs[buffDef.name]
    if not ongoingBuff then
        ongoingBuff = { def = buffDef }
        opponent.buffs[buffDef.name] = ongoingBuff
    end

    -- not handling overlap - shouldn't be possible with current signature abilities
    if ongoingBuff.activeEndMs == nil
        or ongoingBuff.activeEndMs < timeMs then
        ongoingBuff.activeStartMs = timeMs
        ongoingBuff.activeEndMs = timeMs + buffDef.duration * 1000
        if _debugLog then
            _LogDebug(string.format("add buff %s on %s at %d", buffDef.name, opponent.name, timeMs))
        end
        return true
    else
        return false
    end
end

-------------------------------------------------------------------------------

function _Buffs.Initialize(savedVars, debug)
    _debugLog = debug
end

function _Buffs.Enable()
end

function _Buffs.Disable()
end

function _Buffs.UpdateParameters(debug)
    _debugLog = debug
end
