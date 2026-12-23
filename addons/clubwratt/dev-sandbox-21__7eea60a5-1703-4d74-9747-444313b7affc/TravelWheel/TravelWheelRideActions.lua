-- TravelWheelRideActions.lua: Free trips to other players: to anyone the
-- player knows in a zone, to a friend, to a group member. The game lands such
-- a trip at the wayshrine nearest that player.

local TravelWheelRideActions = {}

local Alert = TravelWheel.Alert
local Utils = TravelWheel.RideUtils
local TravelUtils = TravelWheel.TravelUtils
local Catalog = TravelWheel.CatalogActions

-- Players in the zone to try, one after another, when the game refuses one.
local MAX_RIDES = 3
-- Wait after a refusal before the next player is asked for.
local RETRY_MS = 1000
-- An error this long after a request is not its answer.
local ANSWER_MS = 5000
-- Asked for while mounted, the game only dismounts (BeamMeUp works around the
-- same): the request is made once more after this.
local DISMOUNT_MS = 2000

---Run fn after delayMs, unless the trip ended or something else was scheduled
---for it meanwhile.
---@param trip TravelWheelTrip
---@param delayMs integer
---@param fn fun()
local function Later(trip, delayMs, fn)
    trip.seq = trip.seq + 1
    local seq = trip.seq
    zo_callLater(function()
        if TravelWheel.state.trip == trip and trip.seq == seq then
            fn()
        end
    end, delayMs)
end

---@param trip TravelWheelTrip
---@param ride TravelWheelRide
local function Jump(trip, ride)
    trip.sentAtMs = GetFrameTimeMilliseconds()
    local name = DecorateDisplayName(ride.name)
    if ride.source == "group" then
        JumpToGroupMember(name)
    elseif ride.source == "friend" then
        JumpToFriend(name)
    else
        JumpToGuildMember(name)
    end
end

---Ask for the trip to the next player in the list; with none left, go to the
---front door of the player's own house in the zone, where there is one.
---@param trip TravelWheelTrip
---@return boolean sent
local function Next(trip)
    trip.tried = trip.tried + 1
    local ride = trip.rides[trip.tried]
    if ride then
        local zone = ride.zoneId and ride.zoneId ~= 0 and Catalog.ZoneName(ride.zoneId) or ""
        local who = ZO_FormatUserFacingDisplayName(ride.name)
        Alert(zone ~= "" and string.format("travelling to %s in %s", who, zone) or string.format("travelling to %s", who))
        local mounted = IsMounted()
        Jump(trip, ride)
        if mounted then
            Later(trip, DISMOUNT_MS, function()
                CancelCast()
                Jump(trip, ride)
            end)
        end
        return true
    end

    TravelWheel.state.trip = nil
    if trip.house and CanJumpToHouseFromCurrentLocation() then
        Alert(string.format("%s: nobody to travel to, going to the front door of %s", trip.name, trip.house.name))
        local OUTSIDE = true
        RequestJumpToHouse(trip.house.houseId, OUTSIDE)
        return true
    end
    if #trip.rides == 0 then
        Alert(string.format("%s: none of your group, friends or guildmates is there now", trip.name))
    elseif #trip.rides > 1 then
        Alert(string.format("%s: the game took none of the players there", trip.name))
    end
    -- One player only, refused: the game has said why.
    return false
end

---Travel to the first of these players the game takes.
---@param name string The entry's name, for the messages
---@param rides TravelWheelRide[]
---@param house TravelWheelHouse|nil The player's own house to go to when none can be travelled to
---@return boolean sent
function TravelWheelRideActions.Start(name, rides, house)
    local trip = { name = name, rides = rides, house = house, tried = 0, seq = 0, sentAtMs = 0 }
    TravelWheel.state.trip = trip
    return Next(trip)
end

---Why the player cannot travel at all now, said on screen.
---@param name string
---@return boolean blocked
local function Blocked(name)
    local reason = TravelUtils.LeaveBlock(IsUnitDead("player"), CanLeaveCurrentLocationViaTeleport())
    if reason then
        Alert(string.format("%s: %s", name, reason))
    end
    return reason ~= nil
