-- ShoppingListScreen.lua: the lists screen (gamepad), opened with /shoplist or from the settings page.
--
-- The stock gamepad list screen (ZO_Gamepad_ParametricList_Screen), as Furnishing Catalog builds
-- its catalog. Two lists on one screen: the lists by name (the main list), and one list's entries.
-- Typing is slow on a gamepad, so entries come in through the API and the trader's Add to List;
-- here the player picks the active list, makes and deletes lists, removes entries, and turns
-- "Search on opening a trader" on or off.
local SL = ShoppingList
local Store = SL.Store
local Screen = {}

Screen.SCENE_NAME = "shoppingListGamepad"
Screen.CONTROL_NAME = "ShoppingList_GamepadTopLevel"
local TEMPLATE = "ZO_GamepadMenuEntryTemplate"

local ListScreen = ZO_Gamepad_ParametricList_Screen:Subclass()

function ListScreen:Initialize(control, scene)
    local ACTIVATE_ON_SHOW = true
    ZO_Gamepad_ParametricList_Screen.Initialize(self, control, ZO_GAMEPAD_HEADER_TABBAR_DONT_CREATE, ACTIVATE_ON_SHOW, scene)
    -- The main list (the lists by name) uses the base class's templates.
    self.entriesList = self:AddList("Entries", function(list)
        list:AddDataTemplate(TEMPLATE, ZO_SharedGamepadEntry_OnSetup, ZO_GamepadMenuEntryTemplateParametricListFunction)
    end)
    self.viewingListId = nil      -- the list whose entries are shown; nil on the lists
    self.headerData = {
        titleText = SL.displayName,
        data1HeaderText = "Search on opening a trader",
        data1Text = function() return SL.state.savedVars and SL.state.savedVars.autoSearch and "On" or "Off" end,
    }
end

---@return boolean the entries of one list are shown
function ListScreen:InEntries()
    return self.viewingListId ~= nil
end

---The row under the cursor of the list shown.
function ListScreen:Target()
    local list = self:GetCurrentList()
    return list and list:GetTargetData() or nil
end

function ListScreen:InitializeKeybindStripDescriptors()
    local function OnLists(fn)
        return function() return not self:InEntries() and self:Target() ~= nil and fn(self:Target()) end
    end
    self.keybindStripDescriptor =
    {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = "Open",
            keybind = "UI_SHORTCUT_PRIMARY",
            visible = OnLists(function() return true end),
            callback = SL.Guard("ScreenOpen", function() self:OpenEntries(self:Target().listId) end),
        },
        {
            name = function() return self:InEntries() and "Remove" or "Make Active" end,
            keybind = "UI_SHORTCUT_SECONDARY",
            visible = function()
                local target = self:Target()
                if not target then
                    return false
                end
                if self:InEntries() then
                    return true
                end
                return target.listId ~= SL.GetActiveListId()
            end,
            callback = SL.Guard("ScreenSecondary", function()
                local target = self:Target()
                if self:InEntries() then
                    SL.RemoveItem(target.itemLink, self.viewingListId)
                else
                    SL.SetActiveList(target.listId)
                end
                self:Rebuild()
            end),
        },
        {
            name = "New List",
            keybind = "UI_SHORTCUT_TERTIARY",
            visible = function() return not self:InEntries() end,
            callback = SL.Guard("ScreenNewList", function()
                SL.CreateList(nil)
                self:Rebuild()
            end),
        },
        {
            -- Only an empty list can be deleted here, so no confirmation is needed and no entry is lost by a slip.
            name = "Delete List",
            keybind = "UI_SHORTCUT_RIGHT_STICK",
            visible = OnLists(function(target) return target.count == 0 end),
            callback = SL.Guard("ScreenDeleteList", function()
                SL.DeleteList(self:Target().listId)
                self:Rebuild()
            end),
        },
        {
            name = function() return SL.state.savedVars.autoSearch and "Search on Open: On" or "Search on Open: Off" end,
            keybind = "UI_SHORTCUT_LEFT_STICK",
            visible = function() return not self:InEntries() end,
            callback = SL.Guard("ScreenAutoSearch", function()
                SL.state.savedVars.autoSearch = not SL.state.savedVars.autoSearch
                self:RefreshHeader()
                self:RefreshKeybinds()
            end),
        },
        {
            name = GetString(SI_GAMEPAD_BACK_OPTION),
            keybind = "UI_SHORTCUT_NEGATIVE",
            callback = SL.Guard("ScreenBack", function()
                if self:InEntries() then
                    self:ShowLists()
                else
                    SCENE_MANAGER:HideCurrentScene()
                end
            end),
        },
    }
