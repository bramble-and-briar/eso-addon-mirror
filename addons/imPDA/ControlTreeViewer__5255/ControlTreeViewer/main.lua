local DEBUG = HashString(GetDisplayName()) == 1558608849
local df = DEBUG and df or function(...) end


local ADDON_NAME = 'ControlTreeViewer'
local ADDON_VERSION = '2'
local EVENT_NAMESPACE = ADDON_NAME..'EVENT_NAMESPACE'

local CONTROL_TYPE_NAMES = {
    --[[-1]] [-1] = 'Invalid',
    --[[ 0]] [0] = 'Control',
    --[[ 1]] 'Label',
    --[[ 2]] 'DebugText',
    --[[ 3]] 'Texture',
    --[[ 4]] 'TopLevelControl',
    --[[ 5]] 'RootWindow',
    --[[ 6]] 'TextBuffer',
    --[[ 7]] 'Button',
    --[[ 8]] 'StatusBar',
    --[[ 9]] 'EditBox',
    --[[10]] 'Cooldown',
    --[[11]] 'Tooltip',
    --[[12]] 'Scroll',
    --[[13]] 'Slider',
    --[[14]] 'Backdrop',
    --[[15]] 'MapDisplay',
    --[[16]] 'ColorSelect',
    --[[17]] 'Line',
    --[[18]] 'Compass',
    --[[19]] 'TextureComposite',
    --[[20]] 'Polygon',
    --[[21]] 'Vector',
    --[[22]] 'Canvas',
}

local function followTheMouse(control)
    control:SetAnchorOffsets(GetUIMousePosition())
end

local function _startsWith(str, prefix)
    return str:sub(1, #prefix) == prefix
end

local function _getNameWithoutParentPrefix(control)
    if control:GetType() == CT_TOPLEVELCONTROL then
        return control:GetName()
    end

    local parentName = control:GetParent():GetName()
    local controlName = control:GetName()

    if _startsWith(controlName, parentName) then
        return controlName:sub(#parentName+1, -1)
    else
        return controlName
    end
end

local function _shallowCopy(original)
    local copy = {}
    for i = 1, #original do
        copy[i] = original[i]
    end
    return copy
end

local function _clearNumericallyIndexedTableStartingFrom(tbl, startIndex)
    for i = startIndex, #tbl do
        tbl[i] = nil
    end
end

local function _getTLC(control)
    if not control then return end
    if control == GuiRoot then return end

    while control:GetType() ~= CT_TOPLEVELCONTROL do
        control = control:GetParent()
    end

    return control
end

-- ----------------------------------------------------------------------------

--Contains string patterns of control names that should not highlight once mouse is moved over their control in the tree
local CONTROL_HIGHLIGHT_SUPPRESSED = {
    --Controls using fixed names:
    ['ZgooFrame'] = true,
    ['ZgooEventTracker'] = true,
    ['ControlTreeViewer_TLC'] = true,
    ['tbugGlobalInspector'] = true,
    --Controls using patterns:
    ['^tbugTabWindow%d+$'] = true,
}

local function IsControlHighlightSuppressed(control)
    local name = control and control:GetName()
    if not name or name == '' then
        return false
    end

    -- 1. Direct name match
    if CONTROL_HIGHLIGHT_SUPPRESSED[name] then
        return true
    end

    -- 2. Pattern-match
    for pattern in pairs(CONTROL_HIGHLIGHT_SUPPRESSED) do
        if pattern:find('^[%^%%]') or pattern:find('%%') then  -- TODO refactor
            if name:find(pattern) then
                return true
            end
        end
    end

    return false
end

local DEFAULTS = {
    posX = 100,
    posY = 200,
}

local addon = {}

function addon:__init()
    -- self.sv = ZO_SavedVars:NewAccountWide('ControlTreeViewer_SV', 1, 'Settings', { posX = 100, posY = 200 }, GetWorldName(), 'AllAccountsTheSame')
    self.settings = ZO_SavedVars:NewAccountWide('ControlTreeViewer_SV', 1, 'Settings', DEFAULTS, nil, 'AllAccountsTheSame')

    self:InitializeUI()

    self.tree = nil
    self.registry = {}
end

function addon:IsUIHidden()
    return self.tlc:IsHidden()
end

function addon:ShowInTree(control, asRoot)
    df('ShowInTree(%s, %s)', tostring(control and control:GetName()), tostring(asRoot))

    if type(control) == 'string' then
        control = GetControl(control)
    end
    if control == nil then return end

    if not asRoot then
        local tlc = _getTLC(control)
        if tlc == nil then return end

        self:BuildTree(tlc)
        self:ExpandPathTo(control)

        local branch = self.controlToBranch[control]
        local dataList = ZO_ScrollList_GetDataList(self.scrollList)
        local BRANCH = 1  -- index of node/branch table in dataEntry tbl
        for i = 1, #dataList do
            local dataEntry = dataList[i]
            if dataEntry.data[BRANCH] == branch then
                ZO_ScrollList_ScrollDataToCenter(self.scrollList, i, function()
                    -- TODO: unify this function
                    self.tlc:GetNamedChild('Listing'):SetWidth(self.maxRowWidth)
                    dataEntry.control:GetNamedChild('Label'):SetColor(0, 1, 0)  -- TODO: animate
                    -- TODO: timer to remove color? It will be cleared naturally as LayoutRow sets color eventually
                end)
                break
            end
        end
    else
        self:BuildTree(control)
        self:Update()
    end

    self.lastRequestedControl = control

    self:ShowUI()
end

function addon:GetLastRequestedControl()
    return self.lastRequestedControl
end

function addon:IsInView(control)
    local dataList = ZO_ScrollList_GetDataList(self.scrollList)

    for i = 1, #dataList do
        local dataEntry = dataList[i]
        -- df('control exists: %s, node control: %s', tostring(not not dataEntry.control), tostring(dataEntry.data[1]._control:GetName()))
        if dataEntry.control and dataEntry.data[1]._control == control then
            return true
        end
    end
end

function addon:ShowUI()
    if not self:IsUIHidden() then return end  -- TODO: can I remove it?
    -- the main question is if this command idempotent so it does not matter
    -- the only thing in question is RegisterForUpdate, because RegisterForEvent should be
    -- idempotent already by design, but have to check

    self.tlc:SetHidden(false)
    self.tlc:ClearAnchors()
    self.tlc:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, self.settings.posX, self.settings.posY)
    -- self.tlc:SetMovable(true)
    -- self.tlc:SetMouseEnabled(true)

    EVENT_MANAGER:RegisterForUpdate(EVENT_NAMESPACE, 0, self._highlightUpdateLoop)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_GLOBAL_MOUSE_UP, self._onGlobalMouseClick)
