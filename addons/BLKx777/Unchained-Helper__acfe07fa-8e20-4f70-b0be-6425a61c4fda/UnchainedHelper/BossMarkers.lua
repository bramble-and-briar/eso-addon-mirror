-- Unchained Helper | Boss marking module | BLKx777
-- Load after the existing marker definitions; call Initialize with saved settings.
UnchainedBossMarkers = UnchainedBossMarkers or {}
local M = UnchainedBossMarkers
local EVENT_KEY = "UnchainedHelperBossMarkers"
local ZONE_ID = 1082
local COOLDOWN_MS = 3000
local NONE = TARGET_MARKER_TYPE_NONE or 0
local order = {"ennodius", "tames", "minara", "drakeeh"}
local rank = {ennodius=1, tames=2, minara=3, drakeeh=4}
local markerRoles = {"skull", "swords", "oblivion"}
M.Texture = "UnchainedHelper/icons/boss_spawn.dds"
M.SpawnKind = "bossSpawn"
M.Defaults = {nativeBossMarkers=true, bossSpawnMarkers=true,
              hideBossSpawnAfterEngagement=true, preserveManualMarkers=true,
              markerIds={}}
local roster, assigned, lastTags = {}, {}, {}
local lastAttempt = -COOLDOWN_MS
local settings, registered
local warned = false
local generation = 0
local fallback = {skull=8, swords=7, oblivion=6}
local function bossKey(name)
    name = string.lower(name or "")
    for _, key in ipairs(order) do
        if string.find(name, key, 1, true) then return key end
    end
end
local function inBRP()
    return GetZoneId(GetUnitZoneIndex("player")) == ZONE_ID
end
local function leader()
    return IsUnitGrouped("player") and IsUnitGroupLeader("player")
end
local function markerId(role)
    local explicit = (settings.markerIds or {})[role]
    if type(explicit)=="number" and explicit >= 1 and explicit <= 8 and explicit%1==0 then return explicit end
    -- The UI's localized target-marker names avoid guessing numeric IDs.
    for i=1,8 do
        local ok, value = pcall(GetString, "SI_TARGETMARKERTYPE", i)
        local label = string.lower(ok and type(value)=="string" and value or "")
        if (role=="skull" and label:find("skull",1,true)) or
           (role=="swords" and (label:find("sword",1,true) or label:find("crossed",1,true))) or
           (role=="oblivion" and label:find("oblivion",1,true)) then return i end
    end
    return fallback[role]
end
local function desiredIds()
    local ids, seen = {}, {}
    for i,role in ipairs(markerRoles) do
        local id = markerId(role)
        if not id or seen[id] then return nil end
        ids[i],seen[id]=id,true
    end
    return ids
end
local function clearEncounter()
    generation = generation + 1
    roster, assigned, lastTags = {}, {}, {}
    -- Do not reset the rate limit on encounter/zone changes.
