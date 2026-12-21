KingOfTheKill = KingOfTheKill or {}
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
local lastEnemyHitName, lastEnemyHitMs = nil, 0

local function IsInAnyPvPZone()
    return IsPlayerInAvAWorld() or IsActiveWorldBattleground()
end

local function SendSingleCyclePing(forceCycle)
    if not IsInAnyPvPZone() or not IsUnitGrouped("player") then return end
    local now = GetGameTimeMilliseconds()
    if (now - (KOTK.LastPriorityPingMs or 0)) < 2500 then return end; if (now - lastPingMs) < (forceCycle and 1200 or 2500) then return end
    lastPingMs = now

    local cycle = forceCycle or ((syncCycle % 2) + 1)
    syncCycle = syncCycle + 1

    local sd = KOTK.SessionData
    local px, py
    if cycle == 1 then
        local k = math.min(999, math.max(0, math.floor(sd.kills or 0)))
        local d = math.min(999, math.max(0, math.floor(sd.deaths or 0)))
        local a = math.min(999, math.max(0, math.floor(sd.assists or 0)))
        local im = math.min(999, math.max(0, math.floor((sd.impactPts or 0) / 100)))
        px = 0.30 + (k * 1000 + d) / 10000000
        py = 0.30 + (a * 1000 + im) / 10000000
    else
        local dn = math.min(9999, math.max(0, math.floor((sd.done or 0) / 10000)))
        local hl = math.min(9999, math.max(0, math.floor((sd.heal or 0) / 10000)))
        local tk = math.min(9999, math.max(0, math.floor((sd.taken or 0) / 10000)))
        px = 0.60 + (dn * 10000 + hl) / 100000000
        py = 0.60 + tk / 100000
    end

    if WORLD_MAP_SCENE and not WORLD_MAP_SCENE:IsShowing() and SetMapToPlayerLocation and (not GetMapType or GetMapType() ~= MAPTYPE_ZONE) then SetMapToPlayerLocation() end
    if LibMapPing and LibMapPing.PingMap then pcall(function() LibMapPing:PingMap(MAP_PING_TYPE_PLAYER, MAP_TYPE_LOCATION_CHANGED, px, py) end) elseif PingMap then pcall(PingMap, MAP_PING_TYPE_PLAYER, MAP_DISPLAY_TYPE_MAP, px, py) end
end

