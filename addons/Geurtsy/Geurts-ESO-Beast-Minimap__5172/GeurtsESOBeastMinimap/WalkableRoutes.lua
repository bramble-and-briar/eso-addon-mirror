local beast = GeurtsESOBeast
local minimap = {}
beast.minimap = minimap
minimap.walkingRoutes = {}
local routes = minimap.walkingRoutes
local trace = GeurtsESOBeast.log.For("Minimap", "Routes")
routes.color = {0.25, 1, 0.42, 1}

-- Raw world positions use centimeters. Keep traces local to a map and floor.
local sampleSpacing, maxStep, maxHeightStep = 240, 480, 160
local maxMaps, maxNodes = 24, 3500
local maps, lastSample, trailPoint, cache

function routes.Initialize(settings)
    if type(settings.walkableRoutes) ~= "table" then settings.walkableRoutes = {} end
    maps = settings.walkableRoutes
end

function routes.Reset()
    lastSample, trailPoint, cache = nil, nil, nil
end

local function MapKey(mapId, zoneId)
    local tile = GetMapTileTexture(1)
    if not tile or tile == "" then return end
    local key = mapId .. ":" .. zoneId .. ":" .. tile
    local floor, numFloors = GetMapFloorInfo()
    if numFloors > 1 then
        if floor < 1 or floor > numFloors then
            trace.Sample("route-floor-unavailable", "map", mapId, "floor", floor, "floors", numFloors)
            return
        end
        -- Legacy multi-floor entries cannot be attributed to a particular floor.
        return key .. ":floor:" .. floor
    end
    return key
end

local function CanReadPosition()
    return IsPlayerActivated() and not SCENE_MANAGER.isLoadingScreenShown
        and not IsUnitSwimming("player") and not IsUnitInAir("player") and not IsUnitFalling("player")
end

local function HorizontalDistanceSquared(a, x, z)
    return (a.wx - x)^2 + (a.wz - z)^2
end

local function NearbyNode(nodes, x, y, z, radius)
    local nearest, distance = nil, radius^2
    for index, node in ipairs(nodes) do
        if math.abs(node.wy - y) <= 100 then
            local candidate = HorizontalDistanceSquared(node, x, z)
            if candidate < distance then nearest, distance = index, candidate end
        end
    end
    return nearest
end

local function AddNode(nodes, point)
    local index = NearbyNode(nodes, point.wx, point.wy, point.wz, 120)
    if index or #nodes >= maxNodes then return index end
    nodes[#nodes + 1] = {
        x = point.x, y = point.y, wx = point.wx, wy = point.wy, wz = point.wz, links = {},
    }
    return #nodes
end

local function GetOrCreateMap(key)
    local graph = maps[key]
    if not graph then
        local count, oldestKey, oldestTime = 0, nil, math.huge
        for savedKey, savedMap in pairs(maps) do
            count = count + 1
            if savedMap.used < oldestTime then oldestKey, oldestTime = savedKey, savedMap.used end
        end
        if count >= maxMaps then maps[oldestKey] = nil end
        graph = { nodes = {}, used = 0 }
        maps[key] = graph
    end
    return graph
end

