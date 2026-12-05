-- Wait for the group to leave and restore the captured difficulty explicitly.
FastReset.ResetQueue={}
local Q=FastReset.ResetQueue
local state
local expectedChange
local lastObserved
local nextToken=0
local function now() return GetGameTimeMilliseconds() end
local function inside()
    return IsPlayerInRaid() or IsUnitInDungeon('player')
        or (IsPlayerInRaidStagingArea and IsPlayerInRaidStagingArea())
end
local function stop(ok,message)
    Q.lastMessage=message
    state=nil
    EVENT_MANAGER:UnregisterForUpdate('FastResetDifficulty')
    EVENT_MANAGER:UnregisterForUpdate('FastResetExitWatchdog')
    Q.ready=ok
    if FastReset.Share.RESETREADY then
        FastReset.Share.RESETREADY.VALUE=ok and 1 or 0
        if ok and FastReset.savedVariables.enabled and IsUnitGroupLeader('player') and IsUnitGrouped('player') then
            FastReset.Leader.StartSharingData()
        end
    end
    if message then d('[FastReset] '..message) end
end
local function waitFor(reason)
    if state.waitReason~=reason then
        state.waitReason=reason
        FastReset.debug('Reset wartet: '..reason)
    end
end
function Q.GetStatus()
    if state then return state.phase,state.waitReason or '' end
    return Q.ready and 'abgeschlossen' or (Q.ready==false and 'nicht abgeschlossen' or 'nicht gestartet'),Q.lastMessage or ''
end
function Q.Prepare()
    if state then return end
    Q.ready=false
    FastReset.Share.RESETREADY.VALUE=0
    nextToken=nextToken+1
    state={token=nextToken,phase='leaving',original=IsGroupUsingVeteranDifficulty(),started=now(),expires=now()+60000}
    Q.originalDifficulty=state.original
    lastObserved=state.original
    EVENT_MANAGER:RegisterForUpdate('FastResetExitWatchdog',250,function()
        if state and state.phase=='leaving' and now()>=state.expires then
            Q.CancelPending()
            d('[FastReset] Verlassen nicht abgeschlossen. Sperre aufgehoben; gemeinsamen Reset erneut starten.')
        end
    end)
end
function Q.CancelPending()
    if state and (state.phase=='leaving' or state.phase=='waiting' or state.phase=='manual') then
        EVENT_MANAGER:UnregisterForEvent(FastReset.name..'AutoResetInstance',EVENT_PLAYER_ACTIVATED)
        stop(false)
    end
end
-- A reset requested before leaving must not prevent the actual exit command.
-- Never interrupt a difficulty change or an active travel request.
function Q.RecoverBlockedExit()
    if not state or not inside() or FastReset.ExitRoute.IsBusy() then return end
    if state.phase=='waiting' or (state.phase=='leaving' and now()>= (state.departAt or (state.started+5000))) then
        Q.CancelPending()
        d('[FastReset] Alten wartenden Reset freigegeben. Verlassen kann erneut bestaetigt werden.')
    end
end
function Q.IsBusy() return state~=nil end
function Q.GetToken() return state and state.token end
function Q.CancelForGroupChange()
    Q.originalDifficulty=nil
    expectedChange=nil
    lastObserved=nil
    EVENT_MANAGER:UnregisterForEvent(FastReset.name..'AutoResetInstance',EVENT_PLAYER_ACTIVATED)
    if state then stop(false) end
end
local function requestDifficulty(value)
    expectedChange={value=value,expires=now()+5000}
    FastReset.debug('Reset fordert Schwierigkeit '..(value and 'Veteran' or 'Normal')..' an.')
    SetVeteranDifficulty(value)
end

