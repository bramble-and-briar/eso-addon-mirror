local skillBar = Maxxessibility.SkillBar
local rootDefaults = skillBar.Defaults()

-- Menu heading colors (the pastel of each named color), and the label color of a row that cannot be used right now.
local HEADING_COLORS = { quick = "99FF99", features = "FFFF99", help = "FF99FF", debug = "FFCC99", numbers = "99FFFF", frame = "99FF99", backBar = "9999FF", colors = "CC99FF" }
local DISABLED_COLOR = "FF0000"
local function Colored(hex, text) return "|c" .. hex .. text .. "|r" end

-- Named colors. Light is the pastel (largest channel 255, smallest 153); Medium and Dark take 64 and 128 off each channel.
local NAMED_COLORS = {
	{ name = "Red", light = { 255, 153, 153 } }, { name = "Orange", light = { 255, 204, 153 } }, { name = "Yellow", light = { 255, 255, 153 } },
	{ name = "Green", light = { 153, 255, 153 } }, { name = "Cyan", light = { 153, 255, 255 } }, { name = "Blue", light = { 153, 153, 255 } },
	{ name = "Indigo", light = { 204, 153, 255 } }, { name = "Violet", light = { 255, 153, 255 } },
}
local SHADES = { { name = "Light", step = 0 }, { name = "Medium", step = 64 }, { name = "Dark", step = 128 } }
-- The three things that have a color, in the order of the Color to edit list.
local STATE_TITLES = { "Active effect", "Warning", "Back-bar timer" }
local STATE_HELP = {
	"The number and frame while an effect is running, before the warning starts.",
	"The number, frame and tint once the effect is within the warning time of ending. The back-bar timer uses it too.",
	"The back-bar timer's burn-down bar while its effect is running.",
}

local booleanKeys = { enabled = true, diagnostics = true, styleNumbers = true, showFrame = true, warningTint = true, pulse = true, styleFuse = true }
local sizeKeys = { activeSize = true, warningSize = true, fuseSize = true }
local colorKeys = {}
for _, state in ipairs(skillBar.States) do
	for _, channel in ipairs({ "Red", "Green", "Blue", "Alpha" }) do colorKeys[state .. channel] = true end
end

local function Fail(message)
	error("!Maxxessibility settings: " .. message, 0)
end

local function Validate(key, value)
	if booleanKeys[key] then
		if type(value) ~= "boolean" then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif key == "warningSeconds" then
		if type(value) ~= "number" or value ~= value or value < skillBar.MinWarning or value > skillBar.MaxWarning or (value / skillBar.WarningStep) % 1 ~= 0 then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif key == "warningSound" then
		for _, sound in ipairs(skillBar.Sounds) do
			if sound.value == value then return end
		end
		Fail("invalid " .. key .. ": " .. tostring(value))
	elseif sizeKeys[key] then
		if type(value) ~= "number" or value ~= value or value < skillBar.MinSize or value > skillBar.MaxSize or (value - skillBar.MinSize) % skillBar.SizeStep ~= 0 then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif key == "frameThickness" then
		if type(value) ~= "number" or value ~= math.floor(value) or value < skillBar.MinThickness or value > skillBar.MaxThickness then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif colorKeys[key] then
		if type(value) ~= "number" or value ~= value or value < 0 or value > 1 then Fail("invalid " .. key .. ": " .. tostring(value)) end
	end
end

-- A slider can hand back a value a hair off its step; this rounds to the step and keeps it in range.
local function Snap(value, min, max, step)
	if type(value) ~= "number" or value ~= value then return value end
	value = math.floor((value - min) / step + 0.5) * step + min
	return math.max(min, math.min(max, value))
end

-- Full block character (UTF-8 bytes), used as the color swatch in descriptions.
local SWATCH = "\226\150\136"

local function Description(label, help)
	local heading = label:gsub("(%a)([%w]*)", function(first, rest) return first:upper() .. rest end)
	return heading .. "\n\n" .. help
