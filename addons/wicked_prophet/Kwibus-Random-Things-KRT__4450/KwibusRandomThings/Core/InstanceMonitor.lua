-- ============================================================================
-- KwibusRandomThings - Core/InstanceMonitor.lua
-- Deep shared module for ESO location classification, encounter-log policy
-- evaluation, and ref-counted zone / difficulty-reset event monitoring.
-- ============================================================================

KwibusRandomThings = KwibusRandomThings or {}
local KRT = KwibusRandomThings

KRT.InstanceMonitor = KRT.InstanceMonitor or {}
local IM = KRT.InstanceMonitor

-- ============================================================================
-- Constants
-- ============================================================================

IM.DIFF_NORMAL = 1
IM.DIFF_VETERAN = 2

IM.LOC_NONE = "NONE"
IM.LOC_TRIAL = "TRIAL"
IM.LOC_DUNGEON = "DUNGEON"
IM.LOC_ARENA = "ARENA"
IM.LOC_HOUSE = "HOUSE"
IM.LOC_PVP = "PVP"

IM.TRIAL_ZONES = {
    [636] = true,  -- Hel Ra Citadel
    [638] = true,  -- Aetherian Archive
    [639] = true,  -- Sanctum Ophidia
    [725] = true,  -- Maw of Lorkhaj
    [975] = true,  -- Halls of Fabrication
    [1000] = true, -- Asylum Sanctorium
    [1051] = true, -- Cloudrest
    [1121] = true, -- Sunspire
    [1196] = true, -- Kyne's Aegis
    [1263] = true, -- Rockgrove
    [1344] = true, -- Dreadsail Reef
    [1420] = true, -- Sanity's Edge
    [1478] = true, -- Lucent Citadel
    [1548] = true, -- Ossein Cage
}

IM.ARENA_ZONES = {
    [635] = true,  -- Dragonstar Arena
    [677] = true,  -- Maelstrom Arena
    [1082] = true, -- Blackrose Prison
    [1227] = true, -- Vateshran Hollows
}

-- Backwards-compatible aliases on KRT root
KRT.TRIAL_ZONES = IM.TRIAL_ZONES
KRT.ARENA_ZONES = IM.ARENA_ZONES

-- ============================================================================
-- Pure Functions (ZERO ESO globals)
-- ============================================================================

--- Classifies a location snapshot into (locType, isVet).
-- @param snapshot table
-- @return string locType (IM.LOC_*)
-- @return boolean isVet
function IM.ClassifyLocation(snapshot)
    if type(snapshot) ~= "table" then
        return IM.LOC_NONE, false
    end

    -- 1. Housing
    if (snapshot.houseOwner and snapshot.houseOwner ~= "")
        or (snapshot.zoneHouseId and snapshot.zoneHouseId > 0) then
        return IM.LOC_HOUSE, false
    end

    -- 2. PvP
    if snapshot.isBattleground
        or snapshot.isImperialCity
        or snapshot.isCyrodiil
        or snapshot.isAvAWorld then
        return IM.LOC_PVP, false
    end

    local zoneId = snapshot.zoneId
    local zoneDifficulty = snapshot.zoneDifficulty
    local diffNone = (snapshot.difficultyNone ~= nil) and snapshot.difficultyNone or 0
    local diffVet = (snapshot.difficultyVeteran ~= nil) and snapshot.difficultyVeteran or IM.DIFF_VETERAN

    -- 3. Instance with difficulty
    if zoneDifficulty ~= nil and zoneDifficulty ~= diffNone then
        local isVet = (zoneDifficulty == diffVet)

        if zoneId and IM.TRIAL_ZONES[zoneId] then
            return IM.LOC_TRIAL, isVet
        end
        if zoneId and IM.ARENA_ZONES[zoneId] then
            return IM.LOC_ARENA, isVet
        end
        if snapshot.isEndlessDungeon then
            return IM.LOC_ARENA, isVet
        end
        if snapshot.isReviveCounterRaid
            or (snapshot.reviveCounter and snapshot.reviveCounter > 0)
            or (snapshot.raidId and snapshot.raidId > 0) then
            return IM.LOC_TRIAL, isVet
        end

        return IM.LOC_DUNGEON, isVet
    end

    -- 4. Fallback (zone tables & IsUnitInDungeon failsafe when difficulty is NONE/nil)
    if zoneId and IM.TRIAL_ZONES[zoneId] then
        return IM.LOC_TRIAL, false
    end
    if zoneId and IM.ARENA_ZONES[zoneId] then
        return IM.LOC_ARENA, false
    end
    if snapshot.isUnitInDungeon then
        return IM.LOC_DUNGEON, false
    end

    -- 5. Default
    return IM.LOC_NONE, false
