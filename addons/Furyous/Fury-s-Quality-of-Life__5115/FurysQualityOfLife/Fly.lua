-- Fury's Quality of Life - Housefly (fly in houses). One press puts a furnishing under your feet and keeps it
-- there as you walk, so you walk on air; the next press puts it back where it came from. Safe fall
-- moves you to the house's safe spot after a long fall. Nothing here runs until the key or button
-- is pressed (Safe fall: until it is switched on).

local QOL = FurysQualityOfLife
local HE = QOL.HE

local NAME = QOL.name .. "Fly"
local STEP_MS = 100          -- how often the ride is moved under you
local PLACE_WAIT_MS = 5000   -- at most this long for the game to say the ride is placed
local BACK_MS = 250          -- between tries to put the ride back
local BACK_TRIES = 12
local RENEW_TRIES = 40
local SETTLE_MS = 3000       -- after you walk in: the house gets this long to load before the ride is moved
local FAIL_MAX = 20          -- refused moves in a row before flying stops
local SETTLE_CM = 10         -- you moved this much up or down: the ride follows to the new height
local EDIT_MOVE_CM = 5       -- in the housing editor the ride only follows once you moved this far
local CLOSE_RAD = 0.001
local TOP_OFF = 5            -- cm the measured height of a small ride may differ from the known one
local LEAD_MAX = 200         -- a small ride goes at most this far ahead of you

local FALL_MS = 200
local FALL_CM_S = 600        -- falling faster than this counts as a fall
local FALL_CM = 2000         -- a fall this long gets you moved to the safe spot
local PORT_CM = 600          -- a jump in place this big between two looks is travel, not a fall

-- What can be ridden, best first. dy = how far under your feet it sits, yaw/pitch/roll = how it is
-- turned, back = how far behind you its middle sits. up and down lean it: walking forward climbs or sinks.
local QUARTER = math.pi / 2
local LEAN_SMALL, LEAN_MID, LEAN_BIG = math.rad(16), math.rad(20), math.rad(35)
-- half = a small ride, sent ahead of you as you walk: you only stand on it this far from its middle, and dy
-- counts from its top. large = in a small home the others come first.
local RIDES = {
    { collectible = 4664, pitch = math.pi, yaw = QUARTER, back = 28,
      level = { dy = -3 }, up = { dy = 2, roll = -LEAN_SMALL }, down = { dy = -3, roll = LEAN_SMALL } },
    { item = 114338, yaw = QUARTER,
      level = { dy = -4 }, up = { dy = -6, roll = LEAN_MID }, down = { dy = -40, roll = -LEAN_MID } },
    { item = 114361,
      level = { dy = -10 }, up = { dy = -24, pitch = LEAN_MID }, down = { dy = -14, pitch = -LEAN_MID } },
    { item = 114362,
      level = { dy = -1 }, up = { dy = -10, pitch = LEAN_MID }, down = { dy = -8, pitch = -LEAN_MID } },
    { item = 117989, yaw = QUARTER, large = true,
      level = { dy = -22 }, up = { dy = -33, roll = LEAN_BIG }, down = { dy = -122, roll = -LEAN_BIG } },
    { item = 117931, half = 45, height = 13, top = 7,
      level = { dy = -3 }, up = { dy = -3, pitch = LEAN_MID }, down = { dy = -3, pitch = -LEAN_MID } },
}
local CHEAP = RIDES[#RIDES]
local CHEAP_ZONES = { 537, 535, 101, 849 }   -- Khenarthi's Roost, Betnikh, Eastmarch, Vvardenfell
local BY_ITEM, BY_COLLECTIBLE = {}, {}
for _, ride in ipairs(RIDES) do
    if ride.item then BY_ITEM[ride.item] = ride end
    if ride.collectible then BY_COLLECTIBLE[ride.collectible] = ride end
end

local fly    -- while flying: { ride, house, id, home, y, up, down, fails, sent... }; waiting = not placed yet
local back   -- while a ride is put back: { id, home, tries, house, renew... }; waiting = the house still loads

local function Distance(x1, y1, z1, x2, y2, z2)
    return zo_sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2 + (z1 - z2) ^ 2)
end

local function Say(id, ...)
    QOL.Msg(zo_strformat(GetString(id), ...))
end

-- The ride's name as the game writes it.
local function RideName(ride)
    if ride.collectible then
        return zo_strformat(SI_TOOLTIP_ITEM_NAME, GetCollectibleName(ride.collectible))
    end
    local link = zo_strformat("|H0:item:<<1>>:1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", ride.item)
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link))
end

