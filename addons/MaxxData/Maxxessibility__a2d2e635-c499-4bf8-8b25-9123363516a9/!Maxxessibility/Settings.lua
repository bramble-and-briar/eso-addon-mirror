local mapIcons = Maxxessibility.MapIcons
local defaults = { enabled = true, mapIconDiagnostics = false }
for key, value in pairs(mapIcons.Defaults()) do defaults[key] = value end

local fields = {}
for _, family in ipairs(mapIcons.Families) do
	for _, field in ipairs({ "enabled", "native", "size", "red", "green", "blue", "alpha" }) do
		fields[mapIcons.Prefix .. family.key .. "_" .. field] = field
	end
end

local function Fail(message)
	error("!Maxxessibility settings: " .. message, 0)
end

local function Validate(key, value)
	local field = fields[key]
	if field == "size" then
		if type(value) ~= "number" or value ~= value or value < 100 or value > 300 or (value - 100) % 25 ~= 0 then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif field == "enabled" or field == "native" or key == "enabled" or key == "mapIconDiagnostics" then
		if type(value) ~= "boolean" then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif field then
		if type(value) ~= "number" or value ~= value or value < 0 or value > 1 then Fail("invalid " .. key .. ": " .. tostring(value)) end
	end
end

-- Full block character (UTF-8 bytes); whether the PS5 font draws it is what the swatch test checks.
local SWATCH = "\226\150\136"

-- Temporary 0.1.4 test: which candidate swatch shapes the PS5 font and text markup can draw in color.
local SWATCH_TEST = "Swatch test\n\nThis checks which colored shapes the PS5 can show in descriptions. Each line should show an orange shape before its words. Tell me which lines show a solid orange shape.\n\n"
	.. "1  |cFF8000\226\150\136|r  full block\n"
	.. "2  |cFF8000\226\150\160|r  square\n"
	.. "3  |cFF8000\226\150\174|r  tall bar\n"
	.. "4  |cFF8000\226\151\143|r  circle\n"
	.. "5  |cFF8000|t28:28:EsoUI/Art/MapPins/UI_Worldmap_pin_customDestination_white.dds:inheritcolor|t|r  white pin picture tinted orange\n"
	.. "6  |t28:28:EsoUI/Art/MapPins/UI_Worldmap_pin_customDestination_white.dds|t  same pin picture, not tinted"

local function Description(label, help)
	local heading = label:gsub("(%a)([%w]*)", function(first, rest) return first:upper() .. rest end)
	return heading .. "\n\n" .. help
end

local RELEASE_NOTES = "!Maxxessibility 0.1.4 reworks the family editing controls, shows the icon palette in descriptions, and gives every icon type its own starting color. 0.1.2 split Other points of interest, 0.1.1 reworked the Map Icons menu and 0.1.0 was the first test build.\n\n"
	.. "Starting colors: the 16 icon types now start in a rainbow (red, orange, yellow, green, cyan, blue, indigo, violet) in alphabetical order of their names, so each stands out from the others. Public dungeons start yellow, Quests green and Set stations cyan; the second eight types repeat the colors at 75% brightness. Colors you already saved are kept. To adopt the new colors, press Defaults (this also resets sizes), or choose All families and Starting color. They are only starting points: change any of them.\n\n"
	.. "Menu: Family to edit chooses the icon type. Apply changes to is Current family only or All families; it returns to Current family when the game loads, when you press Defaults and when you choose another family, and a line under it always states what size and color changes will affect. Style this family is always the chosen family only. Set color to shows the choice you made: ESO's original color (keeps ESO's own color, still resized), Starting color (the starting color of each affected family), or another family's color, to group related icons. It applies when you move to a choice. Moving to another choice replaces the color, so use Starting color to go back.\n\n"
	.. "Menu: the Current styles list is gone. Icon color, Icon color code and Set color to now show a palette in their descriptions: one row per icon type, in the same order as Family to edit, with a swatch in its color, its size and its six-digit color code (OFF for types turned off, ESO for types using ESO's color). Set color to comes before Icon color and Icon color code, so you can pick a color from the palette or enter your own code. The description is read when you move to a row, so it may show the previous color until you move away and back; this has not been checked on PS5.\n\n"
	.. "Menu: Icon color code is a new text row for typing an exact color as six hex digits such as 00BF00 (ESO's own color picker has no hex field). Opacity is kept. It follows Apply changes to. On PS5 the row appears and opens the keyboard showing the current code; whether a typed code is saved has not been verified.\n\n"
	.. "Menu: Swatch test (About section) is a temporary check of which colored shapes the PS5 can draw; please report which lines show a solid orange shape.\n\n"
	.. "Map icons: ESO's own world-map icons for wayshrines, houses, group dungeons, delves, public dungeons, group bosses, mundus stones, Mages Guild books, set stations, striking locales, other points of interest, skyshards, quests, antiquity dig sites, group members and companions, and world events can be enlarged and tinted. The default size is 150%. Icons ESO grays out because their chapter or DLC is not owned stay gray. PvP and battleground icons are not changed. Turn a type off to see ESO's original icon.\n\n"
	.. "Support: use Map icon diagnostics to print how many icons of each type are on the current map, which ESO category the Other points of interest belong to, and the ESO pin type numbers of icons left as ESO draws them. Please report any icon that still looks wrong.\n\n"
	.. "PS5 testing is needed. Whether the new dropdowns behave as described, whether the palette rows read clearly without family names, whether a typed hex code saves, which swatch shapes display solid, and whether the darker colors are easy to see has not been verified."

