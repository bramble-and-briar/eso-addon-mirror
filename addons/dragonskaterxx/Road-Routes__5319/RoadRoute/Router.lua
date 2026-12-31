-- Finds the shortest way through a road network. Pure Lua, no game functions.
-- All positions are on a zone map of 2048 x 2048 units, no matter how big the picture is.
RoadRoute = RoadRoute or {}
local Router = {}
RoadRoute.Router = Router
RoadRoute.maps = {}

Router.OFF_ROAD, Router.ROAD, Router.TRAIL = 0, 1, 2
Router.SIZE = 2048

local COST = { [0] = 3.5, [1] = 1, [2] = 1 } -- per unit: a road may be 3.5 times as long as the straight way
Router.COST = COST
-- Extra per unit off-road, by what the map shows there: water, mountain, no way through (open sea, lava, the edge of
-- the map), houses and walls
local GROUND_COST = { [0] = 0, 9, 40, 40, 0 }
local FAIR = 7 -- mountains count only this much when judging if a way around is worth a look
-- The same with the shortcuts option. The stored shortcuts have been checked: a road may only be 1.75 times as long.
-- Other open ground has not, so it takes a little more to go there. Mounts can swim, so a river is no obstacle
-- either. Mountains stay closed and towns keep to their streets.
local SHORT_COST, SHORT_OFF_ROAD = 1.75, 2.1
local SHORT_GROUND_COST = { [0] = 0, .5, 40, 40, 1.4 }
Router.SHORT_COST = SHORT_COST
-- A shortcut should be a short hop from road to road. Each one costs its length squared / HOP on top, so two small
-- ones along a road win against a long one across the country, unless the long one saves a lot.
local HOP = 130
local CELLS = 128 -- the ground is known in 128 x 128 cells
local CELL = Router.SIZE / CELLS
local STEP = 8
local HUGE = 1e9

local abs, floor, sqrt, max, min, byte = math.abs, math.floor, math.sqrt, math.max, math.min, string.byte

-- What is known about the start and the target. For each road e: the place x, y (s along the road) where it is
-- reached, the cost of walking there, extra: how much of that is because of mountains and water, and via: the
-- cell where a detour reaches it (-1: straight there).
local function Side()
    return { d = {}, x = {}, y = {}, s = {}, cost = {}, extra = {}, via = {}, flood = {}, back = {}, list = {}, numList = 0, detoured = false,
        hits = { edge = {}, cost = {}, cell = {}, s = {}, n = 0 } }
end
-- Search outwards from the target. Moving the player only changes the
-- last leg, so the shortest paths to all junctions remain reusable.
local function Destination()
    local side = Side()
    side.dist, side.prevNode, side.prevEdge = {}, {}, {}
    return side
end
local base, detour, player = Destination(), Destination(), Side()

-----------------------------------------------------------------------------
-- Unpacking. Numbers are written with 91 signs (code 35 to 126 without the backslash), two for a
-- number up to 8280. The fifth digit stores the low three bits of each coordinate.
-----------------------------------------------------------------------------
local text, at
local function Digit()
    local c = byte(text, at)
    at = at + 1
    return c > 92 and c - 36 or c - 35
end
local function Number()
    local high = Digit()
    return high * 91 + Digit()
end