local function StoreGroupEntry(pingTag, updater)
    if not pingTag or pingTag == "" or AreUnitsEqual("player", pingTag) then return end
    local disp = GetUnitDisplayName(pingTag) or ""
    local char = zo_strformat(SI_UNIT_NAME, GetUnitName(pingTag) or "")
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
local function OnMapPing(_, pingEventType, pingType, pingTag, offsetX, offsetY, isLocalPlayerOwner)
    if isLocalPlayerOwner or pingEventType ~= MAP_PING_EVENT_ADDED or pingType ~= MAP_PING_TYPE_PLAYER then return end
    if not pingTag or not string.find(pingTag, "^group") then return end

    -- Cycle A (0.30..0.41) : Kills, Deaths, Assists, ImpactPts
    if offsetX >= 0.2999 and offsetX < 0.41 and offsetY >= 0.2999 and offsetY < 0.41 then
        local kd = math.floor((offsetX - 0.30) * 10000000 + 0.5)
        local ai = math.floor((offsetY - 0.30) * 10000000 + 0.5)
        local k, d = math.floor(kd / 1000), kd % 1000
        local a, im = math.floor(ai / 1000), (ai % 1000) * 100
        if k >= 0 and k <= 999 and d >= 0 and d <= 999 then
            StoreGroupEntry(pingTag, function(e) e.kills = k; e.deaths = d; e.assists = a; e.impactPts = im end)
        end
    -- Cycle B (0.60..0.71) : Done, Heal, Taken
    elseif offsetX >= 0.5999 and offsetX < 0.71 and offsetY >= 0.5999 and offsetY < 0.71 then
        local dh = math.floor((offsetX - 0.60) * 100000000 + 0.5)
        local dn = math.floor(dh / 10000) * 10000
        local hl = (dh % 10000) * 10000
        local tk = math.floor((offsetY - 0.60) * 100000 + 0.5) * 10000
        if dn >= 0 and hl >= 0 and tk >= 0 then
            StoreGroupEntry(pingTag, function(e) e.done = dn; e.heal = hl; e.taken = tk end)
        end
    -- Rétrocompatibilité anciennes versions (0.0001 / 0.09 / 0.12 / 0.25 / 0.55 / vote MVP)
    elseif offsetX >= 0.00005 and offsetX < 0.015 and offsetY >= 0.00005 and offsetY < 0.015 then
        local k = math.floor((offsetX - 0.0001) * 10000 + 0.5)
        local d = math.floor((offsetY - 0.0001) * 10000 + 0.5)
        if k >= 0 and k <= 150 and d >= 0 and d <= 150 then StoreGroupEntry(pingTag, function(e) e.kills = k; e.deaths = d end) end
    elseif offsetX >= 0.119 and offsetX < 0.23 and offsetY >= 0.119 and offsetY < 0.23 then
        local dn = math.floor((offsetX - 0.12) * 1000000 + 0.5) * 1000
        local hl = math.floor((offsetY - 0.12) * 1000000 + 0.5) * 1000
        if dn >= 0 and hl >= 0 then StoreGroupEntry(pingTag, function(e) e.done = dn; e.heal = hl end) end
    elseif offsetX >= 0.85 and offsetY >= 0.85 then
        StoreGroupEntry(pingTag, nil)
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
    if not IsActiveWorldBattleground or not IsActiveWorldBattleground() then return end
    local getNum = GetNumScoreboardEntries or GetNumBattlegroundScoreboardEntries
    local getInfo = GetScoreboardEntryInfo or GetBattlegroundScoreboardEntryInfo
    if not getNum or not getInfo or not GetScoreboardEntryScoreByType then return end

    local myAcc = string.lower(GetDisplayName() or "")
    if not KOTK._myCharLower or KOTK._myCharLower == "" then KOTK._myCharLower = string.lower(zo_strformat(SI_UNIT_NAME, GetUnitName("player") or "")) end; local myChar = KOTK._myCharLower
    local scoreType = SCORE_TRACKER_TYPE_ASSISTS or SCORE_TRACKER_TYPE_ASSIST or 2
    local n = getNum()

    for i = 1, n do
        local kn, disp, _, isLocal = getInfo(i)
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
        EM:RegisterForEvent(ADDON_SYNC .. "_Ping", EVENT_MAP_PING, OnMapPing)
        EM:RegisterForUpdate(ADDON_SYNC .. "_Heartbeat", (3800 + math.random(0, 1800)), function() KOTK.SyncBGAssistsNow(); SendSingleCyclePing(nil) end)
        SendSingleCyclePing(1)
    else
        EM:UnregisterForEvent(ADDON_SYNC .. "_CombatOut", EVENT_COMBAT_EVENT)
        EM:UnregisterForEvent(ADDON_SYNC .. "_CombatIn", EVENT_COMBAT_EVENT)
        EM:UnregisterForEvent(ADDON_SYNC .. "_Dead", EVENT_PLAYER_DEAD)
        EM:UnregisterForEvent(ADDON_SYNC .. "_AP", EVENT_ALLIANCE_POINT_UPDATE)
        EM:UnregisterForEvent(ADDON_SYNC .. "_Telvar", EVENT_TELVAR_STONE_UPDATE)
        EM:UnregisterForEvent(ADDON_SYNC .. "_Ping", EVENT_MAP_PING)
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
    if IsInAnyPvPZone() and IsUnitGrouped("player") then SendSingleCyclePing(1) end
end

EM:RegisterForEvent(ADDON_SYNC .. "_Init", EVENT_PLAYER_ACTIVATED, OnZoneOrGroupChanged)
EM:RegisterForEvent(ADDON_SYNC .. "_GrpJoin", EVENT_GROUP_MEMBER_JOINED, OnZoneOrGroupChanged)
EM:RegisterForEvent(ADDON_SYNC .. "_GrpUpdate", EVENT_GROUP_UPDATE, OnZoneOrGroupChanged)
