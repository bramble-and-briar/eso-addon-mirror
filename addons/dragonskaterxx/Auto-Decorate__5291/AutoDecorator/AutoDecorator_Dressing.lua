-- Auto Decorator: the dressing of a planned room. Rugs, lights, plants in the corners, pictures
-- on the walls. The things on tables are in AutoDecorator_Tops.lua. Pure math, no game calls.

local AD = AutoDecorator
local Layout = AD.Layout
local Planner = AD.Planner

local M2 = 10000                  -- cm2
local PICTURE_GAP = 20            -- between furniture and the picture above it
local PICTURE_SPACING = 12        -- between things on a wall
local WALL_END = 12               -- between a picture and the end of the wall
local SCONCE_SPACING = 140        -- between wall lights that aren't a pair
local DOOR_RADIUS = 90            -- no pictures around a keep-clear mark
local USUAL_CEILING = 380         -- pictures stay below it when the real height isn't known
local UNDER_CEILING = 15          -- between a picture and the ceiling
local HANGING_MIN = 235           -- lowest bottom of a chandelier where people walk
Planner.HANGING_MIN = HANGING_MIN
local ABOVE_TABLE = 95            -- between a table and the chandelier above it
local PICTURE_EVERY = 330         -- cm of walls per picture
local LIGHT_REACH = 230           -- a candle or lamp lights a pool of about this size

local abs, sqrt, floor, min, max, huge = math.abs, math.sqrt, math.floor, math.min, math.max, math.huge
local GetOverlap, GetDistance = Layout.GetOverlap, Layout.GetDistance
local Pick, PickUse, PickAny = Planner.Pick, Planner.PickUse, Planner.PickAny
local NewPiece, Add, GetLeft, HitsOther = Planner.NewPiece, Planner.Add, Planner.GetLeft, Planner.HitsOther

------------------------------------------------------------------------
-- Lights in the room, as a flat list: x, z, reach
------------------------------------------------------------------------

local LIGHT_ROLES = { toplight = LIGHT_REACH, floorlight = LIGHT_REACH + 40, sconce = LIGHT_REACH, chandelier = 380, hearth = 330 }
local lights = {}

function Planner.CollectLights(layout)
    local count = 0
    for _, list in ipairs({ layout.solids, layout.tops, layout.wallPieces, layout.hanging }) do
        for i = 1, #list do
            local piece = list[i]
            local reach = LIGHT_ROLES[piece.role]
            if reach then
                lights[count + 1], lights[count + 2], lights[count + 3] = piece.x, piece.z, reach
                count = count + 3
            end
        end
    end
    for i = #lights, count + 1, -1 do lights[i] = nil end
    return lights
end

-- Distance from a point to the nearest light.
local function GetLightDistance(x, z)
    local best = huge
    for i = 1, #lights, 3 do
        local dx, dz = lights[i] - x, lights[i + 1] - z
        local distance = dx * dx + dz * dz
        if distance < best then best = distance end
    end
    return sqrt(best)
end

------------------------------------------------------------------------
-- Rugs
------------------------------------------------------------------------

-- How well a rug's size fits what it should be: sizes as wide and deep as wanted are best.
local function RateRug(model, target)
    local long, short = max(target.width, target.depth), min(target.width, target.depth)
    if model.width > long * 1.5 or model.depth > short * 1.6 then return nil end
    return -3 * (abs(model.width - long) / long + abs(model.depth - short) / short)
end

local rugTarget = {}

-- (x, z) is the middle of what the rug belongs to. minOut: the rug's front edge has to come
-- at least this far out, for beds, where the rug lies half under the foot end.
-- wanted: this model and no other.
local function LayRug(ctx, layout, x, z, ax, az, width, depth, minOut, wanted)
    rugTarget.width, rugTarget.depth = width, depth
    local model = wanted or Pick(ctx, layout, ctx.stock.rug, RateRug, rugTarget)
    if not model then return false end
    local rug = NewPiece(model, "rug")
    -- The long side of the rug goes along the long side of the group.
    if width >= depth then rug.ax, rug.az = ax, az else rug.ax, rug.az = az, -ax end
    local room = ctx.room
    local reach = width >= depth and rug.hd or rug.hw
    if minOut then
        local out = max(minOut - reach, 0)
        x, z = x + ax * out, z + az * out
    end
    -- Too close to a wall: pull it toward the middle of the room.
    for _ = 0, 4 do
        rug.x, rug.z = x, z
        if Planner.IsRectInside(room, x, z, rug.ax, rug.az, rug.hd + 8, rug.hw + 8) then
            for _, other in ipairs(layout.flats) do
                if GetOverlap(x, z, rug.ax, rug.az, rug.hd, rug.hw,
                    other.x, other.z, other.ax, other.az, other.hd, other.hw) > 5 then return false end
            end
            rug.base = 1
            Add(layout, rug, "flats")
            return true
        end
        local dx, dz = ctx.middleX - x, ctx.middleZ - z
        local length = max(1, sqrt(dx * dx + dz * dz))
        x, z = x + dx / length * min(25, length), z + dz / length * min(25, length)
    end
    return false
end

function Planner.CountRugs(layout)
    local count = 0
    for _, piece in ipairs(layout.flats) do
        if piece.role == "rug" then count = count + 1 end
    end
    return count
end

local function RateCarpet(model)
    local long, short = max(model.width, model.depth), min(model.width, model.depth)
    if short > 240 or long < short * 1.2 then return nil end
    return min(long, 500) / 150 + min(model.left, 4) * 0.5 - abs(short - 160) / 100
