-- The "Notifications" entry of the gamepad Group Finder: how the player is told about new groups,
-- how often to look, and one row per Find Group category that opens its filters.

local KelaPadUI = KelaPadUI

local Search = KelaPadUI.GroupFinderSearch
local Watches = KelaPadUI.GroupFinderWatches

-- Our own Group Finder mode, beside the game's ZO_GROUP_FINDER_MODES (numbers).
local MODE = "KelaNotifications"
local MENU_ICON = "EsoUI/Art/LFG/Gamepad/gp_LFG_groupFinder_findGroup.dds"
local ENTRY_TEMPLATE = "ZO_GamepadItemEntryTemplate"
local FILTER_DIALOG = "KELA_GROUP_FINDER_WATCH"
local INTERVAL_DIALOG = "KELA_GROUP_FINDER_INTERVAL"
-- The list starts with the role picker; the first row of our own comes after it.
local FIRST_ROW = 2

local function FormatInterval(seconds)
	return ZO_FormatTime(seconds, TIME_FORMAT_STYLE_DESCRIPTIVE, TIME_FORMAT_PRECISION_SECONDS)
end

local function RefreshRows()
	GROUP_FINDER_GAMEPAD.subcategoryList:RefreshVisible()
end

-- ---------------------------------------------------------------------------
-- The filters of one category: the game's own filter rows, without its category row
-- ---------------------------------------------------------------------------

local WatchFilters = ZO_GroupFinder_AdditionalFilters_Gamepad:Subclass()

local function CheckboxRow(text, isChecked, setChecked, isVisible)
	return
	{
		template = "ZO_CheckBoxTemplate_WithoutIndent_Gamepad",
		text = text,
		templateData =
		{
			setup = ZO_GamepadCheckBoxTemplate_Setup,
			checked = isChecked,
			setChecked = function(_, checked)
				setChecked(checked == true)
			end,
			visible = isVisible,
			callback = function(dialog)
				local control = dialog.entryList:GetTargetControl()
				if control then
					ZO_GamepadCheckBoxTemplate_OnClicked(control)
					SCREEN_NARRATION_MANAGER:QueueDialog(dialog)
				end
			end,
			narrationText = ZO_GetDefaultParametricListToggleNarrationText,
		},
	}
end

