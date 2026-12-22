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

local defaults = {
	enabled = true,
	experimentalEnabled = false,
	loreReaderEnabled = true,
	loreReaderAutomatic = false,
	loreReaderAutoRead = false,
	loreReaderAttemptStop = false,
	loreReaderFont = "Sans",
	loreReaderSize = 36,
	loreReaderTextRed = 1, loreReaderTextGreen = 1, loreReaderTextBlue = 1, loreReaderTextAlpha = 1,
	loreReaderBackgroundRed = 0, loreReaderBackgroundGreen = 0, loreReaderBackgroundBlue = 0, loreReaderBackgroundAlpha = 1,
	mapMagnifierEnabled = true,
	mapMagnifierMaximum = 500,
	mapMagnifierInitialEnabled = false,
	mapMagnifierInitial = 100,
	mapMagnifierShowZoom = false,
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
	positionPinFlareSize = 150,
	positionPinFlareDistance = 120,
	positionPinFlareTime = 1,
	positionPinFlareRed = 1,
	positionPinFlareGreen = 1,
	positionPinFlareBlue = 0,
	positionPinFlareAlpha = 1,
	count = 6,
	diameter = 72,
	spacing = 10,
	stroke = 10,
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
	questDistanceEnabled = false,
	showPinDetails = false,
	showPinType = false,
	showPinDesc = false,
	pinTextMigrated = false,
	debuggingEnabled = false,
	waypointWarnings = false,
	waypointTextScale = 100,
	waypointOffset = -100,
	waypointSize = 100,
	waypointPointerOffset = -20,
	waypointMarker = markerImages[1],
	waypointUseImageColors = false,
	waypointRed = 128 / 255,
	waypointGreen = 0,
	waypointBlue = 128 / 255,
	waypointAlpha = 1,
	waypointColorMigrated = false,
}

local ranges = {
	loreReaderSize = { 24, 72, 2 },
	loreReaderTextRed = { 0, 1 }, loreReaderTextGreen = { 0, 1 }, loreReaderTextBlue = { 0, 1 }, loreReaderTextAlpha = { 0, 1 },
	loreReaderBackgroundRed = { 0, 1 }, loreReaderBackgroundGreen = { 0, 1 }, loreReaderBackgroundBlue = { 0, 1 }, loreReaderBackgroundAlpha = { 0, 1 },
	mapMagnifierMaximum = { 100, 500, 25 },
	mapMagnifierInitial = { 100, 500, 25 },
	mapMagnifierZoomOffsetX = { -820, 1000, 10 },
	mapMagnifierZoomOffsetY = { -410, 500, 10 },
	count = { 1, 12, 1 },
	diameter = { 32, 200, 1 },
	spacing = { 0, 30, 1 },
	stroke = { 1, 15, 1 },
	interval = { 0.1, 2, 0.05 },
	questFlareMin = { 32, 530, 1 }, questFlareMax = { 32, 530, 1 },
	mapFlareMin = { 32, 530, 1 }, mapFlareMax = { 32, 530, 1 },
	questFlareTime = { 0.1, 24, 0.05 }, mapFlareTime = { 0.1, 24, 0.05 },
	positionPinFlareMin = { 24, 200, 1 }, positionPinFlareSize = { 24, 200, 1 }, positionPinFlareDistance = { 8, 530, 1 },
	positionPinFlareTime = { 0.1, 24, 0.05 },
	waypointTextScale = { 50, 200, 10 },
	waypointOffset = { -500, 500, 10 },
	waypointSize = { 50, 300, 10 },
	waypointPointerOffset = { -850, 100, 10 },
	questCompassSize = { 50, 300, 10 }, questCompassOffset = { -850, 100, 10 },
	questCompassRed = { 0, 1 }, questCompassGreen = { 0, 1 }, questCompassBlue = { 0, 1 }, questCompassAlpha = { 0, 1 },
	red = { 0, 1 }, green = { 0, 1 }, blue = { 0, 1 }, alpha = { 0, 1 },
	waypointRed = { 0, 1 }, waypointGreen = { 0, 1 }, waypointBlue = { 0, 1 }, waypointAlpha = { 0, 1 },
	positionPinFlareRed = { 0, 1 }, positionPinFlareGreen = { 0, 1 },
	positionPinFlareBlue = { 0, 1 }, positionPinFlareAlpha = { 0, 1 },
}

local function Fail(message)
	error("ESO Maxx settings: " .. message, 0)
end

