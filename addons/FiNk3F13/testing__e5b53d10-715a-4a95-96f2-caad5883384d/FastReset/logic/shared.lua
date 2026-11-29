FastReset = FastReset or {}
FastReset.Shared = FastReset.Shared or {}
FastReset.Shared.needUltiPreperation = false


function FastReset.Shared.DisableAllListeners()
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
function FastReset.Shared.PortToUltiHouse()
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

function FastReset.Shared.FastTravelBackToTrial()
    local info=FastReset.global.ZoneInfo[FastReset.ZoneID]
    if not info then FastReset.debug('Raid-Reiseziel unbekannt. Bitte manuell zum Raid oder Gruppenleiter reisen.'); return false end
    local nodeIndex = info.nodeIndex
    local _, name = GetFastTravelNodeInfo(nodeIndex)

    ZO_Dialogs_ShowPlatformDialog("RECALL_CONFIRM", {nodeIndex = nodeIndex}, {mainTextParams = {FastReset.util.filterName(name)}})
end

local function startUltiCheck()
    EVENT_MANAGER:RegisterForUpdate(FastReset.name .. "UltiRecharge", 100, function()
        if not FastReset.savedVariables.autoPortToUltiHouseEnabled then
            EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. "UltiRecharge")
            FastReset.Shared.needUltiPreperation=false
            return
        end
        local current, maximum = GetUnitPower("player", POWERTYPE_ULTIMATE)

        local _,needed=FastReset.util.getUltimateCost()
        if FastReset.savedVariables.autoPortToUltiHouseWithMaxUltimate then needed=maximum end
        if current >= needed then
            FastReset.debug(GetString(FASTRESET_ULTIMATE_FULL))
            EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. "UltiRecharge")
            FastReset.Shared.needUltiPreperation = false
        end
    end)
end

local function prepareForUlti()
    if not FastReset.savedVariables.autoPortToUltiHouseEnabled then return false end
    local current,needed,maximum=FastReset.util.getUltimateCost()
    if FastReset.savedVariables.autoPortToUltiHouseWithMaxUltimate then needed=maximum end
    if current>=needed then return false end
    local house=FastReset.savedVariables.ultiHouse or {}
    if not house.playerName or house.playerName=='' or not house.id or house.id<=0 then
        d('[FastReset] Kein Ulti-Haus gespeichert. Haus betreten und in den Einstellungen speichern.')
        return false
    end
    -- A jump request may be refused while dead, in combat, or still loading.
    -- Observe arrival and retry instead of waiting forever for a zone event.
    local travelName=FastReset.name..'UltiHouseTravel'
    local deadline=GetGameTimeMilliseconds()+30000
    local retryAt=GetGameTimeMilliseconds()+1000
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
        local now=GetGameTimeMilliseconds()
        if now>=deadline then
            stopTravel()
            FastReset.Shared.needUltiPreperation=false
            d('[FastReset] Ulti-Haus nach 30 Sekunden nicht erreicht. Ulti-Auffuellen uebersprungen; Rueckreise wird fortgesetzt.')
            return
        end
        local dead=(IsUnitDeadOrReincarnating and IsUnitDeadOrReincarnating('player'))
            or (IsUnitDead and IsUnitDead('player'))
        if now>=retryAt and not dead and not IsUnitInCombat('player') then
            retryAt=now+5000
            FastReset.Shared.PortToUltiHouse()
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

function FastReset.Shared.PrepareForNextTrial(alreadyInHouse)
    FastReset.Shared.needUltiPreperation=false
    if alreadyInHouse then
        FastReset.Shared.needUltiPreperation=true
        startUltiCheck()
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
    FastReset.Share.INNEWTRIAL.VALUE = 0
    FastReset.Share.DEATHCOUNT.VALUE = 0

    if IsUnitGroupLeader("player") then
        --FastReset.Leader.resetSharedValues()
        FastReset.Leader.StartDeathdetection()
        FastReset.Leader.StartSharingData()
    end

    FastReset.debug(GetString(FASTRESET_TRIALSTARTED))
end


local function leaderUpdate(_, leaderTag)
    FastReset.ResetQueue.CancelPending()
    FastReset.platform.CancelPending()
    FastReset.debug("leader changed")

    if not IsUnitGroupLeader('player') then
        EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "DeathDetection", EVENT_UNIT_DEATH_STATE_CHANGED)
        FastReset.Leader.StopSharingData()
        return
    end

    if IsUnitInDungeon("player") then
        FastReset.Leader.StartDeathdetection()
    end

    FastReset.Leader.StartSharingData()
end

local function groupMemberLeftUpdate()
    if not IsUnitGrouped("player") then
        FastReset.disable()
    end
end

-- enable fastreset listener
function FastReset.enable()
    EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "RaidStarted", EVENT_RAID_TRIAL_STARTED)
    FastReset.Shared.DisableAllListeners()

    EVENT_MANAGER:RegisterForEvent(FastReset.name .. "RaidStarted", EVENT_RAID_TRIAL_STARTED, onTrialStart)
    EVENT_MANAGER:RegisterForEvent(FastReset.name .. "LeaderUpdate", EVENT_LEADER_UPDATE, leaderUpdate)
    EVENT_MANAGER:RegisterForEvent(FastReset.name .. "GroupUpdate", EVENT_GROUP_MEMBER_LEFT, groupMemberLeftUpdate)

    FastReset.savedVariables.enabled = true

    FastReset.debug(GetString(FASTRESET_ENABLED))
end
-- disable fastreset listener
function FastReset.disable()
    FastReset.ResetQueue.CancelPending()
    EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "RaidStarted", EVENT_RAID_TRIAL_STARTED)
    EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "LeaderUpdate", EVENT_LEADER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "GroupUpdate", EVENT_GROUP_MEMBER_LEFT)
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