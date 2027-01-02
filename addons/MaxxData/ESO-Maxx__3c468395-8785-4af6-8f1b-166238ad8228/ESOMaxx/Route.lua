-- Routes. On a map you plan up to ten routes, each a Start, up to 23 Middle points and an End, marked where you stand or at your
-- personal waypoint. A route belongs to the map it was marked on and is only copied coordinates: it never follows the waypoint and
-- never tracks your progress. On that map's world map the routes can be drawn as lines and flares with an X/Y label on each point; on
-- the compass, points near you show as cues that grow more solid as you get closer, with the aimed-at point's name and distance as text.
-- Distances come from a point's saved world position when it was marked where you stand, or from a per-map scale that is learned
-- while you move (see Calibrate), so a point marked at your waypoint can have a distance too.

local UPDATE_NAME = "ESOMaxxRoute"
local MAP_UPDATE_NAME = "ESOMaxxRouteMap"
local MAP_SIZE_WATCH_NAME = "ESOMaxxRouteMapSize"
local MAP_SETTLE_MS = 150
local SAMPLE_NAME = "ESOMaxxRouteScale"
local UPDATE_MS = 100
local MAP_UPDATE_MS = 50
local SAMPLE_MS = 500
local COMPASS_FIELD_OF_VIEW = math.pi * 0.6
local AIM_TOLERANCE = math.rad(10)
local TEXT_OFFSET = 280
local FADE_FLOOR = 0.25
local NEAREST_SCALE = 1.4
local CIRCLE_POINTS = 64
local MIN_SPAN = 0.005
local TOLERANCE = 3000
local MAX_CUES = 25
local MAX_NAME_BYTES = 32

local COLOR_PARTS = { "Red", "Green", "Blue", "Alpha" }
local COLOR_SETS = {
	{ name = "Line", default = { 0, 1, 1, 1 } },
	{ name = "Start", default = { 0, 1, 0, 1 } },
	{ name = "Middle", default = { 1, 1, 0, 1 } },
	{ name = "End", default = { 1, 0, 0, 1 } },
}

-- Each range is { low, high, step, default }.
local ranges = {
	routeLineWidth = { 1, 20, 1, 6 },
	routeFlareSize = { 20, 200, 5, 60 },
	routeFlareTime = { 0.5, 10, 0.25, 1.5 },
	routeLabelSize = { 50, 300, 10, 100 },
	routeCueSize = { 50, 300, 10, 100 },
	routeCueOffset = { -850, 100, 5, -70 },
	routeTextScale = { 50, 200, 10, 150 },
	routeFadeDistance = { 100, 3000, 100, 500 },
	routeCueCount = { 1, 25, 1, 5 },
}

ESOMaxxRoute = {
	RoleNames = { start = "Start", middle = "Middle", finish = "End" },
	MapStyles = { { name = "Lines and flares", value = "both" }, { name = "Lines only", value = "lines" }, { name = "Flares only", value = "flares" } },
	FarModes = { { name = "Fade with distance", value = "fade" }, { name = "Hide beyond fade distance", value = "hide" } },
	TextModes = { { name = "When aimed at a point", value = "aimed" }, { name = "Nearest point", value = "nearest" }, { name = "Off", value = "off" } },
	Motions = { { name = "Grow" }, { name = "Shrink" }, { name = "Static" } },
	Ranges = ranges,
	MaxRoutes = 10, MaxPoints = 25, MaxNameBytes = MAX_NAME_BYTES, CueWarningAbove = 5,
	DefaultImage = "EsoUI/Art/TargetMarkers/Gamepad/Target_Gold_Star.dds",
}
local Route = ESOMaxxRoute

local kinds = { routeEnabled = "boolean", routeUseImageColors = "boolean", routeMapStyle = "mapStyle", routeFlareMotion = "motion", routeFarMode = "farMode", routeTextMode = "textMode", routeCueMarker = "image" }
for key in pairs(ranges) do kinds[key] = "range" end

function Route.ColorKeys(name)
	local keys = {}
	for index, part in ipairs(COLOR_PARTS) do keys[index] = "route" .. name .. part end
	return keys
end
for _, set in ipairs(COLOR_SETS) do
	for _, key in ipairs(Route.ColorKeys(set.name)) do kinds[key] = "color" end
end

function Route.Defaults()
	local defaults = { routeEnabled = false, routeUseImageColors = false, routeMapStyle = "both", routeFlareMotion = "Grow", routeFarMode = "fade", routeTextMode = "aimed", routeCueMarker = Route.DefaultImage }
	for key, range in pairs(ranges) do defaults[key] = range[4] end
	for _, set in ipairs(COLOR_SETS) do
		for index, key in ipairs(Route.ColorKeys(set.name)) do defaults[key] = set.default[index] end
	end
	return defaults
end

function Route.IsKey(key) return kinds[key] ~= nil end

local function Fail(message)
	error("ESO Maxx route: " .. message, 0)
end

local function IsFinite(value)
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function IsInteger(value)
	return IsFinite(value) and value == math.floor(value)
end

local function OnStep(value, low, step)
	local steps = (value - low) / step
	return math.abs(steps - math.floor(steps + 0.5)) <= 0.00001
end

local function InChoices(choices, value)
	for _, choice in ipairs(choices) do
		if choice.value == value or (choice.value == nil and choice.name == value) then return true end
	end
	return false
end

