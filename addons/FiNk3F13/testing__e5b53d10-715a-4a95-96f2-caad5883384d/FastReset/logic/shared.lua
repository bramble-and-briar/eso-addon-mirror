FastReset = FastReset or {}
FastReset.Shared = FastReset.Shared or {}
FastReset.Shared.needUltiPreperation = false

local function leaderIdentity(tag)
    tag=tag or GetGroupLeaderUnitTag()
    if not tag then return nil end
    local name=GetUnitDisplayName(tag)
    return name and name~='' and name or tag
end
local knownLeader
local knownLeaderRole
local previousInstanceZone
local wasGrouped


function FastReset.Shared.DisableAllListeners()
    FastReset.Member.returnState='kein aktiver Rueckreiseauftrag'
    FastReset.Member.manualReturn=false
    FastReset.Share.RESETREADY.VALUE=0
    FastReset.Member.exitRequested=false
    FastReset.Shared.generation=(FastReset.Shared.generation or 0)+1
    EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. "UltiHouseTravel")
    FastReset.ExitRoute.Cancel()
    FastReset.platform.CancelPending()
    EVENT_MANAGER:UnregisterForUpdate(FastReset.name..'WaitReset')
    FastReset.Shared.needUltiPreperation=false
    -- TODO: rework to fit new Names etc
    EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "KickRecieved", EVENT_PLAYER_ACTIVATED)
    EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "DeathDetection", EVENT_UNIT_DEATH_STATE_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "InNewTrial", EVENT_PLAYER_ACTIVATED)
    EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "AutoResetInstance", EVENT_PLAYER_ACTIVATED)
    EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "RefillUltimate", EVENT_PLAYER_ACTIVATED)
    EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "setLastZone", EVENT_ZONE_CHANGED)
    EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. "LeaderInTrial")
    EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. "LeaderLocation")
    EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. "UltiRecharge")
    EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. "ReadyForPortBack")
end

function FastReset.trackLastZone(bool)
    if type(bool) ~= "boolean" then return end
    if bool then
        -- better safe than sorry ;-)
        EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "setLastZone", EVENT_ZONE_CHANGED)
        EVENT_MANAGER:RegisterForEvent(FastReset.name .. "setLastZone", EVENT_ZONE_CHANGED, FastReset.setLastZone)
        FastReset.debug(FASTRESTE_PORTBACK_ENABLED)
        return
    else
        EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "setLastZone", EVENT_ZONE_CHANGED)
        FastReset.debug(FASTRESTE_PORTBACK_DISABLED)
        return
    end
end

function FastReset.portToLastValidZone()
    if FastReset.ZoneID == -1 then
        FastReset.debug(FASTRESET_ERROR_NO_TRIAL_SET)
        return
    end

    local info=FastReset.global.ZoneInfo[FastReset.ZoneID]
    if not info then FastReset.debug('Raid-Reiseziel unbekannt. Bitte manuell zum Raid oder Gruppenleiter reisen.'); return false end
    local nodeIndex = info.nodeIndex
    local _, name = GetFastTravelNodeInfo(nodeIndex)

    ZO_Dialogs_ShowPlatformDialog("RECALL_CONFIRM", {nodeIndex = nodeIndex}, {mainTextParams = {FastReset.util.filterName(name)}})
end

function FastReset.setLastZone(_, _, _, zoneID, _)
    -- zoneID = GetZoneId(GetUnitZone("player"))
    -- only set zone if its registered in the global ZoneInfo table
    for key, _ in pairs(FastReset.global.ZoneInfo) do
        if zoneID == key then
            FastReset.ZoneID = zoneID
            return
        end
    end
end

