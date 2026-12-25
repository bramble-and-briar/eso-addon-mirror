ESOMaxxAntiquities = {}

local DIALOG = "ESOMaxxAntiquityFilters"
local qualityNames = { "White / other", "Green", "Blue", "Purple", "Yellow" }
local qualityConstants = { "ANTIQUITY_QUALITY_WHITE", "ANTIQUITY_QUALITY_GREEN", "ANTIQUITY_QUALITY_BLUE", "ANTIQUITY_QUALITY_PURPLE", "ANTIQUITY_QUALITY_GOLD" }
local difficultyNames = { "Simple", "Intermediate", "Advanced", "Master", "Ultimate", "Other / unknown" }
local difficultyConstants = { "ANTIQUITY_DIFFICULTY_SIMPLE", "ANTIQUITY_DIFFICULTY_INTERMEDIATE", "ANTIQUITY_DIFFICULTY_ADVANCED", "ANTIQUITY_DIFFICULTY_MASTER", "ANTIQUITY_DIFFICULTY_ULTIMATE" }
local structureNames = { "Fragment", "Standalone" }
local rewardNames = { "Furniture", "Mythic", "Other / unknown", "Treasure", "Motif chapter", "Motif book" }
local progressNames = { "All", "Never recovered", "Previously recovered" }
local availabilityNames = { "All", "Can scry now" }
local sortNames = { "ESO default", "Name", "Quality", "Soonest expiration" }

local settings, journal, installed
local rewardOptions = {}
local warned = false

local function Warn(message)
	if not warned then d("ESO Maxx: Antiquities filters unavailable: " .. message) warned = true end
end

local function Active()
	return settings and settings.enabled and settings.antiquitiesEnabled
end

local function Filters()
	return settings.antiquityFilters
end

local function HasSelection(selection)
	for _, enabled in pairs(selection) do if enabled then return true end end
	return false
end

local function RewardKind(data)
	local set = data:GetAntiquitySetData()
	local reward = set and set:GetRewardId() or 0
	if not reward or reward == 0 then reward = data:GetRewardId() end
	if not reward or reward == 0 then return 3 end
	local rewardType = GetRewardType(reward)
	if rewardType == REWARD_ENTRY_TYPE_COLLECTIBLE then
		local id = GetCollectibleRewardCollectibleId(reward)
		if not id or id == 0 then return 3 end
		local category = GetCollectibleCategoryType(id)
		if category == COLLECTIBLE_CATEGORY_TYPE_FURNITURE then return 1 end
		if category and category ~= COLLECTIBLE_CATEGORY_TYPE_INVALID then
			local name = GetString("SI_COLLECTIBLECATEGORYTYPE", category)
			if name and name ~= "" then return nil, "collectible:" .. category, "Collectible: " .. name end
		end
		return 3
	end
	if rewardType ~= REWARD_ENTRY_TYPE_ITEM then return 3 end
	local link = GetItemRewardItemLink(reward, 1)
	if not link or link == "" then return 3 end
	local itemType, specialized = GetItemLinkItemType(link)
	if GetItemLinkDisplayQuality(link) == ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE then return 2 end
	if itemType == ITEMTYPE_FURNISHING then return 1 end
	if itemType == ITEMTYPE_TREASURE then return 4 end
	if itemType == ITEMTYPE_RACIAL_STYLE_MOTIF then
		if specialized == SPECIALIZED_ITEMTYPE_RACIAL_STYLE_MOTIF_CHAPTER then return 5 end
		if specialized == SPECIALIZED_ITEMTYPE_RACIAL_STYLE_MOTIF_BOOK then return 6 end
	end
	if itemType and itemType ~= ITEMTYPE_NONE then
		local name
		if specialized and specialized ~= SPECIALIZED_ITEMTYPE_NONE then name = GetString("SI_SPECIALIZEDITEMTYPE", specialized) end
		if not name or name == "" then
			name = GetString("SI_ITEMTYPE", itemType)
			specialized = 0
		end
		if name and name ~= "" then return nil, "item:" .. itemType .. ":" .. specialized, "Item: " .. name end
	end
	return 3
end