-- Shortcuts leave a road and join another one, or the same one further on. They are worked out and checked offline.
-- Each stores for both ends the road and how far along it (0 to 8280), then its extra cost and its bend points.
-- The roads get a junction there. Without the option none of this is read.
local function ReadShortcuts(zone, ReadPoint)
    local cuts, splits = {}, {}
    text, at = zone.shortcuts, 1
    while at <= #text do
        local cut = { node = {} }
        for side = 1, 2 do
            local e, t = Number(), Number() / 8280
            splits[e] = splits[e] or {}
            table.insert(splits[e], { t = t, cut = cut, side = side })
        end
        cut.extra = Number()
        for i = 1, Number() do
            cut[i * 2 - 1], cut[i * 2] = ReadPoint()
        end
        cuts[#cuts + 1] = cut
    end
    for _, list in pairs(splits) do
        table.sort(list, function(p, q) return p.t < q.t end)
    end
    return cuts, splits
end

-- All streets and gate links are joined offline. Each node is an x,y pair.
-- Each edge stores node A, node B, point count * 3 + kind, then its bend points.
function Router.Build(zone, useShortcuts)
    local px, py, pc, nx, ny = {}, {}, {}, {}, {}
    local a, b, kind, first, last = {}, {}, {}, {}, {}
    local e, n, numNodes = 0, 0, 0
    local left, top, right, bottom = {}, {}, {}, {}
    local function Add(x, y, isFirst)
        n = n + 1
        px[n], py[n] = x, y
        pc[n] = isFirst and 0 or pc[n - 1] + sqrt((x - px[n - 1]) ^ 2 + (y - py[n - 1]) ^ 2)
    end
    local function ReadPoint()
        local x, y, low = Number(), Number(), Digit()
        return (x * 8 + floor(low / 8)) / 32, (y * 8 + low % 8) / 32
    end
    text, at = zone.nodes, 1
    numNodes = #text / 5
    for i = 1, numNodes do
        nx[i], ny[i] = ReadPoint()
    end
    local rate = {} -- cost per unit
    local cuts, splits
    if useShortcuts and zone.shortcuts then
        cuts, splits = ReadShortcuts(zone, ReadPoint)
    end
    local function Close(nodeA, nodeB, edgeKind, edgeRate)
        a[e], b[e], kind[e], rate[e], last[e] = nodeA, nodeB, edgeKind, edgeRate, n
        local x1, y1, x2, y2 = px[n], py[n], px[n], py[n]
        for i = first[e], n - 1 do
            local x, y = px[i], py[i]
            if x < x1 then x1 = x end
            if x > x2 then x2 = x end
            if y < y1 then y1 = y end
            if y > y2 then y2 = y end
        end
        left[e], top[e], right[e], bottom[e] = x1, y1, x2, y2
    end
    -- Puts the junctions of the shortcuts into the road that was just read
    local function Split(list, nodeA, nodeB, edgeKind)
        local x, y, from, to = {}, {}, first[e], n
        for i = from, to do x[i], y[i] = px[i], py[i] end
        local s, total = {}, pc[to]
        for i = from, to do s[i] = pc[i] end
        n = from - 1
        Add(x[from], y[from], true)
        local i, node = from, nodeA
        for _, split in ipairs(list) do
            local place = split.t * total
            while i < to - 1 and s[i + 1] <= place do
                i = i + 1
                Add(x[i], y[i])
            end
            local t = s[i + 1] > s[i] and (place - s[i]) / (s[i + 1] - s[i]) or 0
            local sx, sy = x[i] + (x[i + 1] - x[i]) * t, y[i] + (y[i + 1] - y[i]) * t
            if n == first[e] and abs(sx - px[n]) + abs(sy - py[n]) < .05 then
                split.cut.node[split.side] = node -- right at the junction before
            elseif place > total - .05 then
                split.cut.node[split.side] = nodeB
            else
                numNodes = numNodes + 1
                nx[numNodes], ny[numNodes] = sx, sy
                split.cut.node[split.side] = numNodes
                Add(sx, sy)
                Close(node, numNodes, edgeKind, COST[edgeKind])
                node = numNodes
                e = e + 1
                first[e] = n + 1
                Add(sx, sy, true)
            end
        end
        while i < to do
            i = i + 1
            Add(x[i], y[i])
        end
        Close(node, nodeB, edgeKind, COST[edgeKind])
    end
    text, at = zone.edges, 1
    local stored, oneWay = 0, zone.oneWay and {}
    while at <= #text do
        e = e + 1
        stored = stored + 1
        local nodeA, nodeB, count = Number(), Number(), Number()
        first[e] = n + 1
        Add(nx[nodeA], ny[nodeA], true)
        for _ = 1, floor(count / 3) do
            Add(ReadPoint())
        end
        Add(nx[nodeB], ny[nodeB])
        local initial = e
        local list = splits and splits[stored]
        if list then
            Split(list, nodeA, nodeB, count % 3)
        else
            Close(nodeA, nodeB, count % 3, COST[count % 3])
        end
        if oneWay and zone.oneWay[stored] then
            for k = initial, e do
                oneWay[k] = true
                -- a drop counts as a checked shortcut, and as a long way off the road without them
                if kind[k] == Router.OFF_ROAD then rate[k] = (useShortcuts and SHORT_COST or COST[0]) + pc[last[k]] / HOP end
            end
        end
    end
    for index, cut in ipairs(cuts or {}) do
        local nodeA, nodeB = cut.node[1], cut.node[2]
        e = e + 1
        first[e] = n + 1
        Add(nx[nodeA], ny[nodeA], true)
        for i = 1, #cut, 2 do Add(cut[i], cut[i + 1]) end
        Add(nx[nodeB], ny[nodeB])
        local length = pc[n]
        -- A mapped approach can be preferred to cutting across the bank.
        local baseRate = zone.shortcutRates and zone.shortcutRates[index] or SHORT_COST + length / HOP
        Close(nodeA, nodeB, Router.OFF_ROAD, baseRate + cut.extra / max(1, length))
    end

    -- edges by node
    local start, link, count = {}, {}, {}
    for i = 1, numNodes + 1 do count[i] = 0 end
    for k = 1, e do
        count[a[k]] = count[a[k]] + 1
        if b[k] ~= a[k] then count[b[k]] = count[b[k]] + 1 end
    end
    start[1] = 1
    for i = 1, numNodes do
        start[i + 1] = start[i] + count[i]
        count[i] = start[i]
    end
    for k = 1, e do
        link[count[a[k]]] = k
        count[a[k]] = count[a[k]] + 1
        if b[k] ~= a[k] then
            link[count[b[k]]] = k
            count[b[k]] = count[b[k]] + 1
        end
    end

    -- the ground, one number per cell. Stored as runs: ground + 5 * (length - 1)
    local ground, filled = {}, 0
    text, at = zone.ground, 1
    while at <= #text do
        local v = Digit()
        local g = v % 5
        for i = filled, filled + floor(v / 5) do ground[i] = g end
        filled = filled + floor(v / 5) + 1
    end

    -- road points by cell, for the detours: cellPoint[cell] is the first one, nextPoint[point] the next
    local cellPoint, nextPoint, pointEdge, pointS, m = {}, {}, {}, {}, 0
    for k = 1, e do
        for i = first[k], last[k] - 1 do
            local dx, dy, length = px[i + 1] - px[i], py[i + 1] - py[i], pc[i + 1] - pc[i]
            local steps = floor(length / STEP) + 1
            for j = 0, steps do
                local t = j / steps
                local cx, cy = floor((px[i] + dx * t) / CELL), floor((py[i] + dy * t) / CELL)
                if cx >= 0 and cy >= 0 and cx < CELLS and cy < CELLS then
                    local cell = cy * CELLS + cx
                    if cellPoint[cell] == nil or pointEdge[cellPoint[cell]] ~= k then
                        m = m + 1
                        pointEdge[m], pointS[m], nextPoint[m], cellPoint[cell] = k, pc[i] + length * t, cellPoint[cell] or 0, m
                    end
                end
            end
        end
    end
    text = nil
    -- Dotted one-way pieces: waterfalls to drop down. The way down is not charged for the cliff.
    local drops
    for k = 1, e do
        if oneWay and oneWay[k] and kind[k] == Router.OFF_ROAD then
            drops = drops or {}
            for i = first[k], last[k] - 1 do drops[#drops + 1] = { px[i], py[i], px[i + 1], py[i + 1] } end
        end
    end
    local groundCost = useShortcuts and SHORT_GROUND_COST or GROUND_COST
    if zone.closed then -- cliffs known for certain: even a very long way around is better
        groundCost = { [0] = groundCost[0], groundCost[1], groundCost[2], zone.closed, groundCost[4] }
    end
    return {
        size = Router.SIZE, ground = ground, left = left, right = right, top = top, bottom = bottom,
        px = px, py = py, pc = pc, nx = nx, ny = ny, start = start, link = link,
        oneWay = oneWay, drops = drops, closed = zone.closed, a = a, b = b, kind = kind, first = first, last = last, numEdges = e, numNodes = numNodes,
        cellPoint = cellPoint, nextPoint = nextPoint, pointEdge = pointEdge, pointS = pointS,
        rate = rate, shortcuts = useShortcuts or false, offRoad = useShortcuts and SHORT_OFF_ROAD or COST[0], groundCost = groundCost,
    }
end

-----------------------------------------------------------------------------
-- Off-road
-----------------------------------------------------------------------------
-- What the map shows: 0 nothing special, 1 water, 2 mountain, 3 no way through, 4 houses and walls
-- The cost of the straight way, how much of that is because of the ground, and how much more than a fair price for mountains. Somebody can stand at both ends, so
-- the cells there are never a mountain, even if the map looks like it.
local function OffRoadCost(net, x1, y1, x2, y2)
    local length = sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    local steps = max(1, floor(length / STEP + .5))
    local extra, wall, groundCost, ground = 0, 0, net.groundCost, net.ground
    local cell1 = floor(y1 / CELL) * CELLS + floor(x1 / CELL)
    local cell2 = floor(y2 / CELL) * CELLS + floor(x2 / CELL)
    local dx, dy = (x2 - x1) / steps, (y2 - y1) / steps
    for i = 1, steps do
        local cx, cy = floor((x1 + dx * (i - .5)) / CELL), floor((y1 + dy * (i - .5)) / CELL)
        local cell = cy * CELLS + cx
        local kind = 2
        if cx >= 0 and cy >= 0 and cx < CELLS and cy < CELLS then kind = ground[cell] end
        if kind == 1 or kind == 4 or (cell ~= cell1 and cell ~= cell2) then
            extra = extra + groundCost[kind]
            if kind == 2 or kind == 3 then wall = wall + groundCost[kind] - FAIR end
        end
    end
    extra, wall = extra / steps * length, wall / steps * length
    return length * net.offRoad + extra, extra, wall
end
Router.OffRoadCost = OffRoadCost

-- Near a mapped road or trail, prefer reaching it at the marker or player.
-- Charge only for the excess walk to a more distant edge. Cap the preference
-- so disconnected trails and one-way drops still have usable alternatives.
-- Without shortcuts leaving the road is only for reaching it, or for places no road leads to. A little further than
-- the nearest road is fine (side.free) and a small gap costs little, but crossing open country from one road to
-- another only wins when the way around by road is longer by about half the map (MOST).
local GAP, MOST = 8, 1000
local function AccessBias(side, distance)
    if side.free < HUGE then
        local excess = max(0, distance - side.free)
        return min(MOST, excess * (2.5 + excess / GAP))
    end
    local hop = side.net.shortcuts and distance * distance / HOP or 0
    local excess = max(0, distance - side.mapped - 5)
    if side.trail then return hop + min(300, excess * 2.5) end
    return hop + min(300, excess * 2)
end

-- For each road the point nearest to (x, y), and what it costs to walk there
local function FindAccess(net, x, y, side, retry)
    -- A terrain search can change the access point on an edge. Those
    -- changes depend on the other endpoint and must not seed a later route.
    if not side.detoured and side.retry == retry and side.net == net and side.atX == x and side.atY == y then return end
    side.retry = retry
    side.treeValid = false
    side.net, side.atX, side.atY, side.detoured = net, x, y, false
    local px, py, pc = net.px, net.py, net.pc
    local left, top, right, bottom = net.left, net.top, net.right, net.bottom
    local nearest, limit, trail, mapped = HUGE, HUGE, HUGE, HUGE
    -- A bounding box is a lower bound on the distance to the whole edge.
    -- The limit only shrinks, so skipped edges cannot qualify later.
    for e = 1, net.numEdges do
        side.via[e] = -1
        if x + limit < left[e] or x - limit > right[e] or y + limit < top[e] or y - limit > bottom[e] then
            side.d[e] = HUGE
        else
            local best, bx, by, bs = HUGE, 0, 0, 0
            for i = net.first[e], net.last[e] - 1 do
                local x1, y1 = px[i], py[i]
                local dx, dy = px[i + 1] - x1, py[i + 1] - y1
                local square = dx * dx + dy * dy
                local t = square > 0 and ((x - x1) * dx + (y - y1) * dy) / square or 0
                if t < 0 then t = 0 elseif t > 1 then t = 1 end
                local qx, qy = x1 + dx * t, y1 + dy * t
                local d = (qx - x) ^ 2 + (qy - y) ^ 2
                if d < best then
                    best, bx, by, bs = d, qx, qy, pc[i] + (pc[i + 1] - pc[i]) * t
                end
            end
            best = sqrt(best)
            side.d[e], side.x[e], side.y[e], side.s[e] = best, bx, by, bs
            if net.kind[e] ~= Router.OFF_ROAD and best < mapped then mapped = best end
            if net.kind[e] == Router.TRAIL and best < trail then trail = best end
            if best < nearest then nearest, limit = best, best * 2.5 + 150 end
        end
    end
    side.free = HUGE
    side.mapped = not retry and net.shortcuts and (mapped <= 6 or trail <= 14) and mapped <= nearest + 8 and mapped or HUGE
    side.trail = trail <= 14 and trail <= nearest + 8
    local reach = HUGE -- to the nearest road, a mountain in between counts as distance
    for e = 1, net.numEdges do
        -- Prefer the marked entrance of a discounted crossing. Only join it
        -- midstream when already nearby, or a distant road can snap across the bank.
        if net.kind[e] == Router.OFF_ROAD and net.rate[e] < SHORT_COST and side.d[e] > 24 then
            side.cost[e], side.extra[e] = HUGE, 0
        elseif side.d[e] <= limit then
            side.cost[e], side.extra[e] = OffRoadCost(net, x, y, side.x[e], side.y[e])
            if net.shortcuts then
                side.cost[e] = side.cost[e] + AccessBias(side, side.d[e])
            elseif net.kind[e] ~= Router.OFF_ROAD then
                reach = min(reach, side.cost[e] / net.offRoad)
            end
        else
            side.cost[e], side.extra[e] = HUGE, HUGE
        end
    end
    side.free = HUGE
    if net.shortcuts or retry or reach == HUGE then return end
    side.mapped, side.free = reach, reach * 1.5 + 5
    for e = 1, net.numEdges do
        if side.cost[e] < HUGE then side.cost[e] = side.cost[e] + AccessBias(side, side.d[e]) end
    end
end

-- Walks from cell to cell, the cheapest first, up to a cost. A heap keeps the cells in order.
local heap, heapCost, heapSize = {}, {}, 0
local function HeapAdd(cell, cost)
    heapSize = heapSize + 1
    local i = heapSize
    while i > 1 do
        local up = floor(i / 2)
        if heapCost[up] <= cost then break end
        heap[i], heapCost[i] = heap[up], heapCost[up]
        i = up
    end
    heap[i], heapCost[i] = cell, cost
end
local function HeapTake()
    local cell, cost = heap[1], heapCost[1]
    local lastCell, lastCost = heap[heapSize], heapCost[heapSize]
    heapSize = heapSize - 1
    local i = 1
    while true do
        local child = i * 2
        if child > heapSize then break end
        if child < heapSize and heapCost[child + 1] < heapCost[child] then child = child + 1 end
        if heapCost[child] >= lastCost then break end
        heap[i], heapCost[i] = heap[child], heapCost[child]
        i = child
    end
    heap[i], heapCost[i] = lastCell, lastCost
    return cell, cost
end

local MOVES = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }
for _, move in ipairs(MOVES) do move[3] = CELL * sqrt(move[1] ^ 2 + move[2] ^ 2) end

local function CellOf(x, y)
    return min(CELLS - 1, max(0, floor(y / CELL))) * CELLS + min(CELLS - 1, max(0, floor(x / CELL)))
end
local function CellX(cell) return (cell % CELLS + .5) * CELL end
local function CellY(cell) return (floor(cell / CELLS) + .5) * CELL end

-- Search outwards from a cell, around mountains and water. hits lists each road once, where it is reached first.
-- Nothing here depends on the exact place inside the cell or on the other end of the way, so a moving player only
-- needs a new search per cell, and the target only one.
local seen, search = {}, 0 -- which search met a road last
local BUDGET = 2000 -- cells, to keep the work bounded on large islands and across impassable gaps
local function Flood(net, begin, side)
    if side.floodNet == net and side.floodBegin == begin then return end
    side.floodNet, side.floodBegin = net, begin
    local budget = BUDGET
    local flood, back, list, hits = side.flood, side.back, side.list, side.hits
    for i = 1, side.numList do flood[list[i]] = nil end
    local ground, num, groundCost, offRoad = net.ground, 1, net.groundCost, net.offRoad
    local numHits = 0
    search = search + 1
    heapSize = 0
    list[1], flood[begin], back[begin] = begin, 0, -1
    HeapAdd(begin, 0)
    while heapSize > 0 do
        local cell, cost = HeapTake()
        if cost <= flood[cell] then
            budget = budget - 1
            if budget < 0 then break end
            local point = net.cellPoint[cell] or 0
            while point > 0 do
                local e = net.pointEdge[point]
                if cell ~= begin and seen[e] ~= search then
                    numHits = numHits + 1
                    seen[e], hits.edge[numHits], hits.cost[numHits], hits.cell[numHits], hits.s[numHits] = search, e, cost, cell, net.pointS[point]
                end
                point = net.nextPoint[point]
            end
            local cx, cy, here = cell % CELLS, floor(cell / CELLS), cell ~= begin and groundCost[ground[cell]] or 0
            for i = 1, 8 do
                local move = MOVES[i]
                local tx, ty = cx + move[1], cy + move[2]
                if tx >= 0 and ty >= 0 and tx < CELLS and ty < CELLS then
                    local other = ty * CELLS + tx
                    local d = cost + move[3] * (offRoad + (here + groundCost[ground[other]]) * .5)
                    local old = flood[other]
                    -- no squeezing past the corner of a reported cliff
                    local corner = net.closed and i > 4 and (ground[cy * CELLS + tx] == 3 or ground[ty * CELLS + cx] == 3)
                    if not corner and (not old or d < old - .001) then
                        if not old then
                            num = num + 1
                            list[num] = other
                        end
                        flood[other], back[other] = d, cell
                        HeapAdd(other, d)
                    end
                end
            end
        end
    end
    side.numList, hits.n = num, numHits
end

-- Looks for cheaper ways to the roads around mountains and water, up to a cost
local function FindDetours(net, x, y, side, limit)
    Flood(net, CellOf(x, y), side)
    local hits = side.hits
    for i = 1, hits.n do
        local e, cost = hits.edge[i], hits.cost[i]
        if cost > limit then break end
        if side.mapped < HUGE or net.shortcuts then
            local cell = hits.cell[i]
            local dx, dy = (cell % CELLS + .5) * CELL - x, (floor(cell / CELLS) + .5) * CELL - y
            -- a shortcut is charged for the way around, not for the straight line
            cost = cost + AccessBias(side, max(sqrt(dx * dx + dy * dy), net.shortcuts and cost / net.offRoad or 0))
        end
        if side.extra[e] > 0 and cost < side.cost[e] - 1 then
            side.detoured = true
            side.cost[e], side.via[e], side.s[e] = cost, hits.cell[i], hits.s[i]
        end
    end
    if not side.detoured then return end
    -- the exact place on the road where a detour ends
    for e = 1, net.numEdges do
        if side.via[e] >= 0 then
            local s, pc = side.s[e], net.pc
            for i = net.first[e], net.last[e] - 1 do
                if pc[i + 1] >= s then
                    local t = pc[i + 1] > pc[i] and (s - pc[i]) / (pc[i + 1] - pc[i]) or 0
                    side.x[e], side.y[e] = net.px[i] + (net.px[i + 1] - net.px[i]) * t, net.py[i] + (net.py[i + 1] - net.py[i]) * t
                    break
                end
            end
        end
    end
end

-- The ways to the target around the obstacles near it. They depend on the limit. Keep this copy separate from
-- the ordinary destination tree, even if the marker has not moved.
local function GoalDetour(net, x, y, limit)
    if detour.net == net and detour.retry == base.retry and detour.atX == x and detour.atY == y and detour.limit == limit then return detour end
    detour.net, detour.atX, detour.atY, detour.limit = net, x, y, limit
    detour.detoured, detour.treeValid = false, false
    detour.retry = base.retry
    detour.trail, detour.mapped, detour.free = base.trail, base.mapped, base.free
    for e = 1, net.numEdges do
        detour.x[e], detour.y[e], detour.s[e] = base.x[e], base.y[e], base.s[e]
        detour.cost[e], detour.extra[e], detour.via[e] = base.cost[e], base.extra[e], -1
    end
    FindDetours(net, x, y, detour, limit)
    return detour
end

local function HasObstacles(net, side)
    for e = 1, net.numEdges do
        if side.cost[e] < HUGE and side.extra[e] > 0 then return true end
    end
    return false
end

-----------------------------------------------------------------------------
-- While tracing back toward the goal, attach each type to the segment just added.
-----------------------------------------------------------------------------
local function Push(out, x, y, kind)
    local n = out.n
    if n > 0 then
        local length = sqrt((x - out.x[n]) ^ 2 + (y - out.y[n]) ^ 2)
        if length < .02 then return end
        out.length = out.length + length
        out.kind[n] = kind
    end
    n = n + 1
    out.n, out.x[n], out.y[n], out.kind[n] = n, x, y, 0
end

local function PushAlong(net, out, e, s1, s2)
    local pc, kind = net.pc, net.kind[e]
    if s1 < s2 then
        for i = net.first[e], net.last[e] do
            if pc[i] > s1 and pc[i] < s2 then Push(out, net.px[i], net.py[i], kind) end
        end
    else
        for i = net.last[e], net.first[e], -1 do
            if pc[i] > s2 and pc[i] < s1 then Push(out, net.px[i], net.py[i], kind) end
        end
    end
end

-- A detour as a few straight pieces instead of steps from cell to cell. It starts at (x, y), where side
-- was looked at, and ends at (ex, ey) in the cell via.
local wayX, wayY = {}, {}
local function PushDetour(net, out, side, via, x, y, ex, ey, backwards)
    local n = 1
    wayX[1], wayY[1] = ex, ey
    local cell = side.back[via]
    while cell and cell >= 0 and side.back[cell] >= 0 do
        n = n + 1
        wayX[n], wayY[n] = CellX(cell), CellY(cell)
        cell = side.back[cell]
    end
    n = n + 1
    wayX[n], wayY[n] = x, y
    -- leave out points while the straight way is not worse
    local kept, i = 1, 1
    while i < n do
        local cost = 0
        local best = i + 1
        for j = i + 1, min(n, i + 40) do
            cost = cost + OffRoadCost(net, wayX[j - 1], wayY[j - 1], wayX[j], wayY[j])
            if OffRoadCost(net, wayX[i], wayY[i], wayX[j], wayY[j]) <= cost + .01 then best = j end
        end
        kept = kept + 1
        wayX[kept], wayY[kept] = wayX[best], wayY[best]
        i = best -- the kept points move to the front, the rest stays where it is
    end
    if backwards then
        for k = kept, 1, -1 do Push(out, wayX[k], wayY[k], 0) end
    else
        for k = 1, kept do Push(out, wayX[k], wayY[k], 0) end
    end
end

function Router.NewResult()
    return { x = {}, y = {}, kind = {}, n = 0, length = 0 }
end

-- Multi-source Dijkstra seeded by the possible approaches to the goal.
local function BuildTree(net, goal)
    local dist, prevNode, prevEdge = goal.dist, goal.prevNode, goal.prevEdge
    local a, b, rate, pc, last, start, link = net.a, net.b, net.rate, net.pc, net.last, net.start, net.link
    for n = 1, net.numNodes do
        dist[n], prevNode[n], prevEdge[n] = HUGE, 0, 0
    end
    heapSize = 0
    for e = 1, net.numEdges do
        if goal.cost[e] < HUGE then
            local c = rate[e]
            local toA = goal.cost[e] + goal.s[e] * c
            local toB = goal.cost[e] + (pc[last[e]] - goal.s[e]) * c
            if toA < dist[a[e]] then
                dist[a[e]], prevEdge[a[e]] = toA, e
                HeapAdd(a[e], toA)
            end
            if toB < dist[b[e]] and not (net.oneWay and net.oneWay[e]) then
                dist[b[e]], prevEdge[b[e]] = toB, e
                HeapAdd(b[e], toB)
            end
        end
    end
    while heapSize > 0 do
        local n, best = HeapTake()
        if best == dist[n] then
            for i = start[n], start[n + 1] - 1 do
                local e = link[i]
                local other = a[e] == n and b[e] or a[e]
                local d = best + pc[last[e]] * rate[e]
                -- The goal tree walks backwards. Only relax B to A on a one-way edge.
                if d < dist[other] and not (net.oneWay and net.oneWay[e] and n == a[e]) then
                    dist[other], prevNode[other], prevEdge[other] = d, n, e
                    HeapAdd(other, d)
                end
            end
        end
    end

    goal.treeValid = true
end

local function Search(net, goal, direct)
    if not goal.treeValid then BuildTree(net, goal) end
    local dist = goal.dist
    local a, b, rate, pc, last = net.a, net.b, net.rate, net.pc, net.last
    -- Compare a direct walk, travel along one edge, and routes through junctions.
    -- hope: the best it could be if nothing were in the way between the player and the roads.
    local total, exit, node, hope = direct, 0, 0, HUGE
    for e = 1, net.numEdges do
        if player.cost[e] < HUGE then
            local c = rate[e]
            local viaA = dist[a[e]] + player.s[e] * c + player.cost[e]
            local viaB = dist[b[e]] + (pc[last[e]] - player.s[e]) * c + player.cost[e]
            local along = goal.cost[e] < HUGE and goal.cost[e] + abs(player.s[e] - goal.s[e]) * c + player.cost[e] or HUGE
            if net.oneWay and net.oneWay[e] then
                viaA = HUGE
                if goal.cost[e] < HUGE and player.s[e] > goal.s[e] then along = HUGE end
            end
            if along < total then total, exit, node = along, e, 0 end
            if viaA < total then total, exit, node = viaA, e, a[e] end
            if viaB < total then total, exit, node = viaB, e, b[e] end
            if player.extra[e] > 0 then hope = min(hope, min(along, viaA, viaB) - player.extra[e]) end
        end
    end
    return total, exit, node, hope
end

-- Trace the selected branch back to the road nearest the destination.
local function GoalEdge(goal, exit, node)
    local prevEdge, prevNode = goal.prevEdge, goal.prevNode
    local e = exit
    while node > 0 do
        e = prevEdge[node]
        node = prevNode[node]
    end
    return e
end

-- The way from cell to cell around obstacles, from the player straight to the target. Returns its cost, the cell
-- where it arrives (-1: there is none) and which of the two searches found it.
local function Around(net, sx, sy, gx, gy, goal, direct, bias)
    -- Choose the cheaper grid path, breaking ties by cell index so
    -- reversing a journey uses the same side of a ridge.
    local playerCell, goalCell = CellOf(sx, sy), CellOf(gx, gy)
    local a, b = goal.flood[playerCell] or HUGE, player.flood[goalCell] or HUGE
    if net.shortcuts then
        if a < HUGE then a = a + max(bias, (a / net.offRoad) ^ 2 / HOP) end
        if b < HUGE then b = b + max(bias, (b / net.offRoad) ^ 2 / HOP) end
    else
        a, b = a + bias, b + bias
    end
    if playerCell == goalCell or min(a, b) >= direct - 1 then return direct, -1, false end
    local reverse = b < a - .001 or (abs(b - a) <= .001 and playerCell < goalCell)
    return min(a, b), reverse and goalCell or playerCell, reverse
end

-- Does this piece go down a drop, in the right direction? Somebody who follows the dots may be a little beside them.
local function IsDrop(net, x1, y1, x2, y2)
    for _, p in ipairs(net.drops) do
        local dx, dy = p[3] - p[1], p[4] - p[2]
        local square = dx * dx + dy * dy
        local t1, t2 = ((x1 - p[1]) * dx + (y1 - p[2]) * dy) / square, ((x2 - p[1]) * dx + (y2 - p[2]) * dy) / square
        if t2 > t1 and t1 > -.3 and t2 < 1.05 and abs((x1 - p[1]) * dy - (y1 - p[2]) * dx) < 13 * sqrt(square)
            and abs((x2 - p[1]) * dy - (y2 - p[2]) * dx) < sqrt(square) then return true end
    end
    return false
end

-- What it costs to travel a way as it is drawn
function Router.Cost(net, way)
    local cost, x, y, kind = 0, way.x, way.y, way.kind
    local hop = 0 -- length of the dotted stretch so far
    for i = 1, way.n - 1 do
        if net.shortcuts then
            if kind[i] == 0 then hop = hop + sqrt((x[i] - x[i + 1])^2 + (y[i] - y[i + 1])^2) end
            if hop > 0 and (kind[i] ~= 0 or i == way.n - 1) then cost, hop = cost + hop * hop / HOP, 0 end
        end
        if kind[i] == 0 and net.drops and IsDrop(net, x[i], y[i], x[i + 1], y[i + 1]) then
            cost = cost + (net.shortcuts and SHORT_COST or COST[0]) * sqrt((x[i] - x[i + 1])^2 + (y[i] - y[i + 1])^2)
        elseif kind[i] == 0 then
            cost = cost + OffRoadCost(net, x[i], y[i], x[i + 1], y[i + 1])
        else
            cost = cost + COST[kind[i]] * sqrt((x[i] - x[i + 1])^2 + (y[i] - y[i + 1])^2)
        end
    end
    return cost
end

-- Fills out with the way from (sx, sy) to (gx, gy) and returns its cost
local function FindRoute(net, sx, sy, gx, gy, out, retry)
    out.n, out.length = 0, 0
    if gx == sx and gy == sy then
        Push(out, gx, gy, 0)
        return 0
    end
    if detour.net ~= net then detour.net = nil end
    FindAccess(net, gx, gy, base, retry)
    FindAccess(net, sx, sy, player, retry)
    local direct, extra, wall = OffRoadCost(net, sx, sy, gx, gy)
    local straight = direct
    -- A completely off-road alternative skips the same trail access.
    local bias = 0
    if net.shortcuts or base.mapped < HUGE or player.mapped < HUGE then
        local distance = sqrt((sx - gx)^2 + (sy - gy)^2)
        if net.shortcuts then
            bias = max(AccessBias(base, distance), AccessBias(player, distance))
            straight = straight + distance * distance / HOP
        else
            bias = max(base.mapped < HUGE and AccessBias(base, distance) or 0, player.mapped < HUGE and AccessBias(player, distance) or 0)
        end
        direct = direct + bias
    end
    local goal, around, reverse = base, -1, false
    if net.shortcuts and HasObstacles(net, base) then goal = GoalDetour(net, gx, gy, HUGE) end
    local total, exit, node, hope = Search(net, goal, direct)

    if net.shortcuts then
        -- Could it be worth walking around something, even if the roads win as long as it is in the way?
        if min(hope, extra > 0 and direct - extra or HUGE) < total - 1 then
            FindDetours(net, sx, sy, player, HUGE)
            if extra > 0 then
                goal = GoalDetour(net, gx, gy, HUGE)
                direct, around, reverse = Around(net, sx, sy, gx, gy, goal, direct, bias)
            end
            total, exit, node = Search(net, goal, direct)
        end
    elseif exit == 0 and extra > 0 or wall > 0 and direct - wall < total then
        -- The straight way is the best one but crosses a mountain or water, or it would be if one could ride
        -- through mountains at a fair price. Then look for a way around.
        goal = GoalDetour(net, gx, gy, HUGE)
        FindDetours(net, sx, sy, player, HUGE)
        direct, around, reverse = Around(net, sx, sy, gx, gy, goal, direct, bias)
        total, exit, node = Search(net, goal, direct)
    else
        local entry = GoalEdge(goal, exit, node)
        if exit > 0 and goal.extra[entry] > 0 then
            local alternate = GoalDetour(net, gx, gy, goal.cost[entry])
            if alternate.detoured then goal = alternate end
        end
        if exit > 0 and player.extra[exit] > 0 then
            FindDetours(net, sx, sy, player, player.cost[exit])
        end
        if goal.detoured or player.detoured then total, exit, node = Search(net, goal, direct) end
    end

    if exit == 0 and around >= 0 then
        if reverse then
            PushDetour(net, out, player, around, sx, sy, gx, gy, true)
        else
            PushDetour(net, out, goal, around, gx, gy, sx, sy, false)
        end
    else
        Push(out, sx, sy, 0)
    end
    if exit > 0 then
        local a, b, kind, pc, last = net.a, net.b, net.kind, net.pc, net.last
        if player.via[exit] >= 0 then PushDetour(net, out, player, player.via[exit], sx, sy, player.x[exit], player.y[exit], true) end
        Push(out, player.x[exit], player.y[exit], 0)
        local prevNode, prevEdge = goal.prevNode, goal.prevEdge
        local e, s = exit, player.s[exit]
        while node > 0 do
            local nodeS = a[e] == node and 0 or pc[last[e]]
            if a[e] == b[e] then nodeS = s < pc[last[e]] / 2 and 0 or pc[last[e]] end
            PushAlong(net, out, e, s, nodeS)
            Push(out, net.nx[node], net.ny[node], kind[e])
            e = prevEdge[node]
            s = a[e] == node and 0 or pc[last[e]]
            node = prevNode[node]
        end
        PushAlong(net, out, e, s, goal.s[e])
        Push(out, goal.x[e], goal.y[e], kind[e])
        if goal.via[e] >= 0 then PushDetour(net, out, goal, goal.via[e], gx, gy, goal.x[e], goal.y[e], false) end
    end
    Push(out, gx, gy, 0)
    -- The grid visits cell centers. Report the cost of the actual access paths
    -- after shortening them, including the final partial cells.
    local actual = Router.Cost(net, out)
    -- If the preference would force an all-dotted fallback, try the ordinary
    -- route once. Its lower access costs may recover a usable road.
    local limit = net.shortcuts and straight or straight + bias -- a road may cost more than open country
    if not net.shortcuts and bias > 0 and (actual > limit or (exit == 0 and around < 0)) then
        return FindRoute(net, sx, sy, gx, gy, out, true)
    end
    if actual > limit then
        out.n, out.length = 0, 0
        Push(out, sx, sy, 0)
        Push(out, gx, gy, 0)
        return straight
    end
    return actual
end

function Router.Find(net, sx, sy, gx, gy, out)
    return FindRoute(net, sx, sy, gx, gy, out, false)
end

-- The player has moved: takes off the part of the way that lies behind and starts it at (x, y). The first piece begins
-- where the player was a moment ago, so this alone also says yes to someone who walks away from the line: compare the
-- result with a new search. Returns false when (x, y) is not near the way.
function Router.Follow(way, x, y, reach)
    local wx, wy, kind, n = way.x, way.y, way.kind, way.n
    local best, at, px, py, seen = HUGE, 0, 0, 0, 0
    for i = 1, n - 1 do
        local x1, y1 = wx[i], wy[i]
        local dx, dy = wx[i + 1] - x1, wy[i + 1] - y1
        local square = dx * dx + dy * dy
        local t = square > 0 and max(0, min(1, ((x - x1) * dx + (y - y1) * dy) / square)) or 0
        local qx, qy = x1 + dx * t, y1 + dy * t
        local d = (qx - x) ^ 2 + (qy - y) ^ 2
        -- off-road nobody rides exactly on the dots
        if d < best and d <= (kind[i] == 0 and reach * 2 or reach) ^ 2 then best, at, px, py = d, i, qx, qy end
        seen = seen + sqrt(square)
        if seen > reach * 12 then break end -- only the next bit: the way may come back past here later
    end
    if at == 0 then return false end
    -- new points: the player, the place on the road if it is a step away, then everything after piece at
    local first = kind[at]
    local kept = first ~= 0 and best > .25 and 2 or 1
    local shift = at - kept
    if shift > 0 then
        for i = kept + 1, n - shift do wx[i], wy[i], kind[i] = wx[i + shift], wy[i + shift], kind[i + shift] end
    elseif shift < 0 then
        for i = n, at + 1, -1 do wx[i + 1], wy[i + 1], kind[i + 1] = wx[i], wy[i], kind[i] end
    end
    n = n - shift
    wx[1], wy[1], kind[1] = x, y, kept == 2 and 0 or first
    if kept == 2 then wx[2], wy[2], kind[2] = px, py, first end
    way.n = n
    local length = 0
    for i = 1, n - 1 do length = length + sqrt((wx[i + 1] - wx[i]) ^ 2 + (wy[i + 1] - wy[i]) ^ 2) end
    way.length = length
    return true
end

-- Keeps a way up to date for a player who is now at (x, y). way is the one shown, spare a second result to work in.
-- Moving along the way shortens the rest by as much as was ridden, so nothing has to be searched. Whatever is missing
-- adds up as stray. After more than allowed the best way from here is searched, and shown if it is cheaper by better.
-- Without that margin, and with a search on every step, the line could jump between ways that cost about the same.
-- Returns the way to show and the other one.
function Router.Track(net, way, spare, x, y, gx, gy, reach, allowed, better)
    local moved = sqrt((x - way.x[1]) ^ 2 + (y - way.y[1]) ^ 2)
    local length, stray = way.length, way.stray or 0
    local kept = Router.Follow(way, x, y, reach)
    if kept then
        way.stray = stray + max(0, moved - (length - way.length))
        if way.stray <= allowed then return way, spare end
    end
    Router.Find(net, x, y, gx, gy, spare)
    way.stray, spare.stray = 0, 0
    if kept and Router.Cost(net, spare) >= Router.Cost(net, way) - better then return way, spare end
    return spare, way
end

-- Turns the corners of a way into curves. step: distance between the points it works with, each
-- point becomes the average of its neighbours. Only the part inside the window x1, y1 to x2, y2 is changed.
local PASSES, REACH = 2, 3
local TURN = math.sin(.13) -- a new point after this much turning
local bx, by, fixed, reach, sumX, sumY = {}, {}, {}, {}, {}, {}

local function SmoothRoad(way, i1, i2, step, x1, y1, x2, y2, out)
    local n = 1
    bx[1], by[1], fixed[1] = way.x[i1], way.y[i1], true
    for i = i1, i2 - 1 do
        local ax, ay, cx, cy = way.x[i], way.y[i], way.x[i + 1], way.y[i + 1]
        local count = 1
        local inside = max(ax, cx) > x1 and max(ay, cy) > y1 and min(ax, cx) < x2 and min(ay, cy) < y2
        if not inside then fixed[n] = true end
        if inside then
            count = max(1, floor(sqrt((cx - ax) ^ 2 + (cy - ay) ^ 2) / step + .5))
        end
        for k = 1, count do
            n = n + 1
            bx[n], by[n], fixed[n] = ax + (cx - ax) * k / count, ay + (cy - ay) * k / count, not inside
        end
    end
    -- how many neighbours on each side: fewer near a point that has to stay
    fixed[n] = true
    local free = 0
    for i = 1, n do
        free = fixed[i] and 0 or min(REACH, free + 1)
        reach[i] = free
    end
    free = 0
    for i = n, 1, -1 do
        free = fixed[i] and 0 or min(REACH, free + 1)
        if free < reach[i] then reach[i] = free end
    end
    sumX[0], sumY[0] = 0, 0
    for _ = 1, PASSES do
        local gx, gy = 0, 0
        for i = 1, n do
            gx, gy = gx + bx[i], gy + by[i]
            sumX[i], sumY[i] = gx, gy
        end
        for i = 2, n - 1 do
            local k = reach[i]
            if k > 0 then
                bx[i] = (sumX[i + k] - sumX[i - k - 1]) / (2 * k + 1)
                by[i] = (sumY[i + k] - sumY[i - k - 1]) / (2 * k + 1)
            end
        end
    end
    -- keep a point only where the direction has changed
    local m, kind = out.n, way.kind[i1]
    local dx, dy
    for i = 1, n do
        local keep = i == 1 or i == n
        if not keep then
            local ex, ey = bx[i + 1] - bx[i], by[i + 1] - by[i]
            local length = sqrt(ex * ex + ey * ey)
            if length > 0 then
                ex, ey = ex / length, ey / length
                if not dx then
                    dx, dy = bx[i] - bx[i - 1], by[i] - by[i - 1]
                    length = sqrt(dx * dx + dy * dy)
                    if length > 0 then dx, dy = dx / length, dy / length else dx, dy = ex, ey end
                end
                if dx * ex + dy * ey < 0 or abs(dx * ey - dy * ex) > TURN then
                    keep, dx, dy = true, ex, ey
                end
            end
        end
        if keep then
            m = m + 1
            out.x[m], out.y[m], out.kind[m] = bx[i], by[i], kind
        end
    end
    out.n = m - 1 -- the next piece starts with this point again
end

function Router.Smooth(way, step, x1, y1, x2, y2, out)
    out.n, out.length = 0, way.length
    if way.n == 0 then return end
    local i = 1
    while i < way.n do
        local j = i + 1
        if way.kind[i] == 0 then
            local m = out.n + 1
            out.n, out.x[m], out.y[m], out.kind[m] = m, way.x[i], way.y[i], 0
        else
            while j < way.n and way.kind[j] ~= 0 do j = j + 1 end
            SmoothRoad(way, i, j, step, x1, y1, x2, y2, out)
        end
        i = j
    end
    local m = out.n + 1
    out.n, out.x[m], out.y[m], out.kind[m] = m, way.x[way.n], way.y[way.n], 0
end