-- port to ulti house
function FastReset.Shared.PortToUltiHouse(automatic)
    if automatic==true then
        local current,needed=FastReset.util.getUltimateTarget()
        if not needed then
            FastReset.debug('Hausreise wartet: Ulti-Werte noch nicht verfuegbar.')
            return false
        end
        if needed and current>=needed then
            FastReset.debug('Hausreise uebersprungen: Ulti '..tostring(current)..' / '..tostring(needed)..'.')
            return false
        end
        FastReset.debug('Hausreise angefordert bei Ulti '..tostring(current)..' / '..tostring(needed or 'unbekannt')..'.')
    end
    local playerName = FastReset.savedVariables.ultiHouse.playerName
    local id = FastReset.savedVariables.ultiHouse.id

    if playerName ~= nil and playerName ~= "" then
        if type(id)=="number" and id > 0 then
            if playerName == GetDisplayName() or playerName == nil then
                RequestJumpToHouse(id)
            else
                JumpToSpecificHouse(playerName, id)
            end
        else
            JumpToHouse(playerName)
        end
        -- maybe more debug? d("teleporting to XXX's ulti-house")
    else
        FastReset.debug(FASTRESET_ERROR_NOHOUSEDEFINED)
    end
end

function FastReset.Shared.FastTravelBackToTrial(automatic,alreadyConfirmed)
    local info=FastReset.global.ZoneInfo[FastReset.ZoneID]
    if not info then FastReset.debug('Raid-Reiseziel unbekannt. Bitte manuell zum Raid oder Gruppenleiter reisen.'); return false end
    local nodeIndex = info.nodeIndex
    local _, name = GetFastTravelNodeInfo(nodeIndex)

    if automatic==true then
        if type(FastTravelToNode)=='function' then
            FastTravelToNode(nodeIndex)
            return true
        end
        if not alreadyConfirmed then
            d('[FastReset] Automatische Rueckreise nicht verfuegbar: ESO stellt die direkte Instanzreise nicht bereit. Bitte manuell reisen. Keine automatische Bestaetigung eingeblendet.')
            return false
        end
    end

    ZO_Dialogs_ShowPlatformDialog("RECALL_CONFIRM", {nodeIndex = nodeIndex}, {mainTextParams = {FastReset.util.filterName(name)}})
    return true
end

local function startUltiCheck()
    EVENT_MANAGER:RegisterForUpdate(FastReset.name .. "UltiRecharge", 100, function()
        if not FastReset.savedVariables.autoPortToUltiHouseEnabled then
            EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. "UltiRecharge")
            FastReset.Shared.needUltiPreperation=false
            return
        end
        local current,needed=FastReset.util.getUltimateTarget()
        if needed and current >= needed then
            local mode=FastReset.savedVariables.autoPortToUltiHouseWithMaxUltimate and 'Ulti-Ziel erreicht' or 'Faehigkeit bereit'
            FastReset.debug('Ulti '..tostring(current)..' / '..tostring(needed)..' - '..mode..'. Rueckreise bereit.')
            EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. "UltiRecharge")
            FastReset.Shared.needUltiPreperation = false
        end
    end)
end

local function prepareForUlti()
    if not FastReset.savedVariables.autoPortToUltiHouseEnabled then return false end
    local current,needed=FastReset.util.getUltimateTarget()
    -- The direct option controls the route only, never an unnecessary house trip.
    if needed and current>=needed then return false end
    local house=FastReset.savedVariables.ultiHouse or {}
    if not house.playerName or house.playerName=='' or not house.id or house.id<=0 then
        d('[FastReset] Kein Ulti-Haus gespeichert. Haus betreten und in den Einstellungen speichern.')
        startUltiCheck()
        return true
    end
    -- A jump request may be refused while dead, in combat, or still loading.
    -- Observe arrival, but issue only one house request for this preparation.
    local travelName=FastReset.name..'UltiHouseTravel'
    local deadline=GetGameTimeMilliseconds()+30000
    local requestAt=GetGameTimeMilliseconds()+1000
    local attempted=false
    FastReset.debug('Ulti-Haus-Reise vorbereitet. Bei Tod/Kampf wird auf Reisefaehigkeit gewartet.')
    local function stopTravel()
        EVENT_MANAGER:UnregisterForUpdate(travelName)
        EVENT_MANAGER:UnregisterForEvent(FastReset.name..'RefillUltimate',EVENT_PLAYER_ACTIVATED)
    end
    local function checkTravel()
        if not FastReset.savedVariables.enabled or not FastReset.savedVariables.autoPortToUltiHouseEnabled then
            stopTravel()
            FastReset.Shared.needUltiPreperation=false
            return
        end
        if GetCurrentZoneHouseId()==house.id and GetCurrentHouseOwner()==house.playerName then
            stopTravel()
            startUltiCheck()
            return
        end
        local current,needed=FastReset.util.getUltimateTarget()
        if needed and current>=needed then
            stopTravel()
            FastReset.Shared.needUltiPreperation=false
            FastReset.debug('Hausreise uebersprungen: Ulti inzwischen '..tostring(current)..' / '..tostring(needed)..'.')
            return
        end
        local now=GetGameTimeMilliseconds()
        if now>=deadline then
            stopTravel()
            startUltiCheck()
            d('[FastReset] Ulti-Haus nicht erreicht. Bitte selbst zum Haus reisen; Rueckreise wartet weiter auf deine Ulti.')
            return
        end
        if not needed then return end
        local dead=(IsUnitDeadOrReincarnating and IsUnitDeadOrReincarnating('player'))
            or (IsUnitDead and IsUnitDead('player'))
        if not attempted and now>=requestAt and not dead and not IsUnitInCombat('player') then
            attempted=true
            FastReset.Shared.PortToUltiHouse(true)
        end
    end
    EVENT_MANAGER:RegisterForEvent(FastReset.name..'RefillUltimate',EVENT_PLAYER_ACTIVATED,checkTravel)
    EVENT_MANAGER:RegisterForUpdate(travelName,250,checkTravel)
    return true
