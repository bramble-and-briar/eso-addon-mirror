-- Auto Decorator: groups of furniture that belong together, like a table with its chairs or a
-- bar with its stools. Pure math, no game calls.
--
-- Each function in GROUPS adds one group to a layout, or returns false when there's no place
-- or nothing to build it from. step is one of the steps in AutoDecorator_Styles.lua.

local AD = AutoDecorator
local Layout, Split, Planner = AD.Layout, AD.Split, AD.Planner
local GROUPS = {}
Planner.GROUPS = GROUPS

local BESIDE_BED = 65             -- free floor to get into bed
local CHAIR_WIDTH = 78            -- table edge per person
local WIDEST_CHAIR = 150          -- that still goes to a table
local END_TABLE_WIDTH = 135       -- widest table that goes next to a bed or a chair
local BIG_TABLE = 200             -- smaller ones stand at a wall, this and larger ones may stand free
local MIDDLE_ROOM = 40            -- m2 a room needs for a table in its middle
local TABLE_SHARE = 0.12          -- of the floor, for the largest table
local LEG_ROOM = 45               -- between a seat and the low table in front of it
local BY_THE_FIRE = 120           -- between a fireplace and what stands in front of it
local BEHIND_BAR = 105            -- for the keeper
local BAR_PLACE = 80              -- width of the counter per stool
local M2 = 10000                  -- cm2

local abs, sqrt, floor, min, max, huge = math.abs, math.sqrt, math.floor, math.min, math.max, math.huge
local GetDistance = Layout.GetDistance
local Pick, PickUse, PickAny, GetLeft = Planner.Pick, Planner.PickUse, Planner.PickAny, Planner.GetLeft
local NewPiece, Add, RemoveLast = Planner.NewPiece, Planner.Add, Planner.RemoveLast
local IsFree, IsZoneFree, KeepZone, IsRectInside = Planner.IsFree, Planner.IsZoneFree, Planner.KeepZone, Planner.IsRectInside
local FindWallSpot, PutBeside, PutAhead = Planner.FindWallSpot, Planner.PutBeside, Planner.PutAhead
local GetDoorDistance, GetEndGap, GetCentering = Planner.GetDoorDistance, Planner.GetEndGap, Planner.GetCentering
local IsBesideSolid, Hits = Planner.IsBesideSolid, Planner.Hits
local WALL_GAP = Planner.WALL_GAP

------------------------------------------------------------------------
-- How well a model fits a place
------------------------------------------------------------------------

local function RateBig(model)
    return min(3, model.width * model.depth / M2)
end

local function RateNarrow(model, width)
    return model.width <= width and 0 or nil
end

-- Real beds first.
local function RateBed(model)
    return RateBig(model) - (model.kind == "bedroll" and 3 or 0)
end

-- Real nightstands first, then other small tables, the smaller the better.
local function RateNightstand(model, bed)
    if model.width > END_TABLE_WIDTH or model.depth > bed.hd or not model.surface then return nil end
    return (model.kind == "nightstand" and 2 or 0) - abs(model.height - 75) / 40 - max(0, model.width - 70) / 30
end

-- Tables to put something down next to a chair.
local function RateEndTable(model, width)
    if model.width > width or not model.surface then return nil end
    return (model.kind == "endtable" and 1 or 0) - abs(model.surface - 75) / 50
end

local CHAIR_RATES = { chair = 1, stool = 0.2, armchair = -0.3, barstool = -1.5, throne = -5, bench = -3, pew = -4, sofa = -5 }

-- Matching chairs look best, so a model you own enough of comes first. Armchairs and thrones
-- only when there's nothing smaller.
local function RateTableChair(model, wanted)
    if model.width > WIDEST_CHAIR or model.depth > WIDEST_CHAIR or model.kind == "throne" then return nil end
    return min(model.left, wanted) * 1.5 - max(0, model.width - 90) / 20 + (CHAIR_RATES[model.kind] or 0)
end
Planner.RateTableChair = RateTableChair

-- A chair to sit in for a while.
local function RateNookSeat(model)
    if model.kind == "bench" or model.kind == "pew" then return nil end
    return RateBig(model) + (model.kind == "armchair" and 2.5 or (model.kind == "stool" or model.kind == "barstool") and -2
        or model.kind == "throne" and -3.5 or 0)
end

------------------------------------------------------------------------
-- Where at a wall something looks best
------------------------------------------------------------------------

local SPOTS = {}

function SPOTS.center(_, _, piece, wall)
    return GetCentering(piece, wall) * 1.2
end

function SPOTS.corner(_, layout, piece, wall)
    return GetEndGap(piece, wall) < 40 and 1.5 or IsBesideSolid(layout, piece) and 0.8 or 0
end

-- Shelves in a row look built in. Alone, they go near a corner.
function SPOTS.row(_, layout, piece, wall)
    if IsBesideSolid(layout, piece, piece.role) then return 2.5 end
    return GetEndGap(piece, wall) < 40 and 1 or 0
end

-- What people should look at first: centered, and across from the door.
function SPOTS.focus(ctx, _, piece, wall)
    return GetCentering(piece, wall) * 3 + min(GetDoorDistance(ctx, piece.x, piece.z), 1200) / 350 + wall.length / 1200
end

-- The same, but in a hall it's the middle of one of its ends, best the one away from the doors.
function SPOTS.head(ctx, layout, piece, wall)
    local hall = ctx.hall
    if hall then
        local x, z = piece.x - hall.x, piece.z - hall.z
        local across, facing = abs(x * hall.az - z * hall.ax), wall.nx * hall.ax + wall.nz * hall.az
        if abs(facing) > 0.95 and across < 60 then return 20 - across / 20 - facing * 3 end
    end
    return SPOTS.focus(ctx, layout, piece, wall)
end

-- With space on both sides, like in a museum.
function SPOTS.spaced(_, layout, piece, wall)
    local nearest = GetEndGap(piece, wall)
    local solids, wallIndex, s, hw = layout.solids, piece.wall, piece.s, piece.hw
    for i = 1, #solids do
        local other = solids[i]
        if other.wall == wallIndex then nearest = min(nearest, abs(other.s - s) - other.hw - hw) end
    end
    return min(nearest, 200) / 100 + GetCentering(piece, wall) * 0.4
end

function SPOTS.long(_, _, piece, wall)
    return GetCentering(piece, wall) * 0.8 + min(wall.length, 1200) / 400
end

-- By role: where it goes, and how much floor stays free in front of it.
local USUAL_SPOTS = { bookcase = "row", tall = "corner", trunk = "corner", dresser = "center", stand = "spaced", hearth = "focus", filler = "corner",
    counter = "long", sofa = "center", chair = "corner", sidetable = "corner", desk = "center", small = "corner" }
local FRONTS = { desk = 130, bookcase = 75, tall = 80, dresser = 75, trunk = 60, counter = 100, hearth = BY_THE_FIRE, stand = 85, sidetable = 60,
    sofa = 100, filler = 30, chair = 75, small = 10 }

-- The same spots, but best close to what it belongs to, like kegs to the bar.
local function GetSpots(layout, spot, near)
    local rate = SPOTS[spot]
    if not near or layout.count(near) == 0 then return rate end
    return function(ctx, _, piece, wall)
        local nearest, solids, x, z = huge, layout.solids, piece.x, piece.z
        for i = 1, #solids do
            local other = solids[i]
            if other.role == near then
                nearest = min(nearest, GetDistance(x, z, other.x, other.z, other.ax, other.az, other.hd, other.hw))
            end
        end
        return rate(ctx, layout, piece, wall) - min(nearest, 1500) / 150
    end
end

------------------------------------------------------------------------
-- Building a group
------------------------------------------------------------------------

local function StartGroup(layout, piece)
    layout.groups = layout.groups + 1
    piece.group = layout.groups
end

-- A place for a whole group. It's searched like a piece, then filled.
local function NewArea(layout, width, depth)
    local area = { x = 0, z = 0, ax = 0, az = 1, px = 0, pz = 0, hw = width / 2, hd = depth / 2, base = 0, top = 170 }
    StartGroup(layout, area)
    return area
end

-- Other groups stay out of it.
local function KeepArea(layout, area)
    layout.zones[#layout.zones + 1] = {
        x = area.x, z = area.z, ax = area.ax, az = area.az, hd = area.hd, hw = area.hw, group = area.group,
    }
end

-- Puts a model into an area. side: its middle from the middle of the area, to the right. out:
-- its middle from the area's back. quarter: 0 looks the same way as the area, 1 to the area's
-- right, 2 back, 3 to its left. Returns the piece, or nil when something is in the way.
local function PutIn(ctx, layout, area, model, role, side, out, quarter)
    local piece = NewPiece(model, role)
    local ax, az = area.ax, area.az
    if GetLeft(ctx, layout, model) < 1 then return nil end
    out = out - area.hd
    piece.x, piece.z = area.x + ax * out + az * side, area.z + az * out - ax * side
    if quarter == 1 then ax, az = az, -ax elseif quarter == 2 then ax, az = -ax, -az elseif quarter == 3 then ax, az = -az, ax end
    piece.ax, piece.az, piece.px, piece.pz, piece.group = ax, az, area.px, area.pz, area.group
    if not IsFree(ctx, layout, piece) then return nil end
    if area.wall and quarter == 0 and out + area.hd - piece.hd < 3 then
        piece.wall, piece.s, piece.isBack = area.wall, area.s + side * area.along, true
    end
    return Add(layout, piece)
