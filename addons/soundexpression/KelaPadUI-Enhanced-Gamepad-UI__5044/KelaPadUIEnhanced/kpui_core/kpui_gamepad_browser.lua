-- KelaPadUI gamepad data browser: "filters on the left, sortable table on the right" for any data
-- source, built only from the game's gamepad classes:
--
--   * left: a ZO_Gamepad_ParametricList_Screen with a tab bar (L1/R1 switch sources) and the
--     source's filters, search first;
--   * right: one ZO_GamepadInteractiveSortFilterList per source across quadrants 2-4, with the
--     game's column headers (up from the first row, A sorts), row focus, triggers to the first and
--     last row, and Back to the filters. A browser with one source has no tab to switch to, so
--     there L1/R1 change the sort column.
--
-- A source is a plain table. Only GetColumns and GetRows are required. `record` is whatever GetRows
-- returns, passed back unchanged.
--
--   name                      string, or function returning it (tab text)
--   rowFont, iconColumn       font of the rows; column of the icon (default 1)
--   Activate(source)          called before the source is shown
--   GetColumns(source)        { { title, key, width, align } } left to right; `width` is relative,
--                             `key` is the sort key
--   GetRows(source)           array of records, already filtered
--   GetCellTexts(source, record)  { text per column }, icon path; without it a cell shows record[key]
--   GetSortState(source)      key, order of the first sort; the table sorts records by record[key]
--   GetFilters(source)        array made with the filter builders at the end of this file
--   GetActions(source, record)    { { label, action, keybind } }; those without a keybind share A
--   GetTooltip(source, record)    kind, ...: a key of DETAIL_LAYOUTS and what that layout takes
--   GetSummary(source)        { { label, value } }, up to four, above the table; without it the
--                             filters in use are shown
--
-- Rows with equal sort values keep the order GetRows returned them in, so a source orders its rows
-- sensibly and the sort only reorders by the column.
--
-- A source calls KelaPadUI.GamepadBrowser.Changed(source) when its data changes. The filter builders
-- keep their state on the source, as `source[field]`, and call it themselves.

local KelaPadUI = KelaPadUI

local CHOICE_DIALOG = "KELA_GAMEPAD_BROWSER_CHOICE"
local ROW_HEIGHT = 44
local ROW_FONT = "ZoFontGamepad27"
local ICON_SIZE = 32
local DATA_TYPE = 1

local MAX_SUMMARY_PAIRS = 4
local ANIMATE_INSTANTLY = true

local ResolveText = KelaPadUI.ResolveText

-- ---------------------------------------------------------------------------
-- Choice dialog (choice filters and row actions)
-- ---------------------------------------------------------------------------

local choiceDialogRegistered = false

