local ADDON_NAME = "ESOMaxx"
local VERSION = "0.14.0-poc"
local UPDATE_MS = 16
local CIRCLE_POINTS = 64
local COLORS = {
	{ 1, 0, 0, 1 }, -- Red
	{ 1, 0x7F / 255, 0, 1 }, -- Orange
	{ 1, 1, 0, 1 }, -- Yellow
	{ 0, 1, 0, 1 }, -- Green
	{ 0, 0, 1, 1 }, -- Blue
	{ 0x4B / 255, 0, 0x82 / 255, 1 }, -- Indigo
	{ 0x8B / 255, 0, 1, 1 }, -- Violet
}

local initialized = false
local positionedPins = {}
local decorations = {}
local areaDecorations = {}
local mapWaypointDecorations = {}
local visibleDecorations = {}
local visibleCount = 0
local cycleStart
local settings
local updateWaypoint
local waypointAttempted = false

local function EffectEnabled()
	return settings.enabled and settings.questMarkersEnabled and (settings.rainbow or settings.alpha > 0)
end

local function FlarePhase(elapsed, duration, motion)
	local progress = (elapsed % (duration * 1000)) / (duration * 1000)
	if motion == "Static" then return 1, 1 end
	local fraction = motion == "Grow" and progress or 1 - progress
	return fraction, math.min(1, (1 - progress) / 0.15)
end

local function ApplyPhase(decoration, elapsed)
	if decoration.mapWaypoint then
		local fraction, opacity = FlarePhase(elapsed, settings.mapFlareTime, settings.mapWaypointMotion)
		local size = settings.mapFlareMin + (settings.mapFlareMax - settings.mapFlareMin) * fraction
		decoration.ring:SetDimensions(size, size)
		decoration.ring:SetColor(settings.waypointRed, settings.waypointGreen, settings.waypointBlue, 1)
		decoration.ring:SetAlpha(settings.waypointAlpha * opacity)
		return
	end
	local fraction, opacity = FlarePhase(elapsed, settings.questFlareTime, settings.questMotion)
	local offset = (settings.questFlareMax - settings.questFlareMin) * fraction
	local width = decoration.areaWidth and decoration.areaWidth + 2 * settings.stroke or settings.questFlareMin
	local height = decoration.areaHeight and decoration.areaHeight + 2 * settings.stroke or settings.questFlareMin
	decoration.ring:SetDimensions(width + offset, height + offset)
	decoration.ring:SetBorderThickness(settings.stroke, settings.stroke, 1)
	decoration.ring:SetAlpha(opacity)
	if settings.rainbow then
		local colorIndex = math.floor(elapsed / (settings.questFlareTime * 1000)) % #COLORS + 1
		decoration.ring:SetBorderColor(unpack(COLORS[colorIndex]))
	else
		decoration.ring:SetBorderColor(settings.red, settings.green, settings.blue, settings.alpha)
	end
end

local function CurrentElapsed()
	return GetFrameTimeMilliseconds() - cycleStart
end

local function UpdateRings()
	local elapsed = CurrentElapsed()
	for decoration in pairs(visibleDecorations) do
		ApplyPhase(decoration, elapsed)
	end
end

local function SetAnimating(decoration, visible)
	if visible == (visibleDecorations[decoration] == true) then
		return
	end

	if visible then
		if visibleCount == 0 then
			cycleStart = GetFrameTimeMilliseconds()
			EVENT_MANAGER:RegisterForUpdate(ADDON_NAME, UPDATE_MS, UpdateRings)
		end
		visibleDecorations[decoration] = true
		visibleCount = visibleCount + 1
		ApplyPhase(decoration, CurrentElapsed())
	else
		visibleDecorations[decoration] = nil
		visibleCount = visibleCount - 1
		if visibleCount == 0 then
			EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME)
			cycleStart = nil
		end
	end
end

local function Fail(message)
	error("ESO Maxx: " .. message, 0)
