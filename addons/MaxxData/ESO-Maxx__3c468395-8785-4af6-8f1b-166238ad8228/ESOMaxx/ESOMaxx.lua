local ADDON_NAME = "ESOMaxx"
local VERSION = "1.3.5"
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
local positionPinFlareDecorations = {}
local visibleDecorations = {}
local visibleCount = 0
local cycleStart
local settings
local updateWaypoint
local updateLoreReader
local updateLighting
local updateAntiquities
local updateFloatingMarkers
local updateMapIcons
local updateReticle
local diagnoseMapIcons
local updateSkillBar
local diagnoseSkillBar
local updateRoute
local mapView
local waypointAttempted = false

local function EffectEnabled()
	return settings.enabled and settings.questMarkersEnabled and (settings.rainbow or settings.alpha > 0)
end

local function IsFinite(value)
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function FlarePhase(elapsed, duration, motion)
	local progress = (elapsed % (duration * 1000)) / (duration * 1000)
	if motion == "Static" then return 1, 1 end
	local fraction = motion == "Grow" and progress or 1 - progress
	return fraction, math.min(1, (1 - progress) / 0.15)
end

local positionHeadingErrorReported = false
local function PositionFlareHeading()
	local _, _, _, shown, symbolic = GetMapPlayerPosition("player")
	if not shown then return nil end
	if symbolic then return 0, true end
	local heading = type(GetPlayerCameraHeading) == "function" and GetPlayerCameraHeading() or nil
	if not IsFinite(heading) then
		if not positionHeadingErrorReported and settings.waypointWarnings then
			d("ESO Maxx: My Position flare unavailable: camera heading is missing or invalid.")
			positionHeadingErrorReported = true
		end
		return nil
	end
	return heading, false
end

local function ApplyPhase(decoration, elapsed)
	if decoration.positionPinFlare then
		local heading, symbolic = PositionFlareHeading()
		if heading == nil then
			decoration.control:SetHidden(true)
			return
		end
		local duration = settings.positionPinFlareTime * 1000
		local localElapsed = GetFrameTimeMilliseconds() - decoration.startTime
		local progress = (localElapsed % duration) / duration
		local traveling = settings.positionPinFlareMotion == "Traveling"
		local distance = traveling and not symbolic and settings.positionPinFlareDistance * progress or 0
		local size, opacity = settings.positionPinFlareSize, 1
		if not traveling then
			local fraction
			fraction, opacity = FlarePhase(localElapsed, settings.positionPinFlareTime, settings.positionPinFlareMotion)
			size = settings.positionPinFlareMin + (settings.positionPinFlareSize - settings.positionPinFlareMin) * fraction
		end
		decoration.control:ClearAnchors()
		decoration.control:SetAnchor(CENTER, decoration.anchor, CENTER, -math.sin(heading) * distance, -math.cos(heading) * distance)
		decoration.control:SetDimensions(size, size)
		decoration.control:SetTextureRotation(heading, 0.5, 0.5)
		decoration.control:SetColor(settings.positionPinFlareRed, settings.positionPinFlareGreen, settings.positionPinFlareBlue, settings.positionPinFlareAlpha * opacity)
		return
	end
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
		local now = GetFrameTimeMilliseconds()
		if visibleCount == 0 then
			cycleStart = now
			EVENT_MANAGER:RegisterForUpdate(ADDON_NAME, UPDATE_MS, UpdateRings)
		end
		if decoration.positionPinFlare then decoration.startTime = now end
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

local function HidePositionPinFlare(pin)
	local decoration = positionPinFlareDecorations[pin]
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
	if not settings.enabled or not settings.mapWaypointEnabled then
		HideMapWaypoint(pin)
		return
	end
	if not CT_TEXTURE or not MAP_PIN_TYPE_PLAYER_WAYPOINT then
		HideMapWaypoint(pin)
		if not mapWaypointErrorReported then
			d("ESO Maxx: world map waypoint flare unavailable: required texture or pin type is missing.")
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
		Fail("native waypoint icon draw level leaves no room for waypoint flare")
	end
	decoration.control:SetDrawTier(icon:GetDrawTier())
	decoration.control:SetDrawLayer(icon:GetDrawLayer())
	decoration.control:SetDrawLevel(level - 1)
	decoration.control:SetHidden(false)
	SetAnimating(decoration, not decoration.control:IsControlHidden())
end

