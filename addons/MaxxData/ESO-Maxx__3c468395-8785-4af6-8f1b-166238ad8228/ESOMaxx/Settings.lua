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
local legacyMarkerImages = {
	["EsoUI/Art/Compass/quest_icon_assisted.dds"] = true,
	["EsoUI/Art/Compass/repeatableQuest_icon_assisted.dds"] = true,
}

local function MarkerIndex(path)
	for index, image in ipairs(markerImages) do
		if image == path then return index end
	end
end

local defaults = {
	enabled = true,
	experimentalEnabled = false,
	questMarkersEnabled = true,
	questMotion = "Shrink",
	questFlareMin = 72,
	questFlareMax = 122,
	questFlareTime = 1.5,
	flareSettingsMigrated = false,
	mapWaypointEnabled = false,
	mapWaypointMotion = "Grow",
	mapFlareMin = 48,
	mapFlareMax = 96,
	mapFlareTime = 1.5,
	count = 6,
	diameter = 72,
	spacing = 10,
	stroke = 5,
	interval = 0.25,
	rainbow = false,
	red = 1,
	green = 0,
	blue = 0,
	alpha = 1,
	waypointEnabled = true,
	questCompassEnabled = false,
	questCompassMarker = markerImages[1],
	questCompassSize = 100,
	questCompassOffset = -20,
	questCompassUseImageColors = false,
	questCompassRed = 1,
	questCompassGreen = 0,
	questCompassBlue = 0,
	questCompassAlpha = 1,
	waypointDistanceEnabled = true,
	questDistanceEnabled = false,
	showPinDetails = false,
	waypointWarnings = false,
	waypointTextScale = 100,
	waypointOffset = -100,
	waypointSize = 100,
	waypointPointerOffset = -20,
	waypointMarker = markerImages[1],
	waypointUseImageColors = false,
	waypointRed = 1,
	waypointGreen = 0,
	waypointBlue = 0,
	waypointAlpha = 1,
	waypointColorMigrated = false,
}

