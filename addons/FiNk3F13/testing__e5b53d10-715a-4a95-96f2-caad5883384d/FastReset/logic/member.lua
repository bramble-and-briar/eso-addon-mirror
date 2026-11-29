FastReset = FastReset or {}
FastReset.Member = FastReset.Member or {}

local function checkForPortInReceived()
    if GetZoneId(GetUnitZoneIndex("player")) == FastReset.ZoneID then
        --FastReset.debug("in same zone as leader. skipping port")
        EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. "LeaderInTrial")
        FastReset.Share.INNEWTRIAL.VALUE = 0
        FastReset.ZoneID = -1
        return
    end

    if FastReset.savedVariables.speedyMode then
        EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. 'LeaderInTrial')
        FastReset.Shared.FastTravelBackToTrial()
        return
    end

    if FastReset.Share.INNEWTRIAL.VALUE == 0 then return end

    EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. "LeaderInTrial")
    FastReset.platform.Confirm(
        GetString(FASTRESET_DIALOG_PORT_TO_LEADER_TITLE),
        GetString(FASTRESET_DIALOG_PORT_TO_LEADER_TEXT),
        function() JumpToGroupLeader() FastReset.ZoneID = -1 end)
end

function FastReset.Member.PortBack()
    local deadline=GetGameTimeMilliseconds()+300000
    EVENT_MANAGER:RegisterForUpdate(FastReset.name .. "LeaderInTrial", 100, function()
        if GetGameTimeMilliseconds()>deadline or not FastReset.savedVariables.enabled then
            EVENT_MANAGER:UnregisterForUpdate(FastReset.name .. 'LeaderInTrial'); return
        end
        checkForPortInReceived()
    end)
end

local function exitAndPrepare()
    FastReset.ExitRoute.Begin()
end

function FastReset.Member.KickRecieved()
    if FastReset.ExitRoute.IsBusy() then return end
    -- check if player is really in an instance
    if not CanExitInstanceImmediately() then FastReset.debug(GetString(FASTRESET_ERROR_NOTININSTANCE)) return end

    FastReset.ZoneID = GetZoneId(GetUnitZoneIndex("player"))

    if FastReset.savedVariables.confirmExit then
        FastReset.platform.Confirm(
                GetString(FASTRESET_DIALOG_EXIT_INSTANCE_TITLE),
                GetString(FASTRESET_DIALOG_EXIT_INSTANCE_TEXT),
                exitAndPrepare)
    else
        exitAndPrepare()
    end
end