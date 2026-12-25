-- Auto Decorator: plans a whole room. Pure math, no game calls.
--
-- One try works like a person would: big furniture first, in groups (a bed with nightstands, a
-- counter with stools, sofas around a low table), then the dressing (rugs, things on tables,
-- lights, pictures). Many tries are made. Each new try takes the best room so far, clears a
-- part of it, furnishes that part again, and is kept when it scores better.
--
-- What a room gets is told by its style, see AutoDecorator_Styles.lua. The groups are built in
-- AutoDecorator_Groups.lua.
--
-- Real-world decorating distances are used about 1.3 times larger, because people and
-- furniture in the game are that much bigger.

local AD = AutoDecorator
local Layout, Catalog, Styles = AD.Layout, AD.Catalog, AD.Styles
local Planner = {}
AD.Planner = Planner

local FRESH_TRIES = 24            -- tries from scratch, before improving the best one
local TRIES = 200
local HALL_TRIES = 110            -- each takes longer there
-- A room that starts simple: how many pieces, and how they are shared out.
local LARGE_START = 40            -- pieces in a large room, and one more for this many m2
local LARGE_START_PER = 10
local LEAST_MORE = 12             -- pieces that "Add" brings at least
local FLOOR_SHARE, FLOOR_SHARE_LATER = 0.6, 0.45 -- of all pieces for what stands on the floor
local MORE_SHARE = 0.4            -- "Add" brings at least this part of what the addon placed so far
-- Each click on "Add" raises how much of everything a room may have. 1 is a full room.
local FIRST_CLICK, PER_CLICK, MOST_DENSE = 0.35, 0.3, 2.5
local FULL_ROOM, FULL_PER_M2 = 30, 1.2 -- pieces in a full room
local CLEAR_RADIUS = 115          -- free floor around a keep-clear mark
local WALL_GAP = 2                -- between furniture and the wall
local SIDE_GAP = 4                -- between neighbors
local WALL_STEP = 45              -- how closely spots along a wall are tried
local PICTURE_SPACE = 20          -- free space in front of a picture
local BIG_SHARE = 0.55            -- of the places left in the house; the others are for lights and pictures
local SECOND_CHOICE = 0.18        -- how often the best use for a place is passed over, so that rooms differ
local LEAST_FULL, MOST_FULL = 0.24, 0.40 -- how much of the floor the big furniture may cover
local FREE_MIDDLE = 0.24          -- radius of the floor that stays free in a room to dance, of its size
local IN_HALL = 70                -- m2 per worktable or exhibit in the middle of a hall
local NEW_HALL = 0.12             -- how often the middle of a hall is planned again
-- In a large room that isn't a hall, only this much of the floor above so many m2 counts for what
-- stands around the walls. More people don't live there, they just have more space.
local COZY, COZY_SHARE = 100, 0.1
local WALL_SHARE = 200            -- cm2 of floor per cm of wall that count for the furniture at a hall's walls
local AISLE = 95                  -- half the width of the way to a throne
local M2 = 10000                  -- cm2
Planner.CLEAR_RADIUS, Planner.WALL_GAP, Planner.AISLE = CLEAR_RADIUS, WALL_GAP, AISLE

local abs, sqrt, floor, min, max, huge = math.abs, math.sqrt, math.floor, math.min, math.max, math.huge
local GetOverlap, GetDistance = Layout.GetOverlap, Layout.GetDistance

------------------------------------------------------------------------
-- What a piece can be used for, from its use and its real size
------------------------------------------------------------------------

-- Which side is the front can't be read from the game, but for these the shape tells a lot.
local SHAPES = {}
for shape, uses in pairs({
    deep = "bed bedroll",
    wide = "table kitchentable gametable workbench desk sofa pew bench wardrobe dresser vanity sideboard cupboard rack winerack "
        .. "foodrack counter stove fireplace bookcase shelf trunk strongbox altar displaycase tub coffin rug pelt painting map tapestry "
        .. "banner curtain mirror standmirror plaque relief garland notice wallfood divider buffet",
}) do
    for _, use in ipairs(AD.Split(uses)) do SHAPES[use] = shape end
end

function Planner.GetStance(kind, size, turns)
    return Layout.GetStance(size, SHAPES[kind], turns)
end

-- Lamps, vases and other small things belong on tables and shelves, only tall ones on the
-- floor. What's neither isn't used. isForFloor: baskets, crates and plants may be low, too.
local function GetFloorOrTopRole(width, depth, height, topRole, floorRole, isForFloor, most)
    local side = max(width, depth)
    if isForFloor then
        if side <= 55 and height <= 65 then return topRole end
    elseif side <= 110 and height <= 75 or side <= 90 and height <= 115 then
        return topRole
    end
    if side <= (most or 200) and height <= 400 then return floorRole end
end

-- Things made to hang, like lanterns on a chain, are held at their top.
local function IsHeldAtTop(size)
    return size[5] < 0.3 * (size[5] - size[2])
end

local function GetSeatRole(kind, side, height)
    if height > 420 or side > 400 then return nil end
    return side <= 150 and "chair" or kind == "throne" and side <= 260 and "chair" or "sofa"
end

