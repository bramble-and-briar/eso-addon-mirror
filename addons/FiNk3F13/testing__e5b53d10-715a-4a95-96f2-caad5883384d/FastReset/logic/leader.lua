FastReset = FastReset or {}
FastReset.Leader = FastReset.Leader or {}

function FastReset.Leader.resetSharedValues()
    FastReset.Share.DEATHCOUNT.VALUE = 0
    FastReset.Share.INNEWTRIAL.VALUE = 0
    FastReset.Share.EXITINSTANCE.VALUE = 0
end

local function inNewTrial()
    FastReset.Share.INNEWTRIAL.VALUE = 1
    zo_callLater(function()
        FastReset.Share:TransmitData(true)
    end, 1000)

    --TODO: start sharing until the trial begins again
end

function FastReset.Leader.PortBack()
    if FastReset.ResetQueue.IsBusy() then
        EVENT_MANAGER:RegisterForUpdate(FastReset.name..'WaitReset',250,function()
            if FastReset.ResetQueue.IsBusy() then return end
            EVENT_MANAGER:UnregisterForUpdate(FastReset.name..'WaitReset')
            if FastReset.ResetQueue.ready then FastReset.Leader.PortBack() end
        end)
        return
    end
    if FastReset.ResetQueue.ready==false then return end
    if FastReset.ZoneID == -1 then
        FastReset.debug(GetString(FASTRESET_ERROR_NO_TRIAL_SET))
        return
    end

    FastReset.Shared.FastTravelBackToTrial()
    --FastReset.ZoneID = -1

    EVENT_MANAGER:RegisterForEvent(FastReset.name .. "InNewTrial", EVENT_PLAYER_ACTIVATED, function()
        -- if not in the trial, let it run until in trial
        if FastReset.ZoneID ~= GetZoneId(GetUnitZoneIndex("player")) then return end

        EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "InNewTrial", EVENT_PLAYER_ACTIVATED)
        zo_callLater(inNewTrial, 1000)
        --inNewTrial()
    end)
end

local function KickPlayersAndLeave()
    FastReset.platform.Confirm(
        GetString(FASTRESET_DIALOG_EXIT_INSTANCE_TITLE),
        GetString(FASTRESET_DIALOG_EXIT_INSTANCE_TEXT),
        function()
            if not FastReset.savedVariables.enabled or not IsUnitGroupLeader('player') or not CanExitInstanceImmediately() then return end
            FastReset.Leader.AutoResetInstance()
            FastReset.Share.DEATHCOUNT.VALUE = 0
            FastReset.Share.INNEWTRIAL.VALUE = 0
            FastReset.Share.EXITINSTANCE.VALUE = 1
            FastReset.Share:TransmitData(true)

            FastReset.Share.EXITINSTANCE.VALUE = 0

            -- Keep the leader's delay so the broadcast can leave before travel.
            zo_callLater(function()
                if FastReset.savedVariables.enabled and IsUnitGroupLeader('player') then FastReset.ExitRoute.Begin() end
            end, 1000)
        end)
end

-- reset the instance
function FastReset.Leader.ResetInstance()
    -- check if the player is in a group
    if GetGroupSize() == 0 then
        FastReset.debug(GetString(FASTRESET_ERROR_NOT_IN_GROUP))
        return
    end

    -- check if the player is the leader
    if not IsUnitGroupLeader('player') then
        FastReset.debug(GetString(FASTRESET_ERROR_NOT_LEADER))
        return
    end

    FastReset.ResetQueue.Start()

end

-- automatically reset the instance
function FastReset.Leader.AutoResetInstance()
    FastReset.ResetQueue.Prepare()
    -- register an the EVENT_PLAYER_ACTIVATED event to trigger when the player ported out of the instance
    EVENT_MANAGER:RegisterForEvent(FastReset.name .. "AutoResetInstance", EVENT_PLAYER_ACTIVATED, function()
        -- unregister when the event has fired
        EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "AutoResetInstance", EVENT_PLAYER_ACTIVATED)
        -- reset the instance with the a delay
        zo_callLater(function()
            if FastReset.savedVariables.enabled and FastReset.ResetQueue.IsBusy() then FastReset.Leader.ResetInstance() end
        end, FastReset.savedVariables.autoResetDelay)
    end)
