-- Finds the shortest way through a road network. Pure Lua, no game functions.
-- All positions are on a zone map of 2048 x 2048 units, no matter how big the picture is.
RoadRoute = RoadRoute or {}
local Router = {}
RoadRoute.Router = Router
RoadRoute.maps = {}

Router.OFF_ROAD, Router.ROAD, Router.TRAIL = 0, 1, 2
Router.SIZE = 2048

local COST = { [0] = 3.5, [1] = 1, [2] = 1.15 } -- per unit: a road may be 3.5 times as long as the straight way
Router.COST = COST
-- Extra per unit off-road, by what the map shows there: water, mountain, solid rock around a cave
local GROUND_COST = { [0] = 0, 9, 7, 40 }
local CELLS = 128 -- the ground is known in 128 x 128 cells
local CELL = Router.SIZE / CELLS
local STEP = 8
local HUGE = 1e9

local abs, floor, sqrt, max, min, byte = math.abs, math.floor, math.sqrt, math.max, math.min, string.byte

-- What is known about the start and the target. For each road e: the place x, y (s along the road) where it is
-- reached, the cost of walking there, extra: how much of that is because of mountains and water, and via: the
-- cell where a detour reaches it (-1: straight there).
local function Side()
    return { d = {}, x = {}, y = {}, s = {}, cost = {}, extra = {}, via = {}, flood = {}, back = {}, list = {}, numList = 0, detoured = false }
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

-- All streets and gate links are joined offline. Each node is an x,y pair.
-- Each edge stores node A, node B, point count * 3 + kind, then its bend points.
function Router.Build(zone)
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
    text, at = zone.edges, 1
    while at <= #text do
        e = e + 1
        local nodeA, nodeB, count = Number(), Number(), Number()
        a[e], b[e], kind[e], first[e] = nodeA, nodeB, count % 3, n + 1
        Add(nx[nodeA], ny[nodeA], true)
        for _ = 1, floor(count / 3) do
            Add(ReadPoint())
        end
        Add(nx[nodeB], ny[nodeB])
        last[e] = n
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

    -- the ground, one number per cell
    local ground = {}
    text, at = zone.ground, 1
    for i = 0, CELLS * CELLS - 1, 3 do
        local v = Digit()
        ground[i], ground[i + 1], ground[i + 2] = floor(v / 16), floor(v / 4) % 4, v % 4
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
    return {
        size = Router.SIZE, ground = ground, left = left, right = right, top = top, bottom = bottom,
        px = px, py = py, pc = pc, nx = nx, ny = ny, start = start, link = link,
        a = a, b = b, kind = kind, first = first, last = last, numEdges = e, numNodes = numNodes,
        cellPoint = cellPoint, nextPoint = nextPoint, pointEdge = pointEdge, pointS = pointS,
    }
end

-----------------------------------------------------------------------------
-- Off-road
-----------------------------------------------------------------------------
-- What the map shows at a place: 0 nothing special, 1 water, 2 mountain, 3 solid rock
local function Ground(net, x, y)
    local cx, cy = floor(x / CELL), floor(y / CELL)
    if cx < 0 or cy < 0 or cx >= CELLS or cy >= CELLS then return 2 end
    return net.ground[cy * CELLS + cx]
end

-- The cost of the straight way and how much of that is because of the ground
local function OffRoadCost(net, x1, y1, x2, y2)
    local length = sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    local steps = max(1, floor(length / STEP + .5))
    local extra = 0
    for i = 1, steps do
        local t = (i - .5) / steps
        extra = extra + GROUND_COST[Ground(net, x1 + (x2 - x1) * t, y1 + (y2 - y1) * t)]
    end
    extra = extra / steps * length
    return length * COST[0] + extra, extra
end
Router.OffRoadCost = OffRoadCost

-- For each road the point nearest to (x, y), and what it costs to walk there
local function FindAccess(net, x, y, side)
    -- A terrain search can change the access point on an edge. Those
    -- changes depend on the other endpoint and must not seed a later route.
    if not side.detoured and side.net == net and side.atX == x and side.atY == y then return end
    side.treeValid = false
    side.net, side.atX, side.atY, side.detoured = net, x, y, false
    local px, py, pc = net.px, net.py, net.pc
    local left, top, right, bottom = net.left, net.top, net.right, net.bottom
    local nearest, limit = HUGE, HUGE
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
            if best < nearest then nearest, limit = best, best * 2.5 + 150 end
        end
    end
    for e = 1, net.numEdges do
        if side.d[e] <= limit then
            side.cost[e], side.extra[e] = OffRoadCost(net, x, y, side.x[e], side.y[e])
        else
            side.cost[e], side.extra[e] = HUGE, HUGE
        end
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

-- Looks for cheaper ways to the roads around mountains and water
local function FindDetours(net, x, y, side, limit)
    -- Keep detour work bounded on large islands and across impassable gaps.
    local budget = 650
    side.saturatedAt = HUGE

    local flood, back, list = side.flood, side.back, side.list
    for i = 1, side.numList do flood[list[i]] = nil end
    local ground, num = net.ground, 1
    local begin = CellOf(x, y)
    heapSize = 0
    list[1], flood[begin], back[begin] = begin, 0, -1
    HeapAdd(begin, 0)
    while heapSize > 0 do
        local cell, cost = HeapTake()
        if cost > limit then break end
        if cost <= flood[cell] then
            budget = budget - 1
            if budget < 0 then side.saturatedAt = cost break end
            local point = net.cellPoint[cell] or 0
            while point > 0 do
                local e = net.pointEdge[point]
                if cell ~= begin and side.extra[e] > 0 and cost < side.cost[e] - 1 then
                    side.detoured = true
                    side.cost[e], side.via[e], side.s[e] = cost, cell, net.pointS[point]
                end
                point = net.nextPoint[point]
            end
            local cx, cy, here = cell % CELLS, floor(cell / CELLS), GROUND_COST[ground[cell]]
            for i = 1, 8 do
                local move = MOVES[i]
                local tx, ty = cx + move[1], cy + move[2]
                if tx >= 0 and ty >= 0 and tx < CELLS and ty < CELLS then
                    local other = ty * CELLS + tx
                    local d = cost + move[3] * (COST[0] + (here + GROUND_COST[ground[other]]) * .5)
                    local old = flood[other]
                    if not old or d < old - .001 then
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
    side.numList = num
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

