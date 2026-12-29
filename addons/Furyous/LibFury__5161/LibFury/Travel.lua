-- Travel: who you could jump to and what a wayshrine costs, for the addons that take you to a trader.

local L = LibFury

-- What wayshrine travel costs right now (the game charges the same for any wayshrine).
function L.TravelCost()
    for nodeIndex = 1, GetNumFastTravelNodes() do
        local known, _, _, _, _, _, poiType = GetFastTravelNodeInfo(nodeIndex)
        if known and poiType == POI_TYPE_WAYSHRINE then return GetRecallCost(nodeIndex) end
    end
    return nil
end

-- Everyone online you could jump to, with the zone they stand in: group members, then
-- guildmates, then friends. Each person once.
function L.OnlinePeople()
    local me, people, seen = GetDisplayName(), {}, {}
    local function Add(kind, name, key, zoneId)
        if key and key ~= "" and key ~= me and not seen[key] then
            seen[key] = true
            people[#people + 1] = { kind = kind, name = name, key = key, zoneId = zoneId }
        end
    end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and IsUnitOnline(tag) and not AreUnitsEqual(tag, "player") then
            Add("group", GetUnitName(tag), GetUnitDisplayName(tag), GetZoneId(GetUnitZoneIndex(tag)))
        end
    end
    for g = 1, GetNumGuilds() do
        local guildId = GetGuildId(g)
        for i = 1, GetNumGuildMembers(guildId) do
            local name, _, _, status = GetGuildMemberInfo(guildId, i)
            if status ~= PLAYER_STATUS_OFFLINE then
                local _, _, _, _, _, _, _, zoneId = GetGuildMemberCharacterInfo(guildId, i)
                Add("guild", name, name, zoneId)
            end
        end
    end
    for i = 1, GetNumFriends() do
        local name, _, status = GetFriendInfo(i)
        if status ~= PLAYER_STATUS_OFFLINE then
            local _, _, _, _, _, _, _, zoneId = GetFriendCharacterInfo(i)
            Add("friend", name, name, zoneId)
        end
    end
    return people
end

-- A zone's id by its name as someone wrote it down ("Alik'r Desert", "Hew's Bane", or only the start of the
-- name). The game is asked for every zone's name once.
local zoneIds
local function ZoneKey(name)
    return (zo_strlower(zo_strformat("<<1>>", name or "")):gsub("[^%a]", ""))
