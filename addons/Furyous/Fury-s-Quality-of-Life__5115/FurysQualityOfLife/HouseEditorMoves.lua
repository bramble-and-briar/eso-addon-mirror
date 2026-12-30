-- House editor: the group, and where shifting, leveling, facing and lining up put its items. See HouseEditor.lua.

local HE = FurysQualityOfLife.HE
local I = HE.inner

-- The group
function HE.InGroup(id)
    for i, other in ipairs(HE.group) do
        if AreId64sEqual(other, id) then return i end
    end
    return nil
end

function HE.Add(id)
    if not HE.Placed(id) or HE.InGroup(id) then return false end
    HE.group[#HE.group + 1] = id
    return true
end

function HE.Remove(id)
    local i = id and HE.InGroup(id)
    if i then table.remove(HE.group, i) end
    return i ~= nil
end

-- Items picked up since they were added drop out of the group.
function HE.Clean()
    for i = #HE.group, 1, -1 do
        if not HE.Placed(HE.group[i]) then table.remove(HE.group, i) end
    end
end

function HE.AddMatching(test)
    local added = 0
    for _, id in ipairs(HE.AllPlaced()) do
        if test(id) and HE.Add(id) then added = added + 1 end
    end
    return added
end

function HE.AddNear(cm)
    local px, py, pz = GetPlayerWorldPositionInHouse()
    return HE.AddMatching(function(id)
        local x, y, z = HousingEditorGetFurnitureWorldPosition(id)
        local dx, dy, dz = x - px, y - py, z - pz
        return dx * dx + dy * dy + dz * dz <= cm * cm
    end)
end

function HE.AddKind(target)
    local _, _, dataId = GetPlacedHousingFurnitureInfo(target)
    return HE.AddMatching(function(id)
        local _, _, other = GetPlacedHousingFurnitureInfo(id)
        return other == dataId
    end)
end

function HE.AddCategory(target)
    local _, _, dataId = GetPlacedHousingFurnitureInfo(target)
    local category, sub = GetFurnitureDataCategoryInfo(dataId)
    if not category then return 0 end
    return HE.AddMatching(function(id)
        local _, _, other = GetPlacedHousingFurnitureInfo(id)
        local c, s = GetFurnitureDataCategoryInfo(other)
        return c == category and s == sub
    end)
end

function HE.AddNamed(text)
    text = zo_strlower(zo_strtrim(text or ""))
    if text == "" then return 0 end
    return HE.AddMatching(function(id)
        return zo_plainstrfind(zo_strlower(HE.Name(id)), text)
    end)
end

-- The middle of the group (x, z), and the lowest bottom of its items (y).
function HE.Center(list)
    local sx, sz, low, n = 0, 0, nil, 0
    for _, id in ipairs(list) do
        local x, _, z = HousingEditorGetFurnitureWorldPosition(id)
        local _, bottom = HousingEditorGetFurnitureWorldBounds(id)
        sx, sz, n = sx + x, sz + z, n + 1
        if not low or bottom < low then low = bottom end
    end
    if n == 0 then return nil end
    return sx / n, low, sz / n
end

-- Moving relative to your view
function HE.Heading()
    return GetPlayerCameraHeading()
end

-- right, forward and up steps (cm) -> world dx, dy, dz
function HE.ViewStep(right, forward, up)
    local h = HE.Heading()
    local s, c = math.sin(h), math.cos(h)
    return right * c - forward * s, up, -right * s - forward * c
end

-- An item's angles after a turn by a around the up axis. A level item just gets yaw + a; for a
-- tilted one the game works it out (which way its "plus" turns is measured once).
local upSign
function HE.TurnUp(p, yw, r, a)
    if a == 0 then return p, yw, r end
    if math.abs(p) < 1e-4 and math.abs(r) < 1e-4 then return p, yw + a, r end
    if not upSign then
        local _, test = HousingEditorCalculateRotationAboutAxis(AXIS_TYPE_Y, 0.1, 0, 0, 0)
        upSign = (test > 0 and test < 1) and 1 or -1
    end
    return HousingEditorCalculateRotationAboutAxis(AXIS_TYPE_Y, a * upSign, p, yw, r)
end

-- Moves every item by dx, dy, dz and turns them all by a (radians) around their middle.
function HE.ShiftMoves(list, dx, dy, dz, a)
    a = a or 0
    local cx, _, cz = HE.Center(list)
    local moves = {}
    if not cx then return moves end
    local s, c = math.sin(a), math.cos(a)
    for _, id in ipairs(list) do
        local spot = HE.Spot(id)
        local ox, oz = spot.x - cx, spot.z - cz
        local p, yw, r = HE.TurnUp(spot.p, spot.yw, spot.r, a)
        moves[#moves + 1] = { id = id, x = cx + ox * c + oz * s + dx, y = spot.y + dy,
            z = cz - ox * s + oz * c + dz, p = p, yw = yw, r = r }
    end
    return moves
end

-- Every item's bottom at the height of the lowest one.
function HE.LevelMoves(list)
    local _, low = HE.Center(list)
    local moves = {}
    for _, id in ipairs(list) do
        local spot = HE.Spot(id)
        local _, bottom = HousingEditorGetFurnitureWorldBounds(id)
        spot.y = spot.y - (bottom - low)
        moves[#moves + 1] = spot
    end
    return moves
end

-- Every item turned like the first one.
function HE.FaceMoves(list)
    local moves = {}
    local first = list[1] and HE.Spot(list[1])
    if not first then return moves end
    for _, id in ipairs(list) do
        local spot = HE.Spot(id)
        spot.p, spot.yw, spot.r = first.p, first.yw, first.r
        moves[#moves + 1] = spot
    end
    return moves
end

-- Every item onto the straight line between the first and the last one picked. even = true also
-- gives them the same distance from each other, in the order picked.
function HE.LineMoves(list, even)
    local moves = {}
    local n = #list
    if n < 3 then return moves end
    local a, b = HE.Spot(list[1]), HE.Spot(list[n])
    local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
    local len2 = dx * dx + dz * dz
    if len2 < 1 then return moves end
    for i = 2, n - 1 do
        local spot = HE.Spot(list[i])
        local t
        if even then
            t = (i - 1) / (n - 1)
            spot.y = a.y + dy * t
        else
            t = ((spot.x - a.x) * dx + (spot.z - a.z) * dz) / len2
        end
        spot.x, spot.z = a.x + dx * t, a.z + dz * t
        moves[#moves + 1] = spot
    end
    return moves
end

-- The group mirrored left to right, as you see it.
function HE.FlipMoves(list)
    local moves = {}
    local cx, _, cz = HE.Center(list)
    if not cx then return moves end
    local h = HE.Heading()
    local nx, nz = math.cos(h), -math.sin(h)
    for _, id in ipairs(list) do
        local spot = HE.Spot(id)
        local side = (spot.x - cx) * nx + (spot.z - cz) * nz
        spot.x, spot.z = spot.x - 2 * side * nx, spot.z - 2 * side * nz
        spot.yw, spot.r = 2 * h - spot.yw, -spot.r
        moves[#moves + 1] = spot
    end
    return moves
end

-- How far the list's farthest item stands from (cx, cz).
local function Reach(list, cx, cz)
    local reach = 0
    for _, id in ipairs(list) do
        local x, _, z = HousingEditorGetFurnitureWorldPosition(id)
        reach = math.max(reach, zo_sqrt((x - cx) ^ 2 + (z - cz) ^ 2))
    end
    return reach
end

-- The whole group, as it stands, to just in front of you at the height of your feet.
function HE.BringMoves(list)
    local cx, low, cz = HE.Center(list)
    if not cx then return {} end
    local px, py, pz = GetPlayerWorldPositionInHouse()
    local fx, _, fz = HE.ViewStep(0, Reach(list, cx, cz) + 200, 0)
    return HE.ShiftMoves(list, px + fx - cx, py - low, pz + fz - cz, 0)
end

-- The group's middle onto the item you look at (the item itself stays).
function HE.CenterOnMoves(list, target)
    local others = {}
    for _, id in ipairs(list) do
        if not AreId64sEqual(id, target) then others[#others + 1] = id end
    end
    local cx, _, cz = HE.Center(others)
    if not cx then return {} end
    local x, _, z = HousingEditorGetFurnitureWorldPosition(target)
    return HE.ShiftMoves(others, x - cx, 0, z - cz, 0)
end

I.Reach = Reach