-- family -> function(use, width, depth, height, side) that returns the role, or nil when the
-- size makes no sense for the use, or it is too big for a room.
local ROLES = {
    bed = function(_, width, depth) return depth >= 130 and width >= 70 and "bed" or nil end,
    table = function(_, _, _, height, side)
        if height > 170 then return nil end
        return side <= 100 and "sidetable" or "table"
    end,
    lowtable = function(_, _, _, height, side) return height <= 170 and (side <= 130 and "sidetable" or "table") or nil end,
    desk = function() return "desk" end,
    seat = function(use, _, _, height, side) return GetSeatRole(use, side, height) end,
    footstool = function(_, _, _, height, side) return side <= 120 and height <= 80 and "footstool" or nil end,
    storage = function(_, _, depth, height, side)
        if depth > 170 then return nil end
        if height < 150 then return side <= 75 and "sidetable" or "dresser" end
        return "tall"
    end,
    counter = function(_, _, depth, height) return depth <= 260 and height <= 220 and "counter" or nil end,
    bookcase = function(_, _, depth, height, side)
        if depth > 170 then return nil end
        if height < 70 and depth <= 60 then return "shelf" end -- hangs on the wall
        if height < 150 then return side <= 75 and "sidetable" or "dresser" end
        return "bookcase"
    end,
    shelf = function(_, width, depth, height) return depth <= 90 and height <= 200 and width <= 320 and "shelf" or nil end,
    trunk = function(_, _, _, height) return height <= 130 and "trunk" or "tall" end,
    hearth = function(_, _, depth) return depth <= 320 and "hearth" or nil end,
    stand = function(_, width, depth, height, side)
        if side > 450 or height > 480 then return nil end
        return side <= 45 and height <= 55 and "small" or "stand"
    end,
    goods = function(use, width, depth, height)
        return GetFloorOrTopRole(width, depth, height, "small", "filler", true, use == "divider" and 260)
    end,
    picture = function(use, _, depth, height)
        -- Horns and beaks reach into the room.
        if depth > (use == "trophy" and 130 or 60) then return nil end
        return height <= 420 and "painting" or nil
    end,
    cloth = function(_, _, depth, height) return depth <= 60 and height <= 420 and "hanging" or nil end,
    mirror = function(_, _, depth, height)
        if depth <= 45 then return height <= 420 and "mirror" or nil end
        return height <= 330 and "stand" or nil
    end,
    sconce = function(_, width, depth, height) return depth <= 100 and width <= 130 and height <= 200 and "sconce" or nil end,
    chandelier = function() return "chandelier" end,
    light = function(_, _, _, height, side)
        if side <= 100 and height <= 130 then return "toplight" end
        return side <= 170 and height <= 330 and "floorlight" or nil
    end,
    floorlight = function(use, _, _, height, side)
        if side > 190 or height > 400 then return nil end
        -- A small brazier is a bowl of coals for a table.
        return (height >= 50 or side >= 70) and "floorlight" or "toplight"
    end,
    rug = function(_, width, depth, height, side)
        return height <= 40 and side <= 1000 and min(width, depth) >= 60 and "rug" or nil
    end,
    pillow = function(_, _, _, height, side) return side <= 150 and height <= 70 and "pillow" or nil end,
    book = function(_, _, _, height, side) return side <= 80 and height <= 65 and "book" or nil end,
    dish = function(_, _, _, height, side) return side <= 95 and height <= 95 and "dish" or nil end,
    small = function(use, width, depth, height)
        if use == "runner" then return "small" end -- a long cloth for a table
        return GetFloorOrTopRole(width, depth, height, "small", height >= 90 and "filler" or nil)
    end,
    drop = function(_, _, _, height, side) return side <= 160 and height <= 260 and "drop" or nil end,
}
local HANGING_FAMILIES = { light = "chandelier", floorlight = "chandelier", goods = false, dish = false, small = false }

-- Returns nil for what can't be used.
function Planner.GetRole(use, width, depth, height, size)
    local family = Catalog.FAMILY[use]
    if not family then return nil end
    local side = max(width, depth)
    if size and IsHeldAtTop(size) and HANGING_FAMILIES[family] ~= nil then return HANGING_FAMILIES[family] or nil end
    if side > 480 and family ~= "rug" then return nil end
    return ROLES[family](use, width, depth, height, side)
end

------------------------------------------------------------------------
-- Pieces
--
-- A piece is a rectangle on the floor: x, z center; ax, az the way it faces; hw, hd half
-- width and half depth; base and top are heights above the floor. wall and s tell where it
-- stands along a wall. px, pz tell how it follows when the wall distance is changed.
-- zones are places that have to stay free, like the floor in front of a wardrobe.
------------------------------------------------------------------------

local function NewPiece(model, role)
    return {
        model = model, role = role, x = 0, z = 0, ax = 0, az = 1, px = 0, pz = 0,
        hw = model.width / 2, hd = model.depth / 2, base = 0, top = model.height,
    }
end
Planner.NewPiece = NewPiece

local function IsRectInside(room, x, z, ax, az, hd, hw)
    local isInside = Layout.IsInside
    for depth = -1, 1, 2 do
        local edgeX, edgeZ = x + ax * hd * depth, z + az * hd * depth
        if not isInside(room, edgeX + az * hw, edgeZ - ax * hw) then return false end
        if not isInside(room, edgeX - az * hw, edgeZ + ax * hw) then return false end
    end
    if room.isSimple then return true end
    -- In rooms with corners that stick out, a wall may run through the rectangle.
    for i = 1, room.count do
        local wall = room.walls[i]
        local half = wall.length / 2
        if GetOverlap(x, z, ax, az, hd, hw,
            wall.x + wall.dx * half, wall.z + wall.dz * half, wall.dx, wall.dz, half, 0) > 0.5 then return false end
    end
    return true
end
Planner.IsRectInside = IsRectInside

local function IsClearOfMarks(ctx, x, z, ax, az, hd, hw)
    local clear = ctx.clear
    for i = 1, #clear, 3 do
        if GetDistance(clear[i], clear[i + 2], x, z, ax, az, hd, hw) < CLEAR_RADIUS then return false end
    end
    return true
end

Planner.IsClearOfMarks = IsClearOfMarks

local function Hits(list, x, z, ax, az, hd, hw, base, top, group, tolerance)
    local reach = hd + hw
    for i = 1, #list do
        local other = list[i]
        local dx, dz, far = other.x - x, other.z - z, reach + other.hd + other.hw
        if dx < far and dx > -far and dz < far and dz > -far and (not group or other.group ~= group) and base < other.top and top > other.base
            and GetOverlap(x, z, ax, az, hd, hw, other.x, other.z, other.ax, other.az, other.hd, other.hw) > tolerance then
            return true
        end
    end
    return false
end