end

local function portInNextTrial()
    local type = {}
    if IsUnitGroupLeader("player") then
        type = FastReset.Leader
    else
        type = FastReset.Member
    end

    type.PortBack()
end

function FastReset.Shared.PrepareForNextTrial(alreadyInHouse,houseAlreadyAttempted)
    FastReset.Shared.needUltiPreperation=false
    if alreadyInHouse or (houseAlreadyAttempted and FastReset.savedVariables.autoPortToUltiHouseEnabled) then
        FastReset.Shared.needUltiPreperation=true
        startUltiCheck()
        if not alreadyInHouse then
            FastReset.debug('Hausreise bereits einmal angefordert. Keine automatische Wiederholung; bei Bedarf manuell zum Haus reisen.')
        end
    else
        FastReset.Shared.needUltiPreperation=prepareForUlti()
    end
    
    local deadline=GetGameTimeMilliseconds()+300000
    EVENT_MANAGER:RegisterForUpdate(FastReset.name .. "ReadyForPortBack", 100, function()
        if not FastReset.savedVariables.enabled or GetGameTimeMilliseconds()>deadline then
            EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. 'ReadyForPortBack')
            EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. 'UltiHouseTravel')
            EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. 'UltiRecharge')
            EVENT_MANAGER:UnregisterForEvent(FastReset.name .. 'RefillUltimate',EVENT_PLAYER_ACTIVATED)
            FastReset.Shared.needUltiPreperation=false
            d('[FastReset] Rueckreise nach 5 Minuten beendet; bitte manuell reisen.')
            return
        end
        if not FastReset.Shared.needUltiPreperation then
            EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. "ReadyForPortBack")
            portInNextTrial()
        end
    end)
end

-- reset everything and start the death detection
local function onTrialStart(_, trialName, _)
    -- A group-wide notification must not reset a member still outside/refilling.
    if not IsPlayerInRaid() and not IsUnitInDungeon('player') then return end
    if FastReset.ExitRoute.IsBusy() or FastReset.ResetQueue.IsBusy() or FastReset.Shared.needUltiPreperation then return end
    local leaderReturned=IsUnitGroupLeader('player') and FastReset.ResetQueue.ready
        and (FastReset.Share.INNEWTRIAL.VALUE==1 or FastReset.Leader.returnZone==GetZoneId(GetUnitZoneIndex('player')))
    FastReset.Shared.DisableAllListeners()

    FastReset.TrialName = trialName

    if not IsUnitGrouped("player") then
        FastReset.debug(GetString(FASTRESET_ERROR_NOT_IN_GROUP))
        FastReset.debug(GetString(FASTRESET_ERROR_DEATHDETECTION_NOT_STARTED))
        return
    end
    -- check if everyone is in zone
    local zoneIndex = GetUnitZoneIndex("player")
    FastReset.Leader.deadPlayers={}

	-- Cycle through group and check if they are in the same zone
	for i=1, GetGroupSize(), 1 do
        if GetUnitZoneIndex(GetGroupUnitTagByIndex(i)) ~= zoneIndex then
            FastReset.debug(GetString(FASTRESET_ERROR_NOT_IN_SAME_ZONE))
        end
	end

    FastReset.ZoneID = GetZoneId(zoneIndex)

    FastReset.Share.EXITINSTANCE.VALUE = 0
    FastReset.Share.INNEWTRIAL.VALUE = leaderReturned and 1 or 0
    FastReset.Share.RESETREADY.VALUE = leaderReturned and 1 or 0
    FastReset.Share.DEATHCOUNT.VALUE = 0

    if IsUnitGroupLeader("player") then
        --FastReset.Leader.resetSharedValues()
        FastReset.Leader.StartDeathdetection()
        FastReset.Leader.StartSharingData()
    end

    FastReset.debug(GetString(FASTRESET_TRIALSTARTED))
