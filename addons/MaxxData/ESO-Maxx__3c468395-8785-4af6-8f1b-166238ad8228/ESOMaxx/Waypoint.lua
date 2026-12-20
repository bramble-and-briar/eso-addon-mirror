local UPDATE_NAME = "ESOMaxxWaypoint"
local UPDATE_MS = 50
local COMPASS_FIELD_OF_VIEW = math.pi * 0.6

local function IsFinite(value)
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function CompassOffset(x, y, px, py, heading, width, size)
	local angle = (math.atan2(x - px, py - y) + heading + math.pi) % (2 * math.pi) - math.pi
	local position = math.max(-1, math.min(1, angle / (COMPASS_FIELD_OF_VIEW / 2)))
	local inset = 44.8 * size / 100
	return position * math.max(0, width / 2 - inset)
end

function ESOMaxxInitializeWaypoint(settings)
	local compass = COMPASS and COMPASS.container
	if not compass or not CT_CONTROL or not CENTER or not TOP or not BOTTOM then
		return nil, "required compass control or constants are unavailable"
	end

	local container = WINDOW_MANAGER:CreateControl(nil, compass, CT_CONTROL)
	container:SetHidden(true)
	container:SetMouseEnabled(false)
	container:SetKeyboardEnabled(false)
	container:SetInheritAlpha(true)
	container:SetInheritScale(true)
	container:SetDimensions(1, 1)
	container:SetAnchor(CENTER, compass, CENTER, 0, 0)

	local glyph
	local pointerError, distanceError, waypointDistanceError
	if type(GetMapPlayerWaypoint) ~= "function" or not MAP_PIN_TYPE_PLAYER_WAYPOINT then
		waypointDistanceError = "personal waypoint APIs unavailable"
	end
	if CT_TEXTURE then
		glyph = WINDOW_MANAGER:CreateControl(nil, container, CT_TEXTURE)
		glyph:SetMouseEnabled(false)
		glyph:SetKeyboardEnabled(false)
		glyph:SetDimensions(64, 64)
		glyph:SetHidden(true)
	else
		pointerError = "required control type unavailable: CT_TEXTURE"
	end

	local distance, details
	local questGlyphs = {}
	local questError
	if not CT_TEXTURE then
		questError = "required control type unavailable: CT_TEXTURE"
	elseif not WORLD_MAP_QUEST_BREADCRUMBS or type(WORLD_MAP_QUEST_BREADCRUMBS.GetSteps) ~= "function"
		or not ZO_MapPin or type(ZO_MapPin.QUEST_PIN_TYPES) ~= "table"
		or type(IsValidQuestIndex) ~= "function" or type(GetTrackedIsAssisted) ~= "function"
		or not MAX_JOURNAL_QUESTS or not TRACK_TYPE_QUEST or not QUEST_PIN_STATE_NONE or not QUEST_PIN_STATE_HAS_ADDITIONAL_SYMBOLIC_POSITION then
		questError = "quest position APIs unavailable"
	else
		for _, name in ipairs({ "GetMapPlayerPosition", "GetPlayerCameraHeading", "DoesCurrentMapMatchMapForPlayerLocation" }) do
			if type(_G[name]) ~= "function" then questError = "required API unavailable: " .. name break end
		end
		if type(compass.GetWidth) ~= "function" then questError = "required compass API unavailable: GetWidth" end
	end
	local reticle = ZO_ReticleContainer
	for _, name in ipairs({ "GetMapPlayerWaypoint", "GetMapPlayerPosition", "GetPlayerCameraHeading", "DoesCurrentMapMatchMapForPlayerLocation" }) do
		if type(_G[name]) ~= "function" then pointerError = "required API unavailable: " .. name break end
	end
	if type(compass.GetWidth) ~= "function" then pointerError = "required compass API unavailable: GetWidth" end
	if not CT_LABEL or not TEXT_ALIGN_CENTER then
		distanceError = "required label control or constants unavailable"
	elseif not reticle or type(reticle.IsControlHidden) ~= "function" then
		distanceError = "reticle control unavailable"
	elseif type(compass.GetNumCenterOveredPins) ~= "function" or type(compass.GetCenterOveredPinInfo) ~= "function" then
		distanceError = "centered pin APIs unavailable"
	else
		distance = WINDOW_MANAGER:CreateControl(nil, container, CT_LABEL)
		distance:SetMouseEnabled(false)
		distance:SetKeyboardEnabled(false)
		distance:SetFont("ZoFontGamepadBold34")
		distance:SetColor(1, 1, 1, 1)
		distance:SetDimensions(400, 60)
		distance:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
		distance:SetHidden(true)
		if TEXT_WRAP_MODE_ELLIPSIS then
			details = WINDOW_MANAGER:CreateControl(nil, distance, CT_LABEL)
			details:SetMouseEnabled(false)
			details:SetKeyboardEnabled(false)
			details:SetInheritAlpha(true)
			details:SetInheritScale(true)
			details:SetFont("ZoFontGamepadBold34")
			details:SetColor(1, 1, 1, 1)
			details:SetDimensions(400, 60)
			details:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
			details:SetMaxLineCount(1)
			details:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
			details:SetAnchor(TOP, distance, BOTTOM, 0, 0)
			details:SetHidden(true)
		end
	end

	local running = false
	local pointerReported, distanceReported, waypointDistanceReported, questReported, questCueReported, detailsReported = false, false, false, false, false, false
	local function Hide()
		if glyph then glyph:SetHidden(true) end
		for _, cue in ipairs(questGlyphs) do cue:SetHidden(true) end
		if details then details:SetHidden(true) end
		if distance then distance:SetHidden(true) end
	end

	local function Update()
		Hide()
		local wx, wy
		if type(GetMapPlayerWaypoint) == "function" then wx, wy = GetMapPlayerWaypoint() end
		local hasWaypoint = type(GetMapPlayerWaypoint) == "function" and not (wx == 0 and wy == 0)
		local directionValid = hasWaypoint and IsFinite(wx) and IsFinite(wy) and wx >= 0 and wx <= 1 and wy >= 0 and wy <= 1
		if hasWaypoint and settings.waypointEnabled and not pointerError then
			local px, py, _, shown, symbolic = GetMapPlayerPosition("player")
			local heading, width = GetPlayerCameraHeading(), compass:GetWidth()
			directionValid = directionValid and DoesCurrentMapMatchMapForPlayerLocation()
				and IsFinite(px) and IsFinite(py) and px >= 0 and px <= 1 and py >= 0 and py <= 1
				and shown and not symbolic and IsFinite(heading) and IsFinite(width) and width > 0 and (px ~= wx or py ~= wy)
			if directionValid then
				glyph:ClearAnchors()
				glyph:SetAnchor(TOP, compass, BOTTOM, CompassOffset(wx, wy, px, py, heading, width, settings.waypointSize), -settings.waypointPointerOffset)
				glyph:SetHidden(false)
			end
		end
		if settings.questCompassEnabled and not questError and DoesCurrentMapMatchMapForPlayerLocation() then
			local px, py, _, shown, symbolic = GetMapPlayerPosition("player")
			local heading, width = GetPlayerCameraHeading(), compass:GetWidth()
			if shown and not symbolic and IsFinite(px) and IsFinite(py) and px >= 0 and px <= 1 and py >= 0 and py <= 1
				and IsFinite(heading) and IsFinite(width) and width > 0 then
				local count = 0
				for questIndex = 1, MAX_JOURNAL_QUESTS do
					if IsValidQuestIndex(questIndex) and GetTrackedIsAssisted(TRACK_TYPE_QUEST, questIndex) then
						local steps = WORLD_MAP_QUEST_BREADCRUMBS:GetSteps(questIndex)
						if steps then
							for _, conditions in pairs(steps) do
								for _, target in pairs(conditions) do
									local x, y = target.xLoc, target.yLoc
									if ZO_MapPin.QUEST_PIN_TYPES[target.pinType] and target.insideCurrentMapWorld and (target.symbolicState == QUEST_PIN_STATE_NONE or target.symbolicState == QUEST_PIN_STATE_HAS_ADDITIONAL_SYMBOLIC_POSITION)
										and IsFinite(target.areaRadius) and target.areaRadius == 0 and IsFinite(x) and IsFinite(y) and x >= 0 and x <= 1 and y >= 0 and y <= 1 and (x ~= px or y ~= py) then
										count = count + 1
										local cue = questGlyphs[count]
										if not cue then
											cue = WINDOW_MANAGER:CreateControl(nil, container, CT_TEXTURE)
											cue:SetMouseEnabled(false) cue:SetKeyboardEnabled(false)
											cue:SetDimensions(64, 64)
											questGlyphs[count] = cue
										end
										cue:SetTexture(settings.questCompassMarker)
										if settings.questCompassUseImageColors then
											cue:SetColor(1, 1, 1, settings.questCompassAlpha)
										else
											cue:SetColor(settings.questCompassRed, settings.questCompassGreen, settings.questCompassBlue, settings.questCompassAlpha)
										end
										cue:SetScale(1.4 * settings.questCompassSize / 100)
										cue:ClearAnchors()
										cue:SetAnchor(TOP, compass, BOTTOM, CompassOffset(x, y, px, py, heading, width, settings.questCompassSize), -settings.questCompassOffset)
										cue:SetHidden(false)
									end
								end
							end
						end
					end
				end
			end
		end
		if not distance or reticle:IsControlHidden() then return end
		local suppressedWaypoint, selectedDescription, selectedDistance, selectedLabel = false, nil, nil, nil
		local questTypes = ZO_MapPin and ZO_MapPin.ASSISTED_PIN_TYPES
		for index = 1, compass:GetNumCenterOveredPins() do
			local description, pinType, centimeters, _, _, suppressed = compass:GetCenterOveredPinInfo(index)
			if hasWaypoint and settings.waypointDistanceEnabled and not waypointDistanceError and pinType == MAP_PIN_TYPE_PLAYER_WAYPOINT then
				if suppressed then
					suppressedWaypoint = true
				else
					selectedDescription, selectedDistance, selectedLabel = description, centimeters, "My waypoint"
					break
				end
			elseif settings.questDistanceEnabled and type(questTypes) == "table" and questTypes[pinType] and not suppressed and not selectedLabel then
				selectedDescription, selectedDistance, selectedLabel = description, centimeters, "Assisted quest"
			end
		end
		if selectedLabel then
			local description, centimeters, pinLabel = selectedDescription, selectedDistance, selectedLabel
			if IsFinite(centimeters) and centimeters >= 0 and centimeters < 214748364700 then
				distance:SetText(string.format("%d m", math.floor(centimeters / 100 + 0.5)))
				distance:SetHidden(false)
				if settings.showPinDetails and details then
					if type(description) == "string" and description ~= "" then pinLabel = pinLabel .. ": " .. description end
					details:SetText(pinLabel)
					details:SetHidden(false)
				end
			elseif settings.waypointWarnings then
				distance:SetText("Distance unavailable")
				distance:SetHidden(false)
			end
			return
		end
		if hasWaypoint and settings.waypointWarnings and (suppressedWaypoint or (settings.waypointEnabled and not directionValid)) then
			distance:SetText(suppressedWaypoint and "Distance unavailable" or "Direction unavailable")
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
		local enabled = settings.enabled and settings.experimentalEnabled
		if enabled and settings.waypointEnabled and pointerError and not pointerReported then
			d("ESO Maxx waypoint pointer unavailable: " .. pointerError)
			pointerReported = true
		end
		if enabled and settings.questCompassEnabled and questError and not questCueReported then
			d("ESO Maxx quest compass cue unavailable: " .. questError)
			questCueReported = true
		end
		if enabled and (settings.waypointDistanceEnabled or settings.questDistanceEnabled or (settings.waypointEnabled and settings.waypointWarnings)) and distanceError and not distanceReported then
			d("ESO Maxx compass text unavailable: " .. distanceError)
			distanceReported = true
		end
		if enabled and settings.waypointDistanceEnabled and waypointDistanceError and not waypointDistanceReported then
			d("ESO Maxx waypoint distance unavailable: " .. waypointDistanceError)
			waypointDistanceReported = true
		end
		if enabled and settings.showPinDetails and distance and not details and not detailsReported then
			d("ESO Maxx pin details unavailable: text truncation constant unavailable.")
			detailsReported = true
		end
		if enabled and settings.questDistanceEnabled and (not ZO_MapPin or type(ZO_MapPin.ASSISTED_PIN_TYPES) ~= "table") and not questReported then
			d("ESO Maxx quest distance unavailable: assisted quest pin types are missing.")
			questReported = true
		end
		if glyph then
			glyph:SetTexture(settings.waypointMarker)
			if settings.waypointUseImageColors then
				glyph:SetColor(1, 1, 1, settings.waypointAlpha)
			else
				glyph:SetColor(settings.waypointRed, settings.waypointGreen, settings.waypointBlue, settings.waypointAlpha)
			end
			glyph:SetScale(1.4 * settings.waypointSize / 100)
		end
		if distance then
			distance:SetScale(settings.waypointTextScale / 100)
			distance:ClearAnchors()
			distance:SetAnchor(CENTER, reticle, CENTER, 0, -settings.waypointOffset)
		end
		local questDistanceAvailable = ZO_MapPin and type(ZO_MapPin.ASSISTED_PIN_TYPES) == "table"
		container:SetHidden(not enabled or not ((settings.waypointEnabled and not pointerError) or (settings.questCompassEnabled and not questError)
			or (not distanceError and ((settings.waypointDistanceEnabled and not waypointDistanceError) or (settings.questDistanceEnabled and questDistanceAvailable)))))
		Sync()
		if running then Update() end
	end
end