end
local function scan()
    local tags = {}
    for i=1,(MAX_BOSSES or 6) do
        local tag="boss"..i
        if DoesUnitExist(tag) then
            local key=bossKey(GetUnitName(tag))
            if key then
                lastTags[tag]=key
                if IsUnitDead(tag) then
                    roster[key]=nil
                    assigned[key]=nil
                else
                    roster[key]=true
                    tags[key]=tag
                end
            end
        end
    end
    -- Keep reserved slots through temporary disappearance or teleportation.
    -- Only a confirmed death or encounter reset releases a reservation.
    local keys={}
    for key in pairs(roster) do keys[#keys+1]=key end
    table.sort(keys,function(a,b) return rank[a]<rank[b] end)
    return keys,tags
end
local function occupiedByOtherPlayer(id)
    if GetUnitTargetMarkerType("player")==id then return true end
    for i=1,GetGroupSize() do
        local tag=GetGroupUnitTagByIndex(i)
        if tag and DoesUnitExist(tag) and GetUnitTargetMarkerType(tag)==id then return true end
    end
    return false
end
function M.Refresh()
    if not settings or not settings.enabled or not settings.nativeBossMarkers or not inBRP() or not leader() then return end
    local keys,tags=scan()
    local ids=desiredIds()
    if not ids or not DoesUnitExist("reticleover") or IsUnitDead("reticleover") or not IsUnitAttackable("reticleover") then return end
    local targetKey=bossKey(GetUnitName("reticleover"))
    local tag=targetKey and tags[targetKey]
    if not tag or not AreUnitsEqual("reticleover",tag) then return end
    local desired
    for i,key in ipairs(keys) do if key==targetKey then desired=ids[i]; break end end
    if not desired then return end
    local current=GetUnitTargetMarkerType("reticleover")
    if current==desired then return end -- Applying an existing marker toggles it off.
    if current==nil then return end
    if settings.preserveManualMarkers and current~=NONE and current~=assigned[targetKey] then return end
    if occupiedByOtherPlayer(desired) then return end
    -- Never steal from another living boss, even if a rank change is pending.
    -- Retarget the current holder first to complete the promotion safely.
    for key,other in pairs(tags) do
        if key~=targetKey and GetUnitTargetMarkerType(other)==desired then return end
    end
    local now=GetGameTimeMilliseconds()
    if now-lastAttempt<COOLDOWN_MS then return end
    if not AreUnitsEqual("reticleover",tag) then return end
    lastAttempt=now
    local epoch = generation
    AssignTargetMarkerToReticleTarget(desired)
    -- Track only markers confirmed by ESO; verification never sends another request.
    zo_callLater(function()
        if epoch == generation and registered and inBRP() and DoesUnitExist(tag) and bossKey(GetUnitName(tag))==targetKey and GetUnitTargetMarkerType(tag)==desired then
            assigned[targetKey]=desired
        end
    end, 250)
end
local function onCombat(_, inCombat)
    if not inCombat then clearEncounter() end
end
local function onBossesChanged(_, forceReset)
    if not inBRP() then return end
    if forceReset and not IsUnitInCombat("player") then clearEncounter() end
    -- The next reticle event or timed refresh will process the roster.
end
local function onDeath(_, tag, isDead)
    if not isDead or not tag or not tag:match("^boss%d+$") then return end
    local key=bossKey(GetUnitName(tag)) or lastTags[tag]
    if key then roster[key]=nil; assigned[key]=nil; lastTags[tag]=nil end
end
local function safeRefresh()
    local ok, err = pcall(M.Refresh)
    if not ok then
        M.Stop()
        if not warned then
            warned = true
            d("Unchained Helper: native boss markers stopped (" .. tostring(err) .. "). Vitality reset and other features remain active.")
        end
    end
end
local function onReticle() safeRefresh() end
function M.Stop()
    if registered then
        EVENT_MANAGER:UnregisterForEvent(EVENT_KEY, EVENT_RETICLE_TARGET_CHANGED)
        EVENT_MANAGER:UnregisterForEvent(EVENT_KEY, EVENT_BOSSES_CHANGED)
        EVENT_MANAGER:UnregisterForEvent(EVENT_KEY, EVENT_PLAYER_COMBAT_STATE)
        EVENT_MANAGER:UnregisterForEvent(EVENT_KEY, EVENT_UNIT_DEATH_STATE_CHANGED)
        EVENT_MANAGER:UnregisterForUpdate(EVENT_KEY)
    end
    registered = false
    clearEncounter()
end
function M.Start(saved)
    M.Stop()
    settings = saved
    if not saved.enabled or not saved.nativeBossMarkers or not inBRP() then return end
    if type(GetUnitTargetMarkerType) ~= "function" or type(AssignTargetMarkerToReticleTarget) ~= "function" or type(AreUnitsEqual) ~= "function" or type(IsUnitAttackable) ~= "function" or not EVENT_RETICLE_TARGET_CHANGED or not EVENT_BOSSES_CHANGED then
        if not warned then
            warned = true
            d("Unchained Helper: native boss marking API unavailable; reset features remain active.")
        end
        return
    end
    registered = true
    EVENT_MANAGER:RegisterForEvent(EVENT_KEY,EVENT_RETICLE_TARGET_CHANGED,onReticle)
    EVENT_MANAGER:RegisterForEvent(EVENT_KEY,EVENT_BOSSES_CHANGED,onBossesChanged)
    EVENT_MANAGER:RegisterForEvent(EVENT_KEY,EVENT_PLAYER_COMBAT_STATE,onCombat)
    EVENT_MANAGER:RegisterForEvent(EVENT_KEY,EVENT_UNIT_DEATH_STATE_CHANGED,onDeath)
    EVENT_MANAGER:RegisterForUpdate(EVENT_KEY,1000,safeRefresh)
end
function M.Reset() clearEncounter() end