local positionPinFlareErrorReported, positionPinFlareRotationErrorReported = false, false
local function RefreshPositionPinFlare(pin)
	if not settings.enabled or not settings.positionPinFlareEnabled or settings.positionPinFlareAlpha == 0 then
		HidePositionPinFlare(pin)
		return
	end
	if not CT_TEXTURE or not MAP_PIN_TYPE_PLAYER or type(GetMapPlayerPosition) ~= "function" then
		HidePositionPinFlare(pin)
		if not positionPinFlareErrorReported then
			d("ESO Maxx: My Position flare unavailable: required texture, player pin type, or position API is missing.")
			positionPinFlareErrorReported = true
		end
		return
	end
	local pinType = pin:GetPinTypeAndTag()
	if not positionedPins[pin] or not pin:IsLocationValid() or pinType ~= MAP_PIN_TYPE_PLAYER or not pin:ShouldShowPin() then
		HidePositionPinFlare(pin)
		return
	end
	local heading = PositionFlareHeading()
	if heading == nil then
		HidePositionPinFlare(pin)
		return
	end
	local decoration = positionPinFlareDecorations[pin]
	if not decoration then
		local icon = pin:GetControl():GetNamedChild("Background")
		if not icon then Fail("player position pin is missing its native Background control") end
		local control = WINDOW_MANAGER:CreateControl(nil, icon, CT_TEXTURE)
		control:SetHidden(true)
		control:SetMouseEnabled(false)
		control:SetKeyboardEnabled(false)
		control:SetInheritAlpha(true)
		control:SetInheritScale(true)
		control:SetTexture("EsoUI/Art/MapPins/UI-WorldMapPlayerPip.dds")
		control:SetDimensions(settings.positionPinFlareSize, settings.positionPinFlareSize)
		decoration = { control = control, anchor = icon, positionPinFlare = true }
		positionPinFlareDecorations[pin] = decoration
		TrackVisibility(decoration)
	end
	if type(decoration.control.SetTextureRotation) ~= "function" then
		HidePositionPinFlare(pin)
		if not positionPinFlareRotationErrorReported then
			d("ESO Maxx: My Position flare unavailable: texture rotation is not supported by this UI control.")
			positionPinFlareRotationErrorReported = true
		end
		return
	end
	local icon = decoration.anchor
	local level = icon:GetDrawLevel()
	if level < 1 then
		decoration.control:SetHidden(true)
		Fail("native player pin icon draw level leaves no room for My Position flare")
	end
	decoration.control:SetDrawTier(icon:GetDrawTier())
	decoration.control:SetDrawLayer(icon:GetDrawLayer())
	decoration.control:SetDrawLevel(level - 1)
	decoration.control:SetTexture(settings.positionPinFlareMarker)
	decoration.control:SetHidden(false)
	SetAnimating(decoration, not decoration.control:IsControlHidden())
	if visibleDecorations[decoration] then ApplyPhase(decoration, CurrentElapsed()) end
end

local function RefreshPin(pin)
	RefreshDecoration(pin)
	RefreshArea(pin)
	RefreshMapWaypoint(pin)
	RefreshPositionPinFlare(pin)
end

local function SyncWaypoint()
	if settings.enabled and (settings.mapDiagnosticsEnabled or settings.waypointEnabled or settings.waypointDistanceEnabled or settings.questDistanceEnabled or settings.questCompassEnabled) and not waypointAttempted and not updateWaypoint then
		waypointAttempted = true
		local waypointError
		updateWaypoint, waypointError = ESOMaxxInitializeWaypoint(settings)
		if not updateWaypoint then d("ESO Maxx waypoint unavailable: " .. waypointError .. ". Quest flares remain available.") end
	end
	if updateWaypoint then updateWaypoint(settings) end
end

local magnifierZoom, magnifierOwned, magnifierWriting, magnifierWarned, magnifierConflict = nil, false, false, false, false
local SyncMagnifier

local function MagnifierNormalizedZoom(zoom, scale)
	if scale <= zoom:ComputeCurvedZoom(0) then return 0 end
	if scale >= zoom:ComputeCurvedZoom(1) then return 1 end
	local low, high = 0, 1
	for _ = 1, 32 do
		local middle = (low + high) / 2
		if zoom:ComputeCurvedZoom(middle) < scale then low = middle else high = middle end
	end
	return (low + high) / 2
end

