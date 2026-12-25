-- Auto Decorator: large rooms. What stands in the middle of a hall is planned as a whole: one
-- long table out of several, rows of tables, or groups in straight lines, and always the same on
-- both sides of the middle. Pure math, no game calls.

local AD = AutoDecorator
local Layout, Planner = AD.Layout, AD.Planner
local GROUPS = Planner.GROUPS

local M2 = 10000                  -- cm2
-- m2 from which a room starts simple, and is a hall without being told.
local LARGE = 150
Planner.LARGE = LARGE
local LEAST_FLOOR = 240           -- free width and length a hall needs in its middle
local AT_WALLS = 185              -- furniture at a wall, and the way past it
local ACCURACY = 12               -- how exact the marks of the corners are
local PLACE = 80                  -- table edge per person
local LARGEST_PLACE = 120
local WALK, WIDE_WALK = 115, 210  -- between two lines, behind the chairs
local AISLE = 170                 -- the way through the middle
local HEAD_SPACE = 250            -- free floor in front of the head table
local SAME_HEIGHT, SAME_DEPTH = 5, 14 -- tables that differ less can make one long table
local MOST_LINES = 7
local MOST_AROUND = 8             -- chairs at a table that stands alone
local SLOT = 480                  -- between groups in a line

local abs, sqrt, floor, min, max, huge = math.abs, math.sqrt, math.floor, math.min, math.max, math.huge
local Pick, GetLeft, NewPiece, Add = Planner.Pick, Planner.GetLeft, Planner.NewPiece, Planner.Add
local IsFree, IsRectInside, Hits = Planner.IsFree, Planner.IsRectInside, Planner.Hits
local RemoveLast, KeepAround, PutAtTable = Planner.RemoveLast, Planner.KeepAround, Planner.PutAtTable

------------------------------------------------------------------------
-- The floor of a hall
------------------------------------------------------------------------