end

---A free trip into a zone, by whoever the player knows there.
---@param destination TravelWheelDestination kind "zone"
---@return boolean sent
function TravelWheelRideActions.GoZone(destination)
    local name = destination.name
    if Blocked(name) then
        return false
    end
    if destination.zonePick == "any" then
        return TravelWheelRideActions.Start(name, Catalog.Rides(Catalog.IsFreeZone, MAX_RIDES), nil)
    end
    local zoneId, reason = destination.zoneId, nil
    if destination.zonePick == "current" then
        zoneId = Catalog.PlayerZoneId()
    elseif destination.zonePick == "quest" then
        zoneId, reason = Catalog.FocusedQuestZoneId()
    end
    if not zoneId then
        Alert(string.format("%s: %s", name, reason))
        return false
    end
    if not Catalog.IsFreeZone(zoneId) then
        Alert(string.format("%s: the game takes no free trip to %s", name, Catalog.ZoneName(zoneId)))
        return false
    end
    if destination.zonePick then
        name = string.format("%s, %s", name, Catalog.ZoneName(zoneId))
    end
    local rides = Catalog.Rides(function(candidate) return candidate == zoneId end, MAX_RIDES)
    return TravelWheelRideActions.Start(name, rides, Catalog.OwnHouseInZone(zoneId))
end

---To a friend: where they are, or their primary residence.
---@param destination TravelWheelDestination kind "friend"
---@return boolean sent
function TravelWheelRideActions.GoFriend(destination)
    local name, friendName = destination.name, destination.friend
    local who = ZO_FormatUserFacingDisplayName(friendName)
    if destination.home then
        if not CanJumpToHouseFromCurrentLocation() then
            Alert(string.format("%s: you cannot travel to a house from here", name))
            return false
        end
        Alert(string.format("travelling to %s's primary residence", who))
        JumpToHouse(DecorateDisplayName(friendName))
        return true
    end
    if Blocked(name) then
        return false
    end
    local friend = Catalog.Friend(friendName)
    if not friend then
        Alert(string.format("%s: %s is not on your friends list", name, who))
        return false
    end
    if not friend.online then
        Alert(string.format("%s: %s is offline", name, who))
        return false
    end
    if friend.zoneId ~= 0 then
        local canJump, result = CanJumpToPlayerInZone(friend.zoneId)
        if not canJump then
            Alert(string.format("%s: %s", name, Utils.JumpResultWords(result, who)))
            return false
        end
    end
    return TravelWheelRideActions.Start(name, { { name = friendName, source = "friend", zoneId = friend.zoneId } }, nil)
end

---The game refused something. When it is the trip asked for a moment ago, and
---for a reason about the player travelled to, the next one is tried; any
---other reason ends the trip, and the game's own alert says what it is.
---@param aboutTarget boolean
local function OnRefused(aboutTarget)
    local trip = TravelWheel.state.trip
    if not trip or GetFrameTimeMilliseconds() - trip.sentAtMs > ANSWER_MS then
        return
    end
    if aboutTarget then
        Later(trip, RETRY_MS, function() Next(trip) end)
    else
        TravelWheel.state.trip = nil
    end
end

function TravelWheelRideActions.Initialize()
    local name = TravelWheel.name .. "_Ride"
    EVENT_MANAGER:RegisterForEvent(name, EVENT_SOCIAL_ERROR, function(_, reason)
        -- Social errors come for much else (an invitation, a whisper).
        if Utils.IsTargetSocialError(reason) then
            OnRefused(true)
        end
    end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_JUMP_FAILED, function(_, reason)
        -- Pressed again while the cast runs: the first request goes on.
        if reason ~= JUMP_RESULT_JUMP_FAILED_ALREADY_JUMPING then
            OnRefused(Utils.IsTargetJumpFailure(reason))
        end
    end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_DEACTIVATED, function()
        TravelWheel.state.trip = nil
    end)
end

TravelWheel.RideActions = TravelWheelRideActions