-- Every ride's name, for the settings.
function QOL.FlyRideNames()
    local names = {}
    for i, ride in ipairs(RIDES) do names[i] = RideName(ride) end
    return table.concat(names, " / ")   -- some names have a comma in them
end

local function CheapZones()
    local names = {}
    for i, zoneId in ipairs(CHEAP_ZONES) do names[i] = zo_strformat("<<C:1>>", GetZoneNameById(zoneId)) end
    return table.concat(names, " / ")
end

local function RideOf(id)
    local itemId, collectible = HE.Ident(id)
    return BY_COLLECTIBLE[collectible] or BY_ITEM[itemId]
end

-- How far the top of a small ride is above its own spot. Right after it is placed the game can give a
-- made-up box, which would send it deep under the floor: a box of the wrong height doesn't count.
local function Top(ride)
    if fly.id then
        local _, low, _, _, high = HousingEditorGetFurnitureLocalBounds(fly.id)
        if zo_abs((high - low) * 100 - ride.height) < TOP_OFF then return high * 100 end
    end
    return ride.top
end

-- Where the ride goes for you standing at x, y, z. aheadX, aheadZ = how far a small ride is sent ahead of
-- you; on a lean it stays in the slope you walk on.
local function Pose(ride, lean, x, y, z, heading, aheadX, aheadZ)
    local behind, dy = ride.back or 0, lean.dy
    if ride.half then
        local slope = lean.pitch or 0
        local forward = aheadX * math.sin(heading) + aheadZ * math.cos(heading)
        dy = dy - Top(ride) / math.cos(slope) + forward * math.tan(slope)
        x, z = x + aheadX, z + aheadZ
    end
    return zo_round(x - behind * math.sin(heading)), zo_round(y + dy), zo_round(z - behind * math.cos(heading)),
        (ride.pitch or 0) + (lean.pitch or 0), heading + (ride.yaw or 0), lean.roll or 0
end

-- Finding a ride. One that has other items linked to it is never used: the game can put those on one spot.
local function NearestPlaced(x, y, z)
    local best, bestRide, bestDistance
    for _, id in ipairs(HE.AllPlaced()) do
        local ride = not HE.IsLinkedParent(id) and RideOf(id)
        local distance = ride and Distance(x, y, z, HousingEditorGetFurnitureWorldPosition(id))
        if ride and (not bestDistance or distance < bestDistance) then
            best, bestRide, bestDistance = id, ride, distance
        end
    end
    return best, bestRide
end

-- A collectible that is not placed has an id too, but stands nowhere.
local function Stands(id)
    if not HE.Placed(id) then return false end
    local x, y, z = HousingEditorGetFurnitureWorldPosition(id)
    return x ~= 0 or y ~= 0 or z ~= 0
end

-- A collectible ride you own: it comes from your Collections, or is taken from where it stands.
local function OwnCollectible()
    for _, ride in ipairs(RIDES) do
        if ride.collectible and IsCollectibleUnlocked(ride.collectible) then
            local id = GetFurnitureIdFromCollectibleId(ride.collectible)
            if not Stands(id) then return ride, nil end
            if not HE.IsLinkedParent(id) then return ride, id end
        end
    end
    return nil, nil
end

local function InBags()
    local small = GetHouseCategoryType(GetCurrentZoneHouseId()) == HOUSE_CATEGORY_TYPE_STAPLE
    local large
    for _, ride in ipairs(RIDES) do
        if ride.item and HE.FindInBags(ride.item) then
            if not (small and ride.large) then return ride end
            large = ride
        end
    end
    return large
end

-- The ride to use and, when it already stands in this house, its id. Only the owner can place
-- one that does not stand here yet.
local function Pick(x, y, z)
    local owner = IsOwnerOfCurrentHouse()
    if owner then
        local ride, id = OwnCollectible()
        if ride then return ride, id end
    end
    local id, ride = NearestPlaced(x, y, z)
    if ride or not owner then return ride, id end
    return InBags(), nil
end

-- Flying
local function End()
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_HOUSING_FURNITURE_PLACED)
    fly = nil
    QOL.RefreshSidePanel()
end

local function SameAsSent(x, y, z, pitch, yaw, roll)
    return fly.sx == x and fly.sy == y and fly.sz == z
        and math.abs(fly.spitch - pitch) < CLOSE_RAD and math.abs(fly.syaw - yaw) < CLOSE_RAD
        and math.abs(fly.sroll - roll) < CLOSE_RAD
