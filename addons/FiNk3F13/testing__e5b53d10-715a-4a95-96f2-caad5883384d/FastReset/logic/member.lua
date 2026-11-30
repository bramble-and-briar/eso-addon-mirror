FastReset = FastReset or {}
FastReset.Member = FastReset.Member or {}

local function watchLeaderDeparture()
    FastReset.Member.sawLeaderOutside=false
    FastReset.Share.INNEWTRIAL.VALUE=0
    local deadline=GetGameTimeMilliseconds()+300000
    EVENT_MANAGER:RegisterForUpdate(FastReset.name..'LeaderLocation',250,function()
        if not FastReset.savedVariables.enabled or GetGameTimeMilliseconds()>deadline then
            EVENT_MANAGER:UnregisterForUpdate(FastReset.name..'LeaderLocation'); return
        end
        local leader=GetGroupLeaderUnitTag()
        local index=leader and GetUnitZoneIndex(leader)
        local zone=index and index>0 and GetZoneId(index)
        if zone and zone>0 and zone~=FastReset.ZoneID then FastReset.Member.sawLeaderOutside=true end
    end)
end

local function checkForPortInReceived()
    if GetZoneId(GetUnitZoneIndex("player")) == FastReset.ZoneID then
        --FastReset.debug("in same zone as leader. skipping port")
        EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. "LeaderInTrial")
        EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. 'LeaderLocation')
        FastReset.Share.INNEWTRIAL.VALUE = 0
        FastReset.ZoneID = -1
        return
    end

    if FastReset.savedVariables.autoPortToUltiHouseEnabled then
        local current,needed=FastReset.util.getUltimateTarget()
        if not needed or current<needed then return end
    end

    local leader=GetGroupLeaderUnitTag()
    if not leader then return end
    local leaderZoneIndex=GetUnitZoneIndex(leader)
    local leaderInRaid=leaderZoneIndex and leaderZoneIndex>0
        and FastReset.ZoneID and FastReset.ZoneID>0
        and GetZoneId(leaderZoneIndex)==FastReset.ZoneID
    if not (leaderInRaid and FastReset.Member.sawLeaderOutside) and FastReset.Share.INNEWTRIAL.VALUE == 0 then return end

    -- Following can be detected locally even when the broadcast was missed
    -- during a loading screen or the leader entered manually.
    if IsUnitDeadOrReincarnating and IsUnitDeadOrReincarnating('player') then return end
    if IsUnitInCombat('player') then return end

    EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. "LeaderInTrial")
    EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. 'LeaderLocation')
    if FastReset.savedVariables.speedyMode then
        FastReset.debug('Leader wieder im Raid. Reise zum Gruppenleiter angefordert.')
        JumpToGroupLeader()
        return
    end
    FastReset.platform.Confirm(
        GetString(FASTRESET_DIALOG_PORT_TO_LEADER_TITLE),
        GetString(FASTRESET_DIALOG_PORT_TO_LEADER_TEXT),
        function()
            if FastReset.savedVariables.autoPortToUltiHouseEnabled then
                local current,needed=FastReset.util.getUltimateTarget()
                if not needed or current<needed then
                    FastReset.debug('Ulti noch nicht bereit. Rueckreise wartet weiter.')
                    FastReset.Member.PortBack()
                    return
                end
            end
            JumpToGroupLeader()
            FastReset.ZoneID = -1
        end)
end

function FastReset.Member.PortBack()
    local deadline=GetGameTimeMilliseconds()+300000
    EVENT_MANAGER:RegisterForUpdate(FastReset.name .. "LeaderInTrial", 100, function()
        if GetGameTimeMilliseconds()>deadline or not FastReset.savedVariables.enabled then
            EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. 'LeaderInTrial')
            EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. 'LeaderLocation'); return
        end
        checkForPortInReceived()
    end)
end

local function exitAndPrepare()
    FastReset.Member.exitRequested=FastReset.ExitRoute.Begin()
end

function FastReset.Member.PrepareManualReturn(origin)
    FastReset.ZoneID=origin
    watchLeaderDeparture()
    -- A manually exiting member can rejoin the existing instance; the leader
    -- need not leave and reset it first.
    FastReset.Member.sawLeaderOutside=true
    FastReset.debug('Selbststaendiges Verlassen erkannt. Rueckreise zum Leader wird vorbereitet.')
    FastReset.Shared.PrepareForNextTrial(false)
end

function FastReset.Member.KickRecieved()
    if FastReset.ExitRoute.IsBusy() then FastReset.debug('Verlassen-Signal: eigene Reise laeuft bereits.'); return end
    -- check if player is really in an instance
    if not CanExitInstanceImmediately() then FastReset.debug('Verlassen-Signal: ESO erlaubt das sofortige Verlassen gerade nicht.'); return end

    FastReset.ZoneID = GetZoneId(GetUnitZoneIndex("player"))
    watchLeaderDeparture()

    if FastReset.savedVariables.confirmExit then
        FastReset.platform.Confirm(
                GetString(FASTRESET_DIALOG_EXIT_INSTANCE_TITLE),
                GetString(FASTRESET_DIALOG_EXIT_INSTANCE_TEXT),
                exitAndPrepare)
    else
        exitAndPrepare()
    end
end