function ESOMaxxAntiquities.Matches(data, filters)
	local recovered = data:HasRecovered()
	if filters.progress == 2 and recovered then return false end
	if filters.progress == 3 and not recovered then return false end
	if filters.availability == 2 and not data:CanScry() then return false end
	if HasSelection(filters.qualities) then
		local matched = false
		local known = false
		for index = 2, #qualityConstants do
			if data:GetQuality() == _G[qualityConstants[index]] then known = true matched = filters.qualities[index] break end
		end
		if not matched and not (not known and filters.qualities[1]) then return false end
	end
	if HasSelection(filters.difficulties) then
		local matched, known = false, false
		for index, constant in ipairs(difficultyConstants) do
			if data:GetDifficulty() == _G[constant] then known = true matched = filters.difficulties[index] break end
		end
		if not matched and not (not known and filters.difficulties[6]) then return false end
	end
	if HasSelection(filters.structures) then
		local fragment = data:IsSetFragment()
		if not ((fragment and filters.structures[1]) or (not fragment and filters.structures[2])) then return false end
	end
	if HasSelection(filters.rewards) or HasSelection(filters.rewardKinds) then
		local index, key = RewardKind(data)
		if not ((index and filters.rewards[index]) or (key and filters.rewardKinds[key])) then return false end
	end
	return true
end

local function Compare(a, b, mode)
	local left, right = a.data, b.data
	if mode == 3 and left:GetQuality() ~= right:GetQuality() then return left:GetQuality() > right:GetQuality() end
	if mode == 4 then
		local l, r = left:GetLeadTimeRemainingS(), right:GetLeadTimeRemainingS()
		if l <= 0 then l = math.huge end
		if r <= 0 then r = math.huge end
		if l ~= r then return l < r end
	end
	local l, r = left:GetName(), right:GetName()
	if l ~= r then return l < r end
	return left:GetId() < right:GetId()
end