end

local function Refused(result)
    fly.fails = fly.fails + 1
    if fly.fails < FAIL_MAX then return end
    Say(SI_FURYSQUALITYOFLIFE_FLY_FAILED, GetString("SI_HOUSINGREQUESTRESULT", result))
    QOL.ToggleFly()
end

-- Something was linked to the ride during the flight: it stays where it is.
local function LeaveRide()
    local name = RideName(fly.ride)
    End()
    QOL.SV().flyLeft = nil
    Say(SI_FURYSQUALITYOFLIFE_FLY_LINKED, name)
end

-- A move shows one ping after it is sent and lasts until the next one shows. At a run you would be off a
-- small ride by then, so it goes ahead just far enough that you are still on it at the end.
local function Ahead(x, z)
    local now, half = GetGameTimeMilliseconds(), fly.ride.half
    local lastX, lastZ, elapsed = fly.lastX, fly.lastZ, now - (fly.lastAt or now)
    fly.lastX, fly.lastZ, fly.lastAt = x, z, now
    if not half or elapsed <= 0 then return 0, 0 end
    local dx, dz = x - lastX, z - lastZ
    local walked = zo_sqrt(dx * dx + dz * dz)
    local ping = GetLatency()
    local lead = zo_min(walked / elapsed * (ping + zo_max(ping, STEP_MS)) - half, LEAD_MAX)
    if lead <= 0 then return 0, 0 end
    return dx / walked * lead, dz / walked * lead
end

local function Follow()
    if HE.HouseKey() ~= fly.house or not HE.Placed(fly.id) then
        End()
        return
    end
    if HE.IsLinkedParent(fly.id) then
        LeaveRide()
        return
    end
    local x, y, z, heading = GetPlayerWorldPositionInHouse()
    if math.abs(y - fly.y) > SETTLE_CM then fly.y = y end
    local ride = fly.ride
    local lean = (fly.down and ride.down) or (fly.up and ride.up) or ride.level
    local aheadX, aheadZ = Ahead(x, z)
    local px, py, pz, pitch, yaw, roll = Pose(ride, lean, x, fly.y, z, heading, aheadX, aheadZ)
    if fly.sx and SameAsSent(px, py, pz, pitch, yaw, roll) then return end
    local editing = GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_DISABLED
    if editing and fly.sx and Distance(px, py, pz, fly.sx, fly.sy, fly.sz) < EDIT_MOVE_CM then return end
    HE.Expect(fly.id)
    local result = HousingEditorRequestChangePositionAndOrientation(fly.id, px, py, pz, pitch, yaw, roll)
    if result == HOUSING_REQUEST_RESULT_SUCCESS then
        fly.fails = 0
        fly.sx, fly.sy, fly.sz, fly.spitch, fly.syaw, fly.sroll = px, py, pz, pitch, yaw, roll
    elseif result ~= HOUSING_REQUEST_RESULT_REQUEST_IN_PROGRESS then
        Refused(result)
    end
end

-- Putting the ride back: to where it stood, or out of the house when it was placed for the flight.
-- The note in the saved file stays until that worked, so a ride left behind (you travelled away or
-- the game closed) is put back the next time you are in that house.
local function MoveBack()
    local home = back.home
    if not HE.Placed(back.id) then return HOUSING_REQUEST_RESULT_SUCCESS end   -- it is gone already
    if not home then return HousingEditorRequestRemoveFurniture(back.id) end
    HE.Expect(back.id)
    return HousingEditorRequestChangePositionAndOrientation(back.id, home.x, home.y, home.z, home.p, home.yw, home.r)
end

-- A ride moved right after the house loaded can stay without anything solid to stand on, until it
-- is placed again. So one that was left behind is taken out and placed anew at its home.
-- Each request is sent once; then the next steps look whether it has happened.
local function Renew()
    local home, left = back.home, QOL.SV().flyLeft
    local result
    if not back.out then
        if Stands(back.id) then
            if back.asked then return nil end
            back.state = GetPlacedHousingFurnitureCurrentObjectStateIndex(back.id)
            result = HousingEditorRequestRemoveFurniture(back.id)
            back.asked = result == HOUSING_REQUEST_RESULT_SUCCESS
            left.out = back.asked or left.out
            return not back.asked and result or nil
        end
        back.out, back.asked = true, nil
    end
    if Stands(back.id) then
        if back.state and GetPlacedHousingFurnitureCurrentObjectStateIndex(back.id) ~= back.state then
            HousingEditorRequestChangeState(back.id, back.state)
        end
        return HOUSING_REQUEST_RESULT_SUCCESS
    end
    if back.asked then return nil end
    result = HousingEditorRequestCollectiblePlacement(back.renew, home.x, home.y, home.z, home.p, home.yw, home.r)
    back.asked = result == HOUSING_REQUEST_RESULT_SUCCESS
    return not back.asked and result or nil
