-- ==================================================================================================
-- Map scale from the game's own world -> map conversion. Only for comparing: the calibrator samples it while it
-- measures a map and keeps a final value that differs by over 0.5% in worldScaleDataApiDrift, shared with the value
-- (WorldScaleCalibrator.lua, DataSharing.lua). The radar never uses it.
--
-- MapRadarApiMapScale.GetCurrentMapScale() returns the current map's scale in map units per metre, the unit of
-- ZoneData.lua, at once and without walking. Findings and measurements behind the rules: draft 0008
-- (D:\DEV\draft\MapRadar\0008-api-map-scale-findings.md), checked in game 2026-11-04 on Markarth and Blackreach.
--
-- Rules:
-- - The raw position (GetUnitRawWorldPosition) is the real distance. The world position (GetUnitWorldPosition) can be
--   moved (Markarth: raw jumped 2.2 km) or scaled (Blackreach: Greymoor Caverns, 4.69 times), so only raw positions
--   are converted.
-- - GetNormalizedWorldPosition (N) with the raw position gives the local scale, inside moved and scaled areas too, and
--   puts the player on their map position. A step that crosses into another piece of the map lands somewhere else, so
--   steps count only when they agree with the 10 m steps, and at least three of the four 10 m steps must agree.
-- - GetRawNormalizedWorldPosition (RN) is one straight line per map, never clamped, and far more precise over 10 km,
--   but per world unit: 4.7 times wrong in Greymoor Caverns. Used only where its scale agrees with N's.
-- - Every converted point is off by about 0.00001 map units, so longer steps are more precise: about 0.03% at 10 m,
--   0.0001% at 10 km.
--
-- Only for the map the player is on, with the world map closed. A Blackreach-like map, built from pieces whose scales
-- differ by up to about 0.65%, gives the scale of the piece the player is in.

-- Steps (m) in each of the four directions; the API extrapolates past the map's edge, so 10 km works on small maps too
local STEP_METRES = {10, 100, 1000, 10000}
local DIRECTIONS = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}

-- A step agrees when its scale is within this of the 10 m steps' median (whose own noise is about 0.04%)
local AGREEING = 0.01

-- RN's scale is used when it's within this of N's
local RN_AGREES = 0.002

-- N must put the player within this (m) of their map position, or the conversion doesn't match the map here
local POSITION_TOLERANCE = 2

local function median(sorted)
    local count = #sorted
    if count % 2 == 1 then
        return sorted[(count + 1) / 2]
    end
    return (sorted[count / 2] + sorted[count / 2 + 1]) / 2
end

-- One conversion's scale around a raw point, from the longest steps that agree with the 10 m steps, and the point's
-- converted position. nil at an edge between pieces of the map, or while the game hasn't set the position (0, 0)
local function MeasureScale(convert, zoneId, x, y, z)
    local baseX, baseY = convert(zoneId, x, y, z)
    if baseX == nil or baseY == nil or (baseX == 0 and baseY == 0) then
        return nil
    end

    local byDistance = {}
    for index, metres in ipairs(STEP_METRES) do
        local cm = metres * 100
        local scales = {}
        for _, direction in ipairs(DIRECTIONS) do
            local stepX, stepY = convert(zoneId, x + direction[1] * cm, y, z + direction[2] * cm)
            local dx, dy = stepX - baseX, stepY - baseY
            scales[#scales + 1] = math.sqrt(dx * dx + dy * dy) / metres
        end
        byDistance[index] = scales
    end

    local shortest = {}
    for _, scale in ipairs(byDistance[1]) do
        if scale > 0 then
            shortest[#shortest + 1] = scale
        end
    end
    if #shortest < 3 then
        return nil
    end
    table.sort(shortest)
    local reference = median(shortest)

    local agreeing = 0
    for _, scale in ipairs(shortest) do
        if math.abs(scale / reference - 1) <= AGREEING then
            agreeing = agreeing + 1
        end
    end
    if agreeing < 3 then
        return nil
    end

    local longest
    for index = 1, #STEP_METRES do
        local scales = {}
        for _, scale in ipairs(byDistance[index]) do
            if math.abs(scale / reference - 1) <= AGREEING then
                scales[#scales + 1] = scale
            end
        end
        if #scales >= 2 then
            longest = scales
        end
    end
    table.sort(longest)
    return median(longest), baseX, baseY
end

-- The current map's scale in map units per metre, and "RN" or "N" for the conversion it came from. nil when it can't
-- be told here: the world map is open, the player isn't on the map itself (an interior drawn at its entrance), the
-- position isn't set yet, the player stands at an edge between pieces of the map, or N doesn't put the player on
-- their map position
local function GetCurrentMapScale()
    if ZO_WorldMap_IsWorldMapShowing() then
        return nil
    end
    local mapX, mapY, _, isShown, isSymbolic = GetMapPlayerPosition("player")
    if not isShown or isSymbolic then
        return nil
    end

    local zoneId, x, y, z = GetUnitRawWorldPosition("player")
    local scale, baseX, baseY = MeasureScale(GetNormalizedWorldPosition, zoneId, x, y, z)
    if scale == nil then
        return nil
    end
    local dx, dy = baseX - mapX, baseY - mapY
    if math.sqrt(dx * dx + dy * dy) / scale > POSITION_TOLERANCE then
        return nil
    end

    local straight = MeasureScale(GetRawNormalizedWorldPosition, zoneId, x, y, z)
    if straight ~= nil and math.abs(straight / scale - 1) <= RN_AGREES then
        return straight, "RN"
    end
    return scale, "N"
end

MapRadarApiMapScale = {
    GetCurrentMapScale = GetCurrentMapScale
}