function WatchFilters:BuildRows()
	local rows =
	{
		CheckboxRow(GetString(KELA_GROUP_FINDER_WATCH), function()
			return self.isOn
		end, function(checked)
			self.isOn = checked
		end),
		CheckboxRow(GetString(KELA_GROUP_FINDER_WATCH_BOTH), function()
			return self.bothDifficulties
		end, function(checked)
			self.bothDifficulties = checked
		end, function()
			return Watches.HAS_DIFFICULTY[self.category] == true
		end),
	}
	local categoryHeader = GetString(SI_GAMEPAD_GROUP_FINDER_FILTERS_CATEGORY)
	for _, row in ipairs(self:BuildFiltersList()) do
		if row.header ~= categoryHeader then
			rows[#rows + 1] = row
		end
	end
	return rows
end

-- The game's Initialize calls this to register its dialog; ours is registered here instead.
function WatchFilters:InitializeFiltersDialog()
	KelaPadUI.RegisterGamepadDialog(FILTER_DIALOG,
	{
		gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
		blockDialogReleaseOnPress = true,
		setup = function(dialog)
			dialog.dropdowns = {}
			ZO_GenericGamepadDialog_RefreshText(dialog, GetString("SI_GROUPFINDERCATEGORY", self.category))
			dialog:setupFunc()
		end,
		parametricList = self:BuildRows(),
		onHidingCallback = function(dialog)
			for _, dropdown in ipairs(dialog.dropdowns or {}) do
				dropdown:Deactivate()
			end
			dialog.dropdowns = nil
			-- The rows edit the game's one set of filters, so the player's go back however it closes.
			if self.playerFilters then
				Search.WriteFilters(self.playerFilters)
				self.playerFilters = nil
			end
		end,
		buttons =
		{
			{
				keybind = "DIALOG_PRIMARY",
				text = SI_GAMEPAD_SELECT_OPTION,
				callback = function(dialog)
					local data = dialog.entryList:GetTargetData()
					if data and data.callback then
						data.callback(dialog)
					end
				end,
				enabled = function(dialog)
					local data = dialog and dialog.entryList:GetTargetData()
					if data and type(data.enabled) == "function" then
						return data.enabled(dialog)
					end
					return true
				end,
			},
			{
				keybind = "DIALOG_NEGATIVE",
				text = SI_DIALOG_CANCEL,
				callback = function()
					ZO_Dialogs_ReleaseDialogOnButtonPress(FILTER_DIALOG)
				end,
			},
			{
				keybind = "DIALOG_SECONDARY",
				text = SI_SAVE,
				callback = function()
					Watches.SaveCurrentFilters(self.category, self.isOn, self.bothDifficulties)
					ZO_Dialogs_ReleaseDialogOnButtonPress(FILTER_DIALOG)
					RefreshRows()
				end,
			},
			{
				keybind = "DIALOG_RESET",
				text = SI_GROUP_FINDER_FILTERS_RESET,
				callback = function(dialog)
					self.bothDifficulties = false
					Search.WriteFilters({ category = self.category })
					self:Refresh()
					SCREEN_NARRATION_MANAGER:QueueDialog(dialog)
				end,
			},
		},
	})
end

function WatchFilters:Refresh()
	ZO_GroupFinder_AdditionalFilters_Gamepad.Refresh(self)
	-- The game's method rebuilds only its own dialog.
	local dialog = ZO_Dialogs_FindDialog(FILTER_DIALOG)
	if dialog then
		dialog.dropdowns = {}
		local NO_LIMIT = nil
		local RESELECT = true
		ZO_GenericParametricListGamepadDialogTemplate_RebuildEntryList(dialog, NO_LIMIT, RESELECT)
	end
end

function WatchFilters:Show(category)
	local watch = Watches.Get(category)
	self.category = category
	-- Opening a category for the first time is a wish to watch it.
	self.isOn = watch == nil or watch.on == true
	self.bothDifficulties = watch ~= nil and watch.bothDifficulties == true
	self.playerFilters = Search.ReadFilters()
	Search.WriteFilters(Watches.GetFilters(category))
	ZO_Dialogs_ShowGamepadDialog(FILTER_DIALOG)
end

-- ---------------------------------------------------------------------------
-- How often to look
-- ---------------------------------------------------------------------------

local function RegisterIntervalDialog()
	local rows = {}
	for _, seconds in ipairs(Watches.INTERVALS) do
		rows[#rows + 1] =
		{
			template = "ZO_GamepadMenuEntryTemplate",
			text = FormatInterval(seconds),
			templateData =
			{
				setup = ZO_SharedGamepadEntry_OnSetup,
				callback = function()
					Watches.SetSeconds(seconds)
					ZO_Dialogs_ReleaseDialogOnButtonPress(INTERVAL_DIALOG)
					RefreshRows()
				end,
			},
		}
	end
	KelaPadUI.RegisterGamepadDialog(INTERVAL_DIALOG,
	{
		gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
		blockDialogReleaseOnPress = true,
		title = { text = KELA_GROUP_FINDER_INTERVAL },
		mainText = { text = KELA_GROUP_FINDER_INTERVAL_TEXT },
		setup = function(dialog)
			dialog:setupFunc()
			for index, seconds in ipairs(Watches.INTERVALS) do
				if seconds == Watches.GetSeconds() then
					dialog.entryList:SetSelectedIndexWithoutAnimation(index)
				end
			end
		end,
		parametricList = rows,
		buttons = KelaPadUI.ParametricSelectBackButtons(INTERVAL_DIALOG),
	})
end

-- ---------------------------------------------------------------------------
-- The menu
-- ---------------------------------------------------------------------------

local function AddRow(list, name, getValue, onSelect)
	local entry = ZO_GamepadEntryData:New(name)
	entry:AddSubLabel(getValue)
	entry.selectCallback = onSelect
	list:AddEntry(ENTRY_TEMPLATE, entry)
end

local function AddToggleRow(list, name, isOn, setOn)
	AddRow(list, name, function()
		return GetString(isOn() and SI_CHECK_BUTTON_ON or SI_CHECK_BUTTON_OFF)
	end, function()
		setOn(not isOn())
		PlaySound(SOUNDS.DEFAULT_CLICK)
		RefreshRows()
	end)
end

function KelaPadUI.SetupGroupFinderNotifications()
	if KelaPadUI.GroupFinderNotificationsInitialized then
		return
	end
	KelaPadUI.GroupFinderNotificationsInitialized = true

	local watchFilters = WatchFilters:New()
	RegisterIntervalDialog()
	KelaPadUI.GroupFinderJoin.Setup()
	KelaPadUI.GroupFinderAlerts.Setup()

	-- True from the moment our screen is drawn until the menu behind it is drawn again.
	local cameFromNotifications = false

	-- The game lists Find Group and Create Group, or My Listing; ours goes below.
	SecurePostHook(ZO_GroupFinder_Gamepad, "RefreshCategoryList", function(self, resetToTop)
		-- SetMode looks up the fragments of every mode it enters or leaves.
		self.modeFragmentGroups[MODE] = self.modeFragmentGroups[MODE] or {}

		local entry = ZO_GamepadEntryData:New(GetString(SI_GAMEPAD_NOTIFICATIONS_CATEGORY_HEADER))
		entry.mode = MODE
		entry:AddIcon(MENU_ICON)
		entry.selectedIconTint = ZO_WHITE
		entry.unselectedIconTint = ZO_GAMEPAD_UNSELECTED_COLOR
		local list = self.categoryList
		list:AddEntry(ENTRY_TEMPLATE, entry)
		list:Commit(resetToTop)
		if cameFromNotifications and self.scene:GetState() == SCENE_SHOWN then
			list:SetSelectedIndexWithoutAnimation(list:GetNumEntries())
		end
		cameFromNotifications = false
	end)

	SecurePostHook(ZO_GroupFinder_Gamepad, "RefreshSubcategoryList", function(self)
		if self.mode ~= MODE then
			return
		end
		cameFromNotifications = true
		local list = self.subcategoryList
		AddToggleRow(list, GetString(KELA_GROUP_FINDER_NOTIFY_CHAT), Watches.IsChatOn, Watches.SetChatOn)
		AddToggleRow(list, GetString(KELA_GROUP_FINDER_NOTIFY_SCREEN), Watches.IsScreenOn, Watches.SetScreenOn)
		AddToggleRow(list, GetString(KELA_GROUP_FINDER_NOTIFY_GROUPED), Watches.IsGroupedOn, Watches.SetGroupedOn)
		AddRow(list, GetString(KELA_GROUP_FINDER_INTERVAL), function()
			return FormatInterval(Watches.GetSeconds())
		end, function()
			ZO_Dialogs_ShowGamepadDialog(INTERVAL_DIALOG)
		end)
		for _, category in ipairs(Search.CATEGORIES) do
			if IsGroupFinderCategoryAvailable(category) then
				AddRow(list, GetString("SI_GROUPFINDERCATEGORY", category), function()
					return Watches.GetSummary(category)
				end, function()
					watchFilters:Show(category)
				end)
			end
		end
		list:Commit()
		list:SetSelectedIndexWithoutAnimation(FIRST_ROW)
	end)

	-- The game titles every mode it does not know "Group Finder".
	SecurePostHook(ZO_GroupFinder_Gamepad, "RefreshHeader", function(self)
		if self.mode == MODE then
			ZO_GamepadGenericHeader_Refresh(self.header, { titleText = GetString(SI_GAMEPAD_NOTIFICATIONS_CATEGORY_HEADER) })
		end
	end)
end