end

local function BackStep()
    if HE.HouseKey() ~= back.house then   -- you left: the note stays for the next visit
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Back")
        back = nil
        return
    end
    local result = (back.renew and Renew or MoveBack)()
    back.tries = back.tries + 1
    local most = back.renew and RENEW_TRIES or BACK_TRIES
    if result ~= HOUSING_REQUEST_RESULT_SUCCESS and back.tries < most then return end
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Back")
    back = nil
    if result == HOUSING_REQUEST_RESULT_SUCCESS then
        QOL.SV().flyLeft = nil
    else
        Say(SI_FURYSQUALITYOFLIFE_FLY_FAILED, GetString("SI_HOUSINGREQUESTRESULT", result or HOUSING_REQUEST_RESULT_REQUEST_IN_PROGRESS))
    end
end

local function PutBack(id, home, renew)
    back = { id = id, home = home, tries = 0, house = HE.HouseKey(), renew = renew }
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Back", BACK_MS, BackStep)
end

-- The collectible to place anew for the ride left behind, and its id. nil = it can only be moved: an item,
-- somebody else's house, or a ride that would lose its link or its path.
local function Renewable(left)
    if not left.home or not IsOwnerOfCurrentHouse() then return nil end
    for _, ride in ipairs(RIDES) do
        local id = ride.collectible and GetFurnitureIdFromCollectibleId(ride.collectible)
        if id and HE.Key(id) == left.key then
            if not Stands(id) then return left.out and ride.collectible, id end
            local tied = HE.IsLinkedParent(id) or GetPlacedFurnitureParent(id) or HousingEditorGetNumPathNodesForFurniture(id) > 0
            return not tied and ride.collectible, id
        end
    end
    return nil
end

-- The house had its time to load: the ride left behind goes back.
local function ReturnLeft()
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Back")
    back = nil
    local left = QOL.SV().flyLeft
    if not left or left.house ~= HE.HouseKey() then return end
    local renew, renewId = Renewable(left)
    if renew then
        PutBack(renewId, left.home, renew)
        return
    end
    for _, id in ipairs(HE.AllPlaced()) do   -- lean-ok: the game has no lookup of a placed item by its saved id
        if HE.Key(id) == left.key and not HE.IsLinkedParent(id) then
            PutBack(id, left.home)
            return
        end
    end
    QOL.SV().flyLeft = nil
end

-- Entering a house: a ride left behind in it goes back.
local function OnActivated()
    local left = QOL.SV().flyLeft
    if not left then
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
        return
    end
    if fly or (back and not back.waiting) or left.house ~= HE.HouseKey() or not HE.CanEdit() then return end
    back = { waiting = true }
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Back", SETTLE_MS, ReturnLeft)
end

local function Begin(id, home)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_HOUSING_FURNITURE_PLACED)
    local _, y = GetPlayerWorldPositionInHouse()
    fly.id, fly.home, fly.waiting, fly.y, fly.fails = id, home, nil, y, 0
    QOL.SV().flyLeft = { house = fly.house, key = HE.Key(id), home = home }
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, OnActivated)
    EVENT_MANAGER:UnregisterForUpdate(NAME)   -- the wait for the game's answer
    EVENT_MANAGER:RegisterForUpdate(NAME, STEP_MS, Follow)
    Say(SI_FURYSQUALITYOFLIFE_FLY_ON, RideName(fly.ride))
    QOL.RefreshSidePanel()
end

-- The game says a furnishing was placed: flying starts once it is the ride that was asked for.
local function OnPlaced(_, id)
    if fly and fly.waiting and RideOf(id) == fly.ride then Begin(id, nil) end
end

local function NoAnswer()
    local name = RideName(fly.ride)
    End()
    Say(SI_FURYSQUALITYOFLIFE_FLY_NO_ANSWER, name)
end