local function RegisterChoiceDialog()
	if choiceDialogRegistered then
		return
	end
	choiceDialogRegistered = true
	KelaPadUI.RegisterGamepadDialog(CHOICE_DIALOG,
	{
		gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
		title = { text = function(dialog) return dialog.data and dialog.data.title or "" end },
		setup = function(dialog)
			local entries = dialog.info.parametricList
			ZO_ClearNumericallyIndexedTable(entries)
			for index, label in ipairs(dialog.data.labels) do
				entries[#entries + 1] =
				{
					template = "ZO_GamepadMenuEntryTemplate",
					templateData =
					{
						text = index == dialog.data.selectedIndex and ZO_SELECTED_TEXT:Colorize(label) or label,
						setup = ZO_SharedGamepadEntry_OnSetup,
						callback = function()
							local onPick = dialog.data.onPick
							ZO_Dialogs_ReleaseDialogOnButtonPress(CHOICE_DIALOG)
							onPick(index)
						end,
					},
				}
			end
			dialog:setupFunc()
			if dialog.data.selectedIndex then
				dialog.entryList:SetSelectedIndexWithoutAnimation(dialog.data.selectedIndex)
			end
		end,
		parametricList = {},
		blockDialogReleaseOnPress = true,
		buttons = KelaPadUI.ParametricSelectBackButtons(CHOICE_DIALOG),
	})
end

local function ShowChoices(title, labels, selectedIndex, onPick)
	if #labels > 0 then
		RegisterChoiceDialog()
		ZO_Dialogs_ShowGamepadDialog(CHOICE_DIALOG, { title = title, labels = labels, selectedIndex = selectedIndex, onPick = onPick })
	end
end

-- Shared with the other Kela gamepad screens (Fight Stats filters).
KelaPadUI.ShowChoiceDialog = ShowChoices

local function RunActions(actions)
	if #actions == 1 then
		actions[1].action()
	elseif #actions > 1 then
		local labels = {}
		for index, action in ipairs(actions) do
			labels[index] = action.label
		end
		ShowChoices(GetString(KELA_BROWSER_ACTIONS), labels, nil, function(index)
			actions[index].action()
		end)
	end
end

-- ---------------------------------------------------------------------------
-- Table: one core gamepad sort-filter list per source
-- ---------------------------------------------------------------------------

local BrowserTable = ZO_GamepadInteractiveSortFilterList:Subclass()

-- `control` comes from ZO_GamepadInteractiveSortFilterListControl with one
-- header per column already in ContainerHeaders (the core class reads them
-- when it initializes).
function BrowserTable:Initialize(control, browser, source, columns)
	self.browser = browser
	self.source = source
	self.columns = columns
	ZO_GamepadInteractiveSortFilterList.Initialize(self, control)
	self:RemoveFilters()
	self:SetEmptyText(GetString(KELA_BROWSER_NO_RESULTS))
	self.rowFont = source.rowFont or ROW_FONT
	-- The header above the table grows once its summary is filled in, which
	-- shrinks the list after its scroll range was set: without a recommit the
	-- last rows could not be scrolled into view.
	ZO_ScrollList_AddCommitOnHeightChange(self.list)
	ZO_ScrollList_AddDataType(self.list, DATA_TYPE, "ZO_GamepadInteractiveSortFilterListRow", ROW_HEIGHT, function(row, rowData)
		self:SetupRow(row, rowData)
	end)
	-- Rows are wrapped anew on every refresh: the same record is the same row.
	ZO_ScrollList_SetEqualityFunction(self.list, DATA_TYPE, function(rowA, rowB)
		return rowA.record == rowB.record
	end)

	local key, order = nil, nil
	if source.GetSortState then
		key, order = source:GetSortState()
	end
	if key ~= nil and self.sortHeaderGroup:HeaderForKey(key) then
		-- Show the source's current sort without sorting again.
		local SUPPRESS_CALLBACKS = true
		local FORCE_RESELECT = true
		self.sortHeaderGroup:SelectHeaderByKey(key, SUPPRESS_CALLBACKS, FORCE_RESELECT, order)
		self.currentSortKey = key
		self.currentSortOrder = order
	end
end

function BrowserTable:InitializeKeybinds()
	local browser = self.browser
	local descriptor =
	{
		alignment = KEYBIND_STRIP_ALIGN_LEFT,
		-- The row's action, or a menu of its actions.
		{
			name = function()
				local actions = self:GetSelectedActions()
				return #actions == 1 and actions[1].label or GetString(KELA_BROWSER_ACTIONS)
			end,
			keybind = "UI_SHORTCUT_PRIMARY",
			visible = function()
				return #self:GetSelectedActions() > 0
			end,
			callback = function()
				RunActions(self:GetSelectedActions())
			end,
		},
		-- An action that names a `keybind` gets that button of its own.
		self:CreateActionKeybind("UI_SHORTCUT_SECONDARY"),
		self:CreateActionKeybind("UI_SHORTCUT_TERTIARY"),
		self:CreateActionKeybind("UI_SHORTCUT_QUATERNARY"),
		-- Show or hide the row's tooltip, as the game's map does.
		{
			alignment = KEYBIND_STRIP_ALIGN_RIGHT,
			name = function()
				return GetString(browser.showDetails and SI_WORLD_MAP_ACTION_HIDE_INFORMATION or SI_WORLD_MAP_ACTION_SHOW_INFORMATION)
			end,
			keybind = "UI_SHORTCUT_RIGHT_STICK",
			callback = function()
				browser.showDetails = not browser.showDetails
				browser:ShowDetails(self:GetSelectedRecord())
				self:UpdateKeybinds()
			end,
		},
		-- Left goes back to the filters, like Back.
		{
			name = "Kela Gamepad Browser Filters",
			keybind = "UI_SHORTCUT_INPUT_LEFT",
			ethereal = true,
			callback = self:GetBackKeybindCallback(),
		},
	}
	-- With more than one source the tab bar has these buttons.
	if #browser.sources == 1 then
		descriptor[#descriptor + 1] = self:CreateSortKeybind("UI_SHORTCUT_LEFT_SHOULDER", -1)
		descriptor[#descriptor + 1] = self:CreateSortKeybind("UI_SHORTCUT_RIGHT_SHOULDER", 1)
	end
	ZO_Gamepad_AddBackNavigationKeybindDescriptorsWithSound(descriptor, GAME_NAVIGATION_TYPE_BUTTON, self:GetBackKeybindCallback())
	self:SetKeybindStripDescriptor(descriptor)
	ZO_GamepadInteractiveSortFilterList.InitializeKeybinds(self)
end

function BrowserTable:CreateActionKeybind(keybind)
	local function GetAction()
		for _, action in ipairs(self:GetSelectedActions(keybind)) do
			return action
		end
	end
	return
	{
		name = function()
			local action = GetAction()
			return action and action.label or ""
		end,
		keybind = keybind,
		visible = function()
			return GetAction() ~= nil
		end,
		callback = function()
			local action = GetAction()
			if action then
				action.action()
			end
		end,
	}
end

-- Sorts by the column `step` away from the current one.
function BrowserTable:CreateSortKeybind(keybind, step)
	return
	{
		name = GetString(SI_GAMEPAD_SORT_OPTION),
		keybind = keybind,
		ethereal = true,
		callback = function()
			for index, column in ipairs(self.columns) do
				if column.key == self.currentSortKey then
					local nextColumn = self.columns[index + step]
					if nextColumn then
						local SUPPRESS_CALLBACKS, FORCE_RESELECT = false, true
						self.sortHeaderGroup:SelectHeaderByKey(nextColumn.key, SUPPRESS_CALLBACKS, FORCE_RESELECT, ZO_SORT_ORDER_UP)
					end
					return
				end
			end
		end,
	}
end

function BrowserTable:GetBackKeybindCallback()
	return function()
		self.browser:FocusFilters()
	end
end

function BrowserTable:BuildMasterList()
	self.masterList = {}
	for index, record in ipairs(self.source:GetRows() or {}) do
		-- Rows are wrapped: the core list writes sortIndex into row data, and the
		-- record belongs to the source.
		self.masterList[index] = { record = record, order = index }
	end
end

function BrowserTable:FilterScrollList()
	local scrollData = ZO_ScrollList_GetDataList(self.list)
	ZO_ClearNumericallyIndexedTable(scrollData)
	for _, rowData in ipairs(self.masterList) do
		scrollData[#scrollData + 1] = ZO_ScrollList_CreateDataEntry(DATA_TYPE, rowData)
	end
end

-- Sources that sort themselves return their rows in order already.
function BrowserTable:SortScrollList()
	if self.currentSortKey == nil then
		return
	end
	local key, ascending = self.currentSortKey, self.currentSortOrder ~= ZO_SORT_ORDER_DOWN
	table.sort(ZO_ScrollList_GetDataList(self.list), function(a, b)
		local valueA, valueB = a.data.record[key], b.data.record[key]
		if type(valueA) ~= type(valueB) or type(valueA) == "table" or type(valueA) == "boolean" then
			valueA, valueB = tostring(valueA), tostring(valueB)
		end
		if valueA == valueB then
			-- table.sort is not stable: ties keep the order the source gave.
			return a.data.order < b.data.order
		end
		if ascending then
			return valueA < valueB
		end
		return valueA > valueB
	end)
end

function BrowserTable:CommitScrollList()
	ZO_GamepadInteractiveSortFilterList.CommitScrollList(self)
	self.browser:RefreshTableHeader(self)
end

function BrowserTable:GetRowCells(rowData)
	if not rowData.texts then
		local texts, icon = nil, nil
		if self.source.GetCellTexts then
			texts, icon = self.source:GetCellTexts(rowData.record)
		end
		if not texts then
			texts = {}
			for index, column in ipairs(self.columns) do
				local value = column.key ~= nil and type(rowData.record) == "table" and rowData.record[column.key]
				texts[index] = value and tostring(value) or ""
			end
		end
		rowData.texts = texts
		rowData.icon = icon
	end
	return rowData.texts, rowData.icon
end

function BrowserTable:SetupRow(row, rowData)
	row:SetHeight(ROW_HEIGHT)
	if not row.kelaCells then
		row.kelaCells = {}
		row.kelaIcon = WINDOW_MANAGER:CreateControl(row:GetName() .. "KelaIcon", row, CT_TEXTURE)
		row.kelaIcon:SetDimensions(ICON_SIZE, ICON_SIZE)
	end
	local texts, icon = self:GetRowCells(rowData)
	row.kelaIcon:SetHidden(not icon)
	for index, column in ipairs(self.columns) do
		local label = row.kelaCells[index]
		if not label then
			label = CreateControlFromVirtual(row:GetName() .. "KelaCell" .. index, row, "ZO_GamepadInteractiveSortFilterListRowLabel")
			label:SetFont(self.rowFont)
			row.kelaCells[index] = label
		end
		local indent = 0
		if index == (self.source.iconColumn or 1) and icon then
			indent = ICON_SIZE + 8
			row.kelaIcon:ClearAnchors()
			row.kelaIcon:SetAnchor(LEFT, row, LEFT, column.offset, 0)
			row.kelaIcon:SetTexture(icon)
		end
		label:ClearAnchors()
		label:SetAnchor(LEFT, row, LEFT, column.offset + indent, 0)
		label:SetDimensions(column.drawWidth - indent, ROW_HEIGHT)
		label:SetHorizontalAlignment(column.align or TEXT_ALIGN_LEFT)
		-- An explicit opaque colour: the core row colouring copies the label's
		-- on-screen alpha, which is 0 while the table fades in, so rows set up
		-- then stayed invisible. Colour markup in the text still wins.
		label:SetColor(ZO_WHITE:UnpackRGBA())
		label:SetText(texts[index] or "")
		label:SetHidden(false)
	end
end

function BrowserTable:OnSelectionChanged(oldData, newData)
	ZO_GamepadInteractiveSortFilterList.OnSelectionChanged(self, oldData, newData)
	self.lastRowData = newData or self.lastRowData
	self.browser:ShowDetails(newData and newData.record)
	self:UpdateKeybinds()
end

-- Starts on the row that was selected last, when it is still listed.
function BrowserTable:Activate(...)
	if ZO_ScrollList_FindDataIndexByDataEntry(self.list, self.lastRowData, DATA_TYPE) then
		ZO_ScrollList_SetAutoSelectToMatchingDataEntry(self.list, self.lastRowData, DATA_TYPE)
	end
	local SCROLL_INTO_VIEW = true
	ZO_ScrollList_AutoSelectData(self.list, ANIMATE_INSTANTLY, SCROLL_INTO_VIEW)
	ZO_GamepadInteractiveSortFilterList.Activate(self, ...)
end

function BrowserTable:GetSelectedRecord()
	local rowData = ZO_ScrollList_GetSelectedData(self.list)
	return rowData and rowData.record
end

-- The selected row's actions: those with no button of their own for A (the
-- default), or the ones bound to `keybind`.
function BrowserTable:GetSelectedActions(keybind)
	local record = self:GetSelectedRecord()
	if record == nil or not self.source.GetActions then
		return {}
	end
	local actions = {}
	for _, action in ipairs(self.source:GetActions(record) or {}) do
		if action.keybind == keybind then
			actions[#actions + 1] = action
		end
	end
	return actions
end

-- ---------------------------------------------------------------------------
-- Screen: filters and tab bar on the left
-- ---------------------------------------------------------------------------

KelaPadUI.GamepadBrowser = ZO_Gamepad_ParametricList_Screen:Subclass()

-- `name` prefixes every control and names the browser's own scene, ready to
-- push.
function KelaPadUI.GamepadBrowser:New(name)
	local root, control = KelaPadUI.CreateScreenControls(name)
	local browser = ZO_Object.New(self)
	browser:Initialize(control, name, root)
	return browser
end

function KelaPadUI.GamepadBrowser:Initialize(control, name, root)
	self.name = name
	self.root = root
	self.sources = {}
	self.filters = {}
	self.tables = {}
	self.showDetails = true
	self.headerData = { tabBarEntries = {} }
	ZO_Gamepad_ParametricList_Screen.Initialize(self, control, ZO_GAMEPAD_HEADER_TABBAR_CREATE, true)

	local scene = ZO_Scene:New(name, SCENE_MANAGER)
	KelaPadUI.AddScreenFragments(scene, ZO_FadeSceneFragment:New(control), GAMEPAD_NAV_QUADRANT_2_3_4_BACKGROUND_FRAGMENT)
	scene:RegisterCallback("StateChange", function(oldState, newState)
		self:OnSceneStateChanged(newState)
	end)
	self.scene = scene
end

-- `sources` is an array; `index` the one to show first.
function KelaPadUI.GamepadBrowser:SetSources(sources, index)
	self.sources = sources
	for _, source in ipairs(sources) do
		source.browser = self
	end
	self.sourceIndex = zo_clamp(index or self.sourceIndex or 1, 1, zo_max(#sources, 1))
end

function KelaPadUI.GamepadBrowser:OnSceneStateChanged(newState)
	self:OnStateChanged(self.scene, newState)
end

function KelaPadUI.GamepadBrowser:SetupList(list)
	list:AddDataTemplate("ZO_GamepadMenuEntryTemplate", ZO_SharedGamepadEntry_OnSetup, ZO_GamepadMenuEntryTemplateParametricListFunction)
	list:AddDataTemplateWithHeader("ZO_GamepadMenuEntryTemplate", ZO_SharedGamepadEntry_OnSetup, ZO_GamepadMenuEntryTemplateParametricListFunction, nil, "ZO_GamepadMenuEntryHeaderTemplate")
	-- The search box shows "Search" itself, so it has no header.
	list:AddDataTemplate("ZO_GamepadTextFieldItem", function(control, data, selected)
		self:SetupSearchField(control, data, selected)
	end, ZO_GamepadMenuEntryTemplateParametricListFunction)
end

function KelaPadUI.GamepadBrowser:InitializeKeybindStripDescriptors()
	self.keybindStripDescriptor =
	{
		alignment = KEYBIND_STRIP_ALIGN_LEFT,
		{
			name = GetString(SI_GAMEPAD_SELECT_OPTION),
			keybind = "UI_SHORTCUT_PRIMARY",
			visible = function()
				return self:GetMainList():GetTargetData() ~= nil
			end,
			callback = function()
				self:ActivateFilter(self:GetMainList():GetTargetData())
			end,
		},
		{
			name = GetString(KELA_SETSKEY_CLEARFILTER),
			keybind = "UI_SHORTCUT_TERTIARY",
			visible = function()
				return self:IsFiltered()
			end,
			callback = function()
				self:ClearFilters()
			end,
		},
		-- Right moves into the table.
		{
			alignment = KEYBIND_STRIP_ALIGN_CENTER,
			name = GetString(KELA_SETSKEY_VIEW),
			keybind = "UI_SHORTCUT_INPUT_RIGHT",
			visible = function()
				local browserTable = self:GetCurrentTable()
				return browserTable ~= nil and browserTable:HasEntries()
			end,
			callback = function()
				self:FocusTable()
			end,
		},
	}
	ZO_Gamepad_AddBackNavigationKeybindDescriptors(self.keybindStripDescriptor, GAME_NAVIGATION_TYPE_BUTTON, function()
		SCENE_MANAGER:HideCurrentScene()
	end)
end

-- ---- sources and tables ------------------------------------------------------

function KelaPadUI.GamepadBrowser:GetCurrentSource()
	return self.sources[self.sourceIndex]
end

function KelaPadUI.GamepadBrowser:GetCurrentTable()
	local source = self:GetCurrentSource()
	return source and self.tables[source]
end

-- The table's control in quadrants 2-4, with one core header per column,
-- widths proportional to the source's.
function KelaPadUI.GamepadBrowser:CreateTable(source)
	local columns = {}
	for index, column in ipairs(source:GetColumns() or {}) do
		columns[index] =
		{
			title = ResolveText(column.title),
			-- Columns without a key still need one for the header group.
			key = column.key or index,
			width = column.width or 1,
			align = column.align,
		}
	end
	local tableCount = 0
	for _ in pairs(self.tables) do
		tableCount = tableCount + 1
	end
	local name = self.name .. "Table" .. (tableCount + 1)
	local left = ZO_GAMEPAD_QUADRANT_2_LEFT_OFFSET
	local control = CreateControlFromVirtual(name, self.root, "ZO_GamepadInteractiveSortFilterListControl")
	control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, left, ZO_GAMEPAD_QUADRANT_TOP_OFFSET)
	control:SetAnchor(BOTTOMLEFT, GuiRoot, BOTTOMLEFT, left, ZO_GAMEPAD_QUADRANT_BOTTOM_OFFSET)
	control:SetWidth(ZO_GAMEPAD_QUADRANT_2_3_4_WIDTH)
	control:SetHidden(true)

	local container = control:GetNamedChild("Container")
	local headers = container:GetNamedChild("Headers")
	-- The headers row's real width (the container insets the quadrant on both
	-- sides), less the gaps between columns and the highlight padding at the
	-- right edge, so the last column ends inside the table.
	local rowWidth = headers:GetWidth()
	if rowWidth <= 0 then
		rowWidth = ZO_GAMEPAD_QUADRANT_2_3_4_WIDTH - 2 * ZO_GAMEPAD_CONTENT_INSET_X
	end
	local available = rowWidth - ZO_GAMEPAD_INTERACTIVE_FILTER_HIGHLIGHT_PADDING * (#columns + 1)
		- ZO_GAMEPAD_INTERACTIVE_FILTER_ARROW_PADDING
	local totalWidth = 0
	for _, column in ipairs(columns) do
		totalWidth = totalWidth + column.width
	end
	local offset = ZO_GAMEPAD_INTERACTIVE_FILTER_HIGHLIGHT_PADDING
	for index, column in ipairs(columns) do
		column.drawWidth = zo_floor(column.width / zo_max(totalWidth, 1) * available)
		column.offset = offset
		local header = CreateControlFromVirtual(headers:GetName() .. "Column" .. index, headers, "ZO_GamepadInteractiveFilterHeader")
		header:SetAnchor(TOPLEFT, headers, TOPLEFT, offset, 0)
		header:SetWidth(column.drawWidth)
		ZO_GamepadInteractiveSortFilterHeader_Initialize(header, column.title, column.key, column.align or TEXT_ALIGN_LEFT)
		offset = offset + column.drawWidth + ZO_GAMEPAD_INTERACTIVE_FILTER_HIGHLIGHT_PADDING
	end

	local browserTable = BrowserTable:New(control, self, source, columns)
	self.tables[source] = browserTable
	return browserTable
end

-- The title with the count, and the source's summary or the filters in use.
function KelaPadUI.GamepadBrowser:RefreshTableHeader(browserTable)
	local source = browserTable.source
	local count = zo_strformat(GetString(KELA_BROWSER_COUNT), #ZO_ScrollList_GetDataList(browserTable.list))
	local summary = source.GetSummary and source:GetSummary() or self:GetFilterSummary()
	local data = browserTable:GetContentHeaderData()
	for index = 1, MAX_SUMMARY_PAIRS do
		local pair = summary[index]
		data["data" .. index .. "HeaderText"] = pair and pair[1] or nil
		data["data" .. index .. "Text"] = pair and pair[2] or nil
	end
	browserTable:SetTitle(ResolveText(source.name, source) .. " (" .. count .. ")")
end

-- Called by a source when its data changed.
function KelaPadUI.GamepadBrowser:RefreshSource(source)
	local browserTable = self.tables[source]
	if browserTable and self:IsShowing() then
		browserTable:RefreshData()
		self:GetMainList():RefreshVisible()
		self:RefreshKeybinds()
		browserTable:UpdateKeybinds()
	end
end

function KelaPadUI.GamepadBrowser:RefreshTabs()
	local entries = {}
	for index, source in ipairs(self.sources) do
		entries[index] =
		{
			text = ResolveText(source.name, source),
			callback = function()
				self:SelectSource(index)
			end,
		}
	end
	self.headerData.tabBarEntries = entries
	ZO_GamepadGenericHeader_Refresh(self.header, self.headerData, true)
	if self.sources[self.sourceIndex] then
		ZO_GamepadGenericHeader_SetActiveTabIndex(self.header, self.sourceIndex, nil, true)
	end
end

function KelaPadUI.GamepadBrowser:SelectSource(index)
	local source = self.sources[index]
	if not source then
		return
	end
	local oldTable = self:GetCurrentTable()
	if oldTable then
		oldTable:Deactivate()
		SCENE_MANAGER:RemoveFragment(oldTable:GetListFragment())
	end
	self.sourceIndex = index
	if source.Activate then
		source:Activate()
	end
	self.filters = source.GetFilters and source:GetFilters() or {}
	local browserTable = self.tables[source] or self:CreateTable(source)
	SCENE_MANAGER:AddFragment(browserTable:GetListFragment())
	browserTable:RefreshData()
	self:RefreshFilters()
	self:FocusFilters()
end

-- ---- filters ---------------------------------------------------------------

-- Lists the current source's filters. The first one after the search box opens the "Filters" section;
-- one with a `header` opens a section of that name.
function KelaPadUI.GamepadBrowser:RefreshFilters()
	local list = self:GetMainList()
	list:Clear()
	local header = KELA_BROWSER_FILTERS
	for _, filter in ipairs(self.filters) do
		local data = ZO_GamepadEntryData:New(filter.isSearch and "" or ResolveText(filter.caption))
		data.filter = filter
		if filter.isSearch then
			data.narrationText = ZO_GetDefaultParametricListEditBoxNarrationText
			list:AddEntry("ZO_GamepadTextFieldItem", data)
		else
			data:AddSubLabel(filter.GetText)
			header = filter.header or header
			if header then
				data:SetHeader(ResolveText(header))
				list:AddEntryWithHeader("ZO_GamepadMenuEntryTemplate", data)
				header = nil
			else
				list:AddEntry("ZO_GamepadMenuEntryTemplate", data)
			end
		end
	end
	list:Commit()
end

function KelaPadUI.GamepadBrowser:IsFiltered()
	for _, filter in ipairs(self.filters) do
		if filter.IsSet() then
			return true
		end
	end
	return false
end

function KelaPadUI.GamepadBrowser:ClearFilters()
	for _, filter in ipairs(self.filters) do
		if filter.IsSet() then
			filter.Clear()
		end
	end
	self:RefreshSource(self:GetCurrentSource())
end

function KelaPadUI.GamepadBrowser:GetFilterSummary()
	local summary = {}
	for _, filter in ipairs(self.filters) do
		if filter.IsSet() then
			summary[#summary + 1] = { ResolveText(filter.caption), filter.GetText() }
		end
	end
	return summary
end

function KelaPadUI.GamepadBrowser:SetupSearchField(control, data, selected)
	control.highlight:SetHidden(not selected)
	local editBox = control.editBoxControl
	local filter = data.filter
	data.editBoxControl = editBox
	editBox:SetDefaultText(ResolveText(filter.caption))
	editBox.focusLostCallback = function(edit)
		if edit:GetText() ~= filter.GetText() then
			filter.SetText(edit:GetText())
		end
		self:RefreshKeybinds()
	end
	if editBox:GetText() ~= filter.GetText() then
		editBox:SetText(filter.GetText())
	end
end

function KelaPadUI.GamepadBrowser:ActivateFilter(data)
	if not data.filter.isSearch then
		data.filter.Activate()
	elseif data.editBoxControl:HasFocus() then
		data.editBoxControl:LoseFocus()
	else
		data.editBoxControl:TakeFocus()
	end
end

-- ---- details ---------------------------------------------------------------

-- What a source's GetTooltip can ask for in the right tooltip, by kind.
local DETAIL_LAYOUTS =
{
	item = function(itemLink)
		GAMEPAD_TOOLTIPS:LayoutItem(GAMEPAD_RIGHT_TOOLTIP, itemLink)
	end,
	collectible = function(collectibleId)
		local collectibleData = ZO_COLLECTIBLE_DATA_MANAGER:GetCollectibleDataById(collectibleId)
		if collectibleData then
			GAMEPAD_TOOLTIPS:LayoutCollectibleFromData(GAMEPAD_RIGHT_TOOLTIP, collectibleData)
		end
	end,
	antiquity = function(antiquityId)
		GAMEPAD_TOOLTIPS:LayoutAntiquityLead(GAMEPAD_RIGHT_TOOLTIP, antiquityId)
	end,
	text = function(text)
		if text and text ~= "" then
			GAMEPAD_TOOLTIPS:LayoutTextBlockTooltip(GAMEPAD_RIGHT_TOOLTIP, text)
		end
	end,
	set = function(data, comparedData)
		KelaPadUI.GamepadTooltips:LayoutSetTooltip(KelaPadUI.TooltipType.RIGHT, data, comparedData)
	end,
}

local function LayoutDetails(kind, ...)
	if kind then
		DETAIL_LAYOUTS[kind](...)
	end
end

-- Shows a record's tooltip; without a record it only clears the last one.
function KelaPadUI.GamepadBrowser:ShowDetails(record)
	GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
	KelaPadUI.GamepadTooltips:ClearTooltip(KelaPadUI.TooltipType.RIGHT)
	local source = self:GetCurrentSource()
	if record ~= nil and self.showDetails and source.GetTooltip then
		LayoutDetails(source:GetTooltip(record))
	end
end

-- ---- focus -----------------------------------------------------------------

function KelaPadUI.GamepadBrowser:FocusTable()
	local browserTable = self:GetCurrentTable()
	if not (browserTable and browserTable:HasEntries()) then
		return
	end
	self:DeactivateCurrentList()
	KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybindStripDescriptor)
	browserTable:Activate()
	self.tableFocused = true
end

function KelaPadUI.GamepadBrowser:FocusFilters()
	local browserTable = self:GetCurrentTable()
	if browserTable then
		browserTable:Deactivate()
	end
	self:ShowDetails(nil)
	if self.tableFocused then
		self.tableFocused = false
		KEYBIND_STRIP:AddKeybindButtonGroup(self.keybindStripDescriptor)
	end
	if self:IsShowing() then
		self:ActivateCurrentList()
	end
	self:RefreshKeybinds()
end

-- ---- lifecycle -------------------------------------------------------------

function KelaPadUI.GamepadBrowser:PerformUpdate()
	self.dirty = false
end

function KelaPadUI.GamepadBrowser:OnShowing()
	self.tableFocused = false
	self:RefreshTabs()
	if #self.sources > 1 then
		ZO_GamepadGenericHeader_Activate(self.header)
	end
end

-- Sources get the scene shown before their first table is built, so one that
-- needs to load its data can do it in Activate.
function KelaPadUI.GamepadBrowser:OnShow()
	self:SelectSource(self.sourceIndex or 1)
	if self.returnToTable then
		self.returnToTable = false
		self:FocusTable()
	end
end

function KelaPadUI.GamepadBrowser:OnHiding()
	ZO_GamepadGenericHeader_Deactivate(self.header)
	-- A screen opened from a row, such as the map, comes back to that row.
	self.returnToTable = self.tableFocused and SCENE_MANAGER:IsSceneOnStack(self.name)
	local browserTable = self:GetCurrentTable()
	if browserTable then
		browserTable:Deactivate()
	end
	self.tableFocused = false
	self:ShowDetails(nil)
end

-- ---------------------------------------------------------------------------
-- Filter builders
--
-- A filter is { caption, GetText(), IsSet(), Clear() } with Activate(), or with isSearch and
-- SetText(text) for the search box. Clear only resets the source's field; the browser refreshes once
-- for all of them.
-- ---------------------------------------------------------------------------

-- Tells the browser a source's data or filters changed.
function KelaPadUI.GamepadBrowser.Changed(source)
	if source.browser then
		source.browser:RefreshSource(source)
	end
end

-- A search box over source[field]. List it first.
function KelaPadUI.GamepadBrowser.SearchFilter(source, field)
	return
	{
		isSearch = true,
		caption = KELA_SETS_SEARCHFIELD_DEFAULTTEXT,
		GetText = function()
			return source[field] or ""
		end,
		SetText = function(text)
			source[field] = text
			KelaPadUI.GamepadBrowser.Changed(source)
		end,
		IsSet = function()
			return (source[field] or "") ~= ""
		end,
		Clear = function()
			source[field] = ""
		end,
	}
end

local function FindOption(options, value)
	for index, option in ipairs(options) do
		if option.value == value then
			return option, index
		end
	end
end

-- The label of a choice's current value, for the summary above the table.
function KelaPadUI.GamepadBrowser.GetOptionLabel(options, value)
	local option = FindOption(options, value)
	return option and option.label or ""
end

-- A choice over source[field]. `GetOptions()` returns { { label, value } }, the first one "all" with no
-- value. A choice that always needs a value (which character to show) has no "all": pass isRequired, and
-- it does not count as a filter that is set or can be cleared. source[field] holds the chosen value, never an index, so a list
-- that changes under the player keeps the choice, and a value that fell out of the list still shows.
function KelaPadUI.GamepadBrowser.ChoiceFilter(source, field, caption, GetOptions, isRequired)
	return
	{
		caption = caption,
		GetText = function()
			local value = source[field]
			local option = FindOption(GetOptions(), value)
			return option and option.label or tostring(value or "")
		end,
		IsSet = function()
			return source[field] ~= nil and not isRequired
		end,
		Clear = function()
			source[field] = nil
		end,
		Activate = function()
			local options, labels = GetOptions(), {}
			for index, option in ipairs(options) do
				labels[index] = option.label
			end
			local _, selectedIndex = FindOption(options, source[field])
			ShowChoices(ResolveText(caption), labels, selectedIndex, function(index)
				source[field] = options[index].value
				KelaPadUI.GamepadBrowser.Changed(source)
			end)
		end,
	}
end

-- An on/off toggle over source[field].
function KelaPadUI.GamepadBrowser.ToggleFilter(source, field, caption)
	return
	{
		caption = caption,
		GetText = function()
			return GetString(source[field] and SI_CHECK_BUTTON_ON or SI_CHECK_BUTTON_OFF)
		end,
		IsSet = function()
			return source[field] == true
		end,
		Clear = function()
			source[field] = false
		end,
		Activate = function()
			source[field] = not source[field]
			KelaPadUI.GamepadBrowser.Changed(source)
		end,
	}
end

-- Starts a new section of the filter list, named `header`, at this filter.
function KelaPadUI.GamepadBrowser.WithHeader(filter, header)
	filter.header = header
	return filter
end

-- Options of a quality filter: all, then normal to legendary in their colours.
function KelaPadUI.GamepadBrowser.GetQualityOptions()
	local options = { { label = GetString(KELA_ACHIEVEMENT_FILTER_ALL) } }
	for quality = ITEM_DISPLAY_QUALITY_NORMAL, ITEM_DISPLAY_QUALITY_LEGENDARY do
		options[#options + 1] =
		{
			label = GetItemQualityColor(quality):Colorize(GetString("SI_ITEMDISPLAYQUALITY", quality)),
			value = quality,
		}
	end
	return options
end