end

local function RequireFunction(owner, name, ownerName)
	if not owner or type(owner[name]) ~= "function" then
		Fail("required API unavailable: " .. ownerName .. "." .. name)
	end
end

local function HideDecoration(pin)
	local decoration = decorations[pin]
	if decoration then
		decoration.control:SetHidden(true)
	end
end

local function HideArea(pin)
	local area = areaDecorations[pin]
	if area then
		area.control:SetHidden(true)
		area.control:ClearAnchors()
		if area.control:GetParent() ~= pin:GetControl() then area.control:SetParent(pin:GetControl()) end
	end
end

local function HideMapWaypoint(pin)
	local decoration = mapWaypointDecorations[pin]
	if decoration then decoration.control:SetHidden(true) end
end

local function IsEligible(pin)
	if not positionedPins[pin] or not pin:IsLocationValid() or not pin:IsQuest() or not pin:IsAssisted() then
		return false
	end

	local _, tag = pin:GetPinTypeAndTag()
	if type(tag) ~= "table" then
		HideDecoration(pin)
		HideArea(pin)
		Fail("assisted quest pin has no quest tag table")
	end

	return true
end

local function CreateRing(parent)
	local ring = WINDOW_MANAGER:CreateControl(nil, parent, CT_POLYGON)
	ring:SetMouseEnabled(false)
	ring:SetKeyboardEnabled(false)
	ring:SetInheritAlpha(true)
	ring:SetInheritScale(true)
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

local function TrackVisibility(decoration)
	decoration.control:SetHandler("OnEffectivelyShown", function()
		SetAnimating(decoration, true)
	end)
	decoration.control:SetHandler("OnEffectivelyHidden", function()
		SetAnimating(decoration, false)
	end)
end

local function CreateDecoration(pin)
	local icon = pin:GetControl():GetNamedChild("Background")
	if not icon then
		Fail("quest pin is missing its native Background control")
	end

	-- Parenting to the icon also follows icon-only hiding and alpha animations.
	local control = WINDOW_MANAGER:CreateControl(nil, icon, CT_CONTROL)
	control:SetHidden(true)
	control:SetMouseEnabled(false)
	control:SetKeyboardEnabled(false)
	control:SetInheritAlpha(true)
	control:SetInheritScale(true)
	control:SetDimensions(1, 1)
	control:SetAnchor(CENTER, icon, CENTER, 0, 0)

	local ring = CreateRing(control)
	ring:SetAnchor(CENTER, control, CENTER, 0, 0)
	local decoration = { control = control, icon = icon, ring = ring }
	decorations[pin] = decoration
	TrackVisibility(decoration)
	return decoration
end

local function RefreshDecoration(pin)
	if not EffectEnabled() or not IsEligible(pin) or not pin:ShouldShowPin() then
		HideDecoration(pin)
		return
	end

	local decoration = decorations[pin] or CreateDecoration(pin)
	local icon = decoration.icon
	local tier, layer, level = icon:GetDrawTier(), icon:GetDrawLayer(), icon:GetDrawLevel()
	if level < 1 then
		decoration.control:SetHidden(true)
		Fail("native quest icon draw level leaves no room for the ring")
	end

	decoration.control:SetDrawTier(tier)
	decoration.control:SetDrawLayer(layer)
	decoration.control:SetDrawLevel(level - 1)
	decoration.ring:SetDrawTier(tier)
	decoration.ring:SetDrawLayer(layer)
	decoration.ring:SetDrawLevel(level - 1)
	decoration.control:SetHidden(false)
	SetAnimating(decoration, not decoration.control:IsControlHidden())
end