function MaxxessibilityInitializeSettings(onChange, version, diagnose)
	if type(version) ~= "string" or version == "" then Fail("add-on version is unavailable") end
	if not ZO_SavedVars or type(ZO_SavedVars.NewAccountWide) ~= "function" then
		Fail("required API unavailable: ZO_SavedVars.NewAccountWide")
	end
	local lib = LibHarvensAddonSettings
	if not lib or type(lib.AddAddon) ~= "function" then
		Fail("LibHarvensAddonSettings is required and must be enabled")
	end
	local saved = ZO_SavedVars:NewAccountWide("MaxxessibilitySavedVariables", 1, nil, defaults)
	for key in pairs(defaults) do Validate(key, saved[key]) end

	local editing, scope, colorChoice = 1, 1, 1
	local RefreshPalettes
	local panel = lib:AddAddon("!Maxxessibility", { allowDefaults = true, allowRefresh = true, defaultsFunction = function()
		for key, value in pairs(defaults) do saved[key] = value end
		editing, scope, colorChoice = 1, 1, 1
		RefreshPalettes()
		onChange(saved)
	end })
	if not panel or type(panel.AddSetting) ~= "function" then Fail("could not create settings panel") end

	local function Refresh()
		if panel.selected and type(panel.UpdateControls) == "function" then panel:UpdateControls() end
	end
	local function Changed()
		onChange(saved)
		RefreshPalettes()
		Refresh()
	end
	local function Set(key, value)
		Validate(key, value)
		saved[key] = value
		if key == "mapIconDiagnostics" and value then
			for _, line in ipairs(diagnose()) do d(line) end
		end
		Changed()
	end
	local function Add(kind, label, help, key, extra)
		local item = extra or {}
		if item.unit == " UI units" then item.unit = "" end
		item.type, item.label, item.tooltip = kind, label, Description(label, help)
		item.getFunction = function() return saved[key] end
		item.setFunction = function(value) Set(key, value) end
		item.default = defaults[key]
		panel:AddSetting(item)
	end

	panel:AddSetting({ type = lib.ST_SECTION, label = "Map Icons", tooltip = Description("Map Icons", "Enlarge and tint the icons ESO already shows on the world map.") })
	Add(lib.ST_CHECKBOX, "!Maxxessibility", "Turn all !Maxxessibility effects on or off. Default: On.", "enabled")
	local families = mapIcons.Families
	local function Prefix(index) return mapIcons.Prefix .. families[index].key .. "_" end
	local function Hex(prefix)
		local function Byte(value) return math.floor(value * 255 + 0.5) end
		return string.format("%02X%02X%02X", Byte(saved[prefix .. "red"]), Byte(saved[prefix .. "green"]), Byte(saved[prefix .. "blue"]))
	end
	local function EditedOff() return not saved.enabled or not saved[Prefix(editing) .. "enabled"] end

	-- One row per family, in the Family to edit order: a swatch in its color, the size, then the color code the Icon color code row accepts.
	local function PaletteLines()
		local lines = {}
		for index in ipairs(families) do
			local prefix = Prefix(index)
			local line
			if not saved.enabled or not saved[prefix .. "enabled"] then
				line = "OFF  ---  Off"
			elseif saved[prefix .. "native"] then
				line = "ESO  " .. saved[prefix .. "size"] .. "%  ESO color"
			else
				line = "|c" .. Hex(prefix) .. SWATCH .. "|r  " .. saved[prefix .. "size"] .. "%  " .. Hex(prefix)
				local alpha = saved[prefix .. "alpha"]
				if alpha < 1 then line = line .. " (" .. math.floor(alpha * 100 + 0.5) .. "% opaque)" end
			end
			lines[#lines + 1] = line
		end
		return table.concat(lines, "\n")
	end
	-- The description is a plain string the library reads when a row is selected, so it is rebuilt after every change.
	local paletteSettings = {}
	local function PaletteTooltip(entry) return Description(entry.label, PaletteLines() .. "\n\n" .. entry.help) end
	local function AddWithPalette(item, help)
		local entry = { label = item.label, help = help }
		item.tooltip = PaletteTooltip(entry)
		local setting = panel:AddSetting(item)
		if type(setting) ~= "table" then setting = item end
		entry.setting = setting
		paletteSettings[#paletteSettings + 1] = entry
	end
	function RefreshPalettes()
		for _, entry in ipairs(paletteSettings) do entry.setting.tooltipText = PaletteTooltip(entry) end
	end

	panel:AddSetting({ type = lib.ST_LABEL, label = "Edit a family", canSelect = false, tooltip = Description("Edit a family", "Choose an icon type, then change its switch, size and color here.") })
	local familyItems = {}
	for index, family in ipairs(families) do familyItems[index] = { name = family.title } end
	local function IndexOf(items, name)
		for index, item in ipairs(items) do
			if item.name == name then return index end
		end
		Fail("invalid choice: " .. tostring(name))
	end
	-- Indexes of the families that size and color changes currently reach.
	local function Targets()
		local targets = {}
		for index in ipairs(families) do
			if scope == 2 or index == editing then targets[#targets + 1] = index end
		end
		return targets
	end
	panel:AddSetting({ type = lib.ST_DROPDOWN, label = "Family to edit", tooltip = Description("Family to edit", "Choose which icon type the controls below change. Choosing another family also returns Apply changes to Current family only. Default: Wayshrines."),
		items = familyItems, default = familyItems[1].name,
		getFunction = function() return familyItems[editing] end,
		setFunction = function(_, name)
			editing, scope, colorChoice = IndexOf(familyItems, name), 1, 1
			RefreshPalettes()
			Refresh()
		end })
	panel:AddSetting({ type = lib.ST_CHECKBOX, label = "Style this family", tooltip = Description("Style this family", "Enlarge and tint the chosen family on the world map. Off shows ESO's original icon. This always changes only the chosen family. Default: On."),
		default = true,
		getFunction = function() return saved[Prefix(editing) .. "enabled"] end,
		setFunction = function(value) Set(Prefix(editing) .. "enabled", value) end })
	local scopeItems = { { name = "Current family only" }, { name = "All families" } }
	panel:AddSetting({ type = lib.ST_DROPDOWN, label = "Apply changes to", tooltip = Description("Apply changes to", "Choose whether the size and color controls below change only the chosen family or every family. It returns to Current family only when the game loads, when you press Defaults and when you choose another family. Default: Current family only."),
		items = scopeItems, default = scopeItems[1].name,
		getFunction = function() return scopeItems[scope] end,
		setFunction = function(_, name)
			scope, colorChoice = IndexOf(scopeItems, name), 1
			RefreshPalettes()
			Refresh()
		end })
	panel:AddSetting({ type = lib.ST_LABEL, canSelect = true,
		label = function()
			if scope == 2 then return "|cFF8000Size and color changes affect ALL " .. #families .. " families|r" end
			return "Size and color changes affect " .. families[editing].title .. " only"
		end,
		tooltip = Description("Changes affect", "Shows which families the size and color controls below will change right now. Change it with Apply changes to.") })
	panel:AddSetting({ type = lib.ST_SLIDER, label = "Icon size", tooltip = Description("Icon size", "Size of the chosen family relative to ESO's size for that icon. 100% is unchanged. Applies to the families named above. Default: 150%."),
		min = 100, max = 300, step = 25, format = "%.0f", unit = "%", default = mapIcons.DefaultSize, disable = EditedOff,
		getFunction = function() return saved[Prefix(editing) .. "size"] end,
		setFunction = function(value)
			Validate(Prefix(editing) .. "size", value)
			for _, index in ipairs(Targets()) do saved[Prefix(index) .. "size"] = value end
			Changed()
		end })
	-- Set color to comes first so the picker and the hex row sit together at the end, with room around the hex entry.
	-- The choice moves the color at once and stays shown; Restore defaults returns it to the resting choice.
	local colorPlaceholder = "Choose a color..."
	local colorItems = { { name = colorPlaceholder }, { name = "ESO's original color" }, { name = "Starting color" } }
	local firstFamilyChoice = #colorItems
	for _, family in ipairs(families) do colorItems[#colorItems + 1] = { name = family.title } end
	AddWithPalette({ type = lib.ST_DROPDOWN, label = "Set color to",
		items = colorItems, default = colorPlaceholder, disable = EditedOff,
		getFunction = function() return colorItems[colorChoice] end,
		setFunction = function(_, name)
			local choice = IndexOf(colorItems, name)
			if choice == 1 then
				colorChoice = 1
				return
			end
			for _, index in ipairs(Targets()) do
				local prefix = Prefix(index)
				if choice == 2 then
					saved[prefix .. "native"] = true
				elseif choice == 3 then
					saved[prefix .. "native"] = false
					saved[prefix .. "red"], saved[prefix .. "green"], saved[prefix .. "blue"], saved[prefix .. "alpha"] = mapIcons.StartingColor(families[index])
				else
					local from = Prefix(choice - firstFamilyChoice)
					for _, field in ipairs({ "native", "red", "green", "blue", "alpha" }) do saved[prefix .. field] = saved[from .. field] end
				end
			end
			colorChoice = choice
			Changed()
		end },
		"Pick a family's color from the list at the right, or restore ESO's or the starting color. Applies as you move to each choice. To make your own, use Icon color or Icon color code below.")

	AddWithPalette({ type = lib.ST_COLOR, label = "Icon color",
		disable = EditedOff,
		getFunction = function() local prefix = Prefix(editing) return saved[prefix .. "red"], saved[prefix .. "green"], saved[prefix .. "blue"], saved[prefix .. "alpha"] end,
		setFunction = function(r, g, b, a)
			Validate(Prefix(editing) .. "red", r) Validate(Prefix(editing) .. "green", g) Validate(Prefix(editing) .. "blue", b) Validate(Prefix(editing) .. "alpha", a)
			for _, index in ipairs(Targets()) do
				local prefix = Prefix(index)
				saved[prefix .. "red"], saved[prefix .. "green"], saved[prefix .. "blue"], saved[prefix .. "alpha"] = r, g, b, a
				saved[prefix .. "native"] = false
			end
			colorChoice = 1
			Changed()
		end,
		default = { mapIcons.DefaultColor[1], mapIcons.DefaultColor[2], mapIcons.DefaultColor[3], mapIcons.DefaultColor[4] } },
		"ESO's color picker. Fully transparent hides the icon. Icons ESO grays out for an unowned chapter or DLC stay gray.")

	-- ESO's picker has no hex field, so exact colors are typed here when the library provides a text row.
	if lib.ST_EDIT then
		AddWithPalette({ type = lib.ST_EDIT, label = "Icon color code", maxChars = 7, default = "", disable = EditedOff,
			getFunction = function()
				local prefix = Prefix(editing)
				if saved[prefix .. "native"] then return "" end
				return Hex(prefix)
			end,
			setFunction = function(text)
				local digits = type(text) == "string" and text:gsub("^%s*#?", ""):gsub("%s+$", "") or ""
				if #digits ~= 6 or digits:find("%X") then return end
				local r, g, b = tonumber(digits:sub(1, 2), 16) / 255, tonumber(digits:sub(3, 4), 16) / 255, tonumber(digits:sub(5, 6), 16) / 255
				for _, index in ipairs(Targets()) do
					local prefix = Prefix(index)
					saved[prefix .. "red"], saved[prefix .. "green"], saved[prefix .. "blue"] = r, g, b
					saved[prefix .. "native"] = false
				end
				colorChoice = 1
				Changed()
			end },
		"Type 6 hex digits, such as 00BF00, for an exact color. Opacity is kept.")
	end

	local aboutLabel = "About: " .. version .. "..."
	panel:AddSetting({ type = lib.ST_SECTION, label = aboutLabel, tooltip = aboutLabel .. "\n\nVersion, release notes and support." })
	panel:AddSetting({ type = lib.ST_LABEL, label = "Version: " .. version, canSelect = true,
		tooltip = "Version: " .. version .. "\n\nInstalled !Maxxessibility version.\n\nRelease notes\n\n" .. RELEASE_NOTES })
	panel:AddSetting({ type = lib.ST_LABEL, label = "Swatch test", canSelect = true, tooltip = SWATCH_TEST })
	Add(lib.ST_CHECKBOX, "Map icon diagnostics", "When turned on, prints how many icons of each type are on the current map and which ESO pin methods this platform lacks. Turn it off and on again to repeat. Default: Off.", "mapIconDiagnostics")
	return saved
end
