-- ShoppingListScreen.lua: the lists screen (gamepad), opened with /shoplist or from the settings page.
--
-- The stock gamepad list screen (ZO_Gamepad_ParametricList_Screen), as Furnishing Catalog builds
-- its catalog. Two lists on one screen: the lists by name (the main list), and one list's entries.
-- Typing is slow on a gamepad, so entries come in through the API, the trader's Add to List and
-- the Shopping Lists prompt's Add this search; here the player picks the active list, makes and
-- deletes lists, and removes entries, items and saved searches alike. Left on the D-pad puts an
-- entry on the Short List or takes it off, and the Short List has a row of its own after the lists.
local SL = ShoppingList
local Store = SL.Store
local Screen = {}

Screen.SCENE_NAME = "shoppingListGamepad"
Screen.CONTROL_NAME = "ShoppingList_GamepadTopLevel"
local TEMPLATE = "ZO_GamepadMenuEntryTemplate"
local SEARCH_ICON = "EsoUI/Art/Miscellaneous/Gamepad/gp_icon_search_64.dds"   -- the game's own search icon

-- Left on the D-pad as a button of the strip, as the game's zone story has it
-- (worldmapzonestory_gamepad.lua:238, bindings.xml:673): the list itself moves by up and down alone.
local SHORT_LIST_KEY = "UI_SHORTCUT_INPUT_LEFT"
local SHORT_LIST_HELP = "D-pad Left on an entry of any list puts it here, or takes it off."

---The Short List view's instructions: how things get on it and, where an add-on here can search it
---by itself, where that is switched on.
local function ShortListHelp()
    local searcher = SL.state.shortListSearch
    if not searcher then
        return SHORT_LIST_HELP
    end
    return SL.Fmt("%s\n%s can search it by itself at each trader: %s, in its settings.", SHORT_LIST_HELP, searcher.addOnName, searcher.settingName)
end

local ListScreen = ZO_Gamepad_ParametricList_Screen:Subclass()

function ListScreen:Initialize(control, scene)
    local ACTIVATE_ON_SHOW = true
    ZO_Gamepad_ParametricList_Screen.Initialize(self, control, ZO_GAMEPAD_HEADER_TABBAR_DONT_CREATE, ACTIVATE_ON_SHOW, scene)
    -- The main list (the lists by name) uses the base class's templates.
    self.entriesList = self:AddList("Entries", function(list)
        list:AddDataTemplate(TEMPLATE, ZO_SharedGamepadEntry_OnSetup, ZO_GamepadMenuEntryTemplateParametricListFunction)
    end)
    self.viewingListId = nil      -- the list whose entries are shown; nil on the lists
    self.headerData = { titleText = SL.displayName }
end

---@return boolean the entries of one list are shown
function ListScreen:InEntries()
    return self.viewingListId ~= nil
end

---@return boolean the entries shown are the Short List's
function ListScreen:InShortList()
    return self.viewingListId == SL.SHORT_LIST_ID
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
                return target.listId ~= SL.GetActiveListId() and target.listId ~= SL.SHORT_LIST_ID
            end,
            callback = SL.Guard("ScreenSecondary", function()
                local target = self:Target()
                if self:InShortList() then
                    Store.ToggleShort(target.entry)
                elseif self:InEntries() and target.searchId then
                    SL.RemoveSearch(target.searchId, self.viewingListId)
                elseif self:InEntries() then
                    SL.RemoveItem(target.itemLink, self.viewingListId)
                else
                    SL.SetActiveList(target.listId)
                end
                self:Rebuild()
            end),
        },
        {
            name = function()
                local target = self:Target()
                return target and target.entry and Store.IsShort(target.entry) and "Remove from Short List" or "Add to Short List"
            end,
            keybind = SHORT_LIST_KEY,
            visible = function() return self:InEntries() and self:Target() ~= nil end,
            callback = SL.Guard("ScreenShortList", function()
                Store.ToggleShort(self:Target().entry)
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
            visible = OnLists(function(target) return target.count == 0 and target.listId ~= SL.SHORT_LIST_ID end),
            callback = SL.Guard("ScreenDeleteList", function()
                SL.DeleteList(self:Target().listId)
                self:Rebuild()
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
    local inShortList = self:InShortList()
    self.headerData.titleText = inShortList and Store.ShortList().name or SL.displayName
    self.headerData.messageText = inShortList and ShortListHelp() or nil
    if self.header then
        ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
    end
end

function ListScreen:BuildLists()
    local list = self:GetMainList()
    list:Clear()
    local lists = SL.GetLists()
    for _, info in ipairs(lists) do
        local total = info.count + info.searchCount
        local text = SL.Fmt("%s (%d)%s", info.name, total, info.isActive and " - active" or "")
        local entry = ZO_GamepadEntryData:New(text)
        entry.listId, entry.count = info.id, total
        list:AddEntry(TEMPLATE, entry)
    end
    -- After the lists, so the row the screen opens on stays the first list's.
    local short = Store.ShortList()
    if #lists > 0 or #short.entries > 0 then
        local entry = ZO_GamepadEntryData:New(SL.Starred(SL.Fmt("%s (%d)", short.name, #short.entries), true))
        entry.listId, entry.count = SL.SHORT_LIST_ID, #short.entries
        list:AddEntry(TEMPLATE, entry)
    end
    list:SetNoItemText("No lists yet: New List makes one.")
    list:Commit()
end

function ListScreen:BuildEntries()
    local list = self.entriesList
    list:Clear()
    local held = Store.List(self.viewingListId)
    for _, entry in ipairs(held and held.entries or {}) do
        local data
        local isShort = Store.IsShort(entry)
        if entry.query then
            data = ZO_GamepadEntryData:New(SL.Starred(SL.Fmt("Search: %s", tostring(entry.label)), isShort), SEARCH_ICON)
            data.searchId = entry.queryId
        else
            local name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(entry.itemLink))
            -- The Short List's own entries hold no price: it is the holding list's.
            local priced = self:InShortList() and Store.Holder(entry) or entry
            local text = priced.maxPrice and SL.Fmt("%s (at most %s)", name, ZO_CommaDelimitNumber(priced.maxPrice)) or name
            data = ZO_GamepadEntryData:New(SL.Starred(text, isShort), GetItemLinkIcon(entry.itemLink))
            data.itemLink = entry.itemLink
            data:SetNameColors(data:GetColorsBasedOnQuality(GetItemLinkDisplayQuality(entry.itemLink) or 0))
        end
        data.entry = entry
        list:AddEntry(TEMPLATE, data)
    end
    list:SetNoItemText(self:InShortList() and "Nothing on the Short List yet."
        or "This list is empty: add items at a guild trader's search results, or a search with L3 at a trader.")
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
    self:RefreshHeader()
    self:SetCurrentList(self.entriesList)
    self:RefreshKeybinds()
end

function ListScreen:ShowLists()
    self.viewingListId = nil
    self:BuildLists()
    self:RefreshHeader()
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
            SL.Chat("the lists screen could not be made: " .. creationError)
            return false
        end
    end
    SCENE_MANAGER:Push(Screen.SCENE_NAME)
    return true
end

function Screen.Initialize()
    SLASH_COMMANDS["/shoplist"] = SL.Guard("/shoplist", function()
        Screen.Open()
    end)
end

SL.Screen = Screen
