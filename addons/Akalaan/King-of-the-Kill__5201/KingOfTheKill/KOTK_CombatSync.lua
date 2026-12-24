KingOfTheKill = KingOfTheKill or {}
local kotkLgbProtocol = nil
function KingOfTheKill.SendGroupPacket(payloadInt)
    if kotkLgbProtocol then
        kotkLgbProtocol:Send({ payload = payloadInt })
    end
end
local KOTK = KingOfTheKill
local INTERNAL = (KOTK._TakeInternal and KOTK._TakeInternal()) or {}
local EM = EVENT_MANAGER
local ADDON_SYNC = "KOTK_CombatSync"

KOTK.SessionData = KOTK.SessionData or {
    kills = 0, deaths = 0, assists = 0,
    done = 0, heal = 0, taken = 0,
    apGained = 0, telvarGained = 0,
    impactPts = 0
}
KOTK.GroupData = KOTK.GroupData or {}

local isMetricsActive = false
local syncCycle = 0
local lastPingMs = 0
local lastSentP1, lastSentP2 = nil, nil
local lastEnemyHitName, lastEnemyHitMs = nil, 0

local function IsInAnyPvPZone()
    return IsPlayerInAvAWorld() or IsActiveWorldBattleground()
end

local function SendSingleCyclePing(forceCycle)
    if not IsInAnyPvPZone() or not IsUnitGrouped("player") or GetGroupSize() <= 1 then return end
    local now = GetGameTimeMilliseconds()
    if (now - lastPingMs) < (forceCycle and 1200 or 2500) then return end
    lastPingMs = now

    local cycle = forceCycle or ((syncCycle % 2) + 1)
    syncCycle = syncCycle + 1
    local sd = KOTK.SessionData
    if cycle == 1 then
        local k = math.min(999, math.max(0, math.floor(sd.kills or 0)))
        local d = math.min(249, math.max(0, math.floor(sd.deaths or 0)))
        local a = math.min(249, math.max(0, math.floor(sd.assists or 0)))
        local pkt = 100000000 + k * 100000 + d * 250 + a; if forceCycle or pkt ~= lastSentP1 then lastSentP1 = pkt; KOTK.SendGroupPacket(pkt) end
    else
        local dn = math.min(999, math.max(0, math.floor((sd.done or 0) / 10000)))
        local hl = math.min(249, math.max(0, math.floor((sd.heal or 0) / 10000)))
        local tk = math.min(249, math.max(0, math.floor((sd.taken or 0) / 10000)))
        local pkt = 200000000 + dn * 100000 + hl * 250 + tk; if forceCycle or pkt ~= lastSentP2 then lastSentP2 = pkt; KOTK.SendGroupPacket(pkt) end
    end
end

local function StoreGroupEntry(pingTag, updater)
    if not pingTag or pingTag == "" or AreUnitsEqual("player", pingTag) then return end
    local disp = GetUnitDisplayName(pingTag)
    local char = zo_strformat(SI_UNIT_NAME, GetUnitName(pingTag))
    if disp == "" and char == "" then return end

    local key = (disp ~= "" and disp) or char
    local entry = KOTK.GroupData[key]
        or (disp ~= "" and KOTK.GroupData[string.lower(disp)])
        or (char ~= "" and KOTK.GroupData[string.lower(char)])
        or { kills = 0, deaths = 0, assists = 0, done = 0, heal = 0, taken = 0, impactPts = 0, lastSeen = 0 }
    entry.lastSeen = GetGameTimeMilliseconds()
    if updater then updater(entry) end

    if disp ~= "" then KOTK.GroupData[disp] = entry; KOTK.GroupData[string.lower(disp)] = entry end
    if char ~= "" then KOTK.GroupData[char] = entry; KOTK.GroupData[string.lower(char)] = entry end

    if KOTKMainWindow and not KOTKMainWindow:IsHidden() and KOTK.RefreshWindow and not KOTK._refreshQueued then
        KOTK._refreshQueued = true
        zo_callLater(function()
            KOTK._refreshQueued = false
            if KOTKMainWindow and not KOTKMainWindow:IsHidden() and KOTK.RefreshWindow then
                KOTK.RefreshWindow()
            end
        end, 200)
    end