local function IsFree(ctx, layout, piece)
    local x, z, ax, az, hd, hw = piece.x, piece.z, piece.ax, piece.az, piece.hd, piece.hw
    if Hits(layout.solids, x, z, ax, az, hd, hw, piece.base, piece.top, nil, 1)
        or Hits(layout.hanging, x, z, ax, az, hd, hw, piece.base, piece.top, nil, 1) then return false end
    local zones = layout.zones
    for i = 1, #zones do
        local zone = zones[i]
        if zone.group ~= piece.group
            and GetOverlap(x, z, ax, az, hd, hw, zone.x, zone.z, zone.ax, zone.az, zone.hd, zone.hw) > 5 then
            return false
        end
    end
    -- Tall pieces must not stand in front of a picture.
    local wallPieces, base, top = layout.wallPieces, piece.base, piece.top
    for i = 1, #wallPieces do
        local other = wallPieces[i]
        if top > other.base - 5 and base < other.top
            and GetOverlap(x, z, ax, az, hd, hw,
                other.x, other.z, other.ax, other.az, max(other.hd, PICTURE_SPACE), other.hw + 3) > 0 then
            return false
        end
    end
    return IsRectInside(ctx.room, x, z, ax, az, hd, hw) and IsClearOfMarks(ctx, x, z, ax, az, hd, hw)
end
Planner.IsFree = IsFree
Planner.Hits = Hits

-- Is there free floor ahead of a piece (side 0), or at its right or left (side 1 or -1)?
local function GetZone(piece, reach, side)
    local out = side == 0 and piece.hd + reach / 2 or 0
    local across = side * (piece.hw + reach / 2)
    return piece.x + piece.ax * out + piece.az * across, piece.z + piece.az * out - piece.ax * across,
        side == 0 and reach / 2 or piece.hd, side == 0 and piece.hw or reach / 2
end

local function IsZoneFree(ctx, layout, piece, reach, side)
    local x, z, hd, hw = GetZone(piece, reach, side)
    return IsRectInside(ctx.room, x, z, piece.ax, piece.az, max(1, hd - 6), max(1, hw - 6))
        and not Hits(layout.solids, x, z, piece.ax, piece.az, hd, hw, 0, 150, piece.group, 5)
end
Planner.IsZoneFree = IsZoneFree

local function KeepZone(layout, piece, reach, side)
    local x, z, hd, hw = GetZone(piece, reach, side)
    layout.zones[#layout.zones + 1] = {
        x = x, z = z, ax = piece.ax, az = piece.az, hd = hd, hw = hw, group = piece.group,
    }
end
Planner.KeepZone = KeepZone

local function Use(layout, model, amount)
    layout.used[model] = (layout.used[model] or 0) + amount
    layout.total = layout.total + amount
    if model.limitType then
        layout.placed[model.limitType] = (layout.placed[model.limitType] or 0) + amount
    end
end

