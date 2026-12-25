-- Auto Decorator: room geometry. Pure math in world centimeters, no game calls.
--
-- Turning a piece by yaw points its own Z side at (sin yaw, cos yaw) and its own X side
-- at (cos yaw, -sin yaw), like the game's housing editor does. The game applies roll (around
-- the piece's own Z) first, then pitch (X), then yaw (Y).
--
-- Lists of points and boxes are flat arrays (x, y, z, x, y, z, ...), one table per list.

local AD = AutoDecorator
local Layout = {}
AD.Layout = Layout

local QUARTER = math.pi / 2
local FULL = math.pi * 2

local MIN_WALL = 50               -- shorter walls are a marking mistake
local MIN_AREA = 10000            -- 1 m2
local MIN_CORNER_TURN = 0.35      -- sine of about 20 degrees; anything flatter is no corner
local STRAIGHT_CM = 10            -- a mark this close to the line between its neighbors is on a straight wall
local SHORTEST_WALL = 10          -- after moving the walls out by the wall distance

local abs, sqrt, floor, min, max = math.abs, math.sqrt, math.floor, math.min, math.max

local function Round(value)
    return floor(value + 0.5)
end

local function Cross(ax, az, bx, bz)
    return ax * bz - az * bx
end

------------------------------------------------------------------------
-- Checking the marks
------------------------------------------------------------------------

-- Positive or negative depending on the direction the corners were marked in.
local function GetSignedArea(corners)
    local sum = 0
    local size = #corners
    for i = 1, size, 3 do
        local j = i + 3 <= size and i + 3 or 1
        sum = sum + Cross(corners[i], corners[i + 2], corners[j], corners[j + 2])
    end
    return sum / 2
end

local function DoWallsCross(ax, az, bx, bz, cx, cz, dx, dz)
    local side1 = Cross(bx - ax, bz - az, cx - ax, cz - az)
    local side2 = Cross(bx - ax, bz - az, dx - ax, dz - az)
    local side3 = Cross(dx - cx, dz - cz, ax - cx, az - cz)
    local side4 = Cross(dx - cx, dz - cz, bx - cx, bz - cz)
    return side1 * side2 < 0 and side3 * side4 < 0
end

-- Returns nil when the marks make a usable room, else what is wrong.
function Layout.CheckRoom(corners, wallDistance)
    local size = #corners
    if size < 9 then return "few" end
    for i = 1, size, 3 do
        local j = i + 3 <= size and i + 3 or 1
        local dx, dz = corners[j] - corners[i], corners[j + 2] - corners[i + 2]
        if dx * dx + dz * dz < MIN_WALL * MIN_WALL then return "close" end
        for k = i + 6, size, 3 do
            local l = k + 3 <= size and k + 3 or 1
            if l ~= i and DoWallsCross(corners[i], corners[i + 2], corners[j], corners[j + 2],
                corners[k], corners[k + 2], corners[l], corners[l + 2]) then
                return "crossed"
            end
        end
    end
    if abs(GetSignedArea(corners)) < MIN_AREA then return "small" end
    -- A narrow part that sticks into the room vanishes when its walls are moved too far.
    for _, wall in ipairs(Layout.GetRoom(corners, wallDistance).walls) do
        if wall.length < SHORTEST_WALL then return "distance" end
    end
end

-- Marks somewhere along a straight wall are no corners. Returns the others.
local function DropStraightMarks(marks)
    local corners = {}
    for i = 1, #marks do corners[i] = marks[i] end
    local i = 1
    while i <= #corners and #corners > 9 do
        local before, after = i > 1 and i - 3 or #corners - 2, i + 3 <= #corners and i + 3 or 1
        local dx, dz = corners[after] - corners[before], corners[after + 2] - corners[before + 2]
        local markX, markZ = corners[i] - corners[before], corners[i + 2] - corners[before + 2]
        local length = sqrt(dx * dx + dz * dz)
        local along = markX * dx + markZ * dz
        if along > 0 and along < length * length and abs(Cross(dx, dz, markX, markZ)) < STRAIGHT_CM * length then
            for _ = 1, 3 do table.remove(corners, i) end
        else
            i = i + 3
        end
    end
    return corners
end

------------------------------------------------------------------------
-- The room
------------------------------------------------------------------------

