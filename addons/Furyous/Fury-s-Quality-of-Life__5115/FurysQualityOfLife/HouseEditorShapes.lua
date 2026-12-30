-- House editor: the layouts (floor, wall, circle, stairs, ...): where each item goes. See HouseEditor.lua.

local HE = FurysQualityOfLife.HE
local I = HE.inner
local TWO_PI, HALF_PI = I.TWO_PI, I.HALF_PI

-- Layout patterns. Each one gives, per item, a spot in "your frame": x to your right, z away
-- from you, y up (the item's bottom), a = its turn (0 = facing you, like the game's own
-- placement), p = tilt (bridge only).
HE.PATTERNS = { "floor", "wall", "room", "row", "stairs", "circle", "spiral", "stack", "scatter", "arc" }
HE.MORE = { "bridge", "cube", "pyramid", "cone", "dome", "sphere" }
-- which boxes each pattern shows
HE.NEEDS = {
    floor = { perRow = true, gap = true, checker = true },
    wall = { perRow = true, gap = true },
    room = { shape = true, layers = true, door = true, gap = true },
    row = { gap = true },
    stairs = { gap = true, rise = true },
    circle = { radius = true, gap = true },
    spiral = { radius = true, gap = true, rise = true, perRow = true },
    stack = { gap = true },
    scatter = { radius = true },
    arc = { radius = true, gap = true },
    bridge = { gap = true, height = true },
    cube = { gap = true },
    pyramid = { gap = true },
    cone = { radius = true, gap = true },
    dome = { radius = true },
    sphere = { radius = true },
}

-- fewer than this and the shape won't read
HE.FEWEST = { room = 4, circle = 3, spiral = 4, arc = 3, bridge = 3, cube = 8, pyramid = 5, cone = 6, dome = 10, sphere = 12 }

local function Ceil(n) return math.ceil(n - 1e-9) end

local function Biggest(sizes)
    local m = { w = 1, h = 1, d = 1 }
    for _, s in ipairs(sizes) do
        m.w, m.h, m.d = math.max(m.w, s.w), math.max(m.h, s.h), math.max(m.d, s.d)
    end
    return m
end

-- Points around a polygon of sides: { { normal angle, panels } }, apothems per side.
local function Ring(sides, width, door)
    local slots = {}
    for _, side in ipairs(sides) do
        local alpha, count, apothem = side[1], side[2], side[3]
        local nx, nz = math.cos(alpha), math.sin(alpha)
        local tx, tz = -nz, nx
        for i = 1, count do
            local t = (i - (count + 1) / 2) * width
            slots[#slots + 1] = { x = nx * apothem + tx * t, z = nz * apothem + tz * t, a = alpha - HALF_PI,
                front = side.front and i == Ceil(count / 2) }
        end
    end
    if door then
        for i, slot in ipairs(slots) do
            if slot.front then table.remove(slots, i) break end
        end
    end
    return slots
end

