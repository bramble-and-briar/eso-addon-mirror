local mapIcons = Maxxessibility.MapIcons
local reticle = Maxxessibility.Reticle
local MAX_PROFILES, MAX_NAME_BYTES = 10, 48
local FIRST_PROFILE = "Maxx Defaults"
local STYLE_FIELDS = { "enabled", "native", "size", "red", "green", "blue", "alpha" }
-- Each Map Profile stores a style for every category and every member, and its reticle settings; the rest is shared by all profiles.
local profileDefaults = mapIcons.Defaults()
for key, value in pairs(reticle.Defaults) do profileDefaults[key] = value end
local rootDefaults = { enabled = true, mapIconDiagnostics = false, activeProfile = 1 }

local fields = {}
for _, category in ipairs(mapIcons.Categories) do
	for _, field in ipairs(STYLE_FIELDS) do fields[mapIcons.Prefix .. category.key .. "_" .. field] = field end
	fields[mapIcons.Prefix .. category.key .. "_sticky"] = "sticky"
end
for _, member in ipairs(mapIcons.Members) do
	for _, field in ipairs(STYLE_FIELDS) do fields[mapIcons.Prefix .. member.key .. "_" .. field] = field end
	fields[mapIcons.Prefix .. member.key .. "_inherit"] = "inherit"
end

local function Fail(message)
	error("!Maxxessibility settings: " .. message, 0)
end

local function Validate(key, value)
	local field = fields[key]
	if field == "size" then
		if type(value) ~= "number" or value ~= value or value < 100 or value > 300 or (value - 100) % 25 ~= 0 then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif field == "enabled" or field == "native" or field == "inherit" or key == "enabled" or key == "mapIconDiagnostics" then
		if type(value) ~= "boolean" then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif key == "activeProfile" then
		if type(value) ~= "number" or value ~= math.floor(value) or value < 1 or value > MAX_PROFILES then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif key == "reticleSpeed" then
		if type(value) ~= "number" or value ~= value or value < 25 or value > 200 or value % 25 ~= 0 then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif field == "sticky" then
		if value ~= "all" and value ~= "none" and value ~= "styled" then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif field then
		if type(value) ~= "number" or value ~= value or value < 0 or value > 1 then Fail("invalid " .. key .. ": " .. tostring(value)) end
	end
end

local function ValidateProfiles(root)
	local profiles = root.profiles
	if type(profiles) ~= "table" or #profiles < 1 or #profiles > MAX_PROFILES then Fail("invalid profile list") end
	local names = {}
	for index, profile in ipairs(profiles) do
		if type(profile) ~= "table" or type(profile.name) ~= "string" or profile.name == "" or #profile.name > MAX_NAME_BYTES or type(profile.values) ~= "table" then Fail("invalid profile " .. index) end
		local lowered = profile.name:lower()
		if names[lowered] then Fail("duplicate profile name: " .. profile.name) end
		names[lowered] = true
		-- Profiles saved by earlier versions have no reticle or sticky values; they start at the defaults.
		for key, value in pairs(profileDefaults) do
			if profile.values[key] == nil and (reticle.Defaults[key] ~= nil or fields[key] == "sticky") then profile.values[key] = value end
		end
		for key in pairs(profileDefaults) do Validate(key, profile.values[key]) end
	end
	if root.activeProfile > #profiles then Fail("invalid activeProfile: " .. tostring(root.activeProfile)) end
end

-- Full block character (UTF-8 bytes), used as the color swatch in descriptions.
local SWATCH = "\226\150\136"

local function NewProfile(name, source)
	local values = {}
	for key, value in pairs(source or profileDefaults) do values[key] = value end
	return { name = name, values = values }
end

local function Description(label, help)
	local heading = label:gsub("(%a)([%w]*)", function(first, rest) return first:upper() .. rest end)
	return heading .. "\n\n" .. help
end

