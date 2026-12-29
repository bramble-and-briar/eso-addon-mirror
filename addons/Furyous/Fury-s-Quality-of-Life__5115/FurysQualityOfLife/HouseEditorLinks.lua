-- Fury's Quality of Life - House editor, linked furnishings: what is linked to an item moves along with it
-- and keeps its place in the group. Also Snap, which takes the linked items along, and Helpers, which leaves them where they are.

local QOL = FurysQualityOfLife
local HE = QOL.HE

-- How many items this one hangs on (linked furnishings: the game moves them along with their parent).
local MOST_LINKS = 20
local function Links(m)
    local count = 0
    local id = not m.kind and HE.Placed(m.id) and GetPlacedFurnitureParent(m.id) or nil
    while count < MOST_LINKS and HE.Placed(id) do
        count = count + 1
        id = GetPlacedFurnitureParent(id)
    end
    return count
end

-- The same moves with every parent before what is linked to it, so a child put in its spot stays there.
function HE.ParentsFirst(moves)
    local sorted, links, place = {}, {}, {}
    for i, m in ipairs(moves) do sorted[i], links[m], place[m] = m, Links(m), i end
    table.sort(sorted, function(a, b)
        if links[a] ~= links[b] then return links[a] < links[b] end
        return place[a] < place[b]
    end)
    return sorted, #moves > 0 and links[sorted[#moves]] > 0
end

-- Calls each(child) for everything linked under this item, however deep. seen = keys left out.
local function EachLinked(id, seen, each)
    for _, child in ipairs({ GetPlacedFurnitureChildren(id) }) do
        local key = HE.Key(child)
        if not seen[key] and HE.Placed(child) then
            seen[key] = true
            each(child)
            EachLinked(child, seen, each)
        end
    end
end

function HE.IsLinkedParent(id)
    return HE.Placed(id) and GetPlacedFurnitureChildren(id) ~= nil
end

local function Level(spot) return HE.SameAngle(spot.p, 0) and HE.SameAngle(spot.r, 0) end

-- Where an item linked to `from` stands once that one has gone to the spot `to`. nil when the parent
-- tilts: then the game carries the item.
local function Carried(spot, from, to)
    local a = to.yw - from.yw
    local upright = Level(from) and Level(to)
    local sameTurn = HE.SameAngle(from.p, to.p) and HE.SameAngle(from.r, to.r) and HE.SameAngle(a, 0)
    if not upright and not sameTurn then return nil end
    local s, c = math.sin(a), math.cos(a)
    local ox, oz = spot.x - from.x, spot.z - from.z
    local p, yw, r = HE.TurnUp(spot.p, spot.yw, spot.r, a)
    return { id = spot.id, x = to.x + ox * c + oz * s, y = spot.y + to.y - from.y, z = to.z - ox * s + oz * c,
        p = p, yw = yw, r = r }
end

-- The moves, plus one for every item linked to a moved one: each gets its own spot, so the group keeps
-- its shape whatever the game does with it. Second result: where the tilted ones stood.
function HE.WithLinked(moves)
    local all, seen, tilted = {}, {}, {}
    for i, m in ipairs(moves) do
        all[i] = m
        if m.id then seen[HE.Key(m.id)] = true end
    end
    for _, m in ipairs(moves) do
        if not m.kind and HE.Placed(m.id) then
            local from = HE.Spot(m.id)
            EachLinked(m.id, seen, function(child)
                local spot = HE.Spot(child)
                local move = Carried(spot, from, m)
                if move then all[#all + 1] = move else tilted[#tilted + 1] = spot end
            end)
        end
    end
    return all, tilted
end

-- The moves, plus the spot where every item linked to a moved one stands now: the game takes it along, and
-- this puts it back.
function HE.HoldLinked(moves)
    local all, seen = {}, {}
    for i, m in ipairs(moves) do
        all[i] = m
        seen[HE.Key(m.id)] = true
    end
    for _, m in ipairs(moves) do
        EachLinked(m.id, seen, function(child)
            local spot = HE.Spot(child)
            spot.holds = true
            all[#all + 1] = spot
        end)
    end
    return all
end

-- Snap: the item, with all that is linked to it, slides straight until it touches the nearest other item
-- beside, behind, under or over it (within 5 m). Returns the move, or nil when nothing is near.
local SNAP_REACH = 500
-- Keeps in `near`, per axis, the smallest gap from box a to a box b it lines up with along that axis.
local function NoteGaps(a, b, near)
    for axis = 1, 3 do
        local u, v = axis % 3 + 1, (axis + 1) % 3 + 1
        -- the two boxes must overlap seen along this axis
        local overlap = a[u] < b[u + 3] and b[u] < a[u + 3] and a[v] < b[v + 3] and b[v] < a[v + 3]
        for _, gap in ipairs(overlap and { b[axis] - a[axis + 3], b[axis + 3] - a[axis] } or {}) do
            if math.abs(gap) < math.abs(near[axis] or SNAP_REACH + 1) then near[axis] = gap end
        end
    end
end

function HE.SnapMove(id)
    local a = { HousingEditorGetFurnitureWorldBounds(id) }
    if a[4] - a[1] < 1 and a[6] - a[3] < 1 then return nil end
    local along = { [HE.Key(id)] = true }
    EachLinked(id, along, function(child)
        local b = { HousingEditorGetFurnitureWorldBounds(child) }
        if b[4] - b[1] < 1 and b[6] - b[3] < 1 then return end
        for axis = 1, 3 do
            a[axis], a[axis + 3] = math.min(a[axis], b[axis]), math.max(a[axis + 3], b[axis + 3])
        end
    end)
    local near = {}
    for _, other in ipairs(HE.AllPlaced()) do
        local b = not along[HE.Key(other)] and { HousingEditorGetFurnitureWorldBounds(other) }
        if b and (b[4] - b[1] >= 1 or b[6] - b[3] >= 1) then
            NoteGaps(a, b, near)
        end
    end
    -- an axis where it touches something already (a gap under 1) stays as it is
    local best, bestAxis
    for axis = 1, 3 do
        local gap = near[axis]
        if gap and math.abs(gap) >= 1 and (not best or math.abs(gap) < math.abs(best)) then
            best, bestAxis = gap, axis
        end
    end
    if not best then return nil end
    local spot = HE.Spot(id)
    if bestAxis == 1 then spot.x = spot.x + best
    elseif bestAxis == 2 then spot.y = spot.y + best
    else spot.z = spot.z + best end
    return spot
end