local function RoomSlots(shape, perLayer, width, door)
    local need = perLayer + (door and 1 or 0)
    local sides = {}
    if shape == "round" then
        local count = math.max(need, 3)
        local apothem = width / (2 * math.tan(math.pi / count))
        for j = 0, count - 1 do
            sides[#sides + 1] = { -HALF_PI + TWO_PI * j / count, 1, apothem, front = j == 0 }
        end
    elseif shape == "octagon" then
        local k = math.max(1, Ceil(need / 8))
        local apothem = k * width / (2 * math.tan(math.pi / 8))
        for j = 0, 7 do sides[#sides + 1] = { -HALF_PI + TWO_PI * j / 8, k, apothem, front = j == 0 } end
    elseif shape == "rectangle" then
        local k = math.max(1, Ceil(need / 6))
        sides = {
            { -HALF_PI, 2 * k, k * width / 2, front = true }, { 0, k, k * width },
            { HALF_PI, 2 * k, k * width / 2 }, { math.pi, k, k * width },
        }
    else
        local k = math.max(1, Ceil(need / 4))
        for j = 0, 3 do sides[#sides + 1] = { -HALF_PI + HALF_PI * j, k, k * width / 2, front = j == 0 } end
    end
    return Ring(sides, width, door)
end

-- How each layout puts n items, the biggest m wide, deep and high, with a gap between them. Put says where one goes.
local SHAPES = {}

function SHAPES.floor(Put, n, m, gap, opt, kind)
    local cols = (opt.perRow or 0) > 0 and opt.perRow or math.max(1, Ceil(math.sqrt(n)))
    for i = 1, n do
        local r, c = zo_floor((i - 1) / cols), (i - 1) % cols
        local x = (c - (cols - 1) / 2) * (m.w + gap)
        if kind == "floor" then
            local turn = opt.checker and (r + c) % 2 == 1 and HALF_PI or 0
            Put(i, x, 0, r * (m.d + gap), turn)
        else
            Put(i, x, r * (m.h + gap), 0)
        end
    end
end
SHAPES.wall = SHAPES.floor

function SHAPES.room(Put, n, m, gap, opt)
    local layers = math.max(1, opt.layers or 1)
    local perLayer = Ceil(n / layers)
    local slots = RoomSlots(opt.shape, perLayer, m.w + gap, opt.door)
    for i = 1, n do
        local layer = zo_floor((i - 1) / perLayer)
        local slot = slots[(i - 1) % perLayer + 1]
        if slot then Put(i, slot.x, layer * m.h, slot.z, slot.a) end
    end
end

function SHAPES.row(Put, n, m, gap, opt, kind, sizes)
    local total = gap * (n - 1)
    for _, s in ipairs(sizes) do total = total + s.w end
    local x = -total / 2
    for i, s in ipairs(sizes) do
        Put(i, x + s.w / 2, 0, 0)
        x = x + s.w + gap
    end
end

function SHAPES.stairs(Put, n, m, gap, opt)
    for i = 1, n do Put(i, 0, (i - 1) * (opt.rise or 30), (i - 1) * (m.d + gap)) end
end

function SHAPES.stack(Put, n, m, gap, opt, kind, sizes)
    local y = 0
    for i, s in ipairs(sizes) do
        Put(i, 0, y, 0)
        y = y + s.h + gap
    end
end

function SHAPES.circle(Put, n, m, gap, opt, kind)
    local per = n
    if kind == "spiral" then per = (opt.perRow or 0) > 0 and opt.perRow or 12 end
    local span = kind == "arc" and math.pi or TWO_PI
    local radius = (opt.radius or 0) > 0 and opt.radius
        or math.max(100, per * (m.w + gap) / span)
    for i = 1, n do
        local alpha
        if kind == "arc" then
            alpha = n == 1 and HALF_PI or math.pi - math.pi * (i - 1) / (n - 1)
        else
            alpha = -HALF_PI + TWO_PI * (i - 1) / per
        end
        local y = kind == "spiral" and (i - 1) * (opt.rise or 30) or 0
        -- an arc bends toward you; a circle or spiral sits wholly in front of you
        local cz = kind == "arc" and 0 or radius
        Put(i, radius * math.cos(alpha), y, cz + radius * math.sin(alpha), alpha - HALF_PI)
    end
end
SHAPES.spiral = SHAPES.circle
SHAPES.arc = SHAPES.circle

function SHAPES.scatter(Put, n, m, gap, opt)
    local radius = (opt.radius or 0) > 0 and opt.radius or math.max(200, math.sqrt(n) * m.w)
    for i = 1, n do
        local r, alpha = radius * math.sqrt(math.random()), TWO_PI * math.random()
        Put(i, r * math.cos(alpha), 0, radius + r * math.sin(alpha), TWO_PI * math.random())
    end
end

function SHAPES.bridge(Put, n, m, gap, opt)
    local length = n * (m.d + gap)
    local height = (opt.height or 0) > 0 and opt.height or length / 4
    for i = 1, n do
        local t = ((i - 0.5) / n) * 2 - 1
        local slope = -height * HALF_PI * math.sin(t * HALF_PI) * 2 / length
        Put(i, 0, height * math.cos(t * HALF_PI), (t + 1) * length / 2, 0, math.atan(slope))
    end
end

function SHAPES.cube(Put, n, m, gap)
    local k = math.max(1, Ceil(n ^ (1 / 3)))
    for i = 1, n do
        local j = i - 1
        local x, z, y = j % k, zo_floor(j / k) % k, zo_floor(j / (k * k))
        Put(i, (x - (k - 1) / 2) * (m.w + gap), y * (m.h + gap), z * (m.d + gap))
    end
end

function SHAPES.pyramid(Put, n, m, gap)
    local base, sum = 1, 1
    while sum < n do base = base + 1; sum = sum + base * base end
    local i, size, y = 1, base, 0
    while i <= n and size >= 1 do
        -- row by row, until the items run out
        for cell = 0, math.min(size * size, n - i + 1) - 1 do
            local x, z = cell % size, zo_floor(cell / size)
            Put(i, (x - (size - 1) / 2) * (m.w + gap), y,
                (z - (size - 1) / 2) * (m.d + gap) + (base - 1) / 2 * (m.d + gap))
            i = i + 1
        end
        size, y = size - 1, y + m.h + gap
    end
end

function SHAPES.cone(Put, n, m, gap, opt)
    local levels = math.max(1, Ceil(math.sqrt(n)))
    local radius = (opt.radius or 0) > 0 and opt.radius or math.max(100, n * (m.w + gap) / (TWO_PI * 1.5))
    local total = levels * (levels + 1) / 2
    local counts, used = {}, 0
    for j = 1, levels do
        counts[j] = math.max(1, zo_floor(n * (levels - j + 1) / total))
        used = used + counts[j]
    end
    counts[1] = counts[1] + (n - used)
    local i = 1
    for j = 1, levels do
        local r = radius * (levels - j + 1) / levels
        local count = counts[j]
        for k = 1, math.min(count, n - i + 1) do
            local alpha = -HALF_PI + TWO_PI * (k - 1) / math.max(1, count)
            Put(i, r * math.cos(alpha), (j - 1) * (m.h + gap), radius + r * math.sin(alpha), alpha - HALF_PI)
            i = i + 1
        end
    end
end

function SHAPES.dome(Put, n, m, gap, opt, kind)
    local area = kind == "dome" and 2 or 4
    local radius = (opt.radius or 0) > 0 and opt.radius or math.max(100, m.w * math.sqrt(n / (area * math.pi)))
    local golden = math.pi * (3 - math.sqrt(5))
    for i = 1, n do
        local f = (i - 0.5) / n
        local up = kind == "dome" and (1 - f) or (1 - 2 * f)
        local ring = math.sqrt(math.max(0, 1 - up * up))
        local alpha = (i - 1) * golden
        local y = kind == "dome" and radius * up or radius + radius * up
        Put(i, radius * ring * math.cos(alpha), y, radius + radius * ring * math.sin(alpha), alpha - HALF_PI)
    end
end
SHAPES.sphere = SHAPES.dome

-- opt: the Layout tab's choices. Returns { { x, y, z, a, p } } in your frame.
function HE.Pattern(kind, sizes, opt)
    local n = #sizes
    local m = Biggest(sizes)
    local gap = opt.gap or 0
    local out = {}
    local function Put(i, x, y, z, a, p) out[i] = { x = x, y = y, z = z, a = a or 0, p = p or 0 } end
    local Shape = SHAPES[kind]
    if Shape then Shape(Put, n, m, gap, opt, kind, sizes) end
    return out
end

-- Sorts the list for the layout: "picked", "az" or "shuffle".
function HE.Ordered(list, order)
    local copy = {}
    for i, id in ipairs(list) do copy[i] = id end
    if order == "az" then
        local names = {}
        for _, id in ipairs(copy) do names[HE.Key(id)] = zo_strlower(HE.Name(id)) end
        table.sort(copy, function(a, b) return names[HE.Key(a)] < names[HE.Key(b)] end)
    elseif order == "shuffle" then
        for i = #copy, 2, -1 do
            local j = math.random(i)
            copy[i], copy[j] = copy[j], copy[i]
        end
    end
    return copy
end

-- Your frame -> the game's spots. place "front": in front of you; "me": around you; "here": where the group is
-- (list = the group then). Every spot also carries its footprint for the preview: fx, fy, fz =
-- the middle of the item's bottom, fw, fd = its width and depth.
function HE.FrameSpots(sizes, spots, place, turn, list)
    local h = HE.Heading()
    local px, py, pz = GetPlayerWorldPositionInHouse()
    -- the layout's own extent in your frame
    local minX, maxX, minZ, maxZ
    for i, spot in ipairs(spots) do
        local half = math.max(sizes[i].w, sizes[i].d) / 2
        minX = math.min(minX or spot.x - half, spot.x - half)
        maxX = math.max(maxX or spot.x + half, spot.x + half)
        minZ = math.min(minZ or spot.z - half, spot.z - half)
        maxZ = math.max(maxZ or spot.z + half, spot.z + half)
    end
    if not minX then return {} end
    local shiftX, shiftZ = -(minX + maxX) / 2, 0
    local ox, oy, oz = px, py, pz
    local cx, low, cz
    if place == "here" and list then cx, low, cz = HE.Center(list) end
    if cx then
        ox, oy, oz = cx, low, cz
        shiftZ = -(minZ + maxZ) / 2
    elseif place == "me" then
        shiftX = 0
    else
        shiftZ = 150 - minZ
    end
    local s, c = math.sin(h), math.cos(h)
    local moves = {}
    for i, spot in ipairs(spots) do
        local size = sizes[i]
        if size then
            local lx, lz = spot.x + shiftX, spot.z + shiftZ
            local tx, tz = ox + lx * c - lz * s, oz - lx * s - lz * c
            local yaw = h + spot.a + (turn and math.pi or 0)
            -- the spot is the middle of the item's box: take its own offset off
            local offX = size.cx * math.cos(yaw) + size.cz * math.sin(yaw)
            local offZ = -size.cx * math.sin(yaw) + size.cz * math.cos(yaw)
            moves[#moves + 1] = { x = tx - offX, y = oy + spot.y - size.cy, z = tz - offZ,
                p = spot.p, yw = yaw, r = 0, fx = tx, fy = oy + spot.y, fz = tz, fw = size.w, fd = size.d }
        end
    end
    return moves
end

function HE.LayoutMoves(kind, opt)
    HE.Clean()
    local list = HE.Ordered(HE.group, opt.order)
    local sizes = {}
    for i, id in ipairs(list) do sizes[i] = HE.Size(id) end
    local moves = HE.FrameSpots(sizes, HE.Pattern(kind, sizes, opt), opt.place, opt.turn, list)
    for i, m in ipairs(moves) do m.id = list[i] end
    return moves
end

-- The same for count items of one kind that are still in your bags: every request places one,
-- in front of you. size = what HE.SizeInBag or HE.Size says about that kind.
function HE.LayoutBagMoves(kind, opt, itemId, count, size)
    local sizes = {}
    for i = 1, count do sizes[i] = size end
    local moves = HE.FrameSpots(sizes, HE.Pattern(kind, sizes, opt), "front", opt.turn)
    for _, m in ipairs(moves) do m.kind, m.itemId = "place", itemId end
    return moves
end