-- Asks the game to place the ride under you; flying starts when the game says it is placed.
local function Place(ride, x, y, z, heading)
    local px, py, pz, pitch, yaw, roll = Pose(ride, ride.level, x, y, z, heading, 0, 0)
    local result
    if ride.collectible then
        result = HousingEditorRequestCollectiblePlacement(ride.collectible, px, py, pz, pitch, yaw, roll)
    else
        local bag, slot = HE.FindInBags(ride.item)
        result = HousingEditorRequestItemPlacement(bag, slot, px, py, pz, pitch, yaw, roll)
    end
    if result ~= HOUSING_REQUEST_RESULT_SUCCESS then
        fly = nil
        Say(SI_FURYSQUALITYOFLIFE_FLY_FAILED, GetString("SI_HOUSINGREQUESTRESULT", result))
        return
    end
    fly.waiting = true
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_HOUSING_FURNITURE_PLACED, OnPlaced)
    EVENT_MANAGER:RegisterForUpdate(NAME, PLACE_WAIT_MS, NoAnswer)
end

local function Start()
    if not HE.CanEdit() then
        Say(SI_FURYSQUALITYOFLIFE_FLY_NOT_HERE)
        return
    end
    local x, y, z, heading = GetPlayerWorldPositionInHouse()
    local ride, id = Pick(x, y, z)
    if not ride then
        Say(SI_FURYSQUALITYOFLIFE_FLY_NO_RIDE, RideName(CHEAP), CheapZones())
        return
    end
    fly = { ride = ride, house = HE.HouseKey() }
    if id then
        local spot = HE.Spot(id)
        Begin(id, { x = spot.x, y = spot.y, z = spot.z, p = spot.p, yw = spot.yw, r = spot.r })
    else
        Place(ride, x, y, z, heading)
    end
end

local function Stop()
    local id, home, name = fly.id, fly.home, RideName(fly.ride)
    End()
    PutBack(id, home)
    Say(SI_FURYSQUALITYOFLIFE_FLY_OFF, name)
end

-- The key, the side panel button, the settings button and /fqol fly.
function QOL.ToggleFly()
    if back or (fly and fly.waiting) then return end   -- a ride is on its way in or out
    if fly then
        Stop()
    else
        Start()
    end
end

function QOL.IsFlying()
    return fly ~= nil and not fly.waiting
end

function QOL.FlyUpHeld() if fly then fly.up = true end end
function QOL.FlyUpReleased() if fly then fly.up = nil end end
function QOL.FlyDownHeld() if fly then fly.down = true end end
function QOL.FlyDownReleased() if fly then fly.down = nil end end

-- The side panel's little menu: a click turns climb or sink on, the next click turns it off.
-- Turning one on turns the other off.
function QOL.FlyUpToggle()
    if not fly then return end
    fly.up = not fly.up or nil
    fly.down = nil
end

function QOL.FlyDownToggle()
    if not fly then return end
    fly.down = not fly.down or nil
    fly.up = nil
end

function QOL.FlyGoing()
    if not fly then return nil end
    return (fly.up and "up") or (fly.down and "down") or nil
end

-- Safe fall: in any house, a long fall ends at the house's safe spot.
local fall = {}

local function FallStep()
    local now = GetGameTimeMilliseconds()
    local x, y, z = GetPlayerWorldPositionInHouse()
    local elapsed = now - fall.at
    local travelled = Distance(x, y, z, fall.x, fall.y, fall.z) >= PORT_CM
    local falling = elapsed > 0 and not travelled and (fall.y - y) * 1000 / elapsed > FALL_CM_S
    if not falling then
        fall.top = nil
    elseif not fall.top then
        fall.top = fall.y
    end
    fall.at, fall.x, fall.y, fall.z = now, x, y, z
    if fall.top and fall.top - y >= FALL_CM then
        fall.top = nil
        HousingEditorJumpToSafeLocation()
        Say(SI_FURYSQUALITYOFLIFE_SAFE_FALL_SAVED)
    end
end

local function FallZone()
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Fall")
    if GetCurrentZoneHouseId() == 0 then return end
    fall.at, fall.top = GetGameTimeMilliseconds(), nil
    fall.x, fall.y, fall.z = GetPlayerWorldPositionInHouse()
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Fall", FALL_MS, FallStep)
end

local fallOn = false
function QOL.RefreshSafeFall()
    local on = QOL.SV().safeFall == true
    if on == fallOn then return end
    fallOn = on
    if on then
        EVENT_MANAGER:RegisterForEvent(NAME .. "Fall", EVENT_PLAYER_ACTIVATED, FallZone)
        FallZone()
    else
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Fall", EVENT_PLAYER_ACTIVATED)
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Fall")
    end
end

function QOL.InitFly()
    if QOL.SV().flyLeft then EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, OnActivated) end
    QOL.RefreshSafeFall()
end
