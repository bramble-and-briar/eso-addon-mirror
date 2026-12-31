local skillBar = ESOMaxxSkillBar
local profiler = ESOMaxxMapProfiler
local defaults = skillBar.Defaults()

-- The Light (pastel) shade of each named color, as the other menu headings use.
local HEADING_COLORS = { sound = "FF9999", numbers = "99FFFF", frame = "99FF99", backBar = "9999FF", colors = "CC99FF" }
local function Colored(hex, text) return "|c" .. hex .. text .. "|r" end

-- The three things that have a color, in the order of the Color to edit list.
local STATE_TITLES = { "Active effect", "Warning", "Back-bar timer" }
local STATE_HELP = {
	"The number and frame while an effect is running, before the warning starts.",
	"The number, frame and tint once the effect is within the warning time of ending. The back-bar timer uses it too.",
	"The back-bar timer's burn-down bar while its effect is running.",
}

local function Fail(message)
	error("ESO Maxx skill bar settings: " .. message, 0)
end

-- A slider can hand back a value a hair off its step; this rounds to the step and keeps it in range.
local function Snap(value, min, max, step)
	if type(value) ~= "number" or value ~= value then return value end
	value = math.floor((value - min) / step + 0.5) * step + min
	return math.max(min, math.min(max, value))
end

local function IndexOf(items, name)
	for index, item in ipairs(items) do
		if item.name == name then return index end
	end
	Fail("invalid choice: " .. tostring(name))
end

