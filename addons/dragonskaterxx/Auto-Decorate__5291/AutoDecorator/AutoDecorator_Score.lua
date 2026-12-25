-- Auto Decorator: how good is a planned room? The rules come from interior design guides
-- and from research on furniture layouts (Merrell et al., SIGGRAPH 2011). Pure math.

local AD = AutoDecorator
local Layout = AD.Layout
local Planner = AD.Planner

local CELL = 30                   -- walking check: size of a grid cell in cm
local BODY = 24                   -- half the width of a person

local VALUES = {
    bed = 14, table = 8, desk = 7, sofa = 7, bookcase = 5, tall = 4, dresser = 4.5, trunk = 2.5,
    sidetable = 2, chair = 2.2, filler = 1.6, rug = 5, painting = 2.5, hanging = 2.5, mirror = 2.5, shelf = 2,
    toplight = 2.5, floorlight = 3, sconce = 2, chandelier = 5, book = 1, small = 0.8, dish = 0.6,
    counter = 5, hearth = 9, stand = 3.5, footstool = 1, pillow = 1.3, drop = 1.5,
}
-- Some uses are worth more than others with the same role.
local USE_VALUES = {
    stove = 8, tub = 11, altar = 11, throne = 10, station = 6, workstation = 4.5, displaycase = 5, coffin = 6, cradle = 6,
    lectern = 4, statue = 4, keg = 3, instrument = 3, buffet = 6, plant = 2, divider = 2.5, clock = 3,
}
-- Things that count by their use, not all together.
local BY_USE = { stand = true, filler = true, small = true, dish = true, counter = true, chair = false }
local NEXT_ONE = 0.85             -- each further piece of a role counts this much of the one before
-- Many of the same are fine.
local MATCHING = { chair = true, toplight = true, sconce = true, sofa = true, bookcase = true, counter = true, dish = true, pillow = true }
local NEXT_TABLE = { table = 0.45, sidetable = 0.7 } -- one table is nice, many are clutter

local abs, sqrt, floor, min, max, huge = math.abs, math.sqrt, math.floor, math.min, math.max, math.huge

local worth, perModel = {}, {}    -- reused

------------------------------------------------------------------------
-- Can you walk to everything?
------------------------------------------------------------------------

local function BuildGrid(ctx)
    local room = ctx.room
    local minX, maxX, minZ, maxZ = huge, -huge, huge, -huge
    for _, corner in ipairs(room.corners) do
        minX, maxX = min(minX, corner.x), max(maxX, corner.x)
        minZ, maxZ = min(minZ, corner.z), max(maxZ, corner.z)
    end
    local walk = { x = minX, z = minZ, columns = math.ceil((maxX - minX) / CELL), rows = math.ceil((maxZ - minZ) / CELL) }
    walk.floor, walk.cells, walk.queue = {}, {}, {}
    for row = 0, walk.rows - 1 do
        for column = 0, walk.columns - 1 do
            local x, z = minX + (column + 0.5) * CELL, minZ + (row + 0.5) * CELL
            walk.floor[row * walk.columns + column + 1] =
                Layout.IsInside(room, x, z) and Layout.GetWallGap(room, x, z) >= BODY * 0.6
        end
    end
    ctx.walk = walk
end

local function GetCell(walk, x, z)
    local column, row = floor((x - walk.x) / CELL), floor((z - walk.z) / CELL)
    if column < 0 or row < 0 or column >= walk.columns or row >= walk.rows then return nil end
    return row * walk.columns + column + 1
end

-- Nobody can walk through a piece, or closer to it than half their width.
local function BlockCells(walk, piece)
    local x, z, ax, az, hd, hw = piece.x - walk.x, piece.z - walk.z, piece.ax, piece.az, piece.hd, piece.hw
    local reach = sqrt(hw * hw + hd * hd) + BODY
    local cells = walk.cells
    local first, last = max(0, floor((x - reach) / CELL)), min(walk.columns - 1, floor((x + reach) / CELL))
    for row = max(0, floor((z - reach) / CELL)), min(walk.rows - 1, floor((z + reach) / CELL)) do
        local dz, before = (row + 0.5) * CELL - z, row * walk.columns + 1
        for column = first, last do
            if cells[before + column] then
                local dx = (column + 0.5) * CELL - x
                local out, side = abs(dx * ax + dz * az) - hd, abs(dx * az - dz * ax) - hw
                if out < BODY and side < BODY and (out <= 0 or side <= 0 or out * out + side * side < BODY * BODY) then
                    cells[before + column] = false
                end
            end
        end
    end
