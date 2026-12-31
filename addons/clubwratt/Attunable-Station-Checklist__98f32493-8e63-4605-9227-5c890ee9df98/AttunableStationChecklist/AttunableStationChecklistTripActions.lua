-- AttunableStationChecklistTripActions.lua: where Travel goes for a site, and the going. The wayshrine beside the
-- site when it is discovered; else the nearest place on the site's map the player can get to: another wayshrine
-- he has discovered, his own house, or a house someone shows in the game's Home Tours. Leaving a home visited
-- through Home Tours leads out of its front door into the zone. (The preview of a house that is for sale is no
-- help: leaving one leads back to where the player came from.)
local ASC = AttunableStationChecklist
local Travel = ASC.Travel
local Trip = {}

---@class AscTrip
---@field kind string "wayshrine", "home" (the player's own) or "tour"
---@field nodeIndex integer
---@field houseId integer 0 for a wayshrine
---@field name string
---@field isBeside boolean the wayshrine beside the site, the one its row names
---@field x number|nil its place on the site's map
---@field y number|nil

---The place nearest to a point, from plain values. Places off the map's edge are not on it.
---@param x number
---@param y number
---@param places AscTrip[] all on one map
---@return AscTrip|nil
function Trip.Nearest(x, y, places)
    local best, bestDistance
    for _, place in ipairs(places) do
        if place.x >= 0 and place.x <= 1 and place.y >= 0 and place.y <= 1 then
            local distance = (place.x - x) ^ 2 + (place.y - y) ^ 2
            if not best or distance < bestDistance then
                best, bestDistance = place, distance
            end
        end
    end
    return best
end

---The wayshrines and houses the player can get to on the map now set.
---@param closedHouses table<integer, boolean> houses nobody shows now, by id
---@return AscTrip[]
local function PlacesOnMap(closedHouses)
    local places = {}
    local canTour = ZO_IsHouseToursEnabled()
    for nodeIndex = 1, GetNumFastTravelNodes() do
        local known, name, x, y, _, _, poiType, isOnMap, isLocked = GetFastTravelNodeInfo(nodeIndex)
        local kind
        local houseId = 0
        if isOnMap and poiType == POI_TYPE_WAYSHRINE then
            kind = known and not isLocked and not GetFastTravelNodeOutboundOnlyInfo(nodeIndex) and "wayshrine"
        elseif isOnMap and poiType == POI_TYPE_HOUSE then
            houseId = GetFastTravelNodeHouseId(nodeIndex)
            if houseId ~= 0 and HasCompletedFastTravelNodePOI(nodeIndex) then
                kind = "home"
            elseif houseId ~= 0 and canTour and not closedHouses[houseId] then
                kind = "tour"
            end
        end
        if kind then
            places[#places + 1] = { kind = kind, nodeIndex = nodeIndex, houseId = houseId, name = name, x = x, y = y, isBeside = false }
        end
    end
    return places
end

---Where Travel goes for a site; nil when nowhere near it can be reached. Asks about every wayshrine of the game
---unless the one beside the site is discovered, so it is for the row the player is on, not for the whole list.
---@param site AscSite
---@param closedHouses table<integer, boolean>
---@return AscTrip|nil
function Trip.For(site, closedHouses)
    if site.nodeIndex == 0 then
        return nil -- the zone is entered in a way of its own (Data.WAYS)
    end
    if Travel.IsKnown(site.nodeIndex) then
        return { kind = "wayshrine", nodeIndex = site.nodeIndex, houseId = 0, isBeside = true, name = Travel.NodeName(site.nodeIndex) }
    end
    if select(9, GetFastTravelNodeInfo(site.nodeIndex)) then
        return nil -- the zone is not owned: the game sends the player back out of it
    end
    local trip = Travel.OnMap(site.mapId, function()
        local x, y = Travel.PlaceOnMap(site)
        return Trip.Nearest(x, y, PlacesOnMap(closedHouses))
    end)
    if trip then
        trip.name = zo_strformat(SI_WORLD_MAP_LOCATION_NAME, trip.name)
    end
    return trip
end

---What the button says.
---@param trip AscTrip
---@return string
function Trip.ButtonText(trip)
    if trip.kind == "tour" then
        return zo_strformat("Visit Home: <<1>>", trip.name)
    elseif trip.kind == "home" then
        return zo_strformat("Travel to <<1>>", trip.name)
    end
    local cost = ZO_CommaDelimitNumber(GetRecallCost(trip.nodeIndex))
    if trip.isBeside then
        return zo_strformat("Travel (<<1>> gold)", cost)
    end
    return zo_strformat("Travel to <<1>> (<<2>> gold)", trip.name, cost)
end

---Why Travel does not go to the wayshrine the row names; nil when it does.
---@param trip AscTrip
---@param zoneName string
---@return string|nil
function Trip.Reason(trip, zoneName)
    if trip.kind == "tour" then
        return zo_strformat("The nearest place you can reach is <<1>>, a house. Visit Home takes you into one that a player shows in Home Tours, free of charge. Leave it by the front door and you stand outside it in <<2>>.", trip.name, zoneName)
    elseif trip.kind == "home" then
        return zo_strformat("The nearest place you can reach is the front door of your own <<1>>, free of charge.", trip.name)
    elseif not trip.isBeside then
        return zo_strformat("The nearest wayshrine you have discovered is <<1>>.", trip.name)
    end
    return nil
end

-- ---------------------------------------------------------------- going

-- The visit asked for while Home Tours looks for a home: { houseId, name, OnNone }.
local visit

---Home Tours has answered: into one of the homes it found. A second try most likely gets another one.
local function OnSearchState(state, listingType)
    if not visit or listingType ~= HOUSE_TOURS_LISTING_TYPE_BROWSE or state ~= ZO_HOUSE_TOURS_SEARCH_STATES.COMPLETE then
        return
    end
    local wanted = visit
    visit = nil
    local owners = {}
    for i = 1, GetNumHouseToursSearchListings(listingType) do
        local owner = GetHouseToursListingOwnerDisplayNameByIndex(listingType, i)
        if GetHouseToursListingHouseIdByIndex(listingType, i) == wanted.houseId and owner ~= "" and owner ~= GetDisplayName() then
            owners[#owners + 1] = owner
        end
    end
    if #owners == 0 then
        ASC.Alert(zo_strformat("Nobody shows <<1>> in Home Tours now.", wanted.name))
        wanted.OnNone(wanted.houseId)
        return
    end
    local FROM_HOUSE_TOURS = true
    JumpToSpecificHouse(owners[zo_random(#owners)], wanted.houseId, FROM_HOUSE_TOURS)
    SCENE_MANAGER:ShowBaseScene()
end

---Ask Home Tours who shows a house, the way the game's own "browse this house" does: its filter is set to the
---house and stays so.
local function Visit(trip, OnNone)
    if visit then
        return -- the answer is on its way
    end
    visit = { houseId = trip.houseId, name = trip.name, OnNone = OnNone }
    ASC.Alert(zo_strformat("Looking for an open home: <<1>>", trip.name))
    local filters = HOUSE_TOURS_SEARCH_MANAGER:GetSearchFilters(HOUSE_TOURS_LISTING_TYPE_BROWSE)
    filters:ResetFilters()
    filters:SetHouseIds({ trip.houseId })
    HOUSE_TOURS_SEARCH_MANAGER:ExecuteSearch(HOUSE_TOURS_LISTING_TYPE_BROWSE)
end

---Go there at once. No dialog: the button has said where, and at what price.
---@param trip AscTrip
---@param OnNone fun(houseId: integer) called when nobody shows that house in Home Tours
function Trip.Go(trip, OnNone)
    if trip.kind == "wayshrine" then
        Travel.Go(trip.nodeIndex)
    elseif not Travel.CanLeave() then
        return
    elseif not CanJumpToHouseFromCurrentLocation() then
        ASC.Alert("You cannot travel to a house from here.")
    elseif trip.kind == "home" then
        local OUTSIDE = true
        RequestJumpToHouse(trip.houseId, OUTSIDE)
        SCENE_MANAGER:ShowBaseScene()
    else
        Visit(trip, OnNone)
    end
end

---The checklist closed: a home found after that is not travelled to.
function Trip.Cancel()
    visit = nil
end

function Trip.Initialize()
    HOUSE_TOURS_SEARCH_MANAGER:RegisterCallback("OnSearchStateChanged", ASC.Guard(OnSearchState))
end

ASC.Trip = Trip