function Route.Validate(key, value)
	local kind = kinds[key]
	if kind == "boolean" then
		if type(value) ~= "boolean" then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif kind == "mapStyle" then
		if not InChoices(Route.MapStyles, value) then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif kind == "farMode" then
		if not InChoices(Route.FarModes, value) then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif kind == "textMode" then
		if not InChoices(Route.TextModes, value) then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif kind == "motion" then
		if not InChoices(Route.Motions, value) then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif kind == "image" then
		if type(value) ~= "string" or value == "" then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif kind == "range" then
		local range = ranges[key]
		if not IsFinite(value) or value < range[1] or value > range[2] or not OnStep(value, range[1], range[3]) then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif kind == "color" then
		if not IsFinite(value) or value < 0 or value > 1 then Fail("invalid " .. key .. ": " .. tostring(value)) end
	end
end

-- Saved routes: routes[mapId][number] = { active = boolean, points = { { x, y [, zoneId, wx, wz] }, ... } }.
local function ValidatePoint(label, point)
	if type(point) ~= "table" then Fail("invalid route point " .. label) end
	for _, field in ipairs({ "x", "y" }) do
		if not IsFinite(point[field]) or point[field] < 0 or point[field] > 1 then Fail("invalid " .. field .. " for route point " .. label) end
	end
	if point.zoneId ~= nil or point.wx ~= nil or point.wz ~= nil then
		if not IsFinite(point.zoneId) or not IsFinite(point.wx) or not IsFinite(point.wz) then Fail("invalid world position for route point " .. label) end
	end
end