local ranges = {
	count = { 1, 12, 1 },
	diameter = { 32, 200, 1 },
	spacing = { 0, 30, 1 },
	stroke = { 1, 15, 1 },
	interval = { 0.1, 2, 0.05 },
	questFlareMin = { 32, 530, 1 }, questFlareMax = { 32, 530, 1 },
	mapFlareMin = { 32, 530, 1 }, mapFlareMax = { 32, 530, 1 },
	questFlareTime = { 0.1, 24, 0.05 }, mapFlareTime = { 0.1, 24, 0.05 },
	waypointTextScale = { 50, 200, 10 },
	waypointOffset = { -500, 500, 10 },
	waypointSize = { 50, 300, 10 },
	waypointPointerOffset = { -850, 100, 10 },
	questCompassSize = { 50, 300, 10 }, questCompassOffset = { -850, 100, 10 },
	questCompassRed = { 0, 1 }, questCompassGreen = { 0, 1 }, questCompassBlue = { 0, 1 }, questCompassAlpha = { 0, 1 },
	red = { 0, 1 }, green = { 0, 1 }, blue = { 0, 1 }, alpha = { 0, 1 },
	waypointRed = { 0, 1 }, waypointGreen = { 0, 1 }, waypointBlue = { 0, 1 }, waypointAlpha = { 0, 1 },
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
	elseif key == "waypointMarker" or key == "questCompassMarker" then
		if type(value) ~= "string" or not MarkerIndex(value) then Fail("unsupported waypoint marker: " .. tostring(value)) end
	elseif key == "questMotion" or key == "mapWaypointMotion" then
		if value ~= "Grow" and value ~= "Shrink" and value ~= "Static" then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif (key == "enabled" or key == "experimentalEnabled" or key == "questMarkersEnabled" or key == "rainbow" or key == "waypointEnabled"
		or key == "flareSettingsMigrated" or key == "mapWaypointEnabled" or key == "waypointDistanceEnabled" or key == "questDistanceEnabled" or key == "showPinDetails" or key == "waypointWarnings" or key == "waypointColorMigrated" or key == "waypointUseImageColors" or key == "questCompassEnabled" or key == "questCompassUseImageColors") and type(value) ~= "boolean" then
		Fail("invalid " .. key .. ": " .. tostring(value))
	end
end

local function Status(settings)
	local reasons = {}
	if not settings.enabled then reasons[#reasons + 1] = "ESO Maxx is off" end
	if not settings.questMarkersEnabled then reasons[#reasons + 1] = "quest markers are off" end
	if not settings.rainbow and settings.alpha == 0 then reasons[#reasons + 1] = "single color is transparent" end
	if #reasons == 0 then return "Rings on" end
	return "Rings off: " .. table.concat(reasons, "; ")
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
	local saved = ZO_SavedVars:NewAccountWide("ESOMaxxSavedVariables", 1, nil, defaults)
	if legacyMarkerImages[saved.waypointMarker] and not MarkerIndex(saved.waypointMarker) then
		markerImages[#markerImages + 1] = saved.waypointMarker
	end
	local legacyCountOff = saved.count == 0
	local legacyStrokeOff = saved.stroke == 0
	local pointerOffset = saved.waypointPointerOffset
	if type(pointerOffset) == "number" and pointerOffset >= -1000 and pointerOffset <= 200 and pointerOffset % 10 == 0 then
		pointerOffset = math.max(-850, math.min(100, pointerOffset))
	end
	for key in pairs(defaults) do
		if key == "waypointPointerOffset" then
			Validate(key, pointerOffset)
		elseif not ((key == "count" and legacyCountOff) or (key == "stroke" and legacyStrokeOff)) then
			Validate(key, saved[key])
		end
	end
	saved.waypointPointerOffset = pointerOffset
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
		Changed()
	end
	local function Add(kind, label, help, key, extra)
		local item = extra or {}
		item.type, item.label, item.tooltip = kind, label, Description(label, help)
		item.getFunction = function() return saved[key] end
		item.setFunction = function(value) Set(key, value) end
		item.default = defaults[key]
		panel:AddSetting(item)
	end

	local motionItems = { { name = "Grow" }, { name = "Shrink" }, { name = "Static" } }
	local function AddMotion(label, key)
		if not lib.ST_DROPDOWN then Fail("LibHarvensAddonSettings dropdown unavailable") end
		panel:AddSetting({ type = lib.ST_DROPDOWN, label = label,
			tooltip = Description(label, "Choose Grow, Shrink, or Static. Static stays at the maximum size. Grow and Shrink fade briefly before restarting."),
			items = motionItems, default = defaults[key],
			getFunction = function()
				for _, item in ipairs(motionItems) do if item.name == saved[key] then return item end end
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
		local function MarkerDescription()
			local legacy = legacyMarkerImages[saved[key]] and "\nPrevious selection; removed from the regular list as a duplicate." or ""
			return Description(label, "Image " .. MarkerIndex(saved[key]) .. " of " .. #markerImages
				.. ": " .. saved[key] .. legacy .. "\nImages can resemble ESO target markers; choose one that is clear to you.")
		end
		picker = panel:AddSetting({ type = lib.ST_ICONPICKER, label = label, items = markerImages, default = 1,
			tooltip = MarkerDescription,
			getFunction = function() return MarkerIndex(saved[key]) end,
			setFunction = function(_, index, image)
				if type(index) ~= "number" or markerImages[index] ~= image or not image then Fail("invalid marker selection: " .. tostring(index)) end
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
	Add(lib.ST_CHECKBOX, "Experimental features", "Enable experimental compass and waypoint features. Remembered account-wide. Default: Off.", "experimentalEnabled")
	Add(lib.ST_CHECKBOX, "Show Pin Details", "Show the centered quest or waypoint type and available description below its distance. Requires the corresponding distance option and Experimental features. Default: Off.", "showPinDetails")
	Add(lib.ST_CHECKBOX, "Warning Messages", "Show direction and distance unavailable messages. Default: Off.", "waypointWarnings")
	Add(lib.ST_SLIDER, "Distance text size", "Scale quest and waypoint distance and pin details text. Default: 100%.", "waypointTextScale",
		{ min = 50, max = 200, step = 10, format = "%.0f", unit = "%" })
	Add(lib.ST_SLIDER, "Distance text vertical offset", "Move quest and waypoint distance relative to reticle: positive is up, negative is down. Details follow below. Default: -100 UI units.", "waypointOffset",
		{ min = -500, max = 500, step = 10, format = "%.0f", unit = " UI units" })
	panel:AddSetting({ type = lib.ST_SECTION, label = "Quest Flares", tooltip = Description("Quest Flares", "Quest map and compass settings.") })
	panel:AddSetting({ type = lib.ST_LABEL, label = "World Map", canSelect = false, tooltip = Description("World Map", "World-map flare settings.") })
	panel:AddSetting({ type = lib.ST_LABEL, label = function() return Status(saved) end, canSelect = true,
		tooltip = function() return Description(Status(saved), "Rings require ESO Maxx and Quest markers on, and a visible color.") end })
	Add(lib.ST_CHECKBOX, "Quest markers", "Show quest marker rings independently of waypoint features. Default: On.", "questMarkersEnabled")
	AddMotion("Quest flare motion", "questMotion")
	Add(lib.ST_SLIDER, "Quest flare minimum size", "Minimum point flare diameter. Areas start outside their boundary. Raising this above the maximum also raises the maximum. Default: 72 UI units.", "questFlareMin",
		{ min = 32, max = 530, step = 1, format = "%.0f", unit = " UI units" })
	Add(lib.ST_SLIDER, "Quest flare maximum size", "Maximum point flare diameter. Areas grow outward by the difference between sizes. Lowering this below the minimum also lowers the minimum. Default: 122 UI units.", "questFlareMax",
		{ min = 32, max = 530, step = 1, format = "%.0f", unit = " UI units" })
	Add(lib.ST_SLIDER, "Quest flare travel time", "Seconds from minimum to maximum or maximum to minimum. Default: 1.50 seconds.", "questFlareTime",
		{ min = 0.1, max = 24, step = 0.05, format = "%.2f", unit = " seconds" })
	Add(lib.ST_SLIDER, "Stroke width", "Ring thickness. Default: 5 UI units.", "stroke",
		{ min = 1, max = 15, step = 1, format = "%.0f", unit = " UI units" })
	Add(lib.ST_CHECKBOX, "Rainbow colors", "Change color each quest flare travel-time cycle when on; use the single color when off. Default: Off.", "rainbow")
	panel:AddSetting({
		type = lib.ST_COLOR, label = "Single color",
		tooltip = Description("Single color", "Ring color when rainbow is off. Default: opaque red. Fully transparent hides single-color rings."),
		getFunction = function() return saved.red, saved.green, saved.blue, saved.alpha end,
		setFunction = function(r, g, b, a)
			Validate("red", r) Validate("green", g) Validate("blue", b) Validate("alpha", a)
			saved.red, saved.green, saved.blue, saved.alpha = r, g, b, a
			Changed()
		end,
		default = { 1, 0, 0, 1 },
	})
	panel:AddSetting({ type = lib.ST_LABEL, label = "Compass", canSelect = false, tooltip = Description("Compass", "Quest compass settings.") })
	Add(lib.ST_CHECKBOX, "Quest compass cue", "Show experimental quest images below the compass using available quest positions. Default: Off.", "questCompassEnabled")
	AddMarkerPicker("Quest marker style", "questCompassMarker")
	Add(lib.ST_SLIDER, "Quest pointer size", "Size of the quest image. Default: 100%.", "questCompassSize", { min = 50, max = 300, step = 10, format = "%.0f", unit = "%" })
	Add(lib.ST_SLIDER, "Quest pointer vertical offset", "Relative to compass bottom: positive is up, negative is down. Default: -20 UI units.", "questCompassOffset", { min = -850, max = 100, step = 10, format = "%.0f", unit = " UI units" })
	Add(lib.ST_CHECKBOX, "Quest use image colors", "Show original image colors instead of the selected tint. Transparency still applies. Default: Off.", "questCompassUseImageColors")
	panel:AddSetting({ type = lib.ST_COLOR, label = "Quest pointer color", tooltip = Description("Quest pointer color", "Quest image tint and transparency. Default: opaque red."),
		getFunction = function() return saved.questCompassRed, saved.questCompassGreen, saved.questCompassBlue, saved.questCompassAlpha end,
		setFunction = function(r, g, b, a)
			Validate("questCompassRed", r) Validate("questCompassGreen", g) Validate("questCompassBlue", b) Validate("questCompassAlpha", a)
			saved.questCompassRed, saved.questCompassGreen, saved.questCompassBlue, saved.questCompassAlpha = r, g, b, a
			Changed()
		end, default = { 1, 0, 0, 1 } })
	Add(lib.ST_CHECKBOX, "Quest distance", "Show the distance reported for a centered assisted quest pin. Uses the shared distance text size and offset. Requires Experimental features. Default: Off.", "questDistanceEnabled")
	panel:AddSetting({ type = lib.ST_SECTION, label = "My Waypoint", tooltip = Description("My Waypoint", "Experimental map highlight, pointer and distance settings.") })
	panel:AddSetting({ type = lib.ST_LABEL, label = "World Map", canSelect = false, tooltip = Description("World Map", "World-map waypoint settings.") })
	Add(lib.ST_CHECKBOX, "World map waypoint highlight", "Show a separate waypoint-shaped map flare using the pointer color and transparency. Fully transparent is invisible. Its outline grows thicker with size. Requires Experimental features. Default: Off.", "mapWaypointEnabled")
	AddMotion("World map waypoint flare motion", "mapWaypointMotion")
	Add(lib.ST_SLIDER, "Waypoint flare minimum size", "Minimum map flare size. Raising this above the maximum also raises the maximum. Default: 48 UI units.", "mapFlareMin",
		{ min = 32, max = 530, step = 1, format = "%.0f", unit = " UI units" })
	Add(lib.ST_SLIDER, "Waypoint flare maximum size", "Maximum map flare size. Lowering this below the minimum also lowers the minimum. Default: 96 UI units.", "mapFlareMax",
		{ min = 32, max = 530, step = 1, format = "%.0f", unit = " UI units" })
	Add(lib.ST_SLIDER, "Waypoint flare travel time", "Seconds from minimum to maximum or maximum to minimum. Default: 1.50 seconds.", "mapFlareTime",
		{ min = 0.1, max = 24, step = 0.05, format = "%.2f", unit = " seconds" })
	panel:AddSetting({ type = lib.ST_LABEL, label = "Compass", canSelect = false, tooltip = Description("Compass", "Waypoint compass settings.") })
	Add(lib.ST_CHECKBOX, "Waypoint compass cue", "Show the experimental pointer. Default: On.", "waypointEnabled")
	AddMarkerPicker("Waypoint marker style", "waypointMarker")
	Add(lib.ST_SLIDER, "Waypoint pointer size", "Size of the waypoint image. Default: 100%.", "waypointSize",
		{ min = 50, max = 300, step = 10, format = "%.0f", unit = "%" })
	Add(lib.ST_SLIDER, "Waypoint pointer vertical offset", "Relative to compass bottom: positive is up, negative is down. Default: -20 UI units.", "waypointPointerOffset",
		{ min = -850, max = 100, step = 10, format = "%.0f", unit = " UI units" })
	Add(lib.ST_CHECKBOX, "Use image colors", "Show the image's original colors when on; apply the pointer color when off. Transparency still applies. Default: Off.", "waypointUseImageColors")
	panel:AddSetting({
		type = lib.ST_COLOR, label = "Waypoint pointer color",
		tooltip = Description("Waypoint pointer color", "Tint used when Use image colors is off. Transparency applies in either mode. Independent of rings. Default: opaque red."),
		getFunction = function() return saved.waypointRed, saved.waypointGreen, saved.waypointBlue, saved.waypointAlpha end,
		setFunction = function(r, g, b, a)
			Validate("waypointRed", r) Validate("waypointGreen", g) Validate("waypointBlue", b) Validate("waypointAlpha", a)
			saved.waypointRed, saved.waypointGreen, saved.waypointBlue, saved.waypointAlpha = r, g, b, a
			Changed()
		end,
		default = { 1, 0, 0, 1 },
	})
	Add(lib.ST_CHECKBOX, "Waypoint distance", "Show experimental centered waypoint distance independently of the pointer. Default: On.", "waypointDistanceEnabled")
	panel:AddSetting({ type = lib.ST_SECTION, subMenu = false, label = "Version: " .. version,
		tooltip = "Version: " .. version .. "\n\nInstalled ESO Maxx version." })
	return saved
end