-- list: "solids" for what stands on the floor, "flats" for rugs, "tops", "wallPieces", "hanging"
local function Add(layout, piece, list)
    list = layout[list or "solids"]
    list[#list + 1] = piece
    Use(layout, piece.model, 1)
    return piece
end
Planner.Add = Add

-- Takes back the piece that was added last to the ones on the floor.
local function RemoveLast(layout, list)
    Use(layout, table.remove(layout[list or "solids"]).model, -1)
end
Planner.RemoveLast = RemoveLast

------------------------------------------------------------------------
-- Choosing a model
------------------------------------------------------------------------

local function GetLeft(ctx, layout, model)
    local left = model.left - (layout.used[model] or 0)
    if left <= 0 then return left end
    local limitType = model.limitType
    if limitType and ctx.limits[limitType] then
        left = min(left, math.ceil(ctx.limits[limitType] * layout.share) - (layout.placed[limitType] or 0))
    end
    return ctx.most and min(left, layout.allowed - layout.total) or left
end

-- How many of something belong in the room: fewer in one that starts simple, more after many
-- clicks on "Add".
function Planner.GetAmount(ctx, amount, most)
    local density = min(ctx.density, most or MOST_DENSE)
    if density <= 1 then return min(floor(amount), floor(amount * density + 0.5)) end
    return floor(amount * density + 0.5)
end

-- models: a list from ctx.stock (by role) or ctx.uses (by use), may be nil.
-- rate: returns a number for how well a model fits, nil when it doesn't.
-- Models of the room's main style are preferred, and ones that aren't used yet.
local function Pick(ctx, layout, models, rate, param, isMatching)
    if not models then return nil end
    local best, bestScore
    for i = 1, #models do
        local model = models[i]
        if GetLeft(ctx, layout, model) > 0 then
            local score = rate and rate(model, param) or not rate and 0
            if score then
                score = score + ctx.random() * 1.5 + model.fit
                if model.theme == layout.theme then score = score + 1.2 end
                if not isMatching then score = score - (layout.used[model] or 0) end
                if not best or score > bestScore then best, bestScore = model, score end
            end
        end
    end
    return best
end
Planner.Pick = Pick
Planner.GetLeft = GetLeft

-- The same for a list of uses, the best ones first.
local function PickUse(ctx, layout, uses, rate, param, isMatching)
    local isSkipping = #uses > 1 and ctx.random() < SECOND_CHOICE
    for i = isSkipping and 2 or 1, #uses do
        local model = Pick(ctx, layout, ctx.uses[uses[i]], rate, param, isMatching)
        if model then return model end
    end
    return isSkipping and Pick(ctx, layout, ctx.uses[uses[1]], rate, param, isMatching) or nil
end
Planner.PickUse = PickUse

-- The same, but never passes over the best use: for the piece a room is about.
function Planner.PickFirst(ctx, layout, uses, rate, param, isMatching)
    for i = 1, #uses do
        local model = Pick(ctx, layout, ctx.uses[uses[i]], rate, param, isMatching)
        if model then return model end
    end
end

-- Any of the uses, each with the same chance.
function Planner.PickAny(ctx, layout, uses, rate, param)
    local first = floor(ctx.random() * #uses)
    for i = 0, #uses - 1 do
        local model = Pick(ctx, layout, ctx.uses[uses[(first + i) % #uses + 1]], rate, param)
        if model then return model end
    end
end

------------------------------------------------------------------------
-- Finding a spot
------------------------------------------------------------------------

local spots = {}                  -- reused: distances along a wall to try

local function CollectSpots(ctx, layout, wallIndex, length, hw)
    local count = 3
    spots[1], spots[2], spots[3] = length / 2, hw + WALL_GAP, length - hw - WALL_GAP
    -- The walls of a hall are long.
    for s = hw + WALL_STEP, length - hw - WALL_STEP, ctx.hall and 2.5 * WALL_STEP or WALL_STEP do
        count = count + 1
        spots[count] = s
    end
    local solids = layout.solids
    for i = 1, #solids do
        local other = solids[i]
        if other.wall == wallIndex then
            local reach = other.hw + hw + SIDE_GAP
            spots[count + 1], spots[count + 2] = other.s - reach, other.s + reach
            count = count + 2
        end
    end
    return count
end

local function PutOnWall(piece, wall, wallIndex, s, gap)
    local out = piece.hd + gap
    piece.x, piece.z = wall.x + wall.dx * s + wall.nx * out, wall.z + wall.dz * s + wall.nz * out
    piece.ax, piece.az, piece.px, piece.pz = wall.nx, wall.nz, wall.px, wall.pz
    piece.wall, piece.s, piece.isBack = wallIndex, s, true
end
Planner.PutOnWall = PutOnWall

-- Puts a piece with its back to the best free wall spot. rate returns nil for impossible spots.
local function FindWallSpot(ctx, layout, piece, front, rate, noise)
    local best = -huge
    local hw = piece.hw
    local x, z, ax, az, px, pz, wall, s
    for wallIndex = 1, ctx.room.count do
        local side = ctx.room.walls[wallIndex]
        if side.length >= 2 * (hw + WALL_GAP) then
            for i = 1, CollectSpots(ctx, layout, wallIndex, side.length, hw) do
                local along = spots[i]
                if along >= hw and along <= side.length - hw then
                    PutOnWall(piece, side, wallIndex, along, WALL_GAP)
                    local score = rate(ctx, layout, piece, side)
                    if score then
                        score = score + ctx.random() * (noise or 1)
                        if score > best and IsFree(ctx, layout, piece)
                            and (front == 0 or IsZoneFree(ctx, layout, piece, front, 0)) then
                            best = score
                            x, z, ax, az, px, pz = piece.x, piece.z, piece.ax, piece.az, piece.px, piece.pz
                            wall, s = wallIndex, along
                        end
                    end
                end
            end
        end
    end
    if not wall then return false end
    piece.x, piece.z, piece.ax, piece.az, piece.px, piece.pz = x, z, ax, az, px, pz
    piece.wall, piece.s = wall, s
    return true
end
Planner.FindWallSpot = FindWallSpot

-- Distance to the nearest keep-clear mark, which is usually a door.
local function GetDoorDistance(ctx, x, z)
    local best = huge
    local clear = ctx.clear
    for i = 1, #clear, 3 do
        local dx, dz = clear[i] - x, clear[i + 2] - z
        best = min(best, dx * dx + dz * dz)
    end
    return sqrt(best)
end
Planner.GetDoorDistance = GetDoorDistance

-- 1 in the middle of the wall, 0 at its ends.
function Planner.GetCentering(piece, wall)
    return 1 - abs(piece.s - wall.length / 2) / (wall.length / 2)
end

-- Does it stand right next to something at the same wall?
local function IsBesideSolid(layout, piece, role)
    local solids, wall, s, hw = layout.solids, piece.wall, piece.s, piece.hw
    for i = 1, #solids do
        local other = solids[i]
        if other.wall == wall and (not role or other.role == role)
            and abs(other.s - s) - other.hw - hw <= SIDE_GAP + 3 then
            return true
        end
    end
    return false
end
Planner.IsBesideSolid = IsBesideSolid

local function GetEndGap(piece, wall)
    return min(piece.s, wall.length - piece.s) - piece.hw
end
Planner.GetEndGap = GetEndGap

-- Puts a piece next to another one, back to back with it if possible.
-- side: 1 its right, -1 its left. Both have to be free of other things.
local function PutBeside(ctx, layout, piece, target, side, gap)
    piece.ax, piece.az, piece.px, piece.pz = target.ax, target.az, target.px, target.pz
    piece.group = target.group
    local across = side * (target.hw + gap + piece.hw)
    local wall = target.wall and not target.isCorner and ctx.room.walls[target.wall]
    if wall then
        -- Where a wall ends at a corner that points into the room, there's nothing behind the piece.
        local x, z = target.x + target.az * across, target.z - target.ax * across
        piece.s = (x - wall.x) * wall.dx + (z - wall.z) * wall.dz
        if piece.s < piece.hw - 5 or piece.s > wall.length - piece.hw + 5 then
            piece.s = nil
            return false
        end
    end
    -- Backs in line, then centers, then fronts. In a corner there's only space further ahead.
    for step = 0, target.isCorner and 5 or 2 do
        local out = step <= 2 and (piece.hd - target.hd) * (1 - step) or target.hd - piece.hd + (step - 2) * 15
        piece.x = target.x + target.ax * out + target.az * across
        piece.z = target.z + target.az * out - target.ax * across
        if IsFree(ctx, layout, piece) then
            if step == 0 and target.wall then
                wall = ctx.room.walls[target.wall]
                piece.wall, piece.isBack = target.wall, true
                piece.s = (piece.x - wall.x) * wall.dx + (piece.z - wall.z) * wall.dz
            else
                piece.s = nil
            end
            return true
        end
    end
    piece.s = nil
    return false
end
Planner.PutBeside = PutBeside

-- Puts a piece ahead of another one. facing: 1 looks the same way, -1 looks back at it.
local function PutAhead(ctx, layout, piece, target, gap, across, facing)
    local out = target.hd + gap + piece.hd
    piece.ax, piece.az = target.ax * facing, target.az * facing
    piece.px, piece.pz, piece.group = target.px, target.pz, target.group
    piece.x = target.x + target.ax * out + target.az * across
    piece.z = target.z + target.az * out - target.ax * across
    return IsFree(ctx, layout, piece)
end
Planner.PutAhead = PutAhead

------------------------------------------------------------------------
-- The steps of a room's style
------------------------------------------------------------------------

local SPREAD = 4                  -- how much chance there is in the order of the steps

local function CountRole(layout, role, flag)
    local count = 0
    for _, piece in ipairs(layout.solids) do
        if piece.role == role and (not flag or piece[flag]) then count = count + 1 end
    end
    return count
end

-- Furniture that was there before counts for the step that would have brought it.
local FIXED_ROLES = { bed = "bed", table = "table", desk = "desk", office = "desk", sitting = "sofa", bar = "counter", line = "counter", hearth = "hearth" }

local function IsOfStep(piece, step)
    if not piece.isFixed then return piece.step == step end
    if piece.part and piece.part == step.key then return true elseif piece.part == "" or piece.part == "head" then return false end
    if step.uses then
        for _, use in ipairs(step.uses) do
            if piece.model.kind == use then return true end
        end
        return false
    end
    return piece.role ~= nil and piece.role == (step.role or FIXED_ROLES[step.group])
end

local function CountStep(layout, step)
    local count = 0
    for _, piece in ipairs(layout.solids) do
        if IsOfStep(piece, step) then count = count + 1 end
    end
    return count
end

local function GetCoverage(layout)
    local area = 0
    for _, piece in ipairs(layout.solids) do
        if piece.base < 100 then area = area + piece.hw * piece.hd * 4 end
    end
    return area
end
Planner.GetCoverage = GetCoverage

local function OrderSteps(ctx)
    for i, step in ipairs(ctx.steps) do
        ctx.order[i] = step
        ctx.turns[step] = step.first + ctx.random() * SPREAD + (step.isWanted and SPREAD or 0)
    end
    table.sort(ctx.order, ctx.isEarlier)
end

-- Groups that stand around the walls.
local AT_WALLS = { wall = true, nook = true, seat = true, sidetable = true, pile = true, row = true }
-- Of these a room can always take some more. Nobody needs another bed because of a few clicks.
local GROWING = { wall = true, nook = true, seat = true, sidetable = true, pile = true, row = true, sitting = true }

-- Adds one group. Returns false when there are enough, or no place is left. The first piece
-- a group adds stands for it.
local function Furnish(ctx, layout, step)
    if ctx.most and layout.total >= layout.mostOnFloor then return false end
    local isAtWalls = step.group == "wall" or not ctx.hall and AT_WALLS[step.group]
    -- What a room has only one of, like a cradle, stays the only one.
    local isGrowing = (step.isGrowing or GROWING[step.group]) and step.per < 1000
    local most = step.most + Planner.GetAmount(ctx, (isAtWalls and ctx.wallArea or ctx.room.area) / M2 / step.per, isGrowing and MOST_DENSE or 1)
    if ctx.hall and not step.isExact and (step.group == "island" or step.group == "center") then
        most = max(most, floor(ctx.room.area / M2 / IN_HALL * min(1, max(ctx.density, 0.6))))
    end
    if GetCoverage(layout) >= layout.fullness or CountStep(layout, step) >= most then return false end
    local before = #layout.solids
    if not Planner.GROUPS[step.group](ctx, layout, step) or #layout.solids == before then return false end
    layout.solids[before + 1].step = step
    return true
end

------------------------------------------------------------------------
-- Tries
------------------------------------------------------------------------

local function NewLayout(ctx)
    local layout = {
        solids = {}, zones = {}, flats = {}, tops = {}, wallPieces = {}, hanging = {},
        used = {}, placed = {}, total = 0, groups = ctx.fixedGroups, share = BIG_SHARE, slots = ctx.slots,
    }
    if ctx.most then
        layout.mostOnFloor = math.ceil(ctx.most * (ctx.isAdding and FLOOR_SHARE_LATER or FLOOR_SHARE))
        -- The last group may be finished.
        layout.allowed = min(ctx.most, layout.mostOnFloor + 6)
    end
    layout.count = function(role, flag) return CountRole(layout, role, flag) end
    for _, piece in ipairs(ctx.fixed) do
        local list = layout[piece.list]
        list[#list + 1] = piece
    end
    return layout
end

-- What people walk up to. In front of these the floor stays free.
Planner.USED_BY_PEOPLE = {
    bed = true, table = true, desk = true, sofa = true, bookcase = true, tall = true, dresser = true, trunk = true, chair = true,
    counter = true, hearth = true, stand = true,
}

-- Furniture that was there before gets its zones, and companions when it lacks them.
local function CompleteFixed(ctx, layout)
    for i = 1, #ctx.fixed do
        local piece = ctx.fixed[i]
        if piece.list == "solids" and Planner.USED_BY_PEOPLE[piece.role] then KeepZone(layout, piece, 65, 0) end
        if piece.model.kind == "throne" and piece.wall and ctx.style.set.throne then Planner.KeepAisle(ctx, layout, piece, piece.group) end
    end
    for i = 1, #ctx.fixed do
        local piece = ctx.fixed[i]
        if piece.list == "solids" and (piece.role == "bed" or piece.role == "desk" or piece.role == "table") then
            Planner.AddCompanions(ctx, layout, piece)
        end
    end
end

-- Furniture that was there before makes one group each. Chairs belong to the table they stand at.
local function GroupFixed(ctx)
    ctx.fixedGroups = 0
    for _, piece in ipairs(ctx.fixed) do
        if piece.list == "solids" and piece.role then
            ctx.fixedGroups = ctx.fixedGroups + 1
            piece.group = ctx.fixedGroups
        end
    end
    for _, chair in ipairs(ctx.fixed) do
        for _, desk in ipairs(chair.list == "solids" and chair.role == "chair" and ctx.fixed or {}) do
            if desk.list == "solids" and (desk.role == "table" or desk.role == "desk")
                and (desk.x - chair.x) * chair.ax + (desk.z - chair.z) * chair.az > 0
                and GetDistance(chair.x, chair.z, desk.x, desk.z, desk.ax, desk.az, desk.hd, desk.hw) < chair.hd + 45 then
                chair.group = desk.group
                break
            end
        end
    end
end

local function GetFullness(ctx)
    local most = (ctx.style.full or MOST_FULL) * ctx.crowd
    return ctx.room.area * (most - (MOST_FULL - LEAST_FULL) * (ctx.isAdding and 0.5 or 1) * ctx.random())
end

-- The floor to dance on.
local function KeepMiddle(ctx, layout)
    local hall = ctx.hall
    if hall then
        layout.zones[#layout.zones + 1] = {
            x = hall.x, z = hall.z, ax = hall.ax, az = hall.az, hd = hall.length * 0.3, hw = min(180, hall.width * 0.17), group = 0,
        }
        return
    end
    local half = sqrt(ctx.room.area) * FREE_MIDDLE
    layout.zones[#layout.zones + 1] = {
        x = ctx.middleX, z = ctx.middleZ, ax = ctx.room.longest.nx, az = ctx.room.longest.nz, hd = half, hw = half, group = 0,
    }
end

local function StartFresh(ctx)
    local layout = NewLayout(ctx)
    layout.theme = ctx.themes[floor(ctx.random() * #ctx.themes) + 1]
    layout.fullness = GetFullness(ctx)
    if ctx.style.keepMiddle then KeepMiddle(ctx, layout) end
    CompleteFixed(ctx, layout)
    return layout
end

-- A copy of the best room without some of its groups. The dressing is always made new.
local function StartFromBest(ctx)
    local best = ctx.best
    local layout = NewLayout(ctx)
    layout.theme, layout.fullness, layout.groups = best.theme, best.fullness, best.groups
    layout.slots = best.slots
    if ctx.random() < 0.3 then layout.fullness = GetFullness(ctx) end
    local dropped = ctx.dropped
    for group = 1, best.groups do
        dropped[group] = group > ctx.fixedGroups and ctx.random() < 0.3
    end
    if ctx.hall then
        -- The middle of a hall stays as it is, or all of it is made new.
        local isNew = ctx.random() < NEW_HALL
        layout.isHallDone = not isNew
        for _, piece in ipairs(best.solids) do
            if piece.isInHall then dropped[piece.group] = isNew and not piece.wall end
        end
    end
    for _, piece in ipairs(best.solids) do
        if not piece.isFixed and not piece.isDressing and not dropped[piece.group] then Add(layout, piece) end
    end
    for _, zone in ipairs(best.zones) do
        if not dropped[zone.group] then layout.zones[#layout.zones + 1] = zone end
    end
    return layout
end

-- Adds to the room: grid, points spread over the floor as x, z, x, z, ...; middleX, middleZ,
-- the middle of the floor; isSimple, true when no corner sticks out into the room.
function Planner.FindMiddle(room)
    room.isSimple = true
    local minX, maxX, minZ, maxZ = huge, -huge, huge, -huge
    for _, corner in ipairs(room.corners) do
        if not corner.isInner then room.isSimple = false end
        minX, maxX = min(minX, corner.x), max(maxX, corner.x)
        minZ, maxZ = min(minZ, corner.z), max(maxZ, corner.z)
    end
    local grid = {}
    local step = max(35, sqrt(room.area) / 14)
    for x = minX + step / 2, maxX, step do
        for z = minZ + step / 2, maxZ, step do
            if Layout.IsInside(room, x, z) then grid[#grid + 1], grid[#grid + 2] = x, z end
        end
    end
    room.grid, room.middleX, room.middleZ = grid, room.x, room.z
    -- The distances to the walls, for each point of the grid and then for the middle.
    local gaps, widest = {}, 0
    for i = 1, #grid, 2 do
        local gap = Layout.GetWallGap(room, grid[i], grid[i + 1])
        gaps[#gaps + 1] = gap
        if not room.isSimple and gap > widest then widest, room.middleX, room.middleZ = gap, grid[i], grid[i + 1] end
    end
    gaps[#gaps + 1] = Layout.GetWallGap(room, room.middleX, room.middleZ)
    room.gaps = gaps
end

-- Leaves only what the room's style can use: ctx.stock by role, ctx.uses by use.
local function ChooseStock(ctx)
    local style, stock = ctx.style, {}
    ctx.uses = {}
    for role, models in pairs(ctx.stock) do
        for _, model in ipairs(models) do
            if Styles.TakesModel(style, model, ctx.useOdd) then
                stock[role] = stock[role] or {}
                table.insert(stock[role], model)
                model.fit = style.fit[model.kind] or 0
                -- Lanterns that could hang on a wall are listed twice.
                if role ~= "sconce" or not model.canHang then
                    ctx.uses[model.kind] = ctx.uses[model.kind] or {}
                    table.insert(ctx.uses[model.kind], model)
                    model.role = role
                end
            end
        end
    end
    ctx.stock = stock
end

local SIDES_FROM = 2                -- clicks, so the first "Add" doesn't bring them yet
local COLONNADE = { "colonnade", group = "colonnade", first = 16, most = 1, per = 100000 }

local function GetWallLength(room)
    local length = 0
    for i = 1, room.count do length = length + room.walls[i].length end
    return length
end

-- input:
--   room          from Layout.GetRoom
--   clear         keep-clear marks, flat x, y, z
--   style         from AutoDecorator_Styles.lua
--   stock         role -> list of models: dataId, kind (its use), theme, left, width, depth, height,
--                 limitType, and surface, how high above its bottom things can stand on it
--   fixed         pieces that are already there, see GetFixed in AutoDecorator_Stock.lua
--   limits        limitType -> how many more pieces the house takes
--   paintingHeight, ceiling (nil when unknown), random (returns 0 to 1)
--   choice        of the style's option, see AutoDecorator_Styles.lua; nil for the usual one
--   amount        how many pieces a room starts with, the main things first; "all": as many as fit;
--                 nil: large rooms start simple, small ones get all
--   isAdding      true: the room was furnished before, and gets more, no matter what amount says
--   placed        how many of the addon's pieces stand in the room
--   clicks        how many clicks on Decorate and Add brought them
--   slots         best.slots of the plan from before, so that groups in a hall stay in line
--   isLate        set this to end after the try that's being made
function Planner.Start(input)
    local ctx = input
    ctx.style = ctx.style or Styles.Get("mixed")
    ctx.choice = ctx.choice or Styles.GetChoice(ctx.style)
    ChooseStock(ctx)
    ctx.order, ctx.turns, ctx.dropped, ctx.oneUse = {}, {}, {}, {}
    ctx.isEarlier = function(a, b) return ctx.turns[a] > ctx.turns[b] end
    ctx.tries, ctx.best, ctx.bestScore = 0, nil, -huge

    Planner.FindMiddle(ctx.room)
    ctx.grid, ctx.middleX, ctx.middleZ = ctx.room.grid, ctx.room.middleX, ctx.room.middleZ
    Planner.FindHall(ctx)
    local hall = ctx.hall
    if hall then ctx.middleX, ctx.middleZ = hall.x, hall.z end
    -- What stands in the middle of a hall takes the place of the small groups.
    local steps, hallStep = Styles.GetSteps(ctx.style, ctx.choice)
    hallStep = hall and hallStep
    ctx.steps = {}
    for _, step in ipairs(steps) do
        if ctx.room.area >= (step.from or 0) * M2 and ctx.room.area < (step.to or huge) * M2
            and not (hallStep and hallStep.instead[step.group] and not step.isExact) then
            ctx.steps[#ctx.steps + 1] = step
        end
    end
    if hallStep then table.insert(ctx.steps, 1, hallStep) end
    ctx.mostTries = hall and HALL_TRIES or TRIES
    local area = ctx.room.area / M2
    ctx.wallArea = ctx.room.area
    ctx.isSpacious = not hall and (ctx.style.isCozy or ctx.choice.mode == "cozy") and area > COZY
    if hall then
        ctx.wallArea = min(ctx.room.area, WALL_SHARE * GetWallLength(ctx.room))
    elseif ctx.isSpacious then
        ctx.wallArea = (COZY + (area - COZY) * COZY_SHARE) * M2
    end

    ctx.most, ctx.density = nil, 1
    local usual = floor(LARGE_START + area / LARGE_START_PER)
    local start = ctx.amount or area >= Planner.LARGE and usual or "all"
    local placed = ctx.placed or 0
    if start ~= "all" then
        -- The limit is only for the first build. What a click on "Add" brings depends on the room.
        -- Pieces that couldn't be put away count, too.
        ctx.most = max(LEAST_MORE, ctx.isAdding and floor(max(usual / 2, placed * MORE_SHARE)) or start - placed)
        ctx.density = min(1, (placed + ctx.most) / (FULL_ROOM + FULL_PER_M2 * min(area, WALL_SHARE * GetWallLength(ctx.room) / M2)))
    end
    if ctx.isAdding then
        local clicks = ctx.clicks or 1
        ctx.density = min(MOST_DENSE, max(ctx.density, (ctx.most and FIRST_CLICK or 1) + PER_CLICK * clicks))
    end
    ctx.crowd = min(1.4, max(1, ctx.density))
    if not ctx.isAdding then ctx.slots = nil end
    if hall and not (ctx.most and ctx.isAdding) then table.insert(ctx.steps, 1, COLONNADE) end
    if hallStep and ctx.isAdding then
        ctx.steps[#ctx.steps + 1] = { "more", group = "more", first = 8, most = 99, per = 100000, uses = hallStep.uses,
            shapes = hallStep.shapes, aisle = hallStep.aisle, front = hallStep.front }
    end
    -- Tables beside the long one only come once the room has the rest.
    if hallStep and ctx.most and ctx.isAdding and hallStep.shapes.one and not hallStep.aisle and (ctx.clicks or 1) >= SIDES_FROM then
        ctx.steps[#ctx.steps + 1] = { "sides", group = "sides", first = 3, most = 1, per = 100000, tables = hallStep.uses }
    end

    -- Every style you own big pieces of can become the main one, the common ones more often.
    ctx.themes = {}
    for _, role in ipairs({ "bed", "table", "desk", "sofa", "counter", "bookcase", "tall", "dresser", "chair", "stand" }) do
        for _, model in ipairs(ctx.stock[role] or {}) do ctx.themes[#ctx.themes + 1] = model.theme end
    end
    if #ctx.themes == 0 then ctx.themes[1] = false end
    ctx.hasTableChairs = false
    for _, model in ipairs(ctx.stock.chair or {}) do
        if model.left > 0 and Planner.RateTableChair(model, 1) then ctx.hasTableChairs = true end
    end
    GroupFixed(ctx)
    return ctx
end

-- Does a small part of a try, so that the game never stands still: one group of furniture, or
-- one part of the dressing. Returns true when all tries are done; the result is in ctx.best.
function Planner.Step(ctx)
    local layout = ctx.layout
    if not layout then
        ctx.tries, ctx.part = ctx.tries + 1, 1
        ctx.layout = ctx.best and ctx.tries > FRESH_TRIES and StartFromBest(ctx) or StartFresh(ctx)
        OrderSteps(ctx)
        return false
    end
    local step, dress = ctx.order[ctx.part], Planner.DRESSING[ctx.part - #ctx.order]
    if step or dress then
        if dress and ctx.most and layout.part ~= dress then
            layout.part = dress
            layout.allowed = layout.total + math.ceil((ctx.most - layout.total) * (Planner.SHARES[dress] or 1))
        end
        -- Both return true when they want to be called again.
        local isMore
        if step then isMore = Furnish(ctx, layout, step) else isMore = dress(ctx, layout) end
        if not isMore then ctx.part = ctx.part + 1 end
        return false
    end
    local score = Planner.GetScore(ctx, layout)
    if score > ctx.bestScore then ctx.best, ctx.bestScore = layout, score end
    ctx.layout = nil
    return ctx.tries >= ctx.mostTries or ctx.isLate == true
end

function Planner.GetProgress(ctx)
    return ctx.tries / ctx.mostTries
end

local function HasChandelier(layout)
    for _, piece in ipairs(layout.hanging) do
        if piece.role == "chandelier" then return true end
    end
    return false
end
Planner.HasChandelier = HasChandelier

-- Why a chandelier you own doesn't hang in the room, or nil.
function Planner.GetChandelierProblem(ctx)
    local lowest
    for _, model in ipairs(ctx.stock.chandelier or {}) do
        if (model.kind == "chandelier" or model.kind == "hanglight") and model.left > 0 then lowest = min(lowest or huge, model.height) end
    end
    if not lowest or HasChandelier(ctx.best) then return nil end
    if not ctx.ceiling then return "To hang your chandelier, set the ceiling height." end
    if ctx.ceiling - lowest < Planner.HANGING_MIN then return "The ceiling is too low for your chandelier." end
    return "Found no free place for your chandelier."
end

-- Tells when there's less of something than the room's setting asks for, else returns nil.
function Planner.GetChoiceProblem(ctx)
    for _, step in ipairs(ctx.steps) do
        -- A pair that was there before isn't marked as one.
        local wanted = step.isPair and not ctx.isAdding and 2 or step.isWanted and step.isExact and step.most or 0
        local count = wanted > 0 and CountStep(ctx.best, step) or 0
        for _, piece in ipairs(step.isPair and ctx.best.solids or {}) do
            if piece.centerX then count = 2 end
        end
        if count < wanted then
            return string.format("%s %d instead of %d. You don't own more, or there's no space.", ctx.style.option.title, count, wanted)
        end
    end
end

-- Did the room only stay simple because it was meant to? Then the next click on Add brings more.
function Planner.HasMore(ctx)
    return ctx.most ~= nil and ctx.best.total >= ctx.most * 0.5
end

-- Is one of these in the room? names: uses, or roles.
local function HasAny(layout, names)
    for _, list in ipairs({ layout.solids, layout.tops, layout.wallPieces, layout.flats, layout.hanging }) do
        for _, piece in ipairs(list) do
            for _, name in ipairs(names) do
                if piece.role == name or piece.model.kind == name then return true end
            end
        end
    end
    return false
end
Planner.HasAny = HasAny

-- What would improve the room most, best first. Texts for the player.
function Planner.GetWishes(ctx)
    local layout, wishes = ctx.best, {}
    local function Wish(isMissing, text)
        if not isMissing or #wishes >= 3 then return end
        for _, wish in ipairs(wishes) do
            if wish == text then return end
        end
        wishes[#wishes + 1] = text
    end
    for index, need in ipairs(ctx.style.needs) do
        -- Light comes before the details.
        if index == 3 then Wish(#Planner.CollectLights(layout) / 3 < 2 + ctx.room.area / M2 / 14, "candles or lamps") end
        Wish(not HasAny(layout, need.uses), need.text)
    end
    local count = layout.count
    Wish(#Planner.CollectLights(layout) / 3 < 2 + ctx.room.area / M2 / 14, "candles or lamps")
    Wish(ctx.style.isMixed and Planner.CountRugs(layout) == 0, "a rug")
    if ctx.style.isMixed then
        Wish(count("chair") + count("sofa") < 2, "chairs")
        Wish(count("sidetable") == 0, "a small table")
    end
    Wish((layout.emptyCases or 0) > 0, "books or jars for the shelves")
    Wish(ctx.ceiling and not ctx.stock.chandelier and not HasChandelier(layout), "a chandelier")
    Wish(Planner.CountRugs(layout) == 0 and not ctx.style.isWorkplace and not ctx.style.noRugs, "a rug")
    Wish(#layout.wallPieces < ctx.room.count - 1, "things for the walls")
    if ctx.style.isMixed then Wish(count("bookcase") == 0, "a bookcase") end
    Wish(#layout.tops < 5, "small things for the tables")
    Wish(count("filler") == 0, "a potted plant or a basket")
    return wishes
end

-- Four digits are plenty, and keep the saved file small.
local function Shorten(value)
    return floor(value * 10000 + 0.5) / 10000
end

-- The finished room as a list of spots for Layout.Place, in the order to put them down.
function Planner.GetResult(ctx)
    local layout, result = ctx.best, {}
    local room = ctx.room
    for _, list in ipairs({ layout.flats, layout.solids, layout.wallPieces, layout.tops, layout.hanging }) do
        for _, piece in ipairs(list) do
            if not piece.isFixed then
                local back = piece.isBack and piece.hd or 0
                local x, z = piece.x - piece.ax * back, piece.z - piece.az * back
                local on = piece.on or piece
                result[#result + 1] = {
                    dataId = piece.model.dataId, collectibleId = piece.model.collectibleId,
                    kind = piece.model.kind, role = piece.role,
                    -- Which step brought it, so that the next click on Add can count.
                    part = list == layout.solids and (piece.isHead and "head" or piece.step and piece.step.key or "") or nil,
                    x = Shorten(x), z = Shorten(z), yaw = Shorten(math.atan2(piece.ax, piece.az)),
                    y = Shorten(Layout.GetFloor(room, on.x, on.z) + (piece.isMiddle and (piece.base + piece.top) / 2
                        or piece.isTop and piece.top or piece.base)),
                    px = Shorten(piece.px), pz = Shorten(piece.pz), wallDistance = room.wallDistance,
                    isBack = piece.isBack, isMiddle = piece.isMiddle, isTop = piece.isTop,
                    height = (piece.isMiddle or on.isMiddle) and ctx.paintingHeight or nil,
                    ceiling = piece.isTop and ctx.ceiling or nil,
                    onModel = piece.on and piece.on.model.dataId, lift = piece.on and piece.on.model.lift or nil,
                    isStanding = piece.isStanding, lean = piece.lean and Shorten(piece.lean) or nil,
                    tilt = piece.tilt and Shorten(piece.tilt) or nil,
                }
            end
        end
    end
    return result
end
