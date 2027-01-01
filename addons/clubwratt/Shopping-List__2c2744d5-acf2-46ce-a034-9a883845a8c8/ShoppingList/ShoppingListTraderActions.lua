-- ShoppingListTraderActions.lua: the add-on's buttons at a guild trader.
--
-- L3 on the Browse tab and on the search results: Shopping Lists, a prompt with every list (the
-- active one first) and its items under the list's name, as Furnishing Catalog's was. In it, A
-- searches this trader for the item under the cursor by its exact name; X searches every item of
-- that item's list in turn, every page of each, to the list's end (ShoppingListSearchActions.lua),
-- and reads Resume List where a search of that list stopped short at this trader;
-- Triangle, on any entry, opens Actions: a second prompt of what can be done to that entry, Search
-- Plan or Search Furnishing (on a furnishing or a furnishing plan: its counterpart), Remove from the
-- list, and Add to / Remove from Short List; the Short List stands after the active list, and an
-- entry on it has a green star in every list. Back in Actions returns to the Shopping Lists prompt. A list holds saved searches beside its items (words, a category and its
-- filters): searched the same way, each by itself or in its list's turn. The prompt's first row,
-- where the Browse tab's search narrows the store, is "Add this search: <words, category>": A puts
-- that search on the active list, or takes it off where the list holds it already.
-- While a search runs, L3 reads Stop Search and stops it. Search results: Add to List / Remove
-- from List for the listing under the cursor. The game's Search History: Add to List / Remove from
-- List for the search under the cursor.
--
-- Each button is appended to the screen's own keybind group the first time a trader opens (the
-- game makes those screens then): the first keybind of a short list that no button in the group
-- uses is taken, so this add-on never covers another's button. L3 is meant to be this add-on's
-- alone at the trader; where another add-on holds it, the log says which button was taken.
local SL = ShoppingList
local Trader = {}

local EVENT_NAMESPACE = "ShoppingListTrader"
Trader.PICKER_DIALOG = "SHOPPING_LIST_PICKER"
Trader.BROWSE_KEYS = { "UI_SHORTCUT_LEFT_STICK", "UI_SHORTCUT_QUATERNARY" }
Trader.RESULTS_PICKER_KEYS = { "UI_SHORTCUT_LEFT_STICK" }
Trader.RESULTS_LIST_KEYS = { "UI_SHORTCUT_RIGHT_STICK", "UI_SHORTCUT_TERTIARY" }
-- The game's Search History holds Search (A), Delete (right stick), the guild (Triangle, with
-- more than one guild) and Back (gamepad/tradinghousesearchhistory_gamepad.lua:25-71, and
-- tradinghouse_templates_gamepad.lua:45-57).
Trader.HISTORY_KEYS = { "UI_SHORTCUT_SECONDARY", "UI_SHORTCUT_LEFT_STICK", "UI_SHORTCUT_QUATERNARY" }
local SEARCH_ICON = "EsoUI/Art/Miscellaneous/Gamepad/gp_icon_search_64.dds"   -- the game's own search icon
-- The picker's button for an entry's actions: Triangle, pressed. A gamepad dialog's keybind layer
-- holds only the DIALOG_* presses and lets nothing through (bindings.xml:744-767), so no
-- UI_SHORTCUT button and no held press can fire in it.
Trader.ACTIONS_KEY = "DIALOG_TERTIARY"
Trader.ACTIONS_DIALOG = "SHOPPING_LIST_ACTIONS"
local COUNTERPART_LABELS = { plan = "Search Plan", furnishing = "Search Furnishing" }

local hooked = false
local dialogRegistered = false
local pending = nil        -- { entry }, { listId }, { addSearch } or { actions = entry, listId } chosen in the prompt, run once it has closed
local actionsOf = nil      -- { entry, listId }: the entry the Actions prompt is for
local actionChosen = nil   -- the action picked there, run once it has closed
local actionsRegistered = false
local lastPicked = nil     -- the entry searched for last: the prompt opens on it again
Trader.state = "no trader opened yet"