function Route.ValidateRoutes(routes)
	if type(routes) ~= "table" then Fail("invalid routes") end
	for mapId, onMap in pairs(routes) do
		if not IsInteger(mapId) or mapId <= 0 then Fail("invalid route map: " .. tostring(mapId)) end
		if type(onMap) ~= "table" then Fail("invalid routes for map " .. mapId) end
		for number, route in pairs(onMap) do
			if not IsInteger(number) or number < 1 or number > Route.MaxRoutes then Fail("invalid route number " .. tostring(number) .. " on map " .. mapId) end
			local where = "route " .. number .. " on map " .. mapId
			if type(route) ~= "table" or type(route.active) ~= "boolean" or type(route.points) ~= "table" then Fail("invalid " .. where) end
			if route.name ~= nil and (type(route.name) ~= "string" or route.name == "" or #route.name > MAX_NAME_BYTES) then Fail("invalid name for " .. where) end
			local count, seen = #route.points, 0
			for _ in pairs(route.points) do seen = seen + 1 end
			if seen ~= count or count > Route.MaxPoints then Fail("invalid points for " .. where) end
			for index, point in ipairs(route.points) do ValidatePoint(index .. " of " .. where, point) end
		end
	end
end

local SCALE_FIELDS = { "zoneId", "x1", "wx1", "x2", "wx2", "y1", "wz1", "y2", "wz2" }
function Route.ValidateScales(scales)
	if type(scales) ~= "table" then Fail("invalid routeScale") end
	for mapId, scale in pairs(scales) do
		if not IsInteger(mapId) or mapId <= 0 or type(scale) ~= "table" then Fail("invalid route scale for map " .. tostring(mapId)) end
		for _, field in ipairs(SCALE_FIELDS) do
			if not IsFinite(scale[field]) then Fail("invalid route scale for map " .. mapId) end
		end
		if scale.x1 < 0 or scale.x2 > 1 or scale.x1 > scale.x2 or scale.y1 < 0 or scale.y2 > 1 or scale.y1 > scale.y2 then Fail("invalid route scale for map " .. mapId) end
	end
end

-- Creates what a version needs on load, drops settings that no longer exist and turns the three points of the 1.3.0 Route Test into Route 1.
function Route.Migrate(saved)
	if saved.routes == nil then saved.routes = {} end
	if saved.routeScale == nil then saved.routeScale = {} end
	saved.routeShow, saved.routeArrival = nil, nil
	local legacy = saved.routePoints
	saved.routePoints = nil
	if type(legacy) ~= "table" then return end
	for _, key in ipairs({ "start", "middle", "finish" }) do
		local old = legacy[key]
		if old ~= nil then
			if type(old) ~= "table" or not IsInteger(old.mapId) or old.mapId <= 0 then Fail("invalid route point " .. key) end
			local onMap = saved.routes[old.mapId]
			if not onMap then onMap = {} saved.routes[old.mapId] = onMap end
			local route = onMap[1]
			if not route then route = { active = true, points = {} } onMap[1] = route end
			if #route.points < Route.MaxPoints then
				route.points[#route.points + 1] = { x = old.x, y = old.y, zoneId = old.zoneId, wx = old.wx, wz = old.wz }
			end
		end
	end
end

function Route.Role(index, count)
	if index == 1 then return "start" end
	if index == count then return "finish" end
	return "middle"
end

local function RouteAt(settings, mapId, number)
	local onMap = settings.routes and settings.routes[mapId]
	return onMap and onMap[number] or nil
end

local function Ensure(settings, mapId, number)
	if not settings.routes then settings.routes = {} end
	local onMap = settings.routes[mapId]
	if not onMap then onMap = {} settings.routes[mapId] = onMap end
	local route = onMap[number]
	if not route then route = { active = true, points = {} } onMap[number] = route end
	return route
end

local function Prune(settings, mapId, number)
	local onMap = settings.routes and settings.routes[mapId]
	if not onMap then return end
	local route = onMap[number]
	if route and route.active and #route.points == 0 and not route.name then onMap[number] = nil end
	if next(onMap) == nil then settings.routes[mapId] = nil end
end

function Route.Points(settings, mapId, number)
	local route = RouteAt(settings, mapId, number)
	return route and route.points or {}
end

function Route.IsActive(settings, mapId, number)
	local route = RouteAt(settings, mapId, number)
	return route == nil or route.active
end

function Route.SetActive(settings, mapId, number, active)
	if not IsInteger(number) or number < 1 or number > Route.MaxRoutes or type(active) ~= "boolean" then return false end
	local route = Ensure(settings, mapId, number)
	route.active = active
	Prune(settings, mapId, number)
	return true
end

function Route.CurrentMap()
	if type(GetCurrentMapId) ~= "function" then return nil end
	local mapId = GetCurrentMapId()
	if not IsInteger(mapId) or mapId <= 0 then return nil end
	return mapId
end

function Route.MapName(mapId)
	if type(GetMapNameById) == "function" then
		local name = GetMapNameById(mapId)
		if type(name) == "string" and name ~= "" then return name end
	end
	return nil
end

-- The name a route shows: the one you gave it, or "Route 3".
function Route.NameOf(settings, mapId, number)
	local route = mapId and RouteAt(settings, mapId, number)
	return route and route.name or ("Route " .. number)
end

function Route.CleanName(text)
	if type(text) ~= "string" then return "" end
	text = text:gsub("|", ""):gsub("%c", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	if #text > MAX_NAME_BYTES then
		text = text:sub(1, MAX_NAME_BYTES):gsub("[\192-\255][\128-\191]*$", ""):gsub(" $", "")
	end
	return text
end

-- Renames a route on a map. Blank text, or the route's own default name, gives it back its default. Names on one map must differ, ignoring capitals.
function Route.SetName(settings, mapId, number, text)
	if not mapId or not IsInteger(number) or number < 1 or number > Route.MaxRoutes then return false, "the map is unavailable" end
	local name = Route.CleanName(text)
	if name == "" or name:lower() == ("route " .. number) then
		local route = RouteAt(settings, mapId, number)
		if route then route.name = nil Prune(settings, mapId, number) end
		return true, "Route " .. number .. " now uses its default name"
	end
	for other = 1, Route.MaxRoutes do
		if other ~= number and Route.NameOf(settings, mapId, other):lower() == name:lower() then
			return false, "another route on this map is already named " .. Route.NameOf(settings, mapId, other)
		end
	end
	Ensure(settings, mapId, number).name = name
	return true, "Route " .. number .. " is now named " .. name
end

-- The choices of the route selector, using each route's name on the map.
function Route.RouteItems(settings, mapId)
	local items = {}
	for number = 1, Route.MaxRoutes do items[number] = { name = Route.NameOf(settings, mapId, number) } end
	return items
end

function Route.RouteIndex(settings, mapId, name)
	for number, item in ipairs(Route.RouteItems(settings, mapId)) do
		if item.name == name then return number end
	end
	return nil
end

-- A summary line for a route on a map.
function Route.Summary(settings, mapId, number)
	local label = Route.NameOf(settings, mapId, number)
	if not mapId then return label .. ": map unavailable" end
	local route = RouteAt(settings, mapId, number)
	if not route or #route.points == 0 then return label .. ": no points" .. (route and not route.active and ", hidden" or "") end
	return label .. ": " .. #route.points .. (#route.points == 1 and " point" or " points") .. (route.active and ", shown" or ", hidden")
end

-- The choices of the point selector: "3/7 Middle".
function Route.PointItems(settings, mapId, number)
	local points = mapId and Route.Points(settings, mapId, number) or {}
	if #points == 0 then return { { name = "No points" } } end
	local items = {}
	for index = 1, #points do
		items[index] = { name = index .. "/" .. #points .. " " .. Route.RoleNames[Route.Role(index, #points)] }
	end
	return items
end

function Route.PointIndex(settings, mapId, number, name)
	for index, item in ipairs(Route.PointItems(settings, mapId, number)) do
		if item.name == name then return index end
	end
	return nil
end

-- The learned scale between a map's 0 to 1 coordinates and world centimeters. It keeps the lowest and highest sample on each axis, and
-- starts over when a new sample is not where the scale says it should be (for example after the game's maps change).
function Route.Fit(scale)
	local sx, sz
	if scale.x2 - scale.x1 >= MIN_SPAN then sx = (scale.wx2 - scale.wx1) / (scale.x2 - scale.x1) end
	if scale.y2 - scale.y1 >= MIN_SPAN then sz = (scale.wz2 - scale.wz1) / (scale.y2 - scale.y1) end
	if sx == 0 then sx = nil end
	if sz == 0 then sz = nil end
	return sx, sz
end

local function NewScale(zoneId, nx, ny, wx, wz)
	return { zoneId = zoneId, x1 = nx, wx1 = wx, x2 = nx, wx2 = wx, y1 = ny, wz1 = wz, y2 = ny, wz2 = wz }
end

function Route.Calibrate(scales, mapId, zoneId, nx, ny, wx, wz)
	if type(scales) ~= "table" or not IsInteger(mapId) or mapId <= 0 then return false end
	for _, value in ipairs({ zoneId, nx, ny, wx, wz }) do
		if not IsFinite(value) then return false end
	end
	if nx < 0 or nx > 1 or ny < 0 or ny > 1 then return false end
	local scale = scales[mapId]
	if not scale or scale.zoneId ~= zoneId then
		scales[mapId] = NewScale(zoneId, nx, ny, wx, wz)
		return true
	end
	local sx, sz = Route.Fit(scale)
	if (sx and math.abs(scale.wx1 + (nx - scale.x1) * sx - wx) > TOLERANCE) or (sz and math.abs(scale.wz1 + (ny - scale.y1) * sz - wz) > TOLERANCE) then
		scales[mapId] = NewScale(zoneId, nx, ny, wx, wz)
		return true
	end
	local changed = false
	if nx < scale.x1 then scale.x1, scale.wx1, changed = nx, wx, true end
	if nx > scale.x2 then scale.x2, scale.wx2, changed = nx, wx, true end
	if ny < scale.y1 then scale.y1, scale.wz1, changed = ny, wz, true end
	if ny > scale.y2 then scale.y2, scale.wz2, changed = ny, wz, true end
	return changed
end

-- "ready" when both axes have moved far enough to know the scale, "partial" when only one has, "none" otherwise.
function Route.ScaleStatus(settings, mapId)
	local scale = mapId and settings.routeScale and settings.routeScale[mapId]
	if not scale then return "none" end
	local sx, sz = Route.Fit(scale)
	if sx and sz then return "ready" end
	if sx or sz then return "partial" end
	return "none"
end

function Route.ScaleText(settings, mapId)
	local status = Route.ScaleStatus(settings, mapId)
	if status == "ready" then return "Distance calibration: ready on this map" end
	if status == "partial" then return "Distance calibration: keep moving in another direction" end
	return "Distance calibration: walk a short way on this map"
end

-- Reads where you are, in map and world coordinates, to learn the scale. Does nothing when either is unavailable.
function Route.Sample(settings)
	for _, name in ipairs({ "DoesCurrentMapMatchMapForPlayerLocation", "GetMapPlayerPosition", "GetCurrentMapId", "GetUnitWorldPosition" }) do
		if type(_G[name]) ~= "function" then return false end
	end
	if not DoesCurrentMapMatchMapForPlayerLocation() then return false end
	local nx, ny, _, shown, symbolic = GetMapPlayerPosition("player")
	if not shown or symbolic then return false end
	local zoneId, wx, _, wz = GetUnitWorldPosition("player")
	return Route.Calibrate(settings.routeScale, GetCurrentMapId(), zoneId, nx, ny, wx, wz)
end

-- World positions are in centimeters; a point without one gets its distance from the learned scale.
function Route.Distance(point, zoneId, wx, wz)
	if not point.wx or not IsFinite(zoneId) or zoneId ~= point.zoneId or not IsFinite(wx) or not IsFinite(wz) then return nil end
	local dx, dz = wx - point.wx, wz - point.wz
	return math.sqrt(dx * dx + dz * dz) / 100
end

function Route.PointDistance(settings, mapId, point, px, py, zoneId, wx, wz)
	local exact = Route.Distance(point, zoneId, wx, wz)
	if exact then return exact end
	local scale = settings.routeScale and settings.routeScale[mapId]
	if not scale or scale.zoneId ~= zoneId then return nil end
	local sx, sz = Route.Fit(scale)
	if not sx or not sz then return nil end
	local dx, dz = (point.x - px) * sx, (point.y - py) * sz
	return math.sqrt(dx * dx + dz * dz) / 100
end

-- Whole meters below 1000 m; from 1000 m, kilometers with one decimal.
function Route.FormatDistance(meters)
	local whole = math.floor(meters + 0.5)
	if whole < 1000 then return string.format("%d m", whole) end
	local tenths = math.floor(whole / 100 + 0.5)
	return string.format("%d.%d km", math.floor(tenths / 10), tenths % 10)
end

-- Opacity of a point's cue: 1 at your position, falling to a floor at the fade distance. Beyond it, "hide" returns nil.
function Route.Alpha(settings, meters)
	if meters == nil then return 1 end
	local limit = settings.routeFadeDistance
	if settings.routeFarMode == "hide" and meters > limit then return nil end
	return 1 - (1 - FADE_FLOOR) * math.min(1, meters / limit)
end

function Route.RoleColor(settings, role)
	local keys = Route.ColorKeys(role == "finish" and "End" or role == "start" and "Start" or "Middle")
	return settings[keys[1]], settings[keys[2]], settings[keys[3]], settings[keys[4]]
end

-- All points of the shown routes on a map, in route and point order.
function Route.Entries(settings, mapId)
	local list = {}
	local onMap = settings.routes and settings.routes[mapId]
	if not onMap then return list end
	for number = 1, Route.MaxRoutes do
		local route = onMap[number]
		if route and route.active then
			local count = #route.points
			for index, point in ipairs(route.points) do
				list[#list + 1] = { number = number, name = route.name, index = index, count = count, role = Route.Role(index, count), point = point }
			end
		end
	end
	return list
end

-- Orders by distance on the map when both are known, so a point whose meters are unknown is not treated as infinitely far away.
function Route.Nearer(a, b)
	local da, db
	if a.mapDistance and b.mapDistance then
		da, db = a.mapDistance, b.mapDistance
	else
		da, db = a.meters or math.huge, b.meters or math.huge
	end
	if da ~= db then return da < db end
	if a.number ~= b.number then return a.number < b.number end
	return a.index < b.index
end

function Route.Describe(entry)
	local name = string.format("%s: %d/%d", entry.name or ("Route " .. entry.number), entry.index, entry.count)
	if entry.meters then return name .. ", " .. Route.FormatDistance(entry.meters) end
	return name .. ", distance unavailable"
end

-- The same compass math as the personal waypoint cue (Waypoint.lua keeps its copy local): the angle to the target, relative to the
-- camera heading, mapped across the compass width.
function Route.AimAngle(x, y, px, py, heading)
	return (math.atan2(x - px, py - y) + heading + math.pi) % (2 * math.pi) - math.pi
end

-- The point the Route text describes: the nearest, the one closest to straight ahead within the aim tolerance, or none.
function Route.TextEntry(settings, candidates, px, py, heading)
	if settings.routeTextMode == "off" or #candidates == 0 then return nil end
	if settings.routeTextMode == "nearest" then return candidates[1] end
	local best, bestAngle
	for _, entry in ipairs(candidates) do
		local angle = math.abs(Route.AimAngle(entry.point.x, entry.point.y, px, py, heading))
		if angle <= AIM_TOLERANCE and (not bestAngle or angle < bestAngle) then best, bestAngle = entry, angle end
	end
	return best
end

function Route.CompassOffset(x, y, px, py, heading, width, size)
	local angle = Route.AimAngle(x, y, px, py, heading)
	local position = math.max(-1, math.min(1, angle / (COMPASS_FIELD_OF_VIEW / 2)))
	local inset = 44.8 * size / 100
	return position * math.max(0, width / 2 - inset)
end

function Route.CapturePlayer()
	for _, name in ipairs({ "DoesCurrentMapMatchMapForPlayerLocation", "GetMapPlayerPosition", "GetCurrentMapId" }) do
		if type(_G[name]) ~= "function" then return nil, "required API unavailable: " .. name end
	end
	if not DoesCurrentMapMatchMapForPlayerLocation() then return nil, "the current map is not the map you are standing on" end
	local x, y, _, shown, symbolic = GetMapPlayerPosition("player")
	if not shown or symbolic then return nil, "your position is not shown on this map" end
	if not IsFinite(x) or not IsFinite(y) or x < 0 or x > 1 or y < 0 or y > 1 then return nil, "your position is outside the map" end
	local mapId = GetCurrentMapId()
	if not IsFinite(mapId) or mapId <= 0 then return nil, "the map is unavailable" end
	local point = { x = x, y = y }
	if type(GetUnitWorldPosition) == "function" then
		local zoneId, wx, _, wz = GetUnitWorldPosition("player")
		if IsFinite(zoneId) and IsFinite(wx) and IsFinite(wz) then point.zoneId, point.wx, point.wz = zoneId, wx, wz end
	end
	return point, mapId
end

function Route.CaptureWaypoint()
	for _, name in ipairs({ "GetMapPlayerWaypoint", "GetCurrentMapId" }) do
		if type(_G[name]) ~= "function" then return nil, "required API unavailable: " .. name end
	end
	local x, y = GetMapPlayerWaypoint()
	if not IsFinite(x) or not IsFinite(y) or (x == 0 and y == 0) then return nil, "you have no personal waypoint on this map" end
	if x < 0 or x > 1 or y < 0 or y > 1 then return nil, "your personal waypoint is outside the map" end
	local mapId = GetCurrentMapId()
	if not IsFinite(mapId) or mapId <= 0 then return nil, "the map is unavailable" end
	return { x = x, y = y }, mapId
end

local function Capture(source)
	if source == "waypoint" then return Route.CaptureWaypoint() end
	return Route.CapturePlayer()
end

local SOURCE_NAMES = { player = "your position", waypoint = "your personal waypoint" }

local function CheckNumber(number)
	return IsInteger(number) and number >= 1 and number <= Route.MaxRoutes
end

local function Learn(settings, mapId, point)
	if point.wx and settings.routeScale then Route.Calibrate(settings.routeScale, mapId, point.zoneId, point.x, point.y, point.wx, point.wz) end
end

-- Adds a point after the given point (at the end when after is nil). Returns true, a message and the new point's place, or false and why not.
function Route.Add(settings, number, after, source)
	if not CheckNumber(number) then return false, "unknown route" end
	local point, mapId = Capture(source)
	if not point then return false, mapId end
	local route = Ensure(settings, mapId, number)
	local count = #route.points
	if count >= Route.MaxPoints then
		Prune(settings, mapId, number)
		return false, "a route holds up to " .. Route.MaxPoints .. " points: a Start, " .. Route.MaxPoints - 2 .. " Middle points and an End"
	end
	local place = math.max(0, math.min(count, IsFinite(after) and after or count)) + 1
	table.insert(route.points, place, point)
	Learn(settings, mapId, point)
	return true, string.format("%s: point %d of %d added at %s", Route.NameOf(settings, mapId, number), place, count + 1, SOURCE_NAMES[source] or SOURCE_NAMES.player), place
end

function Route.Replace(settings, number, index, source)
	if not CheckNumber(number) then return false, "unknown route" end
	local point, mapId = Capture(source)
	if not point then return false, mapId end
	local route = RouteAt(settings, mapId, number)
	if not route or not route.points[index] then return false, Route.NameOf(settings, mapId, number) .. " has no selected point on this map" end
	route.points[index] = point
	Learn(settings, mapId, point)
	return true, string.format("%s: point %d of %d now at %s", Route.NameOf(settings, mapId, number), index, #route.points, SOURCE_NAMES[source] or SOURCE_NAMES.player), index
end

function Route.Move(settings, mapId, number, index, delta)
	local route = mapId and CheckNumber(number) and RouteAt(settings, mapId, number)
	if not route or not route.points[index] then return false, "there is no selected point on this map" end
	local target = index + delta
	if target < 1 then return false, "that point is already first" end
	if target > #route.points then return false, "that point is already last" end
	route.points[index], route.points[target] = route.points[target], route.points[index]
	return true, string.format("%s: point moved to %d of %d", Route.NameOf(settings, mapId, number), target, #route.points), target
end

function Route.Remove(settings, mapId, number, index)
	local route = mapId and CheckNumber(number) and RouteAt(settings, mapId, number)
	if not route or not route.points[index] then return false, "there is no selected point on this map" end
	table.remove(route.points, index)
	local count = #route.points
	Prune(settings, mapId, number)
	return true, string.format("%s: point removed, %d left", Route.NameOf(settings, mapId, number), count), math.max(1, math.min(index, count))
end

function Route.Clear(settings, mapId, number)
	local route = mapId and CheckNumber(number) and RouteAt(settings, mapId, number)
	if not route then return false, (CheckNumber(number) and Route.NameOf(settings, mapId, number) or ("Route " .. tostring(number))) .. " has nothing on this map" end
	local name = Route.NameOf(settings, mapId, number)
	settings.routes[mapId][number] = route.name and { active = true, points = {}, name = route.name } or nil
	if next(settings.routes[mapId]) == nil then settings.routes[mapId] = nil end
	return true, name .. " cleared"
end

-- Draws the shown routes on the world map. Every control is a pooled child of one layer that fills ESO's map container, and
-- positions are the 0 to 1 coordinate times the layer's size, so they follow zoom and panning.
local function InitializeMap(getSettings)
	for _, name in ipairs({ "CT_CONTROL", "CT_LINE", "CT_LABEL", "CT_POLYGON", "TOPLEFT", "BOTTOMRIGHT", "CENTER", "BOTTOM", "TEXT_ALIGN_CENTER",
		"POLYGON_BORDER_DIRECTION_IN", "POLYGON_POINT_LAYOUT_COUNTER_CLOCKWISE" }) do
		if not _G[name] then return nil, "required constant unavailable: " .. name end
	end
	local container = ZO_WorldMapContainer
	if not container or type(container.GetWidth) ~= "function" then return nil, "the world map container is unavailable" end
	if not CALLBACK_MANAGER or type(CALLBACK_MANAGER.RegisterCallback) ~= "function" then return nil, "CALLBACK_MANAGER is unavailable" end
	if type(GetCurrentMapId) ~= "function" or type(GetFrameTimeMilliseconds) ~= "function" then return nil, "required map API is unavailable" end

	local layer = WINDOW_MANAGER:CreateControl(nil, container, CT_CONTROL)
	layer:SetHidden(false)
	layer:SetMouseEnabled(false)
	layer:SetKeyboardEnabled(false)
	layer:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)
	layer:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, 0, 0)

	local lines, flares, labels = {}, {}, {}
	local flareUsed = 0
	local shown, animating, watching = false, false, false
	local drawnWidth, drawnHeight
	local seenWidth, seenHeight, changedAt, settling
	-- ESO resizes the map container to zoom and places its own pins from these same numbers, so they are never behind the layer's own size.
	local function MapSize()
		if type(ZO_WorldMap_GetMapDimensions) == "function" then
			local width, height = ZO_WorldMap_GetMapDimensions()
			if IsFinite(width) and IsFinite(height) and width > 0 and height > 0 then return width, height end
		end
		return layer:GetWidth(), layer:GetHeight()
	end

	local function Line()
		local line = WINDOW_MANAGER:CreateControl(nil, layer, CT_LINE)
		line:SetMouseEnabled(false)
		line:SetKeyboardEnabled(false)
		return line
	end
	local function Flare()
		local ring = WINDOW_MANAGER:CreateControl(nil, layer, CT_POLYGON)
		ring:SetMouseEnabled(false)
		ring:SetKeyboardEnabled(false)
		ring:SetCenterColor(0, 0, 0, 0)
		ring:SetBorderTexture("EsoUI\\Art\\MapPins\\PolygonPinBorder.dds")
		ring:SetBorderDirection(POLYGON_BORDER_DIRECTION_IN)
		ring:SetPointLayout(POLYGON_POINT_LAYOUT_COUNTER_CLOCKWISE)
		ring:SetSmoothingEnabled(true)
		for index = 0, CIRCLE_POINTS - 1 do
			local angle = index * 2 * math.pi / CIRCLE_POINTS
			ring:AddPoint(0.5 + 0.5 * math.cos(angle), 0.5 - 0.5 * math.sin(angle))
		end
		return ring
	end
	local function Label()
		local label = WINDOW_MANAGER:CreateControl(nil, layer, CT_LABEL)
		label:SetMouseEnabled(false)
		label:SetKeyboardEnabled(false)
		label:SetFont("ZoFontGamepadBold34")
		label:SetDimensions(160, 44)
		label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
		return label
	end
	local function Take(pool, create, index)
		local control = pool[index]
		if not control then control = create() pool[index] = control end
		return control
	end
	local function HideFrom(pool, first)
		for index = first, #pool do pool[index]:SetHidden(true) end
	end

	local function Animate()
		local settings = getSettings()
		local size, motion = settings.routeFlareSize, settings.routeFlareMotion
		local duration = settings.routeFlareTime * 1000
		local progress = (GetFrameTimeMilliseconds() % duration) / duration
		local fraction, opacity = 1, 1
		if motion ~= "Static" then
			fraction = motion == "Grow" and progress or 1 - progress
			opacity = math.min(1, (1 - progress) / 0.15)
		end
		local current = size * (0.5 + 0.5 * fraction)
		for index = 1, flareUsed do
			flares[index]:SetDimensions(current, current)
			flares[index]:SetAlpha(opacity)
		end
	end

	local function SyncAnimation()
		local settings = getSettings()
		local want = shown and flareUsed > 0 and settings.routeFlareMotion ~= "Static"
		if want and not animating then
			animating = true
			EVENT_MANAGER:RegisterForUpdate(MAP_UPDATE_NAME, MAP_UPDATE_MS, Animate)
		elseif not want and animating then
			animating = false
			EVENT_MANAGER:UnregisterForUpdate(MAP_UPDATE_NAME)
		end
	end

	local function Hide()
		HideFrom(lines, 1)
		HideFrom(flares, 1)
		HideFrom(labels, 1)
		flareUsed = 0
		drawnWidth, drawnHeight = nil, nil
	end

	local Refresh
	-- While the map is zooming its size changes every frame and a redraw would always be behind, so the route is hidden until the size has held still.
	local function WatchSize()
		local width, height = MapSize()
		local now = GetFrameTimeMilliseconds()
		if width ~= seenWidth or height ~= seenHeight then
			seenWidth, seenHeight, changedAt = width, height, now
			if not settling then
				settling = true
				Hide()
			end
		elseif settling then
			if now - changedAt >= MAP_SETTLE_MS then
				settling = false
				Refresh()
			end
		elseif drawnWidth == nil then
			Refresh()
		end
	end
	local function SyncWatch(want)
		if want and not watching then
			watching = true
			EVENT_MANAGER:RegisterForUpdate(MAP_SIZE_WATCH_NAME, 0, WatchSize)
		elseif not want and watching then
			watching = false
			EVENT_MANAGER:UnregisterForUpdate(MAP_SIZE_WATCH_NAME)
		end
	end

	function Refresh()
		local settings = getSettings()
		if not shown or not settings.enabled or not settings.routeEnabled then
			Hide()
			settling, seenWidth, seenHeight = false, nil, nil
			SyncWatch(false)
			SyncAnimation()
			return
		end
		SyncWatch(true)
		local width, height = MapSize()
		local mapId = Route.CurrentMap()
		if not IsFinite(width) or not IsFinite(height) or width <= 0 or height <= 0 or not mapId then
			Hide()
			SyncAnimation()
			return
		end
		if settling then
			SyncAnimation()
			return
		end
		seenWidth, seenHeight = width, height
		drawnWidth, drawnHeight = width, height
		local style = settings.routeMapStyle
		local drawLines, drawFlares = style ~= "flares", style ~= "lines"
		local radius = drawFlares and settings.routeFlareSize / 2 or 12
		local usedLines, usedFlares, usedLabels = 0, 0, 0
		local previous
		for _, entry in ipairs(Route.Entries(settings, mapId)) do
			local x, y = entry.point.x * width, entry.point.y * height
			local r, g, b, a = Route.RoleColor(settings, entry.role)
			if drawLines and previous and previous.number == entry.number and (previous.x ~= x or previous.y ~= y) then
				usedLines = usedLines + 1
				local line = Take(lines, Line, usedLines)
				line:SetThickness(settings.routeLineWidth)
				line:SetColor(settings.routeLineRed, settings.routeLineGreen, settings.routeLineBlue, settings.routeLineAlpha)
				line:ClearAnchors()
				line:SetAnchor(TOPLEFT, layer, TOPLEFT, previous.x, previous.y)
				line:SetAnchor(BOTTOMRIGHT, layer, TOPLEFT, x, y)
				line:SetHidden(false)
			end
			if drawFlares then
				usedFlares = usedFlares + 1
				local ring = Take(flares, Flare, usedFlares)
				local thickness = math.max(2, math.floor(settings.routeFlareSize * 0.1))
				ring:SetBorderThickness(thickness, thickness, 1)
				ring:SetBorderColor(r, g, b, a)
				ring:ClearAnchors()
				ring:SetAnchor(CENTER, layer, TOPLEFT, x, y)
				ring:SetHidden(false)
			end
			usedLabels = usedLabels + 1
			local label = Take(labels, Label, usedLabels)
			label:SetText(entry.index .. "/" .. entry.count)
			label:SetColor(r, g, b, math.max(a, 0.5))
			label:SetScale(settings.routeLabelSize / 100)
			label:ClearAnchors()
			label:SetAnchor(BOTTOM, layer, TOPLEFT, x, y - radius)
			label:SetHidden(false)
			previous = { number = entry.number, x = x, y = y }
		end
		HideFrom(lines, usedLines + 1)
		HideFrom(flares, usedFlares + 1)
		HideFrom(labels, usedLabels + 1)
		flareUsed = usedFlares
		if flareUsed > 0 then Animate() end
		SyncAnimation()
	end

	layer:SetHandler("OnEffectivelyShown", function() shown = true Refresh() end)
	layer:SetHandler("OnEffectivelyHidden", function() shown = false Refresh() end)
	layer:SetHandler("OnResized", function() if shown then Refresh() end end)
	CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", function() if shown then Refresh() end end)
	return Refresh
end

-- Shows compass cues toward the nearest points of the shown routes on the map you are standing on, plus text for the point you aim at (or the nearest, or none, by the Route text setting).
local function InitializeCompass(getSettings)
	local compass = COMPASS and COMPASS.container
	local reticle = ZO_ReticleContainer
	if not compass or not CT_CONTROL or not CT_TEXTURE or not CT_LABEL or not CENTER or not TOP or not BOTTOM or not TEXT_ALIGN_CENTER then
		return nil, "required compass control or constants are unavailable"
	elseif not reticle or type(reticle.IsControlHidden) ~= "function" or type(compass.GetWidth) ~= "function" then
		return nil, "required reticle or compass control is unavailable"
	end
	for _, name in ipairs({ "GetMapPlayerPosition", "GetPlayerCameraHeading", "DoesCurrentMapMatchMapForPlayerLocation", "GetCurrentMapId" }) do
		if type(_G[name]) ~= "function" then return nil, "required API unavailable: " .. name end
	end

	local container = WINDOW_MANAGER:CreateControl(nil, compass, CT_CONTROL)
	container:SetHidden(true)
	container:SetMouseEnabled(false)
	container:SetKeyboardEnabled(false)
	container:SetInheritAlpha(true)
	container:SetInheritScale(true)
	container:SetDimensions(1, 1)
	container:SetAnchor(CENTER, compass, CENTER, 0, 0)

	local cues, cueTextures = {}, {}
	local function Cue(index)
		local cue = cues[index]
		if not cue then
			cue = WINDOW_MANAGER:CreateControl(nil, container, CT_TEXTURE)
			cue:SetMouseEnabled(false)
			cue:SetKeyboardEnabled(false)
			cue:SetDimensions(64, 64)
			cue:SetHidden(true)
			cues[index] = cue
		end
		local texture = getSettings().routeCueMarker
		if cueTextures[index] ~= texture then
			cue:SetTexture(texture)
			cueTextures[index] = texture
		end
		return cue
	end
	local label = WINDOW_MANAGER:CreateControl(nil, container, CT_LABEL)
	label:SetMouseEnabled(false)
	label:SetKeyboardEnabled(false)
	label:SetFont("ZoFontGamepadBold34")
	label:SetColor(1, 1, 1, 1)
	label:SetDimensions(700, 60)
	label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
	label:SetHidden(true)

	local function Hide()
		for _, cue in ipairs(cues) do cue:SetHidden(true) end
		label:SetHidden(true)
	end

	local function Update()
		Hide()
		local settings = getSettings()
		if reticle:IsControlHidden() or not DoesCurrentMapMatchMapForPlayerLocation() then return end
		local px, py, _, shown, symbolic = GetMapPlayerPosition("player")
		local heading, width = GetPlayerCameraHeading(), compass:GetWidth()
		if not shown or symbolic or not IsFinite(px) or not IsFinite(py) or px < 0 or px > 1 or py < 0 or py > 1
			or not IsFinite(heading) or not IsFinite(width) or width <= 0 then return end
		local mapId = Route.CurrentMap()
		if not mapId then return end
		local entries = Route.Entries(settings, mapId)
		if #entries == 0 then return end
		local zoneId, wx, wz
		if type(GetUnitWorldPosition) == "function" then
			local z, x, _, w = GetUnitWorldPosition("player")
			zoneId, wx, wz = z, x, w
		end
		local candidates = {}
		for _, entry in ipairs(entries) do
			entry.meters = Route.PointDistance(settings, mapId, entry.point, px, py, zoneId, wx, wz)
			entry.alpha = Route.Alpha(settings, entry.meters)
			entry.mapDistance = math.sqrt((entry.point.x - px) ^ 2 + (entry.point.y - py) ^ 2)
			if entry.alpha and (entry.point.x ~= px or entry.point.y ~= py) then candidates[#candidates + 1] = entry end
		end
		if #candidates == 0 then return end
		table.sort(candidates, Route.Nearer)
		for index = 1, math.min(#candidates, settings.routeCueCount, MAX_CUES) do
			local entry = candidates[index]
			local cue = Cue(index)
			local r, g, b, a = Route.RoleColor(settings, entry.role)
			if settings.routeUseImageColors then r, g, b = 1, 1, 1 end
			cue:SetColor(r, g, b, a * entry.alpha)
			cue:SetScale((index == 1 and NEAREST_SCALE or 1) * settings.routeCueSize / 100)
			cue:ClearAnchors()
			cue:SetAnchor(TOP, compass, BOTTOM, Route.CompassOffset(entry.point.x, entry.point.y, px, py, heading, width, settings.routeCueSize), -settings.routeCueOffset)
			cue:SetHidden(false)
		end
		local described = Route.TextEntry(settings, candidates, px, py, heading)
		if described then
			label:SetText(Route.Describe(described))
			label:SetHidden(false)
		end
	end

	local running = false
	local function Sync()
		local visible = not container:IsControlHidden()
		if visible and not running then
			running = true
			Update()
			EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, UPDATE_MS, Update)
		elseif not visible and running then
			running = false
			EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
			Hide()
		end
	end
	container:SetHandler("OnEffectivelyShown", Sync)
	container:SetHandler("OnEffectivelyHidden", Sync)

	return function(settings)
		label:SetScale(settings.routeTextScale / 100)
		label:ClearAnchors()
		label:SetAnchor(CENTER, reticle, CENTER, 0, TEXT_OFFSET)
		container:SetHidden(not (settings.enabled and settings.routeEnabled))
		Sync()
		if running then Update() end
	end
end

function Route.Initialize(initial)
	local settings = initial
	local function GetSettings() return settings end
	local reported = false
	local mapRefresh, mapReason = InitializeMap(GetSettings)
	local compassUpdate, compassReason = InitializeCompass(GetSettings)
	local sampling = false
	return function(newSettings)
		settings = newSettings
		local active = settings.enabled and settings.routeEnabled
		if active and not reported and (mapReason or compassReason) then
			d("ESO Maxx routes unavailable: " .. (mapReason and ("map drawing: " .. mapReason) or "") .. (mapReason and compassReason and "; " or "") .. (compassReason and ("compass cues: " .. compassReason) or ""))
			reported = true
		end
		if active and not sampling and type(EVENT_MANAGER) == "table" then
			sampling = true
			EVENT_MANAGER:RegisterForUpdate(SAMPLE_NAME, SAMPLE_MS, function() Route.Sample(settings) end)
			Route.Sample(settings)
		elseif not active and sampling then
			sampling = false
			EVENT_MANAGER:UnregisterForUpdate(SAMPLE_NAME)
		end
		if compassUpdate then compassUpdate(settings) end
		if mapRefresh then mapRefresh() end
	end
end
