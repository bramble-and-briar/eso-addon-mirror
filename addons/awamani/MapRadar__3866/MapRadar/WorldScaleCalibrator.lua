local mapCoordinateData = {}
local mapCoordinateDataMatrix = {}
local dataForm = nil
local worldMap = ZO_WorldMap
local getMapPlayerPosition = GetMapPlayerPosition
local getUnitWorldPosition = GetUnitWorldPosition
local getUnitRawWorldPosition = GetUnitRawWorldPosition
local getCurrentMapId = GetCurrentMapId
local zoDistance = zo_distance
local zoFloor = zo_floor
-- MapTypes.lua loads first
local typePlayerMap = MapRadarMapTypes.OnPlayerMap
local latestMapId = 0
-- Shown in the calibrator window; zero until the first read (zo_strformat asserts on nil)
local ScaleData = {
    px = 0,
    py = 0,
    wx = 0,
    wy = 0,
    wz = 0,
    rwx = 0,
    rwy = 0,
    rwz = 0
}

-- Auto-save triggers once the explored path spans this fraction of the map across, down or along
-- either diagonal (see GetCoverage)
local MIN_COVERAGE = 0.5

-- Relative gap (2%) between sorted coefficients that starts a new group / cluster
local CLUSTER_TOLERANCE = 0.02

-- Points kept per direction (8 directions) as baseline candidates, so pairing stays cheap on big maps
local EDGE_CANDIDATES_PER_DIRECTION = 10

-- Max relative deviation (2%) of a single baseline's coefficient from the median of all chosen baselines
local BASELINE_TOLERANCE = 0.02

-- Walked distances (meters from the first point) at which a temporary coefficient is calculated, so the
-- radar shows a close approximation before the map is fully calibrated. Kept in memory only:
-- mapId -> {[10] = coefficient, [100] = coefficient, [200] = coefficient}
local TEMPORARY_STAGES = {10, 100, 200}
local temporaryScaleData = {}

-- Stored maps that never reach the 50% coverage auto-save (towns, partly explored zones) are calibrated
-- at game load once their points, collected over earlier visits, reach this count
local MIN_STORED_POINTS_FOR_CALIBRATION = 100

-- Confined maps (e.g. kept inside one building) stop growing once every reachable 10 m cell has a point,
-- so they are also calibrated at load after this many visits in a row added no new point
local MIN_IDLE_VISITS_FOR_CALIBRATION = 3
local MIN_IDLE_POINTS_FOR_CALIBRATION = 8

-- Rooms too small for 3 distinct 10 m cells only ever yield 2 points; they are calculated from those 2 at
-- load after this many visits in a row added no new point
local MIN_IDLE_VISITS_FOR_TWO_POINTS = 5

-- Shortest world distance (cm) between 2 points for a calculation from just those 2. A cell keeps the first
-- position seen in it, so the 2 points can sit on both sides of a cell edge, too close for a precise scale
local MIN_TWO_POINT_WORLD_DISTANCE = 500

-- The game's own scale (ApiMapScale.lua, draft 0008) is taken while a map is measured and compared with the final
-- value; it never reaches the radar. A sample when the map has none, then each time the player is this far (m) from
-- every spot sampled this session, up to MAX_API_SAMPLES per map. When the game can't tell the scale (an edge between
-- pieces of the map, say), the next try waits API_RETRY_MS
local API_SAMPLE_SPACING = 200
local MAX_API_SAMPLES = 8
local API_RETRY_MS = 10000

-- A final value further than this (a fraction) from the samples' median is kept in worldScaleDataApiDrift and shared.
-- Normal maps agreed within 0.014%; Blackreach's pieces differ by up to about 0.65%
local API_DRIFT_LIMIT = 0.005

local getApiMapScale = MapRadarApiMapScale.GetCurrentMapScale -- ApiMapScale.lua loads first

-- This session's sampled spots (raw cm, {x, z}) and next try (ms) per map
local apiSampleSpots = {}
local apiRetryAt = {}

-- Version of the calculation, saved with each coefficient and sent with shared results. Increase it whenever
-- a saved value could come out differently: the calculation (grouping, baselines, EvaluateClusters and its
-- 15% and 25% limits, the two-point calculation), the thresholds above or the trigger rules. Not for UI,
-- sharing or radar changes.
--   1: as released in 2.0.0
local ENGINE_VERSION = 1

-- How a coefficient was calculated, saved with it (0, unknown, is for values saved before this existed)
local HOW_CALCULATED = {
    LIVE = 1, -- auto-saved during play, coverage reached
    LOAD_COVERAGE = 2, -- at load, coverage reached
    LOAD_POINTS = 3, -- at load, MIN_STORED_POINTS_FOR_CALIBRATION reached
    CONFINED_ROOM = 4, -- at load, no new point for MIN_IDLE_VISITS_FOR_CALIBRATION visits
    FORCED = 5, -- Calc in /mr pending
    TWO_POINT_ROOM = 6 -- at load, 2 points and no new one for MIN_IDLE_VISITS_FOR_TWO_POINTS visits
}

-- Maps whose visit was already counted this session (one count per session)
local visitedThisSession = {}

-- Local references for GetMeterCoefficient, which runs per pin on every radar draw tick.
-- worldScaleData points at the saved table once initialized (empty placeholder until then).
local zoneData = MapRadarZoneData
local worldScaleData = {}

-- Built-in zone data value of a map, or nil. 0 is an unmeasured placeholder and counts as none:
-- dividing by it breaks the radar, and treating it as known would stop the calibrator from measuring
local function GetZoneValue(mapId)
    local value = zoneData[mapId]
    if value ~= nil and value > 0 then
        return value
    end
    return nil
end

-- Defined after the coefficient calculation, used earlier when restoring stored points
local UpdateTemporaryCoefficient

-- Defined with the pending calibration window, used earlier when gathering adds a point
local RefreshPendingList

-- Defined with the map names further down, used earlier when a coefficient is saved
local NameUnknownMap

-- Maps excluded from calibration and simulation (mapId -> name, name is just for reference)
local SKIPPED_MAPS = {
    [27] = "Tamriel",
    [439] = "The Aurubis"
}

local function isSkippedMap(mapId)
    return SKIPPED_MAPS[mapId] ~= nil
end

-- Maps in Autoscaled.lua ship a zone data value measured by players, so they are not measured again.
-- In a later release ZoneData.lua will hold this itself and Autoscaled.lua will be gone; this check
-- will then read zone data instead.
local function IsMeasuredByPlayers(mapId)
    return MapRadarAutoscaled[mapId] ~= nil
end

-- Grows the explored extent (minX ... maxDiagDiff fields of the given table) by a map point.
-- x + y grows top-left -> bottom-right, x - y grows bottom-left -> top-right
local function ExtendCoverage(extent, mapX, mapY)
    local diagSum = mapX + mapY
    local diagDiff = mapX - mapY

    if extent.minX == nil then
        extent.minX, extent.maxX, extent.minY, extent.maxY = mapX, mapX, mapY, mapY
        extent.minDiagSum, extent.maxDiagSum, extent.minDiagDiff, extent.maxDiagDiff = diagSum, diagSum, diagDiff, diagDiff
        return
    end

    extent.minX, extent.maxX = math.min(extent.minX, mapX), math.max(extent.maxX, mapX)
    extent.minY, extent.maxY = math.min(extent.minY, mapY), math.max(extent.maxY, mapY)
    extent.minDiagSum, extent.maxDiagSum = math.min(extent.minDiagSum, diagSum), math.max(extent.maxDiagSum, diagSum)
    extent.minDiagDiff, extent.maxDiagDiff = math.min(extent.minDiagDiff, diagDiff), math.max(extent.maxDiagDiff, diagDiff)
end

-- Explored fraction of the map along its best direction: across, down or either diagonal (diagonal
-- values span 2 across the full map, so half the range). The diagonals alone fall short on maps whose
-- walkable area does not reach the corners (e.g. map 807, a Daggerfall thieves den explored fully: just
-- under 50% on both diagonals but 79% across), and one long baseline in any direction is enough for the scale.
local function GetCoverage(extent)
    if extent.minX == nil then
        return 0
    end

    return math.max(
        extent.maxX - extent.minX,
        extent.maxY - extent.minY,
        (extent.maxDiagSum - extent.minDiagSum) / 2,
        (extent.maxDiagDiff - extent.minDiagDiff) / 2
    )
end