end

-- How well several of the same rug in a row fit under a long table.
local function RateRowRug(model, target)
    local long, short = max(model.width, model.depth), min(model.width, model.depth)
    local amount = min(GetLeft(target.ctx, target.layout, model), max(1, floor(target.width / long + 0.3)))
    local covered = amount * long / target.width
    if covered < 0.55 or short < target.depth * 0.5 or short > target.depth * 1.4 then return nil end
    return 3 * min(1, covered) - 2 * abs(short - target.depth) / target.depth - amount * 0.1
end

local rowTarget = {}

-- Under a long table: one rug as long as the table, or the same one several times. A small one in
-- its middle would look lost.
local function LayRugRow(ctx, layout, piece)
    rowTarget.ctx, rowTarget.layout, rowTarget.width, rowTarget.depth = ctx, layout, piece.rugWidth, piece.rugDepth
    local model = Pick(ctx, layout, ctx.stock.rug, RateRowRug, rowTarget)
    if not model then return end
    local long, short = max(model.width, model.depth), min(model.width, model.depth)
    local amount = min(GetLeft(ctx, layout, model), max(1, floor(piece.rugWidth / long + 0.3)))
    for i = 1, amount do
        local along = (i - (amount + 1) / 2) * (long + 3)
        if not LayRug(ctx, layout, piece.rugX + piece.az * along, piece.rugZ - piece.ax * along, piece.ax, piece.az, long, short, nil, model) then return end
    end
end

-- Rugs in a line on the way to a throne.
local function LayCarpet(ctx, layout, throne)
    local model = Pick(ctx, layout, ctx.stock.rug, RateCarpet)
    if not model then return end
    local long, short = max(model.width, model.depth), min(model.width, model.depth)
    local out = throne.hd + 15 + long / 2
    local x, z = throne.centerX or throne.x, throne.centerZ or throne.z
    while out + long / 2 <= throne.hd + throne.carpet and GetLeft(ctx, layout, model) > 0 do
        if not LayRug(ctx, layout, x + throne.ax * out, z + throne.az * out, throne.ax, throne.az, short, long, nil, model) then return end
        out = out + long + 4
    end
end

-- The same between the tables of a hall, as far as there are rugs, from its middle out.
local function LayRunner(ctx, layout, piece)
    local model = Pick(ctx, layout, ctx.stock.rug, RateCarpet)
    if not model then return end
    local long, short = max(model.width, model.depth), min(model.width, model.depth)
    local amount = min(GetLeft(ctx, layout, model), floor(piece.runLength / (long + 4)))
    for i = 1, amount do
        local along = (i - (amount + 1) / 2) * (long + 4)
        LayRug(ctx, layout, piece.runX + piece.runAx * along, piece.runZ + piece.runAz * along, piece.runAx, piece.runAz, short, long, nil, model)
    end
end

local LARGE_RUG = 12              -- m2

local function RateLargeRug(model, room)
    local long, short = max(model.width, model.depth), min(model.width, model.depth)
    if long * short < LARGE_RUG * M2 or long * short > room.area * 0.4 or long > 0.8 * sqrt(room.area) then return nil end
    return long * short / room.area * 4
end

-- How well a rug lies there: things stand on it or next to it, not across its edge.
local function RateRugSpot(layout, x, z, ax, az, hd, hw)
    local score = 0
    for _, piece in ipairs(layout.solids) do
        local size = (piece.hw + piece.hd) / 2
        local dx, dz = piece.x - x, piece.z - z
        local out = max(abs(dx * ax + dz * az) - hd, abs(dx * az - dz * ax) - hw)
        if out < -size then
            if not piece.wall then score = score + size end
        elseif out < size then
            score = score - (piece.wall and 0.7 or 1) * size
        end
    end
    return score
end

-- Under the tables and seats in the middle of the room, in line with the walls.
local function LayLargeRug(ctx, layout)
    local model = Pick(ctx, layout, ctx.stock.rug, RateLargeRug, ctx.room)
    if not model then return end
    local room = ctx.room
    local long, short = max(model.width, model.depth), min(model.width, model.depth)
    local best, bestX, bestZ, bestAx, bestAz = -huge
    for turn = 1, 2 do
        local ax, az = room.longest.nx, room.longest.nz
        if turn == 2 then ax, az = az, -ax end
        for i = 1, #ctx.grid, 2 do
            local x, z = ctx.grid[i], ctx.grid[i + 1]
            if Planner.IsRectInside(room, x, z, ax, az, short / 2 + 40, long / 2 + 40) then
                local score = RateRugSpot(layout, x, z, ax, az, short / 2, long / 2) - sqrt((x - ctx.middleX) ^ 2 + (z - ctx.middleZ) ^ 2) / 10
                if score > best then best, bestX, bestZ, bestAx, bestAz = score, x, z, ax, az end
            end
        end
    end
    if bestX then LayRug(ctx, layout, bestX, bestZ, bestAx, bestAz, long, short, nil, model) end
end