function ESOMaxxAntiquities.FilterRows(rows, filters)
	for _, entry in ipairs(rows) do
		local data = type(entry) == "table" and entry.data
		if not data or (type(data.GetId) ~= "function" and not data.label) then
			Warn("unrecognized journal row; the original list is retained.")
			return nil
		end
	end
	local output, heading, section, count = {}, nil, {}, 0
	local options = {}
	for _, entry in ipairs(rows) do
		if type(entry.data.GetId) == "function" then
			local _, key, label = RewardKind(entry.data)
			if key then options[key] = label end
		end
	end
	rewardOptions = options
	local function Flush()
		if #section == 0 then heading = nil return end
		if filters.sort ~= 1 then table.sort(section, function(a, b) return Compare(a, b, filters.sort) end) end
		if heading then output[#output + 1] = heading end
		for index, entry in ipairs(section) do
			entry.data.headerNarrationText = index == 1 and heading and heading.data.label or nil
			output[#output + 1] = entry
			count = count + 1
		end
		heading, section = nil, {}
	end
	for _, entry in ipairs(rows) do
		local data = entry.data
		if data and type(data.GetId) == "function" then
			if ESOMaxxAntiquities.Matches(data, filters) then section[#section + 1] = entry end
		elseif data and data.label then
			Flush()
			heading = entry
		end
	end
	Flush()
	for index = #rows, 1, -1 do rows[index] = nil end
	for index, entry in ipairs(output) do rows[index] = entry end
	return count
end

local function CurrentScryable()
	local category = journal and journal:GetCurrentSubcategoryData()
	return Active() and category and ZO_IsAntiquityScryableSubcategory(category)
end

local function HasActiveFilters()
	local f = Filters()
	return f.progress ~= 1 or f.availability ~= 1 or f.sort ~= 1
		or HasSelection(f.qualities) or HasSelection(f.difficulties) or HasSelection(f.structures)
		or HasSelection(f.rewards) or HasSelection(f.rewardKinds)
end

local function Refresh()
	if journal and journal.RefreshAntiquities then journal:RefreshAntiquities() end
	if installed then
		KEYBIND_STRIP:UpdateKeybindButtonGroup(journal.keybindStripDescriptor)
		KEYBIND_STRIP:UpdateKeybindButtonGroup(ANTIQUITY_JOURNAL_GAMEPAD.subcategoryList.keybindStripDescriptor)
	end
end

local function Reset()
	local filters = Filters()
	filters.progress, filters.availability, filters.sort = 1, 1, 1
	filters.qualities, filters.difficulties, filters.structures, filters.rewards, filters.rewardKinds = {}, {}, {}, {}, {}
end

local function ClearHiddenChoices()
	local f = Filters()
	if not settings.debuggingEnabled and (f.qualities[1] or f.difficulties[6] or f.rewards[3]) then
		f.qualities[1], f.difficulties[6], f.rewards[3] = nil, nil, nil
		d("ESO Maxx: Hidden Other / unknown antiquity filters were cleared because Debugging is off.")
		return true
	end
	return false
end

local function AddOption(entries, header, label, action)
	local data = ZO_GamepadEntryData:New(label())
	data.setup = ZO_SharedGamepadEntry_OnSetup
	data.maxxLabel, data.maxxAction = label, action
	entries[#entries + 1] = { template = "ZO_GamepadItemEntryTemplate", header = header, entryData = data }
end

local function CreateEntries(entries)
	local f = Filters()
	AddOption(entries, nil, function() return "Clear all filters and sorting" end, function() Reset() end)
	local function AddChoice(header, key, choices)
		AddOption(entries, header, function() return choices[f[key]] end,
			function(direction) f[key] = (f[key] - 1 + direction) % #choices + 1 end)
	end
	AddChoice("Recovery", "progress", progressNames)
	AddChoice("Availability", "availability", availabilityNames)
	AddChoice("Sort", "sort", sortNames)
	local function AddGroup(header, group, names, first, last)
		for index = first or 1, last or #names do
			local i, name = index, names[index]
			AddOption(entries, index == (first or 1) and header or nil,
				function() return name .. ": " .. (f[group][i] and "On" or "Off") end,
				function() f[group][i] = not f[group][i] or nil end)
		end
	end
	AddGroup("Color", "qualities", qualityNames, 2)
	if settings.debuggingEnabled then
		AddOption(entries, nil, function() return "Other / unknown: " .. (f.qualities[1] and "On" or "Off") end,
			function() f.qualities[1] = not f.qualities[1] or nil end)
	end
	AddGroup("Difficulty", "difficulties", difficultyNames, 1, settings.debuggingEnabled and 6 or 5)
	AddGroup("Structure", "structures", structureNames)
	AddGroup("Reward", "rewards", rewardNames, 1, 2)
	AddGroup(nil, "rewards", rewardNames, 4, 6)
	local options = {}
	for key, label in pairs(rewardOptions) do options[key] = label end
	for key, label in pairs(f.rewardKinds) do if not options[key] then options[key] = label end end
	local keys = {}
	for key in pairs(options) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) if options[a] == options[b] then return a < b end return options[a] < options[b] end)
	for _, key in ipairs(keys) do
		local chosen, label = key, options[key]
		AddOption(entries, nil, function() return label .. ": " .. (f.rewardKinds[chosen] and "On" or "Off") end,
			function() if f.rewardKinds[chosen] then f.rewardKinds[chosen] = nil else f.rewardKinds[chosen] = label end end)
	end
	if settings.debuggingEnabled then
		AddOption(entries, nil, function() return "Other / unknown: " .. (f.rewards[3] and "On" or "Off") end,
			function() f.rewards[3] = not f.rewards[3] or nil end)
	end
end

local function UpdateEntries(dialog)
	for _, entry in ipairs(dialog.info.parametricList) do
		entry.entryData:SetText(entry.entryData.maxxLabel())
	end
	dialog.entryList:RefreshVisible()
end

local function ChangeSelection(dialog, direction)
	local data = dialog.entryList:GetTargetData()
	if data and data.maxxAction then
		data.maxxAction(direction)
		UpdateEntries(dialog)
	end
end

local function RegisterDialog()
	ZO_Dialogs_RegisterCustomDialog(DIALOG, {
		gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
		title = { text = "ESO Maxx Filters" },
		setup = function(dialog)
			local entries = dialog.info.parametricList
			ZO_ClearNumericallyIndexedTable(entries)
			CreateEntries(entries)
			dialog:setupFunc()
			local movement = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_HORIZONTAL, nil, function()
				return -DIRECTIONAL_INPUT:GetX(ZO_DI_LEFT_STICK_NO_KEYBOARD)
			end)
			local original = dialog.UpdateDirectionalInput
			local function UpdateInput(self)
				local move = movement:CheckMovement()
				local selected = self.entryList:GetTargetData()
				if selected and selected ~= entries[1].entryData then
					if move == MOVEMENT_CONTROLLER_MOVE_PREVIOUS then ChangeSelection(self, -1)
					elseif move == MOVEMENT_CONTROLLER_MOVE_NEXT then ChangeSelection(self, 1) end
				end
				original(self)
			end
			dialog.maxxOriginalInput = original
			dialog.maxxInput = UpdateInput
			dialog.UpdateDirectionalInput = UpdateInput
		end,
		onHidingCallback = function(dialog)
			if dialog.UpdateDirectionalInput == dialog.maxxInput then dialog.UpdateDirectionalInput = dialog.maxxOriginalInput end
			dialog.maxxInput, dialog.maxxOriginalInput = nil, nil
		end,
		parametricList = {},
		blockDialogReleaseOnPress = true,
		buttons = {
			{ keybind = "DIALOG_PRIMARY", text = SI_GAMEPAD_SELECT_OPTION, callback = function(dialog)
				ChangeSelection(dialog, 1)
			end },
			{ keybind = "DIALOG_NEGATIVE", text = SI_GAMEPAD_BACK_OPTION, callback = function()
				Refresh()
				ZO_Dialogs_ReleaseDialogOnButtonPress(DIALOG)
			end },
		},
		noChoiceCallback = function() Refresh() end,
	})
end

local function Install()
	if installed then return true end
	journal = ANTIQUITY_JOURNAL_LIST_GAMEPAD
	local root = ANTIQUITY_JOURNAL_GAMEPAD
	if not journal or not root or not root.subcategoryList or not journal.keybindStripDescriptor
		or not root.subcategoryList.keybindStripDescriptor or type(journal.CommitScrollList) ~= "function"
		or type(journal.GetCurrentSubcategoryData) ~= "function" or type(journal.GetListControl) ~= "function"
		or not journal.titleLabel or not journal.emptyLabel or type(ZO_PreHook) ~= "function"
		or not KEYBIND_STRIP or type(KEYBIND_STRIP.UpdateKeybindButtonGroup) ~= "function"
		or type(ZO_IsAntiquityScryableSubcategory) ~= "function" or type(GetString) ~= "function"
		or type(ZO_ScrollList_GetDataList) ~= "function" or type(ZO_Dialogs_RegisterCustomDialog) ~= "function"
		or type(ZO_Dialogs_ShowGamepadDialog) ~= "function" or type(ZO_Dialogs_ReleaseDialogOnButtonPress) ~= "function"
		or type(ZO_ClearNumericallyIndexedTable) ~= "function" or not ZO_GamepadEntryData
		or type(ZO_GamepadEntryData.New) ~= "function" or not GAMEPAD_DIALOGS or not GAMEPAD_DIALOGS.PARAMETRIC
		or not ZO_MovementController or type(ZO_MovementController.New) ~= "function"
		or not MOVEMENT_CONTROLLER_DIRECTION_HORIZONTAL or not MOVEMENT_CONTROLLER_MOVE_PREVIOUS or not MOVEMENT_CONTROLLER_MOVE_NEXT
		or not DIRECTIONAL_INPUT or type(DIRECTIONAL_INPUT.GetX) ~= "function" or not ZO_DI_LEFT_STICK_NO_KEYBOARD
		or type(ZO_SharedGamepadEntry_OnSetup) ~= "function" or type(GetRewardType) ~= "function"
		or type(GetItemRewardItemLink) ~= "function" or type(GetItemLinkItemType) ~= "function"
		or type(GetItemLinkDisplayQuality) ~= "function" or type(GetCollectibleRewardCollectibleId) ~= "function"
		or type(GetCollectibleCategoryType) ~= "function" or ITEMTYPE_FURNISHING == nil or ITEMTYPE_TREASURE == nil
		or ITEMTYPE_RACIAL_STYLE_MOTIF == nil or ITEMTYPE_NONE == nil or SPECIALIZED_ITEMTYPE_NONE == nil
		or SPECIALIZED_ITEMTYPE_RACIAL_STYLE_MOTIF_CHAPTER == nil or SPECIALIZED_ITEMTYPE_RACIAL_STYLE_MOTIF_BOOK == nil
		or COLLECTIBLE_CATEGORY_TYPE_FURNITURE == nil or COLLECTIBLE_CATEGORY_TYPE_INVALID == nil
		or ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE == nil or REWARD_ENTRY_TYPE_ITEM == nil or REWARD_ENTRY_TYPE_COLLECTIBLE == nil then
		return false
	end
	for _, constant in ipairs(qualityConstants) do if _G[constant] == nil then return false end end
	for _, constant in ipairs(difficultyConstants) do if _G[constant] == nil then return false end end
	RegisterDialog()
	local function AddBindings(descriptor)
		table.insert(descriptor, { order = 25, keybind = "UI_SHORTCUT_SECONDARY", name = "Set Maxx Filters",
			visible = CurrentScryable, callback = function() ZO_Dialogs_ShowGamepadDialog(DIALOG) end })
		table.insert(descriptor, { order = 26, keybind = "UI_SHORTCUT_QUATERNARY", name = "Clear Maxx Filters",
			visible = CurrentScryable, enabled = HasActiveFilters, callback = function()
				if HasActiveFilters() then Reset() Refresh() end
			end })
	end
	AddBindings(journal.keybindStripDescriptor)
	AddBindings(root.subcategoryList.keybindStripDescriptor)
	ZO_PreHook(journal, "CommitScrollList", function(self)
		if CurrentScryable() then
			local count = ESOMaxxAntiquities.FilterRows(ZO_ScrollList_GetDataList(self:GetListControl()), Filters())
			if count then
				self.titleLabel:SetText(self.headerText .. " - " .. count .. " results")
				self.emptyLabel:SetText("No matching antiquities. Open Maxx Filters to change or clear filters.")
			else
				self.emptyLabel:SetText(GetString(SI_ANTIQUITY_EMPTY_LIST))
			end
		else
			self.emptyLabel:SetText(GetString(SI_ANTIQUITY_EMPTY_LIST))
		end
		return false
	end)
	installed = true
	return true
end

function ESOMaxxAntiquities.Initialize(saved)
	settings = saved
	if saved.antiquityFilters == nil then saved.antiquityFilters = {} end
	local f = saved.antiquityFilters
	local function Invalid(key)
		d("ESO Maxx: Antiquities filters unavailable: invalid saved " .. key .. ". Existing settings were retained.")
		return function() end
	end
	if type(f) ~= "table" then return Invalid("filters") end
	for _, item in ipairs({ { "progress", #progressNames }, { "availability", #availabilityNames }, { "sort", #sortNames } }) do
		local key, maximum = item[1], item[2]
		if f[key] == nil then f[key] = 1 end
		if type(f[key]) ~= "number" or f[key] % 1 ~= 0 or f[key] < 1 or f[key] > maximum then return Invalid(key) end
	end
	for _, item in ipairs({ { "qualities", #qualityNames + 1 }, { "types", 4 }, { "difficulties", #difficultyNames }, { "structures", #structureNames }, { "rewards", #rewardNames } }) do
		local key, maximum = item[1], item[2]
		if f[key] == nil then f[key] = {} end
		if type(f[key]) ~= "table" then return Invalid(key) end
		for index, value in pairs(f[key]) do
			if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > maximum or type(value) ~= "boolean" then
				return Invalid(key)
			end
		end
	end
	if f.rewardKinds == nil then f.rewardKinds = {} end
	if type(f.rewardKinds) ~= "table" then return Invalid("rewardKinds") end
	if f.rewardCoverageMigrated ~= nil and type(f.rewardCoverageMigrated) ~= "boolean" then return Invalid("rewardCoverageMigrated") end
	for key, label in pairs(f.rewardKinds) do
		if type(key) ~= "string" or not (key:match("^item:%d+:%d+$") or key:match("^collectible:%d+$"))
			or type(label) ~= "string" or label == "" then return Invalid("rewardKinds") end
	end
	if f.qualities[6] then d("ESO Maxx: Orange lead quality was removed; review your Antiquities quality filters.") end
	f.qualities[6] = nil
	if HasSelection(f.types) then
		if f.types[2] and (f.types[1] or f.types[3] or f.types[4]) then
			d("ESO Maxx: Antiquities type filters changed; please reselect Structure and Reward filters.")
		elseif f.types[2] then f.structures[1] = true
		else f.rewards[1], f.rewards[2], f.rewards[3] = f.types[1], f.types[3], f.types[4] end
	end
	f.types = nil
	if not f.rewardCoverageMigrated then
		if f.rewards[3] then
			f.rewards[3] = nil
			d("ESO Maxx: Reward categories changed; the previous Other / unknown choice was cleared. Please reselect rewards.")
		end
		f.rewardCoverageMigrated = true
	end
	ClearHiddenChoices()
	if not Install() then
		if EVENT_PLAYER_ACTIVATED and EVENT_MANAGER and type(EVENT_MANAGER.RegisterForEvent) == "function" then
			EVENT_MANAGER:RegisterForEvent("ESOMaxxAntiquities", EVENT_PLAYER_ACTIVATED, function()
				if Install() then EVENT_MANAGER:UnregisterForEvent("ESOMaxxAntiquities", EVENT_PLAYER_ACTIVATED)
				else Warn("gamepad journal integration was not found; existing ESO Maxx features remain available.") end
			end)
		else
			Warn("gamepad journal integration was not found; existing ESO Maxx features remain available.")
		end
	end
	return function(newSettings)
		settings = newSettings
		if ClearHiddenChoices() then Refresh() end
		if not installed and Active() and not Install() then Warn("gamepad journal integration was not found.") end
	end
end