---The first keybind of candidates that no descriptor of group uses.
---@param group table a keybind group
---@param candidates string[]
---@return string|nil
local function FreeKey(group, candidates)
    for _, keybind in ipairs(candidates) do
        local taken = false
        for _, descriptor in ipairs(group) do
            if type(descriptor) == "table" and descriptor.keybind == keybind then
                taken = true
            end
        end
        if not taken then
            return keybind
        end
    end
    return nil
end

---Append a button to a screen's keybind group. A group on the strip right now is taken off
---around the change, so the strip never holds a group it has not seen whole.
---@param group table
---@param descriptor table
local function Append(group, descriptor)
    local onStrip = KEYBIND_STRIP:HasKeybindButtonGroup(group)
    if onStrip then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(group)
    end
    table.insert(group, descriptor)
    if onStrip then
        KEYBIND_STRIP:AddKeybindButtonGroup(group)
    end
end

---The class in an object's chain that holds a method itself: a hook there runs for this object
---without replacing the method on the object, which would hide a later hook on the class.
local function Owner(object, name)
    local candidate = object
    for _ = 1, 8 do
        if type(candidate) ~= "table" then
            return nil
        end
        if type(rawget(candidate, name)) == "function" then
            return candidate
        end
        local meta = getmetatable(candidate)
        candidate = meta and meta.__index
    end
    return nil
end

local function NameOf(itemLink)
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(itemLink))
end

-- ---------------------------------------------------------------- the Shopping Lists prompt