end

function addon:HideUI()
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAMESPACE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAMESPACE, EVENT_GLOBAL_MOUSE_UP)

    self.highlight:SetHidden(true)
    -- self.tlc:SetMovable(false)
    -- self.tlc:SetMouseEnabled(false)
    self.tlc:SetHidden(true)
end

function addon:InitializeUI()
    local tlc = ControlTreeViewer_TLC

    self.tlc = tlc
    self.highlight = ControlTreeViewerHighlight
    self.controlHighlight = ControlTreeViewerControlHighlight

    self.scrollList = tlc:GetNamedChild('ListingScrollableList')

    self.keybind = tlc:GetNamedChild('Keybind')
    self.keybindLabel = tlc:GetNamedChild('KeybindLabel')

    tlc:SetHandler('OnMoveStop', function()
        self.settings.posX = self.tlc:GetLeft()
        self.settings.posY = self.tlc:GetTop()
    end)

    self._highlightUpdateLoop = function() self:HighlightUpdateLoop() end
    self._onGlobalMouseClick = function(_, ...) self:OnGlobalMouseClick(...) end

    self:InitializeScrollList()

    -- have to keep them to scroll relative to these offsets
    local offsetX, offsetY = -4, 0
    local rows = LibSurfaceTools.Tools.RigidGrid(self.scrollList:GetNamedChild('Contents'), nil, 25, 32)
        :SetOffsets(offsetX, offsetY)
        :SetTexture('ControlTreeViewer/textures/tree3.dds', 2, 2)

    ZO_PostHookHandler(self.scrollList:GetNamedChild('ScrollBar'), 'OnValueChanged', function(_, value)
        rows:SetOffsets(offsetX, offsetY-value)
    end)

    self.rows = rows  -- TODO: better name

    self.tlc:SetHandler('OnEffectivelyHidden', function() self:HideUI() end)  -- graceful hide if closed with tlc:SetHidden(true)
end

function addon:SetKeybind(labelText, source)
    self.keybind:SetHidden(false)
    self.keybindLabel:SetText(labelText)
    self.registry[source] = true