end
local function OnGroupProtocolData(pingTag, data)
    local payload = data and data.payload
    if type(payload) ~= "number" or not pingTag or AreUnitsEqual("player", pingTag) then return end
    if payload >= 100000000 and payload < 200000000 then
        local rem = payload - 100000000
        local k = math.floor(rem / 100000)
        local rem2 = rem % 100000
        local d = math.floor(rem2 / 250)
        local a = rem2 % 250
        StoreGroupEntry(pingTag, function(e) e.kills = k; e.deaths = d; e.assists = a end)
    elseif payload >= 200000000 and payload < 300000000 then
        local rem = payload - 200000000
        local dn = math.floor(rem / 100000) * 10000
        local rem2 = rem % 100000
        local hl = math.floor(rem2 / 250) * 10000
        local tk = (rem2 % 250) * 10000
        StoreGroupEntry(pingTag, function(e) e.done = dn; e.heal = hl; e.taken = tk end)
    elseif payload >= 300000000 and payload < 400000000 and KOTK.OnGroupControlData then
        KOTK.OnGroupControlData(pingTag, payload - 300000000)
    end
end

local function OnCombatOut(_, result, isError, _, _, _, _, _, _, targetType, hitValue)
    if isError or not hitValue or hitValue <= 0 or targetType == COMBAT_UNIT_TYPE_PLAYER then return end
    if result == ACTION_RESULT_DAMAGE or result == ACTION_RESULT_CRITICAL_DAMAGE or result == ACTION_RESULT_DOT_TICK or result == ACTION_RESULT_DOT_TICK_CRITICAL or result == ACTION_RESULT_BLOCKED_DAMAGE then
        KOTK.SessionData.done = (KOTK.SessionData.done or 0) + hitValue
        if INTERNAL.AddDailyStat then INTERNAL.AddDailyStat("done", hitValue) end
    elseif result == ACTION_RESULT_HEAL or result == ACTION_RESULT_CRITICAL_HEAL or result == ACTION_RESULT_HOT_TICK or result == ACTION_RESULT_HOT_TICK_CRITICAL then
        KOTK.SessionData.heal = (KOTK.SessionData.heal or 0) + hitValue
        if INTERNAL.AddDailyStat then INTERNAL.AddDailyStat("heal", hitValue) end
    end
end

local function OnCombatIn(_, result, isError, _, _, _, sourceName, sourceType, _, _, hitValue)
    if isError or not hitValue or hitValue <= 0 or sourceType == COMBAT_UNIT_TYPE_PLAYER then return end
    if result == ACTION_RESULT_DAMAGE or result == ACTION_RESULT_CRITICAL_DAMAGE or result == ACTION_RESULT_DOT_TICK or result == ACTION_RESULT_DOT_TICK_CRITICAL or result == ACTION_RESULT_BLOCKED_DAMAGE then
        if sourceType == COMBAT_UNIT_TYPE_OTHER and sourceName and sourceName ~= "" then
            lastEnemyHitName = sourceName
            lastEnemyHitMs = GetGameTimeMilliseconds()
        end
        KOTK.SessionData.taken = (KOTK.SessionData.taken or 0) + hitValue
        if INTERNAL.AddDailyStat then INTERNAL.AddDailyStat("taken", hitValue) end
    end
end

local function OnPlayerDead()
    if not IsInAnyPvPZone() then return end
    KOTK.SessionData.deaths = (KOTK.SessionData.deaths or 0) + 1
    if KOTK.ResetInternalStreaks then KOTK.ResetInternalStreaks() end
    if INTERNAL.AddDailyStat then INTERNAL.AddDailyStat("deaths", 1) end; if lastEnemyHitName and (GetGameTimeMilliseconds() - lastEnemyHitMs) <= 8000 and INTERNAL.RecordNemesisDeath then INTERNAL.RecordNemesisDeath(lastEnemyHitName, IsActiveWorldBattleground() and "BG" or (IsInImperialCity() and "IC" or "Cyro")) end
    SendSingleCyclePing(1)