-- Builds the room from the marks. You can't stand inside a wall, so the real walls lie
-- wallDistance further out than the marks.
--   walls[i]:   x, z start; dx, dz direction; length; nx, nz into the room
--   corners[i]: x, y, z; bx, bz into the room; isInner is false where a corner sticks out
-- px, pz tell how a point there moves when the wall distance grows by 1 cm.
function Layout.GetRoom(marks, wallDistance)
    local corners = DropStraightMarks(marks)
    local count = #corners / 3
    local inside = GetSignedArea(corners) > 0 and 1 or -1
    local room = { walls = {}, corners = {}, count = count, marks = marks, wallDistance = wallDistance }
    for i = 1, count do
        local a, b = i * 3 - 2, (i % count) * 3 + 1
        local dx, dz = corners[b] - corners[a], corners[b + 2] - corners[a + 2]
        local length = sqrt(dx * dx + dz * dz)
        dx, dz = dx / length, dz / length
        local nx, nz = -dz * inside, dx * inside
        room.walls[i] = { dx = dx, dz = dz, nx = nx, nz = nz, px = -nx, pz = -nz }
    end
    for i = 1, count do
        local before, after = room.walls[i > 1 and i - 1 or count], room.walls[i]
        local sumX, sumZ = before.nx + after.nx, before.nz + after.nz
        local factor = 1 / max(0.05, 1 + before.nx * after.nx + before.nz * after.nz)
        local corner = { px = -sumX * factor, pz = -sumZ * factor }
        corner.x, corner.y = corners[i * 3 - 2] + corner.px * wallDistance, corners[i * 3 - 1]
        corner.z = corners[i * 3] + corner.pz * wallDistance
        corner.isInner = Cross(before.dx, before.dz, after.dx, after.dz) * inside > MIN_CORNER_TURN
        local length = max(0.01, sqrt(sumX * sumX + sumZ * sumZ))
        corner.bx, corner.bz = sumX / length, sumZ / length
        corner.after = after
        after.x, after.z = corner.x, corner.z
        room.corners[i] = corner
    end
    local area, centerX, centerZ = 0, 0, 0
    room.longest = room.walls[1]
    for i = 1, count do
        local wall, next = room.walls[i], room.corners[i % count + 1]
        wall.length = (next.x - wall.x) * wall.dx + (next.z - wall.z) * wall.dz
        if wall.length > room.longest.length then room.longest = wall end
        local part = Cross(wall.x, wall.z, next.x, next.z)
        area = area + part
        centerX = centerX + (wall.x + next.x) * part
        centerZ = centerZ + (wall.z + next.z) * part
    end
    room.area = abs(area) / 2
    room.x, room.z = centerX / (3 * area), centerZ / (3 * area)
    return room
end

function Layout.IsInside(room, x, z)
    local isInside, corners = false, room.corners
    local a = corners[room.count]
    for i = 1, room.count do
        local b = corners[i]
        if (a.z > z) ~= (b.z > z) and x < (b.x - a.x) * (z - a.z) / (b.z - a.z) + a.x then
            isInside = not isInside
        end
        a = b
    end
    return isInside
end

-- Distance to the nearest wall.
function Layout.GetWallGap(room, x, z)
    local best, walls = math.huge, room.walls
    for i = 1, room.count do
        local wall = walls[i]
        local gapX, gapZ = x - wall.x, z - wall.z
        local along = gapX * wall.dx + gapZ * wall.dz
        if along < 0 then along = 0 elseif along > wall.length then along = wall.length end
        gapX, gapZ = gapX - wall.dx * along, gapZ - wall.dz * along
        local gap = gapX * gapX + gapZ * gapZ
        if gap < best then best = gap end
    end
    return sqrt(best)
end

-- The floor height comes from the marks; the nearest ones count most.
function Layout.GetFloor(room, x, z)
    local marks = room.marks
    local sum, weights = 0, 0
    for i = 1, #marks, 3 do
        local dx, dz = marks[i] - x, marks[i + 2] - z
        local weight = 1 / (dx * dx + dz * dz + 1)
        sum = sum + marks[i + 1] * weight
        weights = weights + weight
    end
    return sum / weights
end