end

-- Finds a place at a wall for an area. front: free floor it needs ahead of it.
local function FindArea(ctx, layout, area, rate, noise, front)
    if not FindWallSpot(ctx, layout, area, front or 0, rate, noise) then return false end
    -- The way along the wall and the area's right side may be opposite.
    local wall = ctx.room.walls[area.wall]
    area.along = wall.dx * area.az - wall.dz * area.ax > 0 and 1 or -1
    return true
end

-- Finds the place with the most free floor around a piece. Returns whether there is one.
-- least: the smallest distance between its middle and a wall, beyond its own size.
-- piece.isCentered: as close to the middle of the room as possible.
local function PutInMiddle(ctx, layout, piece, margin, least)
    if ctx.hall then return Planner.PutOnLine(ctx, layout, piece, margin) end
    local best, bestX, bestZ, bestAx, bestAz = -huge
    local room, grid, gaps, solids = ctx.room, ctx.grid, ctx.room.gaps, layout.solids
    local hw, hd = piece.hw, piece.hd
    least = least or 60
    for turn = 1, 2 do
        local ax, az = room.longest.nx, room.longest.nz
        if turn == 2 then ax, az = az, -ax end
        for i = 1, #grid + 2, 2 do
            local x, z = grid[i] or ctx.middleX, grid[i + 1] or ctx.middleZ
            local space = min(gaps[(i + 1) / 2], 400)
            if space > hd + least then
                -- With less space than this, even luck can't make it the best place.
                local enough = max(hd, (best - 0.8) * 100)
                local k, count = 1, #solids
                while space >= enough and k <= count do
                    local other = solids[k]
                    local distance = GetDistance(x, z, other.x, other.z, other.ax, other.az, other.hd, other.hw)
                    if distance < space then space = distance end
                    k = k + 1
                end
                local score = space / 100 + ctx.random() * 0.8
                if piece.isCentered then score = score - sqrt((x - ctx.middleX) ^ 2 + (z - ctx.middleZ) ^ 2) / 50 end
                if space >= enough and score > best then
                    piece.x, piece.z, piece.ax, piece.az = x, z, ax, az
                    if IsFree(ctx, layout, piece)
                        and IsRectInside(room, x, z, ax, az, hd + margin, hw + margin)
                        and not Hits(solids, x, z, ax, az, hd + margin, hw + margin, 0, 150, nil, 5) then
                        best, bestX, bestZ, bestAx, bestAz = score, x, z, ax, az
                    end
                end
            end
        end
    end
    if not bestX then return false end
    piece.x, piece.z, piece.ax, piece.az, piece.px, piece.pz = bestX, bestZ, bestAx, bestAz, 0, 0
    return true
end

-- Free floor on all four sides.
local function KeepAround(layout, piece, reach)
    for side = -1, 1 do KeepZone(layout, piece, reach, side) end
    piece.ax, piece.az = -piece.ax, -piece.az
    KeepZone(layout, piece, reach, 0)
    piece.ax, piece.az = -piece.ax, -piece.az
end

Planner.KeepAround = KeepAround

-- Two of the same left and right of something. Both or none.
local function Flank(ctx, layout, center, uses, gap, role)
    local model = PickUse(ctx, layout, uses, function(model) return GetLeft(ctx, layout, model) >= 2 and 0 or nil end)
    if not model then return false end
    for side = -1, 1, 2 do
        local piece = NewPiece(model, role or model.role)
        if not PutBeside(ctx, layout, piece, center, side, gap) then
            if side == 1 then RemoveLast(layout) end
            return false
        end
        Add(layout, piece)
    end
    return true
end

local function CountInGroup(layout, group, role)
    local count = 0
    for _, piece in ipairs(layout.solids) do
        if piece.group == group and piece.role == role then count = count + 1 end
    end
    return count
end

------------------------------------------------------------------------
-- Companions: what belongs next to a big piece. Also used for furniture that was there before.
------------------------------------------------------------------------

local COMPANIONS = {}

local function AddCompanions(ctx, layout, piece)
    local companions = COMPANIONS[piece.role]
    if companions then companions(ctx, layout, piece) end
end
Planner.AddCompanions = AddCompanions

function COMPANIONS.bed(ctx, layout, bed)
    local small = ctx.stock.sidetable
    local model = Pick(ctx, layout, small, RateNightstand, bed)
    local firstSide = ctx.random() < 0.5 and 1 or -1
    for i = 1, 2 do
        if not model then break end
        local stand = NewPiece(model, "sidetable")
        stand.isNightstand = true
        if PutBeside(ctx, layout, stand, bed, i == 1 and firstSide or -firstSide, 8) then Add(layout, stand) end
        if GetLeft(ctx, layout, model) < 1 then model = Pick(ctx, layout, small, RateNightstand, bed) end
    end
    local foot = Pick(ctx, layout, ctx.stock.trunk, RateNarrow, bed.hw * 2 + 30)
    if foot then
        local trunk = NewPiece(foot, "trunk")
        if PutAhead(ctx, layout, trunk, bed, 8, 0, 1) and IsZoneFree(ctx, layout, trunk, 60, 0) then
            Add(layout, trunk)
            KeepZone(layout, trunk, 60, 0)
        end
    end
end

function COMPANIONS.desk(ctx, layout, desk)
    local model = Pick(ctx, layout, ctx.stock.chair, RateTableChair, 1)
    if not model then return end
    local chair = NewPiece(model, "chair")
    if PutAhead(ctx, layout, chair, desk, 4, 0, -1) then Add(layout, chair) end
end

-- Turns a chair to a side of a table: 1 its right end, -1 its left end, 0 its front. shift
-- moves it along the front.
local function PutAtTable(chair, desk, side, shift)
    local dirX, dirZ = desk.ax, desk.az
    if side ~= 0 then dirX, dirZ = desk.az * side, -desk.ax * side end
    local out = (side == 0 and desk.hd or desk.hw) + 4 + chair.hd
    -- A chair wider than the table is deep would stand in the wall.
    local ahead = side ~= 0 and max(0, chair.hw - desk.hd) or 0
    chair.x = desk.x + dirX * out + desk.az * shift + desk.ax * ahead
    chair.z = desk.z + dirZ * out - desk.ax * shift + desk.az * ahead
    chair.ax, chair.az, chair.px, chair.pz = -dirX, -dirZ, desk.px, desk.pz
    chair.group = desk.group
end

-- The same place, seen from the other side of the table.
local function MoveAcross(chair, desk)
    chair.x, chair.z = 2 * desk.x - chair.x, 2 * desk.z - chair.z
    chair.ax, chair.az = -chair.ax, -chair.az
end

Planner.PutAtTable, Planner.MoveAcross = PutAtTable, MoveAcross

-- One or two chairs for a table at a wall: at both ends, or in front of it. Returns how many.
local function SeatAtWall(ctx, layout, desk)
    local count = CountInGroup(layout, desk.group, "chair")
    local wanted = desk.hw >= 60 and ctx.random() < 0.8 and 2 or 1
    local model
    local isFrontFirst = ctx.random() < 0.4
    local firstEnd = ctx.random() < 0.5 and 1 or -1
    for place = 1, 4 do
        if count >= wanted then break end
        if not model or GetLeft(ctx, layout, model) < 1 then
            model = Pick(ctx, layout, ctx.stock.chair, RateTableChair, wanted)
        end
        if not model then break end
        local chair = NewPiece(model, "chair")
        local isFront = (place <= 2) == isFrontFirst
        local direction = place % 2 == 1 and firstEnd or -firstEnd
        if isFront then
            -- Two in front only fit at a long table.
            local isLong = desk.hw * 2 >= chair.hw * 4 + 10
            PutAtTable(chair, desk, 0, isLong and direction * desk.hw / 2 or 0)
        else
            PutAtTable(chair, desk, direction, 0)
        end
        if IsFree(ctx, layout, chair) then
            Add(layout, chair)
            count = count + 1
        end
    end
    return count
end

local function RateTableBench(model, desk)
    local share = model.width / (desk.hw * 2)
    if share < 0.55 or share > 1.15 or model.depth > 90 then return nil end
    return 2 - abs(share - 0.9) * 4
end

-- A bench on both long sides. Returns whether it worked.
local function AddBenches(ctx, layout, desk)
    local model = Pick(ctx, layout, ctx.uses.bench, RateTableBench, desk)
    if not model or GetLeft(ctx, layout, model) < 2 then return false end
    for facing = 1, 2 do
        local bench = NewPiece(model, "chair")
        PutAtTable(bench, desk, 0, 0)
        if facing == 2 then MoveAcross(bench, desk) end
        if not IsFree(ctx, layout, bench) then
            if facing == 2 then RemoveLast(layout) end
            return false
        end
        Add(layout, bench)
    end
    return true
end

-- Somebody just got up: a bit further out, and not quite straight.
local function PullOut(ctx, layout, chair)
    local x, z, ax, az = chair.x, chair.z, chair.ax, chair.az
    local out, turn = 6 + ctx.random() * 14, (ctx.random() - 0.5) * 0.5
    local cosine, sine = math.cos(turn), math.sin(turn)
    chair.x, chair.z = x - ax * out, z - az * out
    chair.ax, chair.az = ax * cosine - az * sine, az * cosine + ax * sine
    if not IsFree(ctx, layout, chair) then chair.x, chair.z, chair.ax, chair.az = x, z, ax, az end
