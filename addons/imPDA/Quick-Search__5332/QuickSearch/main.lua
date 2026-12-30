local DEBUG = HashString(GetDisplayName()) == 1558608849
local df = DEBUG and df or function(...) end

local sub    = string.sub
local concat = table.concat

local ADDON_NAME = 'QuickSearch'
local ADDON_DISPLAY_NAME = 'Quick Search'
local EVENT_NAMESPACE = ADDON_NAME..'_EVENT_NAMESPACE'

local SOURCE_SETTINGS = 1
local SOURCE_ZONES = 2
local SOURCE_SKILLS = 3
local SOURCE_KEYBINDINGS = 4
local SOURCE_SETS = 5
local SOURCE_SLASH_COMMANDS = 6
local SOURCE_POIS = 7
local SOURCE_INVENTORY_ITEMS = 8
local SOURCE_FAVORITES = 9

local SOURCE_CATEGORY_LABELS = {
	[SOURCE_SETTINGS]        = 'Setting',
	[SOURCE_ZONES] 	         = 'Zone',
	[SOURCE_SKILLS]          = 'Skill',
	[SOURCE_KEYBINDINGS] 	 = 'Keybinding',
	[SOURCE_SETS] 			 = 'Set',
	[SOURCE_SLASH_COMMANDS]  = 'Command',
	[SOURCE_POIS] 			 = 'POI',
	[SOURCE_INVENTORY_ITEMS] = 'Inventory',
	[SOURCE_FAVORITES] 		 = 'Favorite',
}

local function GetSourceCategoryLabel(desc)
	return '['..SOURCE_CATEGORY_LABELS[desc.source]..']'
end

local function trim(s)
   return s:match('^%s*(.-)%s*$')
end