local function MagnifierSetScale(zoom, scale, previousScale)
	local oldScale = previousScale or zoom:GetCurrentCurvedZoom()
	local x, y = ZO_WorldMapContainer:GetCenter()
	local cx, cy = ZO_WorldMapScroll:GetCenter()
	zoom:SetCurrentNormalizedZoom(MagnifierNormalizedZoom(zoom, scale))
	local newScale = zoom:GetCurrentCurvedZoom()
	if IsFinite(oldScale) and oldScale > 0 and IsFinite(x) and IsFinite(y) and IsFinite(cx) and IsFinite(cy) then
		zoom:SetCurrentOffset((x - cx) * newScale / oldScale, (y - cy) * newScale / oldScale)
	end
end

SyncMagnifier = function(presentation)
	local active = settings.enabled and settings.mapMagnifierEnabled
	if not magnifierZoom and not active then return end
	if not magnifierZoom then
		local zoom = type(ZO_WorldMap_GetPanAndZoom) == "function" and ZO_WorldMap_GetPanAndZoom() or nil
		if not zoom or type(zoom.SetMapZoomMinMax) ~= "function" or type(zoom.SetCustomZoomMinMax) ~= "function"
			or type(zoom.ClearCustomZoomMinMax) ~= "function" or type(zoom.SetCurrentNormalizedZoom) ~= "function"
			or type(zoom.CanInitializeMap) ~= "function" or type(zoom.InitializeMap) ~= "function"
			or type(zoom.OnWorldMapShowing) ~= "function" or type(zoom.ComputeCurvedZoom) ~= "function"
			or type(zoom.GetCurrentCurvedZoom) ~= "function" or type(zoom.SetCurrentOffset) ~= "function"
			or type(zoom.SetTargetOffset) ~= "function" or type(zoom.SetTargetNormalizedZoom) ~= "function"
			or type(zoom.RefreshZoomButtonsEnabled) ~= "function" or type(GetMapType) ~= "function"
			or not zoom.zoomMinusControl or type(zoom.zoomMinusControl.SetEnabled) ~= "function"
			or not zoom.zoomPlusControl or type(zoom.zoomPlusControl.SetEnabled) ~= "function"
			or not MAPTYPE_ZONE or not MAPTYPE_SUBZONE or not ZO_WorldMapContainer or not ZO_WorldMapScroll
			or type(ZO_WorldMapContainer.GetCenter) ~= "function" or type(ZO_WorldMapScroll.GetCenter) ~= "function" then
			if not magnifierWarned then d("ESO Maxx: Map Magnifier unavailable: map zoom controls are missing.") magnifierWarned = true end
			return
		end
		magnifierZoom = zoom
		SecurePostHook(zoom, "SetMapZoomMinMax", function()
			if magnifierOwned and not magnifierWriting then
				magnifierWriting = true
				zoom:ClearCustomZoomMinMax()
				magnifierWriting, magnifierOwned = false, false
			end
		end)
		SecurePostHook(zoom, "InitializeMap", function() if not zoom.pendingInitializeMap then SyncMagnifier(true) end end)
		SecurePostHook(zoom, "OnWorldMapShowing", function() SyncMagnifier(true) end)
		SecurePostHook(zoom, "SetCustomZoomMinMax", function()
			if not magnifierWriting then magnifierOwned = false zoom:RefreshZoomButtonsEnabled() end
		end)
		SecurePostHook(zoom, "ClearCustomZoomMinMax", function()
			if not magnifierWriting then magnifierOwned = false zoom:RefreshZoomButtonsEnabled() end
		end)
		SecurePostHook(zoom, "RefreshZoomButtonsEnabled", function()
			if magnifierOwned and zoom.mapMax == zoom.mapMin and IsFinite(zoom.customMin) and IsFinite(zoom.customMax) and zoom.customMax > zoom.customMin then
				local normalized = zoom.targetNormalizedZoom or zoom.currentNormalizedZoom
				if IsFinite(normalized) then
					zoom.canZoomOutFurther, zoom.canZoomInFurther = normalized > 0, normalized < 1
					zoom.zoomMinusControl:SetEnabled(zoom.canZoomOutFurther)
					zoom.zoomPlusControl:SetEnabled(zoom.canZoomInFurther)
				end
			end
		end)
	end
	local zoom = magnifierZoom
	local min, max = zoom.mapMin, zoom.mapMax
	local mapType = GetMapType()
	local eligible = mapType == MAPTYPE_ZONE or mapType == MAPTYPE_SUBZONE
	local valid = IsFinite(min) and IsFinite(max) and max >= min and min > 0
	local ready = zoom:CanInitializeMap()
	local shouldOwn = active and eligible and valid and settings.mapMagnifierMaximum > 100
	local scale = ready and IsFinite(zoom.currentNormalizedZoom) and zoom:GetCurrentCurvedZoom() or nil
	local targetScale = ready and IsFinite(zoom.targetNormalizedZoom) and zoom:ComputeCurvedZoom(zoom.targetNormalizedZoom) or nil
	local targetX, targetY = zoom.targetOffsetX, zoom.targetOffsetY
	local changed = false
	if active and eligible and zoom.customMin ~= nil and not magnifierOwned then
		if not magnifierConflict then d("ESO Maxx: Map Magnifier paused: another custom map zoom is active.") magnifierConflict = true end
		return
	end
	if not shouldOwn then
		if magnifierOwned then
			magnifierWriting = true
			zoom:ClearCustomZoomMinMax()
			magnifierWriting, magnifierOwned = false, false
			if ready and valid and IsFinite(scale) then MagnifierSetScale(zoom, math.min(scale, max), scale) changed = true end
		end
		if not (active and eligible and valid and ready and presentation and settings.mapMagnifierInitialEnabled) and not changed then return end
	elseif not ready then
		return
	else
		magnifierConflict = false
		local desired = max * settings.mapMagnifierMaximum / 100
		if not magnifierOwned or zoom.customMin ~= min or zoom.customMax ~= desired then
			magnifierWriting = true
			zoom:SetCustomZoomMinMax(min, desired)
			magnifierWriting, magnifierOwned = false, true
			if IsFinite(scale) then MagnifierSetScale(zoom, math.min(scale, desired), scale) changed = true end
			zoom:RefreshZoomButtonsEnabled()
		end
	end
	if active and eligible and valid and ready and presentation and settings.mapMagnifierInitialEnabled then
		local initialScale = max * math.min(settings.mapMagnifierInitial, settings.mapMagnifierMaximum) / 100
		MagnifierSetScale(zoom, initialScale)
		if targetScale then targetScale = initialScale end
		changed = true
	end
	if changed then
		local newScale = zoom:GetCurrentCurvedZoom()
		if IsFinite(targetX) and IsFinite(targetY) and IsFinite(scale) and scale > 0 then
			zoom:SetTargetOffset(targetX * newScale / scale, targetY * newScale / scale)
		end
		if targetScale then zoom:SetTargetNormalizedZoom(MagnifierNormalizedZoom(zoom, targetScale)) end
	end