end

local RELEASE_NOTES = "!Maxxessibility 0.6.0 replaces the map icon and reticle features with skill bar timers. The map features now live in ESO Maxx.\n\n"
	.. "What it does: ESO counts down how long a skill's effect lasts on the slot you cast it from. !Maxxessibility makes that count larger, colors it, frames the slot while the effect runs, and changes the number, frame and color when the effect is close to ending, so you know when to cast it again.\n\n"
	.. "Warning time: 0.5 to 10 seconds in steps of 0.25, counted back from the end of the effect. For a 15 second effect with 2.5 seconds chosen, the warning starts at 12.5 seconds and lasts to the end. If you recast and the effect lasts longer, the warning moves with it. Default: 3 seconds.\n\n"
	.. "Number: Timer number size (100% to 400% of ESO's size) for a running effect, and Warning number size once the warning starts. Defaults: 150% and 200%.\n\n"
	.. "Slot frame: a colored frame around the slot while an effect runs, 1 to 8 thick. In the warning it can also tint the slot and pulse. A larger number, a pulse and a color give three ways to tell the warning apart from a running effect.\n\n"
	.. "Back-bar timer: the burn-down bar over the other bar's slots can be made up to 4 times thicker, and changes to the warning color near the end. It shows only if ESO's Show Back Row Timers setting is on.\n\n"
	.. "Colors: Color to edit chooses Active effect, Warning or Back-bar timer. Then Color, Shade, Color picker and Color code work as in the Map Profiler. Defaults are pastel cyan, red and yellow.\n\n"
	.. "Sound: Warning sound can play a tone once when a running effect reaches its warning point. Default: Off. It does not play for an effect that starts already inside the warning time.\n\n"
	.. "Needs: ESO's Action Bar Timers setting (Settings > Combat) turned on. Only the active bar is styled. Enemy debuffs and damage over time are not shown.\n\n"
	.. "Debug: Skill bar diagnostics prints the timer setting, the font ESO uses for the number and, for each slot, the time left and the state.\n\n"
	.. "Not yet verified on PS5: whether the larger number is drawn in full and where it sits, the slot frame and tint, the back-bar bar thickness and color, the warning tone, and how the red row names look."