end

local function OnAlliancePointUpdate(_, _, _, diff)
    if not IsInAnyPvPZone() or not diff or diff <= 0 then return end
    if KOTK.BindTheaterSession and KOTK.GetCurrentPvPTheater then
        KOTK.BindTheaterSession(KOTK.GetCurrentPvPTheater(), false)
    end
    KOTK.SessionData.apGained = (KOTK.SessionData.apGained or 0) + diff
    if INTERNAL.AddDailyStat then INTERNAL.AddDailyStat("apGained", diff) end
    if KOTK.UpdateHudDisplay then KOTK.UpdateHudDisplay() end
end

local function OnTelvarStoneUpdate(_, newTelvar, oldTelvar, reason)
    if not IsInAnyPvPZone() then return end
    local diff = (tonumber(newTelvar) or 0) - (tonumber(oldTelvar) or 0)
    if diff <= 0 then return end
    if KOTK.BindTheaterSession and KOTK.GetCurrentPvPTheater then
        KOTK.BindTheaterSession(KOTK.GetCurrentPvPTheater(), false)
    end
    KOTK.SessionData.telvarGained = (KOTK.SessionData.telvarGained or 0) + diff
    if INTERNAL.AddDailyStat then INTERNAL.AddDailyStat("telvarGained", diff) end
    if KOTK.UpdateHudDisplay then KOTK.UpdateHudDisplay() end
end

function KOTK.SyncBGAssistsNow()
    if not IsActiveWorldBattleground() then return end


    local myAcc = string.lower(GetDisplayName())
    if not KOTK._myCharLower or KOTK._myCharLower == "" then KOTK._myCharLower = string.lower(zo_strformat(SI_UNIT_NAME, GetUnitName("player"))) end; local myChar = KOTK._myCharLower
    local scoreType = SCORE_TRACKER_TYPE_ASSISTS
    local n = GetNumScoreboardEntries()

    for i = 1, n do
        local kn, disp, _, isLocal = GetScoreboardEntryInfo(i)
        local cMatch = kn and (string.lower(zo_strformat(SI_UNIT_NAME, kn)) == myChar)
        local dMatch = disp and disp ~= "" and (string.lower(disp) == myAcc)
        if isLocal == true or dMatch or cMatch then
            local a = tonumber(GetScoreboardEntryScoreByType(i, scoreType)) or 0
            if a > (KOTK.SessionData.assists or 0) then
                local diff = a - (KOTK.SessionData.assists or 0)
                KOTK.SessionData.assists = a
                if INTERNAL.AddDailyStat then INTERNAL.AddDailyStat("assists", diff) end
                if KOTK.UpdateHudDisplay then KOTK.UpdateHudDisplay() end
                if KOTKMainWindow and not KOTKMainWindow:IsHidden() and KOTK.RefreshWindow then KOTK.RefreshWindow() end
            end
            break
        end
    end
end

