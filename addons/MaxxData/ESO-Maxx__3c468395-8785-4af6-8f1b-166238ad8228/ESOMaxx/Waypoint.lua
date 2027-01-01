local UPDATE_NAME = "ESOMaxxWaypoint"
local UPDATE_MS = 50
local COMPASS_FIELD_OF_VIEW = math.pi * 0.6

local function IsFinite(value)
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

-- Whole meters below 1000 m; from 1000 m, kilometers with one decimal (rounded in integer tenths to avoid float formatting surprises).
local function FormatDistance(centimeters)
	local meters = math.floor(centimeters / 100 + 0.5)
	if meters < 1000 then return string.format("%d m", meters) end
	local tenths = math.floor(meters / 100 + 0.5)
	return string.format("%d.%d km", math.floor(tenths / 10), tenths % 10)
end

local function CompassOffset(x, y, px, py, heading, width, size)
	local angle = (math.atan2(x - px, py - y) + heading + math.pi) % (2 * math.pi) - math.pi
	local position = math.max(-1, math.min(1, angle / (COMPASS_FIELD_OF_VIEW / 2)))
	local inset = 44.8 * size / 100
	return position * math.max(0, width / 2 - inset)
end

local function PinTypeLabel(pinType)
	if pinType == MAP_PIN_TYPE_PLAYER_WAYPOINT then return "My waypoint" end
	for _, family in ipairs({ { "", "Quest" }, { "REPEATABLE_", "Repeatable quest" }, { "ZONE_STORY_", "Zone story quest" } }) do
		for _, kind in ipairs({ { "CONDITION", "objective" }, { "OPTIONAL_CONDITION", "optional objective" }, { "ENDING", "ending" } }) do
			for _, tracking in ipairs({ "ASSISTED_", "TRACKED_", "" }) do
				local value = _G["MAP_PIN_TYPE_" .. tracking .. "QUEST_" .. family[1] .. kind[1]]
				if value ~= nil and pinType == value then return family[2] .. " " .. kind[2] end
			end
		end
	end
	return "Unknown pin type: " .. tostring(pinType)
end