end
function L.ZoneIdByName(zoneName)
    if not zoneIds then
        zoneIds = {}
        for i = 1, GetNumZones() do
            local zoneId = GetZoneId(i)
            local key = ZoneKey(GetZoneNameById(zoneId))
            -- Several zones can share a name (a city and its zone): one you can travel to is kept.
            if key ~= "" and (not zoneIds[key] or (CanJumpToPlayerInZone(zoneId) and not CanJumpToPlayerInZone(zoneIds[key]))) then
                zoneIds[key] = zoneId
            end
        end
    end
    local key = ZoneKey(zoneName)
    if zoneIds[key] then return zoneIds[key] end
    for name, zoneId in pairs(zoneIds) do
        if name:sub(1, #key) == key and CanJumpToPlayerInZone(zoneId) then return zoneId end
    end
    return nil
end

-- A wayshrine you know in a zone. fits(name in lower case) answers "exact" for the one that is looked for, "near"
-- for one that will do, or nil. Without either, the first one you know there. Answers the wayshrine's index, its
-- name, and whether it was one that fits.
function L.WayshrineIn(zoneId, fits)
    local zoneIndex = GetZoneIndex(zoneId)
    local first, firstName, near, nearName
    for nodeIndex = 1, GetNumFastTravelNodes() do
        local known, name, _, _, _, _, poiType = GetFastTravelNodeInfo(nodeIndex)
        if known and poiType == POI_TYPE_WAYSHRINE and GetFastTravelNodePOIIndicies(nodeIndex) == zoneIndex
                and not GetFastTravelNodeOutboundOnlyInfo(nodeIndex) then
            name = zo_strformat("<<1>>", name)
            local fit = fits(zo_strlower(name))
            -- An exact name wins over one that only holds it (Grahtwood lists "Elden Root Temple" before
            -- "Elden Root").
            if fit == "exact" then return nodeIndex, name, true end
            if fit and not near then near, nearName = nodeIndex, name end
            if not first then first, firstName = nodeIndex, name end
        end
    end
    if near then return near, nearName, true end
    return first, firstName, false
end

-- An open-world zone you can jump to (not a delve, dungeon, trial or house).
function L.IsOpenZone(zoneId)
    return zoneId ~= nil and zoneId ~= 0 and GetParentZoneId(zoneId) == zoneId and CanJumpToPlayerInZone(zoneId)
end

-- A free trip to a zone: a jump to someone online who stands there, else to someone in another open zone
-- (way.stone), whose wayshrines travel on for free. Ways are tried one after the other.
do
    local EVENTS = "LibFury_FreeTrip"
    local TRAVEL_TIMEOUT_MS = 15000   -- no load screen by then: the jump failed or was cancelled
    local RETRY_DELAY_MS = 2000
    local MAX_TRIES = 8
    local MAX_STONES = 3
    local trip   -- the trip under way; a new one takes its place

    -- Every free way there, best first. Only people in the open zone itself count: anyone in a delve or dungeon
    -- there has another zone id.
    local function FindWays(zoneId)
        local ways, stones = {}, {}
        local here = GetZoneId(GetUnitZoneIndex("player"))
        for _, p in ipairs(L.OnlinePeople()) do
            if p.zoneId == zoneId then
                ways[#ways + 1] = p
            elseif p.zoneId ~= here and #stones < MAX_STONES and L.IsOpenZone(p.zoneId) then
                p.stone = true
                stones[#stones + 1] = p
            end
        end
        for _, p in ipairs(stones) do ways[#ways + 1] = p end
        return ways
    end

    local function StopListening()
        EVENT_MANAGER:UnregisterForEvent(EVENTS, EVENT_SOCIAL_ERROR)
        EVENT_MANAGER:UnregisterForEvent(EVENTS, EVENT_PLAYER_DEACTIVATED)
    end

    local JUMP = {
        group = function(name) JumpToGroupMember(name) end,
        friend = function(name) JumpToFriend(name) end,
        guild = function(name) JumpToGuildMember(name) end,
    }
    local Trip = {}

    -- reason: the game's own text for a refused jump, nil when the travel never started. The same refusal twice in
    -- a row is about you (combat, a travel cooldown), not about them, so the trip stops.
    function Trip.Failed(t, reason)
        StopListening()
        t.token = nil
        if reason == "" then reason = nil end
        t.Failed(t.ways[t.index], reason)
        if reason and reason == t.lastReason then
            trip = nil
            t.Stopped()
            return
        end
        t.lastReason = reason
        zo_callLater(function()
            if trip ~= t then return end
            if t.index < #t.ways and t.tries < MAX_TRIES then
                t.index = t.index + 1
                Trip.Jump(t)
            else
                trip = nil
                t.NoWay()
            end
        end, RETRY_DELAY_MS)
    end

    function Trip.Jump(t)
        local way = t.ways[t.index]
        t.tries = t.tries + 1
        local token = {}
        t.token = token
        t.Going(way)
        StopListening()
        -- A refused jump comes back as a social error; a load screen means it worked.
        EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_SOCIAL_ERROR, function(_, result)
            if trip ~= t or t.token ~= token then return end
            Trip.Failed(t, GetString("SI_SOCIALACTIONRESULT", result))
        end)
        EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_PLAYER_DEACTIVATED, function()
            if trip == t and t.token == token then
                StopListening()
                trip = nil
            end
        end)
        JUMP[way.kind](way.name)
        zo_callLater(function()
            if trip == t and t.token == token then Trip.Failed(t) end
        end, TRAVEL_TIMEOUT_MS)
    end

    -- t = { Going(way) = before each jump, Failed(way, reason or nil), Stopped() = the game gave the same answer
    -- twice, NoWay() = no free way (left) }. way = { kind, name, key = account name, zoneId, stone }.
    function L.FreeTrip(zoneId, t)
        t.ways, t.index, t.tries = FindWays(zoneId), 1, 0
        if #t.ways == 0 then
            trip = nil
            t.NoWay()
            return
        end
        trip = t
        Trip.Jump(t)
    end
end