-- The largest rectangle in the room that's in line with its longest wall. Returns its middle, half
-- its size along that wall and half its size across.
local function FindRectangle(room)
    local dx, dz, nx, nz = room.longest.dx, room.longest.dz, room.longest.nx, room.longest.nz
    local alongs, acrosses, isStraight = {}, {}, true
    for i, corner in ipairs(room.corners) do
        alongs[i], acrosses[i] = corner.x * dx + corner.z * dz, corner.x * nx + corner.z * nz
        local turn = abs(room.walls[i].dx * dx + room.walls[i].dz * dz)
        if turn > 0.15 and turn < 0.985 then isStraight = false end
    end
    table.sort(alongs)
    table.sort(acrosses)
    if not isStraight then
        -- A slanted wall may cut off any part.
        for _, list in ipairs({ alongs, acrosses }) do
            local first, last = list[1], list[#list]
            for i = 1, 7 do list[#list + 1] = first + (last - first) * i / 8 end
            table.sort(list)
        end
    end
    local best, bestX, bestZ, bestAlong, bestAcross = 0
    for i = 1, #alongs do
        for j = i + 1, #alongs do
            local halfAlong, along = (alongs[j] - alongs[i]) / 2, (alongs[j] + alongs[i]) / 2
            for k = 1, #acrosses do
                for l = k + 1, #acrosses do
                    local halfAcross = (acrosses[l] - acrosses[k]) / 2
                    if halfAlong * halfAcross > best then
                        local across = (acrosses[l] + acrosses[k]) / 2
                        local x, z = dx * along + nx * across, dz * along + nz * across
                        if IsRectInside(room, x, z, dx, dz, max(1, halfAlong - ACCURACY), max(1, halfAcross - ACCURACY)) then
                            best, bestX, bestZ, bestAlong, bestAcross = halfAlong * halfAcross, x, z, halfAlong, halfAcross
                        end
                    end
                end
            end
        end
    end
    return bestX, bestZ, bestAlong, bestAcross
end

-- Decides whether the room is planned as a hall. ctx.hall: x, z its middle; ax, az along its
-- longer side, away from the doors; length and width between the walls; mode, see below.
-- ctx.hall is nil in small rooms and for cozy styles.
-- mode of the choice: "cozy": never a hall; "long", "rows": always, with one line in its middle or
-- several; nil: when it's large.
function Planner.FindHall(ctx)
    ctx.hall = nil
    local mode, room = ctx.choice.mode, ctx.room
    if mode == "cozy" or not mode and ctx.style.isCozy then return end
    if not mode and room.area < LARGE * M2 then return end
    local x, z, halfAlong, halfAcross = FindRectangle(room)
    if not x or min(halfAlong, halfAcross) * 2 < 2 * AT_WALLS + LEAST_FLOOR then return end
    local ax, az = room.longest.dx, room.longest.dz
    if halfAlong < halfAcross then
        ax, az, halfAlong, halfAcross = room.longest.nx, room.longest.nz, halfAcross, halfAlong
    end
    if Planner.GetDoorDistance(ctx, x + ax * halfAlong, z + az * halfAlong) < Planner.GetDoorDistance(ctx, x - ax * halfAlong, z - az * halfAlong) then
        ax, az = -ax, -az
    end
    ctx.hall = { x = x, z = z, ax = ax, az = az, length = halfAlong * 2, width = halfAcross * 2, mode = mode }
end

-- Why a room isn't a hall, although it should be one. nil when all is well.
function Planner.GetHallProblem(ctx)
    local mode = ctx.choice.mode
    if ctx.hall or mode ~= "long" and mode ~= "rows" then return nil end
    return "This room is too small for " .. (mode == "long" and "a long table" or "rows of tables") .. ", so it got what fits."
end

------------------------------------------------------------------------
-- Lines of tables
--
-- A line is a list of models from one end to the other. frame: x, z the middle of the free floor,
-- ax, az the way the lines run, length and width of the free floor.
------------------------------------------------------------------------

local taken = {}                  -- reused: how many of a model are planned, but not placed yet

local function GetRest(ctx, layout, model)
    return GetLeft(ctx, layout, model) - (taken[model] or 0)
end

local function Take(model, amount)
    taken[model] = (taken[model] or 0) + amount
end

local function RateLineTable(model, line)
    local surface = model.surface
    if not surface or surface < 50 or surface > 125 or model.width < (line.isApart and 80 or 115) or model.depth > 200 then return nil end
    if model.isRound and not line.isApart or GetRest(line.ctx, line.layout, model) < line.copies then return nil end
    return min(model.width * GetRest(line.ctx, line.layout, model) / line.copies, 900) / 250 + min(model.depth, 130) / 100
end

local mates = {}                  -- reused: models that can stand in the same line

-- The first one, then those of its style, then the others that fit to it.
local function CollectMates(ctx, layout, first, line)
    local count = 1
    mates[1] = first
    for pass = 1, 2 do
        for _, use in ipairs(line.uses) do
            for _, model in ipairs(ctx.uses[use] or {}) do
                if model ~= first and (model.theme == first.theme) == (pass == 1) and RateLineTable(model, line)
                    and (line.isApart or abs(model.depth - first.depth) <= SAME_DEPTH and abs(model.surface - first.surface) <= SAME_HEIGHT) then
                    count = count + 1
                    mates[count] = model
                end
            end
        end
    end
    for i = #mates, count + 1, -1 do mates[i] = nil end
    return count
end

-- Fills a line up to a length. copies: how many lines get the same. gap: between two tables.
-- aisle: free floor in its middle, nil for a line without one. line.most: how many tables.
-- Returns whether there's something in it.
local function FillLine(ctx, layout, line, longest)
    local first = Planner.PickFirst(ctx, layout, line.uses, RateLineTable, line, true)
    if not first or first.width > longest then return false end
    local count, copies = CollectMates(ctx, layout, first, line), line.copies
    local length, right = 0, {}
    local center
    if not line.aisle then
        -- One in the middle, if a model has an odd one.
        for i = 1, count do
            local rest = floor(GetRest(ctx, layout, mates[i]) / copies)
            if rest % 2 == 1 and (i == 1 or mates[i].theme == first.theme or line.isMixed) then
                center = mates[i]
                Take(center, copies)
                length = center.width
                break
            end
        end
    else
        length = line.aisle - line.gap
    end
    local function AddPair(rightModel, leftModel)
        local width = rightModel.width + leftModel.width + 2 * line.gap
        if length + width > longest or #right + 2 + (center and 1 or 0) > line.most then return false end
        Take(rightModel, copies)
        Take(leftModel, copies)
        length = length + width
        right[#right + 1] = rightModel
        right[#right + 1] = leftModel
        return true
    end
    for i = 1, count do
        while GetRest(ctx, layout, mates[i]) >= 2 * copies and AddPair(mates[i], mates[i]) do end
    end
    -- Two different ones of nearly the same size may face each other, too.
    if not line.isApart then
        for i = 1, count do
            for k = i + 1, count do
                local one, other = mates[i], mates[k]
                if GetRest(ctx, layout, one) >= copies and GetRest(ctx, layout, other) >= copies
                    and abs(one.width - other.width) < 0.15 * one.width then AddPair(one, other) end
            end
        end
    end
    for i = #line, 1, -1 do line[i] = nil end
    for i = #right, 2, -2 do line[#line + 1] = right[i] end
    line.middle = #line + 0.5
    if center then line[#line + 1], line.middle = center, nil end
    for i = 1, #right, 2 do line[#line + 1] = right[i] end
    line.length, line.depth = max(0, #line - 1) * line.gap, 0
    if line.aisle and #line > 1 then line.length = line.length - line.gap + line.aisle end
    for i = 1, #line do line.length, line.depth = line.length + line[i].width, max(line.depth, line[i].depth) end
    return #line > 0
end

local function IsLonger(a, b) return a.length > b.length end

-- Puts the tables of a line on the floor. across: its distance from the middle of the frame, to the
-- right. Returns the first table, or nil when something is in the way.
local function PutLine(ctx, layout, frame, line, across)
    layout.groups = layout.groups + 1
    local group, lead = layout.groups, nil
    local along = -line.length / 2
    for i = 1, #line do
        local model = line[i]
        if line.aisle and i > line.middle and i - 1 < line.middle then along = along - line.gap + line.aisle end
        local desk = NewPiece(model, "table")
        local at = along + model.width / 2
        desk.x, desk.z = frame.x + frame.ax * at + frame.az * across, frame.z + frame.az * at - frame.ax * across
        -- Its long side runs along the line, its right end toward the line's end.
        desk.ax, desk.az, desk.group, desk.isInHall, desk.along = -frame.az, frame.ax, group, true, at
        if not IsFree(ctx, layout, desk) or GetLeft(ctx, layout, model) < 1 then
            for _ = 1, i - 1 do RemoveLast(layout) end
            return nil
        end
        -- Each table of its own is a group.
        if line.isApart and i < #line then
            layout.groups = layout.groups + 1
            group = layout.groups
        end
        Add(layout, desk)
        lead = lead or desk
        along = along + model.width + line.gap
    end
    return lead
end

------------------------------------------------------------------------
-- Seats along the lines
------------------------------------------------------------------------

local need = {}                   -- reused: what the next chairs have to be

local SEAT_RATES = { chair = 1, armchair = 0.5, stool = 0 }

local function RateHallChair(model, wanted)
    local bonus = SEAT_RATES[model.kind]
    if not bonus or model.width > 110 or model.depth > 120 or GetLeft(wanted.ctx, wanted.layout, model) < wanted.least then return nil end
    return min(GetLeft(wanted.ctx, wanted.layout, model), wanted.amount) * 0.6 + bonus * 2 + (model.dataId == wanted.like and 3 or 0)
end

local function RateHeadChair(model, wanted)
    if model.width > 175 or model.depth > 160 or GetLeft(wanted.ctx, wanted.layout, model) < wanted.least then return nil end
    -- In a throne room only the ruler sits on one.
    if model.kind == "throne" then return not wanted.ctx.style.set.throne and 3 or nil end
    return model.kind == "armchair" and 2.5 or model.kind == "chair" and 0 or nil
end

local function PickSeat(ctx, layout, rate, least, amount)
    need.ctx, need.layout, need.least, need.amount = ctx, layout, least, amount
    return Pick(ctx, layout, ctx.stock.chair, rate, need, true)
end

-- How many seats a room that starts simple may still get. The tables take some, too.
local function GetRoomFor(ctx, layout)
    return ctx.most and max(0, floor((layout.allowed - layout.total) * 0.85)) or huge
end

local function CountChairs(ctx, layout)
    need.ctx, need.layout, need.least, need.amount = ctx, layout, 1, 1
    local count = 0
    for _, model in ipairs(ctx.stock.chair or {}) do
        if RateHallChair(model, need) then count = count + GetLeft(ctx, layout, model) end
    end
    return min(count, GetRoomFor(ctx, layout))
end

local function AddChair(ctx, layout, model, desk, side, shift, isAcross)
    local chair = NewPiece(model, "chair")
    PutAtTable(chair, desk, side, shift)
    if isAcross then Planner.MoveAcross(chair, desk) end
    chair.isInHall = true
    if not IsFree(ctx, layout, chair) then return false end
    Add(layout, chair)
    return true
end

-- How many of these benches stand along a table, nil when they don't fit to it.
local function GetBenches(model, desk)
    local width = desk.hw * 2
    local amount = max(1, floor(width / model.width + 0.25))
    local share = amount * model.width / width
    if share < 0.55 or share > 1.12 or model.depth > 90 then return nil end
    return amount
end

-- Benches on both sides of all tables, all the same. Returns whether it worked.
local function SeatOnBenches(ctx, layout, desks)
    local model = Pick(ctx, layout, ctx.uses.bench, function(model)
        local wanted = 0
        for i = 1, #desks do
            local amount = GetBenches(model, desks[i])
            if not amount then return nil end
            wanted = wanted + 2 * amount
        end
        return GetLeft(ctx, layout, model) >= wanted and model.width / 100 or nil
    end)
    if not model then return false end
    for _, desk in ipairs(desks) do
        local amount = GetBenches(model, desk)
        for i = 1, amount do
            local shift = (i - (amount + 1) / 2) * max(model.width + 2, desk.hw * 2 / amount)
            AddChair(ctx, layout, model, desk, 0, shift)
            AddChair(ctx, layout, model, desk, 0, -shift, true)
        end
    end
    return true
end

local function IsNearerToMiddle(a, b)
    if abs(a.at - b.at) > 1 then return a.at < b.at end
    return a.order < b.order
end

-- Chairs on both sides of all tables. What there's most of comes to the middle, and the chairs at
-- places that mirror each other are the same as long as there are enough. share: of the places,
-- when there are more of them than chairs. Returns how many.
local function SeatOnChairs(ctx, layout, desks, share)
    local places, order = {}, 0
    for _, desk in ipairs(desks) do
        local amount = max(1, floor(floor(desk.hw * 2 / PLACE) * share + 0.5))
        if desk.hw * 2 / amount > LARGEST_PLACE * 1.6 then amount = amount + 1 end
        for i = 1, amount do
            local shift = (i - (amount + 1) / 2) * desk.hw * 2 / amount
            order = order + 1
            places[order] = { desk = desk, shift = shift, order = order, at = floor(abs(desk.along + shift) + 0.5) }
        end
    end
    table.sort(places, IsNearerToMiddle)
    local first, count, model = 1, 0, nil
    while first <= #places do
        -- All places that are as far from the middle as this one.
        local last = first
        while places[last + 1] and places[last + 1].at - places[first].at <= 3 do last = last + 1 end
        local wanted = (last - first + 1) * 2
        if not model or GetLeft(ctx, layout, model) < wanted then
            model = PickSeat(ctx, layout, RateHallChair, wanted, (#places - first + 1) * 2)
        end
        for i = first, last do
            local place, pair = places[i], model
            if not pair or GetLeft(ctx, layout, pair) < 2 then pair = PickSeat(ctx, layout, RateHallChair, 2, 2) end
            for side = 1, -1, -2 do
                -- The last ones are single chairs.
                if not pair or GetLeft(ctx, layout, pair) < 1 then pair = PickSeat(ctx, layout, RateHallChair, 1, 1) end
                if not pair then return count end
                if AddChair(ctx, layout, pair, place.desk, 0, place.shift * side, side < 0) then count = count + 1 end
            end
        end
        first = last + 1
    end
    return count
end

-- One chair at each end of a long table, better ones if you have them.
local function SeatAtEnds(ctx, layout, desks)
    local first, last = desks[1], desks[#desks]
    local model = PickSeat(ctx, layout, RateHeadChair, 2, 2)
    if not model or model.width > first.hd * 2 + 40 then return end
    AddChair(ctx, layout, model, first, -1, 0)
    AddChair(ctx, layout, model, last, 1, 0)
end

local AROUND = 92                 -- space per chair around a round table, at the chairs' middle

-- A chair at the rim of a round table is within the table's box, but not in the table.
local function IsFreeAt(ctx, layout, chair, desk)
    local top = desk.top
    desk.top = desk.base
    local isFree = IsFree(ctx, layout, chair)
    desk.top = top
    return isFree
end

-- Chairs on all sides of a table that stands alone, the same ones as far as possible. most: how
-- many. Returns how many.
local function SeatAround(ctx, layout, desk, most)
    local model = PickSeat(ctx, layout, RateHallChair, min(most, 4), most) or PickSeat(ctx, layout, RateHallChair, 1, most)
    if not model then return 0 end
    local count = 0
    if desk.model.isRound then
        desk.isAround = true
        local out = (desk.hw + desk.hd) / 2 + 6 + model.depth / 2
        local amount = max(2, min(most, floor(2 * math.pi * out / max(AROUND, model.width + 12))))
        amount = amount - amount % 2
        for i = 1, amount do
            if GetLeft(ctx, layout, model) < 1 then
                model = PickSeat(ctx, layout, RateHallChair, 1, amount - i + 1)
                if not model then return count end
            end
            -- Every second one across from the one before.
            local angle = (floor((i - 1) / 2) + (i % 2 == 0 and amount / 2 or 0) + 0.5) * 2 * math.pi / amount
            local cos, sin = math.cos(angle), math.sin(angle)
            -- The rim, and the way it looks there: oval tables are round here, too.
            local rimOut, rimSide, normOut, normSide = desk.hd * cos, desk.hw * sin, cos / desk.hd, sin / desk.hw
            local length = sqrt(normOut * normOut + normSide * normSide)
            normOut, normSide = normOut / length, normSide / length
            local dirX, dirZ = desk.ax * normOut + desk.az * normSide, desk.az * normOut - desk.ax * normSide
            local chair = NewPiece(model, "chair")
            local reach = 5 + chair.hd
            chair.x = desk.x + desk.ax * rimOut + desk.az * rimSide + dirX * reach
            chair.z = desk.z + desk.az * rimOut - desk.ax * rimSide + dirZ * reach
            chair.ax, chair.az, chair.group = -dirX, -dirZ, desk.group
            chair.isInHall, chair.isAround = true, true
            if IsFreeAt(ctx, layout, chair, desk) then
                Add(layout, chair)
                count = count + 1
            end
        end
        return count
    end
    local long = max(1, floor(desk.hw * 2 / PLACE))
    for place = 1, long + (desk.hd * 2 >= PLACE and 1 or 0) do
        for facing = 1, -1, -2 do
            if count >= most then return count end
            if GetLeft(ctx, layout, model) < 1 then
                model = PickSeat(ctx, layout, RateHallChair, 1, 2)
                if not model then return count end
            end
            local across = (floor(place / 2) * (place % 2 == 0 and 1 or -1) + (long % 2 == 0 and -0.5 or 0)) * (desk.hw * 2 / long)
            local isAdded
            if place > long then
                isAdded = AddChair(ctx, layout, model, desk, facing, 0)
            else
                isAdded = AddChair(ctx, layout, model, desk, 0, across * facing, facing < 0)
            end
            if isAdded then count = count + 1 end
        end
    end
    return count
end

------------------------------------------------------------------------
-- The head table: across the hall at its end, with seats on one side
------------------------------------------------------------------------

local function RateHeadTable(model, least)
    if not model.surface or model.isRound or model.width < least or model.depth > 170 or model.surface < 50 or model.surface > 125 then return nil end
    -- Better one there's only one of.
    return min(model.width, 400) / 100 - min(model.left, 5) * 0.7
end

-- Returns how much of the hall's length it takes, 0 without one.
local function AddHeadTable(ctx, layout, step)
    local hall = ctx.hall
    local model = Planner.PickFirst(ctx, layout, step.uses, RateHeadTable, 170)
    if not model then return 0 end
    need.ctx, need.layout, need.least = ctx, layout, 1
    local seat = PickSeat(ctx, layout, RateHallChair, 2, 6)
    if not seat then return 0 end
    local desk = NewPiece(model, "table")
    local behind = seat.depth + 100
    local out = hall.length / 2 - behind - desk.hd
    desk.x, desk.z, desk.ax, desk.az = hall.x + hall.ax * out, hall.z + hall.az * out, hall.ax, hall.az
    layout.groups = layout.groups + 1
    desk.group, desk.isInHall, desk.isHead, desk.isFocus = layout.groups, true, true, true
    if not IsFree(ctx, layout, desk) then return 0 end
    Add(layout, desk)
    -- The best chair in the middle, the others left and right of it.
    local master = PickSeat(ctx, layout, RateHeadChair, 1, 1) or seat
    local place = max(PLACE, seat.width + 12)
    local count, across = AddChair(ctx, layout, master, desk, 0, 0) and 1 or 0, max(place, (master.width + seat.width) / 2 + 12)
    while across + seat.width / 2 <= desk.hw + 15 and GetLeft(ctx, layout, seat) > 1 do
        for side = -1, 1, 2 do
            if AddChair(ctx, layout, seat, desk, 0, across * side) then count = count + 1 end
        end
        across = across + place
    end
    if count == 0 then
        RemoveLast(layout)
        return 0
    end
    KeepAround(layout, desk, behind)
    desk.worth, desk.rugWidth, desk.rugDepth = 5, desk.hw * 2 + 120, desk.hd * 2 + 160
    return behind + desk.hd * 2 + HEAD_SPACE - AT_WALLS
end

------------------------------------------------------------------------
-- The arrangement
------------------------------------------------------------------------

local SHAPES = { "one", "aisle", "cross", "apart" }
local shapes, shapeTurns = {}, {} -- reused

local function IsEarlierShape(a, b) return shapeTurns[a] > shapeTurns[b] end

-- The shapes to try, in a random order that prefers the ones with more weight. What the room's
-- setting asks for comes first.
local function OrderShapes(ctx, step)
    local mode = ctx.hall.mode
    for i = #shapes, 1, -1 do shapes[i] = nil end
    for _, shape in ipairs(SHAPES) do
        -- Nothing stands in the way to a throne or on a dance floor.
        if not step.aisle or shape == "aisle" or shape == "apart" then shapes[#shapes + 1] = shape end
        local weight = step.shapes[shape] or 0.01
        shapeTurns[shape] = ctx.random() ^ (1 / weight)
        if mode and (mode == "long") == (shape == "one") then shapeTurns[shape] = shapeTurns[shape] + 2 end
    end
    -- Single tables are for when nothing else works, or for places like taverns.
    if mode == "rows" and not step.shapes.apart then shapeTurns.apart = 0 end
    table.sort(shapes, IsEarlierShape)
    return shapes
end

local function HasTableInMiddle(layout)
    for _, piece in ipairs(layout.solids) do
        if piece.role == "table" and not piece.wall then return true end
    end
    return false
end

-- Plans the lines of one shape. plan: chairs and seats, how many there are without and with the
-- benches; seatDepth. Fills lines and returns how many, not placed yet.
local lines = {}                  -- reused

local function PlanLines(ctx, layout, step, shape, frame, isCross, plan)
    for model in pairs(taken) do taken[model] = nil end
    for i = #lines, 1, -1 do lines[i] = nil end
    -- How many lines fit: tables with chairs on both sides.
    local most = max(1, min(step.lines or MOST_LINES, floor((frame.width - (step.aisle or 0) + WALK) / (95 + 2 * plan.seatDepth + WALK))))
    local longest = frame.length * (0.65 + 0.35 * ctx.random())
    local hasAisle = isCross and frame.length >= 700 and ctx.random() < 0.7
    -- seats: how many the tables of the lines need. There are no more tables than seats for them.
    local count, seats = 0, 0
    local function AddLine(copies, isApart)
        local line = { ctx = ctx, layout = layout, uses = step.uses, copies = copies, gap = 0, isMixed = ctx.random() < 0.5, most = 99 }
        line.aisle = hasAisle and AISLE or nil
        -- Six of ten places at a long table are enough, and four chairs at a small one.
        local free, reach = ((isApart and plan.chairs or plan.seats) - seats) / copies, longest
        if isApart then
            line.isApart, line.gap, line.most = true, 2 * plan.seatDepth + 90, floor(free / 4)
        elseif count > 0 or plan.seats > 0 then
            reach = min(longest, max(count == 0 and 330 or 0, free / 0.6 * PLACE / 2))
        end
        if count > 0 and free < 4 or line.most < 1 and plan.seats > 0 or not FillLine(ctx, layout, line, reach) then return false end
        for _ = 1, copies do
            count = count + 1
            lines[count] = line
        end
        for i = 1, #line do seats = seats + copies * (isApart and 4 or 1.2 * floor(line[i].width / PLACE)) end
        return true
    end
    if isCross then
        while count < most and AddLine(1, shape == "apart") do end
        return count
    end
    if step.aisle then
        -- No line in the middle.
    elseif shape == "one" or shape == "apart" and ctx.random() < 0.5 or shape == "aisle" and most % 2 == 1 and ctx.random() < 0.5 then
        if not AddLine(1, shape == "apart") then return 0 end
        -- The one in the middle stays the longest.
        longest = min(longest, max(lines[1].length, 400))
    end
    if shape == "one" and (ctx.most or ctx.random() < 0.3) then return count end
    -- The others in pairs. Round tables can only stand on their own.
    while count + 2 <= most and (shape ~= "one" or count == 1) do
        local isApart = shape == "apart" or ctx.random() < 0.25 and not ctx.most
        -- In a room that starts simple, small tables beside the long ones have to wait.
        if not AddLine(2, isApart) and (isApart or ctx.most or not AddLine(2, true)) then break end
    end
    return count
end

-- The hall as it's seen from a throne: its ways run toward it.
local function FaceThrone(ctx, layout)
    local hall = ctx.hall
    for _, piece in ipairs(layout.solids) do
        if piece.isThrone then
            local ax, az = -piece.ax, -piece.az
            local isAlong = abs(ax * hall.ax + az * hall.az) > 0.7
            -- Its middle line goes through the throne.
            local across = ((piece.centerX or piece.x) - hall.x) * az - ((piece.centerZ or piece.z) - hall.z) * ax
            return { x = hall.x + az * across, z = hall.z - ax * across, ax = ax, az = az,
                length = isAlong and hall.length or hall.width, width = (isAlong and hall.width or hall.length) - 2 * abs(across) }
        end
    end
end

local function IsJoined(a, b)
    if (a.isApart or false) ~= (b.isApart or false) then return not a.isApart end
    return a.number < b.number
end

-- Long tables or rows of tables that fill the middle of a hall.
local function Arrange(ctx, layout, step, shape)
    local hall, before = step.front and FaceThrone(ctx, layout) or ctx.hall, #layout.solids
    local length, width, head = hall.length - 2 * AT_WALLS, hall.width - 2 * AT_WALLS, step.front or 0
    if head == 0 and not (ctx.most and shape == "one") and length >= 1100 and width >= 400 and ctx.random() < (step.head or 0) * (shape == "one" and 0.6 or 1) then
        head = AddHeadTable(ctx, layout, step)
    end
    length = length - head
    local frame = { x = hall.x - hall.ax * head / 2, z = hall.z - hall.az * head / 2, ax = hall.ax, az = hall.az, length = length, width = width }
    local isCross = shape == "cross" or shape == "apart" and not step.aisle and ctx.random() < 0.6
    if isCross then frame.ax, frame.az, frame.length, frame.width = hall.az, -hall.ax, width, length end
    local typical = PickSeat(ctx, layout, RateHallChair, 1, 20)
    local plan = { chairs = CountChairs(ctx, layout), seatDepth = typical and typical.depth + 6 or 70 }
    plan.seats = plan.chairs
    for _, model in ipairs(ctx.uses.bench or {}) do plan.seats = plan.seats + GetLeft(ctx, layout, model) end
    plan.seats = min(plan.seats, GetRoomFor(ctx, layout))
    local seatDepth = plan.seatDepth
    local count = PlanLines(ctx, layout, step, shape, frame, isCross, plan)
    if count == 0 then
        for i = #layout.solids, before + 1, -1 do RemoveLast(layout) end
        return false
    end

    -- Spread over the free width, but not too far apart.
    local used = 0
    for i = 1, count do used = used + lines[i].depth + 2 * seatDepth end
    local walk = count > 1 and max(WALK, min(isCross and WIDE_WALK or WIDE_WALK + 60, (frame.width - used - (step.aisle or 0)) / (count - 1))) or 0
    local sets, leads, amount, longest = {}, {}, 0, 0
    local function Put(line, across, set)
        local start = #layout.solids
        local lead = PutLine(ctx, layout, frame, line, across)
        if not lead then return false end
        for i = start + 1, #layout.solids do
            set[#set + 1] = layout.solids[i]
            amount = amount + floor(layout.solids[i].hw * 2 / PLACE) * 2
        end
        leads[#leads + 1], lead.line, lead.across, set.isApart = lead, line, across, line.isApart
        longest = max(longest, line.length)
        return true
    end
    if isCross then
        table.sort(lines, IsLonger)
        -- The longest one next to the head: a frame that runs across has its left side there.
        local across = -(used + walk * (count - 1)) / 2
        for i = 1, count do
            local half = lines[i].depth / 2 + seatDepth
            sets[i] = { number = i }
            Put(lines[i], across + half, sets[i])
            across = across + 2 * half + walk
        end
    else
        local first, across = 1, max(walk, step.aisle or AISLE) / 2
        if count % 2 == 1 then
            sets[1] = { number = 1 }
            Put(lines[1], 0, sets[1])
            first, across = 2, lines[1].depth / 2 + seatDepth + walk
        end
        for i = first, count, 2 do
            local half, set = lines[i].depth / 2 + seatDepth, { number = i }
            if across + half <= frame.width / 2 + 30 then
                local start = #layout.solids
                if Put(lines[i], across + half, set) and not Put(lines[i], -across - half, set) then
                    -- Both or none.
                    while #layout.solids > start do RemoveLast(layout) end
                    leads[#leads] = nil
                    set = { number = i }
                end
                sets[#sets + 1] = set
            end
            across = across + 2 * half + walk
        end
    end
    if #leads == 0 then
        for i = #layout.solids, before + 1, -1 do RemoveLast(layout) end
        return false
    end

    -- Seats: the same kind for each pair of lines.
    local share, seats = min(1, CountChairs(ctx, layout) / max(1, amount)), 0
    -- Tables that stand alone get their chairs last, the same number at all of them.
    table.sort(sets, IsJoined)
    local alone, each = 0, nil
    for _, set in ipairs(sets) do alone = alone + (set.isApart and #set or 0) end
    for _, set in ipairs(sets) do
        if #set > 0 and set.isApart then
            each = each or max(2, floor(min(MOST_AROUND, CountChairs(ctx, layout) / alone) / 2) * 2)
            for _, desk in ipairs(set) do seats = seats + SeatAround(ctx, layout, desk, each) end
        elseif #set > 0 then
            local start = #layout.solids
            if ctx.uses.bench and ctx.random() < (step.benches or 0.3) and SeatOnBenches(ctx, layout, set) then
                seats = seats + (#layout.solids - start) * 2
            else
                seats = seats + SeatOnChairs(ctx, layout, set, share)
            end
        end
    end
    for _, lead in ipairs(leads) do
        local line, desks = lead.line, {}
        for _, piece in ipairs(layout.solids) do
            if piece.role == "table" and piece.group == lead.group then desks[#desks + 1] = piece end
        end
        if not line.aisle and not line.isApart then SeatAtEnds(ctx, layout, desks) end
        local area = { x = frame.x + frame.az * lead.across, z = frame.z - frame.ax * lead.across, ax = frame.az, az = -frame.ax,
            hw = line.length / 2, hd = line.depth / 2, group = lead.group }
        KeepAround(layout, area, 85)
        if not line.isApart then
            lead.rugWidth, lead.rugDepth, lead.rugX, lead.rugZ, lead.isRugRow = line.length + 170, line.depth + 170, area.x, area.z, true
        end
        lead.line = nil
    end
    -- A runner in the way through the middle.
    local aisle = isCross and lines[1].aisle or not isCross and count % 2 == 0 and not step.aisle
    if aisle then
        local lead = leads[1]
        lead.runX, lead.runZ, lead.runAx, lead.runAz, lead.runLength = frame.x, frame.z, hall.ax, hall.az, length * 0.9
    end
    layout.solids[before + 1].worth = (layout.solids[before + 1].worth or 0) + min(seats, 60) * 0.45
        + 8 * min(1, longest / 1000) + 2 * min(5, step.shapes[shape] or 0) + min(#leads, 5)
    return true
end

-- step: uses; shapes; head; benches; front, free floor at the head of the hall, for a throne or a
-- stage; aisle, the way through the middle; lines, how many.
function GROUPS.hall(ctx, layout, step)
    if layout.isHallDone then return false end
    layout.isHallDone = true
    -- What was there before stays the middle.
    if HasTableInMiddle(layout) then return false end
    for _, shape in ipairs(OrderShapes(ctx, step)) do
        if Arrange(ctx, layout, step, shape) then return true end
    end
    return false
end

------------------------------------------------------------------------
-- Along the walls
------------------------------------------------------------------------

local function RateColumn(model, wanted)
    if model.height < 100 or max(model.width, model.depth) > 170 or model.canHang
        or GetLeft(wanted.ctx, wanted.layout, model) < 2 then return nil end
    return min(GetLeft(wanted.ctx, wanted.layout, model), 8) * 0.4 + min(model.height, 300) / 150
end

-- Puts a piece at the long wall on one side of the hall, along: from the hall's middle.
local function PutAtSide(ctx, layout, piece, side, along)
    local hall, room = ctx.hall, ctx.room
    local x, z = hall.x + hall.ax * along, hall.z + hall.az * along
    for i = 1, room.count do
        local wall = room.walls[i]
        -- Its inner side looks the other way.
        if (wall.nx * hall.az - wall.nz * hall.ax) * side < -0.95 then
            local s = (x - wall.x) * wall.dx + (z - wall.z) * wall.dz
            if s > piece.hw + 10 and s < wall.length - piece.hw - 10 then
                Planner.PutOnWall(piece, wall, i, s, Planner.WALL_GAP)
                if IsFree(ctx, layout, piece) then return true end
            end
        end
    end
    return false
end

-- Tall lights, statues or plants on both sides of a hall, across from each other and evenly
-- spaced, lights in turn with the others.
function GROUPS.colonnade(ctx, layout, step)
    local hall, before = ctx.hall, #layout.solids
    layout.groups = layout.groups + 1
    local group = layout.groups
    local spacing = (280 + 160 * ctx.random()) * (ctx.most and 1.6 or 1)
    local amount = floor((hall.length - 120) / spacing)
    local models = {}
    need.ctx, need.layout = ctx, layout
    for i = 1, amount do
        -- From the middle to both ends.
        local along = (floor(i / 2) * (i % 2 == 0 and 1 or -1) + (amount % 2 == 0 and -0.5 or 0)) * spacing
        local kind = floor(abs(along) / spacing + 0.5) % 2 + 1
        local model = models[kind]
        if not model or GetLeft(ctx, layout, model) < 2 then
            if kind == 1 then
                model = Pick(ctx, layout, ctx.stock.floorlight, RateColumn, need, true)
            else
                model = Planner.PickUse(ctx, layout, ctx.style.floorUses, RateColumn, need, true)
            end
            models[kind] = model
        end
        if model then
            local right, left = NewPiece(model, model.role), NewPiece(model, model.role)
            right.group, left.group, right.isInHall, left.isInHall = group, group, true, true
            if PutAtSide(ctx, layout, right, 1, along) and PutAtSide(ctx, layout, left, -1, along) then
                Add(layout, right)
                Add(layout, left)
            end
        end
    end
    local count = #layout.solids - before
    if count == 0 then return false end
    layout.solids[before + 1].worth = count * 1.2
    return true
end

-- Smaller tables on both sides of the long one that's there, across from each other.
function GROUPS.sides(ctx, layout, step)
    local hall, before = ctx.hall, #layout.solids
    local first, last, depth
    for _, piece in ipairs(layout.solids) do
        if piece.role == "table" and not piece.wall then
            local x, z = piece.x - hall.x, piece.z - hall.z
            local along, across = x * hall.ax + z * hall.az, x * hall.az - z * hall.ax
            -- Only next to one line that runs along the hall.
            if abs(across) > 60 then
                if abs(along) < hall.length / 2 - 2 * AT_WALLS then return false end
            elseif abs(piece.ax * hall.az - piece.az * hall.ax) > 0.9 then
                first, last = min(first or along, along - piece.hw), max(last or along, along + piece.hw)
                depth = max(depth or 0, piece.hd)
            end
        end
    end
    if not first then return false end
    for model in pairs(taken) do taken[model] = nil end
    local typical = PickSeat(ctx, layout, RateHallChair, 1, 8)
    local chairs = CountChairs(ctx, layout)
    if not typical or chairs < 8 then return false end
    local seatDepth = typical.depth + 6
    local line = { ctx = ctx, layout = layout, uses = step.tables, copies = 2, gap = 2 * seatDepth + 170, isMixed = true, isApart = true,
        most = min(3, floor(chairs / 8)) }
    if not FillLine(ctx, layout, line, max(last - first, 300)) then return false end
    local free = hall.width / 2 - AT_WALLS - depth - 2 * seatDepth - line.depth - seatDepth
    if free < WALK then return false end
    local across = depth + seatDepth + min(WIDE_WALK, free) + seatDepth + line.depth / 2
    local middle = (first + last) / 2
    local frame = { x = hall.x + hall.ax * middle, z = hall.z + hall.az * middle, ax = hall.ax, az = hall.az }
    if PutLine(ctx, layout, frame, line, across) and PutLine(ctx, layout, frame, line, -across) then
        local desks, seats = {}, 0
        for i = before + 1, #layout.solids do desks[#desks + 1] = layout.solids[i] end
        local each = max(2, floor(min(4, CountChairs(ctx, layout) / #desks) / 2) * 2)
        for _, desk in ipairs(desks) do
            local count = SeatAround(ctx, layout, desk, each)
            if count == 0 then seats = -huge end
            seats = seats + count
            KeepAround(layout, desk, 85)
        end
        if seats > 0 then
            layout.solids[before + 1].worth = (layout.solids[before + 1].worth or 0) + 6
            return true
        end
    end
    while #layout.solids > before do RemoveLast(layout) end
    return false
end

------------------------------------------------------------------------
-- More tables with each click on "Add"
------------------------------------------------------------------------

local rows = {}                   -- reused: tables in the middle that stand the same way
-- Reused: the middle of the rows, and the direction of the line between the two sides of the room.
local middle = { x = 0, z = 0, ax = 0, az = 1 }

-- Fills rows and middle. Only the tables a hall has in its middle count, not a tea table by a sofa.
-- Returns whether there are rows, whether they make up one line, and the seat there's most of at them.
local function CollectRows(ctx, layout, step)
    local hall = ctx.hall
    for i = #rows, 1, -1 do rows[i] = nil end
    local alongs, acrosses = 0, 0
    middle.x, middle.z, middle.ax, middle.az = 0, 0, hall.ax, hall.az
    local function IsInMiddle(piece)
        if piece.role ~= "table" or piece.wall or piece.isHead or piece.part == "head" then return false end
        local x, z = piece.x - hall.x, piece.z - hall.z
        if abs(x * hall.ax + z * hall.az) >= hall.length / 2 or abs(x * hall.az - z * hall.ax) >= hall.width / 2 then return false end
        for _, use in ipairs(step.uses) do
            if piece.model.kind == use then return true end
        end
        return false
    end
    for _, piece in ipairs(layout.solids) do
        if IsInMiddle(piece) then
            local turn = abs(piece.ax * hall.ax + piece.az * hall.az)
            if turn > 0.98 then acrosses = acrosses + 1 elseif turn < 0.2 then alongs = alongs + 1 end
        end
    end
    if alongs + acrosses == 0 then return false end
    for _, piece in ipairs(layout.solids) do
        local turn = abs(piece.ax * hall.ax + piece.az * hall.az)
        if IsInMiddle(piece) and (alongs >= acrosses and turn < 0.2 or alongs < acrosses and turn > 0.98) then rows[#rows + 1] = piece end
    end
    -- In a throne room the tables stand along the way to the throne, wherever that goes.
    if step.front then middle.ax, middle.az = rows[1].az, -rows[1].ax end
    -- Halfway between the outer ones, along the tables and across.
    local ax, az, width = rows[1].ax, rows[1].az, 0
    for turn = 1, 2 do
        local low, high = huge, -huge
        for _, desk in ipairs(rows) do
            local at = desk.x * ax + desk.z * az
            local half = turn == 1 and 0 or desk.hw
            low, high = min(low, at - half), max(high, at + half)
        end
        if turn == 1 then width = high - low end
        middle.x, middle.z = middle.x + ax * (low + high) / 2, middle.z + az * (low + high) / 2
        ax, az = az, -ax
    end
    local isOneLine, seats, like = width < 60, {}, nil
    for _, desk in ipairs(rows) do
        for _, seat in ipairs(layout.solids) do
            if seat.role == "chair" and seat.group == desk.group then
                local id = seat.model.dataId
                seats[id] = (seats[id] or 0) + 1
                if not like or seats[id] > seats[like] then like = id end
            end
        end
    end
    return true, isOneLine, like
end

local function IsRowAt(x, z)
    for _, desk in ipairs(rows) do
        if (desk.x - x) ^ 2 + (desk.z - z) ^ 2 < 60 * 60 then return true end
    end
    return false
end

-- Is there space for this table and for the people around it?
local function FitsInMiddle(ctx, layout, desk, step)
    local hall = ctx.hall
    local x, z = desk.x - hall.x, desk.z - hall.z
    local isAcross = abs(desk.ax * hall.ax + desk.az * hall.az) > 0.7
    if abs(x * hall.ax + z * hall.az) + (isAcross and desk.hd or desk.hw) > hall.length / 2 - AT_WALLS
        or abs(x * hall.az - z * hall.ax) + (isAcross and desk.hw or desk.hd) > hall.width / 2 - AT_WALLS then return false end
    for _, piece in ipairs(step.front and layout.solids or {}) do
        -- The floor in front of the throne stays free.
        if piece.model.kind == "throne" and (piece.x - desk.x) ^ 2 + (piece.z - desk.z) ^ 2 < (step.front + desk.hw) ^ 2 then return false end
    end
    return IsFree(ctx, layout, desk)
end

local function PutRowTable(desk, like, x, z)
    desk.x, desk.z, desk.ax, desk.az = x, z, like.ax, like.az
end

-- The place across from this one: on the other side of the room, or for a place on the line between
-- the sides, at the other end of that line.
local function Mirror(x, z)
    local ax, az = middle.ax, middle.az
    local out = (x - middle.x) * az - (z - middle.z) * ax
    if abs(out) > 30 then return x - 2 * out * az, z + 2 * out * ax end
    out = (x - middle.x) * ax + (z - middle.z) * az
    return x - 2 * out * ax, z - 2 * out * az
end

-- How many tables stand side by side in the row at this place.
local function CountInRow(x, z)
    local count, ax, az = 0, rows[1].ax, rows[1].az
    for _, desk in ipairs(rows) do
        if abs((desk.x - x) * ax + (desk.z - z) * az) < 30 then count = count + 1 end
    end
    return count
end

-- The best place for one more table of this model. Returns x, z, the table it goes on from, whether
-- the two make one long table, and whether another one belongs across from it.
local function FindRowSpot(ctx, layout, step, model, isLineOnly, seatDepth)
    local best, bestX, bestZ, bestLike, isJoined, isPair = -huge
    local left, chairs, new = GetLeft(ctx, layout, model), CountChairs(ctx, layout), NewPiece(model, "table")
    local function Try(desk, x, z, bonus, joins)
        PutRowTable(new, desk, x, z)
        if not FitsInMiddle(ctx, layout, new, step) then return end
        local otherX, otherZ = Mirror(x, z)
        local isEven = IsRowAt(otherX, otherZ) or (x - otherX) ^ 2 + (z - otherZ) ^ 2 < 40 * 40
        if not isEven then
            if left < 2 or chairs < 8 then return end
            PutRowTable(new, desk, otherX, otherZ)
            if not FitsInMiddle(ctx, layout, new, step) then return end
        end
        local score = bonus + (isEven and 5 or 0) + ctx.random() - sqrt((x - middle.x) ^ 2 + (z - middle.z) ^ 2) / 300
        if score > best then best, bestX, bestZ, bestLike, isJoined, isPair = score, x, z, desk, joins, not isEven end
    end
    for _, desk in ipairs(rows) do
        local canJoin = not model.isRound and not desk.model.isRound and desk.model.surface
            and abs(model.depth - 2 * desk.hd) <= SAME_DEPTH and abs(model.surface - desk.model.surface) <= SAME_HEIGHT
        local reach = desk.hw + model.width / 2
        for side = -1, 1, 2 do
            local x, z = desk.x + desk.az * reach * side, desk.z - desk.ax * reach * side
            if canJoin then Try(desk, x, z, 4, true) end
            local gap = (2 * seatDepth + 90) * side
            Try(desk, x + desk.az * gap, z - desk.ax * gap, 0, false)
        end
        local out = desk.hd + model.depth / 2 + 2 * seatDepth + WALK
        for side = isLineOnly and 3 or -1, 1, 2 do
            local x, z = desk.x + desk.ax * out * side, desk.z + desk.az * out * side
            local there = CountInRow(x, z)
            -- A new row is as wide as the one next to it, or a single table in its middle.
            if there > 0 or left >= 2 * CountInRow(desk.x, desk.z) then
                Try(desk, x, z, there > 0 and 3 or 0, false)
            else
                local aside = (x - middle.x) * desk.az - (z - middle.z) * desk.ax
                Try(desk, x - aside * desk.az, z + aside * desk.ax, 0, false)
            end
        end
    end
    return bestX, bestZ, bestLike, isJoined, isPair
end

local tried = {}                  -- reused: models that found no place

local function RateRowTable(model, line)
    local rate = not tried[model] and RateLineTable(model, line)
    if not rate then return nil end
    if GetLeft(line.ctx, line.layout, model) < 2 then rate = rate - 4 end
    for _, desk in ipairs(rows) do
        if desk.model.dataId == model.dataId then return rate + 3 end
    end
    return rate
end

-- Goes on where the tables in the middle end: at the ends of their lines, and with more rows beside
-- them. Adds two tables across from each other, or one that makes the middle even.
function GROUPS.more(ctx, layout, step)
    -- Something has to be left for the walls.
    if ctx.most and layout.total > layout.mostOnFloor * 0.7 then return false end
    local hasRows, isOneLine, like = CollectRows(ctx, layout, step)
    if not hasRows then return false end
    for model in pairs(taken) do taken[model] = nil end
    for model in pairs(tried) do tried[model] = nil end
    need.like = like
    local typical = PickSeat(ctx, layout, RateHallChair, 1, 8)
    -- One long line only gets longer. Next to a way or a dance floor, rows can't come closer either.
    local isAlong = abs(rows[1].ax * ctx.hall.ax + rows[1].az * ctx.hall.az) < 0.2
    local isLineOnly = step.aisle or ctx.hall.mode == "long" or isOneLine and isAlong and step.shapes.one
    local line = { ctx = ctx, layout = layout, copies = 1, isApart = true }
    local before, seats = #layout.solids, 0
    for _ = 1, typical and CountChairs(ctx, layout) >= 4 and 3 or 0 do
        local model = Planner.PickFirst(ctx, layout, step.uses, RateRowTable, line)
        if not model then break end
        tried[model] = true
        local x, z, desk, isJoined, isPair = FindRowSpot(ctx, layout, step, model, isLineOnly, typical.depth + 6)
        for turn = 1, x and (isPair and 2 or 1) or 0 do
            local new, count = NewPiece(model, "table"), 0
            if turn == 2 then x, z = Mirror(x, z) end
            PutRowTable(new, desk, x, z)
            layout.groups = layout.groups + 1
            new.group, new.isInHall = layout.groups, true
            if GetLeft(ctx, layout, model) > 0 and FitsInMiddle(ctx, layout, new, step) then
                Add(layout, new)
                local most = max(1, floor(model.width / PLACE)) * 2 + (isJoined and 1 or 2)
                -- Both get the same number.
                count = SeatAround(ctx, layout, new, min(most, floor(CountChairs(ctx, layout) / (isPair and turn == 1 and 2 or 1))))
                KeepAround(layout, new, 85)
            end
            seats = seats + count
            if count < 2 then
                -- Both or none.
                while #layout.solids > before do RemoveLast(layout) end
                seats = 0
                break
            end
        end
        if #layout.solids > before then break end
    end
    need.like = nil
    if #layout.solids == before then return false end
    layout.solids[before + 1].worth = 5 + seats * 0.5
    return true
end

------------------------------------------------------------------------
-- Everything else that stands free in a hall
------------------------------------------------------------------------

-- Where groups may stand: in one to three lines along the hall. Kept for all groups of a layout.
local function ChooseSlots(ctx)
    local hall = ctx.hall
    local width, lines = hall.width - 2 * AT_WALLS, 1
    if hall.mode ~= "long" then
        if width >= 520 and (hall.mode == "rows" or ctx.random() < 0.8) then lines = 2 end
        if width >= 1050 and ctx.random() < 0.6 then lines = 3 end
    end
    local length = hall.length - 2 * AT_WALLS
    return { lines = lines, spacing = lines > 1 and min(620, width / lines + 60) or 0,
        amount = max(1, floor(length / (SLOT + 140 * ctx.random()) + 0.3)), length = length, isAlong = ctx.random() < 0.5 }
end

local function IsTakenAt(layout, x, z)
    for _, piece in ipairs(layout.solids) do
        if not piece.wall and (piece.x - x) ^ 2 + (piece.z - z) ^ 2 < 130 * 130 then return true end
    end
    return false
end

-- The same as PutInMiddle, for halls: on one of the lines, best across from another group.
function Planner.PutOnLine(ctx, layout, piece, margin)
    local hall = ctx.hall
    layout.slots = layout.slots or ChooseSlots(ctx)
    local slots = layout.slots
    local best, bestX, bestZ, bestAx, bestAz = -huge
    for line = 1, slots.lines do
        local across = (line - (slots.lines + 1) / 2) * slots.spacing
        for i = 1, slots.amount do
            local along = (i - (slots.amount + 1) / 2) * slots.length / slots.amount
            local x, z = hall.x + hall.ax * along + hall.az * across, hall.z + hall.az * along - hall.ax * across
            for turn = 1, 2 do
                local ax, az = hall.ax, hall.az
                if (turn == 1) ~= slots.isAlong then
                    -- Both sides look at the way between them.
                    local side = across > 0 and -1 or 1
                    ax, az = hall.az * side, -hall.ax * side
                end
                local score = (turn == 1 and 1.5 or 0) - abs(along) / hall.length + ctx.random() * 0.6
                if score + 2 > best then
                    piece.x, piece.z, piece.ax, piece.az = x, z, ax, az
                    if IsFree(ctx, layout, piece) and IsRectInside(ctx.room, x, z, ax, az, piece.hd + margin, piece.hw + margin)
                        and not Hits(layout.solids, x, z, ax, az, piece.hd + margin, piece.hw + margin, 0, 150, nil, 5) then
                        if across ~= 0 and IsTakenAt(layout, x - 2 * hall.az * across, z + 2 * hall.ax * across) then score = score + 2 end
                        if score > best then best, bestX, bestZ, bestAx, bestAz = score, x, z, ax, az end
                    end
                end
            end
        end
    end
    if not bestX then return false end
    piece.x, piece.z, piece.ax, piece.az, piece.px, piece.pz = bestX, bestZ, bestAx, bestAz, 0, 0
    return true
end