--[[
--- Colorize one or more contiguous ranges of a string.
--- @param sourceString string Original text.
--- @param parts table Array of {startIndex, endIndex} (1-based, inclusive).
--- @param colorHex string 6-digit hex color, e.g. 'FFA500'.
--- @return string
local function ColorizeParts(sourceString, parts, colorHex)
	local tmp = {}
	local cursor = 1

	for i = 1, #parts, 2 do
		local first, last = parts[i], parts[i+1]

		tmp[#tmp+1] = sub(sourceString, cursor, first - 1)
		tmp[#tmp+1] = '|c'..colorHex..sub(sourceString, first, last)..'|r'

		cursor = last + 1
	end

	tmp[#tmp+1] = sub(sourceString, cursor)

	return concat(tmp)
end
--]]

local function GetTexturePositions(str)
	local positions = {}
	local init = 1
	while true do
		local s, e = str:find('|t.-|t', init)
		if not s then break end
		for i = s, e do
			positions[i] = true
		end
		init = e + 1
	end
	return positions
end

--- @param sourceString string
--- @param indices table Flat ascending 1-based indices.
--- @param colorHex string 6-digit hex color.
--- @return string
local function ColorizeIndices(sourceString, indices, colorHex)
	if not indices or #indices == 0 then
		return sourceString
	end

	local texPositions = GetTexturePositions(sourceString)

	local n          = #indices
	local temp       = {}
	local count      = 0
	local cursor     = 1
	local i          = 1
	local colorStart = '|c'..colorHex
	local reset      = '|r'

	while i <= n do
		local first = indices[i]

		if texPositions[first] then
			i = i + 1
		else
			local last = first

			while i + 1 <= n
				  and indices[i+1] == last + 1
				  and not texPositions[indices[i+1]] do
				i    = i + 1
				last = indices[i]
			end

			count = count + 1; temp[count] = sub(sourceString, cursor, first-1)
			count = count + 1; temp[count] = colorStart
			count = count + 1; temp[count] = sub(sourceString, first, last)
			count = count + 1; temp[count] = reset

			cursor = last + 1
			i      = i + 1
		end
	end

	count = count + 1; temp[count] = sub(sourceString, cursor)

	return concat(temp)
end

local function contiguous_count(tbl)
	if type(tbl) ~= 'table' then return end

	local i = 1
	while tbl[i] do
		i = i + 1
	end

	return i
end

local WAIT_FOR_INTERVAL_MS = 50
local WAIT_FOR_TIMEOUT_MS = 3000

local EXISTS = function(value) return value ~= nil end

local function _pack(...)
	return { ... }, select('#', ...)
end

--- Polls `produce` until `check` accepts what it returns, then calls `callback` with the same values.
--- `produce` may return any number of values (for example an owner together with a found item) and
--- all of them are passed through to both `check` and `callback`.
---
--- This is deliberately the lazy solution. A non-lazy one would have to hook every owning scene's
--- state callbacks and understand exactly when each window finishes building its tree/list
--- (vanilla rebuilds them per frame through refresh groups after the fragment shows, and those
--- groups differ per window), then act precisely at that instant. Polling is short, bounded and
--- works uniformly for any source, at the cost of at most one interval of delay.
---
--- Vanilla windows build their trees and lists lazily (per frame, after the scene fragment shows),
--- so navigating to a specific entry has to wait for the data instead of assuming it exists right away.
--- @param check fun(...):boolean
--- @param produce fun():...
--- @param callback fun(...)
--- @param timeoutMs number|nil defaults to WAIT_FOR_TIMEOUT_MS
local function When(check, produce, callback, timeoutMs)
	local remaining = timeoutMs or WAIT_FOR_TIMEOUT_MS

	local function poll()
		local args, n = _pack(produce())

		if check(unpack(args, 1, n)) then
			callback(unpack(args, 1, n))
			return
		end

		remaining = remaining - WAIT_FOR_INTERVAL_MS
		if remaining <= 0 then
			df('When: timed out waiting for a condition')
			return
		end

		zo_callLater(poll, WAIT_FOR_INTERVAL_MS)
	end

	poll()
end

--- Scrolls a ZO_ScrollList so `entry` is centered, then calls `callback` with the entry's control.
--- The list can be laid out lazily and only creates controls for visible rows, so both the layout
--- and the resulting control are awaited. Highlighting must not depend on scrolling happening:
--- when the row is already visible nothing scrolls, and the control simply exists already.
local function ScrollListToEntry(list, entry, callback)
	When(function(height) return height ~= nil and height > 0 end, function()
		return ZO_ScrollList_GetHeight(list)
	end, function()
		local index = ZO_ScrollList_GetDataIndex(list, entry)
		if not index then
			df('ScrollListToEntry: the entry is no longer in the list')
			return
		end

		ZO_ScrollList_ScrollDataToCenter(list, index, function()
			When(EXISTS, function()
				return entry.control or ZO_ScrollList_GetDataControl(list, entry.data)
			end, callback)
		end)
	end)
end


local Highlight = {}
Highlight.__index = Highlight

function Highlight:__init(ctrl)
	self.control = ctrl
	self.maxAlpha = 0.2  -- self.control:GetAlpha()

	self.fadeAnim = ZO_AlphaAnimation:New(self.control)  --[[@diagnostic disable-line: redundant-parameter]]
	self.fadeAnim:SetMinMaxAlpha(0, self.maxAlpha)

	self.stayDuration = 1000
	self.fadeDuration = 1000

	self.hideCallback = function()
		-- TODO: remove `/ self.maxAlpha` if ZO_AlphaAnimation fixed
		self.fadeAnim:FadeOut(0, self.fadeDuration / self.maxAlpha)
	end
end

function Highlight:AddTo(control)
	if self.hideTaskId then
		zo_removeCallLater(self.hideTaskId)
		self.hideTaskId = nil
	end

	self.control:SetParent(control)
	self.control:SetAnchorFill()

	self.control:SetColor(0, 1, 0, 0)
	self.fadeAnim:FadeIn(0, self.fadeDuration)

	self.hideTaskId = zo_callLater(self.hideCallback, self.stayDuration)
end

-- ----------------------------------------------------------------------------

local function GetSettingsSubcategoryNodeData(subcategoryName)
	local SETTINGS_CATEGORY_NAME = GetString(SI_GAME_MENU_SETTINGS)
	for i, entry in ipairs(ZO_GameMenuManager_GetSubcategoriesEntries()) do
		if entry.categoryName == SETTINGS_CATEGORY_NAME and entry.name == subcategoryName then
			return entry
		end
	end
end

local SourceSettings = {}
SourceSettings.__index = SourceSettings

function SourceSettings:Gather()
	-- TODO: add top setting categories, like Audio, Video, ...
	-- can just walk node tree, it includes not leaf nodes too - NO, tree si not built until panel opened
	-- just add them from any source with `control = nil` and adjust `Use` method to not scroll if control is empty
	local strings = {}

	local function _addString(text, data, control)
		strings[text:lower()] = {
			data = data,
			control = control,
			string = text,
			source = SOURCE_SETTINGS,
		}
	end

	local function _extractText(control)
		-- skips guild names, for example
		if not control.data.text then return end

		local text = control.data.text
		if type(text) == 'function' then
			text = text(control)
		elseif type(text) == 'number' then
			text = GetString(text)
		end

		-- df('Text is: %s (%s)', tostring(control.data.text), tostring(text))

		-- strings[text:lower()] = {
		-- 	data = control.data,
		-- 	control = control,
		-- 	string = text,
		-- 	source = SOURCE_SETTINGS,
		-- }

		_addString(text, control.data, control)
	end

	-- all different settings (and headers)
	for panelIndex, controls in pairs(KEYBOARD_OPTIONS.controlTable) do
		for i = 1, #controls do
			local control = controls[i]
			local data = control.data

			_extractText(control)
		end
	end

	-- setting categories (video, audio, etc.)
	for i, entry in ipairs(ZO_GameMenuManager_GetSubcategoriesEntries()) do
		local text = entry.name

		-- strings[text:lower()] = {
		-- 	data = entry,
		-- 	string = text,
		-- 	source = SOURCE_SETTINGS,
		-- }

		_addString(text, entry)
	end

	return strings
end

local DUMMY_FN = function() end

local SCENE_GAME_MENU_SHOWN = function()
	return GAME_MENU_SCENE:GetState() == ZO_STATE.SHOWN
end

local function ScrollIntoCentralViewAndHighlight(ctrlWithScroll, targetRowCtrl)
	-- a no-op when the list does not scroll, so it is safe to call unconditionally
	ZO_Scroll_ScrollControlIntoCentralView(ctrlWithScroll, targetRowCtrl)
	Highlight:AddTo(targetRowCtrl)
end

-- ZO_SceneManager_ToggleGameMenuBinding
-- SCENE_MANAGER:OnToggleGameMenuBinding() (SCENE_MANAGER -> ZO_IngameSceneManager)
-- if IsGameCoreUI() ? self:OnToggleUIModeBinding() : SCENE_MANAGER:Toggle('gameMenuInGame')
function SourceSettings:Use(desc)
	if not desc then return end

	local data = desc.data
	local control = desc.control

	local SETTINGS = ZO_OptionsWindowSettings
	local SCROLL_CHILD = ZO_OptionsWindowSettingsScrollChild

	SCENE_MANAGER:Show(GAME_MENU_SCENE.name)

	-- TODO: meh too nesty
	When(SCENE_GAME_MENU_SHOWN, DUMMY_FN, function()
		local nodeData, shouldScroll
		if data.panel then
			-- if panel in data, it is usual setting
			nodeData = GetSettingsSubcategoryNodeData(KEYBOARD_OPTIONS.panelNames[data.panel])
			shouldScroll = true
		else
			-- if not, it is panel itself, no need to scroll
			nodeData = data
			shouldScroll = false
		end

		-- the game menu rebuilds its navigation tree every time it is shown, so wait for the node
		When(EXISTS, function()
			local menu = ZO_GameMenu_InGame and ZO_GameMenu_InGame.gameMenu
			local tree = menu and menu.navigationTree
			return tree and tree:GetTreeNodeByData(nodeData)
		end, function(node)
			ZO_GameMenu_InGame.gameMenu.navigationTree:SelectNode(node, false, false)

			if not shouldScroll then return end

			-- Wait until the setting control is actually visible and laid out inside the scroll content.
			-- Switching panels unhides the new controls synchronously, but their bounds (and the scroll
			-- container's extents) only update on a later layout pass. Requiring the control to be inside
			-- the scroll child ensures scrolling does not run against the previous panel's stale layout.
			When(function()
				if control:IsHidden() or control:GetHeight() <= 0 then return false end
				return control:GetTop() >= SCROLL_CHILD:GetTop() and control:GetBottom() <= SCROLL_CHILD:GetBottom()
			end, DUMMY_FN, function()
				ScrollIntoCentralViewAndHighlight(SETTINGS, control)
			end)
		end)
	end)
end

-- ----------------------------------------------------------------------------

-- TODO: WORLD_MAP_LOCATIONS_DATA, GetNumMaps probably better?
-- it does not contain all maps and locations, but all of them are 100% available

local SourceZones = {}
SourceZones.__index = SourceZones

function SourceZones:Gather()
	local strings = {}

	for zoneIndex = 1, GetNumZones() do
		local zoneName = GetZoneNameByIndex(zoneIndex)
		local zoneId = GetZoneId(zoneIndex)

		local mapId = GetMapIdByZoneId(zoneId)
		-- local mapIndex = GetMapIndexByZoneId(zoneId)

		if mapId ~= 0 then  -- TODO: #mapAvailability
			strings[zoneName:lower()] = {
				zoneId = zoneId,
				string = zoneName,
				source = SOURCE_ZONES,
			}
		end
	end

	return strings
end

function SourceZones:Use(desc)
	local mapId = GetMapIdByZoneId(desc.zoneId)

	if mapId == 0 then return end
	-- TODO: can't open some maps? Multiple maps available so that is why it fails?
	-- TODO: check what Wayfinder have #mapAvailability

	MAIN_MENU_KEYBOARD:ShowCategory(MENU_CATEGORY_MAP)
	WORLD_MAP_MANAGER:SetMapById(mapId)
end

-- ----------------------------------------------------------------------------

local SourceSkills = {}
SourceSkills.__index = SourceSkills

local MAX_PASSIVE_RANK = 2

function SourceSkills:Gather()
	local strings = {}

	local function _saveSkill(skillId, skillLineId, skillIndex)
		if skillId ~= 0 then
			local skillName = GetAbilityName(skillId, 'player')
			strings[skillName:lower()] = {
				skillLineId = skillLineId,  -- TODO: can get rid of?
				skillIndex = skillIndex,    -- TODO: can get rid of?
				string = skillName,
				source = SOURCE_SKILLS,
			}
		end
	end

	local function _gatherSkillLine(skillType, skillLineIndex)
		local skillLineId = GetSkillLineId(skillType, skillLineIndex)
		local skillLineName = GetSkillLineNameById(skillLineId)

		strings[skillLineName:lower()] = {
			skillLineId = skillLineId,
			string = skillLineName,
			source = SOURCE_SKILLS,  -- TODO: optimize `source`
		}

		for skillIndex = 1, GetNumSkillAbilities(skillType, skillLineIndex) do
			if IsSkillAbilityPassive(skillType, skillLineIndex, skillIndex) then
				local skillId = GetSpecificSkillAbilityInfo(skillType, skillLineIndex, skillIndex, 0, MAX_PASSIVE_RANK)
				_saveSkill(skillId, skillLineId, skillIndex)
			else
				for morphChoice = 0, 2 do
					local skillId = GetSpecificSkillAbilityInfo(skillType, skillLineIndex, skillIndex, morphChoice, MAX_RANKS_PER_ABILITY)
					_saveSkill(skillId, skillLineId, skillIndex)
				end
			end
		end
	end

	for skillType = 1, GetNumSkillTypes() do
		if skillType == SKILL_TYPE_RACIAL then
			-- -- 'The current active race is always processed first' (esoui\ingame\skills\skillsdatamanager.lua > ZO_SkillsDataManager.MapAbilityIdToProgression)
			_gatherSkillLine(skillType, 1)
		else
			for skillLineIndex = 1, GetNumSkillLines(skillType) do
				_gatherSkillLine(skillType, skillLineIndex)
			end
		end
	end

	return strings
end

function SourceSkills:Use(desc)
	if not desc.skillLineId then return end
	-- TODO: do I need this `if not`?

	local skillLineId = desc.skillLineId

	SCENE_MANAGER:Show(KEYBOARD_SKILLS_SCENE.name)  -- TODO: console?

	-- the skills window rebuilds its skill lines tree when the scene shows, so wait for it
	When(function(nodes) return nodes ~= nil and next(nodes) ~= nil end, function()
		return SKILLS_WINDOW and SKILLS_WINDOW.skillLineIdToNode
	end, function()
		if not self:OpenSkillLine(skillLineId) then return end

		if desc.skillIndex then
			self:HighlightSkill(desc.skillIndex)
		else
			self:HighlightSkillLineHeader()
		end
	end)
end

-- can be used to detect if skill line is on subclassing panel
local function _isSkillLineActive(skillLineId)
	local data = SKILLS_DATA_MANAGER:GetSkillLineDataById(skillLineId)
	return data.isActive
end

function SourceSkills:OpenSkillLine(skillLineId)
	local tree = SKILLS_WINDOW.skillLinesTree
	local node = SKILLS_WINDOW.skillLineIdToNode[skillLineId]

	if node then  -- TODO: see #subclassing
		-- df('There is a skill line node')

		-- if subclassing is opened - close it
		local selectedData = SKILLS_WINDOW.skillLinesTree:GetSelectedData()
		if selectedData.isSubclassingNode and SKILLS_WINDOW.skillLinesContainer:IsHidden() then
			-- df('Subclassing is opened, have to close first')
			SKILLS_WINDOW.subclassingPanel:RefreshClassSkillLinesView()

			-- SKILLS_WINDOW.subclassingPanel:MarkRefreshGroupDirty('ResetToClassSkillLines')
			-- self.skillListRefreshGroup:TryClean()
		end

		tree:SelectNode(node)
	else
		-- df('There is no skill line node :(')

		local data = SKILLS_DATA_MANAGER:GetSkillLineDataById(skillLineId)

		if data:IsClassSkillLine() then
			for _, child in ipairs(tree.rootNode.children or {}) do
				if child.data.skillType == SKILL_TYPE_CLASS then
					for _, subChild in ipairs(child.children or {}) do
						if subChild.data.isSubclassingNode then
							node = subChild
							break
						end
					end
					break
				end
			end

			if not node then
				ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.GENERAL_ALERT_ERROR, 'Can\'t open skill line')
				return
			end

			tree:SelectNode(node)  -- opens subclassing

			local subclassingPanel = SKILLS_WINDOW.subclassingPanel
			subclassingPanel:ShowSkillsListView(data)
		else
			-- TODO: detect if skill line not reachable early and show error instead of navigate attempt
			ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.GENERAL_ALERT_ERROR, 'Can\'t open skill line')
			return
		end
	end

	return true
end

function SourceSkills:HighlightSkill(skillIndex)
	-- TODO: better way to distinct subclassing and usual skills #subclassing
	local function GetSkillList()
		if SKILLS_WINDOW.subclassingPanel.control:IsHidden() then
			return SKILLS_WINDOW.skillList
		end
		return SKILLS_WINDOW.subclassingPanel.skillsList
	end

	-- the skill list is rebuilt per frame after a skill line is selected, so wait for the row
	When(function(list, row) return row ~= nil end, function()
		local list = GetSkillList()
		local data = list.data

		for i = 1, #data do
			local row = data[i]
			if row.typeId == 1 and row.data.skillData.skillIndex == skillIndex then  -- 1 - skill, 2 - header
				return list, row
			end
		end
	end, function(list, row)
		-- scrolls when needed and waits for the row control, which only exists for visible rows
		ScrollListToEntry(list, row, function(ctrl)
			Highlight:AddTo(ctrl)
		end)
	end)
end

function SourceSkills:HighlightSkillLineHeader()
	local infoControl

	local subclassingPanelControl = SKILLS_WINDOW.subclassingPanel.control
	if subclassingPanelControl:IsHidden() then
		infoControl = ZO_SkillsSkillInfo
	else
		infoControl = subclassingPanelControl:GetNamedChild('SkillsListContainerSkillInfo')
	end

	Highlight:AddTo(infoControl)
end

-- ----------------------------------------------------------------------------

local SourceKeybindings = {}
SourceKeybindings.__index = SourceKeybindings

function SourceKeybindings:Gather()
	local strings = {}

	local list = KEYBOARD_KEYBINDING_MANAGER.list
	list:BuildMasterList()  -- TODO: can avoid? don't want game to force to do some stuff, but it is the easiest way

	for i = 1, #list.masterList do
		local kb = list.masterList[i]
		if kb.typeId == 3 then  -- only actual bindings
			local string = kb.data.dataSource.localizedActionName
			local data = kb.data

			-- df('String %s, data: %s', string, tostring(data))

			strings[string:lower()] = {
				string = string,
				data = data,
				index = i,
				source = SOURCE_KEYBINDINGS,
			}
		end
	end

	return strings
end

function SourceKeybindings:Use(desc)
	if not desc then return end

	SCENE_MANAGER:Show(GAME_MENU_SCENE.name)

	-- the game menu rebuilds its navigation tree every time it is shown, so wait for its children
	When(function(children) return children ~= nil and #children > 0 end, function()
		local menu = ZO_GameMenu_InGame and ZO_GameMenu_InGame.gameMenu
		local tree = menu and menu.navigationTree
		return tree and tree.rootNode and tree.rootNode.children
	end, function()
		local tree = ZO_GameMenu_InGame.gameMenu.navigationTree

		for _, child in ipairs(tree.rootNode.children) do
			if child.data.name == GetString(SI_GAME_MENU_CONTROLS) then  -- TODO: better to find 'keybindings' node
				tree:SelectFirstChild(child, false, false)
				break
			end
		end

		-- the bindings list is rebuilt when the controls page is shown, so wait for the row
		When(EXISTS, function()
			local list = KEYBOARD_KEYBINDING_MANAGER.list and KEYBOARD_KEYBINDING_MANAGER.list.list
			local rows = list and ZO_ScrollList_GetDataList(list)
			return rows and rows[desc.index]
		end, function(entry)
			-- TODO: is `index` fragile? Check data is the same as requested
			ScrollListToEntry(KEYBOARD_KEYBINDING_MANAGER.list.list, entry, function(ctrl)
				Highlight:AddTo(ctrl)
			end)
		end)
	end)
end

-- ----------------------------------------------------------------------------

local SourceSets = {}
SourceSets.__index = SourceSets

function SourceSets:Gather()
	local strings = {}

	for _, setCollection in pairs(ITEM_SET_COLLECTIONS_DATA_MANAGER.itemSetCollections) do
		local name = GetItemSetName(setCollection.itemSetId)

		strings[name:lower()] = {
			data = setCollection,
			string = name,
			source = SOURCE_SETS,
		}
	end

	return strings
end

function SourceSets:Use(desc)
	if not desc then return end

	local data = desc.data
	local categoryData = data:GetCategoryData()
	local itemSetId = data.itemSetId

	if not SCENE_MANAGER:IsShowing(ITEM_SETS_BOOK_SCENE.name) then
		SCENE_MANAGER:Show(ITEM_SETS_BOOK_SCENE.name)
	end

	-- the book builds its category tree only after its fragment is showing, so wait for the node
	When(EXISTS, function()
		local book = ITEM_SET_COLLECTIONS_BOOK_KEYBOARD
		return book and book.categoryTree and book.categoryTree:GetTreeNodeByData(categoryData)
	end, function(node)
		local book = ITEM_SET_COLLECTIONS_BOOK_KEYBOARD
		book.categoryTree:SelectNode(node)

		-- selecting a category rebuilds the content list, so wait for the target row to appear
		local scrollList = book.gridListPanelList.list

		When(EXISTS, function()
			local rows = ZO_ScrollList_GetDataList(scrollList)
			for i = 1, #rows do
				local row = rows[i]
				if row.typeId == 2 and row.data.header.dataSource.itemSetId == itemSetId then
					return row
				end
			end
		end, function(row)
			ScrollListToEntry(scrollList, row, function(ctrl)
				Highlight:AddTo(ctrl)
			end)
		end)
	end)
end

-- ----------------------------------------------------------------------------

local SourceSlashCommands = {}
SourceSlashCommands.__index = SourceSlashCommands

function SourceSlashCommands:Gather()
	local strings = {}

	for command in pairs(SLASH_COMMANDS) do
		strings[command] = {
			string = command,
			source = SOURCE_SLASH_COMMANDS,
		}
	end

	return strings
end

function SourceSlashCommands:Use(desc)
	-- the problem is slash commands can have arguments
	-- as soon as any argument added search string will no longer treat it as valid command
	-- because it will not match any
	-- there should be separate 'command' mode, can leave this simple
	-- but handle commands with arguments by addon itself

	DoCommand(desc.string)
end

-- ----------------------------------------------------------------------------

local SourcePOIs = {}
SourcePOIs.__index = SourcePOIs

function SourcePOIs:Gather()
	local strings = {}

	-- TODO: adjust max poi id?
	for poiId = 1, 5000 do
		local zoneIndex, poiIndex = GetPOIIndices(poiId)
		local zoneName = GetZoneNameByIndex(zoneIndex)

		if zoneIndex ~= 0 then
			local poiName = GetPOIInfo(zoneIndex, poiIndex)

			local str = poiName..' ('..zoneName..')'

			strings[str:lower()] = {  -- TODO: suboptimal
				data = poiId,
				string = str,
				source = SOURCE_POIS,
			}
		end
	end

	return strings
end

local SCENE_WORLD_MAP_SHOWN = function()
	return WORLD_MAP_SCENE:GetState() == ZO_STATE.SHOWN
end

function SourcePOIs:Use(desc)
	local poiId = desc.data
	local zoneIndex, poiIndex = GetPOIIndices(poiId)
	local zoneId = GetZoneId(zoneIndex)

	local mapId = GetMapIdByZoneId(zoneId)

	if mapId == 0 then return end
	-- TODO: can't open some maps? Multiple maps available so that is why it fails?
	-- TODO: check what Wayfinder have #mapAvailability

	MAIN_MENU_KEYBOARD:ShowCategory(MENU_CATEGORY_MAP)
	WORLD_MAP_MANAGER:SetMapById(mapId)

	local function zoomToPointOfInterest()
		local nX, nZ = GetPOIMapInfo(zoneIndex, poiIndex)

		ZO_WorldMap_GetPanAndZoom():PanToNormalizedPosition(nX, nZ)
	end

	When(
		SCENE_WORLD_MAP_SHOWN,
		DUMMY_FN,
		zoomToPointOfInterest
	)

	--  TODO: highlight x, y
end

-- ----------------------------------------------------------------------------

local SourceInventoryItems = {}
SourceInventoryItems.__index = SourceInventoryItems

function SourceInventoryItems:Gather()
	local strings = {}

	local numSlots = GetBagSize(BAG_BACKPACK)
	for slotIndex = 0, numSlots - 1 do
		local itemLink = GetItemLink(BAG_BACKPACK, slotIndex, LINK_STYLE_DEFAULT)
		-- local name = GetItemName(BAG_BACKPACK, slotIndex)
		local name = GetItemLinkName(itemLink)
		-- local itemId = GetItemId(BAG_BACKPACK, slotIndex)

		strings[name:lower()] = {
			itemLink = itemLink,
			slotIndex = slotIndex,
			string = zo_strformat(SI_TOOLTIP_ITEM_NAME, name),
			source = SOURCE_INVENTORY_ITEMS,
		}
	end

	return strings
end

local function _findItemSlotIndex(bag, itemLink)
	-- TODO: is there a better way?
	local numSlots = GetBagSize(bag)
	for slotIndex = 0, numSlots - 1 do
		if itemLink == GetItemLink(bag, slotIndex, LINK_STYLE_DEFAULT) then return slotIndex end
	end
end

local INVENTORY_SCENE = SCENE_MANAGER:GetScene("inventory")
local function SCENE_INVENTORY_SHOWN()
	return INVENTORY_SCENE:GetState() == ZO_STATE.SHOWN
end

function SourceInventoryItems:Use(desc)
	local slotIndex
	if GetItemLink(BAG_BACKPACK, desc.slotIndex, LINK_STYLE_DEFAULT) == desc.itemLink then
		slotIndex = desc.slotIndex
	else
		slotIndex = _findItemSlotIndex(BAG_BACKPACK, desc.itemLink)
	end

	if not slotIndex then return end  -- TODO: item not found, can remove from list and show notification

	SCENE_MANAGER:Show('inventory')

	When(SCENE_INVENTORY_SHOWN, DUMMY_FN, function()
		local dataEntry = PLAYER_INVENTORY.inventories[INVENTORY_BACKPACK].slots[BAG_BACKPACK][slotIndex].dataEntry
		-- local dataIndex = ZO_ScrollList_GetDataIndex(ZO_PlayerInventoryList, dataEntry)

		ScrollListToEntry(ZO_PlayerInventoryList, dataEntry, function()
			Highlight:AddTo(dataEntry.control)
		end)
	end)
end

function SourceInventoryItems:RegisterEventListeners()
	-- TODO: detect inventory changes and add items to list
	-- TODO: need an API to update haystack
end

-- ----------------------------------------------------------------------------

local DEFAULTS = {
	maxHistoryLength = 25,
	maxCacheSizeKB = 1024 * 5,
	appearance = {
		mainColor 	 		= { 36/255,  41/255,  49/255, 1},  -- '242931',
		outlineColor 		= {255/255, 165/255,   0/255, 1},  -- 'FFA500',
		secondaryTextColor  = {187/255, 187/255, 187/255, 1},  -- 'BBBBBB',
		outlineWidth = 5,
	},
	history = {},
	favorites = {},
}

local MAX_ROWS = 16
local MIN_QUERY_TIME_TO_CACHE = 0.001 * 5  -- cache requests longer than N ms
local MIN_QUERY_LENGTH_TO_CACHE = 2  -- short queries are heavy

local FAVORITE_INACTIVE_ALPHA = 0.35
local FAVORITE_HOVER_SCALE = 1.25

local BG_EDGE_INSET = 24
local OUTLINE_TEXTURE_FILE = 'QuickSearch/border64.dds'
local OUTLINE_TEXTURE_WIDTH = 256
local OUTLINE_TEXTURE_HEIGHT = 32

local addon = {
	name = ADDON_NAME,
	displayName = ADDON_DISPLAY_NAME,
}

-- Favorites are gathered after every other source so that existing results are only flagged,
-- while entries that exist solely as favorites (e.g. script commands) become searchable.
local SourceFavorites = {}
SourceFavorites.__index = SourceFavorites

function SourceFavorites:Gather()
	local strings = {}

	for i = 1, #addon.favoriteList do
		local text = addon.favoriteList[i]
		if type(text) == 'string' and text ~= '' then
			local key = text:lower()
			local desc = addon.sourceRef[key]

			if desc then
				desc.favorite = true
			else
				desc = {
					string = text,
					source = SOURCE_FAVORITES,
					favorite = true,
				}
			end

			strings[key] = desc
		end
	end

	return strings
end

function SourceFavorites:Use(desc)
	local text = desc.string
	if text and text:sub(1, 1) == '/' then
		DoCommand(text)
	end
end

function addon:Initialize()
	self.sv = ZO_SavedVars:NewAccountWide('IMP_QuickSearch_SavedVariables', 1, nil, DEFAULTS, nil, 'AllTheSame')

	self.bg = QuickSearch_TLC:GetNamedChild('BG')
	self.outline = QuickSearch_TLC:GetNamedChild('BGOutline')

	self.searchBox = QuickSearch_TLC:GetNamedChild('SearchBoxContainerSearchBox')
	self.hint = QuickSearch_TLC:GetNamedChild('SearchBoxContainerHint2')
	self.historyHint = QuickSearch_TLC:GetNamedChild('SearchBoxContainerHint3')
	self.favoriteButton = QuickSearch_TLC:GetNamedChild('FavoriteButton')
	self.favoriteIcon = self.favoriteButton and self.favoriteButton:GetNamedChild('Icon')

	self.appearance = self.sv.appearance
	self:ApplyAppearance()

	self.strings = {}

	self.sources = {
		[SOURCE_SETS] = SourceSets,
		[SOURCE_POIS] = SourcePOIs,
		[SOURCE_ZONES] = SourceZones,
		[SOURCE_SKILLS] = SourceSkills,
		[SOURCE_SETTINGS] = SourceSettings,
		[SOURCE_KEYBINDINGS] = SourceKeybindings,
		[SOURCE_SLASH_COMMANDS] = SourceSlashCommands,
		[SOURCE_INVENTORY_ITEMS] = SourceInventoryItems,
		[SOURCE_FAVORITES] = SourceFavorites,
	}

	-- TODO: craft sets
	-- TODO: set descriptions

	self:CreateResultTableControl()

	-- self.favorites = ZO_SavedVars:NewAccountWide('IMP_QuickSearch_SavedVariables', 1, 'favorites', {})
	self.favoriteList = self.sv.favorites
	self:RebuildFavoriteIndex()

	self:GatherSources()  -- TODO: add list of sources with descriptions to settings

	local haystack = {}
	local sourceRef = {}
	for sourceId, strings in pairs(self.strings) do
		for s, desc in pairs(strings) do
			haystack[#haystack+1] = s
			sourceRef[s] = desc  -- TODO: FIX: can't handle duplicates from different sources #duplicates
		end
	end

	self.haystack = haystack
	self.sourceRef = sourceRef  -- TODO: reimplement #duplicates

	self.strings[SOURCE_FAVORITES] = SourceFavorites:Gather()
	for s, desc in pairs(self.strings[SOURCE_FAVORITES]) do
		if not sourceRef[s] then
			sourceRef[s] = desc
			haystack[#haystack+1] = s
		end
	end

	self:ClearCache()

	self.history = self.sv.history
	self:TrimHistory()

	self.Settings:Initialize(self)
end

function addon:ApplyAppearance()
	local a = self.appearance

	self.bg:SetEdgeColor(unpack(a.mainColor))
	self.bg:SetCenterColor(unpack(a.mainColor))

	self.outline:SetEdgeColor(unpack(a.outlineColor))
	self.outline:SetCenterColor(unpack(a.outlineColor))

	self.hint:SetColor(unpack(a.secondaryTextColor))
	self.historyHint:SetColor(unpack(a.secondaryTextColor))

	local width = a.outlineWidth
	local inset = BG_EDGE_INSET + width
	self.outline:SetEdgeTexture(OUTLINE_TEXTURE_FILE, OUTLINE_TEXTURE_WIDTH, OUTLINE_TEXTURE_HEIGHT, inset, 0)
	self.outline:SetInsets(inset, inset, -inset, -inset)

	self.outline:SetAnchorOffsets(-width, -width, 1)
	self.outline:SetAnchorOffsets( width,  width, 2)
end

function addon:GetMaxHistoryLength()
	return self.sv.maxHistoryLength
end

function addon:TrimHistory()
	local history = self.history
	local maxLength = self:GetMaxHistoryLength()

	while #history > maxLength do
		table.remove(history, 1)
	end

	if self.historyPointer and self.historyPointer > #history then
		self.historyPointer = #history
	end
end

function addon:GetMaxCacheSizeBytes()
	return self.sv.maxCacheSizeKB * 1024
end

function addon:ClearCache()  -- TODO: ZO_ClearTable
	self.cache = {}
	self.cacheSizes = {}
	self.cacheOrder = {}
	self.cacheTotalBytes = 0
end

function addon:TrimCache()
	local maxBytes = self:GetMaxCacheSizeBytes()

	while self.cacheTotalBytes > maxBytes and #self.cacheOrder > 0 do
		local oldestQuery = table.remove(self.cacheOrder, 1)
		local oldestCacheSize = self.cacheSizes[oldestQuery]

		self.cache[oldestQuery] = nil
		self.cacheSizes[oldestQuery] = nil
		self.cacheTotalBytes = self.cacheTotalBytes - oldestCacheSize
	end
end

function addon:AddToCache(query, cacheEntry)
	local size = IMP_ApproxCacheEntryMemory(query, cacheEntry)
	if size > self:GetMaxCacheSizeBytes() then return end

	self.cache[query] = cacheEntry
	self.cacheSizes[query] = size
	self.cacheTotalBytes = self.cacheTotalBytes + size
	self.cacheOrder[#self.cacheOrder + 1] = query

	self:TrimCache()
end

function addon:ResetAppearance()
	ZO_ClearTable(self.appearance)
	self:ApplyAppearance()
end

function addon:RebuildFavoriteIndex()
	local index = {}

	for i = 1, #self.favoriteList do
		local text = self.favoriteList[i]
		if type(text) == 'string' then
			index[text:lower()] = i
		end
	end

	self.favoriteIndex = index
end

function addon:IsFavorite(key)
	return key ~= nil and self.favoriteIndex[key] ~= nil
end

function addon:AddFavorite(key, text)
	if self.favoriteIndex[key] then return end

	local desc = self.sourceRef[key]
	local stored

	if desc then
		-- canonical search key, display text comes from the descriptor
		stored = key
		desc.favorite = true
		self.strings[SOURCE_FAVORITES][key] = desc
	else
		-- standalone entry (e.g. a script command), keep it exactly as typed
		stored = text or key
		desc = {
			string = stored,
			source = SOURCE_FAVORITES,
			favorite = true,
		}

		self.sourceRef[key] = desc
		self.strings[SOURCE_FAVORITES][key] = desc
		self.haystack[#self.haystack + 1] = key
	end

	self.favoriteList[#self.favoriteList + 1] = stored
	self.favoriteIndex[key] = #self.favoriteList
end

function addon:RemoveFavorite(key)
	local index = self.favoriteIndex[key]
	if not index then return end

	table.remove(self.favoriteList, index)
	self:RebuildFavoriteIndex()

	local desc = self.sourceRef[key]
	if desc then
		desc.favorite = nil
		self.strings[SOURCE_FAVORITES][key] = nil

		if desc.source == SOURCE_FAVORITES then
			self.sourceRef[key] = nil

			for i = #self.haystack, 1, -1 do
				if self.haystack[i] == key then
					table.remove(self.haystack, i)
					break
				end
			end
		end
	end
end

function addon:CreateResultTableControl()
	local Column = LibScrollList.Column
	local Table = LibScrollList.Table

	local MAX_RESULT_CELL_WIDTH = 530
	local MAX_CATEGORY_CELL_WIDTH = 160

	local defaultStyle = {
		SetFont = {'ZoFontGameLargeBold'},
		SetVerticalAlignment = {TEXT_ALIGN_CENTER},
		SetHorizontalAlignment = {TEXT_ALIGN_LEFT},
		SetWrapMode = {TEXT_WRAP_MODE_ELLIPSIS},
		SetMaxLineCount = {1},
	}

	local categoryStyle = {
		SetFont = {'ZoFontGameMedium'},
		SetVerticalAlignment = {TEXT_ALIGN_CENTER},
		SetHorizontalAlignment = {TEXT_ALIGN_LEFT},
		SetWrapMode = {TEXT_WRAP_MODE_ELLIPSIS},
		SetMaxLineCount = {1},
		SetColor = {187/255, 187/255, 187/255, 1},
	}

	local SearchResultRow = LibScrollList.Label(defaultStyle)
	local SearchResultCategory = LibScrollList.Label(categoryStyle)

	local SORTABLE = true
	local columns = {
		Column('Row', 	   0, 0, SearchResultRow,      nil, nil, not SORTABLE),
		Column('Category', 0, 8, SearchResultCategory, nil, nil, not SORTABLE),
	}

	local WITHOUT_HEADERS = false
	local myList = Table(WITHOUT_HEADERS)

	local function postCreateCallback(rowControl)
		-- LibScrollList creates cells at fixed widths; switch both to auto-size up to their max widths
		-- so the category follows the result text instead of always starting at a fixed column.
		local resultCell = rowControl:GetNamedChild('Row')
		resultCell:SetDimensionConstraints(0, 0, MAX_RESULT_CELL_WIDTH, 0)

		local categoryCell = rowControl:GetNamedChild('Category')
		categoryCell:SetDimensionConstraints(0, 0, MAX_CATEGORY_CELL_WIDTH, 0)
	end

	local postSetupCallback = function() end

	myList:AddDataType(1, columns, 32, postCreateCallback, postSetupCallback)
	myList.defaultSortingCriteria = nil  -- TODO: add featute to turn sorting off for LibScrollList

	local TLC = QuickSearch_TLC
	local container = TLC:GetNamedChild('SearchResultsContainer')

	local REPLACE = true
	local listControl = myList:Create('List', container, REPLACE)

	ZO_ScrollList_EnableSelection(myList.scroll, 'ZO_ThinListHighlight')

	self.resultsList = myList
	self.resultsListControl = listControl

	self.numVisibleResults = 0
	self.resultsVisible = false
end

function addon:LayoutSearchResults(rows)
	-- local nothingToLayout = #rows == 0

	-- if nothingToLayout then
	-- 	self:HideSearchResultsTable()
	-- 	return
	-- end
	-- TODO: nothing found, hide only if nothing in search bar

	self:ExitNavigation()

	local N = math.min(#rows, MAX_ROWS)

	local data = {}  -- TODO: reuse existing table instead, clear it
	local qResults = self.qResults  -- TODO: need to organize it somehow better :/
	local visibleCount = 0

	if #qResults > 0 then
		local threshhold = qResults[1][3] * 0.5
		for i = 1, N do
			if qResults[i][3] ~= math.huge then
				threshhold = qResults[i][3] * 0.5
				break
			end
		end

		local results = self.results

		for i = 1, N do
			local category = GetSourceCategoryLabel(results[i])

			if qResults[i][3] >= threshhold then  -- TODO: filter upstream?
				visibleCount = visibleCount + 1
				if qResults[i][2] then
					data[i] = {ColorizeIndices(rows[i], qResults[i][2], 'FFA500'), category}
				else
					data[i] = {rows[i], category}
				end
			elseif DEBUG then
				data[i] = {'- '..ColorizeIndices(rows[i], qResults[i][2], 'FFA500'), category}
			end
		end
	end

	self.numVisibleResults = visibleCount
	self.resultsList:ResizeToFitNRows(1, #data)
	self.resultsList:Update(1, data)
	self:ShowSearchResultsTable()
	self:UpdateFavoriteControls()
end

function addon:HideSearchResultsTable()
	self.resultsVisible = false
	self:ExitNavigation()
	-- self.resultsListControl:SetHidden(nothingToLayout)
	self.resultsListControl:SetHeight(0)
	self.resultsListControl:SetAnchorOffsets(0, 0, 1)
end

function addon:ShowSearchResultsTable()
	local dataList = ZO_ScrollList_GetDataList(self.resultsListControl:GetNamedChild('ScrollList'))
	if #dataList == 0 then
		self:HideSearchResultsTable()
	else
		self.resultsVisible = true
		self.resultsList:ResizeToFitNRows(1, #dataList)
		self.resultsListControl:SetAnchorOffsets(0, 8, 1)
	end
end

function addon:GatherSources()
	for sourceId, source in pairs(self.sources) do  -- TODO: potentially async
		if sourceId ~= SOURCE_FAVORITES then
			self.strings[sourceId] = source:Gather()
		end
		-- TODO: do I need to split them into source categories? There is category in descriptor
	end
end

-- function addon:Query(q)
-- 	-- TODO: replace special characters? in `coup de grAce` for example
-- 	local results = {}

-- 	local start = GetGameTimeSeconds()

-- 	for sourceId, strings in pairs(self.strings) do
-- 		for str, desc in pairs(strings) do
-- 			if string.find(str, q, 1, true) then
-- 				results[#results+1] = desc
-- 			end
-- 		end
-- 	end

-- 	local filtered = GetGameTimeSeconds()

-- 	table.sort(results, function(left, right) return left.string < right.string end)

-- 	local queryTime = GetGameTimeSeconds() - start
-- 	local filterTime = filtered - start
-- 	QuickSearch_TLCHint2:SetText(('%.2fms (%d%%)'):format(queryTime * 1000, filterTime / queryTime * 100))

-- 	-- TODO: reimplement?
-- 	self.results = results

-- 	return results
-- end

local function starts_with(str, start)
	return str:sub(1, #start) == start
end

local function longest_prefix(dict, s)
	local best

	for i = 1, #s do
		local prefix = s:sub(1, i)
		if dict[prefix] then best = prefix end
	end

	return best
end

local function formatBytes(bytes)
    if bytes < 0 then bytes = 0 end

    if bytes < 1024 then
        return string.format('%dB', bytes)
    elseif bytes < 1024 * 1024 then
        return string.format('%dKB', bytes / 1024)
    else
        return string.format('%.1fMB', bytes / (1024 * 1024))
    end
end

local FZY = GLOBAL_FZY; GLOBAL_FZY = nil
local CASE_SENSITIVE = true
local SORT_BY_SCORE_DESC = function(left, right) return left[3] > right[3] end
function addon:Query(q, limit)
	-- TODO: replace special characters? in `coup de grAce` for example
	local start = GetGameTimeSeconds()

	local filterResults, straws, out = nil, nil, {}
	local cachedQuery = self.cache[q]
	if cachedQuery then
		df('cache hit: %s', q)
		straws = cachedQuery[1]

		local n = limit and math.min(#straws, limit) or #straws

		for i = 1, n do
			local straw = straws[i]
			out[i] = self.sourceRef[straw]
		end

		filterResults = cachedQuery[2]
	else
		local cachedPrefix = longest_prefix(self.cache, q)
		local followUp = self.previousQuery and starts_with(q, self.previousQuery)

		local haystack
		if followUp and cachedPrefix then
			if #self.previousQuery >= #cachedPrefix then
				df('follow-up: %s +%s', self.previousQuery, q:sub(#self.previousQuery+1))
				haystack = self.straws
			else
				df('cached prefix: %s', cachedPrefix)
				haystack = self.cache[cachedPrefix][1]
			end
		elseif followUp then
			df('follow-up: %s +%s', self.previousQuery, q:sub(#self.previousQuery+1))
			haystack = self.straws
		elseif cachedPrefix then
			df('cached prefix: %s', cachedPrefix)
			haystack = self.cache[cachedPrefix][1]
		else
			df('cache miss: %s', q)
			haystack = self.haystack
		end

		-- filterResults = FZY.filter(q:lower(), haystack, CASE_SENSITIVE)
		filterResults = FZY.filter_lower_pos(q:lower(), haystack)  -- TODO: different engines, setting to change + quick way to change
		-- filterResults = FZY.filter_lower(q:lower(), haystack)

		local filtered = GetGameTimeSeconds()

		table.sort(filterResults, SORT_BY_SCORE_DESC)  -- TODO: get top results (sort ~60ms at 5500)
		df('Sorting took %.2fms', (GetGameTimeSeconds() - filtered) * 1000)

		straws = {}
		for i = 1, #filterResults do
			local straw = haystack[filterResults[i][1]]
			straws[#straws+1] = straw
			out[i] = self.sourceRef[straw]
		end
	end

	local totalQueryTime = GetGameTimeSeconds() - start

	if not cachedQuery
		and totalQueryTime > MIN_QUERY_TIME_TO_CACHE
		and #q >= MIN_QUERY_LENGTH_TO_CACHE
		and self:GetMaxCacheSizeBytes() > 0
	then
		self:AddToCache(q, {straws, filterResults})
	end

	-- local filterTime = filtered - start
	-- self.hint:SetText(('%.2fms (%d%%)'):format(queryTime * 1000, filterTime / queryTime * 100))
	-- self.hint:SetText(('%.2fms'):format(totalQueryTime * 1000))

	self.hint:SetText(('%.2fms (%s)'):format(totalQueryTime * 1000, formatBytes(self.cacheTotalBytes)))
	self.hint:SetHidden(false)

	self.previousQuery = q
	self.qResults = filterResults
	self.straws = straws
	self.results = out  -- TODO: reimplement?

	return out
end

function addon:Use(rowIndex)
	-- TODO: if rowIndex == nil then return end #rowIndex
	if self.searchBox:GetText() == '' then return end

	local desc
	if self.inHistory then
		desc = self.sourceRef[self.history[self.historyPointer]]
		self:AddToHistory(self.history[self.historyPointer])
	else
		rowIndex = rowIndex or 1  -- TODO: #rowIndex
		desc = self.results[rowIndex]
		self:AddToHistory(self.straws[rowIndex])  -- TODO: seems fragile
	end

	if desc then
		-- the opened UI owns mouse/UI mode from now on, do not leave it when the search box hides
		self.keepUIMode = true
		self.sources[desc.source]:Use(desc)
	else
		local text = self.searchBox:GetText()
		-- local text = trim(self.searchBox:GetText())
		if text and text ~= '' and text:sub(1, 1) == '/' then  -- treat as slash command
			DoCommand(text)
		end
	end
end

function addon:EnterUIMode()
	-- cancel a pending exit from a previous close
	self.uiModeExitToken = nil

	if self.enteredUIMode or not IsGameCameraActive() then return end
	if SCENE_MANAGER:IsInUIMode() then return end

	-- Reuse the vanilla "." key behavior: it shows the HUD UI scene, whose MouseUIMode
	-- fragment frees the mouse cursor and keeps UI mode locked in until toggled back.
	self.enteredUIMode = true
	SCENE_MANAGER:OnToggleHUDUIBinding()
end

function addon:LeaveUIMode()
	if not self.enteredUIMode then return end

	self.enteredUIMode = false

	local token = {}
	self.uiModeExitToken = token

	-- the HUD UI scene may still be transitioning in, so give it a few frames before toggling back
	local function tryExit(retriesLeft)
		if self.uiModeExitToken ~= token then return end
		if not IsGameCameraActive() or SCENE_MANAGER:IsLockedInUIMode() then return end

		if SCENE_MANAGER:IsInUIMode() then
			-- toggling back hides the HUD UI scene and with it the mouse cursor
			SCENE_MANAGER:OnToggleHUDUIBinding()
		elseif retriesLeft > 0 and (SCENE_MANAGER:IsShowing('hudui') or SCENE_MANAGER:IsShowingNext('hudui')) then
			zo_callLater(function() tryExit(retriesLeft - 1) end, 100)
		end
	end

	tryExit(15)
end

function addon:SetInput(text, suppressCallbacks)
	self:ExitNavigation()

	self.searchBox:SetText(text, suppressCallbacks)

	local noInput = text == ''

	if noInput or self.inHistory then
		self.hint:SetHidden(true)
		self:HideSearchResultsTable()
	else
		self.hint:SetHidden(true)
		self:ShowSearchResultsTable()
	end
end

function addon:EnterHistory()
	-- TODO: basically, there should be no way to enter history without exiting navigation
	-- TODO: check again
	self:ExitNavigation()

	self.inHistory = true
	local input = self.searchBox:GetText()
	self.savedInput = input
	self:HideSearchResultsTable()
	self.hint:SetHidden(true)
	self.historyPointer = self:GetHistoryLength()
end

function addon:ExitHistory(returnToSavedInput)
	self.inHistory = false
	self.historyHint:SetHidden(true)

	if returnToSavedInput and self.savedInput then
		self:SetInput(self.savedInput)
		self.savedInput = nil
	end
end

function addon:GetHistoryLength()
	return #self.history
end

function addon:AddToHistory(str)
	local history = self.history

	for i = 1, #history do
		if history[i] == str then
			table.remove(history, i)
			break
		end
	end

	history[#history+1] = str
	self:TrimHistory()
end

local SUPPRESS_CALLBACK = true
function addon:NavigateHistory(direction)
	self.historyPointer = self.historyPointer + direction
	local str = self.history[self.historyPointer]
	local desc = self.sourceRef[str]
	local text = desc and desc.string or str

	self:SetInput(text, SUPPRESS_CALLBACK)
	self.historyHint:SetText(('History: %d/%d'):format(self:GetHistoryLength() - self.historyPointer + 1, self:GetHistoryLength()))
	self.historyHint:SetHidden(false)
	self:UpdateFavoriteControls()
end

function addon:GetVisibleResultCount()
	return self.numVisibleResults
end

function addon:SetSelectedRow(index)
	local scrollList = self.resultsList.scroll

	local count = self:GetVisibleResultCount()
	if index and (index < 1 or index > count) then
		index = nil
	end

	self.selectedRowIndex = index

	if not index then
		ZO_ScrollList_SelectData(scrollList, nil)
		return
	end

	local dataList = ZO_ScrollList_GetDataList(scrollList)
	local entry = dataList[index]

	if not entry then
		self.selectedRowIndex = nil
		ZO_ScrollList_SelectData(scrollList, nil)
		return
	end

	ZO_ScrollList_SelectData(scrollList, entry.data)
end

function addon:ExitNavigation()
	if not self.selectedRowIndex then return end
	self:SetSelectedRow()
end

function addon:OnUpArrow()
	df(
		'Up arrow, inHistory: %s, visibleResults: %d, selectedRow: %s, history length: %d',
		tostring(self.inHistory),
		self:GetVisibleResultCount(),
		tostring(self.selectedRowIndex),
		self:GetHistoryLength()
	)

	if self.inHistory then
		if self.historyPointer > 1 then
			self:NavigateHistory(-1)
		end
		return
	end

	if self.resultsVisible then
		local selected = self.selectedRowIndex
		if selected then
			if selected > 1 then
				self:SetSelectedRow(selected - 1)
			else
				self:ExitNavigation()
			end
		end
		return
	end

	if self:GetHistoryLength() > 0 then
		self:EnterHistory()
		self:NavigateHistory(0)
	end
end

function addon:OnDownArrow()
	df('Down arrow, inHistory: %s, selectedRow: %s', tostring(self.inHistory), tostring(self.selectedRowIndex))

	if self.inHistory then
		if self.historyPointer < self:GetHistoryLength() then
			self:NavigateHistory(1)
		else
			self:ExitHistory(true)
		end
		return
	end

	local count = self:GetVisibleResultCount()
	if self.resultsVisible and count > 0 then
		local selected = self.selectedRowIndex
		if not selected then
			self:SetSelectedRow(1)
		elseif selected < count then
			self:SetSelectedRow(selected + 1)
		end
	end
end

-- ----------------------------------------------------------------------------

IMP_QUICKSEARCH = addon

local function OnAddonLoad(_, addonName)
	if addonName ~= ADDON_NAME then return end
	EVENT_MANAGER:UnregisterForEvent(EVENT_NAMESPACE, EVENT_ADD_ON_LOADED)

	addon:Initialize()

	if DEBUG then
		GLOBAL_IMP_QUICKSEARCH = addon
		-- if Zgoo then Zgoo:Main(nil, nil, addon) end
	end

	IMP_QUICKSEARCH = nil
end

local function OnAddonsLoad()
	OnAddonLoad(nil, ADDON_NAME)
end

-- EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_ADD_ON_LOADED, OnAddonLoad)
EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_ADD_ONS_LOADED, OnAddonsLoad)

-- ----------------------------------------------------------------------------

local DEBOUNCE_TIME = 200  -- TODO: settings?

local function debouncer(duration)
	local taskId

	return function(fn, ...)
		if taskId then
			zo_removeCallLater(taskId)
			taskId = nil
		end

		local args = {...}

		-- not setting taskId to nil should not be a problem?
		-- since zo_removeCallLater for unexistent id will not produce any error
		taskId = zo_callLater(function() fn(unpack(args)) end, duration)
	end
end

local searchDebouncer = debouncer(DEBOUNCE_TIME)
local previousQuery = ''

local function searchFunction(text)
	-- df('Search text: %s, previous: %s', text, previousQuery)

	local q = text:lower()

	if previousQuery == q then return end
	previousQuery = q

	-- after previous check on purpose to reset when cleared
	if q == '' then return end

	local results = addon:Query(q, MAX_ROWS)
	local qResults = addon.qResults  -- TODO: it is debug for fuzzy, delete

	local temp = {}
	for i = 1, #results do
		-- temp[i] = results[i].string..' ('..qResults[i][3]..')'
		temp[i] = results[i].string
	end

	-- df('Result: %s', concat(temp, ', '))

	addon:LayoutSearchResults(temp)
end

--- Key and display text the favorites controls act on: exactly what is typed in the search box.
--- Results are intentionally ignored, so the star only reflects the search text itself.
function addon:GetFavoriteTarget()
	local trimmed = trim(self.searchBox:GetText())
	if trimmed == '' then return end

	return trimmed:lower(), trimmed
end

function addon:UpdateFavoriteControls()
	if not self.favoriteIcon then return end

	-- color only signals whether the search text is a favorite, hover only resizes
	if self:IsFavorite(self:GetFavoriteTarget()) then
		self.favoriteIcon:SetColor(1, 0.85, 0.3)
		self.favoriteButton:SetAlpha(1)
	else
		self.favoriteIcon:SetColor(1, 1, 1)
		self.favoriteButton:SetAlpha(FAVORITE_INACTIVE_ALPHA)
	end
end

function addon:SetFavoriteHover(isHovered)
	if not self.favoriteButton then return end

	-- scale is a render transform, so growing the star does not reflow the search box
	self.favoriteButton:SetScale(isHovered and FAVORITE_HOVER_SCALE or 1)
end

function addon:ToggleFavorite()
	if self.inHistory then return end

	local text = self.searchBox:GetText()
	local key, displayText = self:GetFavoriteTarget()
	if not key then return end

	if self:IsFavorite(key) then
		self:RemoveFavorite(key)
	else
		self:AddFavorite(key, displayText)
	end

	-- favorites changed the haystack, drop cached results and refresh
	self:ClearCache()
	self.previousQuery = nil
	previousQuery = ''
	searchFunction(text)

	self.searchBox:TakeFocus()
end

function addon:OnTab()
	if self.inHistory then return end

	local text = self.searchBox:GetText()
	if text == '' then return end

	-- results may be stale while the debounced search has not run yet
	if self.previousQuery ~= text:lower() then
		searchFunction(text)
	end

	local count = self.numVisibleResults or 0
	if count < 1 then return end

	local index = self.selectedRowIndex
	if not index or index < 1 or index > count then
		index = 1
	end

	local desc = self.results[index]
	if not desc then return end

	-- setting text without suppressing callbacks naturally runs the search and lays out results
	self:SetInput(desc.string)
	self.searchBox:SetCursorPosition(self.searchBox:GetTextLength())
	self:UpdateFavoriteControls()
end

-- ----------------------------------------------------------------------------

function IMP_QuickSearch_OnSearchTextChanged(text)
	-- TODO: it immediatelly hides results, but search function is called anyway
	-- even if it does nothing because of `text == ''` check, refactor to avoid it

	-- TODO: do not search if search bar is hidden

	addon:ExitHistory()
	addon:ExitNavigation()

	-- text = trim(text)

	if text == '' then
		-- it makes search box results disappear immediately
		-- but it is not quite good ide to set previousQuery from two sources
		-- TODO: fix to follow single responsibility principle
		addon:HideSearchResultsTable()
		addon.resultsList:Update(1, {})
		previousQuery = ''

		-- TODO: same SRP note above
		addon.hint:SetHidden(true)
	end

	searchDebouncer(searchFunction, text)
	addon:UpdateFavoriteControls()
end

function IMP_QuickSearch_OnSearchEnter()
	-- TODO: move lose focus here, and lose focus only if any result selected
	addon.ignoreFocusLost = true
	addon:Use(addon.selectedRowIndex)
end

function IMP_QuickSearch_ToggleSearchBox()
	if QuickSearch_TLC:IsHidden() then
		addon:EnterUIMode()  -- free the mouse cursor, same as the "." (HUD UI mode) key
		QuickSearch_TLC:SetHidden(false)
	else
		QuickSearch_TLC:SetHidden(true)
	end
end

function IMP_QuickSearch_OnSearchShown()
	if not addon.searchBox then return end

	addon.keepUIMode = false
	addon.ignoreFocusLost = nil
	addon:SetFavoriteHover(false)
	addon:EnterUIMode()
	addon:UpdateFavoriteControls()
	addon.searchBox:TakeFocus()
end

function IMP_QuickSearch_OnSearchFocusLost(ctrl)
	local ignore = addon.ignoreFocusLost
	addon.ignoreFocusLost = nil

	if not ignore and MouseIsOver(addon.favoriteButton) then
		-- clicking the favorites star must not dismiss the search box
		zo_callLater(function()
			if not QuickSearch_TLC:IsHidden() then
				ctrl:TakeFocus()
			end
		end, 0)
		return
	end

	ctrl:SetText()
	ctrl:GetParent():GetParent():SetHidden(true)
end

function IMP_QuickSearch_OnFavoriteClicked()
	addon:ToggleFavorite()
end

function IMP_QuickSearch_OnFavoriteHover(isHovered)
	addon:SetFavoriteHover(isHovered)
end

function IMP_QuickSearch_InitializeHighlight(ctrl)
	Highlight:__init(ctrl)
end

function IMP_QuickSearch_OnSearchDownArrow()
	addon:OnDownArrow()
end

function IMP_QuickSearch_OnSearchUpArrow()
	addon:OnUpArrow()
end

function IMP_QuickSearch_OnSearchTab()
	addon:OnTab()
end

function IMP_QuickSearch_OnSearchHidden()
	addon.inHistory = false
	addon.savedInput = nil
	addon:ExitNavigation()

	if addon.keepUIMode then
		-- a result was used and the UI it opened now owns the mouse/UI mode
		addon.keepUIMode = false
		addon.enteredUIMode = false
		addon.uiModeExitToken = nil
	else
		addon:LeaveUIMode()
	end
end
