-- Route test. You mark up to three route points (Start, Middle, End) on a map, either where you stand or at your personal waypoint,
-- and the compass shows a cue toward the next point with its distance as text. A point you marked where you stand also counts as
-- reached when you come within the arrival distance, and the route moves on to the next point. The points are saved with the map they
-- were marked on and show only while you are on that map. Progress is kept in memory only and restarts when the game reloads.

local UPDATE_NAME = "ESOMaxxRoute"
local UPDATE_MS = 50
local COMPASS_FIELD_OF_VIEW = math.pi * 0.6
local TEXT_OFFSET = 280
local COMPLETE_MS = 5000
local CUE_IMAGE = "EsoUI/Art/TargetMarkers/Gamepad/Target_Gold_Star.dds"
local NEXT_SCALE, LATER_SCALE, LATER_ALPHA = 1.4, 0.9, 0.6

ESOMaxxRoute = {
	Slots = { { key = "start", name = "Start" }, { key = "middle", name = "Middle" }, { key = "finish", name = "End" } },
	ShowModes = { { name = "Next point only", value = "next" }, { name = "All remaining points", value = "all" } },
	Sources = { player = "your position", waypoint = "your personal waypoint" },
	MinArrival = 5, MaxArrival = 50, ArrivalStep = 5, DefaultArrival = 15,
	MinSize = 50, MaxSize = 300, SizeStep = 10, DefaultSize = 100,
	MinOffset = -850, MaxOffset = 100, OffsetStep = 5, DefaultOffset = -70,
	MinText = 50, MaxText = 200, TextStep = 10, DefaultText = 150,
}
local Route = ESOMaxxRoute

local slotIndex = {}
for index, slot in ipairs(Route.Slots) do slotIndex[slot.key] = index end

local kinds = {
	routeEnabled = "boolean", routeShow = "show",
	routeArrival = "arrival", routeCueSize = "size", routeCueOffset = "offset", routeTextScale = "text",
}

function Route.Defaults()
	return {
		routeEnabled = false, routeShow = "next", routeArrival = Route.DefaultArrival,
		routeCueSize = Route.DefaultSize, routeCueOffset = Route.DefaultOffset, routeTextScale = Route.DefaultText,
	}
end

function Route.IsKey(key) return kinds[key] ~= nil end

local function Fail(message)
	error("ESO Maxx route: " .. message, 0)
end

local function IsFinite(value)
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function OnStep(value, low, step)
	local steps = (value - low) / step
	return math.abs(steps - math.floor(steps + 0.5)) <= 0.00001
end

local function CheckRange(key, value, low, high, step)
	if not IsFinite(value) or value < low or value > high or not OnStep(value, low, step) then Fail("invalid " .. key .. ": " .. tostring(value)) end
end

function Route.Validate(key, value)
	local kind = kinds[key]
	if kind == "boolean" then
		if type(value) ~= "boolean" then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif kind == "show" then
		for _, mode in ipairs(Route.ShowModes) do
			if mode.value == value then return end
		end
		Fail("invalid " .. key .. ": " .. tostring(value))
	elseif kind == "arrival" then
		CheckRange(key, value, Route.MinArrival, Route.MaxArrival, Route.ArrivalStep)
	elseif kind == "size" then
		CheckRange(key, value, Route.MinSize, Route.MaxSize, Route.SizeStep)
	elseif kind == "offset" then
		CheckRange(key, value, Route.MinOffset, Route.MaxOffset, Route.OffsetStep)
	elseif kind == "text" then
		CheckRange(key, value, Route.MinText, Route.MaxText, Route.TextStep)
	end
end

function Route.ValidatePoint(slot, point)
	if type(point) ~= "table" then Fail("invalid route point " .. tostring(slot)) end
	if not IsFinite(point.mapId) or point.mapId <= 0 or point.mapId ~= math.floor(point.mapId) then Fail("invalid map for route point " .. tostring(slot)) end
	for _, field in ipairs({ "x", "y" }) do
		if not IsFinite(point[field]) or point[field] < 0 or point[field] > 1 then Fail("invalid " .. field .. " for route point " .. tostring(slot)) end
	end
	if not Route.Sources[point.source] then Fail("invalid source for route point " .. tostring(slot)) end
	if point.zoneId ~= nil or point.wx ~= nil or point.wz ~= nil then
		if not IsFinite(point.zoneId) or not IsFinite(point.wx) or not IsFinite(point.wz) then Fail("invalid world position for route point " .. tostring(slot)) end
	end
end

