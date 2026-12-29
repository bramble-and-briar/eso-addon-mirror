-- Recruiting, zones and the zone tour. Start: you get the ad in this zone's chat box (or travel on if this
-- zone is on cooldown).

local GT = FurysGuildToolset
local U = GT.Util
local Recruit = GT.Recruit
local Short = Recruit.Short

local TRAVEL_TIMEOUT_MS = 15000   -- no load screen by then: the jump failed or was cancelled

-- Every zone on the world map's zone list that you can travel to. Small zones the game files under
-- another zone (a city with its own map, such as Fargrave) are on the list too, and every zone that is
-- left out is kept with the reason, shown at the end of the Recruiting tab.
function Recruit:BuildZoneList()
    local zones, seen, ids, leftOut = {}, {}, {}, {}
    for i = 1, GetNumMaps() do
        local _, mapType, mapContentType, zoneIndex = GetMapInfoByIndex(i)
        local isZoneMap = mapType == MAPTYPE_ZONE or mapType == MAPTYPE_SUBZONE
        local zoneId = 0
        if isZoneMap and zoneIndex and zoneIndex > 0 then zoneId = GetZoneId(zoneIndex) end
        if zoneId ~= 0 and not seen[zoneId] then
            seen[zoneId] = true
            local name = zo_strformat("<<C:1>>", GetZoneNameById(zoneId))
            if mapContentType == MAP_CONTENT_AVA then
                leftOut[#leftOut + 1] = { name = name, why = GetString(SI_FURYSGUILDTOOLSET_AN_ALLIANCE_WAR_ZONE_THE_GAME) }
            elseif mapContentType ~= MAP_CONTENT_NONE then
                leftOut[#leftOut + 1] = { name = name, why = GetString(SI_FURYSGUILDTOOLSET_A_DUNGEON_OR_BATTLEGROUND_MAP_NOT) }
            elseif not CanJumpToPlayerInZone(zoneId) then
                leftOut[#leftOut + 1] = { name = name, why = GetString(SI_FURYSGUILDTOOLSET_THE_GAME_DOESN_T_LET_YOU) }
            else
                ids[zoneId] = true
                zones[#zones + 1] = { id = zoneId, name = name }
            end
        end
    end
    self.zones, self.zoneIds, self.leftOut = zones, ids, leftOut
end

-- An ad only counts out in a zone's open world, towns included. A house, group dungeon, trial, arena,
-- battleground, delve or public dungeon is not: zone chat there stays in that place.
function Recruit:NotTourZone()
    if GetCurrentZoneHouseId() ~= 0 then return GetString(SI_FURYSGUILDTOOLSET_A_HOUSE) end
    if IsActiveWorldBattleground() then return GetString(SI_FURYSGUILDTOOLSET_A_BATTLEGROUND) end
    if IsPlayerInRaid() then return GetString(SI_FURYSGUILDTOOLSET_A_TRIAL) end
    if IsActiveWorldGroupOwnable() or GetCurrentZoneDungeonDifficulty() ~= DUNGEON_DIFFICULTY_NONE then
        return GetString(SI_FURYSGUILDTOOLSET_A_GROUP_DUNGEON_OR_ARENA)
    end
    if not ZO_WorldMap_IsWorldMapShowing() and SetMapToPlayerLocation() == SET_MAP_RESULT_MAP_CHANGED then
        CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
    end
    if GetMapContentType() == MAP_CONTENT_DUNGEON then
        return GetString(SI_FURYSGUILDTOOLSET_A_DELVE_OR_PUBLIC_DUNGEON)
    end
    return nil
end

-- The zone you are standing in, as the tour counts it: the zone itself when it is on the tour
-- list, otherwise the zone it belongs to (a city inside a zone counts as that zone).
-- 0 when you aren't out in a zone's open world (see NotTourZone).
function Recruit:CurrentZoneId()
    if self:NotTourZone() then return 0 end
    self:Zones()
    local zoneId = GetZoneId(GetUnitZoneIndex("player"))
    if self.zoneIds and self.zoneIds[zoneId] then return zoneId end
    return GetParentZoneId(zoneId)
end

function Recruit:ZoneName(zoneId)
    return zo_strformat("<<C:1>>", GetZoneNameById(zoneId))
end

-- Seconds left on a zone's cooldown, 0 when it's ready.
function Recruit:CooldownLeft(zoneId)
    local at = self.sv.posted[zoneId]
    if not at then return 0 end
    return math.max(0, self.sv.cooldownMinutes * 60 - (GetTimeStamp() - at))
end

-- Houses you own, by the zone they're in: [zoneId] = { houseId =, name = }.
function Recruit:OwnedHouses()
    local houses = {}
    for i = 1, GetTotalCollectiblesByCategoryType(COLLECTIBLE_CATEGORY_TYPE_HOUSE) do
        local collectibleId = GetCollectibleIdFromType(COLLECTIBLE_CATEGORY_TYPE_HOUSE, i)
        if IsCollectibleUnlocked(collectibleId) then
            local houseId = GetCollectibleReferenceId(collectibleId)
            local zoneId = GetParentZoneId(GetHouseFoundInZoneId(houseId))
            if not houses[zoneId] then
                houses[zoneId] = { houseId = houseId, name = zo_strformat("<<1>>", GetCollectibleName(collectibleId)) }
            end
        end
    end
    return houses
end

-- Everyone you could travel to in a zone's open world: guildmates, then friends, then a house you own
-- there. Only people standing in the zone itself count.
local function MemberZone(guildId, i)
    local _, _, _, _, _, _, _, zoneId = GetGuildMemberCharacterInfo(guildId, i)
    return zoneId
end

local function FriendZone(i)
    local _, _, _, _, _, _, _, zoneId = GetFriendCharacterInfo(i)
    return zoneId
end

function Recruit:FindWaysInto(zoneId, houses)
    local me, bad = GetDisplayName(), self.badTargets
    local ways, seen = {}, {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        for i = 1, GetNumGuildMembers(guildId) do
            local name, _, _, status = GetGuildMemberInfo(guildId, i)
            local free = status ~= PLAYER_STATUS_OFFLINE and name ~= me and not bad[name] and not seen[name]
            if free and MemberZone(guildId, i) == zoneId then
                seen[name] = true
                ways[#ways + 1] = { kind = "guild", name = name }
            end
        end
    end
    local friends = 0
    if self.sv.useFriends then friends = GetNumFriends() end
    for i = 1, friends do
        local name, _, status = GetFriendInfo(i)
        local free = status ~= PLAYER_STATUS_OFFLINE and not bad[name] and not seen[name]
        if free and FriendZone(i) == zoneId then ways[#ways + 1] = { kind = "friend", name = name } end
    end
    if self.sv.useHouses and houses[zoneId] and not bad["house:" .. zoneId] then
        ways[#ways + 1] = { kind = "house", name = houses[zoneId].name, houseId = houses[zoneId].houseId }
    end
    return ways
end

-- The next zone in list order after the one you're in that's ready, not skipped, not in
-- exclude, and has a way in. Returns zone, ways.
function Recruit:NextReadyZone(exclude)
    local here = self:CurrentZoneId()
    local start = 0
    for i, zone in ipairs(self:Zones()) do
        if zone.id == here then start = i end
    end
    local houses = self.sv.useHouses and self:OwnedHouses() or {}
    local count = #self:Zones()
    for step = 1, count do
        local zone = self:Zones()[(start + step - 1) % count + 1]
        if zone.id ~= here and not self.sv.skipZones[zone.id] and not (exclude and exclude[zone.id])
            and self:CooldownLeft(zone.id) == 0 then
            local ways = self:FindWaysInto(zone.id, houses)
            if #ways > 0 then return zone, ways end
        end
    end
    return nil
end

function Recruit:ToggleTour()
    if self.touring then self:StopTour() else self:StartTour() end
end

function Recruit:StartTour()
    if not self.sv.enabled then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_ZONE_ADS_ARE_TURNED_OFF_TURN))
        return
    end
    if self:AdText() == "" then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_HAVEN_T_WRITTEN_A_ZONE), U.GuildName(self:GuildId()))
        return
    end
    if self.sv.adRotate == "tour" and self:CountAds(self:GuildId()) > 1 then
        self:UseAd(self:NextAdNumber(), true)
        U.Print(GetString(SI_FURYSGUILDTOOLSET_THIS_TOUR_USES_AD), self:AdInUse(), Short(self:AdText()))
    end
    self.touring = true
    self:RefreshBar()
    local waiting = {}
    for _, zone in ipairs(self:Zones()) do
        local left = self:CooldownLeft(zone.id)
        if left > 0 and not self.sv.skipZones[zone.id] then
            waiting[#waiting + 1] = zone.name .. " (" .. U.FormatDuration(left) .. ")"
        end
    end
    U.Print(GetString(SI_FURYSGUILDTOOLSET_ZONE_TOUR_STARTED_PRESS_ENTER_TO))
    if #waiting > 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_LEFT_OUT_WHILE_ON_COOLDOWN), table.concat(waiting, ", "))
    end
    local here = self:CurrentZoneId()
    if here ~= 0 and self:CooldownLeft(here) == 0 and not self.sv.skipZones[here] then
        self:PasteAd(true)
    else
        self:TravelNext()
    end
    GT.Report:RefreshIfShown()
end

function Recruit:StopTour(reason)
    if not self.touring then return end
    self.touring = false
    self.trip = nil
    self:RefreshBar()
    EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_RecruitJump", EVENT_SOCIAL_ERROR)
    EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_RecruitCombat", EVENT_PLAYER_COMBAT_STATE)
    U.Print(reason or GetString(SI_FURYSGUILDTOOLSET_ZONE_TOUR_STOPPED))
    GT.Report:RefreshIfShown()
end

-- One trip. Called by your ad post during a tour, the Next zone key, or a row's menu. If a jump fails
-- (the game says no, or the travel never starts), the same trip tries the next person in that zone,
-- then the next ready zone, up to MAX_TRIP_TRIES jumps.
local MAX_TRIP_TRIES = 8

function Recruit:TravelNext()
    self:StartTrip({ exclude = {} })
end

function Recruit:StartTrip(trip, zoneId)
    local zone, ways
    if zoneId then
        zone = { id = zoneId, name = self:ZoneName(zoneId) }
        ways = self:FindWaysInto(zoneId, self.sv.useHouses and self:OwnedHouses() or {})
        if #ways == 0 then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_NOBODY_YOU_CAN_TRAVEL_TO_IS), zone.name)
            return
        end
    else
        zone, ways = self:NextReadyZone(trip.exclude)
    end
    if not zone then
        local soonest
        for _, z in ipairs(self:Zones()) do
            local left = not self.sv.skipZones[z.id] and self:CooldownLeft(z.id) or 0
            if left > 0 and (not soonest or left < soonest) then soonest = left end
        end
        local msg = soonest
            and string.format(GetString(SI_FURYSGUILDTOOLSET_NO_OTHER_ZONE_IS_READY_NEXT_COOLDOWN), U.FormatDuration(soonest))
            or GetString(SI_FURYSGUILDTOOLSET_NO_OTHER_ZONE_IS_READY_WITH)
        if self.touring then
            self:StopTour(string.format(GetString(SI_FURYSGUILDTOOLSET_ZONE_TOUR_FINISHED_TEXT), msg))
        else
            U.Print(msg)
        end
        return
    end
    trip.zone, trip.ways, trip.index, trip.tries, trip.oneZone = zone, ways, 1, trip.tries or 0, zoneId ~= nil
    self:WatchLoadScreens()
    self.trip = trip
    self:Jump(trip)
end

function Recruit:Jump(trip)
    local way, zone = trip.ways[trip.index], trip.zone
    -- The game refuses every jump while you're in combat (an aggressive mob near where you
    -- landed is enough), so don't spend a try on it: wait until combat clears.
    if IsUnitInCombat("player") then
        self:WaitThenJump(trip, true, true)
        return
    end
    trip.tries = trip.tries + 1
    trip.from = self:CurrentZoneId()
    trip.started = false
    local token = {}
    trip.token = token
    U.Print(GetString(SI_FURYSGUILDTOOLSET_TRAVELING_TO_IN), way.name, zone.name)
    if way.kind == "house" then
        RequestJumpToHouse(way.houseId, true)   -- true: arrive outside the house, in the zone
    elseif way.kind == "friend" then
        JumpToFriend(way.name)
    else
        JumpToGuildMember(way.name)
    end
    -- The game reports a refused jump ("not in same group", "can't travel there") as a social
    -- error; a jump that never starts (cancelled, they moved) just times out.
    EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_RecruitJump", EVENT_SOCIAL_ERROR)
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_RecruitJump", EVENT_SOCIAL_ERROR, function(_, result)
        if self.trip == trip and trip.token == token and not trip.started then
            self:JumpFailed(trip, GetString("SI_SOCIALACTIONRESULT", result))
        end
    end)
    zo_callLater(function()
        if self.trip == trip and trip.token == token and not trip.started then self:JumpFailed(trip) end
    end, TRAVEL_TIMEOUT_MS)
end

-- reason: the game's own text for a refused jump, or nil when the travel never started. The next try
-- always waits a moment.
local RETRY_DELAY_MS = 2000
local SETTLE_MS = 4000        -- after combat ends (or a repeated refusal), wait this long before trying again
local MAX_TRIP_WAITS = 5

-- inCombat: true when you're in combat; false for another refusal about you.
-- beforeTry: true when the trip saw the combat before asking the game (nothing was refused yet).
function Recruit:WaitThenJump(trip, inCombat, beforeTry)
    trip.waits = (trip.waits or 0) + 1
    if trip.waits > MAX_TRIP_WAITS then
        self.trip = nil
        EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_RecruitCombat", EVENT_PLAYER_COMBAT_STATE)
        local msg = inCombat and (GetString(SI_FURYSGUILDTOOLSET_STILL_IN_COMBAT_AFTER_SEVERAL_TRIES))
            or GetString(SI_FURYSGUILDTOOLSET_THE_GAME_KEPT_REFUSING_TRAVEL_SO)
        U.Print(GetString(SI_FURYSGUILDTOOLSET_PRESS_THE_NEXT_ZONE_KEY_WHEN), msg)
        return
    end
    local token = {}
    trip.waitToken = token
    local function Go()
        if self.trip ~= trip or trip.waitToken ~= token then return end
        if IsUnitInCombat("player") then
            EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_RecruitCombat", EVENT_PLAYER_COMBAT_STATE)
            EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_RecruitCombat", EVENT_PLAYER_COMBAT_STATE, function(_, nowInCombat)
                if nowInCombat then return end
                EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_RecruitCombat", EVENT_PLAYER_COMBAT_STATE)
                zo_callLater(Go, SETTLE_MS)
            end)
            return
        end
        trip.waitToken = nil
        self:Jump(trip)
    end
    if inCombat and beforeTry then
        if trip.waits == 1 then U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_RE_IN_COMBAT_TRAVEL_WAITS)) end
    elseif inCombat then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_TRAVEL_THE_GAME_SAYS))
    else
        U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_TRAVEL_THE_GAME_REFUSED))
    end
    zo_callLater(Go, SETTLE_MS)
