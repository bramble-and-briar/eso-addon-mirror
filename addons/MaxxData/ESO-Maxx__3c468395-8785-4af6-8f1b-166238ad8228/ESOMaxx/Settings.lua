local ADDON_NAME = "ESOMaxx"
local markerImages = {
	"EsoUI/Art/Miscellaneous/list_sortUp.dds",
	"EsoUI/Art/MapPins/UI_Worldmap_pin_customDestination_white.dds",
	"EsoUI/Art/TargetMarkers/Gamepad/Target_Blue_Square.dds",
	"EsoUI/Art/TargetMarkers/Gamepad/Target_Gold_Star.dds",
	"EsoUI/Art/TargetMarkers/Gamepad/Target_Green_Circle.dds",
	"EsoUI/Art/TargetMarkers/Gamepad/Target_Orange_Triangle.dds",
	"EsoUI/Art/TargetMarkers/Gamepad/Target_Pink_Moons.dds",
	"EsoUI/Art/TargetMarkers/Gamepad/Target_Purple_Oblivion.dds",
	"EsoUI/Art/TargetMarkers/Gamepad/Target_Red_Weapons.dds",
	"EsoUI/Art/TargetMarkers/Gamepad/Target_White_Skull.dds",
}
for index = 1, 78 do
	markerImages[#markerImages + 1] = string.format("EsoUI/Art/Armory/BuildIcons/buildIcon_%d.dds", index)
end
local positionMarkerImages = { "EsoUI/Art/MapPins/UI-WorldMapPlayerPip.dds" }
for _, image in ipairs(markerImages) do positionMarkerImages[#positionMarkerImages + 1] = image end
local legacyMarkerImages = {
	["EsoUI/Art/Compass/quest_icon_assisted.dds"] = true,
	["EsoUI/Art/Compass/repeatableQuest_icon_assisted.dds"] = true,
}

local function MarkerIndex(path, images)
	for index, image in ipairs(images or markerImages) do
		if image == path then return index end
	end
end

local loreEndingItems = {
	loreReaderPageEnding = { { name = "End of page" }, { name = "End" }, { name = "Next" }, { name = "More" }, { name = "None" } },
	loreReaderLoreEnding = { { name = "End of Lore" }, { name = "The End" }, { name = "Done" }, { name = "Finished" }, { name = "None" } },
}

local defaults = {
	enabled = true,
	inWorldQuestEnabled = true,
	inWorldQuestSize = 200,
	inWorldQuestStyle = "Native",
	inWorldQuestImage = markerImages[1],
	inWorldQuestPulse = false,
	inWorldSimpleSize = 200,
	inWorldDirectStyle = "Native",
	inWorldDirectImage = markerImages[1],
	inWorldTransitionStyle = "Native",
	inWorldTransitionImage = markerImages[1],
	questGuidanceContext = true,
	antiquitiesEnabled = true,
	lightingMemento = 341,
	lightingScheduleEnabled = false,
	lightingStart = 1320,
	lightingEnd = 240,
	lightingResetAtBoundary = true,
	lightingOverride = 2,
	lightingOverrideExpiry = 0,
	lightingShowClock = true,
	lightingClockOffsetX = 400,
	lightingClockOffsetY = 460,
	loreReaderEnabled = true,
	loreReaderAutomatic = true,
	loreReaderAutoRead = false,
	loreReaderInterrupt = true,
	loreReaderInterruptDelay = 0.25,
	loreReaderTutorial = true,
	loreReaderPageEnding = "End",
	loreReaderLoreEnding = "End of Lore",
	loreReaderFont = "Sans",
	loreReaderSize = 36,
	loreReaderTextRed = 1, loreReaderTextGreen = 1, loreReaderTextBlue = 1, loreReaderTextAlpha = 1,
	loreReaderBackgroundRed = 0, loreReaderBackgroundGreen = 0, loreReaderBackgroundBlue = 0, loreReaderBackgroundAlpha = 1,
	mapMagnifierEnabled = true,
	mapMagnifierMaximum = 500,
	mapMagnifierInitialEnabled = false,
	mapMagnifierInitial = 200,
	mapMagnifierShowZoom = true,
	mapMagnifierZoomOffsetX = 290,
	mapMagnifierZoomOffsetY = 440,
	questMarkersEnabled = true,
	questMotion = "Shrink",
	questFlareMin = 50,
	questFlareMax = 150,
	questFlareTime = 1,
	flareSettingsMigrated = false,
	mapWaypointEnabled = true,
	mapWaypointMotion = "Grow",
	mapFlareMin = 50,
	mapFlareMax = 150,
	mapFlareTime = 1,
	positionPinFlareEnabled = true,
	positionPinFlareDefaultMigrated = false,
	positionPinFlareMotion = "Traveling",
	positionPinFlareMarker = positionMarkerImages[1],
	positionPinFlareMin = 50,
	positionPinFlareSize = 50,
	positionPinFlareDistance = 500,
	positionPinFlareTime = 1,
	positionPinFlareRed = 1,
	positionPinFlareGreen = 1,
	positionPinFlareBlue = 1,
	positionPinFlareAlpha = 1,
	count = 6,
	diameter = 72,
	spacing = 10,
	stroke = 15,
	interval = 0.25,
	rainbow = false,
	red = 0,
	green = 1,
	blue = 0,
	alpha = 1,
	waypointEnabled = true,
	questCompassEnabled = true,
	questCompassMarker = markerImages[1],
	questCompassSize = 100,
	questCompassOffset = -20,
	questCompassUseImageColors = false,
	questCompassRed = 0,
	questCompassGreen = 1,
	questCompassBlue = 0,
	questCompassAlpha = 1,
	waypointDistanceEnabled = true,
	questDistanceEnabled = true,
	showPinDetails = false,
	showPinType = true,
	showPinDesc = true,
	pinTextMigrated = false,
	debuggingEnabled = false,
	mapDiagnosticsEnabled = false,
	waypointWarnings = false,
	waypointTextScale = 150,
	waypointOffset = -100,
	waypointSize = 100,
	waypointPointerOffset = -20,
	waypointMarker = markerImages[1],
	waypointUseImageColors = false,
	waypointRed = 75 / 255,
	waypointGreen = 0,
	waypointBlue = 130 / 255,
	waypointAlpha = 1,
	waypointColorMigrated = false,
}

local ranges = {
	lightingStart = { 0, 1410, 30 },
	lightingEnd = { 0, 1410, 30 },
	lightingOverride = { 0, 2, 1 },
	lightingOverrideExpiry = { 0, 100000000000, 1 },
	lightingClockOffsetX = { -820, 1000, 5 },
	lightingClockOffsetY = { -410, 500, 5 },
	loreReaderSize = { 24, 72, 2 },
	loreReaderInterruptDelay = { 0, 5, 0.25 },
	loreReaderTextRed = { 0, 1 }, loreReaderTextGreen = { 0, 1 }, loreReaderTextBlue = { 0, 1 }, loreReaderTextAlpha = { 0, 1 },
	loreReaderBackgroundRed = { 0, 1 }, loreReaderBackgroundGreen = { 0, 1 }, loreReaderBackgroundBlue = { 0, 1 }, loreReaderBackgroundAlpha = { 0, 1 },
	mapMagnifierMaximum = { 100, 500, 25 },
	mapMagnifierInitial = { 100, 500, 25 },
	inWorldQuestSize = { 100, 500, 25 },
	inWorldSimpleSize = { 100, 500, 25 },
	mapMagnifierZoomOffsetX = { -820, 1000, 5 },
	mapMagnifierZoomOffsetY = { -410, 500, 5 },
	count = { 1, 12, 1 },
	diameter = { 32, 200, 1 },
	spacing = { 0, 30, 1 },
	stroke = { 1, 25, 1 },
	interval = { 0.1, 2, 0.05 },
	questFlareMin = { 35, 530, 5, 32, 1 }, questFlareMax = { 35, 530, 5, 32, 1 },
	mapFlareMin = { 35, 530, 5, 32, 1 }, mapFlareMax = { 35, 530, 5, 32, 1 },
	questFlareTime = { 0.25, 24, 0.25, 0.1, 0.05 }, mapFlareTime = { 0.25, 24, 0.25, 0.1, 0.05 },
	positionPinFlareMin = { 25, 200, 5, 24, 1 }, positionPinFlareSize = { 25, 200, 5, 24, 1 }, positionPinFlareDistance = { 10, 530, 5, 8, 1 },
	positionPinFlareTime = { 0.25, 24, 0.25, 0.1, 0.05 },
	waypointTextScale = { 50, 200, 10 },
	waypointOffset = { -500, 500, 5 },
	waypointSize = { 50, 300, 10 },
	waypointPointerOffset = { -850, 100, 5 },
	questCompassSize = { 50, 300, 10 }, questCompassOffset = { -850, 100, 5 },
	questCompassRed = { 0, 1 }, questCompassGreen = { 0, 1 }, questCompassBlue = { 0, 1 }, questCompassAlpha = { 0, 1 },
	red = { 0, 1 }, green = { 0, 1 }, blue = { 0, 1 }, alpha = { 0, 1 },
	waypointRed = { 0, 1 }, waypointGreen = { 0, 1 }, waypointBlue = { 0, 1 }, waypointAlpha = { 0, 1 },
	positionPinFlareRed = { 0, 1 }, positionPinFlareGreen = { 0, 1 },
	positionPinFlareBlue = { 0, 1 }, positionPinFlareAlpha = { 0, 1 },
}

local profileFields = {}
local profileDefaults = { Enabled = true, Size = 200, ObjectiveStyle = "Native", ObjectiveImage = markerImages[1], ObjectiveColor = "Magenta", ObjectivePulse = "Native",
	TransitionStyle = "Native", TransitionImage = markerImages[1], TransitionColor = "Magenta", TransitionPulse = "Native" }
for _, entry in ipairs(ESOMaxxFloatingMarkers.Types) do
	for field, value in pairs(profileDefaults) do
		local key = "inWorld_" .. entry.key .. "_" .. field
		profileFields[key] = field
		defaults[key] = field == "Size" and not entry.existing and 100 or value
	end
end

local function Fail(message)
	error("ESO Maxx settings: " .. message, 0)
end

local function Validate(key, value, loading)
	local field = profileFields[key]
	if field then
		if field == "Size" then
			if type(value) ~= "number" or value ~= value or value < 100 or value > 500 or (value - 100) % 25 ~= 0 then Fail("invalid " .. key .. ": " .. tostring(value)) end
		elseif field == "Enabled" then
			if type(value) ~= "boolean" then Fail("invalid " .. key .. ": " .. tostring(value)) end
		elseif field:find("Pulse", 1, true) then
			if value ~= "Native" and value ~= "On" and value ~= "Off" then Fail("invalid " .. key .. ": " .. tostring(value)) end
		elseif field:find("Style", 1, true) then
			if value ~= "Native" and value ~= "Custom" and value ~= "Maxx" then Fail("invalid " .. key .. ": " .. tostring(value)) end
		elseif field:find("Image", 1, true) then
			if type(value) ~= "string" or not MarkerIndex(value) then Fail("invalid " .. key .. ": " .. tostring(value)) end
		elseif field:find("Color", 1, true) then
			local found = false
			for _, color in ipairs(ESOMaxxFloatingMarkers.Colors) do if color == value then found = true end end
			if not found then Fail("invalid " .. key .. ": " .. tostring(value)) end
		end
		return
	end
	local range = ranges[key]
	if range then
		-- Values saved by earlier versions may sit below the new minimum or between the new steps; keep them as saved.
		local low, step = range[1], range[3]
		if loading and range[4] then low, step = range[4], range[5] end
		if type(value) ~= "number" or value ~= value or value < low or value > range[2] then
			Fail("invalid " .. key .. ": " .. tostring(value))
		end
		if step then
			local steps = (value - low) / step
			if math.abs(steps - math.floor(steps + 0.5)) > 0.00001 then
				Fail("invalid increment for " .. key .. ": " .. tostring(value))
			end
		end
	elseif key == "lightingMemento" then
		if not ESOMaxxLighting.Memento(value) then Fail("unsupported memento: " .. tostring(value)) end
	elseif loreEndingItems[key] then
		for _, item in ipairs(loreEndingItems[key]) do if item.name == value then return end end
		Fail("invalid " .. key .. ": " .. tostring(value))
	elseif key == "loreReaderFont" then
		if value ~= "Sans" and value ~= "Serif" then Fail("invalid loreReaderFont: " .. tostring(value)) end
	elseif key == "waypointMarker" or key == "questCompassMarker" or key == "positionPinFlareMarker" or key == "inWorldQuestImage" or key == "inWorldDirectImage" or key == "inWorldTransitionImage" then
		local images = key == "positionPinFlareMarker" and positionMarkerImages or markerImages
		if type(value) ~= "string" or not MarkerIndex(value, images) then Fail("unsupported image: " .. tostring(value)) end
	elseif key == "inWorldQuestStyle" or key == "inWorldDirectStyle" or key == "inWorldTransitionStyle" then
		if value ~= "Native" and value ~= "Custom" then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif key == "questMotion" or key == "mapWaypointMotion" or key == "positionPinFlareMotion" then
		if value ~= "Grow" and value ~= "Shrink" and value ~= "Static" and not (key == "positionPinFlareMotion" and value == "Traveling") then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif (key == "enabled" or key == "inWorldQuestEnabled" or key == "inWorldQuestPulse" or key == "questGuidanceContext" or key == "antiquitiesEnabled" or key == "lightingScheduleEnabled" or key == "lightingResetAtBoundary" or key == "lightingShowClock" or key == "loreReaderEnabled" or key == "loreReaderAutomatic" or key == "loreReaderAutoRead" or key == "loreReaderInterrupt" or key == "loreReaderTutorial" or key == "mapMagnifierEnabled" or key == "mapMagnifierInitialEnabled" or key == "mapMagnifierShowZoom" or key == "questMarkersEnabled" or key == "rainbow" or key == "waypointEnabled"
		or key == "showPinType" or key == "showPinDesc" or key == "pinTextMigrated" or key == "debuggingEnabled" or key == "mapDiagnosticsEnabled"
		or key == "flareSettingsMigrated" or key == "mapWaypointEnabled" or key == "waypointDistanceEnabled" or key == "questDistanceEnabled" or key == "showPinDetails" or key == "waypointWarnings" or key == "waypointColorMigrated" or key == "waypointUseImageColors" or key == "questCompassEnabled" or key == "questCompassUseImageColors" or key == "positionPinFlareEnabled" or key == "positionPinFlareDefaultMigrated") and type(value) ~= "boolean" then
		Fail("invalid " .. key .. ": " .. tostring(value))
	end
end

local function Status(settings)
	local reasons = {}
	if not settings.enabled then reasons[#reasons + 1] = "ESO Maxx is off" end
	if not settings.questMarkersEnabled then reasons[#reasons + 1] = "quest flares are off" end
	if not settings.rainbow and settings.alpha == 0 then reasons[#reasons + 1] = "single color is transparent" end
	if #reasons == 0 then return "Flares on" end
	return "Flares off: " .. table.concat(reasons, "; ")
end

local function Description(label, help)
	local heading = label:gsub("(%a)([%w]*)", function(first, rest) return first:upper() .. rest end)
	return heading .. "\n\n" .. help
end

function ESOMaxxInitializeSettings(onChange, version)
	if type(version) ~= "string" or version == "" then Fail("add-on version is unavailable") end
	if not ZO_SavedVars or type(ZO_SavedVars.NewAccountWide) ~= "function" then
		Fail("required API unavailable: ZO_SavedVars.NewAccountWide")
	end
	local lib = LibHarvensAddonSettings
	if not lib or type(lib.AddAddon) ~= "function" then
		Fail("LibHarvensAddonSettings is required and must be enabled")
	end
	local saved = ZO_SavedVars:NewAccountWide("ESOMaxxSavedVariables", 1, nil, {})
	local fresh = saved.enabled == nil
	local migrateMapDiagnostics = saved.mapDiagnosticsEnabled == nil
	local migrateWorldProfiles = saved.inWorldProfilesMigrated == nil
	local migrateWorldSimple = saved.inWorldSimpleMigrated == nil
	local hadWorldSettings = saved.inWorldProfilesMigrated ~= nil or saved.inWorldQuestSize ~= nil
	saved = ZO_SavedVars:NewAccountWide("ESOMaxxSavedVariables", 1, nil, defaults)
	if migrateWorldProfiles then
		for _, entry in ipairs(ESOMaxxFloatingMarkers.Types) do
			if entry.existing then
				local prefix = "inWorld_" .. entry.key .. "_"
				saved[prefix .. "Size"] = saved.inWorldQuestSize
				saved[prefix .. "ObjectiveStyle"] = saved.inWorldQuestStyle
				saved[prefix .. "ObjectiveImage"] = saved.inWorldQuestImage
				saved[prefix .. "ObjectivePulse"] = saved.inWorldQuestPulse and "On" or "Native"
				saved[prefix .. "TransitionPulse"] = saved.inWorldQuestPulse and "On" or "Native"
			end
		end
		saved.inWorldProfilesMigrated = true
	end
	if migrateWorldSimple then
		if not fresh and hadWorldSettings then
			local reference = "inWorld_ASSISTED_QUEST_CONDITION_"
			saved.inWorldSimpleSize = saved[reference .. "Size"]
			for _, form in ipairs({ { "Objective", "Direct" }, { "Transition", "Transition" } }) do
				local selected, conflict
				for _, entry in ipairs(ESOMaxxFloatingMarkers.Types) do
					local prefix = "inWorld_" .. entry.key .. "_" .. form[1]
					if saved[prefix .. "Style"] == "Custom" then
						local image = saved[prefix .. "Image"]
						if selected and selected ~= image then conflict = true else selected = image end
					end
				end
				if selected and not conflict then
					saved["inWorld" .. form[2] .. "Style"], saved["inWorld" .. form[2] .. "Image"] = "Custom", selected
				elseif conflict then
					d("ESO Maxx: multiple " .. form[2]:lower() .. " images were saved; select your preferred image in In-World Quest Markers.")
				end
			end
			d("ESO Maxx: in-world marker controls are simplified; review size and images. Previous per-type preferences remain saved but are no longer applied.")
		end
		saved.inWorldSimpleMigrated = true
	end
	if migrateMapDiagnostics then saved.mapDiagnosticsEnabled = saved.debuggingEnabled end
	if fresh then
		saved.flareSettingsMigrated = true
		saved.waypointColorMigrated = true
		saved.pinTextMigrated = true
	end
	if legacyMarkerImages[saved.waypointMarker] and not MarkerIndex(saved.waypointMarker) then
		markerImages[#markerImages + 1] = saved.waypointMarker
	end
	local legacyCountOff = saved.count == 0
	local legacyStrokeOff = saved.stroke == 0
	local pointerOffset = saved.waypointPointerOffset
	if type(pointerOffset) == "number" and pointerOffset >= -1000 and pointerOffset <= 200 and pointerOffset % 10 == 0 then
		pointerOffset = math.max(-850, math.min(100, pointerOffset))
	end
	local positionSize = saved.positionPinFlareSize
	if type(positionSize) == "number" and positionSize > 200 and positionSize <= 300 and positionSize % 1 == 0 then
		positionSize = 200
	end
	for _, legacy in ipairs({ { "mapMagnifierZoomOffsetX", -1000, 1000 }, { "mapMagnifierZoomOffsetY", -600, 600 } }) do
		local key, low, high = unpack(legacy)
		local value = saved[key]
		if type(value) == "number" and value >= low and value <= high and value % 10 == 0 then
			saved[key] = math.max(ranges[key][1], math.min(ranges[key][2], value))
		end
	end
	for key in pairs(defaults) do
		if key == "waypointPointerOffset" then
			Validate(key, pointerOffset, true)
		elseif key == "positionPinFlareSize" then
			Validate(key, positionSize, true)
		elseif not ((key == "count" and legacyCountOff) or (key == "stroke" and legacyStrokeOff)) then
			Validate(key, saved[key], true)
		end
	end
	saved.waypointPointerOffset = pointerOffset
	saved.positionPinFlareSize = positionSize
	if saved.positionPinFlareMin > positionSize then Fail("position flare minimum exceeds maximum") end
	if not saved.positionPinFlareDefaultMigrated then
		saved.positionPinFlareEnabled = true
		saved.positionPinFlareDefaultMigrated = true
	end
	if not saved.pinTextMigrated then
		saved.showPinDesc = saved.showPinDetails
		saved.pinTextMigrated = true
	end
	if legacyCountOff or legacyStrokeOff then
		saved.questMarkersEnabled = false
		if legacyCountOff then saved.count = 1 end
		if legacyStrokeOff then saved.stroke = 1 end
	end
	if not saved.flareSettingsMigrated then
		saved.questFlareMin = saved.diameter
		saved.questFlareMax = saved.diameter + (saved.count - 1) * saved.spacing
		saved.questFlareTime = math.floor(saved.interval * saved.count * 20 + 0.5) / 20
		saved.flareSettingsMigrated = true
	end
	if saved.questFlareMin > saved.questFlareMax or saved.mapFlareMin > saved.mapFlareMax then
		Fail("flare minimum exceeds maximum")
	end
	if not saved.waypointColorMigrated then
		saved.waypointRed, saved.waypointGreen, saved.waypointBlue, saved.waypointAlpha = saved.red, saved.green, saved.blue, saved.alpha
		saved.waypointColorMigrated = true
	end
	local panel = lib:AddAddon("ESO Maxx", { allowDefaults = true, allowRefresh = true, defaultsFunction = function()
		for key in pairs(profileFields) do saved[key] = defaults[key] end
		onChange(saved)
	end })
	if not panel or type(panel.AddSetting) ~= "function" then Fail("could not create settings panel") end

	-- LibHarvensAddonSettings' own reset indexes a function-valued items list (Lighting memento) and
	-- needs an on-screen row for dropdowns and pickers. This reset applies the default without either.
	local addSetting = panel.AddSetting
	function panel:AddSetting(params)
		local setting = addSetting(self, params)
		local isDropdown = params.type == lib.ST_DROPDOWN
		if type(setting) == "table" and (isDropdown or (lib.ST_ICONPICKER and params.type == lib.ST_ICONPICKER)) then
			function setting:ResetToDefaults()
				local items = type(self.items) == "function" and self.items(self) or self.items or {}
				local default = self.default
				if isDropdown and default == nil then return end
				if not isDropdown and default == nil then default = 1 end
				if type(self.SetValue) == "function" then self:SetValue(default) end
				if isDropdown then
					local selected
					for _, item in ipairs(items) do if item.name == default then selected = item break end end
					self.setFunction(nil, default, selected)
				else
					self.setFunction(nil, default, items[default])
				end
			end
		end
		return setting
	end

	local function Changed()
		onChange(saved)
		if panel.selected and type(panel.UpdateControls) == "function" then panel:UpdateControls() end
	end
	local function Set(key, value)
		Validate(key, value)
		saved[key] = value
		if key == "questFlareMin" and value > saved.questFlareMax then saved.questFlareMax = value end
		if key == "questFlareMax" and value < saved.questFlareMin then saved.questFlareMin = value end
		if key == "mapFlareMin" and value > saved.mapFlareMax then saved.mapFlareMax = value end
		if key == "mapFlareMax" and value < saved.mapFlareMin then saved.mapFlareMin = value end
		if key == "positionPinFlareMin" and value > saved.positionPinFlareSize then saved.positionPinFlareSize = value end
		if key == "positionPinFlareSize" and value < saved.positionPinFlareMin then saved.positionPinFlareMin = value end
		if key == "lightingScheduleEnabled" or key == "lightingStart" or key == "lightingEnd" or key == "lightingResetAtBoundary" then
			ESOMaxxLighting.ScheduleChanged(saved)
		end
		Changed()
	end
	local function Add(kind, label, help, key, extra)
		local item = extra or {}
		if item.unit == " UI units" then
			item.unit = ""
			if not help:find("UI units", 1, true) then help = help .. " Values are in UI units." end
		elseif item.unit == " seconds" then
			item.unit = "s"
		end
		item.type, item.label, item.tooltip = kind, label, Description(label, help)
		item.getFunction = function() return saved[key] end
		item.setFunction = function(value) Set(key, value) end
		item.default = defaults[key]
		panel:AddSetting(item)
	end

	local motionItems = { { name = "Grow" }, { name = "Shrink" }, { name = "Static" } }
	local positionMotionItems = { { name = "Traveling" }, { name = "Grow" }, { name = "Shrink" }, { name = "Static" } }
	local function AddMotion(label, key)
		if not lib.ST_DROPDOWN then Fail("LibHarvensAddonSettings dropdown unavailable") end
		local isPosition = key == "positionPinFlareMotion"
		local items = isPosition and positionMotionItems or motionItems
		local help = isPosition and "Traveling moves outward; Grow and Shrink change size and fade before restarting. Static stays at maximum size. Default: Traveling."
			or "Choose Grow, Shrink, or Static. Static stays at the maximum size. Grow and Shrink fade briefly before restarting."
		panel:AddSetting({ type = lib.ST_DROPDOWN, label = label,
			tooltip = Description(label, help),
			items = items, default = defaults[key],
			getFunction = function()
				for _, item in ipairs(items) do if item.name == saved[key] then return item end end
			end,
			setFunction = function(_, name) Set(key, name) end,
		})
	end

	local function AddMarkerPicker(label, key, disable)
		if not lib.ST_ICONPICKER then
			local unavailable = label:gsub(" style$", "") .. " picker unavailable"
			d("ESO Maxx: " .. unavailable .. "; update LibHarvensAddonSettings.")
			panel:AddSetting({ type = lib.ST_LABEL, label = unavailable, canSelect = true,
				tooltip = Description(unavailable, "Update LibHarvensAddonSettings to choose an image.") })
			return
		end
		local picker
		local images = key == "positionPinFlareMarker" and positionMarkerImages or markerImages
		local function MarkerDescription()
			local legacy = legacyMarkerImages[saved[key]] and "\nPrevious selection; removed from the regular list as a duplicate." or ""
			return Description(label, "Image " .. MarkerIndex(saved[key], images) .. " of " .. #images
				.. ": " .. saved[key] .. legacy .. "\nImages can resemble ESO target markers; choose one that is clear to you.")
		end
		picker = panel:AddSetting({ type = lib.ST_ICONPICKER, label = label, items = images, default = 1, disable = disable,
			tooltip = MarkerDescription,
			getFunction = function() return MarkerIndex(saved[key], images) end,
			setFunction = function(_, index, image)
				if type(index) ~= "number" or images[index] ~= image or not image then Fail("invalid image selection: " .. tostring(index)) end
				Set(key, image)
				if lib.list and type(lib.list.GetSelectedData) == "function" and lib.list:GetSelectedData() == picker then
					if not GAMEPAD_TOOLTIPS or type(GAMEPAD_TOOLTIPS.LayoutSettingTooltip) ~= "function" or not GAMEPAD_LEFT_TOOLTIP then
						d("ESO Maxx: " .. label .. " description could not refresh; revisit the setting.")
					else
						GAMEPAD_TOOLTIPS:LayoutSettingTooltip(GAMEPAD_LEFT_TOOLTIP, MarkerDescription(), "")
					end
				end
			end,
		})
	end

	Add(lib.ST_CHECKBOX, "ESO Maxx", "Turn all ESO Maxx effects on or off. Default: On.", "enabled")
	local function WrapSelector(setting)
		local update = setting.UpdateControl
		function setting:UpdateControl()
			if self.control then
				local dropdown = self.control:GetDropDown()
				if not dropdown or type(dropdown.SetAllowWrapping) ~= "function" then Fail("lighting selector wrapping is unavailable") end
				dropdown:SetAllowWrapping(true)
			end
			update(self)
		end
		return setting
	end
	local lightingModes = { { name = "Force On", override = 1 }, { name = "Force Off", override = 2 }, { name = "Use Schedule", override = 0 } }
	local lightingSetting = WrapSelector(panel:AddSetting({ type = lib.ST_DROPDOWN, label = "Lighting", tooltip = Description("Lighting", "The quick state setter. Force On refreshes the selected memento; Force Off stops refreshes and lets the existing effect expire. Both override the Scheduling settings until you choose Use Schedule or, when Return to schedule at boundary is on, until the next scheduled start or end after you choose the mode or change a schedule setting. Use Schedule clears the override immediately; with Scheduling off, lighting stays off. Requires ESO Maxx. Default: Force Off."),
		items = lightingModes, default = "Force Off",
		getFunction = function()
			ESOMaxxLighting.Current(saved)
			for _, item in ipairs(lightingModes) do if item.override == saved.lightingOverride then return item end end
		end,
		setFunction = function(_, name)
			for _, item in ipairs(lightingModes) do
				if item.name == name then
					if item.override == 0 then ESOMaxxLighting.Reset(saved)
					else ESOMaxxLighting.SetManual(saved, item.override == 1) end
					Changed()
					return
				end
			end
			Fail("invalid Lighting: " .. tostring(name))
		end,
		disable = function() return not saved.enabled or type(GetTimeStamp) ~= "function" end }))
	local function MementoItems()
		if type(IsCollectibleUnlocked) ~= "function" or type(GetCollectibleCategoryType) ~= "function" or not COLLECTIBLE_CATEGORY_TYPE_MEMENTO then
			Fail("memento ownership APIs are unavailable")
		end
		local items = {}
		for _, memento in ipairs(ESOMaxxLighting.Mementos) do
			local acquired = IsCollectibleUnlocked(memento.id) and GetCollectibleCategoryType(memento.id) == COLLECTIBLE_CATEGORY_TYPE_MEMENTO
			if acquired then items[#items + 1] = { name = memento.name, id = memento.id } end
		end
		return items
	end
	local ownedMementos = MementoItems()
	local savedAcquired = false
	for _, item in ipairs(ownedMementos) do if item.id == saved.lightingMemento then savedAcquired = true end end
	if not savedAcquired and #ownedMementos > 0 then
		d("ESO Maxx lighting: saved memento is not acquired; selecting " .. ownedMementos[1].name .. ".")
		saved.lightingMemento = ownedMementos[1].id
	end
	local function MementoDescription()
		local owned = {}
		for _, item in ipairs(MementoItems()) do owned[item.id] = true end
		local help = "Choose an owned memento used by Lighting and its schedule. Left/right wraps between the first and last choice."
		if next(owned) == nil then help = help .. " No supported mementos are acquired; this selector is unavailable." end
		for _, memento in ipairs(ESOMaxxLighting.Mementos) do
			help = help .. "\n\n" .. memento.name .. (owned[memento.id] and " - Acquired" or " - Not acquired") .. "\n" .. memento.source
		end
		return Description("Lighting memento", help .. "\n\nOther effects may be better beacons than terrain lights. Crate availability varies; do not buy crates just for this effect. Changing selection stops refreshing the previous effect but does not immediately remove it.")
	end
	WrapSelector(panel:AddSetting({ type = lib.ST_DROPDOWN, label = "Lighting memento", tooltip = MementoDescription,
		items = MementoItems, default = ownedMementos[1] and ownedMementos[1].name,
		disable = function() return #MementoItems() == 0 end,
		getFunction = function()
			for _, item in ipairs(MementoItems()) do if item.id == saved.lightingMemento then return item end end
		end,
		setFunction = function(_, name)
			for _, memento in ipairs(ESOMaxxLighting.Mementos) do
				if name == memento.name then
					for _, item in ipairs(MementoItems()) do
						if item.id == memento.id then Set("lightingMemento", item.id) return end
					end
					d("ESO Maxx lighting: " .. memento.name .. " is not acquired; selection unchanged.")
					if panel.selected then panel:UpdateControls() end
					return
				end
			end
			Fail("invalid Lighting memento: " .. tostring(name))
		end }))
	Add(lib.ST_CHECKBOX, "Show Pin Type", "Show the centered pin type in Distance +1. Requires the corresponding distance option. Default: On.", "showPinType")
	Add(lib.ST_CHECKBOX, "Show Pin Description", "Show ESO's description in Distance +1 when type is off, or Distance +2 when type is on. Empty descriptions leave the slot blank. Requires the corresponding distance option. Default: On.", "showPinDesc")
	Add(lib.ST_SLIDER, "Distance text size", "Scale quest and waypoint distance and pin details text. Default: 150%.", "waypointTextScale",
		{ min = 50, max = 200, step = 10, format = "%.0f", unit = "%" })
	Add(lib.ST_SLIDER, "Distance text vertical offset", "Move quest and waypoint distance relative to reticle: positive is up, negative is down. Details follow below. Default: -100 UI units.", "waypointOffset",
		{ min = -500, max = 500, step = 5, format = "%.0f", unit = " UI units" })
	local function AddQuestSection()
	panel:AddSetting({ type = lib.ST_SECTION, label = "Quest Flares", tooltip = Description("Quest Flares", "Quest map and compass settings.") })
	panel:AddSetting({ type = lib.ST_LABEL, label = "World Map", canSelect = false, tooltip = Description("World Map", "World-map flare settings.") })
	panel:AddSetting({ type = lib.ST_LABEL, label = function() return Status(saved) end, canSelect = true,
		tooltip = function() return Description(Status(saved), "Quest flares require ESO Maxx and Quest flares on, and a visible color.") end })
	Add(lib.ST_CHECKBOX, "Quest flares", "Show quest flares independently of waypoint features. Default: On.", "questMarkersEnabled")
	AddMotion("Quest flare motion", "questMotion")
	Add(lib.ST_SLIDER, "Quest flare minimum size", "Minimum point size. For areas, the difference between sizes controls the outline even in Static. Raising this above maximum also raises maximum. Default: 50 UI units.", "questFlareMin",
		{ min = 35, max = 530, step = 5, format = "%.0f", unit = " UI units" })
	Add(lib.ST_SLIDER, "Quest max / static size", "Maximum point flare diameter, also used for Static. Areas extend by the difference between sizes. Lowering this below minimum also lowers minimum. Default: 150 UI units.", "questFlareMax",
		{ min = 35, max = 530, step = 5, format = "%.0f", unit = " UI units" })
	Add(lib.ST_SLIDER, "Quest flare travel time", "Seconds per Grow or Shrink cycle. Also controls rainbow color changes, including in Static. Default: 1.00 second.", "questFlareTime",
		{ min = 0.25, max = 24, step = 0.25, format = "%.2f", unit = " seconds" })
	Add(lib.ST_SLIDER, "Stroke width", "Quest flare outline thickness. Default: 15 UI units.", "stroke",
		{ min = 1, max = 25, step = 1, format = "%.0f", unit = " UI units" })
	Add(lib.ST_CHECKBOX, "Rainbow colors", "Change color each quest flare travel-time cycle when on; use the single color when off. Default: Off.", "rainbow")
	panel:AddSetting({
		type = lib.ST_COLOR, label = "Single color",
		tooltip = Description("Single color", "Quest flare color when rainbow is off. Default: opaque green. Fully transparent hides single-color flares."),
		getFunction = function() return saved.red, saved.green, saved.blue, saved.alpha end,
		setFunction = function(r, g, b, a)
			Validate("red", r) Validate("green", g) Validate("blue", b) Validate("alpha", a)
			saved.red, saved.green, saved.blue, saved.alpha = r, g, b, a
			Changed()
		end,
		default = { 0, 1, 0, 1 },
	})
	panel:AddSetting({ type = lib.ST_LABEL, label = "Compass", canSelect = false, tooltip = Description("Compass", "Quest compass settings.") })
	Add(lib.ST_CHECKBOX, "Quest compass cue", "Show available assisted-quest images below the compass. Default: On.", "questCompassEnabled")
	AddMarkerPicker("Quest marker style", "questCompassMarker")
	Add(lib.ST_SLIDER, "Quest pointer size", "Size of the quest image. Default: 100%.", "questCompassSize", { min = 50, max = 300, step = 10, format = "%.0f", unit = "%" })
	Add(lib.ST_SLIDER, "Quest pointer vertical offset", "Relative to compass bottom: positive is up, negative is down. Default: -20 UI units.", "questCompassOffset", { min = -850, max = 100, step = 5, format = "%.0f", unit = " UI units" })
	Add(lib.ST_CHECKBOX, "Quest use image colors", "Show original image colors instead of the selected tint. Transparency still applies. Default: Off.", "questCompassUseImageColors")
	panel:AddSetting({ type = lib.ST_COLOR, label = "Quest pointer color", tooltip = Description("Quest pointer color", "Quest image tint and transparency. Default: opaque green."),
		getFunction = function() return saved.questCompassRed, saved.questCompassGreen, saved.questCompassBlue, saved.questCompassAlpha end,
		setFunction = function(r, g, b, a)
			Validate("questCompassRed", r) Validate("questCompassGreen", g) Validate("questCompassBlue", b) Validate("questCompassAlpha", a)
			saved.questCompassRed, saved.questCompassGreen, saved.questCompassBlue, saved.questCompassAlpha = r, g, b, a
			Changed()
		end, default = { 0, 1, 0, 1 } })
	Add(lib.ST_CHECKBOX, "Quest distance", "Show the distance reported for a centered assisted quest pin. Uses the shared distance text size and offset. Default: On.", "questDistanceEnabled")
	end
	local function AddWaypointSection()
	panel:AddSetting({ type = lib.ST_SECTION, label = "My Waypoint", tooltip = Description("My Waypoint", "Personal waypoint map flare, pointer and distance settings.") })
	panel:AddSetting({ type = lib.ST_LABEL, label = "World Map", canSelect = false, tooltip = Description("World Map", "World-map waypoint settings.") })
	Add(lib.ST_CHECKBOX, "World map waypoint flare", "Show a separate waypoint-shaped map flare using the pointer color and transparency. Fully transparent is invisible. Its outline grows thicker with size. Default: On.", "mapWaypointEnabled")
	AddMotion("World map waypoint flare motion", "mapWaypointMotion")
	Add(lib.ST_SLIDER, "Waypoint flare minimum size", "Minimum for Grow and Shrink. Raising this above maximum also raises maximum. Default: 50 UI units.", "mapFlareMin",
		{ min = 35, max = 530, step = 5, format = "%.0f", unit = " UI units", disable = function() return saved.mapWaypointMotion == "Static" end })
	Add(lib.ST_SLIDER, "Waypoint max / static size", "Maximum map flare size, also used for Static. Lowering this below minimum also lowers minimum. Default: 150 UI units.", "mapFlareMax",
		{ min = 35, max = 530, step = 5, format = "%.0f", unit = " UI units" })
	Add(lib.ST_SLIDER, "Waypoint flare travel time", "Seconds from minimum to maximum or maximum to minimum. Default: 1.00 second.", "mapFlareTime",
		{ min = 0.25, max = 24, step = 0.25, format = "%.2f", unit = " seconds", disable = function() return saved.mapWaypointMotion == "Static" end })
	panel:AddSetting({ type = lib.ST_LABEL, label = "Compass", canSelect = false, tooltip = Description("Compass", "Waypoint compass settings.") })
	Add(lib.ST_CHECKBOX, "Waypoint compass cue", "Show the personal waypoint pointer. Default: On.", "waypointEnabled")
	AddMarkerPicker("Waypoint marker style", "waypointMarker")
	Add(lib.ST_SLIDER, "Waypoint pointer size", "Size of the waypoint image. Default: 100%.", "waypointSize",
		{ min = 50, max = 300, step = 10, format = "%.0f", unit = "%" })
	Add(lib.ST_SLIDER, "Waypoint pointer vertical offset", "Relative to compass bottom: positive is up, negative is down. Default: -20 UI units.", "waypointPointerOffset",
		{ min = -850, max = 100, step = 5, format = "%.0f", unit = " UI units" })
	Add(lib.ST_CHECKBOX, "Use image colors", "Show the image's original colors when on; apply the pointer color when off. Transparency still applies. Default: Off.", "waypointUseImageColors")
	panel:AddSetting({
		type = lib.ST_COLOR, label = "Waypoint pointer color",
		tooltip = Description("Waypoint pointer color", "Tint used when Use image colors is off. Transparency applies in either mode. Independent of quest flares. Default: opaque indigo (#4B0082)."),
		getFunction = function() return saved.waypointRed, saved.waypointGreen, saved.waypointBlue, saved.waypointAlpha end,
		setFunction = function(r, g, b, a)
			Validate("waypointRed", r) Validate("waypointGreen", g) Validate("waypointBlue", b) Validate("waypointAlpha", a)
			saved.waypointRed, saved.waypointGreen, saved.waypointBlue, saved.waypointAlpha = r, g, b, a
			Changed()
		end,
		default = { 75 / 255, 0, 130 / 255, 1 },
	})
	Add(lib.ST_CHECKBOX, "Waypoint distance", "Show centered personal waypoint distance independently of the pointer. Default: On.", "waypointDistanceEnabled")
	end
	local function AddPositionSection()
	panel:AddSetting({ type = lib.ST_SECTION, label = "Position Pin", tooltip = Description("Position Pin", "World-map flare for the player position pin.") })
	Add(lib.ST_CHECKBOX, "Position pin flare", "Show the player position flare. Default: On.", "positionPinFlareEnabled")
	AddMotion("Flare Type", "positionPinFlareMotion")
	AddMarkerPicker("Position flare style", "positionPinFlareMarker")
	Add(lib.ST_SLIDER, "Position flare minimum size", "Minimum size for Grow and Shrink. Raising it above maximum also raises maximum. Default: 50 UI units.", "positionPinFlareMin",
		{ min = 25, max = 200, step = 5, format = "%.0f", unit = " UI units", disable = function() return saved.positionPinFlareMotion == "Traveling" or saved.positionPinFlareMotion == "Static" end })
	Add(lib.ST_SLIDER, "Position max / fixed size", "Maximum size for Grow and Shrink; fixed size for Traveling and Static. Lowering it below minimum also lowers minimum. Default: 50 UI units.", "positionPinFlareSize",
		{ min = 25, max = 200, step = 5, format = "%.0f", unit = " UI units" })
	Add(lib.ST_SLIDER, "Position flare travel distance", "Traveling distance before resetting near the native player pin. Symbolic positions stay centered. Default: 500 UI units.", "positionPinFlareDistance",
		{ min = 10, max = 530, step = 5, format = "%.0f", unit = " UI units", disable = function() return saved.positionPinFlareMotion ~= "Traveling" end })
	Add(lib.ST_SLIDER, "Position flare travel time", "Seconds for a Traveling trip or a Grow or Shrink cycle. Default: 1.00 second.", "positionPinFlareTime",
		{ min = 0.25, max = 24, step = 0.25, format = "%.2f", unit = " seconds", disable = function() return saved.positionPinFlareMotion == "Static" end })
	panel:AddSetting({ type = lib.ST_COLOR, label = "Position color tint", tooltip = Description("Position color tint", "Tint for the selected image; its original colors can affect the result. Fully transparent hides the flare. Default: opaque white (no tint)."),
		getFunction = function() return saved.positionPinFlareRed, saved.positionPinFlareGreen, saved.positionPinFlareBlue, saved.positionPinFlareAlpha end,
		setFunction = function(r, g, b, a)
			Validate("positionPinFlareRed", r) Validate("positionPinFlareGreen", g) Validate("positionPinFlareBlue", b) Validate("positionPinFlareAlpha", a)
			saved.positionPinFlareRed, saved.positionPinFlareGreen, saved.positionPinFlareBlue, saved.positionPinFlareAlpha = r, g, b, a
			Changed()
		end, default = { 1, 1, 1, 1 } })
	end
	local scheduleSetting
	local function SchedulingLabel(timestamp)
		return "Scheduling (" .. ESOMaxxLighting.TimeText(timestamp) .. ")"
	end
	local function AddLightingSection()
		panel:AddSetting({ type = lib.ST_SECTION, label = "Lighting settings", tooltip = Description("Lighting settings", "Memento schedule and Tamriel clock settings. Requires ESO Maxx.") })
		scheduleSetting = panel:AddSetting({ type = lib.ST_CHECKBOX, label = function() return SchedulingLabel() end,
			tooltip = function() return Description(SchedulingLabel(), "Automatically turn lighting on between the selected Tamriel times. The label shows current Tamriel time. Default: Off. A manual override takes precedence.") end,
			getFunction = function() return saved.lightingScheduleEnabled end,
			setFunction = function(value) Set("lightingScheduleEnabled", value) end, default = defaults.lightingScheduleEnabled })
		Add(lib.ST_CHECKBOX, "Return to schedule at boundary", "Clear a forced mode at the next scheduled start or end. Off keeps it until Use Schedule is selected on the main menu. Default: On.", "lightingResetAtBoundary")
		local items = {}
		for minute = 0, 1410, 30 do items[#items + 1] = { name = string.format("%02d:%02d", math.floor(minute / 60), minute % 60), minute = minute } end
		local function AddTime(label, key, help)
			panel:AddSetting({ type = lib.ST_DROPDOWN, label = label, tooltip = Description(label, help), items = items, default = string.format("%02d:%02d", math.floor(defaults[key] / 60), defaults[key] % 60),
				disable = function() return not saved.lightingScheduleEnabled end,
				getFunction = function() return items[saved[key] / 30 + 1] end,
				setFunction = function(_, name) for _, item in ipairs(items) do if item.name == name then Set(key, item.minute) return end end Fail("invalid " .. key .. ": " .. tostring(name)) end })
		end
		AddTime("Start time", "lightingStart", "Tamriel time to start the lantern. Default: 22:00. Start and end must differ.")
		AddTime("End time", "lightingEnd", "Tamriel time to stop refreshing the lantern. Default: 04:00. Start and end must differ.")
		Add(lib.ST_CHECKBOX, "Show Tamriel time", "Show the in-game time during gameplay, independently of the memento schedule. Requires ESO Maxx. Default: On.", "lightingShowClock")

		Add(lib.ST_SLIDER, "Clock horizontal offset", "Relative to screen center: negative is left, positive is right. Values are in UI units. Default: 400.", "lightingClockOffsetX", { min = -820, max = 1000, step = 5, format = "%.0f", unit = " UI units", disable = function() return not saved.lightingShowClock end })
		Add(lib.ST_SLIDER, "Clock vertical offset", "Relative to screen center: negative is down, positive is up. Values are in UI units. Default: 460.", "lightingClockOffsetY", { min = -410, max = 500, step = 5, format = "%.0f", unit = " UI units", disable = function() return not saved.lightingShowClock end })
	end
	local function AddAboutSection()
	local label = "About: " .. version .. "..."
	panel:AddSetting({ type = lib.ST_SECTION, label = label, tooltip = label .. "\n\nVersion and diagnostic controls." })
	panel:AddSetting({ type = lib.ST_LABEL, label = "Version: " .. version, canSelect = true,
		tooltip = "Version: " .. version .. "\n\nInstalled ESO Maxx version.\n\nRelease notes\n\n"
			.. "ESO Maxx 1.0.0 is the first full release. It is no longer a proof of concept.\n\n"
			.. "The Experimental features switch is removed. In-World Quest Markers and Quest guidance context are now core features that follow their own switches, which default to On. Players who had Experimental features off will now see them; the default marker size is 200%.\n\n"
			.. "Settings you saved earlier are unchanged.\n\n"
			.. "This release includes the 0.28 changes: new default values, finer slider steps, tidier menu order with unavailable rows, a fix for Restore defaults from the main menu, and a Position flare default size of 50.\n\n"
			.. "PS5 testing is needed." })
	Add(lib.ST_CHECKBOX, "Debugging", "Show Other / unknown antiquity filter choices. Turning off clears those choices with a message. Independent of Map diagnostics. Default: Off.", "debuggingEnabled")
	Add(lib.ST_CHECKBOX, "Map diagnostics", "Show the six-line map and quest/compass information below the compass, refreshed once per second while visible. Independent of Debugging; requires ESO Maxx. No names or coordinates. Existing display preference is preserved. Default: Off.", "mapDiagnosticsEnabled")
	Add(lib.ST_CHECKBOX, "Warning Messages", "Show direction and distance unavailable messages. Default: Off. Essential feature errors are always reported.", "waypointWarnings")
	end
	local function AddTutorialSection()
		panel:AddSetting({ type = lib.ST_SECTION, label = "Tutorials", tooltip = Description("Tutorials", "Optional guidance for ESO Maxx features.") })
		Add(lib.ST_CHECKBOX, "Lore Reader tutorial", "Explain how to enable unavailable lore narration. Tutorial messages use system chat; enable ESO Narrate Chat to hear them. Off suppresses all enable-narration guidance, including short reminders. Re/Read and Stop require Accessibility Mode and Screen Narration. Technical errors remain reported. Default: On.", "loreReaderTutorial")
	end
	local function AddMagnifierSection()
		panel:AddSetting({ type = lib.ST_SECTION, label = "Map Magnifier", tooltip = Description("Map Magnifier", "World-map zoom settings.") })
		Add(lib.ST_CHECKBOX, "Map magnifier", "Increase zoom on zone and subzone maps, including normally non-zoomable maps. Requires ESO Maxx. Default: On.", "mapMagnifierEnabled")
		Add(lib.ST_SLIDER, "Maximum zoom", "Maximum relative to ESO's normal maximum for the current map. 100% is normal; 500% is five times normal. Default: 500%.", "mapMagnifierMaximum",
			{ min = 100, max = 500, step = 25, format = "%.0f", unit = "%" })
		Add(lib.ST_CHECKBOX, "Initial zoom override", "Use your initial zoom on eligible maps instead of ESO's starting zoom. Default: Off.", "mapMagnifierInitialEnabled")
		Add(lib.ST_SLIDER, "Initial zoom", "Starting zoom relative to ESO's normal maximum, limited to your maximum zoom. Applied on map presentation, not while navigating. Default: 200%.", "mapMagnifierInitial",
			{ min = 100, max = 500, step = 25, format = "%.0f", unit = "%", disable = function() return not saved.mapMagnifierInitialEnabled end })
		Add(lib.ST_CHECKBOX, "Show zoom", "Show current zoom relative to ESO's normal maximum on eligible maps. Requires ESO Maxx and Map magnifier. Default: On.", "mapMagnifierShowZoom")
		Add(lib.ST_SLIDER, "Zoom horizontal offset", "Relative to screen center: negative is left, positive is right. Starting points: 290 horizontal / 440 vertical (default), or -240 horizontal / -410 vertical. Adjust for your screen and UI scale. Values are in UI units.", "mapMagnifierZoomOffsetX",
			{ min = -820, max = 1000, step = 5, format = "%.0f", unit = " UI units", disable = function() return not saved.mapMagnifierShowZoom end })
		Add(lib.ST_SLIDER, "Zoom vertical offset", "Relative to screen center: negative is down, positive is up. Starting points: 290 horizontal / 440 vertical (default), or -240 horizontal / -410 vertical. Adjust for your screen and UI scale. Values are in UI units.", "mapMagnifierZoomOffsetY",
			{ min = -410, max = 500, step = 5, format = "%.0f", unit = " UI units", disable = function() return not saved.mapMagnifierShowZoom end })
	end
	local function AddLoreSection()
		panel:AddSetting({ type = lib.ST_SECTION, label = "Lore Exploration", tooltip = Description("Lore Exploration", "Accessible world-lore reading view.") })
		Add(lib.ST_CHECKBOX, "Accessible lore view", "Enable the world-lore reading view. Requires ESO Maxx. Default: On.", "loreReaderEnabled")
		Add(lib.ST_CHECKBOX, "Automatic lore view", "Open the accessible view automatically for supported world lore. Off: choose Accessible View when needed. Default: On.", "loreReaderAutomatic")
		Add(lib.ST_CHECKBOX, "Auto read aloud", "Read the accessible page on opening, paging or return. Requires ESO Screen Narration. With Narrator Interrupt on, read after its delayed stop; otherwise read immediately. Off never starts Maxx speech automatically. Default: Off.", "loreReaderAutoRead")
		local function AddEnding(label, key, help)
			if not lib.ST_DROPDOWN then Fail("LibHarvensAddonSettings dropdown unavailable") end
			local items = loreEndingItems[key]
			panel:AddSetting({ type = lib.ST_DROPDOWN, label = label, tooltip = Description(label, help), items = items, default = defaults[key],
				getFunction = function() for _, item in ipairs(items) do if item.name == saved[key] then return item end end end,
				setFunction = function(_, name) Set(key, name) end })
		end
		local fonts = { { name = "Sans" }, { name = "Serif" } }
		panel:AddSetting({ type = lib.ST_DROPDOWN, label = "Lore font", tooltip = Description("Lore font", "Choose a readable font. Default: Sans."), items = fonts, default = defaults.loreReaderFont,
			getFunction = function() for _, item in ipairs(fonts) do if item.name == saved.loreReaderFont then return item end end end,
			setFunction = function(_, name) Set("loreReaderFont", name) end })
		Add(lib.ST_SLIDER, "Lore text size", "Text size in UI units. Default: 36.", "loreReaderSize", { min = 24, max = 72, step = 2, format = "%.0f", unit = " UI units" })
		local function AddLoreColor(label, prefix, help, default)
			panel:AddSetting({ type = lib.ST_COLOR, label = label, tooltip = Description(label, help), default = default,
				getFunction = function() return saved[prefix .. "Red"], saved[prefix .. "Green"], saved[prefix .. "Blue"], saved[prefix .. "Alpha"] end,
				setFunction = function(r, g, b, a)
					Validate(prefix .. "Red", r) Validate(prefix .. "Green", g) Validate(prefix .. "Blue", b) Validate(prefix .. "Alpha", a)
					saved[prefix .. "Red"], saved[prefix .. "Green"], saved[prefix .. "Blue"], saved[prefix .. "Alpha"] = r, g, b, a
					Changed()
				end })
		end
		AddLoreColor("Lore text color", "loreReaderText", "Text color and opacity. Default: opaque white.", { 1, 1, 1, 1 })
		AddLoreColor("Lore background color", "loreReaderBackground", "Background color and opacity. Default: opaque black.", { 0, 0, 0, 1 })
		AddEnding("Page ending", "loreReaderPageEnding", "Phrase spoken after a page when more lore remains. None adds nothing. Applies to manual and automatic reads, independently of tutorials. Does not change displayed text. Default: End.")
		AddEnding("Lore ending", "loreReaderLoreEnding", "Phrase spoken after the final page instead of Page ending, including single-page lore. None adds nothing and does not fall back to Page ending. Independent of tutorials. Default: End of Lore.")
		Add(lib.ST_CHECKBOX, "Narrator Interrupt", "On opening, paging or return, wait for Interrupt Delay then attempt to stop queued and active speech, independently of Auto read. Auto read off: stop only. May interrupt unrelated speech. Manual Re/Read and Stop still interrupt when available. Default: On.", "loreReaderInterrupt")
		Add(lib.ST_SLIDER, "Interrupt Delay", "Seconds before automatic interruption, even with Auto read off. Zero stops immediately. If Auto read is on, read after stopping. Requires Narrator Interrupt, not Auto read. Default: 0.25 seconds.", "loreReaderInterruptDelay",
			{ min = 0, max = 5, step = 0.25, format = "%.2f", unit = " seconds", disable = function() return not saved.loreReaderInterrupt end })
	end
	AddAboutSection()
	AddTutorialSection()
	panel:AddSetting({ type = lib.ST_SECTION, label = "Antiquities", tooltip = Description("Antiquities", "Controller-friendly filters for the antiquities journal.") })
	Add(lib.ST_CHECKBOX, "Antiquities filters", "Use Maxx Filters in the Current Zone or All Leads journal. No selected qualities or types means all. Back applies changes. Requires ESO Maxx. Default: On.", "antiquitiesEnabled")
	panel:AddSetting({ type = lib.ST_SECTION, label = "In-World Quest Markers", tooltip = Description("In-World Quest Markers", "Settings for native floating quest indicators. Requires ESO Maxx.") })
	Add(lib.ST_CHECKBOX, "In-world quest markers", "Enhance native floating quest markers. Requires ESO Maxx. Default: On.", "inWorldQuestEnabled")
	Add(lib.ST_CHECKBOX, "Quest guidance context", "When Quest distance and Show Pin Type are enabled, identify a possible direct or transition quest pin and quest name when a unique breadcrumb matches. Default: On.", "questGuidanceContext")
	Add(lib.ST_SLIDER, "In-world marker size", "Size for quest markers relative to ESO's original size. Direct and transition forms share this size. Default: 200%.", "inWorldSimpleSize", { min = 100, max = 500, step = 25, format = "%.0f", unit = "%" })
	local styles = { { name = "Native" }, { name = "Custom" } }
	for _, form in ipairs({ { "Direct", "inWorldDirect" }, { "Transition", "inWorldTransition" } }) do
		local label, prefix = form[1], form[2]
		panel:AddSetting({ type = lib.ST_DROPDOWN, label = label .. " marker style", items = styles, default = "Native",
			tooltip = Description(label .. " marker style", "Native keeps ESO's artwork. Custom changes the current quest's image; other quests keep their native artwork."),
			getFunction = function() for _, item in ipairs(styles) do if item.name == saved[prefix .. "Style"] then return item end end end,
			setFunction = function(_, name) Set(prefix .. "Style", name) end })
		AddMarkerPicker(label .. " marker image", prefix .. "Image", function() return saved[prefix .. "Style"] == "Native" end)
	end
	AddLightingSection()
	AddLoreSection()
	AddMagnifierSection()
	AddWaypointSection()
	AddPositionSection()
	AddQuestSection()
	local previousValues = {}
	local function RefreshVisible(setting, value)
		if not panel.selected or not setting.control or setting.control:IsHidden() then return end
		if lib.list and lib.list.currentSection ~= setting.currentSection then return end
		if value ~= previousValues[setting] then
			setting:UpdateControl()
			previousValues[setting] = value
		end
	end
	return saved, function(timestamp)
		ESOMaxxLighting.Desired(saved, timestamp)
		RefreshVisible(lightingSetting, saved.lightingOverride)
		RefreshVisible(scheduleSetting, SchedulingLabel(timestamp))
	end
end