---The lists in the prompt's order: the active one first, where the prompt has always opened, then
---the Short List, then the others as they stand.
local function ListsInOrder()
    local active = SL.Store.ActiveList()
    local out = { active }
    out[#out + 1] = SL.Store.ShortList()
    for _, list in ipairs(SL.Store.Book().lists) do
        if list ~= active then
            out[#out + 1] = list
        end
    end
    return out
end

---Whether any list, the Short List among them, holds an entry.
local function AnyListed()
    for _, list in ipairs(ListsInOrder()) do
        if #list.entries > 0 then
            return true
        end
    end
    return false
end

---The Browse tab's search as it stands, where the player set it up and it narrows the store; nil
---where it lists everything or is the add-on's own search still standing.
---@return table|nil search the game's own form (CreateSearchTable)
local function CurrentSearch()
    local search = rawget(_G, "TRADING_HOUSE_SEARCH")
    if not (search and search.features and search.CreateSearchTable) then
        return nil
    end
    local ok, searchTable = pcall(search.CreateSearchTable, search)
    if ok and SL.StoreUtils.Narrows(searchTable) and not SL.Search.IsOwn(searchTable) then
        return searchTable
    end
    return nil
end

---Put a search on the active list, or take it off where the list holds it; told by an alert.
---@param searchTable table
local function ToggleSearch(searchTable)
    local label = SL.DescribeSearch(searchTable)
    local held = SL.FindSearch(searchTable)
    if held then
        SL.RemoveSearch(held)
        SL.Alert(SL.Fmt("search taken off the list: %s", label))
    else
        local added, reason = SL.AddSearch(searchTable, nil, { label = label })
        SL.Alert(added and SL.Fmt("search added to the list: %s", label) or SL.Fmt("search not added: %s", tostring(reason)))
    end
end

local function SetupPicker(dialog)
    local rows = dialog.info.parametricList
    ZO_ClearNumericallyIndexedTable(rows)
    local numRows, selectIndex = 0, nil
    local activeId = SL.GetActiveListId()
    local current = CurrentSearch()
    if current then
        -- The search set up on the Browse tab, to put on the active list (or take off).
        local held = SL.FindSearch(current) ~= nil
        local text = SL.Fmt("%s this search: %s", held and "Remove" or "Add", SL.DescribeSearch(current))
        local entryData = ZO_GamepadEntryData:New(text, SEARCH_ICON)
        entryData.addSearch = current
        entryData.setup = ZO_SharedGamepadEntry_OnSetup
        numRows = numRows + 1
        rows[numRows] = { template = "ZO_GamepadItemEntryTemplate", entryData = entryData, header = "The Browse tab's search" }
    end
    for _, list in ipairs(ListsInOrder()) do
        for index, entry in ipairs(list.entries) do
            local entryData
            local isShort = SL.Store.IsShort(entry)
            if entry.query then
                entryData = ZO_GamepadEntryData:New(SL.Starred(tostring(entry.label), isShort), SEARCH_ICON)
            else
                entryData = ZO_GamepadEntryData:New(SL.Starred(NameOf(entry.itemLink), isShort), GetItemLinkIcon(entry.itemLink))
                entryData:SetNameColors(entryData:GetColorsBasedOnQuality(entry.quality or 0))
            end
            entryData.itemLink, entryData.listId, entryData.entry = entry.itemLink, list.id, entry
            entryData.setup = ZO_SharedGamepadEntry_OnSetup
            numRows = numRows + 1
            if entry == lastPicked then
                selectIndex = numRows
            end
            local header = nil
            if index == 1 then
                -- The first item of a list carries the list's name as a section header.
                header = SL.Fmt("%s (%d)%s", list.name, #list.entries, list.id == activeId and ", active" or "")
            end
            rows[numRows] = { template = "ZO_GamepadItemEntryTemplate", entryData = entryData, header = header }
        end
    end
    dialog:setupFunc()
    if current and not SL.FindSearch(current) then
        -- A search set up on the Browse tab and not on the list yet: the prompt opens on it.
        selectIndex = nil
    end
    if selectIndex and selectIndex > 1 then
        -- Open where the last search left off; a list that refuses stays on its first row.
        pcall(function()
            local ALLOW_EVEN_IF_DISABLED = true
            dialog.entryList:SetSelectedIndexWithoutAnimation(selectIndex, ALLOW_EVEN_IF_DISABLED)
        end)
    end
end

---A button of the prompt: what it chose is kept, and run once the prompt has closed.
local function Choose(wholeList)
    return SL.Guard(wholeList and "PickerList" or "PickerSearch", function(dialog)
        local target = dialog.entryList:GetTargetData()
        if target and target.addSearch and not wholeList then
            pending = { addSearch = target.addSearch }
        elseif target and target.entry then
            pending = wholeList and { listId = target.listId } or { entry = target.entry }
        end
    end)
end

---A's label on the row under the cursor: Search, or Add / Remove on the Browse tab's search.
local function PrimaryLabel(dialog)
    local target = dialog.entryList:GetTargetData()
    if target and target.addSearch then
        return SL.FindSearch(target.addSearch) and "Remove from List" or "Add to List"
    end
    return "Search"
end

---Whether the row under the cursor is an entry of a list (X and Triangle act on one).
local function OnEntry(dialog)
    local target = dialog.entryList:GetTargetData()
    return target ~= nil and target.entry ~= nil
end

---X's label on the row under the cursor: Resume List where a search of its list stopped short here.
local function ListLabel(dialog)
    local target = dialog.entryList:GetTargetData()
    local index, total = nil, nil
    if target and target.listId then
        index, total = SL.Search.Resumable(target.listId)
    end
    return index and SL.Fmt("Resume List (%d of %d)", index, total) or "Search List"
end

local ChooseActions = SL.Guard("PickerActions", function(dialog)
    local target = dialog.entryList:GetTargetData()
    if target and target.entry then
        pending = { actions = target.entry, listId = target.listId }
    end
end)

local ShowActions -- defined below; the picker's finishedCallback opens it

local function RegisterPicker()
    if dialogRegistered then
        return true
    end
    if not (rawget(_G, "ZO_Dialogs_RegisterCustomDialog") and rawget(_G, "GAMEPAD_DIALOGS")) then
        return false
    end
    local buttons = {
        { keybind = "DIALOG_NEGATIVE", text = GetString(SI_DIALOG_CANCEL) },
        { keybind = "DIALOG_PRIMARY", text = PrimaryLabel, callback = Choose(false) },
        { keybind = "DIALOG_SECONDARY", text = ListLabel, callback = Choose(true), visible = OnEntry },
    }
    -- On every entry's row; the dialog asks visible at every move.
    buttons[#buttons + 1] = { keybind = Trader.ACTIONS_KEY, text = "Actions", callback = ChooseActions, visible = OnEntry }
    ZO_Dialogs_RegisterCustomDialog(Trader.PICKER_DIALOG, {
        canQueue = true,
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
        setup = function(dialog) SL.SafeCall("PickerSetup", SetupPicker, dialog) end,
        title = { text = "Shopping Lists" },
        mainText = { text = "Search: this trader, for the item. Search List: every item and saved search of its list in turn, each page of each; stopped, it resumes where it left off. The first row puts the Browse tab's search on your active list. Actions: Remove from List, Add to Short List (a green star), and Search Plan or Search Furnishing on a furnishing or its plan. Back or L3 stops a search." },
        parametricList = {}, -- filled on setup
        -- Once the prompt has closed and the trader's screen has its buttons back: a search swaps
        -- the Browse tab's buttons for the results', which must not happen under the prompt.
        finishedCallback = SL.Guard("PickerFinished", function()
            local chosen = pending
            pending = nil
            if chosen and chosen.addSearch then
                ToggleSearch(chosen.addSearch)
            elseif chosen and chosen.entry then
                lastPicked = chosen.entry
                SL.Search.Pick(chosen.entry)
            elseif chosen and chosen.actions then
                lastPicked = chosen.actions
                ShowActions(chosen.actions, chosen.listId)
            elseif chosen then
                SL.Search.List(chosen.listId)
            end
        end),
        buttons = buttons,
    })
    dialogRegistered = true
    return true
end

-- ---------------------------------------------------------------- Actions on an entry

---What can be done to an entry, in the order the Actions prompt lists them: { action, text }.
local function ActionsFor(entry, listId)
    local out = {}
    local kind = not entry.query and SL.Search.CounterpartOf(entry.itemLink)
    if kind then
        out[#out + 1] = { action = "counterpart", text = COUNTERPART_LABELS[kind] }
    end
    local list = SL.Store.List(listId)
    out[#out + 1] = { action = "remove", text = SL.Fmt("Remove from %s", list and list.name or "the list") }
    -- Last, so each action there before keeps its place. A row of the Short List has it already.
    if listId ~= SL.SHORT_LIST_ID then
        out[#out + 1] = { action = "short list", text = SL.Store.IsShort(entry) and "Remove from Short List" or "Add to Short List" }
    end
    return out
end

local function SetupActions(dialog)
    local rows = dialog.info.parametricList
    ZO_ClearNumericallyIndexedTable(rows)
    local of = actionsOf
    if of then
        for index, row in ipairs(ActionsFor(of.entry, of.listId)) do
            local entryData = ZO_GamepadEntryData:New(row.text)
            entryData.action = row.action
            entryData.setup = ZO_SharedGamepadEntry_OnSetup
            rows[index] = { template = "ZO_GamepadMenuEntryTemplate", entryData = entryData }
        end
    end
    dialog:setupFunc()
end

---The entry beside one in its list (the next, else the one before): where the prompt's cursor
---goes once that entry is removed.
local function Neighbour(entry, listId)
    local list = SL.Store.List(listId)
    for index, other in ipairs(list and list.entries or {}) do
        if other == entry then
            return list.entries[index + 1] or list.entries[index - 1]
        end
    end
    return nil
end

---Take an entry off its list, told by an alert.
local function RemoveEntry(entry, listId)
    local list = SL.Store.List(listId)
    local listName = list and list.name or "the list"
    local removed
    if listId == SL.SHORT_LIST_ID then
        removed = not SL.Store.ToggleShort(entry)
    elseif entry.query then
        removed = SL.RemoveSearch(entry.queryId, listId)
    else
        removed = SL.RemoveItem(entry.itemLink, listId)
    end
    if removed then
        SL.Alert(SL.Fmt("%s taken off %s", entry.query and tostring(entry.label) or NameOf(entry.itemLink), listName))
    end
end

---Put an entry on the Short List, or take it off, told by an alert.
local function ToggleShort(entry)
    local isOn = SL.Store.ToggleShort(entry)
    SL.Alert(SL.Fmt(isOn and "%s put on the Short List" or "%s taken off the Short List", entry.query and tostring(entry.label) or NameOf(entry.itemLink)))
end

local function ReopenPicker()
    if (AnyListed() or CurrentSearch()) and RegisterPicker() then
        ZO_Dialogs_ShowGamepadDialog(Trader.PICKER_DIALOG, {})
    end
end

local function RegisterActions()
    if actionsRegistered then
        return true
    end
    ZO_Dialogs_RegisterCustomDialog(Trader.ACTIONS_DIALOG, {
        canQueue = true,
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
        setup = function(dialog) SL.SafeCall("ActionsSetup", SetupActions, dialog) end,
        title = { text = function() return actionsOf and (actionsOf.entry.query and tostring(actionsOf.entry.label) or NameOf(actionsOf.entry.itemLink)) or "Actions" end },
        parametricList = {}, -- filled on setup
        -- Once closed: the action picked runs; Back, or a removal, returns to the Shopping Lists prompt.
        finishedCallback = SL.Guard("ActionsFinished", function()
            local of, action = actionsOf, actionChosen
            actionsOf, actionChosen = nil, nil
            if not of then
                return
            end
            if action == "counterpart" then
                SL.Search.Counterpart(of.entry.itemLink)
                return
            elseif action == "remove" then
                lastPicked = Neighbour(of.entry, of.listId)
                RemoveEntry(of.entry, of.listId)
            elseif action == "short list" then
                ToggleShort(of.entry)
            end
            ReopenPicker()
        end),
        buttons = {
            { keybind = "DIALOG_NEGATIVE", text = GetString(SI_DIALOG_CANCEL) },
            { keybind = "DIALOG_PRIMARY", text = GetString(SI_GAMEPAD_SELECT_OPTION), callback = SL.Guard("ActionsSelect", function(dialog)
                local target = dialog.entryList:GetTargetData()
                actionChosen = target and target.action or nil
            end) },
        },
    })
    actionsRegistered = true
    return true
end

---Open the Actions prompt for an entry of a list.
ShowActions = function(entry, listId)
    if RegisterActions() then
        actionsOf, actionChosen = { entry = entry, listId = listId }, nil
        ZO_Dialogs_ShowGamepadDialog(Trader.ACTIONS_DIALOG, {})
    end
end

---L3: the prompt, or Stop Search while a search runs.
local function PressShoppingLists()
    if SL.Search.IsRunning() then
        SL.Search.Stop("stopped by the player")
        return
    end
    pending = nil
    if not AnyListed() and not CurrentSearch() then
        SL.Alert("your lists are empty: Add to List on a trader's search results puts an item on, and L3 after setting up a search puts that search on")
        return
    end
    if RegisterPicker() then
        ZO_Dialogs_ShowGamepadDialog(Trader.PICKER_DIALOG, {})
    end
end

local function ShoppingListsName()
    if not SL.Search.IsRunning() then
        return "Shopping Lists"
    end
    local index, total = SL.Search.Progress()
    return index and SL.Fmt("Stop Search (%d of %d)", index, total) or "Stop Search"
end

-- ---------------------------------------------------------------- Add to List on the results

local function SelectedListing()
    local results = rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS")
    local data = results and results.GetSelectedData and results:GetSelectedData()
    return data and data.itemLink and data or nil
end

local function ListButtonName()
    local data = SelectedListing()
    if data and SL.IsOnList(data.itemLink) then
        return "Remove from List"
    end
    return "Add to List"
end

---Add to List / Remove from List on the listing under the cursor. Never buys: only the item's
---link is read.
local function ToggleSelected()
    local data = SelectedListing()
    if not data then
        return
    end
    local name = NameOf(data.itemLink)
    if SL.IsOnList(data.itemLink) then
        SL.RemoveItem(data.itemLink)
        SL.Alert(SL.Fmt("%s taken off the list", name))
    else
        local added, reason = SL.AddItem(data.itemLink)
        SL.Alert(added and SL.Fmt("%s added to the list", name) or SL.Fmt("%s not added: %s", name, tostring(reason)))
    end
    Trader.Refresh()
end

-- ---------------------------------------------------------------- Add to List on the Search History

local function HistoryTarget()
    local history = rawget(_G, "GAMEPAD_TRADING_HOUSE_SEARCH_HISTORY")
    local list = history and history.itemList
    local data = list and list.GetTargetData and list:GetTargetData()
    local searchTable = data and data.searchTable
    if type(searchTable) == "table" and SL.StoreUtils.Narrows(searchTable) then
        return searchTable
    end
    return nil
end

local function HistoryButtonName()
    local searchTable = HistoryTarget()
    return searchTable and SL.FindSearch(searchTable) and "Remove from List" or "Add to List"
end

local function ToggleHistory()
    local searchTable = HistoryTarget()
    if not searchTable then
        return
    end
    ToggleSearch(searchTable)
    local history = rawget(_G, "GAMEPAD_TRADING_HOUSE_SEARCH_HISTORY")
    if history and history.keybindStripDescriptor and KEYBIND_STRIP:HasKeybindButtonGroup(history.keybindStripDescriptor) then
        KEYBIND_STRIP:UpdateKeybindButtonGroup(history.keybindStripDescriptor)
    end
end

-- ---------------------------------------------------------------- putting the buttons on

---Put the buttons on the trader's screens, once.
local function Hook()
    if hooked then
        return
    end
    local browse = rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE")
    local results = rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS")
    local browseGroup = type(browse) == "table" and browse.keybindStripDescriptor
    local resultsGroup = type(results) == "table" and results.keybindStripDescriptor
    if type(browseGroup) ~= "table" or type(resultsGroup) ~= "table" then
        Trader.state = "the trader's Browse tab or results are not there"
        return
    end
    hooked = true
    local notes = {}
    local function Put(group, candidates, label, descriptor)
        local keybind = FreeKey(group, candidates)
        if keybind then
            descriptor.keybind = keybind
            descriptor.alignment = KEYBIND_STRIP_ALIGN_LEFT
            Append(group, descriptor)
            notes[#notes + 1] = label .. " on " .. keybind
        else
            notes[#notes + 1] = "no free button for " .. label
        end
    end
    local shoppingLists = SL.Guard("ShoppingListsButton", PressShoppingLists)
    Put(browseGroup, Trader.BROWSE_KEYS, "Shopping Lists (Browse)", { name = ShoppingListsName, callback = shoppingLists })
    Put(resultsGroup, Trader.RESULTS_PICKER_KEYS, "Shopping Lists (results)", { name = ShoppingListsName, callback = shoppingLists })
    Put(resultsGroup, Trader.RESULTS_LIST_KEYS, "Add to List", {
        name = ListButtonName,
        visible = function() return SelectedListing() ~= nil end,
        callback = SL.Guard("ListButton", ToggleSelected),
    })
    local history = rawget(_G, "GAMEPAD_TRADING_HOUSE_SEARCH_HISTORY")
    local historyGroup = type(history) == "table" and history.keybindStripDescriptor
    if type(historyGroup) == "table" then
        Put(historyGroup, Trader.HISTORY_KEYS, "Add to List (Search History)", {
            name = HistoryButtonName,
            visible = function() return HistoryTarget() ~= nil end,
            callback = SL.Guard("HistoryButton", ToggleHistory),
        })
    else
        notes[#notes + 1] = "no Search History screen"
    end
    -- The player's Back on the results stops a search under way (the list's Deactivate, a parent
    -- class's method on the game's object).
    local owner = Owner(results, "Deactivate")
    if owner then
        SecurePostHook(owner, "Deactivate", function(list)
            if list == results then
                SL.SafeCall("OnResultsLeft", SL.Search.OnResultsLeft)
            end
        end)
    end
    Trader.state = table.concat(notes, "; ")
end

---Refresh the add-on's buttons where they are on the strip (their names change with the list and the search).
function Trader.Refresh()
    for _, name in ipairs({ "GAMEPAD_TRADING_HOUSE_BROWSE", "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS" }) do
        local screen = rawget(_G, name)
        local group = type(screen) == "table" and screen.keybindStripDescriptor
        if group and KEYBIND_STRIP:HasKeybindButtonGroup(group) then
            KEYBIND_STRIP:UpdateKeybindButtonGroup(group)
        end
    end
end

function Trader.Initialize()
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_OPEN_TRADING_HOUSE, SL.Guard("OnOpenTrader", Hook))
end

SL.Trader = Trader