end

local zoomReadout, zoomReadoutHooked, zoomReadoutWarned, zoomReadoutText, zoomReadoutWaiting

local function UpdateZoomReadout()
	if not zoomReadout then return end
	local zoom = magnifierZoom
	local active = settings.enabled and settings.mapMagnifierEnabled and settings.mapMagnifierShowZoom
	local mapType = GetMapType()
	local eligible = mapType == MAPTYPE_ZONE or mapType == MAPTYPE_SUBZONE
	local ready = zoom and zoom:CanInitializeMap() and not zoom.pendingInitializeMap
	local scale = ready and IsFinite(zoom.currentNormalizedZoom) and zoom:GetCurrentCurvedZoom() or nil
	local valid = zoom and IsFinite(zoom.mapMax) and zoom.mapMax > 0 and IsFinite(scale)
	local conflict = zoom and zoom.customMin ~= nil and not magnifierOwned
	zoomReadoutWaiting = active and eligible and not ready and not conflict
	if not active or not eligible or not valid or conflict then
		zoomReadout:SetHidden(true)
		return
	end
	local text = string.format("%d%%", math.floor(scale / zoom.mapMax * 100 + 0.5))
	if text ~= zoomReadoutText then zoomReadout:SetText(text) zoomReadoutText = text end
	zoomReadout:SetHidden(false)
end