local function SetMetricsActive(active)
    if isMetricsActive == active then return end
    isMetricsActive = active
    if active then
        EM:RegisterForEvent(ADDON_SYNC .. "_CombatOut", EVENT_COMBAT_EVENT, OnCombatOut)
        EM:AddFilterForEvent(ADDON_SYNC .. "_CombatOut", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
        EM:AddFilterForEvent(ADDON_SYNC .. "_CombatOut", EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)
        EM:RegisterForEvent(ADDON_SYNC .. "_CombatIn", EVENT_COMBAT_EVENT, OnCombatIn)
        EM:AddFilterForEvent(ADDON_SYNC .. "_CombatIn", EVENT_COMBAT_EVENT, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
        EM:AddFilterForEvent(ADDON_SYNC .. "_CombatIn", EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)
        EM:RegisterForEvent(ADDON_SYNC .. "_Dead", EVENT_PLAYER_DEAD, OnPlayerDead)
        EM:RegisterForEvent(ADDON_SYNC .. "_AP", EVENT_ALLIANCE_POINT_UPDATE, OnAlliancePointUpdate)
        EM:RegisterForEvent(ADDON_SYNC .. "_Telvar", EVENT_TELVAR_STONE_UPDATE, OnTelvarStoneUpdate)
        
        EM:RegisterForUpdate(ADDON_SYNC .. "_Heartbeat", (3800 + math.random(0, 1800)), function() KOTK.SyncBGAssistsNow(); SendSingleCyclePing(nil) end)
        SendSingleCyclePing(1)
    else
        EM:UnregisterForEvent(ADDON_SYNC .. "_CombatOut", EVENT_COMBAT_EVENT)
        EM:UnregisterForEvent(ADDON_SYNC .. "_CombatIn", EVENT_COMBAT_EVENT)
        EM:UnregisterForEvent(ADDON_SYNC .. "_Dead", EVENT_PLAYER_DEAD)
        EM:UnregisterForEvent(ADDON_SYNC .. "_AP", EVENT_ALLIANCE_POINT_UPDATE)
        EM:UnregisterForEvent(ADDON_SYNC .. "_Telvar", EVENT_TELVAR_STONE_UPDATE)
        
        EM:UnregisterForUpdate(ADDON_SYNC .. "_Heartbeat")
        KOTK.SyncBGAssistsNow()
    end
end

function KOTK.ForceGroupSyncNow() SendSingleCyclePing(nil) end
KOTK.BroadcastGroupStats = KOTK.ForceGroupSyncNow

function KOTK.ResetSession()
    if KOTK.BindTheaterSession and KOTK.GetCurrentPvPTheater then KOTK.BindTheaterSession(KOTK.GetCurrentPvPTheater(), true) else KOTK.SessionData = { kills = 0, deaths = 0, assists = 0, done = 0, heal = 0, taken = 0, apGained = 0, telvarGained = 0, impactPts = 0 } end
    KOTK.GroupData = {}; KingOfTheKill._farmLog = {}; if KOTK.ClearReticleCache then KOTK.ClearReticleCache() end;     if KOTK.ResetHudCounters then KOTK.ResetHudCounters() end
    if KOTK.UpdateHudDisplay then KOTK.UpdateHudDisplay(0) end
    SendSingleCyclePing(1)
end

local function OnZoneOrGroupChanged(eventCode)
    if eventCode == EVENT_PLAYER_ACTIVATED then
        SetMetricsActive(IsInAnyPvPZone())
    end
    if IsInAnyPvPZone() and IsUnitGrouped("player") and GetGroupSize() > 1 then if eventCode == EVENT_GROUP_MEMBER_JOINED then SendSingleCyclePing(1); zo_callLater(function() SendSingleCyclePing(2) end, 1500) else SendSingleCyclePing(nil) end end
end

function KOTK.InitCombatSync()
    if LibGroupBroadcast and not kotkLgbProtocol then
        local handler = LibGroupBroadcast:RegisterHandler("KingOfTheKill")
        local proto = handler:DeclareProtocol(490, "KOTK")
        proto:AddField(LibGroupBroadcast.CreateNumericField("payload", { minValue = 0, maxValue = 310000000 }))
        proto:OnData(OnGroupProtocolData)
        proto:Finalize({ isRelevantInCombat = true, replaceQueuedMessages = false })
        kotkLgbProtocol = proto
    end
    EM:RegisterForEvent(ADDON_SYNC .. "_Init", EVENT_PLAYER_ACTIVATED, function(eventCode) zo_callLater(function() OnZoneOrGroupChanged(eventCode) end, 600) end)
    EM:RegisterForEvent(ADDON_SYNC .. "_GrpJoin", EVENT_GROUP_MEMBER_JOINED, function(eventCode) zo_callLater(function() OnZoneOrGroupChanged(eventCode) end, 600) end)
    EM:RegisterForEvent(ADDON_SYNC .. "_GrpUpdate", EVENT_GROUP_UPDATE, function(eventCode) zo_callLater(function() OnZoneOrGroupChanged(eventCode) end, 600) end)
end