local RELEASE_NOTES = "!Maxxessibility 0.4.0 adds Maxx Defaults and map reticle controls. Everything else is as in 0.3.2.\n\n"
	.. "Maxx Defaults: new installs start on a profile named Maxx Defaults, with every category styled at 150% in a soft pastel color from red through violet. To see ESO's own icons, turn !Maxxessibility off. Reset this profile and Defaults return a profile to Maxx Defaults. Saved profiles keep their own styles and names.\n\n"
	.. "MAP RETICLE... in the Map Profiler is saved in each Map Profile.\n\n"
	.. "Reticle speed: how fast the left stick moves the reticle on the world map, 25% to 200%. 100% is ESO's normal speed.\n\n"
	.. "Sticky icons: which icons the reticle snaps to, set for the category chosen in Category to edit. Styled, the default, snaps only to icons the profile styles. All snaps to every icon in the category. None never snaps, so a waypoint lands exactly where you aim. Icons that belong to no category never snap.\n\n"
	.. "Not included: a map button for these settings, PvP icons, pings, and icons drawn by other add-ons.\n\n"
	.. "Not yet verified on PS5: reticle speed, Styled and None, the new colors, and how the controls feel."

function MaxxessibilityInitializeSettings(onChange, version, diagnose)
	if type(version) ~= "string" or version == "" then Fail("add-on version is unavailable") end
	if not ZO_SavedVars or type(ZO_SavedVars.NewAccountWide) ~= "function" then
		Fail("required API unavailable: ZO_SavedVars.NewAccountWide")
	end
	local lib = LibHarvensAddonSettings
	if not lib or type(lib.AddAddon) ~= "function" then
		Fail("LibHarvensAddonSettings is required and must be enabled")
	end
	-- Version 3 stores a style per category and per icon type inside Map Profiles; older layouts are intentionally discarded.
	local root = ZO_SavedVars:NewAccountWide("MaxxessibilitySavedVariables", 3, nil, rootDefaults)
	for key in pairs(rootDefaults) do Validate(key, root[key]) end
	if root.profiles == nil then root.profiles = { NewProfile(FIRST_PROFILE) } end
	ValidateProfiles(root)

	local function Profiles() return root.profiles end
	local function Active() return root.profiles[root.activeProfile] end
	-- The rest of the add-on reads and writes settings as one flat table; per-icon keys go to the selected Map Profile.
	local saved = setmetatable({}, {
		__index = function(_, key)
			if profileDefaults[key] ~= nil then return Active().values[key] end
			return root[key]
		end,
		__newindex = function(_, key, value)
			if profileDefaults[key] ~= nil then Active().values[key] = value else root[key] = value end
		end,
	})

	-- What the menu is editing: a category, and either the whole category (0) or one icon type in it.
	local categoryIndex, memberIndex, colorChoice = 1, 0, 1
	local RefreshPalettes, SyncMemberItems
	local function ResetSelected()
		for key, value in pairs(profileDefaults) do Active().values[key] = value end
		categoryIndex, memberIndex, colorChoice = 1, 0, 1
		SyncMemberItems()
	end
	-- Defaults runs in the Map Profiler (the main list has no rows that offer it) and resets the selected profile only.
	local panel = lib:AddAddon("!Maxxessibility", { allowDefaults = true, allowRefresh = true, defaultsFunction = function()
		ResetSelected()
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
		panel:AddSetting(item)
	end

	-- Main list: the master switch, then the Map Profile in use, then the submenu used to configure profiles.
	Add(lib.ST_CHECKBOX, "!Maxxessibility", "Turn all !Maxxessibility effects on or off for every Map Profile.\n\nDefault: On.", "enabled")

	-- One shared table so the dropdown always lists the current profile names; SyncProfileItems keeps it up to date.
	local profileItems = {}
	local function SyncProfileItems()
		local profiles = Profiles()
		for index = 1, math.max(#profileItems, #profiles) do
			profileItems[index] = profiles[index] and { name = profiles[index].name } or nil
		end
	end
	SyncProfileItems()
	local actionIndex = 1
	local function Select(index)
		root.activeProfile = index
		categoryIndex, memberIndex, colorChoice, actionIndex = 1, 0, 1, 1
		SyncMemberItems()
	end
	panel:AddSetting({ type = lib.ST_DROPDOWN, label = "Map Profile", tooltip = Description("Map Profile", "Choose which set of icon styles is in use.\n\nEach profile keeps its own styles for every icon type. It changes only when you change it.\n\nCreate, rename, copy, reset and delete profiles in Map Profiler below."),
		items = profileItems, ignoreDefault = true,
		getFunction = function() return profileItems[root.activeProfile] end,
		setFunction = function(_, name)
			for index, profile in ipairs(Profiles()) do
				if profile.name == name then
					Select(index)
					Changed()
					return
				end
			end
		end })

	local profilerHelp = "Create, rename, copy, reset and delete Map Profiles.\n\nAlso edit the icon types of the selected profile.\n\nUp to " .. MAX_PROFILES .. " profiles."
	panel:AddSetting({ type = lib.ST_SECTION, label = "Map Profiler", tooltip = Description("Map Profiler", profilerHelp) })
	-- The library has no divider row and cannot nest submenus, so each part of the Map Profiler starts with a heading label.
	local function Heading(title, gap)
		panel:AddSetting({ type = lib.ST_LABEL, label = (gap and "\n" or "") .. title .. "...", canSelect = false })
	end
	Heading("PROFILE")
	panel:AddSetting({ type = lib.ST_LABEL, canSelect = true,
		label = function() return "Selected Profile (" .. root.activeProfile .. " of " .. #Profiles() .. "):\n" .. Active().name end,
		tooltip = Description("Selected profile", "The profile every control in Map Profiler changes.\n\nChoose another with Map Profile on the main list.") })

	local function NameTaken(name, except)
		for index, profile in ipairs(Profiles()) do
			if index ~= except and profile.name:lower() == name:lower() then return true end
		end
		return false
	end
	-- Names stay plain text: no color markup or control characters, single spaces, bounded length.
	local function CleanName(text)
		if type(text) ~= "string" then return nil end
		text = text:gsub("|", ""):gsub("%c", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
		if #text > MAX_NAME_BYTES then
			text = text:sub(1, MAX_NAME_BYTES):gsub("[\192-\255][\128-\191]*$", ""):gsub(" $", "")
		end
		if text == "" then return nil end
		return text
	end
	panel:AddSetting({ type = lib.ST_EDIT, label = "Profile name", maxChars = MAX_NAME_BYTES, ignoreDefault = true,
		tooltip = Description("Profile name", "Rename the selected profile.\n\nNames must be different from each other (capital letters do not count).\n\nNames are shortened if too long."),
		getFunction = function() return Active().name end,
		setFunction = function(text)
			local name = CleanName(text)
			if not name then return end
			if NameTaken(name, root.activeProfile) then
				d("!Maxxessibility: another Map Profile is already named " .. name)
				return
			end
			Active().name = name
			SyncProfileItems()
			Refresh()
		end })
	panel:AddSetting({ type = lib.ST_BUTTON, label = "New profile", buttonText = "Create", ignoreDefault = true,
		tooltip = Description("New profile", "Make a copy of the selected profile and switch to it.\n\nRename it afterwards.\n\nAt most " .. MAX_PROFILES .. " profiles."),
		disable = function() return #Profiles() >= MAX_PROFILES end,
		clickHandler = function()
			local profiles = Profiles()
			if #profiles >= MAX_PROFILES then return end
			local number = #profiles + 1
			while NameTaken("Profile " .. number) do number = number + 1 end
			profiles[#profiles + 1] = NewProfile("Profile " .. number, Active().values)
			SyncProfileItems()
			Select(#profiles)
			Changed()
		end })

	local categories, categoryOf = mapIcons.Categories, {}
	for _, category in ipairs(categories) do categoryOf[category.key] = category end
	local function MembersOf(categoryKey)
		local list = {}
		for _, member in ipairs(mapIcons.Members) do
			if member.category == categoryKey then list[#list + 1] = member end
		end
		return list
	end
	local function OwnPrefix(entry) return mapIcons.Prefix .. entry.key .. "_" end
	local function EditedCategory() return categories[categoryIndex] end
	local function EditedMember()
		if memberIndex == 0 then return nil end
		return MembersOf(EditedCategory().key)[memberIndex]
	end
	local function Inherits(member) return member ~= nil and saved[OwnPrefix(member) .. "inherit"] ~= false end
	-- The style an icon type really uses: its own, or its category's while it follows the category.
	local function UsedPrefix(member, category)
		if member and not Inherits(member) then return OwnPrefix(member) end
		return OwnPrefix(category)
	end
	local function EditPrefix() return UsedPrefix(EditedMember(), EditedCategory()) end
	local function Hex(prefix)
		local function Byte(value) return math.floor(value * 255 + 0.5) end
		return string.format("%02X%02X%02X", Byte(saved[prefix .. "red"]), Byte(saved[prefix .. "green"]), Byte(saved[prefix .. "blue"]))
	end
	local function EditedOff() return not saved.enabled or not saved[EditPrefix() .. "enabled"] or Inherits(EditedMember()) end

	-- One row per entry of the chosen category: a swatch in its color, then the size, then the name (the edited one in capitals).
	-- The Icon color code description shows each color's six-digit code in place of the name.
	local function PaletteRow(prefix, name, showCodes)
		if not saved.enabled or not saved[prefix .. "enabled"] then return "OFF  ---  " .. (showCodes and "Off" or name) end
		if saved[prefix .. "native"] then return "ESO  " .. saved[prefix .. "size"] .. "%  " .. (showCodes and "ESO color" or name) end
		local line = "|c" .. Hex(prefix) .. SWATCH .. "|r  " .. saved[prefix .. "size"] .. "%  " .. (showCodes and Hex(prefix) or name)
		local alpha = saved[prefix .. "alpha"]
		if alpha < 1 then line = line .. " (" .. math.floor(alpha * 100 + 0.5) .. "% opaque)" end
		return line
	end
	local function PaletteLines(showCodes)
		local category = EditedCategory()
		local whole = "Whole category"
		local lines = { PaletteRow(OwnPrefix(category), memberIndex == 0 and whole:upper() or whole, showCodes) }
		for index, member in ipairs(MembersOf(category.key)) do
			local name = index == memberIndex and member.title:upper() or member.title
			lines[#lines + 1] = PaletteRow(UsedPrefix(member, category), name, showCodes)
		end
		return table.concat(lines, "\n")
	end
	-- The Editing description says in plain words what the chosen category or icon type is, so it does not repeat the label.
	local editingSetting, stickySetting, StickyTooltip
	local function EditingTooltip()
		local category, member = EditedCategory(), EditedMember()
		if not member then
			return category.title .. "\n\n" .. category.about .. "\n\nYou are editing the whole category. Every icon type in it that uses the category style follows what you set here."
		end
		local state = "This icon type uses its category's style. To style it on its own, turn Use category style off."
		if not Inherits(member) then state = "This icon type has its own style. Turn Use category style on to follow its category again." end
		return member.title .. "\n\n" .. member.about .. "\n\nIt is part of the category " .. category.title .. ".\n\n" .. state
	end
	-- The description is a plain string the library reads when a row is selected, so it is rebuilt after every change.
	local paletteSettings = {}
	local function PaletteTooltip(entry) return Description(entry.label, PaletteLines(entry.showCodes) .. "\n\n" .. entry.help) end
	local function AddWithPalette(item, help, showCodes)
		local entry = { label = item.label, help = help, showCodes = showCodes }
		item.tooltip = PaletteTooltip(entry)
		local setting = panel:AddSetting(item)
		if type(setting) ~= "table" then setting = item end
		entry.setting = setting
		paletteSettings[#paletteSettings + 1] = entry
	end
	function RefreshPalettes()
		for _, entry in ipairs(paletteSettings) do entry.setting.tooltipText = PaletteTooltip(entry) end
		if editingSetting then editingSetting.tooltipText = EditingTooltip() end
		if stickySetting then stickySetting.tooltipText = StickyTooltip() end
	end

	local function IndexOf(items, name)
		for index, item in ipairs(items) do
			if item.name == name then return index end
		end
		Fail("invalid choice: " .. tostring(name))
	end
	-- Two linked lists: the category, then only that category's icon types (the first choice is the category itself).
	-- The second list is one shared table that SyncMemberItems rewrites whenever the category changes.
	local categoryItems, memberItems = {}, {}
	for index, category in ipairs(categories) do categoryItems[index] = { name = category.title } end
	function SyncMemberItems()
		local list = MembersOf(EditedCategory().key)
		memberItems[1] = { name = "Whole category" }
		for index, member in ipairs(list) do memberItems[index + 1] = { name = member.title } end
		for index = #list + 2, #memberItems do memberItems[index] = nil end
	end
	SyncMemberItems()

	Heading("EDIT ICONS", true)
	panel:AddSetting({ type = lib.ST_DROPDOWN, label = "Category to edit", tooltip = Description("Category to edit", "Choose a group of related icons.\n\nIcon to edit then lists only the icons in this group.\n\nDefault: Travel."),
		items = categoryItems, ignoreDefault = true,
		getFunction = function() return categoryItems[categoryIndex] end,
		setFunction = function(_, name)
			categoryIndex, memberIndex, colorChoice = IndexOf(categoryItems, name), 0, 1
			SyncMemberItems()
			RefreshPalettes()
			Refresh()
		end })
	panel:AddSetting({ type = lib.ST_DROPDOWN, label = "Icon to edit", tooltip = Description("Icon to edit", "Choose Whole category to edit the category's own style, or one icon type in the category.\n\nAn icon type uses its category's style until you turn Use category style off.\n\nDefault: Whole category."),
		items = memberItems, ignoreDefault = true,
		getFunction = function() return memberItems[memberIndex + 1] end,
		setFunction = function(_, name)
			memberIndex, colorChoice = IndexOf(memberItems, name) - 1, 1
			RefreshPalettes()
			Refresh()
		end })
	local editing = { type = lib.ST_LABEL, canSelect = true,
		label = function()
			local member = EditedMember()
			local second = "Whole category"
			if member then second = member.title .. (Inherits(member) and " (uses category style)" or " (own style)") end
			return "Editing: " .. EditedCategory().title .. "\n" .. second
		end,
		tooltip = EditingTooltip() }
	editingSetting = panel:AddSetting(editing)
	if type(editingSetting) ~= "table" then editingSetting = editing end
	panel:AddSetting({ type = lib.ST_CHECKBOX, label = "Use category style", tooltip = Description("Use category style", "On: this icon type looks like its category.\n\nOff: it has its own switch, size and color, starting as a copy of the category's style. Turn it back on to follow the category again.\n\nNot used for Whole category.\n\nDefault: On."),
		default = true, ignoreDefault = true,
		disable = function() return memberIndex == 0 end,
		getFunction = function()
			local member = EditedMember()
			return member == nil or Inherits(member)
		end,
		setFunction = function(value)
			local member = EditedMember()
			if not member then return end
			if value ~= true then
				local own, from = OwnPrefix(member), OwnPrefix(categoryOf[member.category])
				for _, field in ipairs(STYLE_FIELDS) do saved[own .. field] = saved[from .. field] end
			end
			saved[OwnPrefix(member) .. "inherit"] = value == true
			colorChoice = 1
			Changed()
		end })
	panel:AddSetting({ type = lib.ST_CHECKBOX, label = "Style this icon type", tooltip = Description("Style this icon type", "Enlarge and tint the chosen icon type, or the whole category.\n\nOff shows ESO's original icon.\n\nDefault: On."),
		default = false, ignoreDefault = true,
		disable = function() return Inherits(EditedMember()) end,
		getFunction = function() return saved[EditPrefix() .. "enabled"] end,
		setFunction = function(value) Set(EditPrefix() .. "enabled", value) end })
	panel:AddSetting({ type = lib.ST_SLIDER, label = "Icon size", tooltip = Description("Icon size", "Size relative to ESO's size for that icon.\n\n100% is unchanged.\n\nDefault: 150%."),
		min = 100, max = 300, step = 25, format = "%.0f", unit = "%", default = mapIcons.DefaultSize, ignoreDefault = true, disable = EditedOff,
		getFunction = function() return saved[EditPrefix() .. "size"] end,
		setFunction = function(value) Set(EditPrefix() .. "size", value) end })
	-- Set color to comes first so the picker and the hex row sit together at the end, with room around the hex entry.
	-- The choice moves the color at once and stays shown; Restore defaults returns it to the resting choice.
	local colorPlaceholder = "Choose a color..."
	local colorItems = { { name = colorPlaceholder }, { name = "ESO's original color" }, { name = "Starting color" } }
	local firstCategoryChoice = #colorItems
	for _, category in ipairs(categories) do colorItems[#colorItems + 1] = { name = "Color of " .. category.title } end
	AddWithPalette({ type = lib.ST_DROPDOWN, label = "Set color to",
		items = colorItems, default = colorPlaceholder, ignoreDefault = true, disable = EditedOff,
		getFunction = function() return colorItems[colorChoice] end,
		setFunction = function(_, name)
			local choice = IndexOf(colorItems, name)
			if choice == 1 then
				colorChoice = 1
				return
			end
			local prefix = EditPrefix()
			if choice == 2 then
				saved[prefix .. "native"] = true
			elseif choice == 3 then
				saved[prefix .. "native"] = false
				saved[prefix .. "red"], saved[prefix .. "green"], saved[prefix .. "blue"], saved[prefix .. "alpha"] = mapIcons.StartingColor(EditedMember() or EditedCategory())
			else
				local from = OwnPrefix(categories[choice - firstCategoryChoice])
				for _, field in ipairs({ "native", "red", "green", "blue", "alpha" }) do saved[prefix .. field] = saved[from .. field] end
			end
			colorChoice = choice
			Changed()
		end },
		"Pick ESO's own color, the starting color, or the color of a category.\n\nApplies as you move to each choice.\n\nTo make your own, use Icon color or Icon color code below.")

	AddWithPalette({ type = lib.ST_COLOR, label = "Icon color",
		ignoreDefault = true, disable = EditedOff,
		getFunction = function() local prefix = EditPrefix() return saved[prefix .. "red"], saved[prefix .. "green"], saved[prefix .. "blue"], saved[prefix .. "alpha"] end,
		setFunction = function(r, g, b, a)
			local prefix = EditPrefix()
			Validate(prefix .. "red", r) Validate(prefix .. "green", g) Validate(prefix .. "blue", b) Validate(prefix .. "alpha", a)
			saved[prefix .. "red"], saved[prefix .. "green"], saved[prefix .. "blue"], saved[prefix .. "alpha"] = r, g, b, a
			saved[prefix .. "native"] = false
			colorChoice = 1
			Changed()
		end,
		default = { mapIcons.DefaultColor[1], mapIcons.DefaultColor[2], mapIcons.DefaultColor[3], mapIcons.DefaultColor[4] } },
		"ESO's color picker.\n\nFully transparent hides the icon.\n\nIcons ESO grays out for an unowned chapter or DLC stay gray.\n\nThe list above shows the colors in this category.")

	-- ESO's picker has no hex field, so exact colors are typed here when the library provides a text row.
	if lib.ST_EDIT then
		AddWithPalette({ type = lib.ST_EDIT, label = "Icon color code", maxChars = 7, default = "", ignoreDefault = true, disable = EditedOff,
			getFunction = function()
				local prefix = EditPrefix()
				if saved[prefix .. "native"] then return "" end
				return Hex(prefix)
			end,
			setFunction = function(text)
				local digits = type(text) == "string" and text:gsub("^%s*#?", ""):gsub("%s+$", "") or ""
				if #digits ~= 6 or digits:find("%X") then return end
				local prefix = EditPrefix()
				saved[prefix .. "red"], saved[prefix .. "green"], saved[prefix .. "blue"] = tonumber(digits:sub(1, 2), 16) / 255, tonumber(digits:sub(3, 4), 16) / 255, tonumber(digits:sub(5, 6), 16) / 255
				saved[prefix .. "native"] = false
				colorChoice = 1
				Changed()
			end },
		"Type 6 hex digits, such as 00BF00, for an exact color.\n\nOpacity is kept.\n\nThe list above shows each color's code.", true)
	end

	-- Reticle settings are saved in each Map Profile, so a profile can carry the reticle it needs.
	Heading("MAP RETICLE", true)
	Add(lib.ST_SLIDER, "Reticle speed", "How fast the reticle moves across the world map when you push the left stick.\n\n100% is ESO's normal speed. Lower is slower and more precise.\n\nDefault: 100%.", "reticleSpeed",
		{ min = 25, max = 200, step = 25, format = "%.0f", unit = "%", default = reticle.Defaults.reticleSpeed, ignoreDefault = true })
	-- Sticky icons belong to a category, so the row follows Category to edit and its description names the category.
	local stickyItems = { { name = "All" }, { name = "None" }, { name = "Styled" } }
	local stickyValues, stickyIndexes = { All = "all", None = "none", Styled = "styled" }, { all = 1, none = 2, styled = 3 }
	local function StickyKey() return OwnPrefix(EditedCategory()) .. "sticky" end
	function StickyTooltip()
		return Description("Sticky icons", "Category: " .. EditedCategory().title .. "\n\nWhen you let go of the left stick on the world map, ESO slides the reticle onto a nearby icon. This chooses which icons in the category chosen in Category to edit it slides onto.\n\nAll: every icon in the category, as in ESO.\n\nNone: no icon in the category, so you can place a waypoint exactly where you aim.\n\nStyled: only the icons this profile styles.\n\nWorks on the world map with a controller.\n\nDefault: Styled.")
	end
	stickySetting = panel:AddSetting({ type = lib.ST_DROPDOWN, label = "Sticky icons", tooltip = StickyTooltip(), items = stickyItems, ignoreDefault = true,
		getFunction = function() return stickyItems[stickyIndexes[saved[StickyKey()]]] end,
		setFunction = function(_, name) Set(StickyKey(), stickyValues[name]) end })
	if type(stickySetting) ~= "table" then stickySetting = nil end

	-- The rarely used, destructive controls come last in the Map Profiler, after the icon controls.
	Heading("DELETE AND RESET", true)
	-- Choosing an action only sets this value; nothing runs until Apply is pressed.
	local ACTION_NONE, ACTION_DELETE, ACTION_RESET, ACTION_RESET_ALL = 1, 2, 3, 4
	local actionItems = { { name = "No action selected" }, { name = "Delete this profile" }, { name = "Reset this profile" }, { name = "Reset all profiles" } }
	local function ActionUnavailable()
		return actionIndex == ACTION_NONE or (actionIndex == ACTION_DELETE and #Profiles() <= 1)
	end
	panel:AddSetting({ type = lib.ST_DROPDOWN, label = "Action", ignoreDefault = true, items = actionItems,
		tooltip = Description("Action", "Choose what to do, then use Apply below. Choosing does not change anything by itself.\n\nDelete this profile: removes the selected profile. The last profile cannot be deleted.\n\nReset this profile: returns the selected profile to the Maxx Defaults: every category styled in its own pastel color, sticky icons set to Styled and the reticle speed at 100%. Other profiles are not changed.\n\nReset all profiles: deletes every profile and starts again with one profile named Maxx Defaults. The !Maxxessibility switch and Map icon diagnostics are not changed.\n\nIt returns to No action selected after each use, when you change profile and when the game loads."),
		getFunction = function() return actionItems[actionIndex] end,
		setFunction = function(_, name)
			actionIndex = IndexOf(actionItems, name)
			Refresh()
		end })
	panel:AddSetting({ type = lib.ST_BUTTON, label = "Apply", ignoreDefault = true,
		buttonText = function() return actionIndex == ACTION_NONE and "Apply" or "Apply: " .. actionItems[actionIndex].name end,
		tooltip = Description("Apply", "Carry out the action chosen in Action above.\n\nGreyed out until an action is chosen, and Delete this profile is greyed out when only one profile is left.\n\nThe action cannot be undone."),
		disable = ActionUnavailable,
		clickHandler = function()
			if ActionUnavailable() then return end
			local action = actionIndex
			actionIndex = ACTION_NONE
			if action == ACTION_DELETE then
				local profiles = Profiles()
				local index = root.activeProfile
				table.remove(profiles, index)
				SyncProfileItems()
				Select(math.min(index, #profiles))
			elseif action == ACTION_RESET then
				ResetSelected()
			else
				local profiles = Profiles()
				for index = #profiles, 1, -1 do profiles[index] = nil end
				profiles[1] = NewProfile(FIRST_PROFILE)
				SyncProfileItems()
				Select(1)
			end
			Changed()
		end })

	local aboutLabel = "About: " .. version .. "..."
	panel:AddSetting({ type = lib.ST_SECTION, label = aboutLabel, tooltip = aboutLabel .. "\n\nVersion, release notes and support." })
	panel:AddSetting({ type = lib.ST_LABEL, label = "Version: " .. version, canSelect = true,
		tooltip = "Version: " .. version .. "\n\nInstalled !Maxxessibility version.\n\nRelease notes\n\n" .. RELEASE_NOTES })
	Add(lib.ST_CHECKBOX, "Map icon diagnostics", "When turned on, prints how many icons of each type are on the current map.\n\nThen prints one Detail line per kind of icon, with ESO's own type, icon and an example name.\n\nTurn it off and on again to repeat.\n\nDefault: Off.", "mapIconDiagnostics")
	return saved
end