------------------------------------------------------------------------
-- Rectangles on the floor: x, z center; ax, az the way it faces; half depth, half width
------------------------------------------------------------------------

-- How deep two rectangles overlap, 0 when they don't.
function Layout.GetOverlap(x1, z1, ax1, az1, depth1, width1, x2, z2, ax2, az2, depth2, width2)
    local dx, dz = x2 - x1, z2 - z1
    local reach = depth1 + width1 + depth2 + width2
    if dx > reach or dx < -reach or dz > reach or dz < -reach then return 0 end
    local c, s = abs(ax1 * ax2 + az1 * az2), abs(ax1 * az2 - az1 * ax2)
    local best = depth1 + depth2 * c + width2 * s - abs(dx * ax1 + dz * az1)
    if best <= 0 then return 0 end
    local other = width1 + depth2 * s + width2 * c - abs(dx * az1 - dz * ax1)
    if other <= 0 then return 0 end
    if other < best then best = other end
    other = depth2 + depth1 * c + width1 * s - abs(dx * ax2 + dz * az2)
    if other <= 0 then return 0 end
    if other < best then best = other end
    other = width2 + depth1 * s + width1 * c - abs(dx * az2 - dz * ax2)
    if other <= 0 then return 0 end
    return other < best and other or best
end

-- Distance from a point to a rectangle, 0 inside it.
function Layout.GetDistance(pointX, pointZ, x, z, ax, az, depth, width)
    local dx, dz = pointX - x, pointZ - z
    local out, side = abs(dx * ax + dz * az) - depth, abs(dx * az - dz * ax) - width
    if out <= 0 then return side > 0 and side or 0 end
    if side <= 0 then return out end
    return sqrt(out * out + side * side)
end

------------------------------------------------------------------------
-- Placing one piece
------------------------------------------------------------------------

-- Quarter turns a model needs, from its shape and your corrections. Then its width (side to
-- side) and depth (front to back) when it stands the right way.
-- shape: "wide" for pieces wider than deep, "deep" for beds, nil when it can't be told.
function Layout.GetStance(size, shape, turns)
    local sizeX, sizeZ = size[4] - size[1], size[6] - size[3]
    if shape == "wide" and sizeX < 0.8 * sizeZ or shape == "deep" and sizeX > 1.15 * sizeZ then
        turns = turns + 1
    end
    turns = turns % 4
    if turns % 2 == 1 then return turns, sizeZ, sizeX end
    return turns, sizeX, sizeZ
end

-- Where the own X side and the own Z side of a piece point with these angles.
local function GetSides(pitch, yaw, roll)
    local sinP, cosP, sinY, cosY = math.sin(pitch), math.cos(pitch), math.sin(yaw), math.cos(yaw)
    local sinR, cosR = math.sin(roll), math.cos(roll)
    return cosY * cosR + sinY * sinP * sinR, cosP * sinR, cosY * sinP * sinR - sinY * cosR,
        sinY * cosP, -sinP, cosY * cosP
end
Layout.GetSides = GetSides

-- The same turn can be told with different angles, so the sides are compared.
function Layout.IsSameTurn(pitch1, yaw1, roll1, pitch2, yaw2, roll2, cosine)
    local ax, ay, az, bx, by, bz = GetSides(pitch1, yaw1, roll1)
    local cx, cy, cz, dx, dy, dz = GetSides(pitch2, yaw2, roll2)
    return ax * cx + ay * cy + az * cz > cosine and bx * dx + by * dy + bz * dz > cosine
end

-- The other way round: pitch, yaw and roll from the own X side and the own Z side of a piece.
local function GetAngles(ax, ay, az, bx, by, bz)
    if abs(by) > 0.99999 then
        -- Straight up or down: yaw and roll turn it around the same line, so one is enough.
        return by > 0 and -QUARTER or QUARTER, math.atan2(-az, ax), 0
    end
    -- The own Y side is what's square to both.
    local upwards = bz * ax - bx * az
    return -math.asin(by), math.atan2(bx, bz), math.atan2(ay, upwards)
end