end

function ListScreen:RefreshHeader()
    if self.header then
        ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
    end
end

function ListScreen:BuildLists()
    local list = self:GetMainList()
    list:Clear()
    for _, info in ipairs(SL.GetLists()) do
        local text = SL.Fmt("%s (%d)%s", info.name, info.count, info.isActive and " - active" or "")
        local entry = ZO_GamepadEntryData:New(text)
        entry.listId, entry.count = info.id, info.count
        list:AddEntry(TEMPLATE, entry)
    end
    list:SetNoItemText("No lists yet: New List makes one.")
    list:Commit()
end

function ListScreen:BuildEntries()
    local list = self.entriesList
    list:Clear()
    for _, entry in ipairs(SL.GetEntries(self.viewingListId)) do
        local name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(entry.itemLink))
        local text = entry.maxPrice and SL.Fmt("%s (at most %s)", name, ZO_CommaDelimitNumber(entry.maxPrice)) or name
        local data = ZO_GamepadEntryData:New(text, GetItemLinkIcon(entry.itemLink))
        data.itemLink = entry.itemLink
        data:SetNameColors(data:GetColorsBasedOnQuality(GetItemLinkDisplayQuality(entry.itemLink) or 0))
        list:AddEntry(TEMPLATE, data)
    end
    list:SetNoItemText("This list is empty: add items at a guild trader's search results.")
    list:Commit()
end

---Build the list shown again (after a change), keeping the cursor where the list keeps it.
function ListScreen:Rebuild()
    if self:InEntries() then
        self:BuildEntries()
    else
        self:BuildLists()
    end
    self:RefreshHeader()
    self:RefreshKeybinds()
end

function ListScreen:OpenEntries(listId)
    self.viewingListId = listId
    self:BuildEntries()
    self:SetCurrentList(self.entriesList)
    self:RefreshKeybinds()
end

function ListScreen:ShowLists()
    self.viewingListId = nil
    self:BuildLists()
    self:SetCurrentList(self:GetMainList())
    GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
    self:RefreshKeybinds()
end

function ListScreen:PerformUpdate()
    self.dirty = false
    SL.SafeCall("BuildLists", self.BuildLists, self)
end

function ListScreen:OnShowing()
    ZO_Gamepad_ParametricList_Screen.OnShowing(self)
    -- The base class has just made the main list current.
    self.viewingListId = nil
    SL.SafeCall("ScreenShowing", function()
        self:BuildLists()
        self:RefreshHeader()
    end)
end

function ListScreen:OnTargetChanged(list, targetData)
    -- An entry's tooltip on the right, as the game's own item lists show one.
    if list == self.entriesList and targetData and targetData.itemLink then
        GAMEPAD_TOOLTIPS:LayoutItem(GAMEPAD_RIGHT_TOOLTIP, targetData.itemLink)
    else
        GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
    end
    self:RefreshKeybinds()
end

local creationError = nil

local function CreateScreen()
    local control = rawget(_G, Screen.CONTROL_NAME)
    if not control then
        -- The XML did not load: the same control from the stock template.
        control = CreateControlFromVirtual(Screen.CONTROL_NAME, GuiRoot, "ZO_Gamepad_ParametricList_Screen")
    end
    local scene = ZO_Scene:New(Screen.SCENE_NAME, SCENE_MANAGER)
    Screen.object = ListScreen:New(control, scene)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    scene:AddFragment(ZO_SimpleSceneFragment:New(control))
    scene:AddFragment(GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT)
    scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
    scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
end

---Open the lists screen.
---@return boolean opened
function Screen.Open()
    if not Screen.object then
        if creationError then
            return false
        end
        local ok, err = pcall(CreateScreen)
        if not ok then
            creationError = tostring(err)
            SL.Log("ERROR creating the screen: %s", creationError)
            SL.Chat("the lists screen could not be made: " .. creationError)
            return false
        end
    end
    SCENE_MANAGER:Push(Screen.SCENE_NAME)
    return true
end

function Screen.Initialize()
    SLASH_COMMANDS["/shoplist"] = SL.Guard("/shoplist", function(argument)
        if argument == "export" then
            -- The debug log to LibConsoleLogger's receiver, when both are there.
            local lib = rawget(_G, "LibConsoleLogger")
            if lib and lib.Export then
                lib:Export()
            else
                SL.Chat("LibConsoleLogger is not installed")
            end
            return
        end
        Screen.Open()
    end)
end

SL.Screen = Screen