end

COMPANIONS["table"] = function(ctx, layout, desk)
    if desk.wall then return SeatAtWall(ctx, layout, desk) end
    local hasBenches = desk.hw >= 70 and ctx.random() < (desk.benches or 0.25) and AddBenches(ctx, layout, desk)
    if hasBenches and desk.seats then return end
    -- With few seats each table gets its own kind of chairs.
    local isMatching = not desk.seats
    local first = Pick(ctx, layout, ctx.stock.chair, RateTableChair, 4, isMatching)
    if not first then return end
    local placeWidth = max(CHAIR_WIDTH, first.width + 8)
    local long = max(1, floor(desk.hw * 2 / placeWidth))
    local ends = desk.hd * 2 >= placeWidth and 1 or 0
    if desk.seats then
        long = min(long, max(1, floor(desk.seats / 2)))
        ends = min(ends, floor(desk.seats / 2) - long)
    end
    local wanted = min(10, (long + ends) * 2)
    local model = desk.seats and first or nil
    -- Opposite places are filled in pairs: the long sides from the middle out, then the ends.
    for place = hasBenches and long + 1 or 1, long + ends do
        for facing = 1, -1, -2 do
            if not model or GetLeft(ctx, layout, model) < 1 then
                model = Pick(ctx, layout, ctx.stock.chair, RateTableChair, wanted, true)
                if not model then return end
            end
            local chair = NewPiece(model, "chair")
            if place > long then
                PutAtTable(chair, desk, facing, 0)
            else
                local across = (floor(place / 2) * (place % 2 == 0 and 1 or -1) + (long % 2 == 0 and -0.5 or 0))
                    * (desk.hw * 2 / long)
                PutAtTable(chair, desk, 0, across * facing)
                if facing < 0 then MoveAcross(chair, desk) end
            end
            if IsFree(ctx, layout, chair) then
                if desk.isLoose then PullOut(ctx, layout, chair) end
                Add(layout, chair)
            end
        end
    end
end

-- A single chair that isn't at a table: a small table within reach makes it a reading nook.
function COMPANIONS.chair(ctx, layout, chair)
    if not chair.isNook then return end
    if chair.model.kind == "armchair" and ctx.random() < 0.7 then
        local rest = PickUse(ctx, layout, { "footstool" })
        if rest then
            local stool = NewPiece(rest, "footstool")
            if PutAhead(ctx, layout, stool, chair, 12, 0, -1) then Add(layout, stool) end
        end
    end
    local model = Pick(ctx, layout, ctx.stock.sidetable, RateEndTable, END_TABLE_WIDTH)
    if not model then return end
    local stand = NewPiece(model, "sidetable")
    local side = ctx.random() < 0.5 and 1 or -1
    if PutBeside(ctx, layout, stand, chair, side, 6) or PutBeside(ctx, layout, stand, chair, -side, 6) then
        Add(layout, stand)
        -- Two chairs with the table between them invite to a talk.
        if chair.wall and stand.wall and ctx.random() < 0.6 and GetLeft(ctx, layout, chair.model) > 0 then
            local second = NewPiece(chair.model, "chair")
            local isRight = (stand.x - chair.x) * chair.az - (stand.z - chair.z) * chair.ax > 0
            if PutBeside(ctx, layout, second, stand, isRight and 1 or -1, 6) then
                second.isNook = true
                Add(layout, second)
            end
        end
    end
end

-- Wood and tools next to the fire.
function COMPANIONS.hearth(ctx, layout, fire)
    local side = ctx.random() < 0.5 and 1 or -1
    for _, use in ipairs({ "firewood", "hearthtool" }) do
        local model = Pick(ctx, layout, ctx.uses[use], RateNarrow, 120)
        if model then
            local piece = NewPiece(model, "filler")
            if PutBeside(ctx, layout, piece, fire, side, 10) then Add(layout, piece) end
            side = -side
        end
    end
end

------------------------------------------------------------------------
-- At a wall
------------------------------------------------------------------------

-- Low bookcases without feet hang on the wall, see HangShelves.
local function RateStanding(model)
    return model.role ~= "shelf" and 0 or nil
end

-- One thing at a wall. step: uses or role, spot, front.
function GROUPS.wall(ctx, layout, step)
    local model
    if step.uses then
        model = PickUse(ctx, layout, step.uses, RateStanding)
    else
        model = Pick(ctx, layout, ctx.stock[step.role])
    end
    if not model then return false end
    -- Low bookcases and the like are listed under other roles, too small ones aren't furniture.
    local role = model.role == "small" and "filler" or model.role
    local piece = NewPiece(model, role)
    StartGroup(layout, piece)
    local front = step.front or FRONTS[role] or 70
    if not FindWallSpot(ctx, layout, piece, front, GetSpots(layout, step.spot or USUAL_SPOTS[role] or "corner", step.near)) then return false end
    Add(layout, piece)
    KeepZone(layout, piece, front, 0)
    if role ~= "table" and role ~= "chair" then AddCompanions(ctx, layout, piece) end
    return true
end

function GROUPS.bed(ctx, layout)
    local model = Pick(ctx, layout, ctx.stock.bed, RateBed)
    if not model then return false end
    local bed = NewPiece(model, "bed")
    StartGroup(layout, bed)
    local function Rate(_, _, piece, wall)
        local right, left = IsZoneFree(ctx, layout, bed, BESIDE_BED, 1), IsZoneFree(ctx, layout, bed, BESIDE_BED, -1)
        if not right and not left then return nil end
        -- Centered on its wall, seen from the door, but not right next to it.
        return GetCentering(piece, wall) * 2.5 + min(GetDoorDistance(ctx, piece.x, piece.z), 600) / 300 + (right and left and 2 or 0)
    end
    if not FindWallSpot(ctx, layout, bed, 60, Rate) then return false end
    Add(layout, bed)
    for side = -1, 1, 2 do
        if IsZoneFree(ctx, layout, bed, BESIDE_BED, side) then KeepZone(layout, bed, BESIDE_BED, side) end
    end
    KeepZone(layout, bed, 60, 0)
    AddCompanions(ctx, layout, bed)
    return true
end

function GROUPS.desk(ctx, layout, step)
    local model
    if step.uses then model = PickUse(ctx, layout, step.uses) else model = Pick(ctx, layout, ctx.stock.desk) end
    if not model then return false end
    local desk = NewPiece(model, "desk")
    StartGroup(layout, desk)
    if not FindWallSpot(ctx, layout, desk, 130, SPOTS.center) then return false end
    Add(layout, desk)
    AddCompanions(ctx, layout, desk)
    -- Something is in the way of the chair. Another place is better than a desk nobody can use.
    if ctx.hasTableChairs and CountInGroup(layout, desk.group, "chair") == 0 then
        RemoveLast(layout)
        return false
    end
    KeepZone(layout, desk, 130, 0)
    return true
end

-- A small table that nothing else needed gets its own place at a wall, with a chair or two.
function GROUPS.sidetable(ctx, layout)
    local model = Pick(ctx, layout, ctx.stock.sidetable)
    if not model then return false end
    local stand = NewPiece(model, "sidetable")
    StartGroup(layout, stand)
    if not FindWallSpot(ctx, layout, stand, 60, SPOTS.corner) then return false end
    Add(layout, stand)
    if ctx.hasTableChairs then
        local first = ctx.random() < 0.5 and 1 or -1
        local wanted, count = ctx.random() < 0.5 and 2 or 1, 0
        for side = first, -first, -2 * first do
            local seat = count < wanted and Pick(ctx, layout, ctx.stock.chair, RateTableChair, wanted)
            if seat then
                local chair = NewPiece(seat, "chair")
                if PutBeside(ctx, layout, chair, stand, side, 6) then
                    chair.isNook = true
                    Add(layout, chair)
                    KeepZone(layout, chair, 60, 0)
                    count = count + 1
                end
            end
        end
        if count == 0 then
            RemoveLast(layout)
            return false
        end
    end
    KeepZone(layout, stand, 60, 0)
    return true
end

-- An armchair, across a corner or along a wall, looking into the room.
local function AddSeat(ctx, layout, mayUseCorner)
    local model = Pick(ctx, layout, ctx.stock.chair, RateNookSeat)
    if not model then return false end
    local chair = NewPiece(model, "chair")
    chair.isNook = true
    StartGroup(layout, chair)
    local best, bestCorner = -huge
    for i = 1, mayUseCorner and ctx.room.count or 0 do
        local corner = ctx.room.corners[i]
        if corner.isInner then
            -- The chair's back corners touch the walls.
            local cosine = min(0.98, max(0.1, corner.bx * corner.after.dx + corner.bz * corner.after.dz))
            local out = chair.hw * cosine / sqrt(1 - cosine * cosine) + chair.hd + WALL_GAP + 2
            chair.x, chair.z = corner.x + corner.bx * out, corner.z + corner.bz * out
            chair.ax, chair.az = corner.bx, corner.bz
            local score = min(GetDoorDistance(ctx, chair.x, chair.z), 500) / 400 + ctx.random()
            if score > best and IsFree(ctx, layout, chair) and IsZoneFree(ctx, layout, chair, 75, 0) then
                best, bestCorner = score, corner
                chair.bestX, chair.bestZ = chair.x, chair.z
            end
        end
    end
    if bestCorner then
        chair.x, chair.z, chair.ax, chair.az = chair.bestX, chair.bestZ, bestCorner.bx, bestCorner.bz
        chair.px, chair.pz, chair.isCorner = bestCorner.px, bestCorner.pz, true
    elseif not FindWallSpot(ctx, layout, chair, 75, function(_, _, piece)
        return IsBesideSolid(layout, piece, "bookcase") and 1.5 or 0
    end) then
        return false
    end
    Add(layout, chair)
    KeepZone(layout, chair, 75, 0)
    AddCompanions(ctx, layout, chair)
    return true