end

-- Marks every cell that can be reached from a start point with 1. Returns how many.
local function Flood(walk, start)
    local cells, queue, columns = walk.cells, walk.queue, walk.columns
    local first, last, size = 1, 1, columns * walk.rows
    queue[1] = start
    cells[start] = 1
    while first <= last do
        local cell = queue[first]
        first = first + 1
        local column = (cell - 1) % columns
        local nextCell = cell - 1
        if column > 0 and cells[nextCell] == true then last = last + 1 queue[last] = nextCell cells[nextCell] = 1 end
        nextCell = cell + 1
        if column < columns - 1 and cells[nextCell] == true then last = last + 1 queue[last] = nextCell cells[nextCell] = 1 end
        nextCell = cell - columns
        if nextCell > 0 and cells[nextCell] == true then last = last + 1 queue[last] = nextCell cells[nextCell] = 1 end
        nextCell = cell + columns
        if nextCell <= size and cells[nextCell] == true then last = last + 1 queue[last] = nextCell cells[nextCell] = 1 end
    end
    return last
end

local function IsReached(walk, x, z)
    for dx = -1, 1 do
        for dz = -1, 1 do
            local cell = GetCell(walk, x + dx * CELL, z + dz * CELL)
            if cell and walk.cells[cell] == 1 then return true end
        end
    end
    return false
end

local function CountInGroup(layout, group, role)
    local count, model, isMatching = 0, nil, true
    for _, piece in ipairs(layout.solids) do
        if piece.group == group and piece.role == role then
            count = count + 1
            if model and piece.model ~= model then isMatching = false end
            model = piece.model
        end
    end
    return count, isMatching
end

-- Returns the number of blocked doors and of pieces nobody can get to.
local function CountBlocked(ctx, layout)
    local walk = ctx.walk
    for i = 1, #walk.floor do walk.cells[i] = walk.floor[i] end
    for _, piece in ipairs(layout.solids) do
        if piece.base < 180 and piece.top > 20 then BlockCells(walk, piece) end
    end
    local clear, blocked = ctx.clear, 0
    local isStarted = false
    for i = 1, #clear, 3 do
        if isStarted then
            if not IsReached(walk, clear[i], clear[i + 2]) then blocked = blocked + 1 end
        else
            local cell = GetCell(walk, clear[i], clear[i + 2])
            -- A mark in a doorway may lie outside of the floor grid: start next to it.
            for dx = -2, 2 do
                for dz = -2, 2 do
                    local near = GetCell(walk, clear[i] + dx * CELL, clear[i + 2] + dz * CELL)
                    if near and walk.cells[near] == true and (not cell or walk.cells[cell] ~= true) then cell = near end
                end
            end
            if cell and walk.cells[cell] == true then
                Flood(walk, cell)
                isStarted = true
            end
        end
    end
    if not isStarted then
        -- No door marked: the largest free part of the room counts.
        local bestStart, most = nil, 0
        for i = 1, #walk.cells do
            if walk.cells[i] == true then
                local size = Flood(walk, i)
                if size > most then bestStart, most = i, size end
            end
        end
        if not bestStart then return 1, 0 end
        for i = 1, #walk.cells do
            if walk.cells[i] == 1 then walk.cells[i] = true end
        end
        Flood(walk, bestStart)
    end
    local unreached = 0
    for _, piece in ipairs(layout.solids) do
        local role = piece.role
        -- Tables and desks are used from their chairs.
        if Planner.USED_BY_PEOPLE[role] and not piece.isFixed
            and not ((role == "table" or role == "desk") and CountInGroup(layout, piece.group, "chair") > 0)
            and not piece.isFiller then
            local out, across = piece.hd + BODY + 10, piece.hw + BODY + 10
            if not (IsReached(walk, piece.x + piece.ax * out, piece.z + piece.az * out)
                or IsReached(walk, piece.x + piece.az * across, piece.z - piece.ax * across)
                or IsReached(walk, piece.x - piece.az * across, piece.z + piece.ax * across)
                or not piece.wall and IsReached(walk, piece.x - piece.ax * out, piece.z - piece.az * out)) then
                unreached = unreached + 1
            end
        end
    end
    return blocked, unreached