end

-- handler to detect deaths
local function detectDeath(_, unitTag, isDead)
    -- filter out non death events
    if type(unitTag)~='string' or (unitTag~='player' and not unitTag:match('^group%d+$')) then return end
    if not IsUnitPlayer(unitTag) or not FastReset.savedVariables.enabled or not IsUnitGroupLeader('player') then return end
    if not isDead then FastReset.Leader.deadPlayers[unitTag]=nil; return end
    if FastReset.Leader.deadPlayers[unitTag] then return end
    FastReset.Leader.deadPlayers[unitTag]=true
    -- filter out deaths in other zones and also ignore pets. only focus on players
    if (GetUnitZoneIndex("player") ~= GetUnitZoneIndex(unitTag)) or (not IsUnitPlayer(unitTag)) then return end

    -- increase death counter
    FastReset.Share.DEATHCOUNT.VALUE = FastReset.Share.DEATHCOUNT.VALUE + 1

    FastReset.debug(GetUnitDisplayName(unitTag) .. " " .. GetString(FASTRESET_DEATHDETECTED))

    -- set the TrialZone again - just to be safe
    -- FastReset.ZoneID = GetZoneId(GetUnitZoneIndex("player"))

    -- check the amount of deaths
    if FastReset.Share.DEATHCOUNT.VALUE >= FastReset.Share.MAXDEATHCOUNT.VALUE then
        -- disbale death detection
        EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "DeathDetection", EVENT_UNIT_DEATH_STATE_CHANGED)
        FastReset.ZoneID = GetZoneId(GetUnitZoneIndex("player"))
        -- reset deathCounter to 0
        FastReset.Share.DEATHCOUNT.VALUE = 0
        -- print in chat who died


        KickPlayersAndLeave()
    end
end

function FastReset.Leader.StopDeathdetection()
    EVENT_MANAGER:UnregisterForEvent(FastReset.name .. "DeathDetection", EVENT_UNIT_DEATH_STATE_CHANGED)
    --FastReset.debug("deathdetection stopped")
end

-- start death detection
function FastReset.Leader.StartDeathdetection()
    FastReset.Leader.deadPlayers={}
    EVENT_MANAGER:RegisterForEvent(FastReset.name .. "DeathDetection", EVENT_UNIT_DEATH_STATE_CHANGED, detectDeath)
    FastReset.debug(GetString(FASTRESET_DEATHDETECTION_STARTED))
end

function FastReset.Leader.StopSharingData()
    EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. "ShareData")
    FastReset.debug("sharing stopped")
end

function FastReset.Leader.StartSharingData()
    -- share every 10 seconds when able to.
    EVENT_MANAGER:RegisterForUpdate(FastReset.name .. "ShareData", FastReset.global.shareInterval, function()
        FastReset.Share:TransmitData(false)
    end)

    -- one time instant share
    FastReset.Share:TransmitData(true)
    FastReset.debug("sharing started")
end
function FastReset.Leader.RequestGroupReset()
    FastReset.ResetQueue.RecoverBlockedExit()
    if FastReset.ExitRoute.IsBusy() or FastReset.ResetQueue.IsBusy() then d('[FastReset] Reset oder Reise laeuft bereits.'); return end
    if not FastReset.savedVariables.enabled then d('[FastReset] Zuerst FastReset aktivieren.'); return end
    if not IsUnitGroupLeader('player') then d('[FastReset] Nur der Gruppenleiter kann den gemeinsamen Reset starten.'); return end
    if not CanExitInstanceImmediately() then d('[FastReset] ESO erlaubt das sofortige Verlassen gerade nicht. Instanz und Kampfstatus pruefen.'); return end
    FastReset.ZoneID=GetZoneId(GetUnitZoneIndex('player'))
    KickPlayersAndLeave()
end
