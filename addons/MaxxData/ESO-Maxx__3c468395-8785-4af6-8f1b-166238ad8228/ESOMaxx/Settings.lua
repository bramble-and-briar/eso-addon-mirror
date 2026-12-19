local ADDON_NAME = "ESOMaxx"
local defaults = {
	enabled = true,
	experimentalEnabled = false,
	count = 6,
	diameter = 72,
	spacing = 10,
	stroke = 5,
	interval = 0.25,
	rainbow = true,
	red = 1,
	green = 0,
	blue = 0,
	alpha = 1,
	waypointEnabled = true,
	waypointTextScale = 100,
}

local ranges = {
	count = { 0, 12, 1 },
	diameter = { 32, 200, 1 },
	spacing = { 0, 30, 1 },
	stroke = { 0, 15, 1 },
	interval = { 0.1, 2, 0.05 },
	waypointTextScale = { 50, 200, 10 },
	red = { 0, 1 }, green = { 0, 1 }, blue = { 0, 1 }, alpha = { 0, 1 },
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
	elseif (key == "enabled" or key == "experimentalEnabled" or key == "rainbow" or key == "waypointEnabled") and type(value) ~= "boolean" then
		Fail("invalid " .. key .. ": " .. tostring(value))
	end
end

local function Status(settings)
	local reasons = {}
	if not settings.enabled then reasons[#reasons + 1] = "ESO Maxx is off" end
	if settings.count == 0 then reasons[#reasons + 1] = "ring count is 0" end
	if settings.stroke == 0 then reasons[#reasons + 1] = "stroke width is 0" end
	if not settings.rainbow and settings.alpha == 0 then reasons[#reasons + 1] = "single color is transparent" end
	if #reasons == 0 then return "Rings on" end
	return "Rings off: " .. table.concat(reasons, "; ")
end

function ESOMaxxInitializeSettings(onChange)
	if not ZO_SavedVars or type(ZO_SavedVars.NewAccountWide) ~= "function" then
		Fail("required API unavailable: ZO_SavedVars.NewAccountWide")
	end
	local lib = LibHarvensAddonSettings
	if not lib or type(lib.AddAddon) ~= "function" then
		Fail("LibHarvensAddonSettings is required and must be enabled")
	end
	local saved = ZO_SavedVars:NewAccountWide("ESOMaxxSavedVariables", 1, nil, defaults)
	for key in pairs(defaults) do Validate(key, saved[key]) end
	local panel = lib:AddAddon("ESO Maxx", { allowDefaults = true, allowRefresh = true })
	if not panel or type(panel.AddSetting) ~= "function" then Fail("could not create settings panel") end

	local function Changed()
		onChange(saved)
		if panel.selected and type(panel.UpdateControls) == "function" then panel:UpdateControls() end
	end
	local function Set(key, value)
		Validate(key, value)
		saved[key] = value
		Changed()
	end
	local function Add(kind, label, help, key, extra)
		local item = extra or {}
		item.type, item.label, item.tooltip = kind, label, label .. ": " .. help
		item.getFunction = function() return saved[key] end
		item.setFunction = function(value) Set(key, value) end
		item.default = defaults[key]
		panel:AddSetting(item)
	end

	Add(lib.ST_CHECKBOX, "ESO Maxx", "Turn all ESO Maxx effects on or off. Default: On.", "enabled")
	Add(lib.ST_CHECKBOX, "Experimental features", "Enable POC features without affecting proven quest rings. Remembered account-wide. Default: Off.", "experimentalEnabled")
	panel:AddSetting({ type = lib.ST_LABEL, label = function() return Status(saved) end, canSelect = true,
		tooltip = function() return Status(saved) .. ": Rings require ESO Maxx on, at least one ring, visible stroke, and a visible color." end })
	Add(lib.ST_SLIDER, "Step interval", "Time between inward steps. Default: 0.25 seconds.", "interval",
		{ min = 0.1, max = 2, step = 0.05, format = "%.2f", unit = " seconds" })
	Add(lib.ST_SLIDER, "Smallest diameter", "Smallest ring outside diameter for objective and transition markers. Default: 72 UI units. Circular areas ignore this setting: their boundary is the minimum, with rings extending outward.", "diameter",
		{ min = 32, max = 200, step = 1, format = "%.0f", unit = " UI units" })
	Add(lib.ST_SLIDER, "Diameter increment", "Difference between ring diameters. Default: 10 UI units.", "spacing",
		{ min = 0, max = 30, step = 1, format = "%.0f", unit = " UI units" })
	Add(lib.ST_SLIDER, "Ring count", "Number of ring positions. Default: 6. Set to 0 to turn rings off.", "count",
		{ min = 0, max = 12, step = 1, format = "%.0f" })
	Add(lib.ST_SLIDER, "Stroke width", "Ring thickness. Default: 5 UI units. Set to 0 to turn rings off.", "stroke",
		{ min = 0, max = 15, step = 1, format = "%.0f", unit = " UI units" })
	Add(lib.ST_CHECKBOX, "Rainbow colors", "Cycle rainbow colors when on; use the single color when off. Default: On.", "rainbow")
	panel:AddSetting({
		type = lib.ST_COLOR, label = "Single color",
		tooltip = "Single color: Color for the waypoint glyph and for rings when rainbow is off. Default: opaque red. Fully transparent hides the glyph and single-color rings.",
		getFunction = function() return saved.red, saved.green, saved.blue, saved.alpha end,
		setFunction = function(r, g, b, a)
			Validate("red", r) Validate("green", g) Validate("blue", b) Validate("alpha", a)
			saved.red, saved.green, saved.blue, saved.alpha = r, g, b, a
			Changed()
		end,
		default = { 1, 0, 0, 1 },
	})
	Add(lib.ST_CHECKBOX, "Waypoint compass cue", "Show the experimental personal waypoint compass cue when Experimental features is on. Default: On.", "waypointEnabled")
	Add(lib.ST_SLIDER, "Waypoint distance text size", "Scale the waypoint distance text. Default: 100%.", "waypointTextScale",
		{ min = 50, max = 200, step = 10, format = "%.0f", unit = "%" })
	return saved
end