end

------------------------------------------------------------------------
-- The parts of the score. Each returns a number; higher is better.
------------------------------------------------------------------------

local RATE = {}

-- What's there. The first pieces of a role count most, and copies of one model get dull.
function RATE.pieces(ctx, layout)
    for key in pairs(worth) do worth[key] = nil end
    for model in pairs(perModel) do perModel[model] = nil end
    local score = 0
    for _, list in ipairs({ layout.solids, layout.flats, layout.tops, layout.wallPieces, layout.hanging }) do
        for _, piece in ipairs(list) do
            local value = USE_VALUES[piece.model.kind] or VALUES[piece.role]
            if value and not piece.isFixed then
                local key = BY_USE[piece.role] and piece.model.kind or piece.role
                local share = worth[key] or 1
                score = score + value * share
                worth[key] = share * (NEXT_TABLE[key] or NEXT_ONE)
                if not MATCHING[piece.role] and not piece.isInHall then
                    local count = (perModel[piece.model] or 0) + 1
                    perModel[piece.model] = count
                    if count > 2 then score = score - value * 0.6 end
                end
            end
        end
    end
    return score
end

-- The groups a room's style asks for, the most important ones first.
function RATE.steps(_, layout)
    for key in pairs(worth) do worth[key] = nil end
    local score = 0
    for _, piece in ipairs(layout.solids) do
        local step = piece.step
        if step then
            local share = step.isWanted and 1 or worth[step] or 1
            score = score + max(step.isWanted and 10 or 0, step.first) * 0.6 * share
            worth[step] = share * 0.5
        end
    end
    return score
end

-- Furniture that belongs together.
function RATE.groups(ctx, layout)
    local score = 0
    for _, piece in ipairs(layout.solids) do
        local role = piece.role
        if role == "bed" then
            local count, isMatching = CountInGroup(layout, piece.group, "sidetable")
            score = score + count * 1.8 + (count == 2 and isMatching and 2 or 0)
            score = score + 3 * (1 - min(1, abs(piece.s and piece.s / ctx.room.walls[piece.wall].length - 0.5 or 0) * 2))
        elseif role == "desk" then
            score = score + (CountInGroup(layout, piece.group, "chair") > 0 and 2 or -3)
        elseif role == "table" and (not piece.step or piece.step.group == "table") and not piece.isBuffet then
            local count, isMatching = CountInGroup(layout, piece.group, "chair")
            score = score + (count == 0 and -2 or min(count, 8) * 0.9 + (count % 2 == 0 and 1.5 or 0))
            if count >= 2 and isMatching then score = score + 1.5 end
        elseif piece.isNook then
            score = score + (CountInGroup(layout, piece.group, "sidetable") > 0 and 2 or 0) + (piece.isCorner and 1.5 or 0)
        end
        -- What the group has found out about itself.
        score = score + (piece.worth or 0)
    end
    return score
end

-- Empty bookcases look like nobody lives here. A room that starts simple has fewer of them instead.
function RATE.shelves(ctx, layout)
    return (ctx.most and -8 or -3) * (layout.emptyCases or 0)
end