end

function GROUPS.nook(ctx, layout) return AddSeat(ctx, layout, true) end
function GROUPS.seat(ctx, layout) return AddSeat(ctx, layout, false) end

------------------------------------------------------------------------
-- Tables to sit at
------------------------------------------------------------------------

local function RateTable(model, limits)
    local width, depth = model.width, model.depth
    local area = width * depth
    if model.isRound then area = area * 0.785 end
    if area > limits.area or max(width, depth) > limits.side then return nil end
    if limits.best then
        -- Small ones to sit close together, and each another one. Huge ones only when there's nothing else.
        return -max(0, max(width, depth) - limits.best) / 25 - max(0, min(width, depth) - 160) / 25 - (limits.used[model] and 2 or 0)
    end
    return min(3, area / M2)
end

local function CountFree(layout, role)
    local count = 0
    for _, piece in ipairs(layout.solids) do
        if piece.role == role and not piece.wall then count = count + 1 end
    end
    return count
end

local tableLimits = {}

-- A table in the middle of the room, or several of the same in one line. Returns how many.
local function PutTableFree(ctx, layout, model, step, seatDepth)
    local join = min(model.isRound and 1 or step.join or 1, GetLeft(ctx, layout, model))
    for amount = join, 1, -1 do
        local area = NewArea(layout, amount * model.width, model.depth)
        area.top, area.isCentered = model.height, step.isCentered
        if PutInMiddle(ctx, layout, area, seatDepth, min(60, seatDepth)) then
            local tables = {}
            for i = 1, amount do
                local desk = PutIn(ctx, layout, area, model, "table", (i - (amount + 1) / 2) * model.width, area.hd, 0)
                -- The house's limit may be reached.
                if not desk then break end
                desk.benches, desk.isLoose = step.benches, step.isLoose
                desk.seats = step.seats and max(step.seats, floor(model.width / 150) * 2)
                tables[#tables + 1] = desk
                if GetLeft(ctx, layout, model) < 1 then break end
            end
            if #tables > 0 then
                KeepAround(layout, area, 80)
                for _, desk in ipairs(tables) do AddCompanions(ctx, layout, desk) end
                -- One rug under all of them.
                tables[1].rugWidth, tables[1].rugDepth = area.hw * 2 + 150, area.hd * 2 + 150
                tables[1].rugX, tables[1].rugZ = area.x, area.z
                return #tables
            end
        end
    end
    return 0
end

-- A large table may stand in the middle of a room that is big enough. All others stand at a
-- wall. None stands without a chair, unless you own no chairs, or it's for a buffet.
-- step: isCentered, best in the very middle; free, how wide a table has to be to stand free; room, m2 a room needs for that;
-- tables, how many may stand free; share, of the floor; join, how many of the same in a line;
-- benches, how often they get benches; best, how long a table should be at most; seats, how many
-- chairs one of that size gets; isLoose, chairs as people left them.
function GROUPS.table(ctx, layout, step)
    local seat = not step.isBuffet and Pick(ctx, layout, ctx.stock.chair, RateTableChair, 2, true)
    if not seat and not step.isBuffet and (ctx.hasTableChairs or layout.count("table") > 0) then return false end
    tableLimits.area, tableLimits.side, tableLimits.best = ctx.room.area * (step.share or TABLE_SHARE), sqrt(ctx.room.area) * 0.85, step.best
    tableLimits.used = layout.used
    local model
    if step.uses then
        model = PickUse(ctx, layout, step.uses, RateTable, tableLimits)
    else
        model = Pick(ctx, layout, ctx.stock.table, RateTable, tableLimits)
    end
    if not model or not model.surface then return false end
    if not step.isBuffet and max(model.width, model.depth) >= (step.free or BIG_TABLE)
        and ctx.room.area >= (step.room or MIDDLE_ROOM) * M2 and CountFree(layout, "table") < (step.tables or 1)
        and PutTableFree(ctx, layout, model, step, seat and seat.depth + (step.free and 25 or 50) or 80) > 0 then
        return true
    end
    local desk = NewPiece(model, "table")
    StartGroup(layout, desk)
    if step.isBuffet then
        desk.isBuffet = true
        if not FindWallSpot(ctx, layout, desk, 100, SPOTS.long) then return false end
        Add(layout, desk)
        KeepZone(layout, desk, 100, 0)
        return true
    end
    -- Not without space for a chair at one of its sides.
    local reach = seat and seat.depth + 8 or 50
    local function Rate(_, _, piece, wall)
        local right, left = IsZoneFree(ctx, layout, piece, reach, 1), IsZoneFree(ctx, layout, piece, reach, -1)
        if not right and not left and not IsZoneFree(ctx, layout, piece, reach, 0) then return nil end
        return GetCentering(piece, wall) * 0.6 + (right and left and 1.2 or (right or left) and 0.7 or 0)
    end
    if not FindWallSpot(ctx, layout, desk, 70, Rate) then return false end
    Add(layout, desk)
    if seat and SeatAtWall(ctx, layout, desk) == 0 then
        RemoveLast(layout)
        return false
    end
    KeepZone(layout, desk, 70, 0)
    return true
end

------------------------------------------------------------------------
-- Sofas and armchairs around a low table
------------------------------------------------------------------------

local SOFAS = Split("sofa pew bench")
local SIDE_SEATS = Split("armchair chair")
-- Without a real one, people use what's there.
local LOW_TABLES = Split("teatable gametable endtable table nightstand trunk barrel crate")

local function RateSofa(model)
    return min(3, model.width / 90)
end

local function RateLowTable(model, widest)
    if not model.surface or model.height > 95 or max(model.width, model.depth) > widest then return nil end
    return (80 - model.height) / 40 + min(1.5, model.width * model.depth / M2)
end

local function RateSideSeat(model)
    if model.width > 160 or model.kind == "throne" then return nil end
    return min(model.left, 2) * 1.5 + min(1.5, model.width / 80)
end

-- One sofa or two chairs side by side, across the area. quarter 0 looks the area's way, 2 back.
local function PutSeats(ctx, layout, area, model, isPair, out, quarter)
    if not isPair then
        local piece = PutIn(ctx, layout, area, model, model.role, 0, out, quarter)
        if piece then piece.isFocus = true end
        return piece
    end
    local reach = model.width / 2 + 12
    local right = PutIn(ctx, layout, area, model, "chair", reach, out, quarter)
    local left = right and PutIn(ctx, layout, area, model, "chair", -reach, out, quarter)
    if right and not left then
        RemoveLast(layout)
        return nil
    end
    if right then right.isFocus, left.isFocus = true, true end
    return right
end

-- fire: a fireplace that everything faces, or nil. step.free: m2 from which the group may
-- stand in the middle of the room. step.isSoft: not only plain chairs.
local function AddSitting(ctx, layout, step, fire)
    local main, isMainPair = PickUse(ctx, layout, SOFAS, RateSofa), false
    local side = PickUse(ctx, layout, SIDE_SEATS, RateSideSeat, nil, true)
    if not main then
        if not side or GetLeft(ctx, layout, side) < 2 or step.isSoft and side.kind ~= "armchair" then return false end
        main, isMainPair = side, true
    end
    local mainWidth = isMainPair and main.width * 2 + 24 or main.width
    local low = PickUse(ctx, layout, LOW_TABLES, RateLowTable, min(220, max(120, mainWidth)))
    local lowWidth, lowDepth = low and low.width or 60, low and low.depth or 60
    local sideLeft = side and GetLeft(ctx, layout, side) - (isMainPair and side == main and 2 or 0) or 0
    -- Across from the main seat: the same again, or two chairs.
    local other, isOtherPair
    if not fire and low then
        if GetLeft(ctx, layout, main) >= (isMainPair and 4 or 2) then
            other, isOtherPair = main, isMainPair
        elseif sideLeft >= 2 and not isMainPair then
            other, isOtherPair = side, true
        end
    end
    -- In the middle of the room only around a table. Without one, seats belong at a wall.
    local isFree = not fire and low and step.free and ctx.room.area >= step.free * M2 and ctx.random() < (ctx.isSpacious and 0.8 or 0.6)
    for level = ctx.random() < 0.2 and 2 or 1, 4 do
        -- Everything, without the sides, without the other side, only the main seat.
        local hasOther, hasSides = other and (level == 1 or level == 2), sideLeft >= 2 and (level == 1 or level == 3)
        if hasOther and isOtherPair and other == side and sideLeft < 4 then hasSides = false end
        if (level == 1 or (level == 2 and other) or level > 2) and (not isFree or hasOther or hasSides) then
            local back = fire and fire.depth + BY_THE_FIRE - LEG_ROOM or main.depth
            local middle = back + LEG_ROOM + lowDepth / 2
            local depth = middle + lowDepth / 2 + LEG_ROOM
            if fire then depth = depth + main.depth elseif hasOther then depth = depth + other.depth end
            local otherWidth = hasOther and (isOtherPair and other.width * 2 + 24 or other.width) or 0
            local width = max(fire and fire.width or 0, mainWidth, otherWidth, hasSides and lowWidth + 2 * (LEG_ROOM + side.depth) or 0)
            local area = NewArea(layout, width, depth)
            local isFound
            if isFree then
                isFound = PutInMiddle(ctx, layout, area, 65)
            else
                isFound = FindArea(ctx, layout, area, fire and SPOTS.focus or SPOTS.long)
            end
            if isFound then
                local lead
                if fire then
                    lead = PutIn(ctx, layout, area, fire, "hearth", 0, fire.depth / 2, 0)
                    if not lead then return false end
                    COMPANIONS.hearth(ctx, layout, lead)
                    PutSeats(ctx, layout, area, main, isMainPair, middle + lowDepth / 2 + LEG_ROOM + main.depth / 2, 2)
                else
                    lead = PutSeats(ctx, layout, area, main, isMainPair, main.depth / 2, 0)
                    if not lead then return false end
                end
                local center = low and PutIn(ctx, layout, area, low, "sidetable", 0, middle, 0)
                if center then center.isLow = true end
                if hasOther then PutSeats(ctx, layout, area, other, isOtherPair, depth - other.depth / 2, 2) end
                if hasSides then
                    local reach = lowWidth / 2 + LEG_ROOM + side.depth / 2
                    local right = PutIn(ctx, layout, area, side, "chair", reach, middle, 3)
                    local left = PutIn(ctx, layout, area, side, "chair", -reach, middle, 1)
                    if right then right.isFocus = true end
                    if left then left.isFocus = true end
                end
                -- A small table at the end of the sofa, for the lamp.
                if not fire and not isFree and ctx.random() < 0.8 then
                    local model = Pick(ctx, layout, ctx.stock.sidetable, RateEndTable, END_TABLE_WIDTH)
                    if model then
                        local stand = NewPiece(model, "sidetable")
                        local first = ctx.random() < 0.5 and 1 or -1
                        if PutBeside(ctx, layout, stand, lead, first, 6) or PutBeside(ctx, layout, stand, lead, -first, 6) then
                            Add(layout, stand)
                        end
                    end
                end
                KeepArea(layout, area)
                lead.worth = (hasOther and 3 or 0) + (hasSides and 2.5 or 0) + (fire and 4 or 0) + (center and 1.5 or 0)
                lead.rugWidth, lead.rugDepth = max(lowWidth + 150, mainWidth * 0.9), lowDepth + 170
                lead.rugX, lead.rugZ = area.x + area.ax * (middle - area.hd), area.z + area.az * (middle - area.hd)
                -- A large room needs something in its middle, too.
                if isFree and ctx.isSpacious then lead.worth = lead.worth + 5 end
                return true
            end
        end
    end
    return false
end

-- One fire is enough, except in a very large hall.
local function MayHaveFire(ctx, layout)
    return layout.count("hearth") < 1 + floor((ctx.isSpacious and ctx.wallArea or ctx.room.area) / M2 / 170)
end

function GROUPS.sitting(ctx, layout, step)
    if step.fire and MayHaveFire(ctx, layout) and ctx.random() < 0.85 then
        local fire = Pick(ctx, layout, ctx.stock.hearth)
        if fire and AddSitting(ctx, layout, step, fire) then return true end
    end
    return AddSitting(ctx, layout, step)
end

-- In the middle of its wall, and not right next to a throne.
local function RateFireSpot(ctx, layout, piece, wall)
    for _, other in ipairs(layout.solids) do
        if other.isThrone and other.wall == piece.wall then return nil end
    end
    return SPOTS.focus(ctx, layout, piece, wall)
end

-- A fireplace, with seats in front of it when there's space.
function GROUPS.hearth(ctx, layout, step)
    local fire = MayHaveFire(ctx, layout) and Pick(ctx, layout, ctx.stock.hearth)
    if not fire then return false end
    if not step.noSeats and ctx.random() < 0.75 and AddSitting(ctx, layout, step, fire) then return true end
    local hearth = NewPiece(fire, "hearth")
    StartGroup(layout, hearth)
    if not FindWallSpot(ctx, layout, hearth, BY_THE_FIRE, RateFireSpot) then return false end
    Add(layout, hearth)
    KeepZone(layout, hearth, BY_THE_FIRE, 0)
    hearth.rugWidth, hearth.rugDepth, hearth.rugOut = hearth.hw * 2, 140, hearth.hd + 110
    COMPANIONS.hearth(ctx, layout, hearth)
    return true
end

------------------------------------------------------------------------
-- Counters
------------------------------------------------------------------------

local function RateSameHeight(model, lead)
    if model.depth > 150 or model.height > 190 then return nil end
    return -abs(model.height - lead.height) / 30 - abs(model.depth - lead.depth) / 50 + (model == lead and 1.5 or 0)
end

-- Counters side by side along a wall, with the stove among them. step: lead, what comes first;
-- length, how many.
function GROUPS.line(ctx, layout, step)
    local lead = step.lead and PickUse(ctx, layout, step.lead) or PickUse(ctx, layout, step.uses)
    if not lead then return false end
    local first = NewPiece(lead, "counter")
    StartGroup(layout, first)
    if not FindWallSpot(ctx, layout, first, 100, SPOTS.long) then return false end
    Add(layout, first)
    KeepZone(layout, first, 100, 0)
    local ends = { [1] = first, [-1] = first }
    local side = ctx.random() < 0.5 and 1 or -1
    local most = step.length + floor(ctx.room.area / M2 / 16)
    local count, fails = 1, 0
    while count < most and fails < 2 do
        local model = PickUse(ctx, layout, step.uses, RateSameHeight, lead, true)
        if not model then break end
        local piece = NewPiece(model, "counter")
        if PutBeside(ctx, layout, piece, ends[side], side, 1) and piece.wall then
            Add(layout, piece)
            KeepZone(layout, piece, 100, 0)
            ends[side], count, fails = piece, count + 1, 0
        else
            fails = fails + 1
        end
        side = -side
    end
    first.worth = (count - 1) * 1.5 + (lead.kind == "stove" and 4 or 0)
    -- A tall cupboard closes the line.
    if ctx.random() < 0.6 then
        local model = Pick(ctx, layout, ctx.uses.cupboard, RateNarrow, 200)
        if model and model.role == "tall" then
            local piece = NewPiece(model, "tall")
            if PutBeside(ctx, layout, piece, ends[side], side, 2) or PutBeside(ctx, layout, piece, ends[-side], -side, 2) then
                Add(layout, piece)
                KeepZone(layout, piece, 80, 0)
            end
        end
    end
    return true
end

local BAR_SEATS = Split("barstool stool")

local function RateIsland(model, room)
    if not model.surface or model.width * model.depth > room.area * 0.14 or model.height > 170 then return nil end
    return min(2, model.width * model.depth / M2)
end

-- A table to work at in the middle of the room, now and then with stools at one side.
function GROUPS.island(ctx, layout, step)
    local model = PickUse(ctx, layout, step.uses, RateIsland, ctx.room)
    if not model then return false end
    local island = NewPiece(model, model.kind == "counter" and "counter" or "table")
    StartGroup(layout, island)
    if not PutInMiddle(ctx, layout, island, 85, 80) then return false end
    island.isIsland = true
    Add(layout, island)
    KeepAround(layout, island, 85)
    local stool = not step.noStools and ctx.random() < 0.6 and PickUse(ctx, layout, BAR_SEATS)
    if stool and stool.depth < 80 then
        local places = max(1, floor(island.hw * 2 / max(BAR_PLACE, stool.width + 10)))
        for i = 1, min(places, 3, GetLeft(ctx, layout, stool)) do
            local seat = NewPiece(stool, "chair")
            PutAtTable(seat, island, 0, (i - (min(places, 3) + 1) / 2) * island.hw * 2 / places)
            if IsFree(ctx, layout, seat) then Add(layout, seat) end
        end
    end
    return true
end

local BAR_BACKS = Split("keg winerack cupboard rack barrel sideboard bookcase")
local GOODS_BACKS = Split("rack cupboard bookcase winerack")

local function RateBarCounter(model)
    if not model.surface or model.surface < 60 or model.height > 190 or model.width < 70 then return nil end
    return min(3, model.width / 80) + min(model.left, 3) * 0.8 - (model.kind == "counter" and 0 or 2)
end

local function RateBack(model, widest)
    if model.width > widest or model.depth > 200 or model.height < 60 or model.role == "shelf" then return nil end
    return min(2, model.width / 100)
end

-- A counter that stands out from the wall, with room behind it for the keeper, shelves and kegs
-- at the wall, and stools in front. step: length, how many counters; noStools.
function GROUPS.bar(ctx, layout, step)
    local counter = Planner.PickFirst(ctx, layout, step.uses, RateBarCounter, nil, true)
    if not counter then return false end
    local backs = step.noStools and GOODS_BACKS or BAR_BACKS
    local stool = not step.noStools and PickUse(ctx, layout, BAR_SEATS, nil, nil, true) or nil
    if not stool and not step.noStools then stool = Pick(ctx, layout, ctx.uses.chair, RateTableChair, 4, true) end
    local back = PickUse(ctx, layout, backs, RateBack, counter.width * 2)
    local backDepth = back and back.depth or 0
    local front = stool and stool.depth + 50 or 80
    for amount = min(step.length, GetLeft(ctx, layout, counter)), 1, -1 do
        local width = amount * (counter.width + 1)
        -- The keeper gets in at one end.
        local area = NewArea(layout, width + 70, backDepth + BEHIND_BAR + counter.depth + front)
        if FindArea(ctx, layout, area, SPOTS.focus) then
            local shift = ctx.random() < 0.5 and 35 or -35
            local out = backDepth + BEHIND_BAR + counter.depth / 2
            local lead
            for i = 1, amount do
                local piece = GetLeft(ctx, layout, counter) > 0 and PutIn(ctx, layout, area, counter, "counter",
                    shift + (i - (amount + 1) / 2) * (counter.width + 1), out, 0)
                lead = lead or piece or nil
                if piece then piece.isBar = true end
            end
            if not lead then return false end
            -- Behind it.
            local from, to, placed = -area.hw + 2, area.hw - 2, 0
            while back do
                if placed >= 6 or GetLeft(ctx, layout, back) < 1 or back.width > to - from then
                    back = placed < 6 and PickUse(ctx, layout, backs, RateBack, to - from) or nil
                    if back and back.depth > backDepth + 25 then back = nil end
                else
                    PutIn(ctx, layout, area, back, back.role, from + back.width / 2, back.depth / 2 + 0.5, 0)
                    from, placed = from + back.width + 4, placed + 1
                    if ctx.random() < 0.5 then back = PickUse(ctx, layout, backs, RateBack, to - from) end
                    if back and back.depth > backDepth + 25 then back = nil end
                end
            end
            -- In front of it.
            local seats = 0
            if stool then
                local places = max(1, floor(width / max(BAR_PLACE, stool.width + 14)))
                for i = 1, places do
                    if GetLeft(ctx, layout, stool) < 1 then
                        stool = PickUse(ctx, layout, BAR_SEATS, nil, nil, true)
                        if not stool then break end
                    end
                    if PutIn(ctx, layout, area, stool, "chair", shift + (i - (places + 1) / 2) * width / places,
                        out + counter.depth / 2 + 8 + stool.depth / 2, 2) then seats = seats + 1 end
                end
            end
            KeepArea(layout, area)
            lead.worth = 5 + placed * 0.8 + min(seats, 6) * 0.5
            return true
        end
    end
    return false
end

------------------------------------------------------------------------
-- Rooms with a focus: altars, thrones, stages, offices
------------------------------------------------------------------------

local function RateRowSeat(model, wanted)
    if model.kind == "throne" or model.depth > 140 or model.width > 330 then return nil end
    return min(model.left, wanted) * 0.8 + min(1, model.width / 200)
end

-- Rows of seats that face something, with a way through the middle. Returns how many seats.
local function AddRows(ctx, layout, focus, uses, gap, most)
    local model = PickUse(ctx, layout, uses, RateRowSeat, most * 2, true)
    if not model then return 0 end
    local count = 0
    local isSingle = model.width < 110
    local perSide = isSingle and 2 or 1
    for row = 0, most - 1 do
        local out, before = gap + row * (model.depth + 75), count
        for place = 1, perSide do
            if GetLeft(ctx, layout, model) < 2 then
                model = PickUse(ctx, layout, uses, RateRowSeat, 2, true)
                if not model or GetLeft(ctx, layout, model) < 2 or (model.width < 110) ~= isSingle then return count end
            end
            local across = 55 + (place - 0.5) * (model.width + 6)
            local right, left = NewPiece(model, "chair"), NewPiece(model, "chair")
            if model.width > 150 then right.role, left.role = "sofa", "sofa" end
            if PutAhead(ctx, layout, right, focus, out, across, -1) and IsZoneFree(ctx, layout, right, out, 0) then
                Add(layout, right)
                if PutAhead(ctx, layout, left, focus, out, -across, -1) and IsZoneFree(ctx, layout, left, out, 0) then
                    Add(layout, left)
                    KeepZone(layout, right, out, 0)
                    KeepZone(layout, left, out, 0)
                    count = count + 2
                else
                    RemoveLast(layout)
                end
            end
        end
        if count == before then
            -- No space for two: one in the middle.
            local single = NewPiece(model, model.width > 150 and "sofa" or "chair")
            if row == 0 and PutAhead(ctx, layout, single, focus, out, 0, -1) and IsZoneFree(ctx, layout, single, out, 0) then
                Add(layout, single)
                KeepZone(layout, single, out, 0)
                count = count + 1
            end
            if count == before then break end
        end
    end
    return count
end

local ALTAR_SIDES = Split("floorlight brazier statue plant")
local ALTAR_SEATS = Split("pew bench chair stool")

function GROUPS.altar(ctx, layout, step)
    local model = Planner.PickFirst(ctx, layout, step.uses, RateBig)
    if not model then return false end
    local altar = NewPiece(model, "stand")
    StartGroup(layout, altar)
    if not FindWallSpot(ctx, layout, altar, 130, SPOTS.head) then return false end
    altar.isFocus = true
    Add(layout, altar)
    KeepZone(layout, altar, 130, 0)
    local worth = Flank(ctx, layout, altar, ALTAR_SIDES, 25) and 4 or 0
    if not step.noRows then
        local hall = ctx.hall
        local rows = hall and floor(((abs(altar.ax * hall.ax + altar.az * hall.az) > 0.9 and hall.length or hall.width) - 500) / 190) or max(1, min(6, floor(sqrt(ctx.room.area) / 210)))
        worth = worth + min(8, AddRows(ctx, layout, altar, ALTAR_SEATS, 170, rows)) * 0.7
    end
    altar.worth, altar.rugWidth, altar.rugDepth, altar.rugOut = worth, 150, 260, altar.hd + 150
    return true
end

local THRONE_SIDES = Split("brazier floorlight statue plant")
local THRONE_GAP = 22              -- between two thrones side by side

-- How long the free way in front of a throne is, and where its middle lies.
local function GetAisle(ctx, throne)
    local length = 200
    while length < 2000 and IsRectInside(ctx.room, throne.x + throne.ax * (throne.hd + length / 2), throne.z + throne.az * (throne.hd + length / 2),
        throne.ax, throne.az, length / 2, 20) do length = length + 100 end
    length = length - 100
    return length, throne.x + throne.ax * (throne.hd + length / 2), throne.z + throne.az * (throne.hd + length / 2)
end

-- In the middle of its wall, where nothing stands in the way to it.
-- Keeps the way from the door to the throne free. Returns its length.
function Planner.KeepAisle(ctx, layout, throne, group)
    local length, x, z = GetAisle(ctx, throne)
    layout.zones[#layout.zones + 1] = {
        x = x, z = z, ax = throne.ax, az = throne.az, hd = length / 2, hw = Planner.AISLE, group = group,
    }
    return length
end

local function RateThroneSpot(ctx, layout, throne, wall)
    local length, x, z = GetAisle(ctx, throne)
    if Hits(layout.solids, x, z, throne.ax, throne.az, length / 2, Planner.AISLE, 0, 150, throne.group, 5) then return nil end
    return SPOTS.head(ctx, layout, throne, wall)
end

-- Two of the same, else two thrones that differ. Returns nothing without a second one.
local function PickPair(ctx, layout, uses)
    for _, use in ipairs(uses) do
        local models = ctx.uses[use]
        local model = Pick(ctx, layout, models, function(model) return GetLeft(ctx, layout, model) >= 2 and RateBig(model) or nil end)
        if model then return model, model end
        model = Pick(ctx, layout, models, RateBig)
        local other = model and Pick(ctx, layout, models, function(other) return other ~= model and RateBig(other) or nil end)
        if other then return model, other end
    end
end

-- One throne, or a pair of them side by side.
function GROUPS.throne(ctx, layout, step)
    -- The tables of a hall lead to the throne, so it can't come after them.
    if layout.isHallDone then return false end
    local model, second, throne, center
    if step.isPair then model, second = PickPair(ctx, layout, step.uses) end
    model = model or Planner.PickFirst(ctx, layout, step.uses, RateBig)
    if not model then return false end
    if second then
        center = NewArea(layout, model.width + second.width + THRONE_GAP, max(model.depth, second.depth))
        center.top = max(model.height, second.height)
        if not FindArea(ctx, layout, center, RateThroneSpot, nil, 200) then return false end
        throne = PutIn(ctx, layout, center, model, "chair", model.width / 2 - center.hw, model.depth / 2, 0)
        local other = throne and PutIn(ctx, layout, center, second, "chair", center.hw - second.width / 2, second.depth / 2, 0)
        if not other then
            if throne then RemoveLast(layout) end
            return false
        end
        other.isFocus, throne.centerX, throne.centerZ = true, center.x, center.z
    else
        throne = NewPiece(model, "chair")
        StartGroup(layout, throne)
        if not FindWallSpot(ctx, layout, throne, 200, RateThroneSpot) then return false end
        Add(layout, throne)
        center = throne
    end
    throne.isFocus, throne.isThrone = true, true
    throne.worth = 6 + (Flank(ctx, layout, center, THRONE_SIDES, 45) and 4 or 0)
    throne.carpet = Planner.KeepAisle(ctx, layout, center, throne.group)
    return true
end

local function RateHallTable(model)
    if not model.surface or max(model.width, model.depth) < 150 or model.isRound then return nil end
    return model.width / 100 + min(model.left, 6) * 0.3
end

-- Two of the same long table left and right of the way to the throne, one pair behind the other.
function GROUPS.aisle(ctx, layout, step)
    local throne, rows = nil, 0
    for _, piece in ipairs(layout.solids) do
        if piece.isThrone then throne = piece elseif piece.isAtAisle then rows = rows + 0.5 end
    end
    local model = throne and PickUse(ctx, layout, step.uses, function(model)
        return GetLeft(ctx, layout, model) >= 2 and RateHallTable(model) or nil
    end)
    if not model then return GROUPS.table(ctx, layout, step) end
    local out = throne.hd + 270 + model.width / 2 + rows * (model.width + 130)
    local middleX, middleZ = throne.centerX or throne.x, throne.centerZ or throne.z
    for reach = Planner.AISLE + 105 + model.depth / 2, Planner.AISLE + 230 + model.depth / 2, 40 do
        local count = 0
        for side = -1, 1, 2 do
            local desk = NewPiece(model, "table")
            desk.x, desk.z = middleX + throne.ax * out + throne.az * side * reach, middleZ + throne.az * out - throne.ax * side * reach
            -- Its long side runs along the way.
            desk.ax, desk.az = -throne.az * side, throne.ax * side
            StartGroup(layout, desk)
            if IsFree(ctx, layout, desk) and IsRectInside(ctx.room, desk.x, desk.z, desk.ax, desk.az, desk.hd + 85, desk.hw + 40) then
                desk.isAtAisle, desk.benches, count = true, step.benches, count + 1
                Add(layout, desk)
            end
        end
        if count == 2 then
            for i = #layout.solids - 1, #layout.solids do
                local desk = layout.solids[i]
                desk.worth = 3
                KeepAround(layout, desk, 80)
            end
            local first, second = layout.solids[#layout.solids - 1], layout.solids[#layout.solids]
            AddCompanions(ctx, layout, first)
            AddCompanions(ctx, layout, second)
            return true
        elseif count == 1 then
            RemoveLast(layout)
        end
    end
    return rows == 0 and GROUPS.table(ctx, layout, step)
end

local STAGE_SEATS = Split("chair stool bench armchair")

local function RateInstrument(model)
    return RateBig(model) + (model.role == "small" and -1 or 1)
end

-- Instruments at a wall and chairs in front of them.
function GROUPS.stage(ctx, layout, step)
    local model = PickUse(ctx, layout, step.uses, RateInstrument)
    if not model then return false end
    local first = NewPiece(model, model.role == "small" and "filler" or model.role)
    StartGroup(layout, first)
    if not FindWallSpot(ctx, layout, first, 120, SPOTS.focus) then return false end
    first.isFocus = true
    Add(layout, first)
    KeepZone(layout, first, 120, 0)
    local worth = 2
    for side = -1, 1, 2 do
        local second = PickUse(ctx, layout, step.uses, RateInstrument)
        if second then
            local piece = NewPiece(second, second.role == "small" and "filler" or second.role)
            if PutBeside(ctx, layout, piece, first, side, 30) then
                Add(layout, piece)
                worth = worth + 1.5
            end
        end
    end
    if not step.isSmall then worth = worth + min(8, AddRows(ctx, layout, first, STAGE_SEATS, 190, 2)) * 0.6 end
    first.worth, first.rugWidth, first.rugDepth, first.rugOut = worth, 260, 170, first.hd + 85
    return true
end

local OFFICE_CHAIRS = Split("armchair chair stool")

-- A desk that looks into the room, with its chair at the wall and one or two for visitors.
function GROUPS.office(ctx, layout, step)
    local model = PickUse(ctx, layout, step.uses)
    if not model or model.width > 330 then return false end
    local chair = PickUse(ctx, layout, OFFICE_CHAIRS, RateTableChair, 1)
    if not chair then return model.kind == "desk" and GROUPS.desk(ctx, layout, step) end
    local shelf = ctx.random() < 0.75 and Pick(ctx, layout, ctx.uses.bookcase, RateNarrow, 260) or nil
    if shelf and shelf.role == "shelf" then shelf = nil end
    for try = shelf and 1 or 2, 2 do
        local backDepth = try == 1 and shelf.depth + 25 or 5
        local seatOut = backDepth + 25 + chair.depth / 2
        local deskOut = seatOut + chair.depth / 2 + 6 + model.depth / 2
        local area = NewArea(layout, max(model.width, try == 1 and shelf.width or 0) + 10, deskOut + model.depth / 2 + 90)
        if FindArea(ctx, layout, area, SPOTS.focus) then
            -- Its front is where the chair is.
            local desk = PutIn(ctx, layout, area, model, "desk", 0, deskOut, 2)
            if not desk then return false end
            desk.isFocus = true
            PutIn(ctx, layout, area, chair, "chair", 0, seatOut, 0)
            local worth = 5
            if try == 1 then
                local amount = min(2, GetLeft(ctx, layout, shelf), floor((area.hw * 2) / (shelf.width + 2)))
                for i = 1, amount do
                    if PutIn(ctx, layout, area, shelf, shelf.role, (i - (amount + 1) / 2) * (shelf.width + 2), shelf.depth / 2 + 0.5, 0) then
                        worth = worth + 1.5
                    end
                end
            end
            local guest = PickUse(ctx, layout, OFFICE_CHAIRS, RateTableChair, 2, true)
            local amount = guest and min(2, GetLeft(ctx, layout, guest), max(1, floor(model.width / (guest.width + 15)))) or 0
            for i = 1, amount do
                PutIn(ctx, layout, area, guest, "chair", (i - (amount + 1) / 2) * (guest.width + 25),
                    deskOut + model.depth / 2 + 20 + guest.depth / 2, 2)
            end
            KeepArea(layout, area)
            desk.worth = worth + amount
            desk.rugWidth, desk.rugDepth, desk.rugX, desk.rugZ = model.width + 120, model.depth + 190, desk.x, desk.z
            return true
        end
    end
    return model.kind == "desk" and GROUPS.desk(ctx, layout, step)
end

------------------------------------------------------------------------
-- Rows of seats, doorways, piles, exhibits
------------------------------------------------------------------------

local ROW_BETWEEN = Split("endtable plant nightstand teatable")

local function RateRowLead(model, room)
    if model.width > sqrt(room.area) * 0.6 or model.kind == "throne" then return nil end
    return min(model.left, 3) * 0.4 + min(1.5, model.width / 120)
end

-- Seats along a wall, with small tables or plants between them, like in a waiting room.
function GROUPS.row(ctx, layout, step)
    local model = PickUse(ctx, layout, step.uses, RateRowLead, ctx.room, true)
    if not model then return false end
    local first = NewPiece(model, model.role)
    StartGroup(layout, first)
    if not FindWallSpot(ctx, layout, first, 85, function(_, _, piece, wall)
        -- Better at a wall that has no seats yet.
        local score = GetCentering(piece, wall) * 1.5 + min(wall.length, 900) / 500
        for _, other in ipairs(layout.solids) do
            if other.wall == piece.wall and other.isWaiting then score = score - 2 end
        end
        return score
    end) then return false end
    first.isWaiting, first.isFocus = true, true
    Add(layout, first)
    KeepZone(layout, first, 85, 0)
    local isChair = model.width < 130
    local ends = { [1] = first, [-1] = first }
    local worth = 0
    for i = 1, isChair and 4 or 2 do
        local side = i % 2 == 1 and 1 or -1
        -- Chairs come in pairs with a table next to them; benches have something at both ends.
        local isBetween = not isChair or i <= 2
        local next = isBetween and PickAny(ctx, layout, ROW_BETWEEN, RateNarrow, 110) or GetLeft(ctx, layout, model) > 0 and model or nil
        if next and ends[side] then
            local piece = NewPiece(next, isBetween and (next.role == "small" and "filler" or next.role) or model.role)
            if PutBeside(ctx, layout, piece, ends[side], side, isBetween and 8 or 6) and piece.wall then
                Add(layout, piece)
                if not isBetween then
                    piece.isWaiting, piece.isFocus = true, true
                    KeepZone(layout, piece, 85, 0)
                end
                ends[side], worth = piece, worth + 0.8
            else
                ends[side] = nil
            end
        end
    end
    first.worth = worth
    return true
end

-- Two of the same left and right of the door, which is the first keep-clear mark near a wall.
function GROUPS.doorway(ctx, layout, step)
    local clear = ctx.clear
    for i = 1, #clear, 3 do
        local best, bestWall, bestS = 220
        for wallIndex, wall in ipairs(ctx.room.walls) do
            local dx, dz = clear[i] - wall.x, clear[i + 2] - wall.z
            local out, s = abs(dx * wall.nx + dz * wall.nz), dx * wall.dx + dz * wall.dz
            if s > 0 and s < wall.length and out < best then best, bestWall, bestS = out, wallIndex, s end
        end
        local model = bestWall and PickUse(ctx, layout, step.uses, function(model)
            return GetLeft(ctx, layout, model) >= 2 and model.width <= 140 and model.role ~= "small" and 0 or nil
        end)
        if model then
            local right, left = NewPiece(model, model.role), NewPiece(model, model.role)
            StartGroup(layout, right)
            left.group = right.group
            local wall = ctx.room.walls[bestWall]
            local reach = Planner.CLEAR_RADIUS + 6 + model.width / 2
            if bestS - reach - model.width / 2 > 0 and bestS + reach + model.width / 2 < wall.length then
                Planner.PutOnWall(right, wall, bestWall, bestS + reach, WALL_GAP)
                Planner.PutOnWall(left, wall, bestWall, bestS - reach, WALL_GAP)
                if IsFree(ctx, layout, right) and IsFree(ctx, layout, left) then
                    Add(layout, right)
                    Add(layout, left)
                    right.worth = 3
                    return true
                end
            end
        end
    end
    return false
end

local SMALL_GOODS = Split("sack basket producebox crate")

local function RateGoods(model)
    return model.width <= 230 and model.depth <= 230 and min(1.5, model.width * model.depth / M2) or nil
end

local function RateSmallGoods(model)
    return model.width <= 80 and model.depth <= 80 and model.height <= 100 and 0 or nil
end

-- Nobody puts barrels down in a perfect line.
local function TurnABit(ctx, layout, piece, most)
    local angle = (ctx.random() - 0.5) * 2 * most
    local ax, az = piece.ax, piece.az
    piece.ax, piece.az = ax * math.cos(angle) + az * math.sin(angle), az * math.cos(angle) - ax * math.sin(angle)
    if IsFree(ctx, layout, piece) then
        piece.isBack = nil
    else
        piece.ax, piece.az = ax, az
    end
end

-- Barrels, crates and sacks that stand together, the large ones at the wall.
function GROUPS.pile(ctx, layout, step)
    local lead = PickAny(ctx, layout, step.uses, RateGoods)
    if not lead then return false end
    local first = NewPiece(lead, "filler")
    StartGroup(layout, first)
    if not FindWallSpot(ctx, layout, first, 10, GetSpots(layout, "corner", step.near)) then return false end
    Add(layout, first)
    local ends, row = { [1] = first, [-1] = first }, { first }
    local wanted = 2 + floor(ctx.random() * 3)
    for i = 1, wanted do
        local side = i % 2 == 1 and 1 or -1
        local model = ends[side] and PickAny(ctx, layout, step.uses, RateGoods)
        if model then
            local piece = NewPiece(model, "filler")
            if PutBeside(ctx, layout, piece, ends[side], side, 3 + ctx.random() * 5) then
                TurnABit(ctx, layout, piece, 0.12)
                Add(layout, piece)
                ends[side] = piece
                row[#row + 1] = piece
            else
                ends[side] = nil
            end
        end
    end
    for _ = 1, 1 + floor(ctx.random() * 2) do
        local model = PickAny(ctx, layout, SMALL_GOODS, RateSmallGoods)
        if model then
            local piece, behind = NewPiece(model, "filler"), row[floor(ctx.random() * #row) + 1]
            if PutAhead(ctx, layout, piece, behind, 4, (ctx.random() - 0.5) * behind.hw, 1) then
                TurnABit(ctx, layout, piece, 0.4)
                Add(layout, piece)
            end
        end
    end
    return true
end

local function RateCenter(model, room)
    if max(model.width, model.depth) > sqrt(room.area) * 0.4 then return nil end
    return RateBig(model)
end

-- Something to walk around, in the middle of the room.
function GROUPS.center(ctx, layout, step)
    local model = PickUse(ctx, layout, step.uses, RateCenter, ctx.room)
    if not model or model.role == "small" then return false end
    local piece = NewPiece(model, model.role)
    StartGroup(layout, piece)
    if not PutInMiddle(ctx, layout, piece, 105, 105) then return false end
    piece.isFocus, piece.worth = true, 2
    Add(layout, piece)
    KeepAround(layout, piece, 95)
    -- Only something to sit on, and the first of the others.
    if piece.role == "sofa" or piece.role == "chair" or not layout.hasCenter then
        piece.rugWidth, piece.rugDepth, piece.rugX, piece.rugZ = piece.hw * 2 + 170, piece.hd * 2 + 170, piece.x, piece.z
    end
    layout.hasCenter = true
    return true
end

local STACK_AISLE = 170           -- between two rows of bookcases
local MOST_ROWS, MOST_IN_ROW = 4, 3
local stackShapes = {}            -- how many rows with how many pairs of bookcases, the largest first
for rows = 1, MOST_ROWS do
    for wide = 1, MOST_IN_ROW do stackShapes[#stackShapes + 1] = { rows = rows, wide = wide } end
end
table.sort(stackShapes, function(a, b)
    if a.rows * a.wide ~= b.rows * b.wide then return a.rows * a.wide > b.rows * b.wide end
    return a.rows > b.rows
end)
local pairsOfCases = {}           -- reused

-- Bookcases back to back in the middle of a large library, in straight rows with a way between.
function GROUPS.stacks(ctx, layout)
    for i = #pairsOfCases, 1, -1 do pairsOfCases[i] = nil end
    local widest, deepest, highest = 0, 0, 0
    for _, model in ipairs(ctx.uses.bookcase or {}) do
        if model.role == "bookcase" and model.width <= sqrt(ctx.room.area) * 0.35 then
            for _ = 1, floor(GetLeft(ctx, layout, model) / 2) do pairsOfCases[#pairsOfCases + 1] = model end
        end
    end
    -- The walls want some, too.
    local most = max(1, floor(#pairsOfCases * 0.7 + 0.5))
    for i = 1, min(most, #pairsOfCases) do
        local model = pairsOfCases[i]
        widest, deepest, highest = max(widest, model.width), max(deepest, model.depth), max(highest, model.height)
    end
    for _, shape in ipairs(stackShapes) do
        local rows, wide = shape.rows, shape.wide
        if rows * wide <= min(most, #pairsOfCases) then
            local rowDepth = deepest * 2 + 2
            local area = NewArea(layout, wide * (widest + 2), rows * rowDepth + (rows - 1) * STACK_AISLE)
            area.top = highest
            if PutInMiddle(ctx, layout, area, 100, 100) then
                local count = 0
                for row = 1, rows do
                    local back = (row - 1) * (rowDepth + STACK_AISLE)
                    for i = 1, wide do
                        local model = pairsOfCases[(row - 1) * wide + i]
                        local side = (i - (wide + 1) / 2) * (widest + 2)
                        if GetLeft(ctx, layout, model) > 1 and PutIn(ctx, layout, area, model, "bookcase", side, back + deepest + 2 + model.depth / 2, 0)
                            and PutIn(ctx, layout, area, model, "bookcase", side, back + deepest - model.depth / 2, 2) then
                            count = count + 2
                        end
                    end
                end
                if count == 0 then return false end
                KeepArea(layout, area)
                KeepAround(layout, area, 95)
                return true
            end
        end
    end
    return false
end

local TUB_SEATS = Split("stool endtable nightstand")

-- A tub with a divider at one end and a stool for the towels at the other.
function GROUPS.bath(ctx, layout, step)
    local model = PickUse(ctx, layout, step.uses, RateBig)
    if not model then return false end
    local tub = NewPiece(model, "stand")
    StartGroup(layout, tub)
    if not FindWallSpot(ctx, layout, tub, 100, SPOTS.focus) then return false end
    tub.isFocus = true
    Add(layout, tub)
    KeepZone(layout, tub, 100, 0)
    local side, worth = ctx.random() < 0.5 and 1 or -1, 3
    local stool = PickUse(ctx, layout, TUB_SEATS, RateNarrow, 80)
    if stool then
        local piece = NewPiece(stool, "sidetable")
        piece.isForTowels = true
        if PutBeside(ctx, layout, piece, tub, side, 12) or PutBeside(ctx, layout, piece, tub, -side, 12) then
            Add(layout, piece)
            worth = worth + 2
        end
    end
    local screen = Pick(ctx, layout, ctx.uses.divider, RateNarrow, 260)
    if screen then
        -- It stands at the end of the tub and hides it from the side.
        local piece = NewPiece(screen, "filler")
        for try = 1, 2 do
            local direction = try == 1 and -side or side
            local across = direction * (tub.hw + 14 + piece.hd)
            piece.ax, piece.az = tub.az * direction, -tub.ax * direction
            piece.x = tub.x + tub.az * across + tub.ax * (piece.hw - tub.hd)
            piece.z = tub.z - tub.ax * across + tub.az * (piece.hw - tub.hd)
            piece.px, piece.pz, piece.group = tub.px, tub.pz, tub.group
            if IsFree(ctx, layout, piece) then
                Add(layout, piece)
                worth = worth + 2
                break
            end
        end
    end
    tub.worth, tub.rugWidth, tub.rugDepth, tub.rugOut = worth, tub.hw * 1.6, 110, tub.hd + 65
    return true
end

-- Piles of books on the floor next to a bookcase or a desk.
function GROUPS.bookpiles(ctx, layout)
    local model = Pick(ctx, layout, ctx.uses.bookpile, function(model)
        return max(model.width, model.depth) <= 110 and 0 or nil
    end)
    if not model then return false end
    local pile = NewPiece(model, "filler")
    StartGroup(layout, pile)
    return FindWallSpot(ctx, layout, pile, 0, function(_, _, piece)
        return IsBesideSolid(layout, piece) and 1 or nil
    end) and Add(layout, pile) ~= nil
end