-- Coverage of a list of keyed points
local function GetPositionsCoverage(positions)
    local extent = {}
    for _, pos in ipairs(positions) do
        ExtendCoverage(extent, pos.mapX, pos.mapY)
    end
    return GetCoverage(extent)
end

-- Adds a point to the live map data unless its 10 m cell already has one; returns true when added
local function AddPosition(mapId, mapX, mapY, worldX, worldY)
    local mapMatrix = mapCoordinateDataMatrix[mapId]

    -- Ensures that map positions are only saved in matrix by 10meters
    local xIndex = zoFloor(worldX / 1000)
    local yIndex = zoFloor(worldY / 1000)

    if (mapMatrix[xIndex] == nil) then
        mapMatrix[xIndex] = {}
    end

    if (mapMatrix[xIndex][yIndex] ~= nil) then
        return false
    end
    mapMatrix[xIndex][yIndex] = true

    local mapData = mapCoordinateData[mapId]

    table.insert(
        mapData.positions,
        {
            mapX = mapX,
            mapY = mapY,
            worldX = worldX,
            worldY = worldY
        }
    )

    -- Increase record counter for statistics
    mapData.count = mapData.count + 1

    -- Farthest walked distance from the first point (meters), drives the temporary coefficient stages
    local first = mapData.positions[1]
    local distance = zoDistance(worldX, worldY, first.worldX, first.worldY) / 100
    if mapData.maxDistanceFromStart == nil or distance > mapData.maxDistanceFromStart then
        mapData.maxDistanceFromStart = distance
    end

    -- Track the explored extent for the auto-save coverage check
    ExtendCoverage(mapData, mapX, mapY)

    return true
end

-- ==================================================================================================
-- Stored points of maps without a resolved coefficient (worldScaleDataUnresolved). They persist across
-- reloads so collection continues where it left off, and are dropped once the map gets a coefficient.
-- Points are stored compactly as {mapX, mapY, worldX, worldY} to keep the SavedVariables file small.
-- Map names are not stored; GetMapNameById(mapId) provides them when needed.

local function GetOrCreateStoredMapData(mapId)
    local store = MapRadar.accountData.worldScaleDataUnresolved
    local stored = store[mapId]

    if stored == nil then
        stored = {
            count = 0,
            positions = {}
        }
        store[mapId] = stored
    end

    return stored
end

