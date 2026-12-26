-- Places: every box of the HUD has its place and size in each role. In the roles you tick, the same box shares one
-- place and size (a spot), so moving one moves the others. No role is ticked by default.

local L = LibFury
local Roles, RoleBox = L.Roles, L.RoleBox

local Places = {}
Roles.Places = Places

-- A box that a role toolset from before the one HUD can have too goes by its old name there.
local KIND = { deb = "debuffs", sets = "sets" }

-- Does the toolset "tank", "healer" or "dps" share its places.
function Places.On(key)
    local places = L.sv and L.sv.places
    return places ~= nil and places.roles[key] == true
end

-- The first toolset to join brings its places, the next ones take them. A box only one of them has brings its own.
function Places.Join(A)
    local places = L.sv.places
    if places and next(places.roles) then
        places.roles[A.about.key] = true
        return
    end
    L.sv.places = { roles = { [A.about.key] = true }, spots = {} }
    A.TakeSpots()
end
function Places.Leave(A) L.sv.places.roles[A.about.key] = nil end

-- The places of toolset A: A.PlaceOf(key) and what the settings page needs. Where a new install and Reset
-- places put a box is piece.first: the same in every role, because only the boxes of your role show.
function Places.Add(A, o)
    local made = {}

    -- A character on "This character only" keeps its own places too.
    local function Linked() return Places.On(o.key) and not A.chars.IsOwn() end

    -- Your boxes, or all of them when the toolset of your role is not installed, can be moved.
    local function CanMove() return not Roles.Follow() or A.IsRole() or not Roles.HasSelected() end

    -- This role wants its box on the screen now.
    local function Wants(key)
        local sv = A.SV()
        if sv[key .. "On"] ~= true then return false end
        if sv.moving == true then return CanMove() end
        return A.WhenOk(key, not Roles.Now.Fight().over) and (not (sv[key .. "BossOnly"] and sv[key .. "CombatOnly"])
            or Roles.Now.Fight().boss ~= nil)
    end

    -- One HUD: of the same box in two roles, only the one of your role shows.
    local function Kind(key) return KIND[key] or "hud." .. key end
    function A.BoxShows(key) return Wants(key) and RoleBox.Mine(Kind(key), o.key) end

    local function New(key)
        local piece = Roles.Pieces.byKey[key]
        RoleBox.Want(Kind(key), o.key, function() return Wants(key) end)
        local function Spot(place)
            if not Linked() then return nil end
            local spots = L.sv.places.spots
            spots[key] = spots[key] or place.Own()
            return spots[key]
        end
        return RoleBox.Place(A.SV, { key .. "X", key .. "Y", key .. "Scale", key .. "Corner" }, {
            low = piece.low, high = piece.high, middle = piece.middle,
            Spot = Spot,
            Moved = function() Roles.Refresh(o.key) end,
            Yields = function() return not A.BoxShows(key) end,
        })
    end

    function A.PlaceOf(key)
        made[key] = made[key] or New(key)
        return made[key]
    end

    function A.FirstPlaces()
        local sv = A.SV()
        for _, key in ipairs(o.boxes) do
            for _, part in ipairs({ "X", "Y", "Corner" }) do sv[key .. part] = A.defaults[key .. part] end
        end
        A.TakeSpots()
    end

    function A.TakeSpots()
        if not Linked() then return end
        for _, key in ipairs(o.boxes) do L.sv.places.spots[key] = A.PlaceOf(key).Own() end
    end
end
