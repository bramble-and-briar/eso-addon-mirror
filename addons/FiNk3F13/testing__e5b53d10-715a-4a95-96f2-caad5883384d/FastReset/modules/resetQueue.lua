-- Wait for the group to leave and restore the captured difficulty explicitly.
FastReset.ResetQueue={}
local Q=FastReset.ResetQueue
local state
local function now() return GetGameTimeMilliseconds() end
local function inside()
    return IsPlayerInRaid() or IsUnitInDungeon('player')
        or (IsPlayerInRaidStagingArea and IsPlayerInRaidStagingArea())
end
local function stop(ok,message)
    state=nil
    EVENT_MANAGER:UnregisterForUpdate('FastResetDifficulty')
    EVENT_MANAGER:UnregisterForUpdate('FastResetExitWatchdog')
    Q.ready=ok
    if message then d('[FastReset] '..message) end
end
function Q.Prepare()
    if state then return end
    Q.ready=false
    state={phase='leaving',original=IsGroupUsingVeteranDifficulty(),started=now(),expires=now()+60000}
    EVENT_MANAGER:RegisterForUpdate('FastResetExitWatchdog',250,function()
        if state and state.phase=='leaving' and now()>=state.expires then
            Q.CancelPending()
            d('[FastReset] Verlassen nicht abgeschlossen. Sperre aufgehoben; gemeinsamen Reset erneut starten.')
        end
    end)
end
function Q.CancelPending()
    if state and (state.phase=='leaving' or state.phase=='waiting') then
        EVENT_MANAGER:UnregisterForEvent(FastReset.name..'AutoResetInstance',EVENT_PLAYER_ACTIVATED)
        stop(false)
    end
end
-- A reset requested before leaving must not prevent the actual exit command.
-- Never interrupt a difficulty change or an active travel request.
function Q.RecoverBlockedExit()
    if not state or not inside() or FastReset.ExitRoute.IsBusy() then return end
    if state.phase=='waiting' or (state.phase=='leaving' and now()-state.started>=5000) then
        Q.CancelPending()
        d('[FastReset] Alten wartenden Reset freigegeben. Verlassen kann erneut bestaetigt werden.')
    end
end
function Q.IsBusy() return state~=nil end
function Q.Start()
    if not IsUnitGroupLeader('player') then return end
    if state and state.phase~='leaving' then return end
    if not state then Q.Prepare() end
    state.phase='waiting'
    EVENT_MANAGER:UnregisterForUpdate('FastResetExitWatchdog')
    state.expires=now()+60000
    EVENT_MANAGER:RegisterForUpdate('FastResetDifficulty',250,function()
        if not state then return end
        if not IsUnitGroupLeader('player') or not IsUnitGrouped('player') then
            stop(false,'Lead/Gruppe geaendert. Schwierigkeit vor dem naechsten Versuch pruefen.'); return
        end
        if now()>state.expires then stop(false,'Reset nicht bestaetigt. Schwierigkeit und Instanz bitte manuell pruefen.'); return end
        local current=IsGroupUsingVeteranDifficulty()
        if state.phase=='waiting' then
            if inside() or IsAnyGroupMemberInDungeon() or IsUnitInCombat('player') then return end
            if IsGroupModificationAvailable and not IsGroupModificationAvailable() then return end
            state.phase='flipping'; state.restoreAt=now()+1000; state.expires=now()+12000
            SetVeteranDifficulty(not state.original)
        elseif state.phase=='flipping' then
            if current~=state.original then state.sawChange=true end
            if now()<state.restoreAt then return end
            state.phase='restoring'; state.retryAt=now()+2000
            SetVeteranDifficulty(state.original)
        else
            if current~=state.original then state.sawChange=true end
            if state.sawChange and current==state.original then stop(true); return end
            if now()>=state.retryAt then state.retryAt=now()+2000; SetVeteranDifficulty(state.original) end
        end
    end)
end