-- Builds the Skill Bar Timers rows on ESO Maxx's settings panel. host supplies the panel, ESO Maxx's saved variables, its
-- Description, Heading and Shown helpers, Set and Changed, and diagnose (the skill bar report). The caller places the rows by calling
-- AddSection and AddDebug where each belongs in the menu.
ESOMaxxSkillBarMenu = {}
function ESOMaxxSkillBarMenu.Create(host)
	local lib, panel, saved = host.lib, host.panel, host.saved
	local Description, Heading = host.Description, host.Heading
	local object = {}
	local stateIndex = 1
	local paletteSettings = {}
	-- Replaced when AddSection builds the rows it refreshes.
	local function RefreshTooltips() end

	local function Off() return not saved.enabled end
	local function Idle() return not saved.enabled or not saved.skillBarEnabled end

	local function Row(kind, label, help, key, extra)
		local item = extra or {}
		item.type, item.label, item.tooltip = kind, label, Description(label, help)
		item.default = defaults[key]
		item.getFunction = function() return saved[key] end
		item.setFunction = function(value)
			if item.snap then value = Snap(value, item.min, item.max, item.step) end
			host.Set(key, value)
			if key == "skillBarDiagnostics" and value then
				for _, line in ipairs(host.diagnose()) do d(line) end
			end
		end
		return panel:AddSetting(item)
	end
	-- Rows inside the Skill Bar Timers list are unavailable while ESO Maxx or the Skill bar timers switch is off, and by any extra condition.
	local function InList(kind, label, help, key, extra, also)
		local item = extra or {}
		item.disable = function() return Idle() or (also ~= nil and also()) end
		return Row(kind, label, help, key, item)
	end
	local function SizeSlider() return { min = skillBar.MinSize, max = skillBar.MaxSize, step = skillBar.SizeStep, format = "%.0f", unit = "%", snap = true } end
	local function PointSlider() return { min = skillBar.MinOverlaySize, max = skillBar.MaxOverlaySize, step = skillBar.OverlayStep, format = "%.0f", unit = "", snap = true } end

	local soundItems, soundIndex = {}, {}
	for index, sound in ipairs(skillBar.Sounds) do
		soundItems[index] = { name = sound.name }
		soundIndex[sound.value] = index
	end
	local modeItems, modeIndex = {}, {}
	for index, mode in ipairs(skillBar.NumberModes) do
		modeItems[index] = { name = mode.name }
		modeIndex[mode.value] = index
	end

	-- The colors are edited one state at a time, so the Defaults button cannot reset them row by row; Settings calls this instead.
	function object.ResetColors()
		for key, value in pairs(skillBar.ColorDefaults()) do saved[key] = value end
		stateIndex = 1
	end

	local function Channel(value) return math.floor(value * 255 + 0.5) end
	local function Keys(state) return skillBar.ColorKeys[state] end
	local function Hex(state)
		local keys = Keys(state)
		return string.format("%02X%02X%02X", Channel(saved[keys[1]]), Channel(saved[keys[2]]), Channel(saved[keys[3]]))
	end

	function object.AddSection()
		panel:AddSetting({ type = lib.ST_SECTION, label = "Skill Bar Timers", tooltip = Description("Skill Bar Timers", "Make the timer ESO shows on a skill slot easier to read, and show clearly when an effect is about to end. Needs ESO's Action Bar Timers setting turned on in Settings > Combat. Only the active bar is styled. Off until you turn Skill bar timers on. Requires ESO Maxx.") })

		Row(lib.ST_CHECKBOX, "Skill bar timers", "Make the timer ESO shows on a skill slot easier to read and show when an effect is about to end. Needs ESO's Action Bar Timers setting turned on in Settings > Combat. Requires ESO Maxx. Default: Off.", "skillBarEnabled", { disable = Off })
		Row(lib.ST_SLIDER, "Skill bar warning time", "How long before an effect ends the warning starts, counted back from the end of the effect. For a 15 second effect with 2.5 chosen, the warning starts at 12.5 seconds and lasts to the end. An effect shorter than this is in warning for its whole length. 0.5 to 10 seconds in steps of 0.25. Default: 3 seconds.", "skillBarWarningSeconds",
			{ min = skillBar.MinWarning, max = skillBar.MaxWarning, step = skillBar.WarningStep, format = "%.2f", unit = "s", snap = true, disable = Idle })

		Heading("WARNING SOUND", true, HEADING_COLORS.sound)
		panel:AddSetting({ type = lib.ST_DROPDOWN, label = "Skill bar warning sound", items = soundItems, default = "Off", disable = Idle,
			tooltip = Description("Skill bar warning sound", "Play one of ESO's own sounds when a running effect reaches its warning point, then repeat it at Sound repeat interval until the effect ends. It does not play for an effect that starts already inside the warning time. Add-ons cannot add sounds of their own. Use Play sample to hear the choice with your timing. At ESO's sound effects volume. Default: Off."),
			getFunction = function() return soundItems[soundIndex[saved.skillBarWarningSound]] end,
			setFunction = function(_, name) host.Set("skillBarWarningSound", skillBar.Sounds[IndexOf(soundItems, name)].value) end })
		InList(lib.ST_SLIDER, "Sound repeat interval", "How often the sound repeats during the warning, counted from the warning point: 0.25 seconds repeats the sound often, and an interval as long as the warning time or longer plays it once. 0.25 to 10 seconds in steps of 0.25. Default: 1 second.", "skillBarSoundInterval",
			{ min = skillBar.MinInterval, max = skillBar.MaxInterval, step = skillBar.IntervalStep, format = "%.2f", unit = "s", snap = true }, function() return saved.skillBarWarningSound == "off" end)
		-- Plays the warning as it will sound in play, so the sound, interval and warning time can be judged together; it is not saved and has no default.
		panel:AddSetting({ type = lib.ST_BUTTON, label = "Play sample", buttonText = "Play", ignoreDefault = true, disable = function() return Idle() or saved.skillBarWarningSound == "off" end,
			tooltip = Description("Play sample", "Play the chosen sound as a warning would: once at once, then repeated at Sound repeat interval for the length of Skill bar warning time. Press again to start over. If ESO has no such sound on this system, a message is shown in chat."),
			clickHandler = function()
				local ok, reason = skillBar.PlaySample(saved)
				if not ok then d("ESO Maxx skill bar: no sample played: " .. tostring(reason) .. ".") end
			end })

		Heading("NUMBERS", true, HEADING_COLORS.numbers)
		local function NumbersOff() return not saved.skillBarStyleNumbers end
		local function OverlayOff() return not saved.skillBarStyleNumbers or saved.skillBarNumberMode ~= "overlay" end
		local function EsoNumberOff() return not saved.skillBarStyleNumbers or saved.skillBarNumberMode ~= "native" end
		InList(lib.ST_CHECKBOX, "Style timer numbers", "Change the size and color of the count ESO shows on a slot. Off leaves ESO's number as it is. Default: On.", "skillBarStyleNumbers")
		panel:AddSetting({ type = lib.ST_DROPDOWN, label = "Number display", items = modeItems, default = "Overlay", disable = function() return Idle() or NumbersOff() end,
			tooltip = Description("Number display", "Overlay draws the countdown as our own number over the slot and hides ESO's, so its size is exact and ESO cannot restyle it. ESO's number restyles the number ESO draws, which may not change size on every system. Default: Overlay."),
			getFunction = function() return modeItems[modeIndex[saved.skillBarNumberMode]] end,
			setFunction = function(_, name) host.Set("skillBarNumberMode", skillBar.NumberModes[IndexOf(modeItems, name)].value) end })
		InList(lib.ST_SLIDER, "Overlay timer size", "Size, in points, of the overlay number while an effect is running. 20 to 80 in steps of 2. Used when Number display is Overlay. Default: 36.", "skillBarOverlayActiveSize", PointSlider(), OverlayOff)
		InList(lib.ST_SLIDER, "Overlay warning size", "Size, in points, of the overlay number once the warning starts. Make it larger than Overlay timer size so the change is easy to notice. 20 to 80 in steps of 2. Used when Number display is Overlay. Default: 48.", "skillBarOverlayWarningSize", PointSlider(), OverlayOff)
		InList(lib.ST_SLIDER, "Timer number size", "Size of ESO's number while an effect is running, relative to ESO's size. 100% is unchanged. Used when Number display is ESO's number. Default: 150%.", "skillBarActiveSize", SizeSlider(), EsoNumberOff)
		InList(lib.ST_SLIDER, "Warning number size", "Size of ESO's number once the warning starts, relative to ESO's size. Make it larger than Timer number size so the change is easy to notice. Used when Number display is ESO's number. Default: 200%.", "skillBarWarningSize", SizeSlider(), EsoNumberOff)

		Heading("SLOT FRAME", true, HEADING_COLORS.frame)
		InList(lib.ST_CHECKBOX, "Show slot frame", "Draw a colored frame around the slot while its effect is running. The frame changes to the Warning color in the warning. Default: On.", "skillBarShowFrame")
		InList(lib.ST_SLIDER, "Frame thickness", "How thick the frame is. Values are in UI units. Default: 3.", "skillBarFrameThickness",
			{ min = skillBar.MinThickness, max = skillBar.MaxThickness, step = 1, format = "%.0f", unit = "", snap = true }, function() return not saved.skillBarShowFrame end)
		InList(lib.ST_CHECKBOX, "Tint slot in warning", "Lay a see-through wash of the Warning color over the slot once the warning starts. Default: On.", "skillBarWarningTint")
		InList(lib.ST_CHECKBOX, "Pulse in warning", "Make the frame and tint fade in and out twice a second once the warning starts. Movement is noticeable without relying on color. Default: On.", "skillBarPulse")

		Heading("BACK BAR", true, HEADING_COLORS.backBar)
		InList(lib.ST_CHECKBOX, "Style back-bar timer", "Change the burn-down bar over a back-bar slot: thicker, in its own color, and in the Warning color near the end. It shows only when ESO's Show Back Row Timers setting is on. Off leaves ESO's bar as it is. Default: On.", "skillBarStyleFuse")
		InList(lib.ST_SLIDER, "Back-bar timer thickness", "How thick the burn-down bar is, relative to ESO's bar. 100% is unchanged. Default: 200%.", "skillBarFuseSize", SizeSlider(), function() return not saved.skillBarStyleFuse end)

		Heading("COLORS", true, HEADING_COLORS.colors)
		local namedColors, shades = profiler.NamedColors, profiler.Shades
		local function EditedKeys() return Keys(skillBar.States[stateIndex]) end
		local function NamedMatch()
			local keys = EditedKeys()
			local r, g, b = Channel(saved[keys[1]]), Channel(saved[keys[2]]), Channel(saved[keys[3]])
			for colorIndex, named in ipairs(namedColors) do
				for shadeIndex, shade in ipairs(shades) do
					if named.light[1] - shade.step == r and named.light[2] - shade.step == g and named.light[3] - shade.step == b then return colorIndex, shadeIndex end
				end
			end
			return nil
		end
		local function ApplyNamed(colorIndex, shadeIndex)
			local keys, light, step = EditedKeys(), namedColors[colorIndex].light, shades[shadeIndex].step
			saved[keys[1]], saved[keys[2]], saved[keys[3]] = (light[1] - step) / 255, (light[2] - step) / 255, (light[3] - step) / 255
			host.Changed()
		end

		-- One line per colored thing: a swatch in its color, then its name (the edited one in capitals), or its code in the Color code description.
		local function PaletteLines(showCodes)
			local lines = {}
			for index, state in ipairs(skillBar.States) do
				local name = index == stateIndex and STATE_TITLES[index]:upper() or STATE_TITLES[index]
				local line = Colored(Hex(state), profiler.Swatch) .. "  " .. (showCodes and Hex(state) or name)
				local alpha = saved[Keys(state)[4]]
				if alpha < 1 then line = line .. " (" .. math.floor(alpha * 100 + 0.5) .. "% opaque)" end
				lines[#lines + 1] = line
			end
			return table.concat(lines, "\n")
		end
		-- The description is a plain string the library reads when a row is selected, so it is rebuilt after every change.
		local function PaletteTooltip(entry) return Description(entry.label, "Editing: " .. STATE_TITLES[stateIndex] .. "\n" .. STATE_HELP[stateIndex] .. "\n\n" .. PaletteLines(entry.showCodes) .. "\n\n" .. entry.help) end
		local function AddWithPalette(item, help, showCodes)
			local entry = { label = item.label, help = help, showCodes = showCodes }
			item.tooltip = PaletteTooltip(entry)
			local setting = panel:AddSetting(item)
			if type(setting) ~= "table" then setting = item end
			entry.setting = setting
			paletteSettings[#paletteSettings + 1] = entry
		end
		function RefreshTooltips()
			for _, entry in ipairs(paletteSettings) do entry.setting.tooltipText = PaletteTooltip(entry) end
		end

		local stateItems = {}
		for index, title in ipairs(STATE_TITLES) do stateItems[index] = { name = title } end
		AddWithPalette({ type = lib.ST_DROPDOWN, label = "Color to edit", items = stateItems, ignoreDefault = true, disable = Idle,
			getFunction = function() return stateItems[stateIndex] end,
			setFunction = function(_, name)
				stateIndex = IndexOf(stateItems, name)
				host.Changed()
			end },
			"Choose which color the rows below change.\n\nActive effect: running, before the warning.\n\nWarning: the warning time before an effect ends.\n\nBack-bar timer: the burn-down bar over a back-bar slot.\n\nDefaults: pastel Cyan, Red and Yellow.")

		local namedItems, shadeItems = { { name = "Custom" } }, {}
		for index, named in ipairs(namedColors) do namedItems[index + 1] = { name = named.name } end
		for index, shade in ipairs(shades) do shadeItems[index] = { name = shade.name } end
		AddWithPalette({ type = lib.ST_DROPDOWN, label = "Color", items = namedItems, ignoreDefault = true, disable = Idle,
			getFunction = function() return namedItems[(NamedMatch() or 0) + 1] end,
			setFunction = function(_, name)
				local choice = IndexOf(namedItems, name) - 1
				if choice == 0 then return end
				local _, shadeIndex = NamedMatch()
				ApplyNamed(choice, shadeIndex or 1)
			end },
			"Pick Red, Orange, Yellow, Green, Cyan, Blue, Indigo or Violet.\n\nApplies at the shade chosen in Shade below, Light if the color is not one of these.\n\nCustom means a color you made with Color picker or Color code.")
		AddWithPalette({ type = lib.ST_DROPDOWN, label = "Shade", items = shadeItems, ignoreDefault = true, disable = function() return Idle() or NamedMatch() == nil end,
			getFunction = function() local _, shadeIndex = NamedMatch() return shadeItems[shadeIndex or 1] end,
			setFunction = function(_, name)
				local colorIndex = NamedMatch()
				if colorIndex then ApplyNamed(colorIndex, IndexOf(shadeItems, name)) end
			end },
			"Light is the soft pastel, Medium is darker and Dark is darkest.\n\nChanges the color shown in Color above.\n\nUnavailable until Color is one of the eight names. Pick a Color first.")
		AddWithPalette({ type = lib.ST_COLOR, label = "Color picker", ignoreDefault = true, disable = Idle,
			getFunction = function() local keys = EditedKeys() return saved[keys[1]], saved[keys[2]], saved[keys[3]], saved[keys[4]] end,
			setFunction = function(r, g, b, a)
				local keys = EditedKeys()
				local values = { r, g, b, a }
				for index = 1, 4 do skillBar.Validate(keys[index], values[index]) end
				for index = 1, 4 do saved[keys[index]] = values[index] end
				host.Changed()
			end,
			default = { 1, 1, 1, 1 } },
			"ESO's color picker.\n\nLower opacity makes the frame, tint and bar see-through. It does not change the number's opacity.")
		-- ESO's picker has no hex field, so exact colors are typed here when the library provides a text row.
		if lib.ST_EDIT then
			AddWithPalette({ type = lib.ST_EDIT, label = "Color code", maxChars = 7, default = "", ignoreDefault = true, disable = Idle,
				getFunction = function() return Hex(skillBar.States[stateIndex]) end,
				setFunction = function(text)
					local digits = type(text) == "string" and text:gsub("^%s*#?", ""):gsub("%s+$", "") or ""
					if #digits ~= 6 or digits:find("%X") then return end
					local keys = EditedKeys()
					saved[keys[1]], saved[keys[2]], saved[keys[3]] = tonumber(digits:sub(1, 2), 16) / 255, tonumber(digits:sub(3, 4), 16) / 255, tonumber(digits:sub(5, 6), 16) / 255
					host.Changed()
				end },
			"Type 6 hex digits, such as 00BF00, for an exact color.\n\nOpacity is kept.\n\nThe list above shows each color's code.", true)
		end
	end

	function object.AddDebug()
		Row(lib.ST_CHECKBOX, "Skill bar diagnostics", "When turned on, prints whether ESO's Action Bar Timers setting is on, the font ESO uses for the timer number and, for each slot of the active bar, the time left on its effect and whether it is running or in warning. Turn it off and on again to repeat. Default: Off.", "skillBarDiagnostics")
	end

	function object.RefreshTooltips() RefreshTooltips() end

	return object
end