local function RefreshArea(pin)
	if not EffectEnabled() or not IsEligible(pin) or pin.polygonBlob
		or type(pin.radius) ~= "number" or pin.radius <= 0 then
		HideArea(pin)
		return
	end
	local blob = pin:GetBlobPinControl()
	if not blob then
		HideArea(pin)
		Fail("assisted quest area has no circular area control")
	end
	local width, height = blob:GetDimensions()
	if not width or not height or width <= 0 or height <= 0 then
		HideArea(pin)
		Fail("assisted quest area has invalid dimensions")
	end
	local area = areaDecorations[pin]
	if not area then
		local ring = CreateRing(blob)
		ring:SetHidden(true)
		area = { control = ring, ring = ring }
		areaDecorations[pin] = area
		TrackVisibility(area)
	end
	local ring = area.ring
	if ring:GetParent() ~= blob then ring:SetParent(blob) end
	ring:ClearAnchors()
	ring:SetAnchor(CENTER, blob, CENTER, 0, 0)
	if area.areaWidth ~= width or area.areaHeight ~= height then
		area.areaWidth, area.areaHeight = width, height
		area.step = nil
	end
	ring:SetDrawTier(blob:GetDrawTier())
	ring:SetDrawLayer(blob:GetDrawLayer())
	ring:SetDrawLevel(blob:GetDrawLevel() + 1)
	ring:SetHidden(false)
	SetAnimating(area, not ring:IsControlHidden())
	if visibleDecorations[area] then ApplyPhase(area, CurrentElapsed()) end
end

local mapWaypointErrorReported = false
local function RefreshMapWaypoint(pin)
	if not settings.enabled or not settings.experimentalEnabled or not settings.mapWaypointEnabled then
		HideMapWaypoint(pin)
		return
	end
	if not CT_TEXTURE or not MAP_PIN_TYPE_PLAYER_WAYPOINT then
		HideMapWaypoint(pin)
		if not mapWaypointErrorReported then
			d("ESO Maxx: world map waypoint highlight unavailable: required texture or pin type is missing.")
			mapWaypointErrorReported = true
		end
		return
	end
	local pinType = pin:GetPinTypeAndTag()
	if not positionedPins[pin] or not pin:IsLocationValid() or pinType ~= MAP_PIN_TYPE_PLAYER_WAYPOINT or not pin:ShouldShowPin() then
		HideMapWaypoint(pin)
		return
	end
	local decoration = mapWaypointDecorations[pin]
	if not decoration then
		local icon = pin:GetControl():GetNamedChild("Background")
		if not icon then Fail("waypoint pin is missing its native Background control") end
		local control = WINDOW_MANAGER:CreateControl(nil, icon, CT_TEXTURE)
		control:SetHidden(true)
		control:SetMouseEnabled(false)
		control:SetKeyboardEnabled(false)
		control:SetInheritAlpha(true)
		control:SetInheritScale(true)
		control:SetTexture("EsoUI/Art/MapPins/UI_Worldmap_pin_customDestination_white.dds")
		control:SetAnchor(CENTER, icon, CENTER, 0, 0)
		decoration = { control = control, ring = control, icon = icon, mapWaypoint = true }
		mapWaypointDecorations[pin] = decoration
		TrackVisibility(decoration)
	end
	local icon = decoration.icon
	local level = icon:GetDrawLevel()
	if level < 1 then
		decoration.control:SetHidden(true)
		Fail("native waypoint icon draw level leaves no room for highlight")
	end
	decoration.control:SetDrawTier(icon:GetDrawTier())
	decoration.control:SetDrawLayer(icon:GetDrawLayer())
	decoration.control:SetDrawLevel(level - 1)
	decoration.control:SetHidden(false)
	SetAnimating(decoration, not decoration.control:IsControlHidden())
end

local function RefreshPin(pin)
	RefreshDecoration(pin)
	RefreshArea(pin)
	RefreshMapWaypoint(pin)
end

