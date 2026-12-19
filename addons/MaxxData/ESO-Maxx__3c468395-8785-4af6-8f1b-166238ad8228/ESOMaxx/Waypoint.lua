local UPDATE_NAME = "ESOMaxxWaypoint"
local UPDATE_MS = 50
local COMPASS_FIELD_OF_VIEW = math.pi * 0.6

local function IsFinite(value)
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

function ESOMaxxInitializeWaypoint(settings)
	for _, name in ipairs({ "GetMapPlayerWaypoint", "GetMapPlayerPosition", "GetPlayerCameraHeading", "DoesCurrentMapMatchMapForPlayerLocation" }) do
		if type(_G[name]) ~= "function" then return nil, "required API unavailable: " .. name end
	end
	local compass = COMPASS and COMPASS.container
	for _, name in ipairs({ "GetNumCenterOveredPins", "GetCenterOveredPinInfo", "GetWidth" }) do
		if not compass or type(compass[name]) ~= "function" then return nil, "required compass API unavailable: " .. name end
	end
	if not MAP_PIN_TYPE_PLAYER_WAYPOINT or not CT_CONTROL or not CT_LABEL or not CENTER or not TOP or not BOTTOM or not TEXT_ALIGN_CENTER then
		return nil, "required compass constants are unavailable"
	end

	local container = WINDOW_MANAGER:CreateControl(nil, compass, CT_CONTROL)
	container:SetHidden(true)
	container:SetMouseEnabled(false)
	container:SetKeyboardEnabled(false)
	container:SetInheritAlpha(true)
	container:SetInheritScale(true)
	container:SetDimensions(1, 1)
	container:SetAnchor(CENTER, compass, CENTER, 0, 0)

	local glyph = WINDOW_MANAGER:CreateControl(nil, container, CT_LABEL)
	glyph:SetMouseEnabled(false)
	glyph:SetKeyboardEnabled(false)
	glyph:SetFont("ZoFontGamepadBold34")
	glyph:SetScale(1.4)
	glyph:SetText("^")
	glyph:SetDimensions(64, 54)
	glyph:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
	glyph:SetHidden(true)

	local distance = WINDOW_MANAGER:CreateControl(nil, container, CT_LABEL)
	distance:SetMouseEnabled(false)
	distance:SetKeyboardEnabled(false)
	distance:SetFont("ZoFontGamepadBold34")
	distance:SetColor(1, 1, 1, 1)
	distance:SetDimensions(400, 60)
	distance:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
	distance:SetAnchor(TOP, compass, BOTTOM, 0, 52)
	distance:SetHidden(true)

	local running = false
	local function Hide()
		glyph:SetHidden(true)
		distance:SetHidden(true)
	end

	local function Update()
		local wx, wy = GetMapPlayerWaypoint()
		if wx == 0 and wy == 0 then Hide() return end
		if not IsFinite(wx) or not IsFinite(wy) or wx < 0 or wx > 1 or wy < 0 or wy > 1
			or not DoesCurrentMapMatchMapForPlayerLocation() then
			glyph:SetHidden(true)
			distance:SetText("Direction unavailable")
			distance:SetHidden(false)
			return
		end
		local px, py, _, shown, symbolic = GetMapPlayerPosition("player")
		local heading, width = GetPlayerCameraHeading(), compass:GetWidth()
		if not IsFinite(px) or not IsFinite(py) or px < 0 or px > 1 or py < 0 or py > 1
			or not shown or symbolic or not IsFinite(heading)
			or not IsFinite(width) or width <= 0 or (px == wx and py == wy) then
			glyph:SetHidden(true)
			distance:SetText("Direction unavailable")
			distance:SetHidden(false)
			return
		end

		local angle = math.atan2(wx - px, py - wy) + heading
		angle = (angle + math.pi) % (2 * math.pi) - math.pi
		local position = math.max(-1, math.min(1, angle / (COMPASS_FIELD_OF_VIEW / 2)))
		glyph:ClearAnchors()
		glyph:SetAnchor(TOP, compass, BOTTOM, position * math.max(0, width / 2 - 44.8), 0)
		glyph:SetHidden(false)

		distance:SetHidden(true)
		local waypointSuppressed = false
		for index = 1, compass:GetNumCenterOveredPins() do
			local _, pinType, centimeters, _, _, suppressed = compass:GetCenterOveredPinInfo(index)
			if pinType == MAP_PIN_TYPE_PLAYER_WAYPOINT then
				if suppressed then
					waypointSuppressed = true
				else
					if IsFinite(centimeters) and centimeters >= 0 and centimeters < 214748364700 then
						distance:SetText(string.format("%d m", math.floor(centimeters / 100 + 0.5)))
					else
						distance:SetText("Distance unavailable")
					end
					distance:SetHidden(false)
					break
				end
			end
		end
		if waypointSuppressed and distance:IsHidden() then
			distance:SetText("Distance unavailable")
			distance:SetHidden(false)
		end
	end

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
		glyph:SetColor(settings.red, settings.green, settings.blue, settings.alpha)
		distance:SetScale(settings.waypointTextScale / 100)
		container:SetHidden(not settings.enabled or not settings.experimentalEnabled or not settings.waypointEnabled)
		Sync()
		if running then Update() end
	end
end