local function Validate(key, value)
	local range = ranges[key]
	if range then
		if type(value) ~= "number" or value ~= value or value < range[1] or value > range[2] then
			Fail("invalid " .. key .. ": " .. tostring(value))
		end
		if range[3] then
			local steps = (value - range[1]) / range[3]
			if math.abs(steps - math.floor(steps + 0.5)) > 0.00001 then
				Fail("invalid increment for " .. key .. ": " .. tostring(value))
			end
		end
	elseif key == "loreReaderFont" then
		if value ~= "Sans" and value ~= "Serif" then Fail("invalid loreReaderFont: " .. tostring(value)) end
	elseif key == "waypointMarker" or key == "questCompassMarker" or key == "positionPinFlareMarker" then
		local images = key == "positionPinFlareMarker" and positionMarkerImages or markerImages
		if type(value) ~= "string" or not MarkerIndex(value, images) then Fail("unsupported image: " .. tostring(value)) end
	elseif key == "questMotion" or key == "mapWaypointMotion" or key == "positionPinFlareMotion" then
		if value ~= "Grow" and value ~= "Shrink" and value ~= "Static" and not (key == "positionPinFlareMotion" and value == "Traveling") then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif (key == "enabled" or key == "experimentalEnabled" or key == "loreReaderEnabled" or key == "loreReaderAutomatic" or key == "loreReaderAutoRead" or key == "loreReaderAttemptStop" or key == "mapMagnifierEnabled" or key == "mapMagnifierInitialEnabled" or key == "mapMagnifierShowZoom" or key == "questMarkersEnabled" or key == "rainbow" or key == "waypointEnabled"
		or key == "showPinType" or key == "showPinDesc" or key == "pinTextMigrated" or key == "debuggingEnabled"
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
	saved = ZO_SavedVars:NewAccountWide("ESOMaxxSavedVariables", 1, nil, defaults)
	if fresh then
		saved.flareSettingsMigrated = true
		saved.waypointColorMigrated = true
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
			Validate(key, pointerOffset)
		elseif key == "positionPinFlareSize" then
			Validate(key, positionSize)
		elseif not ((key == "count" and legacyCountOff) or (key == "stroke" and legacyStrokeOff)) then
			Validate(key, saved[key])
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
	local panel = lib:AddAddon("ESO Maxx", { allowDefaults = true, allowRefresh = true })
	if not panel or type(panel.AddSetting) ~= "function" then Fail("could not create settings panel") end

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

	local function AddMarkerPicker(label, key)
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
		picker = panel:AddSetting({ type = lib.ST_ICONPICKER, label = label, items = images, default = 1,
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
	Add(lib.ST_CHECKBOX, "Show Pin Type", "Show the centered pin type in Distance +1. Requires the corresponding distance option. Default: Off.", "showPinType")
	Add(lib.ST_CHECKBOX, "Show Pin Description", "Show ESO's description in Distance +1 when type is off, or Distance +2 when type is on. Empty descriptions leave the slot blank. Requires the corresponding distance option. Default: Off.", "showPinDesc")
	Add(lib.ST_SLIDER, "Distance text size", "Scale quest and waypoint distance and pin details text. Default: 100%.", "waypointTextScale",
		{ min = 50, max = 200, step = 10, format = "%.0f", unit = "%" })
	Add(lib.ST_SLIDER, "Distance text vertical offset", "Move quest and waypoint distance relative to reticle: positive is up, negative is down. Details follow below. Default: -100 UI units.", "waypointOffset",
		{ min = -500, max = 500, step = 10, format = "%.0f", unit = " UI units" })
	local function AddQuestSection()
	panel:AddSetting({ type = lib.ST_SECTION, label = "Quest Flares", tooltip = Description("Quest Flares", "Quest map and compass settings.") })
	panel:AddSetting({ type = lib.ST_LABEL, label = "World Map", canSelect = false, tooltip = Description("World Map", "World-map flare settings.") })
	panel:AddSetting({ type = lib.ST_LABEL, label = function() return Status(saved) end, canSelect = true,
		tooltip = function() return Description(Status(saved), "Quest flares require ESO Maxx and Quest flares on, and a visible color.") end })
	Add(lib.ST_CHECKBOX, "Quest flares", "Show quest flares independently of waypoint features. Default: On.", "questMarkersEnabled")
	AddMotion("Quest flare motion", "questMotion")
	Add(lib.ST_SLIDER, "Quest flare minimum size", "Minimum point size. For areas, the difference between sizes controls the outline even in Static. Raising this above maximum also raises maximum. Default: 50 UI units.", "questFlareMin",
		{ min = 32, max = 530, step = 1, format = "%.0f", unit = " UI units" })
	Add(lib.ST_SLIDER, "Quest max / static size", "Maximum point flare diameter, also used for Static. Areas extend by the difference between sizes. Lowering this below minimum also lowers minimum. Default: 150 UI units.", "questFlareMax",
		{ min = 32, max = 530, step = 1, format = "%.0f", unit = " UI units" })
	Add(lib.ST_SLIDER, "Quest flare travel time", "Seconds per Grow or Shrink cycle. Also controls rainbow color changes, including in Static. Default: 1.00 second.", "questFlareTime",
		{ min = 0.1, max = 24, step = 0.05, format = "%.2f", unit = " seconds" })
	Add(lib.ST_SLIDER, "Stroke width", "Quest flare outline thickness. Default: 10 UI units.", "stroke",
		{ min = 1, max = 15, step = 1, format = "%.0f", unit = " UI units" })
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
	Add(lib.ST_SLIDER, "Quest pointer vertical offset", "Relative to compass bottom: positive is up, negative is down. Default: -20 UI units.", "questCompassOffset", { min = -850, max = 100, step = 10, format = "%.0f", unit = " UI units" })
	Add(lib.ST_CHECKBOX, "Quest use image colors", "Show original image colors instead of the selected tint. Transparency still applies. Default: Off.", "questCompassUseImageColors")
	panel:AddSetting({ type = lib.ST_COLOR, label = "Quest pointer color", tooltip = Description("Quest pointer color", "Quest image tint and transparency. Default: opaque green."),
		getFunction = function() return saved.questCompassRed, saved.questCompassGreen, saved.questCompassBlue, saved.questCompassAlpha end,
		setFunction = function(r, g, b, a)
			Validate("questCompassRed", r) Validate("questCompassGreen", g) Validate("questCompassBlue", b) Validate("questCompassAlpha", a)
			saved.questCompassRed, saved.questCompassGreen, saved.questCompassBlue, saved.questCompassAlpha = r, g, b, a
			Changed()
		end, default = { 0, 1, 0, 1 } })
	Add(lib.ST_CHECKBOX, "Quest distance", "Show the distance reported for a centered assisted quest pin. Uses the shared distance text size and offset. Default: Off.", "questDistanceEnabled")
	end
	local function AddWaypointSection()
	panel:AddSetting({ type = lib.ST_SECTION, label = "My Waypoint", tooltip = Description("My Waypoint", "Personal waypoint map flare, pointer and distance settings.") })
	panel:AddSetting({ type = lib.ST_LABEL, label = "World Map", canSelect = false, tooltip = Description("World Map", "World-map waypoint settings.") })
	Add(lib.ST_CHECKBOX, "World map waypoint flare", "Show a separate waypoint-shaped map flare using the pointer color and transparency. Fully transparent is invisible. Its outline grows thicker with size. Default: On.", "mapWaypointEnabled")
	AddMotion("World map waypoint flare motion", "mapWaypointMotion")
	Add(lib.ST_SLIDER, "Waypoint flare minimum size", "Minimum for Grow and Shrink. Raising this above maximum also raises maximum. Default: 50 UI units.", "mapFlareMin",
		{ min = 32, max = 530, step = 1, format = "%.0f", unit = " UI units", disable = function() return saved.mapWaypointMotion == "Static" end })
	Add(lib.ST_SLIDER, "Waypoint max / static size", "Maximum map flare size, also used for Static. Lowering this below minimum also lowers minimum. Default: 150 UI units.", "mapFlareMax",
		{ min = 32, max = 530, step = 1, format = "%.0f", unit = " UI units" })
	Add(lib.ST_SLIDER, "Waypoint flare travel time", "Seconds from minimum to maximum or maximum to minimum. Default: 1.00 second.", "mapFlareTime",
		{ min = 0.1, max = 24, step = 0.05, format = "%.2f", unit = " seconds", disable = function() return saved.mapWaypointMotion == "Static" end })
	panel:AddSetting({ type = lib.ST_LABEL, label = "Compass", canSelect = false, tooltip = Description("Compass", "Waypoint compass settings.") })
	Add(lib.ST_CHECKBOX, "Waypoint compass cue", "Show the personal waypoint pointer. Default: On.", "waypointEnabled")
	AddMarkerPicker("Waypoint marker style", "waypointMarker")
	Add(lib.ST_SLIDER, "Waypoint pointer size", "Size of the waypoint image. Default: 100%.", "waypointSize",
		{ min = 50, max = 300, step = 10, format = "%.0f", unit = "%" })
	Add(lib.ST_SLIDER, "Waypoint pointer vertical offset", "Relative to compass bottom: positive is up, negative is down. Default: -20 UI units.", "waypointPointerOffset",
		{ min = -850, max = 100, step = 10, format = "%.0f", unit = " UI units" })
	Add(lib.ST_CHECKBOX, "Use image colors", "Show the image's original colors when on; apply the pointer color when off. Transparency still applies. Default: Off.", "waypointUseImageColors")
	panel:AddSetting({
		type = lib.ST_COLOR, label = "Waypoint pointer color",
		tooltip = Description("Waypoint pointer color", "Tint used when Use image colors is off. Transparency applies in either mode. Independent of quest flares. Default: opaque purple (#800080)."),
		getFunction = function() return saved.waypointRed, saved.waypointGreen, saved.waypointBlue, saved.waypointAlpha end,
		setFunction = function(r, g, b, a)
			Validate("waypointRed", r) Validate("waypointGreen", g) Validate("waypointBlue", b) Validate("waypointAlpha", a)
			saved.waypointRed, saved.waypointGreen, saved.waypointBlue, saved.waypointAlpha = r, g, b, a
			Changed()
		end,
		default = { 128 / 255, 0, 128 / 255, 1 },
	})
	Add(lib.ST_CHECKBOX, "Waypoint distance", "Show centered personal waypoint distance independently of the pointer. Default: On.", "waypointDistanceEnabled")
	end
	local function AddPositionSection()
	panel:AddSetting({ type = lib.ST_SECTION, label = "Position Pin", tooltip = Description("Position Pin", "World-map flare for the player position pin.") })
	Add(lib.ST_CHECKBOX, "Position pin flare", "Show the player position flare. Default: On.", "positionPinFlareEnabled")
	AddMotion("Flare Type", "positionPinFlareMotion")
	AddMarkerPicker("Position flare style", "positionPinFlareMarker")
	Add(lib.ST_SLIDER, "Position flare minimum size", "Minimum size for Grow and Shrink. Raising it above maximum also raises maximum. Default: 50 UI units.", "positionPinFlareMin",
		{ min = 24, max = 200, step = 1, format = "%.0f", unit = " UI units", disable = function() return saved.positionPinFlareMotion == "Traveling" or saved.positionPinFlareMotion == "Static" end })
	Add(lib.ST_SLIDER, "Position max / fixed size", "Maximum size for Grow and Shrink; fixed size for Traveling and Static. Lowering it below minimum also lowers minimum. Default: 150 UI units.", "positionPinFlareSize",
		{ min = 24, max = 200, step = 1, format = "%.0f", unit = " UI units" })
	Add(lib.ST_SLIDER, "Position flare travel distance", "Traveling distance before resetting near the native player pin. Symbolic positions stay centered. Default: 120 UI units.", "positionPinFlareDistance",
		{ min = 8, max = 530, step = 1, format = "%.0f", unit = " UI units", disable = function() return saved.positionPinFlareMotion ~= "Traveling" end })
	Add(lib.ST_SLIDER, "Position flare travel time", "Seconds for a Traveling trip or a Grow or Shrink cycle. Default: 1.00 second.", "positionPinFlareTime",
		{ min = 0.1, max = 24, step = 0.05, format = "%.2f", unit = " seconds", disable = function() return saved.positionPinFlareMotion == "Static" end })
	panel:AddSetting({ type = lib.ST_COLOR, label = "Position color tint", tooltip = Description("Position color tint", "Tint for the selected image; its original colors can affect the result. Fully transparent hides the flare. Default: opaque yellow."),
		getFunction = function() return saved.positionPinFlareRed, saved.positionPinFlareGreen, saved.positionPinFlareBlue, saved.positionPinFlareAlpha end,
		setFunction = function(r, g, b, a)
			Validate("positionPinFlareRed", r) Validate("positionPinFlareGreen", g) Validate("positionPinFlareBlue", b) Validate("positionPinFlareAlpha", a)
			saved.positionPinFlareRed, saved.positionPinFlareGreen, saved.positionPinFlareBlue, saved.positionPinFlareAlpha = r, g, b, a
			Changed()
		end, default = { 1, 1, 0, 1 } })
	end
	local function AddAboutSection()
	panel:AddSetting({ type = lib.ST_SECTION, label = "About...", tooltip = Description("About...", "Version, experimental feature and diagnostic controls.") })
	panel:AddSetting({ type = lib.ST_LABEL, label = "Version: " .. version, canSelect = true,
		tooltip = "Version: " .. version .. "\n\nInstalled ESO Maxx version." })
	Add(lib.ST_CHECKBOX, "Experimental features", "Allow unfinished or experimental features to run. Individual feature switches remain available. Remembered account-wide. Default: Off.", "experimentalEnabled")
	Add(lib.ST_CHECKBOX, "Debugging", "Show a six-line diagnostic below the compass, refreshed once per second while the compass is visible. Reports first-rejection counts and centered pin type numbers, not names or coordinates. A * marks a suppressed centered pin. Does not require Experimental Features. Default: Off.", "debuggingEnabled")
	Add(lib.ST_CHECKBOX, "Warning Messages", "Show direction and distance unavailable messages. Default: Off. Essential feature errors are always reported.", "waypointWarnings")
	end
	local function AddMagnifierSection()
		panel:AddSetting({ type = lib.ST_SECTION, label = "Map Magnifier", tooltip = Description("Map Magnifier", "World-map zoom settings.") })
		Add(lib.ST_CHECKBOX, "Map magnifier", "Increase zoom on zone and subzone maps, including normally non-zoomable maps. Requires ESO Maxx. Default: On.", "mapMagnifierEnabled")
		Add(lib.ST_SLIDER, "Maximum zoom", "Maximum relative to ESO's normal maximum for the current map. 100% is normal; 500% is five times normal. Default: 500%.", "mapMagnifierMaximum",
			{ min = 100, max = 500, step = 25, format = "%.0f", unit = "%" })
		Add(lib.ST_CHECKBOX, "Initial zoom override", "Use your initial zoom on eligible maps instead of ESO's starting zoom. Default: Off.", "mapMagnifierInitialEnabled")
		Add(lib.ST_SLIDER, "Initial zoom", "Starting zoom relative to ESO's normal maximum, limited to your maximum zoom. Applied on map presentation, not while navigating. Default: 100%.", "mapMagnifierInitial",
			{ min = 100, max = 500, step = 25, format = "%.0f", unit = "%", disable = function() return not saved.mapMagnifierInitialEnabled end })
		Add(lib.ST_CHECKBOX, "Show zoom", "Show current zoom relative to ESO's normal maximum on eligible maps. Requires ESO Maxx and Map magnifier. Default: Off.", "mapMagnifierShowZoom")
		Add(lib.ST_SLIDER, "Zoom horizontal offset", "Relative to screen center: negative is left, positive is right. Starting points: 290 horizontal / 440 vertical (default), or -240 horizontal / -410 vertical. Adjust for your screen and UI scale. Values are in UI units.", "mapMagnifierZoomOffsetX",
			{ min = -820, max = 1000, step = 10, format = "%.0f", unit = " UI units", disable = function() return not saved.mapMagnifierShowZoom end })
		Add(lib.ST_SLIDER, "Zoom vertical offset", "Relative to screen center: negative is down, positive is up. Starting points: 290 horizontal / 440 vertical (default), or -240 horizontal / -410 vertical. Adjust for your screen and UI scale. Values are in UI units.", "mapMagnifierZoomOffsetY",
			{ min = -410, max = 500, step = 10, format = "%.0f", unit = " UI units", disable = function() return not saved.mapMagnifierShowZoom end })
	end
	local function AddLoreSection()
		panel:AddSetting({ type = lib.ST_SECTION, label = "Lore Exploration", tooltip = Description("Lore Exploration", "Experimental accessible world-lore reading view.") })
		Add(lib.ST_CHECKBOX, "Accessible lore view", "Enable the world-lore reading view. Requires ESO Maxx and Experimental features. Default: On.", "loreReaderEnabled")
		Add(lib.ST_CHECKBOX, "Automatic lore view", "Open the accessible view automatically for supported world lore. Off: choose Accessible View when needed. Default: Off.", "loreReaderAutomatic")
		Add(lib.ST_CHECKBOX, "Auto read aloud", "Request speech when the accessible view opens or changes page. May temporarily enable ESO Screen Narration while the view is open if Accessibility Mode is on. Other speech may occur. Default: Off.", "loreReaderAutoRead")
		Add(lib.ST_CHECKBOX, "Attempt stop narration", "Show Attempt Stop in the reader. It clears the shared UI narration queue and active narration, which may interrupt or discard unrelated speech. Stop is not guaranteed. Default: Off.", "loreReaderAttemptStop")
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
	end
	AddAboutSection()
	AddLoreSection()
	AddMagnifierSection()
	AddWaypointSection()
	AddPositionSection()
	AddQuestSection()
	return saved
end