end

--- Evaluates whether encounter logging should be enabled for a location & policy.
-- @param locType string (IM.LOC_*)
-- @param isVet boolean
-- @param policy table { enabled, logNormal, logTrials, logDungeons, logArenas, logHouses, logPvP }
-- @return boolean
function IM.ShouldLogEncounter(locType, isVet, policy)
    if not (policy and policy.enabled) then
        return false
    end

    if locType == IM.LOC_HOUSE then
        return policy.logHouses == true
    end
    if locType == IM.LOC_PVP then
        return policy.logPvP == true
    end
    if locType == IM.LOC_NONE then
        return false
    end

    if (not isVet) and (not policy.logNormal) then
        return false
    end

    if locType == IM.LOC_TRIAL then
        return policy.logTrials == true
    end
    if locType == IM.LOC_DUNGEON then
        return policy.logDungeons == true
    end
    if locType == IM.LOC_ARENA then
        return policy.logArenas == true
    end

    return false
end

-- ============================================================================
-- Injectable Environment Adapter (Lazy default ESO adapter)
-- ============================================================================

local DEFAULT_ENV_ADAPTER = {
    readLocationSnapshot = function()
        local zoneId = 0
        if GetZoneId and GetUnitZoneIndex then
            zoneId = GetZoneId(GetUnitZoneIndex("player")) or 0
        end

        local houseOwner = (GetCurrentHouseOwner and GetCurrentHouseOwner()) or ""

        local zoneHouseId = 0
        if GetCurrentZoneHouseId then
            zoneHouseId = GetCurrentZoneHouseId() or 0
        end
        if (not zoneHouseId or zoneHouseId == 0) and GetHouseIdFromZoneId and zoneId then
            zoneHouseId = GetHouseIdFromZoneId(zoneId) or 0
        end

        local isReviveCounterRaid = false
        if IsPlayerInReviveCounterRaid and IsPlayerInReviveCounterRaid() then
            isReviveCounterRaid = true
        elseif IsCurrentRaidReviveCounterRaid and IsCurrentRaidReviveCounterRaid() then
            isReviveCounterRaid = true
        end

        local reviveCounter = 0
        if GetCurrentRaidStartingReviveCounters then
            reviveCounter = GetCurrentRaidStartingReviveCounters() or 0
        end
        if reviveCounter <= 0 and GetRaidReviveCountersRemaining then
            reviveCounter = GetRaidReviveCountersRemaining() or 0
        end

        local raidId = (GetCurrentParticipatingRaidId and GetCurrentParticipatingRaidId()) or 0

        return {
            houseOwner = houseOwner,
            zoneHouseId = zoneHouseId,
            isBattleground = (IsActiveWorldBattleground and IsActiveWorldBattleground()) and true or false,
            isImperialCity = (IsInImperialCity and IsInImperialCity()) and true or false,
            isCyrodiil = (IsInCyrodiil and IsInCyrodiil()) and true or false,
            isAvAWorld = (IsPlayerInAvAWorld and IsPlayerInAvAWorld()) and true or false,
            zoneDifficulty = GetCurrentZoneDungeonDifficulty and GetCurrentZoneDungeonDifficulty() or nil,
            difficultyNone = DUNGEON_DIFFICULTY_NONE,
            difficultyVeteran = DUNGEON_DIFFICULTY_VETERAN,
            zoneId = zoneId,
            isReviveCounterRaid = isReviveCounterRaid,
            reviveCounter = reviveCounter,
            raidId = raidId,
            isEndlessDungeon = (IsInstanceEndlessDungeon and IsInstanceEndlessDungeon()) and true or false,
            isUnitInDungeon = (IsUnitInDungeon and IsUnitInDungeon("player")) and true or false,
        }
    end,

    getEffectiveDifficulty = function()
        if IsUnitGrouped and IsUnitGrouped("player") then
            if IsGroupUsingVeteranDifficulty then
                return IsGroupUsingVeteranDifficulty() and IM.DIFF_VETERAN or IM.DIFF_NORMAL
            end
        else
            if IsPlayerUsingVeteranDifficulty then
                return IsPlayerUsingVeteranDifficulty() and IM.DIFF_VETERAN or IM.DIFF_NORMAL
            end
        end

        if ZO_GetEffectiveDungeonDifficulty then
            local eff = ZO_GetEffectiveDungeonDifficulty()
            local diffVet = (DUNGEON_DIFFICULTY_VETERAN ~= nil) and DUNGEON_DIFFICULTY_VETERAN or IM.DIFF_VETERAN
            return (eff == diffVet) and IM.DIFF_VETERAN or IM.DIFF_NORMAL
        end

        return IM.DIFF_NORMAL
    end,

    getPlayerName = function()
        if GetUnitName then
            return GetUnitName("player") or ""
        end
        return ""
    end,

    getEvents = function()
        return {
            ACTIVATED = EVENT_PLAYER_ACTIVATED,
            DEACTIVATED = EVENT_PLAYER_DEACTIVATED,
            ZONE_CHANGED = EVENT_ZONE_CHANGED,
            VET_DIFF = EVENT_VETERAN_DIFFICULTY_CHANGED,
            GROUP_VET_DIFF = EVENT_GROUP_VETERAN_DIFFICULTY_CHANGED,
            GROUP_JOINED = EVENT_GROUP_MEMBER_JOINED,
            GROUP_LEFT = EVENT_GROUP_MEMBER_LEFT,
        }
    end,
}