end

function Recruit:JumpFailed(trip, reason)
    EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_RecruitJump", EVENT_SOCIAL_ERROR)
    trip.token = nil
    local way, zone = trip.ways[trip.index], trip.zone
    local hasReason = reason ~= nil and reason ~= ""
    -- In combat (or the game's text says combat): not the person's fault, so wait and retry them.
    local combat = IsUnitInCombat("player") or (hasReason and zo_strlower(reason):find("combat", 1, true) ~= nil)
    local repeated = hasReason and reason == trip.lastReason
    if combat or repeated then
        trip.tries = trip.tries - 1   -- this try doesn't count against the person
        if repeated and trip.lastTarget then
            self.badTargets[trip.lastTarget] = nil   -- the earlier refusal wasn't their fault either
            trip.tries = trip.tries - 1
        end
        trip.lastReason, trip.lastTarget = nil, nil
        zo_callLater(function()
            if self.trip == trip then self:WaitThenJump(trip, combat) end
        end, RETRY_DELAY_MS)
        return
    end
    local why = hasReason and reason or GetString(SI_FURYSGUILDTOOLSET_THE_TRAVEL_DIDN_T_START)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_TRAVEL_TO), way.name, why)
    trip.lastReason = reason
    trip.lastTarget = way.kind == "house" and ("house:" .. zone.id) or way.name
    self.badTargets[trip.lastTarget] = true
    if trip.tries >= MAX_TRIP_TRIES then
        self.trip = nil
        local msg = string.format(GetString(SI_FURYSGUILDTOOLSET_TRAVEL_DIDN_T_WORK_AFTER_TRIES), trip.tries)
        if self.touring then
            self:StopTour(string.format(GetString(SI_FURYSGUILDTOOLSET_TEXT_ZONE_TOUR_STOPPED_START_IT_AGAIN), msg))
        else
            U.Print(msg)
        end
        return
    end
    zo_callLater(function()
        if self.trip ~= trip then return end
        if trip.index < #trip.ways then
            trip.index = trip.index + 1
            self:Jump(trip)
        elseif trip.oneZone then
            self.trip = nil
            U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_TRAVEL_TO_ANYONE_IN), zone.name)
        else
            trip.exclude[zone.id] = true
            U.Print(GetString(SI_FURYSGUILDTOOLSET_NOBODY_ELSE_TO_TRY_IN_TRYING), zone.name)
            self:StartTrip(trip)
        end
    end, RETRY_DELAY_MS)