-- Pools of warm light: every seat and bed within one, and the lights spread out.
function RATE.light(ctx, layout)
    local lights = Planner.CollectLights(layout)
    if #lights == 0 then return -6 end
    local wanted, lit = 0, 0
    for _, piece in ipairs(layout.solids) do
        local role = piece.role
        if role == "bed" or role == "desk" or role == "table" or role == "sofa" or role == "counter" or piece.isNook or piece.isFocus then
            local weight = role == "bed" and 2 or 1
            wanted = wanted + weight
            for i = 1, #lights, 3 do
                local x, z = lights[i] - piece.x, lights[i + 1] - piece.z
                if x * x + z * z < lights[i + 2] * lights[i + 2] then
                    lit = lit + weight
                    break
                end
            end
        end
    end
    local bright, points, grid = 0, 0, ctx.grid
    for i = 1, #grid, 2 do
        points = points + 1
        local gridX, gridZ = grid[i], grid[i + 1]
        for k = 1, #lights, 3 do
            local x, z, reach = lights[k] - gridX, lights[k + 1] - gridZ, lights[k + 2]
            if x * x + z * z < reach * reach then
                bright = bright + 1
                break
            end
        end
    end
    local crowded = 0
    for i = 1, #lights, 3 do
        for k = i + 3, #lights, 3 do
            local x, z = lights[k] - lights[i], lights[k + 1] - lights[i + 1]
            if x * x + z * z < 120 * 120 then crowded = crowded + 1 end
        end
    end
    return (wanted > 0 and lit / wanted * 7 or 0) + bright / points * 7 - min(4, crowded * 0.4)
end

-- About a third of the floor filled, and not all of it on one side.
function RATE.balance(ctx, layout)
    local area, x, z = 0, 0, 0
    for _, piece in ipairs(layout.solids) do
        if piece.base < 100 then
            local size = piece.hw * piece.hd * 4 * (0.6 + min(piece.top, 250) / 250)
            area, x, z = area + size, x + piece.x * size, z + piece.z * size
        end
    end
    if area == 0 then return -10 end
    local dx, dz = x / area - ctx.room.x, z / area - ctx.room.z
    local offset = sqrt(dx * dx + dz * dz) / sqrt(ctx.room.area)
    local share = Planner.GetCoverage(layout) / ctx.room.area
    local most = (ctx.style.full or 0.4) * ctx.crowd + 0.02
    return -25 * max(0, offset - 0.08) - 90 * max(0, share - most) - 25 * max(0, 0.2 - share)
end

-- Bare walls look unfinished, but one may stay calm.
function RATE.walls(ctx, layout)
    local bare = 0
    for wallIndex, wall in ipairs(ctx.room.walls) do
        if wall.length >= 200 then
            local isBare = true
            for _, list in ipairs({ layout.wallPieces, layout.solids }) do
                for _, piece in ipairs(list) do
                    if piece.wall == wallIndex then isBare = false break end
                end
            end
            if isBare then bare = bare + 1 end
        end
    end
    local over = 0
    for _, piece in ipairs(layout.wallPieces) do
        if piece.over then over = over + 1 end
    end
    return -2.5 * max(0, bare - 1) + min(4, over) * 1.2
end

-- A room in one style looks planned.
function RATE.style(ctx, layout)
    local same, all = 0, 0
    for _, piece in ipairs(layout.solids) do
        if not piece.isFixed and piece.role ~= "filler" then
            local size = sqrt(piece.hw * piece.hd)
            all = all + size
            if piece.model.theme == layout.theme then same = same + size end
        end
    end
    return all > 0 and same / all * 5 or 0
end

-- What makes the room what it is, like the cauldron in a lab. The first ones matter most.
function RATE.needs(ctx, layout)
    local score = 0
    for index, need in ipairs(ctx.style.needs) do
        if Planner.HasAny(layout, need.uses) then score = score + max(3, 7 - index) end
    end
    return score
end

-- A layout that can't be better than the best one doesn't get its exact score. parts: filled with
-- the single numbers, for tests.
function Planner.GetScore(ctx, layout, parts)
    local score = 0
    for name, rate in pairs(RATE) do
        local value = rate(ctx, layout)
        score = score + value
        if parts then parts[name] = value end
    end
    -- This takes longest, and it only ever costs points.
    if score > ctx.bestScore or parts then
        if not ctx.walk then BuildGrid(ctx) end
        local blocked, unreached = CountBlocked(ctx, layout)
        local value = -30 * blocked - 9 * unreached
        score = score + value
        if parts then parts.walking = value end
    end
    return score
end