local _envAdapter = DEFAULT_ENV_ADAPTER

function IM.SetEnvAdapter(adapter)
    _envAdapter = adapter or DEFAULT_ENV_ADAPTER
end

function IM.GetEnvAdapter()
    return _envAdapter
end

local function GetEnv()
    return _envAdapter
end

-- ============================================================================
-- Runtime Accessor (Dynamic via KRT.GetRuntime with safe ESO fallback)
-- ============================================================================

local FALLBACK_RUNTIME = {
    registerEvent = function(ns, ev, cb)
        if EVENT_MANAGER and ev ~= nil then
            EVENT_MANAGER:RegisterForEvent(ns, ev, cb)
        end
    end,
    unregisterEvent = function(ns, ev)
        if EVENT_MANAGER and ev ~= nil then
            EVENT_MANAGER:UnregisterForEvent(ns, ev)
        end
    end,
    callLater = function(fn, delayMs)
        if zo_callLater then
            return zo_callLater(fn, delayMs or 0)
        end
        return nil
    end,
    removeCallLater = function(handle)
        if zo_removeCallLater and handle ~= nil then
            zo_removeCallLater(handle)
        end
    end,
    nowMs = function()
        if GetGameTimeMilliseconds then
            return GetGameTimeMilliseconds()
        end
        return 0
    end,
}

local function GetRuntime()
    if type(KRT.GetRuntime) == "function" then
        local rt = KRT.GetRuntime()
        if rt then
            return rt
        end
    end
    return FALLBACK_RUNTIME
end

-- ============================================================================
-- Internal State & Helpers
-- ============================================================================

local _locationSubs = {}
local _diffSubs = {}
local _subCount = 0
local _eventsRegistered = false
local _registeredEvents = {}

local _isZoning = false
local _lastActivatedMs = nil
local _currentDiff = nil

local function ReadEffectiveDifficulty()
    local env = GetEnv()
    if env and env.getEffectiveDifficulty then
        local diff = env.getEffectiveDifficulty()
        if diff == IM.DIFF_VETERAN then
            return IM.DIFF_VETERAN
        end
    end
    return IM.DIFF_NORMAL
end

local function CancelSubTimer(sub, rt)
    sub.timerNonce = (sub.timerNonce or 0) + 1
    if sub.timerHandle ~= nil then
        local handle = sub.timerHandle
        sub.timerHandle = nil
        rt.removeCallLater(handle)
    end
end

local function CancelAllDiffTimers()
    local rt = GetRuntime()
    for _, sub in pairs(_diffSubs) do
        CancelSubTimer(sub, rt)
    end
end

