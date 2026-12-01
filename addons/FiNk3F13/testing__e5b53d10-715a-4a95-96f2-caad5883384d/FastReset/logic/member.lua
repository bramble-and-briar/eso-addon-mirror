FastReset = FastReset or {}
FastReset.Member = FastReset.Member or {}

local function watchLeaderDeparture()
    FastReset.Member.manualReturn=false
    FastReset.Member.sawLeaderOutside=false
    FastReset.Share.INNEWTRIAL.VALUE=0
    FastReset.Share.RESETREADY.VALUE=0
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

local function findReturnTarget()
    local leader=GetGroupLeaderUnitTag()
    if not leader then return end
    local function inRaid(tag)
        if GetUnitWorldPosition then
            local zoneId=GetUnitWorldPosition(tag)
            if zoneId and zoneId>0 then return zoneId==FastReset.ZoneID,true end
        end
        local index=GetUnitZoneIndex(tag)
        if index and index>0 and FastReset.ZoneID and FastReset.ZoneID>0 then
            return GetZoneId(index)==FastReset.ZoneID,true
        end
        return false,false
    end
    local resetReady=FastReset.Share.RESETREADY.VALUE==1
    local leaderInside,leaderKnown=inRaid(leader)
    if (leaderInside and (FastReset.Member.sawLeaderOutside or resetReady or FastReset.Member.manualReturn))
        or (not leaderKnown and FastReset.Share.INNEWTRIAL.VALUE==1) then
        return leader,GetUnitDisplayName(leader),true
    end
    if not (resetReady or FastReset.Member.manualReturn) then return end
    for i=1,GetGroupSize() do
        local tag=GetGroupUnitTagByIndex(i)
        if tag and IsUnitPlayer(tag) and (not IsUnitOnline or IsUnitOnline(tag)) and inRaid(tag) then
            local name=GetUnitDisplayName(tag)
            if name and name~='' and name~=GetDisplayName()
                and (not CanJumpToGroupMember or CanJumpToGroupMember(tag)) then
                return tag,name,false
            end
        end
    end
    -- Nobody has to enter first: after reset completion (or an individual
    -- manual exit), use the same saved entrance as the leader's return route.
    local info=FastReset.global.ZoneInfo[FastReset.ZoneID]
    if info and info.nodeIndex then
        local _,name=GetFastTravelNodeInfo(info.nodeIndex)
        if type(name)~='string' or name=='' then name=info.longName or 'Gespeicherte Instanz' end
        return 'saved-instance',FastReset.util.filterName(name),false,info.nodeIndex
    end
    if not FastReset.Member.missingReturnNode then
        FastReset.Member.missingReturnNode=true
        FastReset.debug('Kein gespeicherter Instanzeingang bekannt. Bitte einmal manuell reinreisen; andere Mitglieder koennen dann folgen.')
    end
end

local function checkForPortInReceived()
    if GetZoneId(GetUnitZoneIndex("player")) == FastReset.ZoneID then
        --FastReset.debug("in same zone as leader. skipping port")
        EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. "LeaderInTrial")
        EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. 'LeaderLocation')
        FastReset.Share.INNEWTRIAL.VALUE = 0
        FastReset.ZoneID = -1
        FastReset.Member.returnState='bereits in der Instanz'
        return
    end

    if FastReset.savedVariables.autoPortToUltiHouseEnabled then
        local current,needed=FastReset.util.getUltimateTarget()
        if not needed or current<needed then FastReset.Member.returnState='wartet auf eigene Ulti'; return end
    end

    local target,name,isLeader,nodeIndex=findReturnTarget()
    if not target then
        FastReset.Member.returnState=(FastReset.Share.RESETREADY.VALUE~=1 and not FastReset.Member.manualReturn)
            and 'wartet auf Reset-Bestaetigung' or 'kein Reiseziel verfuegbar'
        return
    end

    -- Following can be detected locally even when the broadcast was missed
    -- during a loading screen or the leader entered manually.
    if IsUnitDeadOrReincarnating and IsUnitDeadOrReincarnating('player') then FastReset.Member.returnState='Spieler noch tot'; return end
    if IsUnitInCombat('player') then FastReset.Member.returnState='Spieler noch im Kampf'; return end
    if not FastReset.savedVariables.speedyMode and FastReset.platform.IsPending() then
        FastReset.Member.returnState='wartet auf anderen FastReset-Dialog'
        return
    end

    EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. "LeaderInTrial")
    EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. 'LeaderLocation')
    if FastReset.savedVariables.speedyMode then
        FastReset.Member.returnState='Reise angefordert'
        FastReset.debug('Mitglied: Schnelle Rueckreise AN. Automatische Reise zu '..tostring(name)..'.')
        if nodeIndex then
            if not FastReset.Shared.FastTravelBackToTrial(true) then FastReset.Member.returnState='automatische Instanzreise nicht verfuegbar' end
        elseif isLeader then JumpToGroupLeader() else JumpToGroupMember(name) end
        return
    end
    FastReset.Member.returnState='Bestaetigung angefordert'
    FastReset.debug('Mitglied: Schnelle Rueckreise AUS. Bestaetigung fuer '..tostring(name)..'.')
    local shown=FastReset.platform.Confirm(
        'Rueckreise in die Instanz',
        'Zu '..tostring(name)..' in die Instanz reisen?',
        function()
            if FastReset.savedVariables.autoPortToUltiHouseEnabled then
                local current,needed=FastReset.util.getUltimateTarget()
                if not needed or current<needed then
                    FastReset.debug('Ulti noch nicht bereit. Rueckreise wartet weiter.')
                    FastReset.Member.PortBack()
                    return
                end
            end
            local currentTarget,currentName,currentIsLeader,currentNode=findReturnTarget()
            if currentTarget~=target or currentName~=name or currentNode~=nodeIndex then
                FastReset.debug('Reiseziel hat sich geaendert. Warte auf ein verfuegbares Gruppenmitglied.')
                FastReset.Member.PortBack()
                return
            end
            FastReset.Member.returnState='Reise angefordert'
            if currentNode then FastReset.Shared.FastTravelBackToTrial(true,true)
            elseif currentIsLeader then JumpToGroupLeader() else JumpToGroupMember(name) end
            FastReset.ZoneID = -1
        end,function() FastReset.Member.returnState='Bestaetigung abgebrochen oder abgelaufen' end,300000)
    if not shown then FastReset.Member.PortBack() end
end

function FastReset.Member.PortBack()
    FastReset.Member.returnState='Reiseziel wird geprueft'
    FastReset.Member.missingReturnNode=false
    local deadline=GetGameTimeMilliseconds()+300000
    EVENT_MANAGER:RegisterForUpdate(FastReset.name .. "LeaderInTrial", 100, function()
        if GetGameTimeMilliseconds()>deadline or not FastReset.savedVariables.enabled then
            FastReset.Member.returnState='Rueckreise abgebrochen/abgelaufen'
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
    FastReset.Member.manualReturn=true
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