local function SyncZoomReadout()
	local enabled = settings.enabled and settings.mapMagnifierEnabled and settings.mapMagnifierShowZoom
	if not enabled then
		zoomReadoutWaiting = false
		if zoomReadout then zoomReadout:SetHidden(true) end
		return
	end
	local zoom = magnifierZoom
	if not zoom then return end
	if not zoomReadout then
		if not CT_LABEL or not TEXT_ALIGN_CENTER or not GuiRoot or not ZO_WorldMap
			or type(zoom.SetCurrentNormalizedZoomInternal) ~= "function" or type(zoom.Update) ~= "function" then
			if not zoomReadoutWarned then d("ESO Maxx: zoom readout unavailable: required map or label controls are missing.") zoomReadoutWarned = true end
			return
		end
		zoomReadout = WINDOW_MANAGER:CreateControl(nil, ZO_WorldMap, CT_LABEL)
		zoomReadout:SetMouseEnabled(false)
		zoomReadout:SetKeyboardEnabled(false)
		zoomReadout:SetFont("ZoFontGamepadBold34")
		zoomReadout:SetColor(1, 1, 1, 1)
		zoomReadout:SetDimensions(400, 60)
		zoomReadout:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
		zoomReadout:SetHidden(true)
	end
	if not zoomReadoutHooked then
		for _, name in ipairs({ "SetCurrentNormalizedZoomInternal", "SetMapZoomMinMax", "SetCustomZoomMinMax", "ClearCustomZoomMinMax", "InitializeMap", "OnWorldMapShowing" }) do
			SecurePostHook(zoom, name, UpdateZoomReadout)
		end
		SecurePostHook(zoom, "Update", function() if zoomReadoutWaiting then UpdateZoomReadout() end end)
		zoomReadoutHooked = true
	end
	zoomReadout:ClearAnchors()
	zoomReadout:SetAnchor(CENTER, GuiRoot, CENTER, settings.mapMagnifierZoomOffsetX, -settings.mapMagnifierZoomOffsetY)
	UpdateZoomReadout()
end

local function SettingsChanged(newSettings)
	settings = newSettings
	if not initialized then return end
	if cycleStart then
		cycleStart = GetFrameTimeMilliseconds()
		for decoration in pairs(visibleDecorations) do
			if decoration.positionPinFlare then decoration.startTime = cycleStart end
		end
	end
	for pin in pairs(positionedPins) do RefreshPin(pin) end
	for decoration in pairs(visibleDecorations) do ApplyPhase(decoration, CurrentElapsed()) end
	SyncWaypoint()
	SyncMagnifier(false)
	SyncZoomReadout()
	if updateLoreReader then updateLoreReader(settings) end
	if updateLighting then updateLighting(settings) end
	if updateAntiquities then updateAntiquities(settings) end
	if updateFloatingMarkers then updateFloatingMarkers(settings) end
	if updateMapIcons then updateMapIcons(mapView) end
	if updateReticle then updateReticle(mapView) end
	if updateSkillBar then updateSkillBar(settings) end
	if updateRoute then updateRoute(settings) end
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
	RequireFunction(_G, "ESOMaxxInitializeLoreReader", "global")
	RequireFunction(ESOMaxxLighting, "Initialize", "ESOMaxxLighting")
	RequireFunction(ESOMaxxAntiquities, "Initialize", "ESOMaxxAntiquities")
	RequireFunction(ESOMaxxFloatingMarkers, "Initialize", "ESOMaxxFloatingMarkers")
	RequireFunction(ESOMaxxMapIcons, "Initialize", "ESOMaxxMapIcons")
	RequireFunction(ESOMaxxReticle, "Initialize", "ESOMaxxReticle")
	RequireFunction(ESOMaxxSkillBar, "Initialize", "ESOMaxxSkillBar")
	RequireFunction(ESOMaxxRoute, "Initialize", "ESOMaxxRoute")
	local refreshLightingTime
	settings, refreshLightingTime, mapView = ESOMaxxInitializeSettings(SettingsChanged, VERSION, function()
		if diagnoseMapIcons then return diagnoseMapIcons() end
		return { "ESO Maxx map icons are not initialized." }
	end, function()
		if diagnoseSkillBar then return diagnoseSkillBar() end
		return { "ESO Maxx skill bar timers are not initialized." }
	end)
	-- Map icons and the reticle hook ZO_MapPin first, so ESO Maxx's own pin hooks below see the final icon size.
	local isSticky
	updateMapIcons, diagnoseMapIcons, isSticky = ESOMaxxMapIcons.Initialize(mapView)
	updateReticle = ESOMaxxReticle.Initialize(mapView, isSticky)
	updateLoreReader = ESOMaxxInitializeLoreReader()
	updateLighting = ESOMaxxLighting.Initialize(settings, refreshLightingTime)
	updateAntiquities = ESOMaxxAntiquities.Initialize(settings)
	updateFloatingMarkers = ESOMaxxFloatingMarkers.Initialize(settings)
	updateSkillBar, diagnoseSkillBar = ESOMaxxSkillBar.Initialize(settings)
	updateRoute = ESOMaxxRoute.Initialize(settings)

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
			HidePositionPinFlare(pin)
		end
	end)
	initialized = true

	for _, pin in manager:ActiveObjectIterator() do
		positionedPins[pin] = true
		RefreshPin(pin)
	end
	SyncWaypoint()
	SyncMagnifier(false)
	SyncZoomReadout()
	updateLoreReader(settings)
	updateLighting(settings)
	updateRoute(settings)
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