local function TargetRejection(target, px, py)
	if not ZO_MapPin.QUEST_PIN_TYPES[target.pinType] then return "type" end
	if not target.insideCurrentMapWorld then return "world" end
	if target.symbolicState ~= QUEST_PIN_STATE_NONE and target.symbolicState ~= QUEST_PIN_STATE_HAS_ADDITIONAL_SYMBOLIC_POSITION then return "symbolic" end
	if not IsFinite(target.areaRadius) then return "radius missing/invalid" end
	if target.areaRadius ~= 0 then return "radius nonzero" end
	local x, y = target.xLoc, target.yLoc
	if not IsFinite(x) or not IsFinite(y) or x < 0 or x > 1 or y < 0 or y > 1 then return "coordinates" end
	if x == px and y == py then return "coincident" end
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

	local distance, details, details2, diagnostic
	local nextDiagnostic = 0
	local debugReported = false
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
			local function CreateSlot(offset)
				local slot = WINDOW_MANAGER:CreateControl(nil, distance, CT_LABEL)
				slot:SetMouseEnabled(false)
				slot:SetKeyboardEnabled(false)
				slot:SetInheritAlpha(true)
				slot:SetInheritScale(true)
				slot:SetFont("ZoFontGamepadBold34")
				slot:SetColor(1, 1, 1, 1)
				slot:SetDimensions(600, 60)
				slot:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
				slot:SetMaxLineCount(1)
				slot:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
				slot:SetAnchor(TOP, distance, BOTTOM, 0, offset)
				slot:SetHidden(true)
				return slot
			end
			details, details2 = CreateSlot(0), CreateSlot(60)
		end
	end

	local running = false
	local pointerReported, distanceReported, waypointDistanceReported, questReported, questCueReported, detailsReported, guidanceReported = false, false, false, false, false, false, false
	local function GuidanceAvailable()
		return not questError and type(GetJournalQuestConditionInfo) == "function" and type(GetJournalQuestName) == "function"
	end
	local function QuestContext(pinType, description)
		if not GuidanceAvailable() or type(description) ~= "string" or description == "" or not DoesCurrentMapMatchMapForPlayerLocation() then return nil end
		local px, py, _, shown, symbolic = GetMapPlayerPosition("player")
		if not shown or symbolic or not IsFinite(px) or not IsFinite(py) or px < 0 or px > 1 or py < 0 or py > 1 then return nil end
		local match, count = nil, 0
		for questIndex = 1, MAX_JOURNAL_QUESTS do
			if IsValidQuestIndex(questIndex) and GetTrackedIsAssisted(TRACK_TYPE_QUEST, questIndex) then
				local steps = WORLD_MAP_QUEST_BREADCRUMBS:GetSteps(questIndex)
				if steps then
					for stepIndex, conditions in pairs(steps) do
						for conditionIndex, target in pairs(conditions) do
							if target.pinType == pinType and type(target.isBreadcrumb) == "boolean" and not TargetRejection(target, px, py)
								and GetJournalQuestConditionInfo(questIndex, stepIndex, conditionIndex) == description then
								local name = GetJournalQuestName(questIndex)
								if type(name) == "string" and name ~= "" then
									count = count + 1
									match = (target.isBreadcrumb and "Possible transition: " or "Possible direct objective: ") .. name
								end
							end
						end
					end
				end
			end
		end
		if count == 1 then return match end
	end
	local function Hide()
		if glyph then glyph:SetHidden(true) end
		for _, cue in ipairs(questGlyphs) do cue:SetHidden(true) end
		if details then details:SetHidden(true) end
		if details2 then details2:SetHidden(true) end
		if distance then distance:SetHidden(true) end
	end

	local function UpdateDiagnostic()
		if not diagnostic or not settings.mapDiagnosticsEnabled then return end
		local now = GetFrameTimeMilliseconds()
		if now < nextDiagnostic then return end
		nextDiagnostic = now + 1000
		local lines = {}
		if questError then
			lines[1] = "Quest data unavailable: " .. questError
		else
			local px, py, _, shown, symbolic = GetMapPlayerPosition("player")
			local heading, width = GetPlayerCameraHeading(), compass:GetWidth()
			local validPlayer = shown and not symbolic and IsFinite(px) and IsFinite(py) and px >= 0 and px <= 1 and py >= 0 and py <= 1
				and IsFinite(heading) and IsFinite(width) and width > 0
			local quests, records, eligible, pending, rejected = 0, 0, 0, 0, {}
			for index = 1, MAX_JOURNAL_QUESTS do
				if IsValidQuestIndex(index) and GetTrackedIsAssisted(TRACK_TYPE_QUEST, index) then
					quests = quests + 1
					local steps = WORLD_MAP_QUEST_BREADCRUMBS:GetSteps(index)
					if not steps then pending = pending + 1 else
						for _, conditions in pairs(steps) do
							for _, target in pairs(conditions) do
								records = records + 1
								local reason = TargetRejection(target, px, py)
								if reason then rejected[reason] = (rejected[reason] or 0) + 1 else eligible = eligible + 1 end
							end
						end
					end
				end
			end
			lines[1] = string.format("Map match: %s | Player valid: %s | Cue on: %s",
				tostring(DoesCurrentMapMatchMapForPlayerLocation()), tostring(not not validPlayer), tostring(not not settings.questCompassEnabled))
			lines[2] = string.format("Quests: %d | No cache: %d | Records: %d | Eligible: %d", quests, pending, records, eligible)
			lines[3] = string.format("First rejection: type=%d world=%d symbolic=%d coords=%d same=%d",
				rejected.type or 0, rejected.world or 0, rejected.symbolic or 0, rejected.coordinates or 0, rejected.coincident or 0)
			lines[4] = string.format("Radius rejected: missing/invalid=%d nonzero=%d",
				rejected["radius missing/invalid"] or 0, rejected["radius nonzero"] or 0)
		end
		local manager = type(ZO_WorldMap_GetPinManager) == "function" and ZO_WorldMap_GetPinManager()
		local points, areas, invalid = 0, 0, 0
		local mapSummary = "Map pin data unavailable"
		if manager and type(manager.ActiveObjectIterator) == "function" then
			for _, pin in manager:ActiveObjectIterator() do
				if type(pin.IsQuest) ~= "function" or type(pin.IsAssisted) ~= "function" or type(pin.IsLocationValid) ~= "function" or type(pin.ShouldShowPin) ~= "function" then
					mapSummary = "Map pin methods unavailable"
					invalid = nil
					break
				end
				if pin:IsQuest() and pin:IsAssisted() then
					if not pin:IsLocationValid() then invalid = invalid + 1
					elseif pin:ShouldShowPin() then points = points + 1 else areas = areas + 1 end
				end
			end
			if invalid then mapSummary = string.format("Map pins: point=%d, area-only=%d, invalid=%d", points, areas, invalid) end
		end
		local center = "Centered pin API unavailable"
		if type(compass.GetNumCenterOveredPins) == "function" and type(compass.GetCenterOveredPinInfo) == "function" then
			local types, total = {}, compass:GetNumCenterOveredPins()
			for index = 1, math.min(total, 6) do
				local _, pinType, _, _, _, suppressed = compass:GetCenterOveredPinInfo(index)
				types[#types + 1] = tostring(pinType) .. (suppressed and "*" or "")
			end
			center = "Centered types (* suppressed): " .. (#types > 0 and table.concat(types, ", ") or "none") .. (total > 6 and " (+more)" or "")
		end
		lines[#lines + 1] = mapSummary
		lines[#lines + 1] = center
		diagnostic:SetText(table.concat(lines, "\n"))
		diagnostic:SetHidden(false)
	end

	local function Update()
		Hide()
		UpdateDiagnostic()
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
									if not TargetRejection(target, px, py) then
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
		local suppressedWaypoint, selectedDescription, selectedDistance, selectedType = false, nil, nil, nil
		local questTypes = ZO_MapPin and ZO_MapPin.ASSISTED_PIN_TYPES
		local centeredQuests = 0
		for index = 1, compass:GetNumCenterOveredPins() do
			local description, pinType, centimeters, _, _, suppressed = compass:GetCenterOveredPinInfo(index)
			if hasWaypoint and settings.waypointDistanceEnabled and not waypointDistanceError and pinType == MAP_PIN_TYPE_PLAYER_WAYPOINT then
				if suppressed then
					suppressedWaypoint = true
				else
					selectedDescription, selectedDistance, selectedType = description, centimeters, pinType
					break
				end
			elseif settings.questDistanceEnabled and type(questTypes) == "table" and questTypes[pinType] and not suppressed then
				centeredQuests = centeredQuests + 1
				if not selectedType then selectedDescription, selectedDistance, selectedType = description, centimeters, pinType end
			end
		end
		if selectedType then
			local description, centimeters = selectedDescription, selectedDistance
			if IsFinite(centimeters) and centimeters >= 0 and centimeters < 214748364700 then
				distance:SetText(FormatDistance(centimeters))
				distance:SetHidden(false)
				if details then
					local hasDescription = settings.showPinDesc and type(description) == "string" and description ~= ""
					if settings.showPinType then
						local label = PinTypeLabel(selectedType)
						if settings.questGuidanceContext and centeredQuests == 1 and questTypes and questTypes[selectedType] then
							label = QuestContext(selectedType, description) or label
						end
						details:SetText(label)
						details:SetHidden(false)
						if hasDescription then details2:SetText(description) details2:SetHidden(false) end
					elseif hasDescription then
						details:SetText(description)
						details:SetHidden(false)
					end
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
			if diagnostic then diagnostic:SetHidden(true) end
			nextDiagnostic = 0
		end
	end
	container:SetHandler("OnEffectivelyShown", Sync)
	container:SetHandler("OnEffectivelyHidden", Sync)

	return function(newSettings)
		settings = newSettings
		local enabled = settings.enabled
		if settings.enabled and settings.mapDiagnosticsEnabled then
			if not CT_LABEL or not TEXT_ALIGN_CENTER or not TEXT_WRAP_MODE_ELLIPSIS or type(GetFrameTimeMilliseconds) ~= "function" then
				if not debugReported then d("ESO Maxx map diagnostics unavailable: required label constants or frame clock missing.") debugReported = true end
			elseif not diagnostic then
				diagnostic = WINDOW_MANAGER:CreateControl(nil, container, CT_LABEL)
				diagnostic:SetMouseEnabled(false)
				diagnostic:SetKeyboardEnabled(false)
				diagnostic:SetFont("ZoFontGamepadBold34")
				diagnostic:SetColor(1, 1, 1, 1)
				diagnostic:SetDimensions(1100, 300)
				diagnostic:SetScale(0.75)
				diagnostic:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
				diagnostic:SetMaxLineCount(6)
				diagnostic:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
				diagnostic:SetAnchor(TOP, compass, BOTTOM, 0, 100)
			end
		end
		if diagnostic and not settings.mapDiagnosticsEnabled then diagnostic:SetHidden(true) nextDiagnostic = 0 end
		if enabled and settings.waypointEnabled and pointerError and not pointerReported then
			d("ESO Maxx waypoint pointer unavailable: " .. pointerError)
			pointerReported = true
		end
		if enabled and settings.questCompassEnabled and questError and not questCueReported then
			d("ESO Maxx quest compass cue unavailable: " .. questError)
			questCueReported = true
		end
		if enabled and settings.questGuidanceContext and settings.questDistanceEnabled and settings.showPinType and not GuidanceAvailable() and not guidanceReported then
			d("ESO Maxx quest guidance context unavailable: quest breadcrumb or journal APIs are missing.")
			guidanceReported = true
		end
		if enabled and (settings.waypointDistanceEnabled or settings.questDistanceEnabled or (settings.waypointEnabled and settings.waypointWarnings)) and distanceError and not distanceReported then
			d("ESO Maxx compass text unavailable: " .. distanceError)
			distanceReported = true
		end
		if enabled and settings.waypointDistanceEnabled and waypointDistanceError and not waypointDistanceReported then
			d("ESO Maxx waypoint distance unavailable: " .. waypointDistanceError)
			waypointDistanceReported = true
		end
		if enabled and (settings.showPinType or settings.showPinDesc) and distance and not details and not detailsReported then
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
		local effectsAvailable = enabled and ((settings.waypointEnabled and not pointerError) or (settings.questCompassEnabled and not questError)
			or (not distanceError and ((settings.waypointDistanceEnabled and not waypointDistanceError) or (settings.questDistanceEnabled and questDistanceAvailable))))
		container:SetHidden(not (effectsAvailable or (settings.enabled and settings.mapDiagnosticsEnabled and diagnostic)))
		Sync()
		if running then Update() end
	end
end