end


local function leaderUpdate(_, leaderTag)
    if not IsUnitGrouped('player') then return end
    local isLeader=IsUnitGroupLeader('player')
    local identity=isLeader and leaderIdentity('player') or leaderIdentity(leaderTag)
    if identity and identity==knownLeader and knownLeaderRole==isLeader then return end
    knownLeader=identity
    knownLeaderRole=isLeader
    -- The old leader must stop every phase, including an in-flight difficulty
    -- change; it must never restore a mode after leadership moved elsewhere.
    FastReset.ResetQueue.CancelForGroupChange()
    FastReset.Shared.DisableAllListeners()
    FastReset.Leader.returnZone=nil
    FastReset.Share.INNEWTRIAL.VALUE=0
    if FastReset.savedVariables.saveLastPosition then FastReset.trackLastZone(true) end
    FastReset.debug("leader changed")

    if not isLeader then
        EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "DeathDetection", EVENT_UNIT_DEATH_STATE_CHANGED)
        FastReset.Leader.StopSharingData()
        return
    end

    if IsPlayerInRaid() or IsUnitInDungeon("player") then
        FastReset.ZoneID=GetZoneId(GetUnitZoneIndex('player'))
        FastReset.Share.DEATHCOUNT.VALUE=0
        FastReset.Leader.StartDeathdetection()
    end

    FastReset.Leader.StartSharingData()
end

local function groupMemberLeftUpdate()
    if not IsUnitGrouped("player") then
        if not wasGrouped then return end
        wasGrouped=false
        FastReset.ResetQueue.CancelForGroupChange()
        FastReset.Shared.DisableAllListeners()
        FastReset.Leader.StopSharingData()
        FastReset.Leader.returnZone=nil
        FastReset.ZoneID=-1
        FastReset.Share.INNEWTRIAL.VALUE=0
        FastReset.Share.RESETREADY.VALUE=0
        FastReset.Share.DEATHCOUNT.VALUE=0
        FastReset.Leader.deadPlayers={}
        knownLeader=nil
        knownLeaderRole=false
        previousInstanceZone=nil
        FastReset.debug('Gruppe verlassen. FastReset bleibt AN und wartet auf die naechste Gruppe.')
    elseif not wasGrouped then
        FastReset.enable()
    else
        local isLeader=IsUnitGroupLeader('player')
        local identity=isLeader and leaderIdentity('player') or leaderIdentity()
        if knownLeaderRole~=isLeader or (identity and identity~=knownLeader) then
            leaderUpdate(nil,GetGroupLeaderUnitTag())
        end
    end
end

-- enable fastreset listener
local function activateInCurrentInstance()
    if not FastReset.savedVariables.enabled or not IsUnitGrouped('player') then return end
    local inside=IsPlayerInRaid() or IsUnitInDungeon('player')
    local origin=previousInstanceZone
    previousInstanceZone=inside and GetZoneId(GetUnitZoneIndex('player')) or nil
    if not IsUnitGroupLeader('player') then
        local requested=FastReset.Member.exitRequested
        if not inside then FastReset.Member.exitRequested=false end
        if origin and not inside and not requested and not FastReset.ExitRoute.IsBusy() then
            FastReset.Member.PrepareManualReturn(origin)
        end
        return
    end
    FastReset.Leader.ObserveReturn()
    if FastReset.ExitRoute.IsBusy() or FastReset.ResetQueue.IsBusy() then return end
    if IsPlayerInRaid() or IsUnitInDungeon('player') then
        FastReset.ZoneID=GetZoneId(GetUnitZoneIndex('player'))
        FastReset.Share.DEATHCOUNT.VALUE=0
        FastReset.Leader.StartDeathdetection()
        FastReset.Leader.StartSharingData()
    else
        FastReset.Leader.StopDeathdetection()
    end