local function SyncWaypoint()
	if not settings.experimentalEnabled then waypointAttempted = false end
	if settings.enabled and settings.experimentalEnabled and (settings.waypointEnabled or settings.waypointDistanceEnabled or settings.questDistanceEnabled or settings.questCompassEnabled) and not waypointAttempted and not updateWaypoint then
		waypointAttempted = true
		local waypointError
		updateWaypoint, waypointError = ESOMaxxInitializeWaypoint(settings)
		if not updateWaypoint then d("ESO Maxx waypoint unavailable: " .. waypointError .. ". Quest rings remain available.") end
	end
	if updateWaypoint then updateWaypoint(settings) end
end

local function SettingsChanged(newSettings)
	settings = newSettings
	if not initialized then return end
	if cycleStart then cycleStart = GetFrameTimeMilliseconds() end
	for pin in pairs(positionedPins) do RefreshPin(pin) end
	for decoration in pairs(visibleDecorations) do ApplyPhase(decoration, CurrentElapsed()) end
	SyncWaypoint()
end

local function Initialize()
	if initialized then
		return
	end

	RequireFunction(_G, "SecurePostHook", "global")
	RequireFunction(_G, "ZO_WorldMap_GetPinManager", "global")
	RequireFunction(_G, "GetAPIVersion", "global")
	RequireFunction(_G, "GetFrameTimeMilliseconds", "global")
	RequireFunction(_G, "d", "global")
	RequireFunction(EVENT_MANAGER, "RegisterForUpdate", "EVENT_MANAGER")
	RequireFunction(EVENT_MANAGER, "UnregisterForUpdate", "EVENT_MANAGER")
	RequireFunction(WINDOW_MANAGER, "CreateControl", "WINDOW_MANAGER")
	for _, name in ipairs({ "SetLocation", "UpdateSize", "ClearData", "GetControl", "GetBlobPinControl", "IsLocationValid",
							"IsQuest", "IsAssisted", "GetPinTypeAndTag", "ShouldShowPin" }) do
		RequireFunction(ZO_MapPin, name, "ZO_MapPin")
	end
	if not CT_CONTROL or not CT_POLYGON or not CENTER
		or not POLYGON_BORDER_DIRECTION_IN or not POLYGON_POINT_LAYOUT_COUNTER_CLOCKWISE then
		Fail("required control types, polygon constants, or anchors are unavailable")
	end

	local manager = ZO_WorldMap_GetPinManager()
	RequireFunction(manager, "ActiveObjectIterator", "world-map pin manager")
	RequireFunction(_G, "ESOMaxxInitializeSettings", "global")
	RequireFunction(_G, "ESOMaxxInitializeWaypoint", "global")
	settings = ESOMaxxInitializeSettings(SettingsChanged, VERSION)

	-- Hooks stay inert until all registrations succeed; no method-replacement fallback.
	SecurePostHook(ZO_MapPin, "SetLocation", function(pin)
		if initialized then
			positionedPins[pin] = true
			RefreshPin(pin)
		end
	end)
	SecurePostHook(ZO_MapPin, "UpdateSize", function(pin)
		if initialized then
			RefreshPin(pin)
		end
	end)
	SecurePostHook(ZO_MapPin, "ClearData", function(pin)
		if initialized then
			positionedPins[pin] = nil
			HideDecoration(pin)
			HideArea(pin)
			HideMapWaypoint(pin)
		end
	end)
	initialized = true

	for _, pin in manager:ActiveObjectIterator() do
		positionedPins[pin] = true
		RefreshPin(pin)
	end
	SyncWaypoint()
	d("ESO Maxx " .. VERSION .. ": initialized on API " .. tostring(GetAPIVersion()))
end

local function OnAddOnLoaded(_, name)
	if name ~= ADDON_NAME then
		return
	end

	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
	Initialize()
end

RequireFunction(EVENT_MANAGER, "RegisterForEvent", "EVENT_MANAGER")
RequireFunction(EVENT_MANAGER, "UnregisterForEvent", "EVENT_MANAGER")
if not EVENT_ADD_ON_LOADED then
	Fail("EVENT_ADD_ON_LOADED is unavailable")
end
EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