-- A detour depends on its search budget. Keep this copy separate from
-- the ordinary destination tree, even if the marker has not moved.
local function GoalDetour(net, x, y, limit)
    if detour.net == net and detour.atX == x and detour.atY == y
        and (limit == detour.limit or limit >= detour.saturatedAt) then
        return detour
    end
    detour.net, detour.atX, detour.atY = net, x, y
    detour.limit, detour.detoured, detour.treeValid = limit, false, false
    for e = 1, net.numEdges do
        detour.x[e], detour.y[e], detour.s[e] = base.x[e], base.y[e], base.s[e]
        detour.cost[e], detour.extra[e], detour.via[e] = base.cost[e], base.extra[e], -1
    end
    FindDetours(net, x, y, detour, limit)
    return detour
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
    local a, b, kind, pc, last, start, link = net.a, net.b, net.kind, net.pc, net.last, net.start, net.link
    for n = 1, net.numNodes do
        dist[n], prevNode[n], prevEdge[n] = HUGE, 0, 0
    end
    heapSize = 0
    for e = 1, net.numEdges do
        if goal.cost[e] < HUGE then
            local c = COST[kind[e]]
            local toA = goal.cost[e] + goal.s[e] * c
            local toB = goal.cost[e] + (pc[last[e]] - goal.s[e]) * c
            if toA < dist[a[e]] then
                dist[a[e]], prevEdge[a[e]] = toA, e
                HeapAdd(a[e], toA)
            end
            if toB < dist[b[e]] then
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
                local d = best + pc[last[e]] * COST[kind[e]]
                if d < dist[other] then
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
    local a, b, kind, pc, last = net.a, net.b, net.kind, net.pc, net.last
    -- Compare a direct walk, travel along one edge, and routes through junctions.
    local total, exit, node = direct, 0, 0
    for e = 1, net.numEdges do
        if player.cost[e] < HUGE then
            local c = COST[kind[e]]
            local viaA = dist[a[e]] + player.s[e] * c + player.cost[e]
            local viaB = dist[b[e]] + (pc[last[e]] - player.s[e]) * c + player.cost[e]
            local along = goal.cost[e] < HUGE and goal.cost[e] + abs(player.s[e] - goal.s[e]) * c + player.cost[e] or HUGE
            if along < total then total, exit, node = along, e, 0 end
            if viaA < total then total, exit, node = viaA, e, a[e] end
            if viaB < total then total, exit, node = viaB, e, b[e] end
        end
    end
    return total, exit, node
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

-- Fills out with the way from (sx, sy) to (gx, gy) and returns its cost
function Router.Find(net, sx, sy, gx, gy, out)
    out.n, out.length = 0, 0
    if gx == sx and gy == sy then
        Push(out, gx, gy, 0)
        return 0
    end
    local goal = base
    if detour.net ~= net then detour.net = nil end
    FindAccess(net, gx, gy, goal)
    FindAccess(net, sx, sy, player)
    local direct, extra = OffRoadCost(net, sx, sy, gx, gy)
    local straight = direct
    local total, exit, node = Search(net, goal, direct)

    -- Does the way cross a mountain or water off-road? Then look for a way around.
    local around, reverse = -1, false
    if exit == 0 then
        if extra > 0 then
            local playerCell = CellOf(sx, sy)
            goal = GoalDetour(net, gx, gy, total)
            FindDetours(net, sx, sy, player, total)
            -- Choose the cheaper grid path, breaking ties by cell index so
            -- reversing a journey uses the same side of a ridge.
            local goalCell = CellOf(gx, gy)
            local a, b = goal.flood[playerCell] or HUGE, player.flood[goalCell] or HUGE
            if playerCell ~= goalCell and min(a, b) < direct - 1 then
                reverse = b < a - .001 or (abs(b - a) <= .001 and playerCell < goalCell)
                direct, around = min(a, b), reverse and goalCell or playerCell
            end
            total, exit, node = Search(net, goal, direct)
        end
    else
        local entry = GoalEdge(goal, exit, node)
        if goal.extra[entry] > 0 then
            local alternate = GoalDetour(net, gx, gy, goal.cost[entry])
            if alternate.detoured then goal = alternate end
        end
        if player.extra[exit] > 0 then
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
    local actual = 0
    for i = 1, out.n - 1 do
        local ax, ay, bx, by = out.x[i], out.y[i], out.x[i + 1], out.y[i + 1]
        if out.kind[i] == 0 then
            actual = actual + OffRoadCost(net, ax, ay, bx, by)
        else
            actual = actual + COST[out.kind[i]] * sqrt((ax - bx)^2 + (ay - by)^2)
        end
    end
    if actual > straight then
        out.n, out.length = 0, 0
        Push(out, sx, sy, 0)
        Push(out, gx, gy, 0)
        return straight
    end
    return actual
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