function Route.ValidatePoints(points)
	if type(points) ~= "table" then Fail("invalid routePoints") end
	for slot, point in pairs(points) do
		if not slotIndex[slot] then Fail("unknown route point: " .. tostring(slot)) end
		Route.ValidatePoint(slot, point)
	end
end

-- Progress is the position, among the marked points in route order, of the point being headed to.
local progress = 1
local completeUntil = 0

function Route.Restart()
	progress = 1
	completeUntil = 0
end

function Route.Progress() return progress end

function Route.Ordered(settings)
	local list, points = {}, settings.routePoints or {}
	for _, slot in ipairs(Route.Slots) do
		if points[slot.key] then list[#list + 1] = { slot = slot.key, name = slot.name, point = points[slot.key] } end
	end
	return list
end

-- The same compass math as the personal waypoint cue (Waypoint.lua keeps its copy local): the angle to the target, relative to the
-- camera heading, mapped across the compass width.
function Route.CompassOffset(x, y, px, py, heading, width, size)
	local angle = (math.atan2(x - px, py - y) + heading + math.pi) % (2 * math.pi) - math.pi
	local position = math.max(-1, math.min(1, angle / (COMPASS_FIELD_OF_VIEW / 2)))
	local inset = 44.8 * size / 100
	return position * math.max(0, width / 2 - inset)
end

-- World positions are in centimeters; a point marked at your waypoint has none, so it has no distance.
function Route.Distance(point, zoneId, wx, wz)
	if not point.wx or not IsFinite(zoneId) or zoneId ~= point.zoneId or not IsFinite(wx) or not IsFinite(wz) then return nil end
	local dx, dz = wx - point.wx, wz - point.wz
	return math.sqrt(dx * dx + dz * dz) / 100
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
	local point = { mapId = mapId, x = x, y = y, source = "player" }
	if type(GetUnitWorldPosition) == "function" then
		local zoneId, wx, _, wz = GetUnitWorldPosition("player")
		if IsFinite(zoneId) and IsFinite(wx) and IsFinite(wz) then point.zoneId, point.wx, point.wz = zoneId, wx, wz end
	end
	return point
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
	return { mapId = mapId, x = x, y = y, source = "waypoint" }
end

-- Marks one of the three slots, replacing any point already there. The route restarts from the first point.
function Route.Mark(settings, slot, source)
	if not slotIndex[slot] then return false, "unknown route point" end
	local point, reason
	if source == "waypoint" then point, reason = Route.CaptureWaypoint() else point, reason = Route.CapturePlayer() end
	if not point then return false, reason end
	if not settings.routePoints then settings.routePoints = {} end
	settings.routePoints[slot] = point
	Route.Restart()
	return true, Route.Slots[slotIndex[slot]].name .. " marked at " .. Route.Sources[point.source]
end

function Route.Clear(settings, slot)
	if not slotIndex[slot] then return false end
	if settings.routePoints then settings.routePoints[slot] = nil end
	Route.Restart()
	return true
end

function Route.ClearAll(settings)
	settings.routePoints = {}
	Route.Restart()
end

function Route.Skip(settings)
	local list = Route.Ordered(settings)
	if progress > #list then return false, "there is no next point" end
	progress = progress + 1
	if progress > #list then completeUntil = GetFrameTimeMilliseconds() + COMPLETE_MS end
	return true, list[progress - 1].name .. " skipped"
end

function Route.Status(settings, slot)
	local name = Route.Slots[slotIndex[slot]].name
	local point = settings.routePoints and settings.routePoints[slot]
	if not point then return name .. ": not marked" end
	local where = ""
	if type(GetMapNameById) == "function" then
		local mapName = GetMapNameById(point.mapId)
		if type(mapName) == "string" and mapName ~= "" then where = " on " .. mapName end
	end
	return name .. ": " .. Route.Sources[point.source] .. where
end

function Route.Initialize(initial)
	local settings = initial
	local unavailable
	local compass = COMPASS and COMPASS.container
	local reticle = ZO_ReticleContainer
	if not compass or not CT_CONTROL or not CT_TEXTURE or not CT_LABEL or not CENTER or not TOP or not BOTTOM or not TEXT_ALIGN_CENTER then
		unavailable = "required compass control or constants are unavailable"
	elseif not reticle or type(reticle.IsControlHidden) ~= "function" or type(compass.GetWidth) ~= "function" then
		unavailable = "required reticle or compass control is unavailable"
	else
		for _, name in ipairs({ "GetMapPlayerPosition", "GetPlayerCameraHeading", "DoesCurrentMapMatchMapForPlayerLocation", "GetCurrentMapId", "GetFrameTimeMilliseconds" }) do
			if type(_G[name]) ~= "function" then unavailable = "required API unavailable: " .. name break end
		end
	end
	local reported = false
	if unavailable then
		return function(newSettings)
			settings = newSettings
			if settings.enabled and settings.routeEnabled and not reported then
				d("ESO Maxx route unavailable: " .. unavailable)
				reported = true
			end
		end
	end

	local container = WINDOW_MANAGER:CreateControl(nil, compass, CT_CONTROL)
	container:SetHidden(true)
	container:SetMouseEnabled(false)
	container:SetKeyboardEnabled(false)
	container:SetInheritAlpha(true)
	container:SetInheritScale(true)
	container:SetDimensions(1, 1)
	container:SetAnchor(CENTER, compass, CENTER, 0, 0)

	local cues = {}
	for index = 1, #Route.Slots do
		local cue = WINDOW_MANAGER:CreateControl(nil, container, CT_TEXTURE)
		cue:SetMouseEnabled(false)
		cue:SetKeyboardEnabled(false)
		cue:SetDimensions(64, 64)
		cue:SetTexture(CUE_IMAGE)
		cue:SetHidden(true)
		cues[index] = cue
	end
	local label = WINDOW_MANAGER:CreateControl(nil, container, CT_LABEL)
	label:SetMouseEnabled(false)
	label:SetKeyboardEnabled(false)
	label:SetFont("ZoFontGamepadBold34")
	label:SetColor(1, 1, 1, 1)
	label:SetDimensions(600, 60)
	label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
	label:SetHidden(true)

	local function Hide()
		for _, cue in ipairs(cues) do cue:SetHidden(true) end
		label:SetHidden(true)
	end

	local function Show(text)
		if reticle:IsControlHidden() then return end
		label:SetText(text)
		label:SetHidden(false)
	end

	local function MetersTo(entry, mapId, zoneId, wx, wz)
		if entry.point.mapId ~= mapId then return nil end
		return Route.Distance(entry.point, zoneId, wx, wz)
	end

	local function Update()
		Hide()
		local list = Route.Ordered(settings)
		if #list == 0 then return end
		if progress > #list + 1 then progress = #list + 1 end
		if progress > #list then
			if GetFrameTimeMilliseconds() < completeUntil then Show("Route complete") end
			return
		end
		if not DoesCurrentMapMatchMapForPlayerLocation() then return end
		local px, py, _, shown, symbolic = GetMapPlayerPosition("player")
		local heading, width = GetPlayerCameraHeading(), compass:GetWidth()
		if not shown or symbolic or not IsFinite(px) or not IsFinite(py) or px < 0 or px > 1 or py < 0 or py > 1
			or not IsFinite(heading) or not IsFinite(width) or width <= 0 then return end
		local mapId = GetCurrentMapId()
		local zoneId, wx, wz
		if type(GetUnitWorldPosition) == "function" then
			local z, x, _, w = GetUnitWorldPosition("player")
			zoneId, wx, wz = z, x, w
		end
		local target = list[progress]
		local meters = MetersTo(target, mapId, zoneId, wx, wz)
		if meters and meters <= settings.routeArrival then
			progress = progress + 1
			if progress > #list then
				completeUntil = GetFrameTimeMilliseconds() + COMPLETE_MS
				Show("Route complete")
				return
			end
			target = list[progress]
			meters = MetersTo(target, mapId, zoneId, wx, wz)
		end
		for index = progress, #list do
			local entry = list[index]
			local isNext = index == progress
			if (isNext or settings.routeShow == "all") and entry.point.mapId == mapId and (entry.point.x ~= px or entry.point.y ~= py) then
				local cue = cues[index]
				cue:SetColor(1, 1, 1, isNext and 1 or LATER_ALPHA)
				cue:SetScale((isNext and NEXT_SCALE or LATER_SCALE) * settings.routeCueSize / 100)
				cue:ClearAnchors()
				cue:SetAnchor(TOP, compass, BOTTOM, Route.CompassOffset(entry.point.x, entry.point.y, px, py, heading, width, settings.routeCueSize), -settings.routeCueOffset)
				cue:SetHidden(false)
			end
		end
		if target.point.mapId ~= mapId then
			Show(target.name .. ": on another map")
		elseif meters then
			Show(string.format("%s %d m", target.name, math.floor(meters + 0.5)))
		else
			Show(target.name .. ": distance unavailable")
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

	return function(newSettings)
		settings = newSettings
		label:SetScale(settings.routeTextScale / 100)
		label:ClearAnchors()
		label:SetAnchor(CENTER, reticle, CENTER, 0, TEXT_OFFSET)
		container:SetHidden(not (settings.enabled and settings.routeEnabled))
		Sync()
		if running then Update() end
	end
end