function routes.Learn(mapId, x, y, now)
    if not maps or not CanReadPosition() then
        lastSample, trailPoint = nil, nil
        return
    end
    local zone, wx, wy, wz = GetUnitRawWorldPosition("player")
    local key = zone and zone > 0 and wx and wy and wz and MapKey(mapId, zone)
    if not key then
        lastSample, trailPoint = nil, nil
        return
    end

    local previous = lastSample
    lastSample = { key = key, x = x, y = y, wx = wx, wy = wy, wz = wz, at = now }
    if not previous or previous.key ~= key or now - previous.at > 300
        or HorizontalDistanceSquared(previous, wx, wz) > maxStep^2
        or math.abs(previous.wy - wy) > maxHeightStep then
        trailPoint = lastSample
        return
    end
    local traveled = HorizontalDistanceSquared(trailPoint, wx, wz)
    if traveled < sampleSpacing^2 then return end
    local a = trailPoint
    trailPoint = lastSample
    if traveled > maxStep^2 or math.abs(a.wy - wy) > maxHeightStep then return end
    local mapDistance = math.sqrt((x - a.x)^2 + (y - a.y)^2)
    if mapDistance <= 0 then return end

    local graph = GetOrCreateMap(key)
    local nodes = graph.nodes
    local from, to = AddNode(nodes, a), AddNode(nodes, lastSample)
    if from and to and from ~= to then
        nodes[from].links[to] = true
        nodes[to].links[from] = true
        graph.scale = graph.scale or math.sqrt(traveled) / mapDistance
        graph.used = GetTimeStamp()
    end
end

local function FindPath(graph, wx, wy, wz, x, y)
    local nodes = graph.nodes
    local start = NearbyNode(nodes, wx, wy, wz, 400)
    if not start or not graph.scale then return end
    local bestGoal, bestDistance = nil, (700 / graph.scale)^2
    local snapDistance = (120 / graph.scale)^2
    local queue, parent = {start}, {[start] = false}
    local index = 1
    while index <= #queue do
        local id = queue[index]
        local node = nodes[id]
        local distance = (node.x - x)^2 + (node.y - y)^2
        if distance <= bestDistance then
            bestGoal, bestDistance = id, distance
            if distance <= snapDistance then break end
        end
        for neighbor in pairs(node.links) do
            if parent[neighbor] == nil then
                parent[neighbor] = id
                queue[#queue + 1] = neighbor
            end
        end
        index = index + 1
    end
    if not bestGoal or bestGoal == start then return end
    local reverse, path = {}, {}
    while bestGoal do
        reverse[#reverse + 1] = nodes[bestGoal]
        bestGoal = parent[bestGoal]
    end
    for i = #reverse, 1, -1 do path[#path + 1] = reverse[i] end
    -- Only bridge a final gap within the same tolerance used to merge recorded points.
    if bestDistance > 0 and bestDistance <= snapDistance then
        path[#path + 1] = {x = x, y = y}
    end
    return path
end

function routes.Find(mapId, x, y)
    if not maps or not next(maps) or not x or not y or not CanReadPosition()
        or not DoesCurrentMapMatchMapForPlayerLocation() then return end
    local zone, wx, wy, wz = GetUnitRawWorldPosition("player")
    if not zone or zone <= 0 or not wx or not wy or not wz then return end
    local key = MapKey(mapId, zone)
    if not key then return end
    local graph = maps[key]
    if not graph then return end
    local now = GetFrameTimeMilliseconds()
    if cache and cache.key == key and cache.x == x and cache.y == y and now - cache.at < 600
        and HorizontalDistanceSquared(cache, wx, wz) < 200^2 and math.abs(cache.wy - wy) <= 100 then
        return cache.path
    end
    local path = FindPath(graph, wx, wy, wz, x, y)
    cache = { key = key, x = x, y = y, wx = wx, wy = wy, wz = wz, at = now, path = path }
    return path
end

function routes.DrawDashes(points, spacing, draw)
    local dashSize, nextDash = math.min(8, spacing * 0.65), 0
    for index = 2, #points do
        local a, b = points[index - 1], points[index]
        local dx, dy = b.x - a.x, b.y - a.y
        local length = math.sqrt(dx * dx + dy * dy)
        if length > 0 then
            while nextDash < length do
                local first = math.max(0, nextDash)
                local last = math.min(length, nextDash + dashSize)
                if first < last and draw(a.x + dx * first / length, a.y + dy * first / length,
                    a.x + dx * last / length, a.y + dy * last / length) == false then return end
                if nextDash + dashSize > length then break end
                nextDash = nextDash + spacing
            end
            nextDash = nextDash - length
        end
    end
end