function MaxxessibilityInitializeSettings(onChange, version, diagnose)
	if type(version) ~= "string" or version == "" then Fail("add-on version is unavailable") end
	if not ZO_SavedVars or type(ZO_SavedVars.NewAccountWide) ~= "function" then
		Fail("required API unavailable: ZO_SavedVars.NewAccountWide")
	end
	local lib = LibHarvensAddonSettings
	if not lib or type(lib.AddAddon) ~= "function" then
		Fail("LibHarvensAddonSettings is required and must be enabled")
	end
	-- Version 4 holds the skill bar settings; the map icon and reticle layouts of earlier versions are intentionally discarded.
	local saved = ZO_SavedVars:NewAccountWide("MaxxessibilitySavedVariables", 4, nil, rootDefaults)
	for key in pairs(rootDefaults) do Validate(key, saved[key]) end

	local stateIndex = 1
	local RefreshTooltips
	local function ResetAll()
		for key, value in pairs(rootDefaults) do saved[key] = value end
		stateIndex = 1
	end
	-- Defaults runs in the Skill Bar Timers list and returns every !Maxxessibility setting to its default.
	local panel = lib:AddAddon("!Maxxessibility", { allowDefaults = true, allowRefresh = true, defaultsFunction = function()
		ResetAll()
		RefreshTooltips()
		onChange(saved)
	end })
	if not panel or type(panel.AddSetting) ~= "function" then Fail("could not create settings panel") end

	local function Refresh()
		if panel.selected and type(panel.UpdateControls) == "function" then panel:UpdateControls() end
	end
	local function Changed()
		onChange(saved)
		RefreshTooltips()
		Refresh()
	end
	local function Set(key, value)
		Validate(key, value)
		saved[key] = value
		if key == "diagnostics" and value then
			for _, line in ipairs(diagnose()) do d(line) end
		end
		Changed()
	end

	-- A row that cannot be used right now shows its name in red. The plain name stays in title; label is what the library draws.
	local function Shown(item)
		if item.disable == nil then return item end
		item.title = item.label
		item.label = function()
			local off = item.disable
			if type(off) == "function" then off = off() end
			if off then return Colored(DISABLED_COLOR, item.title) end
			return item.title
		end
		return item
	end
	local function Off() return not saved.enabled end
	-- The library's Defaults button calls setFunction(default) on every row not marked ignoreDefault, so every row opts out and ResetAll does the work.
	local function Add(kind, label, help, key, extra)
		local item = extra or {}
		item.type, item.label, item.tooltip = kind, label, Description(label, help)
		item.ignoreDefault = true
		item.getFunction = function() return saved[key] end
		item.setFunction = function(value)
			if item.snap then value = Snap(value, item.min, item.max, item.step) end
			Set(key, value)
		end
		panel:AddSetting(Shown(item))
	end
	-- Rows inside the Skill Bar Timers list are greyed out while the !Maxxessibility switch is off, and by any extra condition.
	local function AddInList(kind, label, help, key, extra, also)
		local item = extra or {}
		item.disable = function() return Off() or (also ~= nil and also()) end
		Add(kind, label, help, key, item)
	end
	-- The library has no divider row and cannot nest submenus, so each part of the menu starts with a colored heading label.
	local function Heading(title, gap, color)
		local space = gap and "\n" or ""
		panel:AddSetting({ type = lib.ST_LABEL, title = space .. title .. "...", label = space .. Colored(color, title .. "..."), canSelect = false })
	end
	local function IndexOf(items, name)
		for index, item in ipairs(items) do
			if item.name == name then return index end
		end
		Fail("invalid choice: " .. tostring(name))
	end

	-- Main list: QUICK FLIPS (used often), then the Skill Bar Timers list, then help and debug rows.
	Heading("QUICK FLIPS", false, HEADING_COLORS.quick)
	Add(lib.ST_CHECKBOX, "!Maxxessibility", "Turn all !Maxxessibility skill bar timer effects on or off.\n\nDefault: On.", "enabled")
	Add(lib.ST_SLIDER, "Warning time", "How long before an effect ends the warning starts, counted back from the end of the effect.\n\nFor a 15 second effect with 2.5 chosen, the warning starts at 12.5 seconds and lasts to the end.\n\nAn effect shorter than this is in warning for its whole length.\n\n0.5 to 10 seconds in steps of 0.25.\n\nDefault: 3 seconds.", "warningSeconds",
		{ min = skillBar.MinWarning, max = skillBar.MaxWarning, step = skillBar.WarningStep, format = "%.2f", unit = " s", snap = true })
	local soundItems, soundNames = {}, {}
	for index, sound in ipairs(skillBar.Sounds) do
		soundItems[index] = { name = sound.name }
		soundNames[sound.value] = index
	end
	panel:AddSetting({ type = lib.ST_DROPDOWN, label = "Warning sound", items = soundItems, ignoreDefault = true,
		tooltip = Description("Warning sound", "Play a sound once when a running effect reaches its warning point.\n\nIt does not play for an effect that starts already inside the warning time.\n\nOne of ESO's own sounds, at ESO's sound effects volume.\n\nDefault: Off."),
		getFunction = function() return soundItems[soundNames[saved.warningSound]] end,
		setFunction = function(_, name) Set("warningSound", skillBar.Sounds[IndexOf(soundItems, name)].value) end })

	Heading("FEATURE SETTINGS", true, HEADING_COLORS.features)
	panel:AddSetting({ type = lib.ST_SECTION, label = "Skill Bar Timers", tooltip = Description("Skill Bar Timers", "Make the timer ESO shows on a skill slot easier to read, and show clearly when an effect is about to end.\n\nNeeds ESO's Action Bar Timers setting turned on in Settings > Combat.\n\nThe Defaults button here returns every !Maxxessibility setting to its default.") })

	Heading("NUMBERS", false, HEADING_COLORS.numbers)
	local function NumbersOff() return not saved.styleNumbers end
	AddInList(lib.ST_CHECKBOX, "Style timer numbers", "Change the size and color of the count ESO shows on a slot.\n\nOff leaves ESO's number as it is.\n\nDefault: On.", "styleNumbers")
	AddInList(lib.ST_SLIDER, "Timer number size", "Size of the number while an effect is running, relative to ESO's size.\n\n100% is unchanged.\n\nDefault: 150%.", "activeSize",
		{ min = skillBar.MinSize, max = skillBar.MaxSize, step = skillBar.SizeStep, format = "%.0f", unit = "%", snap = true }, NumbersOff)
	AddInList(lib.ST_SLIDER, "Warning number size", "Size of the number once the warning starts, relative to ESO's size.\n\nMake it larger than Timer number size so the change is easy to notice.\n\nDefault: 200%.", "warningSize",
		{ min = skillBar.MinSize, max = skillBar.MaxSize, step = skillBar.SizeStep, format = "%.0f", unit = "%", snap = true }, NumbersOff)

	Heading("SLOT FRAME", true, HEADING_COLORS.frame)
	AddInList(lib.ST_CHECKBOX, "Show slot frame", "Draw a colored frame around the slot while its effect is running.\n\nThe frame changes to the Warning color in the warning.\n\nDefault: On.", "showFrame")
	AddInList(lib.ST_SLIDER, "Frame thickness", "How thick the frame is, in UI units.\n\nDefault: 3.", "frameThickness",
		{ min = skillBar.MinThickness, max = skillBar.MaxThickness, step = 1, format = "%.0f", unit = "", snap = true }, function() return not saved.showFrame end)
	AddInList(lib.ST_CHECKBOX, "Tint slot in warning", "Lay a see-through wash of the Warning color over the slot once the warning starts.\n\nDefault: On.", "warningTint")
	AddInList(lib.ST_CHECKBOX, "Pulse in warning", "Make the frame and tint fade in and out twice a second once the warning starts. Movement is noticeable without relying on color.\n\nDefault: On.", "pulse")

	Heading("BACK BAR", true, HEADING_COLORS.backBar)
	AddInList(lib.ST_CHECKBOX, "Style back-bar timer", "Change the burn-down bar over a back-bar slot: thicker, in its own color, and in the Warning color near the end.\n\nIt shows only when ESO's Show Back Row Timers setting is on.\n\nOff leaves ESO's bar as it is.\n\nDefault: On.", "styleFuse")
	AddInList(lib.ST_SLIDER, "Back-bar timer thickness", "How thick the burn-down bar is, relative to ESO's bar.\n\n100% is unchanged.\n\nDefault: 200%.", "fuseSize",
		{ min = skillBar.MinSize, max = skillBar.MaxSize, step = skillBar.SizeStep, format = "%.0f", unit = "%", snap = true }, function() return not saved.styleFuse end)

	Heading("COLORS", true, HEADING_COLORS.colors)
	local function EditedState() return skillBar.States[stateIndex] end
	local function Channel(value) return math.floor(value * 255 + 0.5) end
	local function Hex(state)
		return string.format("%02X%02X%02X", Channel(saved[state .. "Red"]), Channel(saved[state .. "Green"]), Channel(saved[state .. "Blue"]))
	end
	local function NamedMatch()
		local state = EditedState()
		local r, g, b = Channel(saved[state .. "Red"]), Channel(saved[state .. "Green"]), Channel(saved[state .. "Blue"])
		for colorIndex, named in ipairs(NAMED_COLORS) do
			for shadeIndex, shade in ipairs(SHADES) do
				if named.light[1] - shade.step == r and named.light[2] - shade.step == g and named.light[3] - shade.step == b then return colorIndex, shadeIndex end
			end
		end
		return nil
	end
	local function ApplyNamed(colorIndex, shadeIndex)
		local state, light, step = EditedState(), NAMED_COLORS[colorIndex].light, SHADES[shadeIndex].step
		saved[state .. "Red"], saved[state .. "Green"], saved[state .. "Blue"] = (light[1] - step) / 255, (light[2] - step) / 255, (light[3] - step) / 255
		Changed()
	end

	-- One line per colored thing: a swatch in its color, then its name (the edited one in capitals), or its code in the Color code description.
	local function PaletteLines(showCodes)
		local lines = {}
		for index, state in ipairs(skillBar.States) do
			local name = index == stateIndex and STATE_TITLES[index]:upper() or STATE_TITLES[index]
			local line = Colored(Hex(state), SWATCH) .. "  " .. (showCodes and Hex(state) or name)
			local alpha = saved[state .. "Alpha"]
			if alpha < 1 then line = line .. " (" .. math.floor(alpha * 100 + 0.5) .. "% opaque)" end
			lines[#lines + 1] = line
		end
		return table.concat(lines, "\n")
	end
	-- The description is a plain string the library reads when a row is selected, so it is rebuilt after every change.
	local paletteSettings = {}
	local function PaletteTooltip(entry) return Description(entry.label, "Editing: " .. STATE_TITLES[stateIndex] .. "\n" .. STATE_HELP[stateIndex] .. "\n\n" .. PaletteLines(entry.showCodes) .. "\n\n" .. entry.help) end
	local function AddWithPalette(item, help, showCodes)
		local entry = { label = item.label, help = help, showCodes = showCodes }
		item.tooltip = PaletteTooltip(entry)
		local setting = panel:AddSetting(Shown(item))
		if type(setting) ~= "table" then setting = item end
		entry.setting = setting
		paletteSettings[#paletteSettings + 1] = entry
	end
	function RefreshTooltips()
		for _, entry in ipairs(paletteSettings) do entry.setting.tooltipText = PaletteTooltip(entry) end
	end

	local stateItems = {}
	for index, title in ipairs(STATE_TITLES) do stateItems[index] = { name = title } end
	AddWithPalette({ type = lib.ST_DROPDOWN, label = "Color to edit", items = stateItems, ignoreDefault = true, disable = Off,
		getFunction = function() return stateItems[stateIndex] end,
		setFunction = function(_, name)
			stateIndex = IndexOf(stateItems, name)
			Changed()
		end },
		"Choose which color the rows below change.\n\nActive effect: running, before the warning.\n\nWarning: the warning time before an effect ends.\n\nBack-bar timer: the burn-down bar over a back-bar slot.\n\nDefaults: pastel Cyan, Red and Yellow.")

	local namedItems, shadeItems = { { name = "Custom" } }, {}
	for index, named in ipairs(NAMED_COLORS) do namedItems[index + 1] = { name = named.name } end
	for index, shade in ipairs(SHADES) do shadeItems[index] = { name = shade.name } end
	AddWithPalette({ type = lib.ST_DROPDOWN, label = "Color", items = namedItems, ignoreDefault = true, disable = Off,
		getFunction = function() return namedItems[(NamedMatch() or 0) + 1] end,
		setFunction = function(_, name)
			local choice = IndexOf(namedItems, name) - 1
			if choice == 0 then return end
			local _, shadeIndex = NamedMatch()
			ApplyNamed(choice, shadeIndex or 1)
		end },
		"Pick Red, Orange, Yellow, Green, Cyan, Blue, Indigo or Violet.\n\nApplies at the shade chosen in Shade below, Light if the color is not one of these.\n\nCustom means a color you made with Color picker or Color code.")
	AddWithPalette({ type = lib.ST_DROPDOWN, label = "Shade", items = shadeItems, ignoreDefault = true, disable = function() return Off() or NamedMatch() == nil end,
		getFunction = function() local _, shadeIndex = NamedMatch() return shadeItems[shadeIndex or 1] end,
		setFunction = function(_, name)
			local colorIndex = NamedMatch()
			if colorIndex then ApplyNamed(colorIndex, IndexOf(shadeItems, name)) end
		end },
		"Light is the soft pastel, Medium is darker and Dark is darkest.\n\nChanges the color shown in Color above.\n\nGreyed out until Color is one of the eight names. Pick a Color first.")
	AddWithPalette({ type = lib.ST_COLOR, label = "Color picker", ignoreDefault = true, disable = Off,
		getFunction = function() local state = EditedState() return saved[state .. "Red"], saved[state .. "Green"], saved[state .. "Blue"], saved[state .. "Alpha"] end,
		setFunction = function(r, g, b, a)
			local state = EditedState()
			Validate(state .. "Red", r) Validate(state .. "Green", g) Validate(state .. "Blue", b) Validate(state .. "Alpha", a)
			saved[state .. "Red"], saved[state .. "Green"], saved[state .. "Blue"], saved[state .. "Alpha"] = r, g, b, a
			Changed()
		end,
		default = { 1, 1, 1, 1 } },
		"ESO's color picker.\n\nLower opacity makes the frame, tint and bar see-through. It does not change the number's opacity.")
	-- ESO's picker has no hex field, so exact colors are typed here when the library provides a text row.
	if lib.ST_EDIT then
		AddWithPalette({ type = lib.ST_EDIT, label = "Color code", maxChars = 7, default = "", ignoreDefault = true, disable = Off,
			getFunction = function() return Hex(EditedState()) end,
			setFunction = function(text)
				local digits = type(text) == "string" and text:gsub("^%s*#?", ""):gsub("%s+$", "") or ""
				if #digits ~= 6 or digits:find("%X") then return end
				local state = EditedState()
				saved[state .. "Red"], saved[state .. "Green"], saved[state .. "Blue"] = tonumber(digits:sub(1, 2), 16) / 255, tonumber(digits:sub(3, 4), 16) / 255, tonumber(digits:sub(5, 6), 16) / 255
				Changed()
			end },
		"Type 6 hex digits, such as 00BF00, for an exact color.\n\nOpacity is kept.\n\nThe list above shows each color's code.", true)
	end

	-- HELP / SUPPORT and DEBUG are headings (sections that open no submenu), so the rows after them are on the main list.
	panel:AddSetting({ type = lib.ST_SECTION, subMenu = false, title = "\nHELP / SUPPORT...", label = "\n" .. Colored(HEADING_COLORS.help, "HELP / SUPPORT..."), tooltip = "HELP / SUPPORT\n\nThe installed version and the release notes." })
	local versionLabel = "Version " .. version
	panel:AddSetting({ type = lib.ST_SECTION, label = versionLabel, tooltip = versionLabel .. "\n\nRelease notes for this version." })
	panel:AddSetting({ type = lib.ST_LABEL, label = "Version: " .. version, canSelect = true,
		tooltip = "Version: " .. version .. "\n\nInstalled !Maxxessibility version.\n\nRelease notes\n\n" .. RELEASE_NOTES })
	panel:AddSetting({ type = lib.ST_SECTION, subMenu = false, title = "\nDEBUG...", label = "\n" .. Colored(HEADING_COLORS.debug, "DEBUG..."), tooltip = "DEBUG\n\nSwitches for finding problems. Leave them off unless asked." })
	Add(lib.ST_CHECKBOX, "Skill bar diagnostics", "When turned on, prints whether ESO's Action Bar Timers setting is on, the font ESO uses for the timer number and, for each slot of the active bar, the time left on its effect and whether it is running or in warning.\n\nTurn it off and on again to repeat.\n\nDefault: Off.", "diagnostics")
	return saved
end