end

function addon:HideKeybind(source)
    if not self.registry[source] then return end
    self.registry[source] = nil

    self.keybind:SetHidden(true)
end

function addon:BuildTree(control)
    if not control then return end

    -- if control == self.highlight then
    --     return nil  -- TODO: can cause problems in the future with continuous counting!
    -- end

    self.branches = {}  -- TODO: other way to clear the table
    self.controlToBranch = {}  -- TODO: other way to clear the table
    self.tree = self:_buildTree(control)
end

function addon:_buildTree(control)
    local branch = {
        _name = _getNameWithoutParentPrefix(control),
        _control = control,
    }

    local numChildren = control:GetNumChildren()
    -- df('control: %s, num children: %d', control:GetName(), numChildren)

    local children = {}
    for i = 1, numChildren do
        local child = control:GetChild(i)  -- sometimes it is nil
        if child and child ~= self.highlight and child ~= self.controlHighlight then
            children[i] = self:_buildTree(child)
            children[i].parent = branch
        end
    end

    if #children > 0 then
        branch.children = children
    end

    self.branches[#self.branches+1] = branch
    self.controlToBranch[control] = branch

    return branch
end

function addon:ExpandPathTo(control)
    local deepBranch = self.controlToBranch[control]
    if not deepBranch then return end  -- TODO: warn

    local parent = deepBranch.parent
    while parent do
        parent.opened = true
        parent = parent.parent
    end

    self:Update()  -- TODO: move scroll to control
end

function addon:HighlightUpdateLoop()
    local moc = moc()  -- WINDOW_MANAGER:GetMouseOverControl()

    if moc == self.previousMOC then return end
    self.previousMOC = moc

    -- followTheMouse(CONTROLNAME_CONTROL)
    -- TODO: !!! REFACTOR LOGIC

    local function _hideHighlight()
        self.highlight:SetHidden(true)

        -- CONTROLNAME_CONTROL:SetHidden(true)
        -- self:HideKeybind('update')

        self.controlToOpen = nil
        -- lib.ControlToOpen = nil
    end

    -- if tlc == self.previousMOCTLC then return end
    -- self.previousMOCTLC = tlc

    if moc == GuiRoot then
        _hideHighlight()
        return
    end

    local tlc = _getTLC(moc)

    if IsControlHighlightSuppressed(tlc) then
        _hideHighlight()
        return
    end

    self.controlToOpen = moc
    -- lib.ControlToOpen = self.controlToOpen
    self.highlight:SetParent(moc)  -- TODO: do I need this?
    self.highlight:SetAnchorFill(moc)
    self.highlight:SetHidden(false)

    -- CONTROLNAME_CONTROL:SetText(control:GetName())
    -- CONTROLNAME_CONTROL:SetHidden(false)
    -- self:SetKeybind(moc:GetName(), 'update')
end

function addon:OnGlobalMouseClick(button, ctrl, alt, shift, command)
    -- df('MB: %s, ctrl: %s', tostring(button), tostring(ctrl))
    if not (button == MOUSE_BUTTON_INDEX_LEFT and ctrl) then return end

    if self.controlToOpen then
        self:ShowInTree(self.controlToOpen)
    end
end

-- local ControlTreeViewer_TLC              = ControlTreeViewer_TLC
-- local HIGHLIGHT_CONTROL               = ControlTreeViewerHighlight
-- local CONTROL_HIGHLIGHT_CONTROL       = ControlTreeViewerControlHighlight
-- local CONTROL_LISTING_SCROLLABLE_LIST = ControlTreeViewer_TLC:GetNamedChild('ListingScrollableList')
local CONTROLNAME_CONTROL             = ControlTreeViewer_TLC:GetNamedChild('ControlName')
-- local CONTROL_KEYBIND                 = ControlTreeViewer_TLC:GetNamedChild('Keybind')
-- local CONTROL_KEYBIND_LABEL           = CONTROL_KEYBIND:GetNamedChild('Label')

-- local CONTROL_TREE_ROWS

-- local self.previousMOCTLC
-- local self.controlToOpen

-- ----------------------------------------------------------------------------

local BRANCH = 1
local UNUSED = 2
local END = 3
local SKIP = 4

function addon:Update()
    -- if self:IsHidden() then  -- TODO: implement
    --     self.dirty = true
    --     return
    -- end

    local tree = self.tree

    local updateStart = GetGameTimeSeconds()

    local dataList = ZO_ScrollList_GetDataList(self.scrollList)

    ZO_ScrollList_Clear(self.scrollList)

    self.rows:Clear()

    self.maxRowWidth = 0

    local function CreateAndAddDataEntry(node, level, last, treeRow)
        local value = {node, level, last, treeRow}
        local entry = ZO_ScrollList_CreateDataEntry(1, value)

        dataList[#dataList+1] = entry
    end

    local function traverse(node, level, last, previousTreeRow)
        local newTreeRow = _shallowCopy(previousTreeRow)

        if level > #newTreeRow then
            if newTreeRow[level-1] == END then
                newTreeRow[level-1] = 0
            else
                newTreeRow[level-1] = SKIP
            end
        else
            _clearNumericallyIndexedTableStartingFrom(newTreeRow, level)
        end

        newTreeRow[level] = last and END or BRANCH

        CreateAndAddDataEntry(node, level, last, newTreeRow)

        if level == 1 and node.children then
            node.opened = true
        end

        if node.children and node.opened then
            local numChildren = #node.children
            for i = 1, numChildren do
                traverse(node.children[i], level+1, i == numChildren, newTreeRow)
            end
        end
    end

    traverse(tree, 1, true, {END})

    -- table.sort(dataList, function(l, r) return compareRecursive(l, r, sortingKeys, ascending, 1) end)

    local updateDuration = GetGameTimeSeconds() - updateStart
    df('[ControlTreeViewer] Updated in %.2f ms', updateDuration * 1000)

    ZO_ScrollList_Commit(self.scrollList)

    self.tlc:GetNamedChild('Listing'):SetWidth(self.maxRowWidth)
end

function addon:InitializeScrollList()
    -- local function ShowRMBMenu(control, button)
    --     if button ~= MOUSE_BUTTON_INDEX_RIGHT then return end

    --     local data = control.dataEntry.data

    --     ClearMenu()

    --     local categories = ImpressiveStatsPlayersSV.categories
    --     local players = ImpressiveStatsPlayersSV.playerCategories

    --     for categoryIndex, categoryData in ipairs(categories) do
    --         local text = ('|c%s|t13:13:/art/fx/texture/whitesquare.dds:inheritcolor|t|r %s'):format(categoryData.color, categoryData.name)
    --         AddCustomMenuItem(text, function()
    --             local playerDisplayName = data[2]
    --             players[playerDisplayName] = categoryIndex

    --             -- GetControl(control, 'Mark'):SetHidden(false)
    --             -- GetControl(control, 'Mark'):SetColor(hex2rgb(categoryData.color))

    --             self:Update()
    --         end)
    --     end

    --     AddCustomMenuItem('Clear category', function()
    --         local playerDisplayName = data[2]
    --         players[playerDisplayName] = nil

    --         -- GetControl(control, 'Mark'):SetHidden(true)

    --         self:Update()
    --     end)

    --     ShowMenu()
    -- end

    local PLUS_TEXTURE = '/esoui/art/buttons/gamepad/switchpro/nav_switchpro_rs_plus.dds'
    local MINUS_TEXTURE = '/esoui/art/buttons/gamepad/switchpro/nav_switchpro_minus.dds'

    local function toggleLevel(control, button, ctrl, alt, shift, command)
        local node = control:GetParent().dataEntry.data[1]
        node.opened = not node.opened
        self:Update()
    end

    local function highlight(rowControl)
        local control = rowControl.dataEntry.data[1]._control

        self.controlHighlight:SetParent(control)  -- TODO: do I need this?
        self.controlHighlight:SetAnchorFill(control)
        self.controlHighlight:SetHidden(false)
    end

    local function removeHighlight()
        self.controlHighlight:SetHidden(true)
    end

    local function onMouseEnter(rowControl)
        highlight(rowControl)
        local control = rowControl.dataEntry.data[1]._control
        -- self:SetKeybind(control:GetName(), 'onmouseover')
    end

    local function onMouseExit()
        removeHighlight()
        -- self:HideKeybind('onmouseover')
    end

    local function LayoutRow(rowControl, data, scrollList)
        local node = data[1]
        local isHidden = node._control:IsHidden()

        local label = GetControl(rowControl, 'Label')
        local name, color
        if isHidden then
            -- name = ('HIDDEN || %s'):format(node._name)
            -- name = ('|t32:32:/esoui/art/tutorial/stealth-seen.dds|t|| %s'):format(node._name)
            name = zo_iconTextFormat('ControlTreeViewer/textures/hidden3.dds', 16, 16, node._name, true)
            color = {0.6, 0.6, 0.6}  -- TODO: define colors
        else
            name = ('%s'):format(node._name)
            color = {1, 1, 1}  -- TODO: define colors
        end
        label:SetText(name)
        label:SetColor(unpack(color))
        label:SetAnchorOffsets(data[2] * 25, 0)

        GetControl(rowControl, 'Type'):SetText(CONTROL_TYPE_NAMES[node._control:GetType()] or 'Unknown')

        local navigation = GetControl(rowControl, 'Navigation')
        if node.children and #node.children > 0 then
            if node.opened then
                navigation:SetTexture(MINUS_TEXTURE)
            else
                navigation:SetTexture(PLUS_TEXTURE)
            end
            navigation:SetHidden(false)
        else
            navigation:SetHidden(true)
        end

        -- do I need this? Rewriting handler probably fast anyway
        -- if not navigation:GetHandler('OnMouseDown') then
        -- end
        -- Ideally TODO: add handler on row creation, default ZOs function does not support it
        navigation:SetHandler('OnMouseDown', toggleLevel)

        -- if data[3] then
        --     navigation:SetTexture('ControlTreeViewer/nav3.dds')
        -- else
        --     navigation:SetTexture('ControlTreeViewer/nav2.dds')
        -- end

        --local dataList = ZO_ScrollList_GetDataList(scrollList)
        local index = rowControl.index

        rowControl:SetHandler('OnMouseDown', function(control, button, ctrl, alt, shift, command)
            if button == MOUSE_BUTTON_INDEX_LEFT then
                if not ctrl then return end
                local nodeCtrl = node._control

                if TBUG then  -- TODO: settings to choose between these two
                    TBUG.doOpenNewInspector = false
                    TBUG.inspectResults('MOC', {}, nil, nodeCtrl, true, nodeCtrl)
                elseif Zgoo then
                    Zgoo:Main(nil, 1, nodeCtrl)
                end
            else
            --     -- rowControl:SetHandler('OnMouseDown', ShowRMBMenu)
            --     ShowRMBMenu(control, button)
            end
        end)

        rowControl:SetHandler('OnMouseEnter', onMouseEnter)
        rowControl:SetHandler('OnMouseExit', onMouseExit)

        local treeRow = data[4]
        for c = 1, #treeRow do
            if treeRow[c] ~= 0 then
                self.rows:Add(c, index, 0, 0, 25, 32, treeRow[c])
            end
        end

        local rowWidth = label:GetTextWidth() + data[2] * 25 + 100
        if rowWidth > self.maxRowWidth then
            self.maxRowWidth = rowWidth
        end
    end

	local control = self.scrollList
	local typeId = 1
	local templateName = 'ControlTreeViewer_RowTemplate'
	local height = 32
	local setupFunction = LayoutRow
	local hideCallback = nil
	local dataTypeSelectSound = nil
	local resetControlCallback = nil

	ZO_ScrollList_AddDataType(control, typeId, templateName, height, setupFunction, hideCallback, dataTypeSelectSound, resetControlCallback)

    -- local function foo(previouslySelectedData, selectedData, selectingDuringRebuild)
	-- end

	-- ZO_ScrollList_EnableSelection(control, 'ZO_ThinListHighlight', foo)
	-- ZO_ScrollList_SetDeselectOnReselect(control, true)
end

-- ----------------------------------------------------------------------------

local function OnAddonLoaded(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAMESPACE, EVENT_ADD_ON_LOADED)

    addon:__init()

    local function _slashCommand()
        if addon:IsUIHidden() then
            addon:ShowUI()
        else
            addon:HideUI()
        end
    end

    SLASH_COMMANDS['/ctrltree']  = _slashCommand
    SLASH_COMMANDS['/controltree']  = _slashCommand
end

EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_ADD_ON_LOADED, OnAddonLoaded)

-- API ------------------------------------------------------------------------

ControlTreeViewer = {
    ShowInTree = function(...) addon:ShowInTree(...) end,
    Hide = function() addon:HideUI() end,
    IsHidden = function() return addon:IsUIHidden() end,
    GetLastRequestedControl = function() return addon:GetLastRequestedControl() end,
    IsInView = function(...) return addon:IsInView(...) end,
}

-- TODO: update if control got update (hidden -> visible)
-- TODO: draw tree
