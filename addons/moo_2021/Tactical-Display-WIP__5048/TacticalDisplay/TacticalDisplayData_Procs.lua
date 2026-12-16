TacticalDisplay = TacticalDisplay or {}
TacticalDisplay.Data = TacticalDisplay.Data or {}
TacticalDisplay.Data.Procs = TacticalDisplay.Data.Procs or {}
local _Procs = TacticalDisplay.Data.Procs
-------------------------------------------------------------------------------
-- Track opponent procs
--
-- opponent = {
--     buffs = {}, -- [abilityName] = {def, numProc, updatedMs}
-- }
-------------------------------------------------------------------------------

local _SIGNATURE_PROCS = TacticalDisplay.Base.SIGNATURE_PROCS
local _LogDebug = TacticalDisplay.Utilities.LogDebug

local _debugLog                  -- boolean

local REFILL_PROCS_INTERVAL = 60 -- how long to reset opponent procs after re-encounter

-------------------------------------------------------------------------------

local function GetCurrentNumProc(procDef, proc, nowMs)
    if proc.updatedMs then
        local delta = procDef.procRate * (nowMs - proc.updatedMs) / 1000
        return zo_clamp(proc.numProc + delta, 0, procDef.maxProcs)
    else
        return procDef.maxProcs
    end
end

function _Procs.ClearOpponentProcs(opponent)
    opponent.procs = {}
end

function _Procs.DoOpponentProcsTick(opponent, nowMs)
    local changed = false

    for name, proc in pairs(opponent.procs) do
        local nextNumProc = GetCurrentNumProc(proc.def, proc, nowMs)
        if zo_floor(nextNumProc) ~= zo_floor(proc.numProc) then
            changed = true
            if _debugLog then
                _LogDebug(string.format("proc %s filling on %s at %d, next %d",
                    name, opponent.name, nowMs, nextNumProc))
            end
        end
        proc.numProc = nextNumProc
        proc.updatedMs = nowMs
    end

    return changed
end

function _Procs.RefillOpponentProcs(opponent, now, sourceAbilities)
    if opponent.lastSeen + REFILL_PROCS_INTERVAL > now then
        return
    end

    local nowMs = GetGameTimeMilliseconds()
    for mainAbilityId in pairs(sourceAbilities) do
        local procDef = _SIGNATURE_PROCS[mainAbilityId]
        if procDef then
            opponent.procs[procDef.name] = {
                def = procDef,
                numProc = procDef.maxProcs,
                updatedMs = nowMs,
            }
        end
    end
end

-- Returns procUpdated
function _Procs.UpdateOpponentProc(opponent, mainAbilityId, nowMs)
    local procDef = _SIGNATURE_PROCS[mainAbilityId]
    if not procDef then
        return false
    end

    local ongoingProc = opponent.procs[procDef.name]
    if not ongoingProc then
        ongoingProc = { def = procDef }
        opponent.procs[procDef.name] = ongoingProc
    end

    local previousNumProc = GetCurrentNumProc(procDef, ongoingProc, nowMs)
    ongoingProc.numProc = zo_clamp(previousNumProc - 1, 0, procDef.maxProcs)
    ongoingProc.updatedMs = nowMs
    if _debugLog then
        _LogDebug(string.format("proc %s fired from %s at %d, remain %d",
            procDef.name, opponent.name, nowMs, ongoingProc.numProc))
    end
    return true
end

-------------------------------------------------------------------------------

function _Procs.Initialize(savedVars, debug)
    _debugLog = debug
end

function _Procs.Enable()
end

function _Procs.Disable()
end

function _Procs.UpdateParameters(debug)
    _debugLog = debug
end