-- The angles of a book that stands on its short edge, with its spine toward facing. lean moves
-- its top to its right, or to its left when negative. A closed book lies flat unturned, with
-- its spine at the left.
local function GetStandingAngles(facing, turns, lean)
    local sinF, cosF, sinT, cosT = math.sin(facing), math.cos(facing), math.sin(turns * QUARTER), math.cos(turns * QUARTER)
    local sinL, cosL = math.sin(lean), math.cos(lean)
    -- Its long side, and its own X and Z sides made from that and from the facing.
    local upX, upY, upZ = cosF * sinL, cosL, -sinF * sinL
    local ax, ay, az = -cosT * sinF - sinT * upX, -sinT * upY, -cosT * cosF - sinT * upZ
    local bx, by, bz = -sinT * sinF + cosT * upX, cosT * upY, -sinT * cosF + cosT * upZ
    return GetAngles(ax, ay, az, bx, by, bz)
end

-- The angles of a piece whose back edge is lifted by tilt, like a pillow that leans against the
-- headboard of a bed.
local function GetTiltedAngles(facing, turns, tilt)
    local sinF, cosF, sinT, cosT = math.sin(facing), math.cos(facing), math.sin(turns * QUARTER), math.cos(turns * QUARTER)
    -- Its front points down as much as its back points up.
    local frontX, frontY, frontZ = sinF * math.cos(tilt), -math.sin(tilt), cosF * math.cos(tilt)
    return GetAngles(cosF * cosT - frontX * sinT, -frontY * sinT, -sinF * cosT - frontZ * sinT,
        frontX * cosT + cosF * sinT, frontY * cosT, frontZ * cosT - sinF * sinT)
end

-- Smallest and largest reach of a turned piece in a direction, from its position. The sides
-- are those from GetSides.
local function GetReach(size, dirX, dirY, dirZ, ax, ay, az, bx, by, bz)
    local alongX = ax * dirX + ay * dirY + az * dirZ
    local alongY = (by * az - bz * ay) * dirX + (bz * ax - bx * az) * dirY + (bx * ay - by * ax) * dirZ
    local alongZ = bx * dirX + by * dirY + bz * dirZ
    local low, high = 0, 0
    for i, along in ipairs({ alongX, alongY, alongZ }) do
        local one, other = size[i] * along, size[i + 3] * along
        low, high = low + min(one, other), high + max(one, other)
    end
    return low, high
end

-- spot: x, y, z     where the middle of the piece goes, or of its back when isBack is set;
--                   y is its bottom, its middle when isMiddle, or its top when isTop is set
--       yaw         the way its front faces
--       px, pz, wallDistance    how it follows the wall when the distance is changed later
--       height      set on wall pieces: the painting height it was planned with
--       isStanding, lean    for books on a shelf, see GetStandingAngles
--       tilt        for pillows, see GetTiltedAngles
-- Returns the world x, y, z, pitch, yaw and roll for the game.
function Layout.Place(spot, size, turns, wallDistance, paintingHeight)
    local faceX, faceZ = math.sin(spot.yaw), math.cos(spot.yaw)
    local pitch, yaw, roll = 0, spot.yaw + turns * QUARTER, 0
    if spot.isStanding then
        pitch, yaw, roll = GetStandingAngles(spot.yaw, turns, spot.lean or 0)
    elseif spot.tilt then
        pitch, yaw, roll = GetTiltedAngles(spot.yaw, turns, spot.tilt)
    end
    yaw = yaw % FULL
    local ax, ay, az, bx, by, bz = GetSides(pitch, yaw, roll)
    local back, front = GetReach(size, faceX, 0, faceZ, ax, ay, az, bx, by, bz)
    local left, right = GetReach(size, faceZ, 0, -faceX, ax, ay, az, bx, by, bz)
    local bottom, top = GetReach(size, 0, 1, 0, ax, ay, az, bx, by, bz)
    local out = spot.isBack and -back or -(back + front) / 2
    local side = -(left + right) / 2
    local push = wallDistance - spot.wallDistance
    local x = spot.x + spot.px * push + faceX * out + faceZ * side
    local z = spot.z + spot.pz * push + faceZ * out - faceX * side
    local y = spot.y + (spot.height and paintingHeight - spot.height or 0)
    if spot.isMiddle then
        y = y - (bottom + top) / 2
    elseif spot.isTop then
        y = y - top
    else
        y = y - bottom
    end
    return Round(x), Round(y), Round(z), pitch, yaw, roll
end