local function NotifyLocationSubs(reason)
    if not next(_locationSubs) then
        return
    end

    local locType, isVet = IM.GetCurrentLocation()
    local snapshot = {}
    for _, sub in pairs(_locationSubs) do
        snapshot[#snapshot + 1] = sub
    end

    for i = 1, #snapshot do
        local sub = snapshot[i]
        if sub.active then
            sub.fn(locType, isVet, reason)
        end
    end
end

local function IsLocalGroupMemberEvent(memberName, arg3, isLocalPlayer)
    if isLocalPlayer == true or arg3 == true then
        return true
    end
    if type(memberName) == "string" and memberName ~= "" then
        local env = GetEnv()
        local playerName
        if env and env.getPlayerName then
            playerName = env.getPlayerName()
        elseif GetUnitName then
            playerName = GetUnitName("player")
        end
        if type(playerName) == "string" and playerName ~= "" and memberName == playerName then
            return true
        end
    end
    return false
end

-- ============================================================================
-- ESO Event Handlers
-- ============================================================================

local function OnPlayerDeactivated()
    _isZoning = true
    CancelAllDiffTimers()
end

local function OnPlayerActivated()
    local rt = GetRuntime()
    _isZoning = false
    _lastActivatedMs = rt.nowMs()
    _currentDiff = ReadEffectiveDifficulty()
    CancelAllDiffTimers()
    NotifyLocationSubs("activated")
end

local function OnZoneChanged()
    NotifyLocationSubs("zone_changed")
end

local function OnGroupMemberChanged(_, memberName, arg3, isLocalPlayer)
    if IsLocalGroupMemberEvent(memberName, arg3, isLocalPlayer) then
        _currentDiff = ReadEffectiveDifficulty()
    end
end

local function HandleDifficultyChanged(isVetFlag)
    local newDiff
    if type(isVetFlag) == "boolean" then
        newDiff = isVetFlag and IM.DIFF_VETERAN or IM.DIFF_NORMAL
    else
        newDiff = ReadEffectiveDifficulty()
    end

    NotifyLocationSubs("difficulty_changed")

    if _isZoning then
        return
    end
    if _currentDiff == nil then
        _currentDiff = ReadEffectiveDifficulty()
    end
    if newDiff == _currentDiff then
        return
    end

    local prevDiff = _currentDiff
    _currentDiff = newDiff

    if not next(_diffSubs) then
        return
    end

    local rt = GetRuntime()
    local now = rt.nowMs()
    local snapshot = {}
    for _, sub in pairs(_diffSubs) do
        snapshot[#snapshot + 1] = sub
    end

    for i = 1, #snapshot do
        local sub = snapshot[i]
        if sub.active then
            local inGrace = sub.activationGraceMs > 0
                and _lastActivatedMs ~= nil
                and (now - _lastActivatedMs) < sub.activationGraceMs

            if not inGrace then
                if sub.debounceMs > 0 then
                    CancelSubTimer(sub, rt)
                    local myNonce = sub.timerNonce
                    local fired = false
                    local handle = rt.callLater(function()
                        fired = true
                        if not sub.active or sub.timerNonce ~= myNonce then
                            return
                        end
                        sub.timerHandle = nil
                        sub.fn(newDiff, prevDiff)
                    end, sub.debounceMs)
                    if (not fired) and sub.active and sub.timerNonce == myNonce then
                        sub.timerHandle = handle
                    end
                else
                    sub.fn(newDiff, prevDiff)
                end
            end
        end
    end
end

local function OnVetDifficultyChanged(_, unitTagOrIsVet, isDifficult)
    local isVetFlag
    if type(isDifficult) == "boolean" then
        isVetFlag = isDifficult
    elseif type(unitTagOrIsVet) == "boolean" then
        isVetFlag = unitTagOrIsVet
    end
    HandleDifficultyChanged(isVetFlag)
end

local function OnGroupVetDifficultyChanged(_, isVeteranDifficulty)
    local isVetFlag
    if type(isVeteranDifficulty) == "boolean" then
        isVetFlag = isVeteranDifficulty
    end
    HandleDifficultyChanged(isVetFlag)
end

-- ============================================================================
-- Ref-Counted Event Lifecycle (0 -> 1 register, 1 -> 0 unregister)
-- ============================================================================

local EVENT_SPECS = {
    { key = "ACTIVATED",      ns = "KRT_InstanceMonitor_Activated",    handler = OnPlayerActivated },
    { key = "DEACTIVATED",    ns = "KRT_InstanceMonitor_Deactivated",  handler = OnPlayerDeactivated },
    { key = "ZONE_CHANGED",   ns = "KRT_InstanceMonitor_ZoneChanged",  handler = OnZoneChanged },
    { key = "VET_DIFF",       ns = "KRT_InstanceMonitor_VetDiff",      handler = OnVetDifficultyChanged },
    { key = "GROUP_VET_DIFF", ns = "KRT_InstanceMonitor_GroupVetDiff", handler = OnGroupVetDifficultyChanged },
    { key = "GROUP_JOINED",   ns = "KRT_InstanceMonitor_GroupJoined",  handler = OnGroupMemberChanged },
    { key = "GROUP_LEFT",     ns = "KRT_InstanceMonitor_GroupLeft",    handler = OnGroupMemberChanged },
}

local function RegisterEvents()
    if _eventsRegistered then
        return
    end
    _eventsRegistered = true

    _currentDiff = ReadEffectiveDifficulty()

    local env = GetEnv()
    local events = env and env.getEvents and env.getEvents()
    if type(events) ~= "table" then
        return
    end

    local rt = GetRuntime()
    for i = 1, #EVENT_SPECS do
        local spec = EVENT_SPECS[i]
        local code = events[spec.key]
        if code ~= nil then
            rt.registerEvent(spec.ns, code, spec.handler)
            _registeredEvents[#_registeredEvents + 1] = {
                ns = spec.ns,
                code = code,
            }
        end
    end
end

local function UnregisterEvents()
    CancelAllDiffTimers()
    if not _eventsRegistered then
        return
    end
    _eventsRegistered = false

    local rt = GetRuntime()
    for i = 1, #_registeredEvents do
        local entry = _registeredEvents[i]
        rt.unregisterEvent(entry.ns, entry.code)
    end
    _registeredEvents = {}
end

local function IncrementSubscribers()
    local prev = _subCount
    _subCount = prev + 1
    if prev == 0 then
        RegisterEvents()
    end
end

local function DecrementSubscribers()
    if _subCount <= 0 then
        return
    end
    _subCount = _subCount - 1
    if _subCount == 0 then
        UnregisterEvents()
    end
end

-- ============================================================================
-- Public Subscriptions & Queries
-- ============================================================================

local function NoOp() end

--- Subscribes to location/zone/difficulty change notifications.
-- Callback receives (locType, isVet, reason) where reason is
-- "activated" | "zone_changed" | "difficulty_changed".
-- @param id any unique subscriber key
-- @param fn function
-- @return function idempotent unsubscribe function
function IM.SubscribeLocation(id, fn)
    if id == nil or type(fn) ~= "function" then
        return NoOp
    end

    local existing = _locationSubs[id]
    if existing then
        existing.active = false
    else
        IncrementSubscribers()
    end

    local entry = {
        id = id,
        fn = fn,
        active = true,
    }
    _locationSubs[id] = entry

    return function()
        if not entry.active then
            return
        end
        entry.active = false
        if _locationSubs[id] == entry then
            _locationSubs[id] = nil
            DecrementSubscribers()
        end
    end
end

--- Subscribes to deduplicated, zoning-aware difficulty-reset notifications.
-- Callback receives (newDiff, prevDiff) using IM.DIFF_NORMAL / IM.DIFF_VETERAN.
-- @param id any unique subscriber key
-- @param fn function
-- @param opts table|nil { debounceMs = 0, activationGraceMs = 0 }
-- @return function idempotent unsubscribe function (cancels any pending timer)
function IM.SubscribeDifficultyReset(id, fn, opts)
    if id == nil or type(fn) ~= "function" then
        return NoOp
    end

    local options = (type(opts) == "table") and opts or {}
    local existing = _diffSubs[id]
    if existing then
        CancelSubTimer(existing, GetRuntime())
        existing.active = false
    else
        IncrementSubscribers()
    end

    local entry = {
        id = id,
        fn = fn,
        debounceMs = tonumber(options.debounceMs) or 0,
        activationGraceMs = tonumber(options.activationGraceMs) or 0,
        timerHandle = nil,
        timerNonce = 0,
        active = true,
    }
    _diffSubs[id] = entry

    return function()
        if not entry.active then
            return
        end
        entry.active = false
        CancelSubTimer(entry, GetRuntime())
        if _diffSubs[id] == entry then
            _diffSubs[id] = nil
            DecrementSubscribers()
        end
    end
end

--- Reads the current location snapshot from the active env adapter and classifies it.
-- @return string locType, boolean isVet
function IM.GetCurrentLocation()
    local env = GetEnv()
    local snapshot = env and env.readLocationSnapshot and env.readLocationSnapshot()
    return IM.ClassifyLocation(snapshot)
end

--- Returns true if the player's current location classifies as a Trial.
-- @return boolean
function IM.IsTrial()
    local locType = IM.GetCurrentLocation()
    return locType == IM.LOC_TRIAL
end

--- Returns the player's effective dungeon difficulty (IM.DIFF_NORMAL | IM.DIFF_VETERAN).
-- @return number
function IM.GetEffectiveDifficulty()
    return ReadEffectiveDifficulty()
end

--- Returns true while between EVENT_PLAYER_DEACTIVATED and EVENT_PLAYER_ACTIVATED.
-- @return boolean
function IM.IsZoning()
    return _isZoning == true
end

--- Unregisters all events, cancels pending timers, clears all subscribers, and resets internal state.
function IM.Reset()
    CancelAllDiffTimers()

    for _, sub in pairs(_locationSubs) do
        sub.active = false
    end
    for _, sub in pairs(_diffSubs) do
        sub.active = false
    end

    _locationSubs = {}
    _diffSubs = {}
    _subCount = 0

    UnregisterEvents()

    _isZoning = false
    _lastActivatedMs = nil
    _currentDiff = nil
end