end

function FastReset.enable()
    wasGrouped=IsUnitGrouped('player')
    previousInstanceZone=nil
    knownLeaderRole=IsUnitGroupLeader('player')
    knownLeader=knownLeaderRole and leaderIdentity('player') or leaderIdentity()
    FastReset.Leader.returnZone=nil
    EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "RaidStarted", EVENT_RAID_TRIAL_STARTED)
    FastReset.Shared.DisableAllListeners()

    EVENT_MANAGER:RegisterForEvent(FastReset.name .. "RaidStarted", EVENT_RAID_TRIAL_STARTED, onTrialStart)
    EVENT_MANAGER:RegisterForEvent(FastReset.name .. "LeaderUpdate", EVENT_LEADER_UPDATE, leaderUpdate)
    EVENT_MANAGER:RegisterForEvent(FastReset.name .. "GroupUpdate", EVENT_GROUP_MEMBER_LEFT, groupMemberLeftUpdate)
    if EVENT_GROUP_MEMBER_JOINED then
        EVENT_MANAGER:RegisterForEvent(FastReset.name..'GroupJoined',EVENT_GROUP_MEMBER_JOINED,groupMemberLeftUpdate)
    end
    if EVENT_GROUP_UPDATE then
        EVENT_MANAGER:RegisterForEvent(FastReset.name..'GroupState',EVENT_GROUP_UPDATE,groupMemberLeftUpdate)
    end

    FastReset.savedVariables.enabled = true
    if EVENT_GROUP_VETERAN_DIFFICULTY_CHANGED then
        EVENT_MANAGER:RegisterForEvent(FastReset.name..'DifficultyChanged',EVENT_GROUP_VETERAN_DIFFICULTY_CHANGED,FastReset.ResetQueue.OnDifficultyChanged)
    end
    if FastReset.savedVariables.saveLastPosition then FastReset.trackLastZone(true) end
    EVENT_MANAGER:RegisterForEvent(FastReset.name..'InstanceActivated',EVENT_PLAYER_ACTIVATED,activateInCurrentInstance)
    activateInCurrentInstance()

    FastReset.debug(GetString(FASTRESET_ENABLED))
end
-- disable fastreset listener
function FastReset.disable()
    FastReset.Leader.returnZone=nil
    FastReset.ResetQueue.CancelPending()
    if EVENT_GROUP_VETERAN_DIFFICULTY_CHANGED then EVENT_MANAGER:UnregisterForEvent(FastReset.name..'DifficultyChanged',EVENT_GROUP_VETERAN_DIFFICULTY_CHANGED) end
    EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "RaidStarted", EVENT_RAID_TRIAL_STARTED)
    EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "LeaderUpdate", EVENT_LEADER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "GroupUpdate", EVENT_GROUP_MEMBER_LEFT)
    if EVENT_GROUP_MEMBER_JOINED then EVENT_MANAGER:UnregisterForEvent(FastReset.name..'GroupJoined',EVENT_GROUP_MEMBER_JOINED) end
    if EVENT_GROUP_UPDATE then EVENT_MANAGER:UnregisterForEvent(FastReset.name..'GroupState',EVENT_GROUP_UPDATE) end
    EVENT_MANAGER:UnregisterForEvent(FastReset.name .. 'InstanceActivated', EVENT_PLAYER_ACTIVATED)
    FastReset.Shared.DisableAllListeners()
    FastReset.Leader.StopSharingData()

    FastReset.savedVariables.enabled = false

    FastReset.debug(GetString(FASTRESET_DISABLED))
end
-- toggle fast reset listerner
function FastReset.toggle()
    FastReset.savedVariables.enabled = not FastReset.savedVariables.enabled

    if FastReset.savedVariables.enabled then
        -- if fast reset is enabled, start listener
        FastReset.enable()
    else
        -- otherwise disable the listener
        FastReset.disable()
    end
end