local function LayRugs(ctx, layout)
    if not ctx.stock.rug or ctx.style.noRugs then return end
    local most = 1 + floor(ctx.room.area / M2 / (ctx.style.isWorkplace and 20 or 11))
    local function HasRoom() return Planner.CountRugs(layout) < most end
    local solids = layout.solids
    -- A rug as large as a small room makes a large one warm. All that stands free is on it.
    if ctx.isSpacious then LayLargeRug(ctx, layout) end
    -- Groups that know where their rug goes, like sofas around a table.
    for _, piece in ipairs(solids) do
        if piece.runLength then LayRunner(ctx, layout, piece) end
        if piece.carpet then
            LayCarpet(ctx, layout, piece)
        elseif piece.isRugRow then
            LayRugRow(ctx, layout, piece)
        elseif HasRoom() and piece.rugWidth then
            local out = piece.rugOut or 0
            LayRug(ctx, layout, (piece.rugX or piece.x) + piece.ax * out, (piece.rugZ or piece.z) + piece.az * out,
                piece.ax, piece.az, piece.rugWidth, piece.rugDepth)
        end
    end
    for _, piece in ipairs(solids) do
        if HasRoom() and piece.role == "table" and not piece.wall and not piece.rugWidth then
            LayRug(ctx, layout, piece.x, piece.z, piece.ax, piece.az, piece.hw * 2 + 150, piece.hd * 2 + 150)
        elseif HasRoom() and piece.role == "bed" then
            LayRug(ctx, layout, piece.x, piece.z, piece.ax, piece.az, piece.hw * 2 + 130, piece.hd * 1.4, piece.hd + 55)
        elseif HasRoom() and piece.role == "sofa" and piece.wall and not piece.rugWidth and not piece.isWaiting then
            LayRug(ctx, layout, piece.x, piece.z, piece.ax, piece.az, piece.hw * 2 + 60, 200, piece.hd + 160)
        end
    end
    for _, piece in ipairs(solids) do
        if HasRoom() and piece.isNook then
            LayRug(ctx, layout, piece.x, piece.z, piece.ax, piece.az, 190, 140, piece.hd + 80)
        end
    end
    -- The middle of the room, when nothing else has claimed it.
    local isFree = Planner.CountRugs(layout) == 0 or ctx.room.area < 50 * M2 or ctx.style.keepMiddle
    if HasRoom() and isFree and (not ctx.style.isWorkplace or ctx.random() < 0.5) then
        local side = sqrt(ctx.room.area)
        LayRug(ctx, layout, ctx.middleX, ctx.middleZ, ctx.room.longest.nx, ctx.room.longest.nz, side * 0.6, side * 0.42)
    end
end

------------------------------------------------------------------------
-- Standing lights, plants, baskets
------------------------------------------------------------------------

local function IsInCorner(ctx, piece, wall)
    return Planner.GetEndGap(piece, wall) < 30
end

local darkSeats = {}              -- reused: seats and desks without a light nearby

local function CollectDarkSeats(layout)
    local count = 0
    for _, piece in ipairs(layout.solids) do
        if (piece.isNook or piece.role == "sofa" or piece.role == "desk" or piece.isFocus) and GetLightDistance(piece.x, piece.z) > 170 then
            count = count + 1
            darkSeats[count] = piece
        end
    end
    for i = #darkSeats, count + 1, -1 do darkSeats[i] = nil end
end

local function RateLightSpot(ctx, layout, piece, wall)
    local isInCorner, isBeside = IsInCorner(ctx, piece, wall), Planner.IsBesideSolid(layout, piece)
    -- A candle on the floor looks lost in front of a bare wall.
    if piece.role == "toplight" and not isInCorner and not isBeside then return nil end
    local score = min(GetLightDistance(piece.x, piece.z), 450) / 130
        + (isInCorner and 0.8 or 0) + (isBeside and 1 or 0)
    -- A seat without a light nearby needs it most.
    for i = 1, #darkSeats do
        local other = darkSeats[i]
        if GetDistance(piece.x, piece.z, other.x, other.z, other.ax, other.az, other.hd, other.hw) < 110 then
            score = score + 1.8
            break
        end
    end
    return score
end

local function RateFillerSpot(ctx, layout, piece, wall)
    local isInCorner, isBeside = IsInCorner(ctx, piece, wall), Planner.IsBesideSolid(layout, piece)
    if not isInCorner and not isBeside then return nil end
    -- Tall things calm a corner, low ones belong next to furniture.
    if piece.top >= 110 then return isInCorner and 1.5 or 0 end
    return (isBeside and 1.2 or 0) + (isInCorner and 0.4 or 0)
end

-- What can hang on a wall doesn't stand on the floor.
local function RateForFloor(model)
    return not model.canHang and 0 or nil
end

local function AddDressing(ctx, layout, model, rate, noise)
    if not model then return false end
    local piece = NewPiece(model, model.role == "small" and "filler" or model.role)
    piece.isDressing = true
    if not Planner.FindWallSpot(ctx, layout, piece, 0, rate, noise) then return false end
    Add(layout, piece)
    return true
end

local function HasSurface(layout)
    for _, piece in ipairs(layout.solids) do
        if piece.model.surface and piece.role ~= "bed" and piece.role ~= "chair" and piece.role ~= "sofa" then return true end
    end
    return false
end

-- These three add one piece per call, and return whether there may be more.
local function AddFloorLights(ctx, layout)
    if layout.count("floorlight") >= 1 + Planner.GetAmount(ctx, (ctx.hall and ctx.wallArea / 11 or ctx.room.area / 14) / M2, 1.5) then return false end
    Planner.CollectLights(layout)
    CollectDarkSeats(layout)
    return AddDressing(ctx, layout, Pick(ctx, layout, ctx.stock.floorlight, RateForFloor), RateLightSpot, 0.6)
end

-- Candles and small lamps belong on tables. Only a room without any table gets them on the
-- floor, next to other furniture.
local function AddFloorCandles(ctx, layout)
    if HasSurface(layout) or #Planner.CollectLights(layout) / 3 >= 2 + floor(ctx.room.area / M2 / 12) then return false end
    CollectDarkSeats(layout)
    return AddDressing(ctx, layout, Pick(ctx, layout, ctx.stock.toplight, RateForFloor), RateLightSpot, 0.6)