end

-- The load screen started: the jump worked.
function Recruit:OnLeaving()
    local trip = self.trip
    if trip and trip.token then
        trip.started = true
        EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_RecruitJump", EVENT_SOCIAL_ERROR)
    end
end

function Recruit:OnArrived()
    local trip = self.trip
    if not trip or not trip.started then return end
    -- Landed somewhere other than the open zone (they went into an instance during the cast):
    -- this jump counts as failed, and the trip goes on to the next way in.
    -- (Outside a house you may stand in a town that belongs to the zone, which is fine.)
    local actual = GetZoneId(GetUnitZoneIndex("player"))
    local way = trip.ways[trip.index]
    local ok = actual == trip.zone.id or (way.kind == "house" and GetParentZoneId(actual) == trip.zone.id)
    if not ok then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_THAT_PUT_YOU_IN_NOT_THE), zo_strformat("<<C:1>>", GetZoneNameById(actual)))
        self:JumpFailed(trip)
        return
    end
    self.trip = nil
    if self.touring then
        -- Give the chat window a moment after the load screen.
        zo_callLater(function() if self.touring then self:PasteAd() end end, 1500)
    end
    GT.Report:RefreshIfShown()
end

function Recruit:TravelToZone(zoneId)
    self:StartTrip({ exclude = {} }, zoneId)
end