-- Takes the game's scale here for a map being measured, into its stored record (apiScales), so the samples survive
-- reloads with the points and are compared with the final value when it's saved (CompareWithApiScale)
local function SampleApiScale(mapId, rawX, rawZ)
    local stored = GetOrCreateStoredMapData(mapId)
    local samples = stored.apiScales
    local count = samples ~= nil and #samples or 0
    if count >= MAX_API_SAMPLES then
        return
    end

    local now = GetFrameTimeMilliseconds()
    if apiRetryAt[mapId] ~= nil and now < apiRetryAt[mapId] then
        return
    end

    -- Once a map has samples, another only from a spot far from every one sampled this session
    local spots = apiSampleSpots[mapId]
    if count > 0 and spots ~= nil then
        local spacing = API_SAMPLE_SPACING * 100
        for _, spot in ipairs(spots) do
            local dx, dz = rawX - spot[1], rawZ - spot[2]
            if dx * dx + dz * dz < spacing * spacing then
                return
            end
        end
    end

    local scale = getApiMapScale()
    if scale == nil then
        apiRetryAt[mapId] = now + API_RETRY_MS
        return
    end
    apiRetryAt[mapId] = nil

    if samples == nil then
        samples = {}
        stored.apiScales = samples
    end
    samples[#samples + 1] = scale

    if spots == nil then
        spots = {}
        apiSampleSpots[mapId] = spots
    end
    spots[#spots + 1] = {rawX, rawZ}
end

-- Replaces the stored points of a map with its live points (live data includes everything restored)
local function StoreAllPositions(mapId)
    local mapData = mapCoordinateData[mapId]
    if mapData == nil then
        return
    end

    local positions = {}
    for i, pos in ipairs(mapData.positions) do
        positions[i] = {pos.mapX, pos.mapY, pos.worldX, pos.worldY}
    end

    local stored = GetOrCreateStoredMapData(mapId)
    stored.positions = positions
    stored.count = #positions
end

-- Converts stored compact points into the keyed form the coefficient calculation works on
local function ExpandStoredPositions(storedPositions)
    local positions = {}
    for i, p in ipairs(storedPositions) do
        positions[i] = {
            mapX = p[1],
            mapY = p[2],
            worldX = p[3],
            worldY = p[4]
        }
    end
    return positions
end

-- Loads stored points into freshly created live map data, rebuilding the 10 m grid and coverage
local function RestoreStoredPositions(mapId)
    local stored = MapRadar.accountData.worldScaleDataUnresolved[mapId]
    if stored == nil or stored.positions == nil then
        return
    end

    for _, p in ipairs(stored.positions) do
        AddPosition(mapId, p[1], p[2], p[3], p[4])
    end
end

local function checkMapIdUpdated(mapId)
    if latestMapId ~= mapId then
        -- Calibrator window is optional; position gathering also runs without it
        if dataForm ~= nil then
            local isCalibrated =
                MapRadarAutoscaled[mapId] ~= nil or GetZoneValue(mapId) ~= nil or
                MapRadar.accountData.worldScaleData[mapId] ~= nil
            dataForm:SetColor(1, 1, isCalibrated and 1 or 0, 1)
        end

        if (mapCoordinateData[mapId] == nil) then
            mapCoordinateData[mapId] = {
                positions = {},
                count = 0
            }
            mapCoordinateDataMatrix[mapId] = {}

            -- Continue from points collected in earlier sessions, with an approximation right away
            RestoreStoredPositions(mapId)
            UpdateTemporaryCoefficient(mapId)
        end
    end

    latestMapId = mapId
end

local function GetPositionsWithSinglePointCoefficientCalculation(positions)
    local result = {}

    local first = positions[1]

    for i = 2, #positions do
        local mapPos = positions[i]

        local mapDistance = zoDistance(mapPos.mapX, mapPos.mapY, first.mapX, first.mapY)
        local worldDistance = zoDistance(mapPos.worldX, mapPos.worldY, first.worldX, first.worldY) / 100
        mapPos.meterCoefficient = mapDistance / worldDistance
        table.insert(result, mapPos)
    end

    return result
end

local function GroupByCoefficient(positions, tolerance)
    -- Sort by coefficient for fast linear grouping
    table.sort(
        positions,
        function(a, b)
            return a.meterCoefficient < b.meterCoefficient
        end
    )

    local groups = {}
    local current = {positions[1]}

    for i = 2, #positions do
        local p = positions[i]

        -- Compare to last element in current group; relative, so it works for any coefficient unit
        local last = current[#current].meterCoefficient
        if math.abs(p.meterCoefficient - last) <= tolerance * last then
            table.insert(current, p)
        else
            table.insert(groups, current)
            current = {p}
        end
    end

    table.insert(groups, current)
    return groups
end

-- Inserts an item into a list kept sorted by value (highest first) and capped at maxSize entries
local function InsertTopN(values, items, maxSize, value, item)
    local count = #values
    if count >= maxSize and value <= values[count] then
        return
    end

    if count < maxSize then
        count = count + 1
    end

    -- Shift lower entries down; when the list is full the lowest one falls off
    local k = count
    while k > 1 and values[k - 1] < value do
        values[k], items[k] = values[k - 1], items[k - 1]
        k = k - 1
    end
    values[k], items[k] = value, item
end

-- Picks the points furthest out in 8 directions (left/right, up/down and both diagonals).
-- The longest baselines run between such edge points, so pairing only these keeps the
-- pairwise step cheap no matter how many points the group has.
local function GetEdgeCandidates(points, perDirection)
    if #points <= perDirection * 8 then
        return points
    end

    local values, items = {}, {}
    for d = 1, 8 do
        values[d], items[d] = {}, {}
    end

    for _, p in ipairs(points) do
        local x, y = p.mapX, p.mapY
        local sum, diff = x + y, x - y
        InsertTopN(values[1], items[1], perDirection, x, p)
        InsertTopN(values[2], items[2], perDirection, -x, p)
        InsertTopN(values[3], items[3], perDirection, y, p)
        InsertTopN(values[4], items[4], perDirection, -y, p)
        InsertTopN(values[5], items[5], perDirection, sum, p)
        InsertTopN(values[6], items[6], perDirection, -sum, p)
        InsertTopN(values[7], items[7], perDirection, diff, p)
        InsertTopN(values[8], items[8], perDirection, -diff, p)
    end

    -- Merge, keeping points that are extreme in several directions only once
    local candidates, seen = {}, {}
    for d = 1, 8 do
        for _, p in ipairs(items[d]) do
            if not seen[p] then
                seen[p] = true
                table.insert(candidates, p)
            end
        end
    end

    return candidates
end

local function CalculateGroupCoefficient(points, minMapDist, useTopN)
    minMapDist = minMapDist or 0.001
    useTopN = useTopN or 10 -- longest 10 baselines

    local candidates = GetEdgeCandidates(points, EDGE_CANDIDATES_PER_DIRECTION)

    -- Compute pairwise distances between edge candidates
    local candidatePairs = {}
    for i = 1, #candidates do
        for j = i + 1, #candidates do
            local a, b = candidates[i], candidates[j]

            local mapDist = zoDistance(a.mapX, a.mapY, b.mapX, b.mapY)
            if mapDist >= minMapDist then
                table.insert(candidatePairs, {map = mapDist, a = a, b = b})
            end
        end
    end

    -- Sort by map distance (longest first)
    table.sort(
        candidatePairs,
        function(a, b)
            return a.map > b.map
        end
    )

    -- Take the longest N, using each point in at most one baseline so a single far-out point can't dominate
    local baselines = {}
    local used = {}
    for _, pair in ipairs(candidatePairs) do
        if #baselines >= useTopN then
            break
        end

        if not used[pair.a] and not used[pair.b] then
            used[pair.a] = true
            used[pair.b] = true
            table.insert(
                baselines,
                {
                    map = pair.map,
                    world = zoDistance(pair.a.worldX, pair.a.worldY, pair.b.worldX, pair.b.worldY)
                }
            )
        end
    end

    if #baselines == 0 then
        return nil
    end

    -- Median of the per-baseline coefficients
    local ratios = {}
    for i, b in ipairs(baselines) do
        ratios[i] = b.world / b.map
    end
    table.sort(ratios)

    local mid = math.floor(#ratios / 2)
    local median
    if #ratios % 2 == 1 then
        median = ratios[mid + 1]
    else
        median = (ratios[mid] + ratios[mid + 1]) / 2
    end

    -- Weighted coefficient, dropping baselines that disagree with the median (e.g. from one bad point)
    local sumMap, sumWorld, dropped = 0, 0, 0
    for _, b in ipairs(baselines) do
        if math.abs(b.world / b.map - median) <= BASELINE_TOLERANCE * median then
            sumMap = sumMap + b.map
            sumWorld = sumWorld + b.world
        else
            dropped = dropped + 1
        end
    end

    if dropped > 0 then
        MapRadar.debug("[Calibrator] Dropped <<1>> of <<2>> baselines deviating from median", dropped, #baselines)
    end

    if sumMap == 0 then
        return nil
    end
    return sumWorld / sumMap
end

local function CalculateGroupCoefficients(mapCoefficientGroups)
    local groupCoefficients = {}

    for _, coefficientGroup in pairs(mapCoefficientGroups) do
        local coefficient = CalculateGroupCoefficient(coefficientGroup)

        if coefficient ~= nil then
            -- Size carries the group's point count so bigger groups get more decision weight
            table.insert(groupCoefficients, {meterCoefficient = coefficient, size = #coefficientGroup})
        end
    end

    return groupCoefficients
end

-- Collapses each cluster of group coefficients into its point-weighted average and total point count
local function SummarizeClusters(clusters)
    local clusterData = {}

    for _, cluster in ipairs(clusters) do
        local weightedSum, size = 0, 0
        for _, group in ipairs(cluster) do
            weightedSum = weightedSum + group.meterCoefficient * group.size
            size = size + group.size
        end
        table.insert(
            clusterData,
            {
                average = weightedSum / size,
                size = size
            }
        )
    end

    return clusterData
end

local function EvaluateClusters(clusters)
    local clusterData = SummarizeClusters(clusters)
    local totalPoints = 0
    for _, c in ipairs(clusterData) do
        totalPoints = totalPoints + c.size
    end

    -- Single cluster - straightforward
    if #clusterData == 1 then
        return clusterData[1].average
    end

    -- Sort by size descending to find dominant cluster
    table.sort(
        clusterData,
        function(a, b)
            return a.size > b.size
        end
    )

    local dominant = clusterData[1]

    -- If dominant cluster holds majority, check for outliers
    if dominant.size > totalPoints / 2 then
        local inliers = {dominant}
        local outlierCount = 0

        for i = 2, #clusterData do
            local relDev = math.abs(clusterData[i].average - dominant.average) / dominant.average
            if relDev > 0.15 then
                outlierCount = outlierCount + 1
                MapRadar.debug(
                    "[EvaluateClusters] Dropping outlier cluster (dev: <<1>>%)",
                    string.format("%.1f", relDev * 100)
                )
            else
                table.insert(inliers, clusterData[i])
            end
        end

        if outlierCount > 0 then
            local weightedSum, weightedCount = 0, 0
            for _, c in ipairs(inliers) do
                weightedSum = weightedSum + c.average * c.size
                weightedCount = weightedCount + c.size
            end
            return weightedSum / weightedCount
        end
    end

    -- No clear dominant or no outliers - check max pairwise deviation
    local maxDev = 0
    for i = 1, #clusterData do
        for j = i + 1, #clusterData do
            local mean = (clusterData[i].average + clusterData[j].average) / 2
            local relDev = math.abs(clusterData[i].average - clusterData[j].average) / mean
            if relDev > maxDev then
                maxDev = relDev
            end
        end
    end

    -- All clusters deviate too much - skip zone entirely; second value tells the points disagree
    if maxDev > 0.25 then
        MapRadar.debug(
            "[EvaluateClusters] Zone skipped: clusters deviate too much (max <<1>>%)",
            string.format("%.1f", maxDev * 100)
        )
        return nil, true
    end

    -- Moderate deviation - complicated zone with scaling, average all weighted by size
    MapRadar.debug(
        "[EvaluateClusters] Complicated zone (<<1>> clusters, max dev <<2>>%), using weighted average",
        #clusterData,
        string.format("%.1f", maxDev * 100)
    )
    local weightedSum = 0
    for _, c in ipairs(clusterData) do
        weightedSum = weightedSum + c.average * c.size
    end
    return weightedSum / totalPoints
end

-- Shared clustering pipeline; returns clusters of group coefficients, or nil when there is not enough data
local function BuildCoefficientClusters(mapData)
    if mapData.positions == nil or #mapData.positions < 3 then
        return nil
    end

    -- Calculate distance coefficient from single map point to all positions
    local positionsWithSinglePointCoefficient = GetPositionsWithSinglePointCoefficientCalculation(mapData.positions)

    -- Group positions by coefficients, so virtually inserted places with other raw coordinates split off
    local mapCoefficientGroups = GroupByCoefficient(positionsWithSinglePointCoefficient, CLUSTER_TOLERANCE)

    -- Internal coefficient per group using pairwise baselines
    local groupCoefficients = CalculateGroupCoefficients(mapCoefficientGroups)

    if #groupCoefficients == 0 then
        return nil
    end

    -- Cluster group coefficients so matching groups are evaluated together
    return GroupByCoefficient(groupCoefficients, CLUSTER_TOLERANCE)
end

-- Scale from just 2 points (world cm per map unit, like the calculation below); nil when they are too close
local function CalculateTwoPointCoefficient(a, b)
    local worldDistance = zoDistance(a.worldX, a.worldY, b.worldX, b.worldY)
    local mapDistance = zoDistance(a.mapX, a.mapY, b.mapX, b.mapY)
    if worldDistance < MIN_TWO_POINT_WORLD_DISTANCE or mapDistance == 0 then
        return nil
    end
    return worldDistance / mapDistance
end

-- Returns the coefficient, or nil plus true when the points disagree on the scale (nil alone when there is
-- not enough data yet)
local function CalculateMapCoefficient(mapData)
    -- The transform is linear, so 2 points far enough apart give the scale too (small rooms only ever yield
    -- 2 points); there are just no other points to check them against
    if mapData.positions ~= nil and #mapData.positions == 2 then
        return CalculateTwoPointCoefficient(mapData.positions[1], mapData.positions[2])
    end

    local coefficientClusters = BuildCoefficientClusters(mapData)
    if coefficientClusters == nil then
        return nil
    end

    return EvaluateClusters(coefficientClusters)
end

-- Diagnostic: runs the same clustering pipeline as CalculateMapCoefficient but,
-- instead of collapsing to a single coefficient, returns every cluster with its
-- point-weighted average coefficient and point count. Returns nil when there is not enough data.
local function ComputeMapClusters(mapData)
    local coefficientClusters = BuildCoefficientClusters(mapData)
    if coefficientClusters == nil then
        return nil
    end

    return SummarizeClusters(coefficientClusters)
end

-- Median, lowest and highest of a list of numbers
local function MedianOf(values)
    local sorted = {}
    for i, value in ipairs(values) do
        sorted[i] = value
    end
    table.sort(sorted)

    local count = #sorted
    local median
    if count % 2 == 1 then
        median = sorted[(count + 1) / 2]
    else
        median = (sorted[count / 2] + sorted[count / 2 + 1]) / 2
    end
    return median, sorted[1], sorted[count]
end

-- Compares a final value (map units per metre) with the game's scale sampled while the map was measured. Further than
-- API_DRIFT_LIMIT apart, the comparison is kept in worldScaleDataApiDrift and shared with the value; otherwise an
-- earlier entry for the map goes. No samples, no comparison
local function CompareWithApiScale(mapId, value)
    local drifts = MapRadar.accountData.worldScaleDataApiDrift
    drifts[mapId] = nil

    local stored = MapRadar.accountData.worldScaleDataUnresolved[mapId]
    local samples = stored ~= nil and stored.apiScales or nil
    if samples == nil or #samples == 0 then
        return
    end

    local scale, lowest, highest = MedianOf(samples)
    local drift = value / scale - 1
    if math.abs(drift) <= API_DRIFT_LIMIT then
        MapRadar.debug(
            "[Calibrator] Map <<1>> agrees with the game's scale (<<2>>, <<3>> samples)",
            mapId,
            string.format("%+.3f%%", drift * 100),
            #samples
        )
        return
    end

    drifts[mapId] = {
        value = value,
        scale = scale,
        min = lowest,
        max = highest,
        samples = #samples,
        drift = drift,
        engine = ENGINE_VERSION,
        api = GetAPIVersion()
    }
    MapRadar.debug(
        "[Calibrator] Map <<1>> differs from the game's scale by <<2>> (<<3>> samples)",
        mapId,
        string.format("%+.2f%%", drift * 100),
        #samples
    )
end

-- how is a HOW_CALCULATED code; positions are the keyed points the coefficient was calculated from
local function SaveMapScaleCoefficient(mapId, finalCoefficient, how, positions)
    local map1meterCoefficient = 100 / finalCoefficient

    -- Every measurement is kept as simulated, the set that is compared and shared; the radar never reads it
    MapRadar.accountData.worldScaleDataSimulated[mapId] = map1meterCoefficient

    -- How good the measurement is, kept next to it so the coefficient tables stay plain numbers. Saved now,
    -- since the points are dropped below. Coverage is a whole percent, at least 1 (0 means unknown)
    MapRadar.accountData.worldScaleDataInfo[mapId] = {
        engine = ENGINE_VERSION,
        api = GetAPIVersion(),
        points = #positions,
        coverage = math.max(1, math.floor(GetPositionsCoverage(positions) * 100 + 0.5)),
        how = how
    }

    -- Against the game's own scale where the player was, before the stored samples are dropped below
    CompareWithApiScale(mapId, map1meterCoefficient)

    -- Deviation vs the current baseline (zone data takes precedence, same order as the radar)
    local origValue = GetZoneValue(mapId) or MapRadar.accountData.worldScaleData[mapId]
    local diffStr = "n/a"
    if origValue ~= nil and origValue ~= 0 then
        diffStr = string.format("%+.1f%%", (map1meterCoefficient - origValue) / origValue * 100)
    end

    -- Also store as a real calibration when the map has neither zone data nor a calibration yet, so the
    -- radar uses the value. On zone data maps it would never be used, would be removed at the next load,
    -- and would hide the zone data baseline.
    if GetZoneValue(mapId) == nil and MapRadar.accountData.worldScaleData[mapId] == nil then
        MapRadar.accountData.worldScaleData[mapId] = map1meterCoefficient
    end

    -- A map zone data has no value for gets its name and parent now, not at the next load, so the next reload
    -- writes them to disk with the value and the import needs one reload instead of two
    NameUnknownMap(mapId)

    local mapName = zo_strformat("<<1>>", GetMapNameById(mapId))
    MapRadar.debug("[Calibrator] Saved simulated coefficient for <<1>> (<<2>>) diff <<3>>", mapName, mapId, diffStr)

    -- Coefficient resolved, so any stored raw data kept for recalc attempts is no longer needed
    if MapRadar.accountData.worldScaleDataUnresolved[mapId] ~= nil then
        MapRadar.accountData.worldScaleDataUnresolved[mapId] = nil
    end

    -- Report how close the temporary approximations came, then drop them (the final value takes over)
    local stages = temporaryScaleData[mapId]
    if stages ~= nil then
        local parts = {}
        for _, meters in ipairs(TEMPORARY_STAGES) do
            if stages[meters] ~= nil then
                local deviation = (stages[meters] - map1meterCoefficient) / map1meterCoefficient * 100
                table.insert(parts, string.format("%dm %+.2f%%", meters, deviation))
            end
        end

        if #parts > 0 then
            MapRadar.debug("[Calibrator] Temporary vs final for map <<1>>: <<2>>", mapId, table.concat(parts, ", "))
        end
        temporaryScaleData[mapId] = nil
    end
end

-- Calculates a temporary coefficient once the walked distance reaches a new stage (10 m, 100 m, 200 m)
UpdateTemporaryCoefficient = function(mapId)
    local mapData = mapCoordinateData[mapId]
    if mapData == nil or mapData.saved or mapData.maxDistanceFromStart == nil then
        return
    end

    -- Highest stage the walked distance has reached; skipped stages (e.g. after a port) stay empty
    local stage = nil
    for _, meters in ipairs(TEMPORARY_STAGES) do
        if mapData.maxDistanceFromStart >= meters then
            stage = meters
        end
    end
    if stage == nil then
        return
    end

    local stages = temporaryScaleData[mapId]
    if stages == nil then
        stages = {}
        temporaryScaleData[mapId] = stages
    end
    if stages[stage] ~= nil then
        return
    end

    -- Not enough usable points yet leaves the stage empty, so it is retried on the next new point
    local coefficient = CalculateMapCoefficient(mapData)
    if coefficient ~= nil then
        stages[stage] = 100 / coefficient
        MapRadar.debug("[Calibrator] Temporary coefficient for map <<1>> at <<2>> m", mapId, stage)
    end
end

-- Drops a map's gathered points (live and stored) and approximations, so it is collected again from scratch.
-- Used when a triggered calculation finds the points disagree on the scale: they likely mix in positions
-- that don't belong to the map (e.g. an interior shown on its zone map)
local function ClearMapData(mapId)
    MapRadar.accountData.worldScaleDataUnresolved[mapId] = nil
    temporaryScaleData[mapId] = nil

    -- A live map gets empty data rather than none, since checkMapIdUpdated only creates it on a map change
    if mapCoordinateData[mapId] ~= nil then
        mapCoordinateData[mapId] = {
            positions = {},
            count = 0
        }
        mapCoordinateDataMatrix[mapId] = {}
    end

    if dataForm ~= nil then
        dataForm.counterList:RemoveCounter(mapId)
    end

    MapRadar.debug("[Calibrator] Cleared map <<1>>: its points disagree on the scale, collecting again", mapId)
end

-- Calculates from the live points; how is the HOW_CALCULATED code saved with the result.
-- Returns true when a coefficient was saved; second value is true when the points were cleared instead
local function autoSave(mapId, how)
    local mapData = mapCoordinateData[mapId]
    if mapData == nil or mapData.saved then
        return false
    end

    local finalCoefficient, isInconsistent = CalculateMapCoefficient(mapData)
    if finalCoefficient == nil then
        if isInconsistent then
            ClearMapData(mapId)
        end
        return false, isInconsistent
    end

    SaveMapScaleCoefficient(mapId, finalCoefficient, how, mapData.positions)

    -- Flag prevents re-saving while the player keeps roaming the same map
    mapData.saved = true

    -- Map is resolved, so drop its live row from the on-screen counter
    if dataForm ~= nil then
        dataForm.counterList:RemoveCounter(mapId)
    end

    return true
end

local function readPlayerData()
    if ZO_WorldMap_IsWorldMapShowing() then
        return -- don't read while browsing the map; player can't move anyway
    end

    local playerX, playerY, heading, isShownInCurrentMap = getMapPlayerPosition("player")
    if not isShownInCurrentMap then
        return
    end

    local zoneId, wx, wy, wz = getUnitWorldPosition("player")
    local zoneId, rwx, rwy, rwz = getUnitRawWorldPosition("player")

    ScaleData.px = playerX
    ScaleData.py = playerY

    ScaleData.wx = wx
    ScaleData.wy = wy
    ScaleData.wz = wz

    ScaleData.rwx = rwx -- Longitude
    ScaleData.rwy = rwy -- Elevation
    ScaleData.rwz = rwz -- Latitude
end

local function CreateCalibrationDataForm()
    dataForm = MapRadarCommon.DataForm:New("WorldCalibrateDataForm", MapRadarContainer)
    dataForm:SetAnchor(LEFT, GuiRoot, LEFT, 150, 150)

    dataForm:AddLabel(
        "MapId",
        function()
            local mapId = getCurrentMapId()
            checkMapIdUpdated(mapId)
            return mapId
        end
    )

    dataForm:AddLabel(
        "Active zone",
        function()
            return GetPlayerActiveZoneName()
        end
    )

    dataForm:AddLabel(
        "Zone",
        function()
            return worldMap.zoneName
        end
    )
    dataForm:AddLabel(
        "Rel PX",
        function()
            return ScaleData.px
        end
    )
    dataForm:AddLabel(
        "Rel PY",
        function()
            return ScaleData.py
        end
    )

    dataForm:AddLabel(
        "World (X/Z/Y)",
        function()
            return zo_strformat("<<1>>  <<2>>  <<3>>", ScaleData.wx, ScaleData.wz, ScaleData.wy)
        end
    )

    dataForm:AddLabel(
        "Raw World (X/Z/Y)",
        function()
            return zo_strformat("<<1>>  <<2>>  <<3>>", ScaleData.rwx, ScaleData.rwz, ScaleData.rwy)
        end
    )

    -- Counter list
    dataForm.counterList = MapRadarCommon.CounterList:New("WorldCalibrateCounterList", MapRadarContainer)
    dataForm.counterList:SetAnchor(TOP, GuiRoot, TOP, 550, 0)
end

local function RegisterMapCoordinateCollection()
    -- Unregister first so repeated calls never stack a second loop
    EVENT_MANAGER:UnregisterForUpdate("MapRadar_SaveMapCoordinates")
    EVENT_MANAGER:RegisterForUpdate(
        "MapRadar_SaveMapCoordinates",
        1000,
        -- Timed in /mr analyzer ("Calibrator ms/s"); MapRadar.lua and Profiler.lua have loaded by now
        MapRadar.Profile("Calibrator", function()
            -- Both modes' world map scenes. The map stays on a browsed map after it closes, but that only matters
            -- while it shows: then the player can't move anyway
            if ZO_WorldMap_IsWorldMapShowing() then
                return
            end

            local mapId = getCurrentMapId()

            -- The map's type (MapTypes.lua), on every map, measured or not. Does nothing until the map changes
            typePlayerMap(mapId)

            -- Every map is measured once per account, zone data maps too (the radar keeps the zone value);
            -- maps whose zone data was already measured by players are skipped
            if MapRadar.accountData.worldScaleDataSimulated[mapId] ~= nil or IsMeasuredByPlayers(mapId) or
                    isSkippedMap(mapId) then
                return
            end

            -- A symbolic location is a stand-in spot (an interior drawn at its entrance, say): the map position stays
            -- put while the world position moves, so it can't be measured. The game's own player pin skips it too
            local mapX, mapY, heading, isShownInCurrentMap, isSymbolicLocation = getMapPlayerPosition("player")
            if not isShownInCurrentMap or isSymbolicLocation then
                return
            end

            checkMapIdUpdated(mapId)

            -- Count one visit per session on stored maps; a new point below resets the count
            if not visitedThisSession[mapId] then
                visitedThisSession[mapId] = true

                local stored = MapRadar.accountData.worldScaleDataUnresolved[mapId]
                if stored ~= nil then
                    stored.idleVisits = (stored.idleVisits or 0) + 1
                end
            end

            local _, wx, _, wz = getUnitRawWorldPosition("player")

            -- The game's own scale here, compared with the final value when it's saved; the radar never uses it
            SampleApiScale(mapId, wx, wz)

            -- Z parameter is used instead of Y because Y is elevation
            if AddPosition(mapId, mapX, mapY, wx, wz) then
                local mapData = mapCoordinateData[mapId]

                -- Store the point too, so collection continues after a reload
                local stored = GetOrCreateStoredMapData(mapId)
                table.insert(stored.positions, {mapX, mapY, wx, wz})
                stored.count = #stored.positions
                stored.idleVisits = 0

                if dataForm ~= nil then
                    local name = zo_strformat("<<1>> (<<2>>)", GetMapNameById(mapId), mapId)
                    dataForm.counterList:AddOrUpdateCounter(mapId, name, mapData.count)
                end

                -- Auto-save once the explored path spans enough of the map in any direction
                if not mapData.saved and mapData.count >= 3 and GetCoverage(mapData) >= MIN_COVERAGE then
                    autoSave(mapId, HOW_CALCULATED.LIVE)
                end

                -- Until then, refine the radar's approximation at 10 m, 100 m and 200 m walked
                UpdateTemporaryCoefficient(mapId)

                RefreshPendingList()
            end
        end)
    )
end

-- Position gathering runs for every player, independently of the calibrator window. Maps without a value
-- get approximations and then a measured value instead of the default guess; on zone data maps the result
-- is only kept for comparing and sharing. Sending results needs the player's consent (DataSharing.lua).
-- Return MapRadar.config.showCalibrate here to gather only while the calibrator window is shown.
local function IsCollectionEnabled()
    return true
end

local function EnableOrDisableCollection()
    if IsCollectionEnabled() then
        RegisterMapCoordinateCollection()
    else
        EVENT_MANAGER:UnregisterForUpdate("MapRadar_SaveMapCoordinates")
    end
end

local function EnableOrDisableCalibrator()
    if (dataForm ~= nil and dataForm.SetHidden ~= nil) then
        dataForm:SetHidden(not MapRadar.config.showCalibrate)
        -- A sibling of the form (both under MapRadarContainer), so it isn't hidden with it
        dataForm.counterList:SetHidden(not MapRadar.config.showCalibrate)
    end

    if MapRadar.config.showCalibrate then
        EVENT_MANAGER:RegisterForUpdate(
            "MapRadar_WorldCalibrationData",
            100,
            function()
                -- The MapId label would start live data for every map browsed
                if ZO_WorldMap_IsWorldMapShowing() then
                    return
                end

                readPlayerData()

                if (dataForm ~= nil) then
                    dataForm:Update()
                end
            end
        )

        latestMapId = 0
        checkMapIdUpdated(getCurrentMapId())
    else
        EVENT_MANAGER:UnregisterForUpdate("MapRadar_WorldCalibrationData")
    end
end

-- ==================================================================================================
-- Simulation vs. original scale data deviation report
local reportList = nil

-- Clicking a header sorts by it; Diff % sorts by size of the deviation, so descending puts the
-- largest deviations either way at the top
local REPORT_COLUMNS = {
    {title = "MapId", width = 80, sortValue = function(item) return item.mapId end},
    {title = "Name", width = 320, sortValue = function(item) return item.name end},
    {title = "Orig", width = 120, sortValue = function(item) return item.origValue end},
    {title = "Auto", width = 120, sortValue = function(item) return item.simulatedValue end},
    {title = "Diff %", width = 80, sortValue = function(item) return item.absDiff >= 0 and item.absDiff or nil end}
}

-- Percent deviation at/above which a row is "too big" and floats to the top of the report
local LARGE_DIFF_THRESHOLD = 15

local function formatCoefficient(value)
    if value == nil then
        return "n/a"
    end
    return string.format("%.8f", value)
end

local function BuildScaleReportData()
    local rows = {}

    for mapId, simulatedValue in pairs(MapRadar.accountData.worldScaleDataSimulated) do
        -- Original value: built-in zone data takes precedence over user calibration (same order as the radar)
        local origValue = GetZoneValue(mapId) or MapRadar.accountData.worldScaleData[mapId]
        local name = zo_strformat("<<1>>", GetMapNameById(mapId))

        local diffStr = "n/a"
        local absDiff = -1 -- entries without a baseline never count as "too big"
        local color = {1, 1, 1}

        if origValue ~= nil and origValue ~= 0 then
            local diff = (simulatedValue - origValue) / origValue * 100
            diffStr = string.format("%+.1f%%", diff)
            absDiff = math.abs(diff)

            if absDiff < 5 then
                color = {0.4, 1, 0.4} -- green: close match
            elseif absDiff < LARGE_DIFF_THRESHOLD then
                color = {1, 0.85, 0.4} -- yellow: moderate deviation
            else
                color = {1, 0.45, 0.45} -- red: large deviation
            end
        end

        table.insert(
            rows,
            {
                mapId = mapId,
                name = name,
                origValue = origValue,
                simulatedValue = simulatedValue,
                absDiff = absDiff,
                color = color,
                values = {
                    tostring(mapId),
                    name,
                    formatCoefficient(origValue),
                    formatCoefficient(simulatedValue),
                    diffStr
                }
            }
        )
    end

    -- Ordered by mapId, but "too big" deviations float to the top of the list
    table.sort(
        rows,
        function(a, b)
            local aBig = a.absDiff >= LARGE_DIFF_THRESHOLD
            local bBig = b.absDiff >= LARGE_DIFF_THRESHOLD
            if aBig ~= bBig then
                return aBig
            end
            return a.mapId < b.mapId
        end
    )

    return rows
end

-- Removes a single simulated calibration record and re-enables data gathering for that map
local function DeleteSimulatedRecord(mapId)
    MapRadar.accountData.worldScaleDataSimulated[mapId] = nil
    MapRadar.accountData.worldScaleDataInfo[mapId] = nil
    MapRadar.accountData.worldScaleDataApiDrift[mapId] = nil

    -- Drop any in-progress gathering data so collection starts clean for this map.
    -- Resetting latestMapId forces checkMapIdUpdated to re-initialize the table on the next tick.
    mapCoordinateData[mapId] = nil
    mapCoordinateDataMatrix[mapId] = nil
    temporaryScaleData[mapId] = nil
    latestMapId = 0

    MapRadar.debug("[ScaleReport] Deleted simulated calibration for map <<1>>; gathering re-enabled", mapId)

    -- Refresh the report so the deleted row disappears
    if reportList ~= nil and not reportList:IsHidden() then
        reportList:SetData(BuildScaleReportData())
    end
end

local SCALE_REPORT_DELETE_DIALOG = "MAPRADAR_DELETE_SIMULATED_SCALE"
ZO_Dialogs_RegisterCustomDialog(
    SCALE_REPORT_DELETE_DIALOG,
    {
        title = {text = "Delete Simulated Calibration"},
        mainText = {
            text = "Delete the simulated calibration record for <<1>> (<<2>>)?\n\nData collection will resume for this map."
        },
        buttons = {
            {
                text = SI_DIALOG_CONFIRM,
                callback = function(dialog)
                    DeleteSimulatedRecord(dialog.data.mapId)
                end
            },
            {
                text = SI_DIALOG_CANCEL
            }
        }
    }
)

local SCALE_REPORT_ROW_ACTION = {
    label = "Delete",
    width = 70,
    onClick = function(item)
        local name = zo_strformat("<<1>>", GetMapNameById(item.mapId))
        ZO_Dialogs_ShowDialog(SCALE_REPORT_DELETE_DIALOG, {mapId = item.mapId}, {mainTextParams = {name, item.mapId}})
    end
}

local function ToggleScaleReport()
    if reportList == nil then
        reportList =
            MapRadarCommon.ReportList:New(
            "ScaleReport",
            nil,
            "World Scale Simulation Report",
            REPORT_COLUMNS,
            20,
            SCALE_REPORT_ROW_ACTION
        )
        reportList:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
        -- Registering as a top level gives us cursor/mouse mode and ESC-to-close
        SCENE_MANAGER:RegisterTopLevel(reportList, false)
    end

    if not reportList:IsHidden() then
        SCENE_MANAGER:HideTopLevel(reportList)
        return
    end

    local rows = BuildScaleReportData()
    reportList:SetData(rows)
    SCENE_MANAGER:ShowTopLevel(reportList)
end

-- ==================================================================================================
-- Measurement clustering check: pick a map, inspect all of its coefficient clusters
local checkList = nil
local clusterList = nil

local CHECK_COLUMNS = {
    {title = "MapId", width = 60},
    {title = "Name", width = 340},
    {title = "Points", width = 70}
}

local CLUSTER_COLUMNS = {
    {title = "Cluster", width = 70},
    {title = "Avg Coeff", width = 140},
    {title = "1m Coeff", width = 140},
    {title = "Size", width = 60}
}

-- Gathers every map that still has raw position data to cluster: live in-memory
-- gathering data first, then persisted unresolved data for maps not currently loaded.
local function CollectCheckableMaps()
    local maps = {}

    for mapId, mapData in pairs(mapCoordinateData) do
        if mapData.positions ~= nil and #mapData.positions > 0 then
            maps[mapId] = mapData
        end
    end

    for mapId, stored in pairs(MapRadar.accountData.worldScaleDataUnresolved) do
        if maps[mapId] == nil and stored.positions ~= nil and #stored.positions > 0 then
            maps[mapId] = {
                positions = ExpandStoredPositions(stored.positions)
            }
        end
    end

    return maps
end

local function BuildCheckListData()
    local rows = {}

    for mapId, mapData in pairs(CollectCheckableMaps()) do
        table.insert(
            rows,
            {
                mapId = mapId,
                values = {
                    tostring(mapId),
                    zo_strformat("<<1>>", GetMapNameById(mapId)),
                    tostring(#mapData.positions)
                }
            }
        )
    end

    table.sort(
        rows,
        function(a, b)
            return a.mapId < b.mapId
        end
    )

    return rows
end

local function BuildClusterReportData(mapId)
    local rows = {}

    local mapData = CollectCheckableMaps()[mapId]
    if mapData == nil then
        return rows
    end

    local clusters = ComputeMapClusters(mapData)
    if clusters == nil then
        return rows
    end

    -- Largest clusters first
    table.sort(
        clusters,
        function(a, b)
            return a.size > b.size
        end
    )

    for i, c in ipairs(clusters) do
        table.insert(
            rows,
            {
                values = {
                    tostring(i),
                    string.format("%.8f", c.average),
                    string.format("%.8f", 100 / c.average),
                    tostring(c.size)
                }
            }
        )
    end

    return rows
end

local function ShowClusterReport(mapId)
    if clusterList == nil then
        clusterList = MapRadarCommon.ReportList:New("CheckClusters", nil, "Measurement Clusters", CLUSTER_COLUMNS, 20)
        clusterList:SetAnchor(CENTER, GuiRoot, CENTER, 250, 0)
        SCENE_MANAGER:RegisterTopLevel(clusterList, false)
    end

    local name = zo_strformat("<<1>>", GetMapNameById(mapId))
    clusterList:SetTitle(zo_strformat("Clusters: <<1>> (<<2>>)", name, mapId))

    local rows = BuildClusterReportData(mapId)
    clusterList:SetData(rows)
    SCENE_MANAGER:ShowTopLevel(clusterList)

    MapRadar.debug("[Check] Map <<1>>: <<2>> cluster(s)", mapId, tostring(#rows))
end

local CHECK_ROW_ACTION = {
    label = "Check",
    width = 70,
    onClick = function(item)
        ShowClusterReport(item.mapId)
    end
}

local function ToggleCheckReport()
    if checkList == nil then
        checkList =
            MapRadarCommon.ReportList:New("Check", nil, "Measurement Check", CHECK_COLUMNS, 20, CHECK_ROW_ACTION)
        checkList:SetAnchor(CENTER, GuiRoot, CENTER, -250, 0)
        SCENE_MANAGER:RegisterTopLevel(checkList, false)
    end

    if not checkList:IsHidden() then
        SCENE_MANAGER:HideTopLevel(checkList)
        if clusterList ~= nil and not clusterList:IsHidden() then
            SCENE_MANAGER:HideTopLevel(clusterList)
        end
        return
    end

    local rows = BuildCheckListData()
    checkList:SetData(rows)
    SCENE_MANAGER:ShowTopLevel(checkList)
end

-- ==================================================================================================
-- Pending calibration: maps with gathered points but no coefficient yet, each can be calculated now
local pendingList = nil

local PENDING_COLUMNS = {
    {title = "MapId", width = 80, sortValue = function(item) return item.mapId end},
    {title = "Name", width = 320, sortValue = function(item) return item.name end},
    {title = "Points", width = 80, sortValue = function(item) return item.count end},
    {title = "Coverage", width = 100, sortValue = function(item) return item.coverage end}
}

-- Live gathering data first (it includes the restored stored points), then stored points of maps
-- not visited this session
local function BuildPendingListData()
    local rows = {}

    local function addRow(mapId, count, coverage)
        local name = zo_strformat("<<1>>", GetMapNameById(mapId))
        table.insert(
            rows,
            {
                mapId = mapId,
                name = name,
                count = count,
                coverage = coverage,
                values = {
                    tostring(mapId),
                    name,
                    tostring(count),
                    string.format("%d%%", math.floor(coverage * 100))
                }
            }
        )
    end

    for mapId, mapData in pairs(mapCoordinateData) do
        if not mapData.saved and mapData.count > 0 then
            addRow(mapId, mapData.count, GetCoverage(mapData))
        end
    end

    for mapId, stored in pairs(MapRadar.accountData.worldScaleDataUnresolved) do
        local count = stored.positions ~= nil and #stored.positions or 0
        if mapCoordinateData[mapId] == nil and count > 0 then
            local extent = {}
            for _, p in ipairs(stored.positions) do
                ExtendCoverage(extent, p[1], p[2])
            end
            addRow(mapId, count, GetCoverage(extent))
        end
    end

    table.sort(
        rows,
        function(a, b)
            return a.mapId < b.mapId
        end
    )

    return rows
end

RefreshPendingList = function()
    if pendingList ~= nil and not pendingList:IsHidden() then
        pendingList:SetData(BuildPendingListData(), true)
    end
end

-- Calculates and saves a pending map's coefficient now, skipping the coverage and point count checks
local function ForceCalibration(mapId)
    local mapData = mapCoordinateData[mapId]
    local stored = MapRadar.accountData.worldScaleDataUnresolved[mapId]
    local name = zo_strformat("<<1>> (<<2>>)", GetMapNameById(mapId), mapId)

    local saved, cleared
    if mapData ~= nil then
        -- Auto-saved while the dialog was open, nothing left to do
        if mapData.saved then
            RefreshPendingList()
            return
        end
        saved, cleared = autoSave(mapId, HOW_CALCULATED.FORCED)
    elseif stored ~= nil and stored.positions ~= nil then
        local positions = ExpandStoredPositions(stored.positions)
        local coefficient, isInconsistent = CalculateMapCoefficient({positions = positions})
        if coefficient ~= nil then
            SaveMapScaleCoefficient(mapId, coefficient, HOW_CALCULATED.FORCED, positions)
            saved = true
        elseif isInconsistent then
            ClearMapData(mapId)
            cleared = true
        end
    end

    if saved then
        d("[Calibrator] Calculated coefficient for " .. name)
    elseif cleared then
        d("[Calibrator] Could not calculate " .. name .. ": its points disagree on the scale, cleared to collect again")
    else
        d("[Calibrator] Could not calculate " .. name .. ": not enough consistent points")
    end

    RefreshPendingList()
    if reportList ~= nil and not reportList:IsHidden() then
        reportList:SetData(BuildScaleReportData(), true)
    end
end

local FORCE_CALIBRATION_DIALOG = "MAPRADAR_FORCE_CALIBRATION"
ZO_Dialogs_RegisterCustomDialog(
    FORCE_CALIBRATION_DIALOG,
    {
        title = {text = "Force Calibration"},
        mainText = {
            text = "Calculate the coefficient for <<1>> (<<2>>) from <<3>> points now?\n\nIts gathered points are dropped once the coefficient is saved, or cleared to collect again if they disagree on the scale."
        },
        buttons = {
            {
                text = SI_DIALOG_CONFIRM,
                callback = function(dialog)
                    ForceCalibration(dialog.data.mapId)
                end
            },
            {
                text = SI_DIALOG_CANCEL
            }
        }
    }
)

local PENDING_ROW_ACTION = {
    label = "Calc",
    width = 70,
    onClick = function(item)
        ZO_Dialogs_ShowDialog(
            FORCE_CALIBRATION_DIALOG,
            {mapId = item.mapId},
            {mainTextParams = {item.name, item.mapId, item.count}}
        )
    end
}

local function TogglePendingList()
    if pendingList == nil then
        pendingList =
            MapRadarCommon.ReportList:New(
            "Pending",
            nil,
            "Pending Calibration",
            PENDING_COLUMNS,
            20,
            PENDING_ROW_ACTION
        )
        pendingList:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
        SCENE_MANAGER:RegisterTopLevel(pendingList, false)
    end

    if not pendingList:IsHidden() then
        SCENE_MANAGER:HideTopLevel(pendingList)
        return
    end

    pendingList:SetData(BuildPendingListData())
    SCENE_MANAGER:ShowTopLevel(pendingList)
end

-- A new addon version may ship zone data for maps calibrated or collected so far. Zone data is the decided
-- value and takes precedence, so those maps are dropped from the calibrated and stored collections.
local function RemoveMapsCoveredByZoneData()
    local calibratedMaps = MapRadar.accountData.worldScaleData
    local storedMaps = MapRadar.accountData.worldScaleDataUnresolved
    local removedCalibrated, removedStored = 0, 0

    for mapId in pairs(calibratedMaps) do
        if GetZoneValue(mapId) ~= nil then
            calibratedMaps[mapId] = nil
            removedCalibrated = removedCalibrated + 1
        end
    end

    -- Zone data maps are still measured, so their points stay; maps measured by players are not, so
    -- their points would never be used
    for mapId in pairs(storedMaps) do
        if IsMeasuredByPlayers(mapId) then
            storedMaps[mapId] = nil
            removedStored = removedStored + 1
        end
    end

    if removedCalibrated > 0 or removedStored > 0 then
        MapRadar.debug(
            "[Calibrator] Removed <<1>> calibrated maps now covered by zone data and <<2>> stored maps measured by players",
            removedCalibrated,
            removedStored
        )
    end
end

-- Stored records that can never be used: the map already has a simulated value, so it is not measured
-- again, or the record holds no points
local function RemoveUnusableStoredMaps()
    local simulated = MapRadar.accountData.worldScaleDataSimulated
    local storedMaps = MapRadar.accountData.worldScaleDataUnresolved
    local removed = 0

    for mapId, stored in pairs(storedMaps) do
        local hasPoints = stored.positions ~= nil and #stored.positions > 0
        if simulated[mapId] ~= nil or not hasPoints then
            storedMaps[mapId] = nil
            removed = removed + 1
        end
    end

    if removed > 0 then
        MapRadar.debug("[Calibrator] Removed <<1>> stored maps with no points or already measured", removed)
    end
end

-- Calibrates stored maps that collected enough points or coverage over earlier visits without the live
-- auto-save firing (e.g. coverage rules changed since); resolved maps get their coefficient saved and
-- their stored points dropped
local function CalibrateStoredMaps()
    for mapId, stored in pairs(MapRadar.accountData.worldScaleDataUnresolved) do
        local count = stored.positions ~= nil and #stored.positions or 0
        local idleVisits = stored.idleVisits or 0

        local extent = {}
        for i = 1, count do
            local p = stored.positions[i]
            ExtendCoverage(extent, p[1], p[2])
        end

        local hasEnoughCoverage = count >= 3 and GetCoverage(extent) >= MIN_COVERAGE
        local hasEnoughPoints = count >= MIN_STORED_POINTS_FOR_CALIBRATION
        local isFullyExplored =
            count >= MIN_IDLE_POINTS_FOR_CALIBRATION and idleVisits >= MIN_IDLE_VISITS_FOR_CALIBRATION
        local isTwoPointRoom = count == 2 and idleVisits >= MIN_IDLE_VISITS_FOR_TWO_POINTS

        -- The first trigger that holds is saved as how the value was calculated
        local how = nil
        if hasEnoughCoverage then
            how = HOW_CALCULATED.LOAD_COVERAGE
        elseif hasEnoughPoints then
            how = HOW_CALCULATED.LOAD_POINTS
        elseif isFullyExplored then
            how = HOW_CALCULATED.CONFINED_ROOM
        elseif isTwoPointRoom then
            how = HOW_CALCULATED.TWO_POINT_ROOM
        end

        if how ~= nil then
            local positions = ExpandStoredPositions(stored.positions)
            local coefficient, isInconsistent = CalculateMapCoefficient({positions = positions})

            if coefficient ~= nil then
                MapRadar.debug(
                    "[Calibrator] Calibrating stored map <<1>> from <<2>> points (<<3>> idle visits)",
                    mapId,
                    count,
                    idleVisits
                )
                SaveMapScaleCoefficient(mapId, coefficient, how, positions)
            elseif isInconsistent then
                ClearMapData(mapId)
            end
        end
    end
end

-- unknownMapNames: names of maps that zone data has no value for, so the map data app can add those maps to its
-- database when it imports the saved variables. It has the maps with a value of this account's own (calibrated or
-- simulated) and, in developer mode, the maps in received map data mails (DataSharing.lua) and maps /mr where was used
-- on (WhereAmI.lua). A name stays until zone data covers its map, so those names survive later loads.
local function NeedsMapName(mapId)
    return GetZoneValue(mapId) == nil and not isSkippedMap(mapId)
end

-- unknownMapParents: for each map in unknownMapNames, the zone it belongs to and that zone's parent (MapTypes.lua),
-- with the parent's name in this client's language, so the import can put a new map in its zone's group instead of
-- "Ungrouped". Kept and dropped together with the name. Static game data, so maps from mails get one too
local function SaveMapParent(mapId)
    local accountData = MapRadar.accountData
    if accountData.unknownMapParents == nil then
        accountData.unknownMapParents = {}
    end

    local zoneId, parentZoneId = MapRadarMapTypes.GetMapZones(mapId)
    if zoneId == nil then
        accountData.unknownMapParents[mapId] = nil
        return
    end
    accountData.unknownMapParents[mapId] = {
        zoneId = zoneId,
        parentZoneId = parentZoneId,
        parentName = zo_strformat("<<1>>", GetZoneNameById(parentZoneId))
    }
end

-- Saves the map's name, in this client's language, when zone data has no value for it. Returns the name when it's
-- new to unknownMapNames, otherwise nil. A map ID the game doesn't know has no name and isn't saved
NameUnknownMap = function(mapId)
    if not NeedsMapName(mapId) then
        return nil
    end

    local rawName = GetMapNameById(mapId)
    if rawName == nil or rawName == "" then
        return nil
    end

    local accountData = MapRadar.accountData
    if accountData.unknownMapNames == nil then
        accountData.unknownMapNames = {}
    end
    local names = accountData.unknownMapNames
    local isNew = names[mapId] == nil
    names[mapId] = zo_strformat("<<1>>", rawName)
    SaveMapParent(mapId)
    return isNew and names[mapId] or nil
end

local function UpdateUnknownMapNames()
    local accountData = MapRadar.accountData
    local names = accountData.unknownMapNames or {}
    accountData.unknownMapNames = names

    for mapId in pairs(names) do
        if not NeedsMapName(mapId) then
            names[mapId] = nil
        end
    end

    for _, coefficients in ipairs({accountData.worldScaleData, accountData.worldScaleDataSimulated}) do
        for mapId in pairs(coefficients) do
            NameUnknownMap(mapId)
        end
    end

    -- Every name has its parent, names kept from mails and from before parents were saved too; a parent without a
    -- name goes
    local parents = accountData.unknownMapParents or {}
    accountData.unknownMapParents = parents
    for mapId in pairs(parents) do
        if names[mapId] == nil then
            parents[mapId] = nil
        end
    end
    for mapId in pairs(names) do
        SaveMapParent(mapId)
    end
end

-- ==================================================================================================
-- Coefficient (map units per meter) for a map: hardcoded zone data first, then calibrated values, then the
-- best temporary approximation (200 m, 100 m, 10 m). Second return is false for approximations; nil if none.
local function GetMeterCoefficient(mapId)
    local zoneValue = GetZoneValue(mapId)
    if zoneValue ~= nil then
        return zoneValue, true
    end

    local calibrated = worldScaleData[mapId]
    if calibrated ~= nil then
        return calibrated, true
    end

    local stages = temporaryScaleData[mapId]
    if stages ~= nil then
        for i = #TEMPORARY_STAGES, 1, -1 do
            local value = stages[TEMPORARY_STAGES[i]]
            if value ~= nil then
                return value, false
            end
        end
    end

    return nil
end

-- Own global table (MapRadar.lua recreates the MapRadar table after this file loads), so consumers
-- loaded later can keep the function in a local instead of looking it up on every call
MapRadarWorldScale = {
    GetMeterCoefficient = GetMeterCoefficient,
    IsMeasuredByPlayers = IsMeasuredByPlayers,
    NameUnknownMap = NameUnknownMap
}

CALLBACK_MANAGER:RegisterCallback(
    "OnMapRadarInitialized",
    function()
        if MapRadar.accountData.worldScaleData == nil then
            MapRadar.accountData.worldScaleData = {}
        end
        worldScaleData = MapRadar.accountData.worldScaleData

        if MapRadar.accountData.worldScaleDataSimulated == nil then
            MapRadar.accountData.worldScaleDataSimulated = {}
        end

        -- Quality of each simulated value: mapId -> {engine, api, points, coverage, how}. Kept in step with
        -- the simulated values, so an entry whose value is gone is dropped
        if MapRadar.accountData.worldScaleDataInfo == nil then
            MapRadar.accountData.worldScaleDataInfo = {}
        end
        for mapId in pairs(MapRadar.accountData.worldScaleDataInfo) do
            if MapRadar.accountData.worldScaleDataSimulated[mapId] == nil then
                MapRadar.accountData.worldScaleDataInfo[mapId] = nil
            end
        end

        -- Simulated values further than 0.5% from the game's own scale: mapId -> {value, scale, min, max, samples,
        -- drift, engine, api}. Kept in step with the simulated values like the info
        if MapRadar.accountData.worldScaleDataApiDrift == nil then
            MapRadar.accountData.worldScaleDataApiDrift = {}
        end
        for mapId in pairs(MapRadar.accountData.worldScaleDataApiDrift) do
            if MapRadar.accountData.worldScaleDataSimulated[mapId] == nil then
                MapRadar.accountData.worldScaleDataApiDrift[mapId] = nil
            end
        end

        -- Raw position data for maps whose coefficient could not be resolved,
        -- kept for further analysis and recalc attempts
        if MapRadar.accountData.worldScaleDataUnresolved == nil then
            MapRadar.accountData.worldScaleDataUnresolved = {}
        end

        -- Older records stored keyed points ({mapX = ...}), a bounding box and the map name;
        -- convert to the compact form (names come from GetMapNameById now)
        for _, stored in pairs(MapRadar.accountData.worldScaleDataUnresolved) do
            if stored.positions ~= nil then
                for i, p in ipairs(stored.positions) do
                    if p.mapX ~= nil then
                        stored.positions[i] = {p.mapX, p.mapY, p.worldX, p.worldY}
                    end
                end
            end
            stored.left, stored.right, stored.top, stored.bottom = nil, nil, nil, nil
            stored.name = nil
        end

        -- Map names collected by older versions; GetMapNameById(mapId) provides them, so drop the table
        MapRadar.accountData.mapNameData = nil

        -- Before collection starts, so a cleaned or calibrated map is not restored into live collection
        RemoveMapsCoveredByZoneData()
        RemoveUnusableStoredMaps()
        CalibrateStoredMaps()
        UpdateUnknownMapNames()

        if MapRadar.config.showCalibrate then
            CreateCalibrationDataForm()
        end

        EnableOrDisableCalibrator()
        EnableOrDisableCollection()
    end
)

CALLBACK_MANAGER:RegisterCallback(
    "OnMapRadarSlashCommand",
    function(args)
        if (args == "reset") and dataForm ~= nil then
            dataForm.counterList:Clear()
        end

        if (args == "recalibrate") then
            -- Saved coefficient was just cleared, so let autoSave fire again for this map;
            -- positions gathered this session are still valid and are kept
            local mapId = getCurrentMapId()
            local mapData = mapCoordinateData[mapId]
            if mapData ~= nil then
                mapData.saved = false

                -- The earlier save dropped the stored points; store them again so they survive a reload
                StoreAllPositions(mapId)
            end
        end

        if (args == "report") then
            ToggleScaleReport()
        end

        if (args == "check") then
            ToggleCheckReport()
        end

        if (args == "pending") then
            TogglePendingList()
        end

        if MapRadar.config.showCalibrate and dataForm == nil then
            CreateCalibrationDataForm()
        end

        EnableOrDisableCalibrator()
        EnableOrDisableCollection()
    end
)