end

local FLOOR_ROLES = { filler = true, stand = true, floorlight = true }

-- Not the big ones: those get their place earlier, or not at all.
local function RateFiller(model)
    return FLOOR_ROLES[model.role] and model.width <= 170 and model.depth <= 170 and 0 or nil
end

local function AddFillers(ctx, layout)
    local style, count = ctx.style, 0
    for _, piece in ipairs(layout.solids) do
        if piece.isFiller or piece.isFixed and piece.role == "filler" then count = count + 1 end
    end
    if count >= (2 + Planner.GetAmount(ctx, ctx.wallArea / M2 / (ctx.hall and 16 or 9))) * (style.fillers or 1) or layout.failedFillers >= 3 then return false end
    -- The ones the style names first come more often.
    local uses = style.floorUses
    local model = ctx.random() < 0.5 and PickUse(ctx, layout, uses, RateFiller) or PickAny(ctx, layout, uses, RateFiller)
    if AddDressing(ctx, layout, model, RateFillerSpot, 1) then
        layout.solids[#layout.solids].isFiller = true
    else
        layout.failedFillers = layout.failedFillers + 1
    end
    return true
end

------------------------------------------------------------------------
-- Walls
------------------------------------------------------------------------

-- Is there a free place for a piece on a wall? If so, the piece gets that place.
local function FitsOnWall(ctx, layout, piece, wallIndex, s, middle)
    local wall = ctx.room.walls[wallIndex]
    local hw, half = piece.hw, piece.model.height / 2
    if s - hw < WALL_END or s + hw > wall.length - WALL_END then return false end
    -- Without a known ceiling, pictures may be as high as you set them.
    local highest = ctx.ceiling and ctx.ceiling - UNDER_CEILING or max(USUAL_CEILING - UNDER_CEILING, ctx.paintingHeight + half)
    middle = min(middle, highest - half)
    local bottom, top = middle - half, middle + half
    if bottom < 20 then return false end
    for _, other in ipairs(layout.wallPieces) do
        if other.wall == wallIndex and abs(other.s - s) < other.hw + hw + PICTURE_SPACING
            and bottom < other.top + PICTURE_SPACING and top > other.base - PICTURE_SPACING then
            return false
        end
    end
    Planner.PutOnWall(piece, wall, wallIndex, s, 0)
    if not Planner.IsRectInside(ctx.room, piece.x, piece.z, piece.ax, piece.az, max(0, piece.hd - 1), hw) then return false end
    for _, other in ipairs(layout.solids) do
        if bottom < other.top + 8 and top > other.base
            and GetOverlap(piece.x, piece.z, piece.ax, piece.az, max(piece.hd, 20), hw,
                other.x, other.z, other.ax, other.az, other.hd, other.hw) > 0 then
            return false
        end
    end
    if piece.role == "sconce" then
        for _, other in ipairs(layout.wallPieces) do
            local dx, dz = other.x - piece.x, other.z - piece.z
            if other.role == "sconce" and dx * dx + dz * dz < SCONCE_SPACING * SCONCE_SPACING then return false end
        end
    end
    -- The wall pieces again, for those around the corner.
    if HitsOther(layout.wallPieces, piece, bottom, top) or HitsOther(layout.tops, piece, bottom, top)
        or HitsOther(layout.hanging, piece, bottom, top) then return false end
    local clear = ctx.clear
    for i = 1, #clear, 3 do
        if GetDistance(clear[i], clear[i + 2], piece.x, piece.z, piece.ax, piece.az, piece.hd, hw) < DOOR_RADIUS then
            return false
        end
    end
    piece.base, piece.top, piece.isMiddle = bottom, top, true
    return true
end

-- Hangs one piece at s, or two of them at the same distance left and right of it.
local function Hang(ctx, layout, model, role, wallIndex, s, middle, reach, over)
    local first, second = NewPiece(model, role), reach and NewPiece(model, role)
    if not FitsOnWall(ctx, layout, first, wallIndex, s - (reach or 0), middle) then return false end
    if second and not FitsOnWall(ctx, layout, second, wallIndex, s + reach, middle) then return false end
    first.over = over
    Add(layout, first, "wallPieces")
    if second then
        second.over = over
        Add(layout, second, "wallPieces")
    end
    return true
end

local function RatePictureOver(model, furniture)
    local share = model.width / (furniture.hw * 2)
    if share > 1 then return nil end
    -- Two thirds of the furniture's width looks best.
    return 2 - 3 * abs(share - 0.67)
end

-- What hangs above a piece of furniture, best first, and how often something does.
local OVER = {
    bed = { "painting tapestry map", 1 }, bedroll = { "painting banner tapestry", 0.6 },
    desk = { "map painting shelf", 0.95 }, workbench = { "shelf painting map", 0.9 }, kitchentable = { "shelf wallfood painting", 0.9 },
    counter = { "shelf wallfood painting", 0.85 }, stove = { "wallfood shelf plaque", 0.7 },
    vanity = { "mirror painting", 1 }, basin = { "mirror painting shelf", 1 }, dresser = { "mirror painting tapestry", 0.9 },
    sideboard = { "painting mirror shelf plaque", 0.95 }, cupboard = { "painting plaque shelf", 0.8 },
    sofa = { "painting tapestry map", 1 }, pew = { "painting tapestry relief", 0.8 }, bench = { "painting tapestry map", 0.9 },
    armchair = { "painting mirror", 0.4 }, chair = { "painting", 0.3 },
    fireplace = { "painting trophy plaque mirror relief", 1 }, altar = { "relief tapestry banner painting", 1 }, throne = { "banner tapestry trophy relief", 1 },
    trunk = { "painting shelf plaque", 0.5 }, displaycase = { "painting relief", 0.5 }, tub = { "painting shelf mirror", 0.6 },
    buffet = { "garland painting banner", 0.7 }, coffin = { "relief banner", 0.6 }, station = { "shelf plaque notice", 0.4 },
    table = { "painting shelf map", 0.6 }, endtable = { "painting mirror", 0.4 }, nightstand = { "painting", 0.3 }, teatable = { "painting", 0.4 },
    gametable = { "painting plaque", 0.5 }, instrument = { "painting tapestry", 0.5 }, bookcase = { "painting map", 0.7 },
}
for _, over in pairs(OVER) do over.uses = AD.Split(over[1]) end

local function GetUsualMiddle(ctx)
    return ctx.paintingHeight
end

local function GetShelfMiddle(ctx)
    return ctx.paintingHeight - 55
end

local function GetHangingMiddle(ctx, model)
    return max(ctx.paintingHeight, 35 + model.height / 2)
end

-- Garlands go high up, notices where people can read them.
local function GetHighMiddle(ctx)
    return ctx.paintingHeight + 70
end

local function GetReadingMiddle(ctx)
    return ctx.paintingHeight - 45
end

local MIDDLES = { shelf = GetShelfMiddle, tapestry = GetHangingMiddle, banner = GetHangingMiddle, curtain = GetHangingMiddle,
    garland = GetHighMiddle, notice = GetReadingMiddle }

local function GetMiddle(ctx, model)
    return (MIDDLES[model.kind] or GetUsualMiddle)(ctx, model)
end

local PAIRED = { painting = true, map = true, plaque = true }

local function HangOverFurniture(ctx, layout)
    local solids = layout.solids
    -- What the style hangs most, like maps in a study, comes before the paintings.
    local favorite = not ctx.style.isMixed and ctx.style.walls[1].uses[1]
    for i = 1, #solids do
        local under = solids[i]
        local over = under.wall and under.top <= 215 and OVER[under.model.kind]
        if over and under.role ~= "small" and ctx.random() < over[2] then
            local model
            for j = 1, favorite and favorite ~= "shelf" and #over.uses or 0 do
                if over.uses[j] == favorite and ctx.random() < 0.6 then model = Pick(ctx, layout, ctx.uses[favorite], RatePictureOver, under) end
            end
            model = model or PickUse(ctx, layout, over.uses, RatePictureOver, under)
            -- Lamps and bottles need the space under a shelf.
            if model and model.role == "shelf" and under.top > 130 then
                model = PickUse(ctx, layout, over.uses, function(other, furniture)
                    return other.role ~= "shelf" and RatePictureOver(other, furniture) or nil
                end, under)
            end
            if model then
                local middle = max(GetMiddle(ctx, model), under.top + PICTURE_GAP + model.height / 2)
                -- Small pictures over wide furniture hang in pairs.
                local isPair = PAIRED[model.kind] and model.width < under.hw * 0.85 and GetLeft(ctx, layout, model) >= 2
                local reach = model.width / 2 + PICTURE_SPACING / 2 + 1
                under.hasPicture = isPair and Hang(ctx, layout, model, model.role, under.wall, under.s, middle, reach, under)
                    or Hang(ctx, layout, model, model.role, under.wall, under.s, middle, nil, under)
            end
        end
    end
end

-- Lanterns only hang where there are no real wall lights left.
local function RateForWall(model)
    return model.canHang and -3 or 0
end

-- Two matching pieces left and right of a bed, a sofa, a throne, or furniture with a picture
-- above it.
local function HangPairs(ctx, layout, role, chance, middleOf)
    if not ctx.stock[role] then return end
    for _, center in ipairs(layout.solids) do
        if center.wall and (center.hasPicture or center.isFocus or center.role == "bed" or center.role == "sofa")
            and not center.isFlanked and ctx.random() < chance then
            local model = Pick(ctx, layout, ctx.stock[role], RateForWall)
            if model and GetLeft(ctx, layout, model) >= 2 then
                center.isFlanked = Hang(ctx, layout, model, role, center.wall, center.s, middleOf(ctx, model),
                    center.hw + 14 + model.width / 2)
            end
        end
    end
end

local function GetSconceMiddle(ctx)
    return ctx.paintingHeight - 10
end

local wallSpots = {}              -- reused
local hungAt, hungHalf = {}, {}   -- reused: what hangs on a wall, where and half as wide as what

-- The best free place on any wall: the middle of a wall or of the space between two things.
local function HangAnywhere(ctx, layout, model, middleOf, rate)
    if not model then return false end
    local hw, middle = model.width / 2, middleOf(ctx, model)
    local count = 0
    for wallIndex, wall in ipairs(ctx.room.walls) do
        if wall.length >= hw * 2 + 2 * WALL_END and wallIndex ~= layout.quietWall then
            local crowd = 0
            for _, other in ipairs(layout.wallPieces) do
                if other.wall == wallIndex then
                    crowd = crowd + 1
                    hungAt[crowd], hungHalf[crowd] = other.s, other.hw
                end
            end
            for s = hw + WALL_END, wall.length - hw - WALL_END, 30 do
                local nearest = min(s, wall.length - s)
                for i = 1, crowd do
                    local gap = abs(hungAt[i] - s) - hungHalf[i]
                    if gap < nearest then nearest = gap end
                end
                local score = min(nearest, 260) / 100 - crowd * 0.7 + ctx.random() * 0.7
                    + (rate and rate(wall.x + wall.dx * s, wall.z + wall.dz * s) or 0)
                count = count + 1
                wallSpots[count] = wallSpots[count] or {}
                local spot = wallSpots[count]
                spot.wall, spot.s, spot.score = wallIndex, s, score
            end
        end
    end
    -- Try the best few.
    for _ = 1, min(count, 12) do
        local best
        for i = 1, count do
            local spot = wallSpots[i]
            if spot.score > -huge and (not best or spot.score > best.score) then best = spot end
        end
        if not best or best.score == -huge then return false end
        if Hang(ctx, layout, model, model.canHang and "sconce" or model.role, best.wall, best.s, middle) then return true end
        best.score = -huge
    end
    return false
end

local function RateDarkness(x, z)
    return min(GetLightDistance(x, z), 400) / 120
end

local function GetWeight(ctx, use)
    for _, wall in ipairs(ctx.style.walls) do
        for _, other in ipairs(wall.uses) do
            if other == use then return wall.weight end
        end
    end
    return 0
end

-- Shelves that found no furniture to hang above. They come before the things that stand on them.
local function HangShelves(ctx, layout)
    if not ctx.stock.shelf then return end
    -- Low bookcases hang in styles without shelves, too.
    local weight = ctx.style.isMixed and 1 or max(GetWeight(ctx, "shelf"), 0.7)
    for _ = 1, floor((1 + ctx.wallArea / M2 / 25) * weight + ctx.random()) do
        if ctx.random() < 0.6 then HangAnywhere(ctx, layout, Pick(ctx, layout, ctx.stock.shelf), GetShelfMiddle) end
    end
end

-- What to hang next: by chance, but only out of what you have and what still found a place.
local function PickWallArt(ctx, layout, fails)
    local best, bestScore
    for _, wall in ipairs(ctx.style.walls) do
        if (fails[wall] or 0) < 2 and wall.uses[1] ~= "shelf" then
            -- Much of one thing gets dull.
            local score = ctx.random() * wall.weight / (1 + 0.35 * (fails.count[wall] or 0))
            if not best or score > bestScore then best, bestScore = wall, score end
        end
    end
    return best, best and PickAny(ctx, layout, best.uses)
end

-- The walls are dressed in three parts. The last two hang one thing per call, and return whether
-- there may be more.
local function StartWalls(ctx, layout)
    local length = 0
    for _, wall in ipairs(ctx.room.walls) do length = length + wall.length end
    HangPairs(ctx, layout, "sconce", 0.8, GetSconceMiddle)
    HangPairs(ctx, layout, "hanging", 0.4, GetHangingMiddle)
    layout.pictures, layout.sconces = 0, 0
    for _, piece in ipairs(layout.wallPieces) do
        if piece.role == "sconce" then layout.sconces = layout.sconces + 1 else layout.pictures = layout.pictures + 1 end
    end
    layout.mostSconces, layout.mostPictures = Planner.GetAmount(ctx, length / 550), Planner.GetAmount(ctx, length / PICTURE_EVERY * (ctx.style.pictures or 1))
end

local function HangSconce(ctx, layout)
    if layout.sconces >= layout.mostSconces then return false end
    layout.sconces = layout.sconces + 1
    Planner.CollectLights(layout)
    return HangAnywhere(ctx, layout, Pick(ctx, layout, ctx.stock.sconce, RateForWall), GetSconceMiddle, RateDarkness)
end

local function HangPicture(ctx, layout)
    local fails = layout.pictureFails
    if not fails then
        fails = { count = {} }
        layout.pictureFails = fails
        -- At least one of what the style hangs most.
        local favorites = ctx.style.walls[1].uses
        if not ctx.style.isMixed and favorites[1] ~= "shelf" and not Planner.HasAny(layout, favorites)
            and HangAnywhere(ctx, layout, PickAny(ctx, layout, favorites), GetMiddle) then
            layout.pictures = layout.pictures + 1
        end
        return true
    end
    if layout.pictures >= layout.mostPictures then return false end
    local wall, model = PickWallArt(ctx, layout, fails)
    if not wall then return false end
    if model and HangAnywhere(ctx, layout, model, GetMiddle) then
        layout.pictures = layout.pictures + 1
        fails.count[wall] = (fails.count[wall] or 0) + 1
    else
        fails[wall] = (fails[wall] or 0) + (model and 1 or 2)
    end
    return true
end

------------------------------------------------------------------------
-- Chandeliers, only when the ceiling height is known
------------------------------------------------------------------------

-- Real chandeliers first, then lanterns that hang on a chain.
local function RateChandelier(model, highest)
    if model.height > highest then return nil end
    return (model.kind == "chandelier" and 4 or model.kind == "hanglight" and 1 or 0) + min(2, model.width / 100)
end

local function HangAt(ctx, layout, model, x, z)
    local piece = NewPiece(model, model.role)
    piece.x, piece.z, piece.ax, piece.az = x, z, ctx.room.longest.nx, ctx.room.longest.nz
    piece.base, piece.top, piece.isTop = ctx.ceiling - model.height, ctx.ceiling, true
    if not Planner.IsRectInside(ctx.room, x, z, piece.ax, piece.az, piece.hd, piece.hw) then return false end
    -- Nobody should walk into it at a door.
    if piece.base < HANGING_MIN and not Planner.IsClearOfMarks(ctx, x, z, piece.ax, piece.az, piece.hd, piece.hw) then return false end
    for _, list in ipairs({ layout.solids, layout.hanging, layout.wallPieces, layout.tops }) do
        for _, other in ipairs(list) do
            if other.top > piece.base and GetOverlap(x, z, piece.ax, piece.az, piece.hd, piece.hw,
                other.x, other.z, other.ax, other.az, other.hd, other.hw) > 0 then return false end
        end
    end
    Add(layout, piece, "hanging")
    return true
end

local function HangChandelier(ctx, layout, x, z, lowest)
    local model = Pick(ctx, layout, ctx.stock.chandelier, RateChandelier, ctx.ceiling - lowest)
    return model ~= nil and HangAt(ctx, layout, model, x, z)
end

-- Above a table, or over the middle of two that make a long one. It hangs clear of the vases and
-- candles on it, too.
local function HangOverTable(ctx, layout, piece)
    local x, z = piece.rugX or piece.x, piece.rugZ or piece.z
    local lowest = max(piece.top + ABOVE_TABLE, piece.isLow and HANGING_MIN or 0)
    for _, other in ipairs(layout.tops) do
        local dx, dz = other.x - x, other.z - z
        if dx * dx + dz * dz < 150 * 150 then lowest = max(lowest, other.top + 5) end
    end
    return HangChandelier(ctx, layout, x, z, lowest)
end

-- Above the table in the middle, else in the middle of the room, else as close to it as
-- possible.
local function HangFirst(ctx, layout)
    for _, piece in ipairs(layout.solids) do
        if piece.role == "table" and not piece.wall and HangOverTable(ctx, layout, piece) then return true end
    end
    for _, piece in ipairs(layout.solids) do
        if piece.isLow and not piece.wall and HangOverTable(ctx, layout, piece) then return true end
    end
    if HangChandelier(ctx, layout, ctx.middleX, ctx.middleZ, HANGING_MIN) then return true end
    local grid = ctx.grid
    for reach = 60, 300, 60 do
        for i = 1, #grid, 2 do
            local x, z = grid[i] - ctx.middleX, grid[i + 1] - ctx.middleZ
            local distance = sqrt(x * x + z * z)
            if distance <= reach and distance > reach - 60
                and HangChandelier(ctx, layout, grid[i], grid[i + 1], HANGING_MIN) then return true end
        end
    end
    return false
end

local ROW_SPACING = 480

-- The same chandelier several times in the middle line of a long hall, or in two lines of a wide
-- one. Returns whether it worked.
local function HangRow(ctx, layout)
    local longest, area = ctx.room.longest, ctx.room.area
    local width = area / longest.length
    local model = Pick(ctx, layout, ctx.stock.chandelier, function(model)
        local rate = model.width >= 60 and GetLeft(ctx, layout, model) >= 2 and RateChandelier(model, ctx.ceiling - HANGING_MIN)
        return rate and rate + min(model.left, 4) * 0.5 or nil
    end)
    if not model then return false end
    local left, lines = GetLeft(ctx, layout, model), width >= 1000 and 2 or 1
    for line = lines, 1, -1 do
        for amount = min(4, floor(left / line), floor(longest.length / ROW_SPACING + 0.5)), 2, -1 do
            local count = 0
            for i = 1, amount do
                for k = 1, line do
                    local along, across = (i - (amount + 1) / 2) * longest.length / amount, (k - (line + 1) / 2) * width / 2
                    if count == (i - 1) * line + k - 1 and HangAt(ctx, layout, model, ctx.middleX + longest.dx * along + longest.nx * across,
                        ctx.middleZ + longest.dz * along + longest.nz * across) then count = count + 1 end
                end
            end
            if count == amount * line then return true end
            for _ = 1, count do Planner.RemoveLast(layout, "hanging") end
        end
    end
    return false
end

local LARGE_HALL = 75             -- m2

local function IsFarFromHanging(layout, x, z)
    for _, other in ipairs(layout.hanging) do
        local dx, dz = other.x - x, other.z - z
        if dx * dx + dz * dz < 330 * 330 then return false end
    end
    return true
end

-- One big table in the middle of things: the first chandelier belongs above it.
local function HasMainTable(layout)
    local group
    for _, piece in ipairs(layout.solids) do
        if piece.role == "table" and not piece.wall then
            if group and piece.group ~= group then return false end
            group = piece.group
        end
    end
    return group ~= nil
end

local HALL_SPACING = 450

-- How well a chandelier fits a hall, with as many as possible of the same.
local function RateHallChandelier(model, wanted)
    if GetLeft(wanted.ctx, wanted.layout, model) < wanted.least then return nil end
    local rate = RateChandelier(model, wanted.ctx.ceiling - HANGING_MIN)
    return rate and rate + min(GetLeft(wanted.ctx, wanted.layout, model), wanted.amount) * 0.7
end

local hallNeed = {}

-- In the line through the middle of a hall, or in two when there's a way between the tables. The
-- same ones across from each other.
local function HangInHall(ctx, layout)
    local hall, leads, across = ctx.hall, 0, 0
    for _, piece in ipairs(layout.solids) do
        if piece.isRugRow then
            leads = leads + 1
            if leads == 1 then across = abs(piece.across) end
        end
    end
    local rows = leads % 2 == 0 and across > 150 and hall.width >= 1000 and 2 or 1
    if rows == 1 then across = 0 end
    hallNeed.ctx, hallNeed.layout = ctx, layout
    local most = not ctx.most and 5 or rows == 1 and 3 or 2
    for amount = max(1, min(most, floor((hall.length - 300) / HALL_SPACING))), 1, -1 do
        local before, model, isDone = #layout.hanging, nil, true
        -- From the middle to both ends.
        for i = amount % 2 == 1 and 0 or 1, floor(amount / 2) do
            local along = amount % 2 == 1 and i or i - 0.5
            local wanted = (along == 0 and 1 or 2) * rows
            if not model or GetLeft(ctx, layout, model) < wanted then
                hallNeed.least, hallNeed.amount = wanted, amount * rows
                model = Pick(ctx, layout, ctx.stock.chandelier, RateHallChandelier, hallNeed, true)
            end
            along = along * hall.length / (amount + 0.4)
            for end_ = along == 0 and 1 or -1, 1, 2 do
                for side = rows == 1 and 1 or -1, 1, 2 do
                    local x = hall.x + hall.ax * along * end_ + hall.az * across * side
                    local z = hall.z + hall.az * along * end_ - hall.ax * across * side
                    isDone = isDone and model and Planner.GetDoorDistance(ctx, x, z) > max(model.width, model.depth) / 2 + Planner.CLEAR_RADIUS
                        and HangAt(ctx, layout, model, x, z)
                end
            end
            if not isDone then break end
        end
        if isDone then return true end
        while #layout.hanging > before do Planner.RemoveLast(layout, "hanging") end
    end
    return false
end

-- Large halls get more of them, in a line if you own several of the same, else above other
-- tables and bars, or far away from the first one.
local function HangChandeliers(ctx, layout)
    if not ctx.ceiling or not ctx.stock.chandelier or Planner.HasChandelier(layout) then return end
    if ctx.hall and HangInHall(ctx, layout) then return end
    if ctx.room.area >= LARGE_HALL * M2 and ctx.room.isSimple and not HasMainTable(layout) and HangRow(ctx, layout) then return end
    if not HangFirst(ctx, layout) then return end
    local more = min(4, floor((ctx.room.area / M2 - 35) / 40))
    if more < 1 then return end
    local first = layout.hanging[#layout.hanging]
    for _, piece in ipairs(layout.solids) do
        if more > 0 and not piece.wall and (piece.role == "table" or piece.isLow or piece.isBar) and IsFarFromHanging(layout, piece.x, piece.z)
            and (piece.isBar and HangChandelier(ctx, layout, piece.x, piece.z, HANGING_MIN) or not piece.isBar and HangOverTable(ctx, layout, piece)) then
            more = more - 1
        end
    end
    -- One at the other side of the room, across from the first one.
    local x, z = 2 * ctx.middleX - first.x, 2 * ctx.middleZ - first.z
    if more > 0 and Layout.IsInside(ctx.room, x, z) and IsFarFromHanging(layout, x, z) then HangChandelier(ctx, layout, x, z, HANGING_MIN) end
end

local function RateDrop(model, highest)
    return model.height <= highest and 0 or nil
end

-- Herbs and pots above the counters, planters above the plants of a garden, when the ceiling is
-- low enough to reach them.
local DROP_CEILING = 520

local function HangDrops(ctx, layout)
    if not ctx.ceiling or ctx.ceiling > DROP_CEILING or not ctx.uses.drop then return end
    local count = 0
    for _, piece in ipairs(layout.solids) do
        local isBelow = piece.role == "counter" or piece.isIsland or ctx.style.id == "garden" and piece.model.kind == "plant"
        if count < 3 and isBelow and ctx.random() < 0.6 then
            local model = Pick(ctx, layout, ctx.uses.drop, RateDrop, ctx.ceiling - piece.top - 80)
            if model and HangAt(ctx, layout, model, piece.x + piece.ax * 5, piece.z + piece.az * 5) then count = count + 1 end
        end
    end
end

------------------------------------------------------------------------

local function Prepare(ctx, layout)
    layout.share, layout.failedFillers = 1, 0
    -- One wall may stay calm, when there are enough of them.
    layout.quietWall = ctx.room.count >= 4 and ctx.random() < 0.6 and floor(ctx.random() * ctx.room.count) + 1 or nil
    -- Left over from an earlier try: the pieces of the best room are used again.
    for _, piece in ipairs(layout.solids) do piece.isFlanked, piece.hasPicture = nil, nil end
end

-- The parts of the dressing, in order. One that returns true is called again.
Planner.DRESSING = {
    Prepare, LayRugs, HangChandeliers, HangOverFurniture, HangShelves,
    -- From a file that's loaded later.
    function(ctx, layout) Planner.FillShelves(ctx, layout) end,
}
for _, part in ipairs(Planner.TOP_DRESSING) do table.insert(Planner.DRESSING, part) end
for _, part in ipairs({ AddFloorLights, AddFloorCandles, AddFillers, HangDrops, StartWalls, HangSconce, HangPicture }) do table.insert(Planner.DRESSING, part) end

-- When a room starts simple: how much of what's left each part may take. What isn't listed takes
-- all it can.
Planner.SHARES = {
    [LayRugs] = 0.2, [HangChandeliers] = 0.3, [HangOverFurniture] = 0.2, [HangShelves] = 0.1, [Planner.DRESSING[6]] = 0.35,
    [Planner.TOP_DRESSING[1]] = 0.4, [Planner.TOP_DRESSING[2]] = 0.6, [Planner.TOP_DRESSING[3]] = 0.3,
    [AddFloorLights] = 0.5, [AddFloorCandles] = 0.5, [AddFillers] = 0.4, [HangDrops] = 0.3, [StartWalls] = 0.4, [HangSconce] = 0.6,
}