function Q.OnDifficultyChanged()
    if not FastReset.savedVariables.enabled or not IsUnitGrouped('player') or not IsUnitGroupLeader('player') then return end
    local current=IsGroupUsingVeteranDifficulty()
    local automaticPhase=state and (state.phase=='flipping' or state.phase=='restoring')
    if expectedChange and current==expectedChange.value and (automaticPhase or now()<=expectedChange.expires) then
        lastObserved=current
        return
    end
    if current==lastObserved then return end
    lastObserved=current
    if not state and not FastReset.Leader.returnZone then return end
    local original=Q.originalDifficulty
    if state then original=state.original end
    if original==nil then return end
    expectedChange=nil
    EVENT_MANAGER:UnregisterForEvent(FastReset.name..'AutoResetInstance',EVENT_PLAYER_ACTIVATED)
    EVENT_MANAGER:UnregisterForUpdate('FastResetExitWatchdog')
    if state and state.phase=='manual' then
        state.settleAt=now()+2000
        state.expires=now()+30000
        return
    end
    nextToken=nextToken+1
    state={token=nextToken,phase='manual',original=original,settleAt=now()+2000,expires=now()+30000}
    Q.ready=false
    FastReset.Share.RESETREADY.VALUE=0
    FastReset.Share:TransmitData(true)
    d('[FastReset] Zusaetzlicher Schwierigkeitswechsel erkannt. Automatisches Umschalten pausiert; bitte urspruengliche Schwierigkeit wieder einstellen.')
    EVENT_MANAGER:RegisterForUpdate('FastResetDifficulty',250,function()
        if not state then return end
        if not IsUnitGrouped('player') or not IsUnitGroupLeader('player') then stop(false); return end
        if now()>=state.expires then
            stop(false,'Manueller Wechsel nicht abgeschlossen. Automatische Rueckreise gestoppt; Schwierigkeit pruefen.')
            return
        end
        if now()>=state.settleAt and IsGroupUsingVeteranDifficulty()==state.original
            and not inside() and not IsAnyGroupMemberInDungeon() and not IsUnitInCombat('player') then
            stop(true,'Urspruengliche Schwierigkeit bestaetigt. Rueckreise wieder freigegeben.')
        end
    end)
end
function Q.ExpectDeparture(delay)
    if state and state.phase=='leaving' then
        state.departAt=now()+delay+2000
        state.expires=math.max(state.expires,state.departAt+30000)
    end
end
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
        local current=IsGroupUsingVeteranDifficulty()
        -- A server acknowledgment may arrive during a loading screen. Honor
        -- an observed completion before deciding that its timer has expired.
        if state.phase=='restoring' and state.sawChange and current==state.original then stop(true); return end
        if now()>state.expires and not (state.phase=='flipping' and current~=state.original) then
            stop(false,'Reset nicht bestaetigt: '..(state.waitReason or state.phase)..'. Schwierigkeit und Instanz bitte pruefen.'); return
        end
        if state.phase=='waiting' then
            if inside() then waitFor('Leader noch in Instanz/Stagingbereich'); return end
            if IsAnyGroupMemberInDungeon() then waitFor('ESO meldet noch ein Gruppenmitglied in einer Instanz'); return end
            if IsUnitInCombat('player') then waitFor('Leader noch im Kampf'); return end
            if CanPlayerChangeGroupDifficulty then
                local allowed,reason=CanPlayerChangeGroupDifficulty()
                if not allowed then
                    local text=reason~=nil and GetString('SI_GROUPDIFFICULTYCHANGEREASON',reason) or 'kein Sperrgrund geliefert'
                    waitFor('ESO-Sperre: '..tostring(text)); return
                end
            end
            state.waitReason=nil
            state.phase='flipping'; state.restoreAt=now()+1000; state.expires=now()+12000
            requestDifficulty(not state.original)
        elseif state.phase=='flipping' then
            if current~=state.original then
                state.sawChange=true
                lastObserved=current
            end
            -- Do not overwrite an unacknowledged flip on a slow server.
            if not state.sawChange then return end
            if now()<state.restoreAt then return end
            state.phase='restoring'; state.retryAt=now()+2000; state.expires=now()+12000
            requestDifficulty(state.original)
        else
            if current~=state.original then state.sawChange=true end
            if state.sawChange and current==state.original then stop(true); return end
            if now()>=state.retryAt then state.retryAt=now()+2000; requestDifficulty(state.original) end
        end
    end)
end
