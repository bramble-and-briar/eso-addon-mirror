-- FurnishingCatalogShoppingActions.lua: the shopping lists, kept in the Shopping List add-on, and
-- their three dialogs.
--
-- The lists live in the Shopping List add-on (global ShoppingList, API 2: README.md "API" of that
-- add-on), so the catalog, Shopping List's own screen and trader prompt, and Guild Market show
-- one set of lists. This file is the catalog's one adapter to it: every read and change of a list
-- goes through here. The catalog reads the lists as ShoppingUtils.ListView tables, derived from the
-- add-on's lists and entries and kept until the add-on tells a change (its one change event).
--
-- The add-on is optional (## OptionalDependsOn): without it (or with a version older than API 2)
-- the catalog has no lists, and every shopping-list button says one line: install it.
--
-- Dialogs are stock gamepad dialogs, shaped after the game's own:
--   add to a list  - a parametric list of the lists, like the inventory's Actions dialog
--                    (GAMEPAD_INVENTORY_ACTIONS_DIALOG in ingamedialogs.lua); choosing a list
--                    that has the furnishing takes it off that list;
--   name a list    - one text field, like the outfit rename dialog (GAMEPAD_RENAME_OUFIT in
--                    outfit_selector_gamepad.lua);
--   delete a list  - a basic confirmation.
local FC = FurnishingCatalog
local ShoppingUtils = FC.ShoppingUtils
local BrowseUtils = FC.BrowseUtils
local ScanUtils = FC.ScanUtils

local Shopping = {}

Shopping.ADD_DIALOG = "FURNISHING_CATALOG_ADD_TO_LIST"
Shopping.NAME_DIALOG = "FURNISHING_CATALOG_NAME_LIST"
Shopping.DELETE_DIALOG = "FURNISHING_CATALOG_DELETE_LIST"
-- The Shopping List add-on's API number this file is written against.
Shopping.LIBRARY_API = 2
Shopping.UNAVAILABLE_TEXT = "Install the Shopping List add-on to keep shopping lists."

local dialogsRegistered = false
local NO_LISTS = {}
local lists = nil        -- the lists as the catalog sees them; nil until read, and again after each change
local listeners = {}     -- the catalog's own parts that redraw on a change

---The Shopping List add-on, when it is installed at API 2 or later.
---@return table|nil
function Shopping.Library()
    local library = rawget(_G, "ShoppingList")
    if type(library) == "table" and (tonumber(library.API) or 0) >= Shopping.LIBRARY_API then
        return library
    end
    return nil
end

---Whether the lists can be used; where not, the player is told what to install.
---@return boolean
function Shopping.Require()
    if Shopping.Library() then
        return true
    end
    Shopping.Notify(Shopping.UNAVAILABLE_TEXT)
    return false
end

---The link the catalog puts a furnishing on a list by: the game's own form for it, as its rows use.
---@param itemId integer
---@return string
function Shopping.LinkOf(itemId)
    return ScanUtils.Link(itemId, GetItemLinkDisplayQuality(ScanUtils.BareLink(itemId)) or 0)
end

---Every list, in the Shopping List add-on's order; empty without the add-on.
---@return FurnishingCatalogShoppingList[]
function Shopping.Lists()
    if lists then
        return lists
    end
    local library = Shopping.Library()
    if not library then
        return NO_LISTS
    end
    local read = {}
    for _, info in ipairs(library.GetLists()) do
        read[#read + 1] = ShoppingUtils.ListView(info, library.GetEntries(info.id), GetItemLinkItemId)
    end
    lists = read
    return lists
end

---@param listId integer|nil
---@return FurnishingCatalogShoppingList|nil
function Shopping.Find(listId)
    return ShoppingUtils.Find(Shopping.Lists(), listId)
end

---Call fn after every change of the lists, by this add-on or any other.
---@param fn fun()
function Shopping.OnChanged(fn)
    listeners[#listeners + 1] = fn
end

---The Shopping List add-on's change event: the lists read so far are stale.
local function OnLibraryChanged()
    lists = nil
    for _, fn in ipairs(listeners) do
        FC.SafeCall("ShoppingChanged", fn)
    end
end

---Tell the player something in the alert corner; chat if alerts are not there.
---@param text string
function Shopping.Notify(text)
    local alert = rawget(_G, "ZO_Alert")
    if not (alert and pcall(alert, UI_ALERT_CATEGORY_ALERT, nil, "<<1>>", text)) then
        FC.Chat(text)
    end
end

---Take every entry of a furnishing off a list, whatever link each was added by.
---@param library table
---@param listId integer
---@param itemId integer
local function RemoveEntries(library, listId, itemId)
    for _, entry in ipairs(library.GetEntries(listId)) do
        if GetItemLinkItemId(entry.itemLink) == itemId then
            library.RemoveItem(entry.itemLink, listId)
        end
    end
end

---Put an item on a list that lacks it, take it off a list that has it, and say which. The list
---becomes the active one, so it is offered first next time.
---@param list FurnishingCatalogShoppingList
---@param item FurnishingCatalogItem
---@return boolean listed the item is on the list now
function Shopping.ToggleItem(list, item)
    local library = Shopping.Library()
    local current = Shopping.Find(list.id)
    if not (library and current) then
        Shopping.Notify(library and ShoppingUtils.ReasonText(nil) or Shopping.UNAVAILABLE_TEXT)
        return false
    end
    local listed = ShoppingUtils.IndexOf(current, item.id) == nil
    if listed then
        local added, reason = library.AddItem(Shopping.LinkOf(item.id), current.id)
        if not added then
            FC.Log("shopping: Shopping List refused %d '%s' on list %d: %s", item.id, item.name, current.id, tostring(reason))
            Shopping.Notify(ShoppingUtils.ReasonText(nil))
            return false
        end
    else
        RemoveEntries(library, current.id, item.id)
    end
    library.SetActiveList(current.id)
    local after = Shopping.Find(current.id)
    Shopping.Notify(FC.Fmt(listed and "%s added to %s" or "%s removed from %s", item.name, current.name))
    FC.Log("shopping: %s %d '%s' %s list %d '%s' (%d on it)", listed and "added" or "removed", item.id, item.name, listed and "to" or "from", current.id, current.name, after and #after.items or 0)
    return listed
end

---Put a furnishing's plan on the active list (Shopping List's own "used last"), and say which.
---With no list at all, the Shopping List add-on makes one.
---@param item FurnishingCatalogItem a furnishing whose planLink is set
---@return boolean added
function Shopping.AddPlan(item)
    local library = Shopping.Library()
    if not (library and item.planLink) then
        Shopping.Notify(library and ShoppingUtils.ReasonText(nil) or Shopping.UNAVAILABLE_TEXT)
        return false
    end
    local added, reason = library.AddItem(item.planLink, nil)
    local list = Shopping.Find(library.GetActiveListId())
    local listName = list and list.name or "your list"
    if added then
        Shopping.Notify(FC.Fmt("Added to %s", listName))
    elseif reason == "already" then
        Shopping.Notify(FC.Fmt("Already on %s", listName))
    else
        Shopping.Notify(ShoppingUtils.ReasonText(nil))
    end
    FC.Log("shopping: plan %s of %d '%s' to list %s '%s': %s", tostring(item.planId), item.id, item.name, tostring(list and list.id), listName, tostring(reason))
    return added == true
end

---Take an item off a list and say so.
---@param list FurnishingCatalogShoppingList
---@param item FurnishingCatalogItem
function Shopping.RemoveItem(list, item)
    local library = Shopping.Library()
    if not library then
        Shopping.Notify(Shopping.UNAVAILABLE_TEXT)
        return
    end
    RemoveEntries(library, list.id, item.id)
    local after = Shopping.Find(list.id)
    Shopping.Notify(FC.Fmt("%s removed from %s", item.name, list.name))
    FC.Log("shopping: removed %d '%s' from list %d '%s' (%d on it)", item.id, item.name, list.id, list.name, after and #after.items or 0)
end

---Call one of the Shopping List add-on's functions, an error being a refusal.
---@return any result
---@return any reason
local function TryLibrary(fn, ...)
    local ok, result, reason = pcall(fn, ...)
    if not ok then
        return nil, "error: " .. tostring(result)
    end
    return result, reason
end

---Move the lists 1.8.1 and earlier kept (savedVars.shopping) into the Shopping List add-on. The
---add-on keeps a set of lists per megaserver and the old lists were the account's on every one,
---so each megaserver has its own record of what moved: savedVars.shoppingMoved[world][nameKey]
---holds the item ids of that list that are in the add-on (moved, or found there), or were let go.
---Only what is not in the record moves, so nothing moves twice and nothing the player has deleted
---or taken off in the add-on since comes back; a furnishing the add-on refused is tried again on
---the next load, alone; what 1.8.1 added, if the player went back to it, moves on the next load.
---A list goes into the add-on's list of the same name (NameKey) where there is one, else into a
---new one; a furnishing already on it is recorded, not added. A list that moved before and is no
---longer in the add-on was deleted or renamed by the player: what is left of it is let go. The
---record and the add-on's lists change in the same Lua call and are written by the same save, so
---they are lost together or kept together. The old store is only read. One log line says what
---moved, only where something did or was refused.
---@param library table the Shopping List add-on
function Shopping.MoveSavedLists(library)
    local savedVars = FC.state.savedVars
    local world = GetWorldName() or ""
    local allMoved = type(savedVars.shoppingMoved) == "table" and savedVars.shoppingMoved or {}
    -- true: the build of 2026-12-11 moved every list here; the lists as the player keeps them
    -- since stand, so nothing moves again.
    if allMoved[world] == true then
        return
    end
    local moved = type(allMoved[world]) == "table" and allMoved[world] or {}
    local left = ShoppingUtils.MoveLeft(ShoppingUtils.MovePlan(savedVars.shopping), moved)
    if #left == 0 then
        return
    end
    savedVars.shoppingMoved = allMoved
    allMoved[world] = moved
    local made, joined, gone, notMoved = {}, {}, {}, {}
    local numAdded, numThere = 0, 0
    for _, old in ipairs(left) do
        local target = ShoppingUtils.FindByName(Shopping.Lists(), old.name)
        local listId = target and target.id
        if listId then
            joined[#joined + 1] = old.name
        elseif old.movedBefore then
            gone[#gone + 1] = old.name
            for _, itemId in ipairs(old.items) do
                moved[old.key][itemId] = true
            end
        else
            local reason
            listId, reason = TryLibrary(library.CreateList, old.name)
            if listId then
                made[#made + 1] = old.name
            else
                notMoved[#notMoved + 1] = FC.Fmt("list '%s' (%s)", old.name, tostring(reason))
            end
        end
        if listId then
            local done = moved[old.key] or {}
            moved[old.key] = done
            -- The list's furnishings, read once; each added one joins them.
            local have = {}
            local current = Shopping.Find(listId)
            for _, itemId in ipairs(current and current.items or {}) do
                have[itemId] = true
            end
            for _, itemId in ipairs(old.items) do
                if have[itemId] then
                    numThere = numThere + 1
                    done[itemId] = true
                else
                    local added, reason = TryLibrary(function() return library.AddItem(Shopping.LinkOf(itemId), listId) end)
                    if added then
                        numAdded = numAdded + 1
                        have[itemId] = true
                        done[itemId] = true
                    else
                        notMoved[#notMoved + 1] = FC.Fmt("%d on '%s' (%s)", itemId, old.name, tostring(reason))
                    end
                end
            end
        end
    end
    FC.Log("shopping: moved the catalog's %d list(s) into Shopping List on %s: %d furnishing(s) added, %d already there; lists made: %s; joined to a list of that name: %s; %s%s",
        #left, world, numAdded, numThere, #made > 0 and table.concat(made, ", ") or "none", #joined > 0 and table.concat(joined, ", ") or "none",
        #gone > 0 and ("left out, their list is no longer in Shopping List: " .. table.concat(gone, ", ") .. "; ") or "",
        #notMoved == 0 and "done (the catalog's own copy is kept)" or ("not moved, tried again next load: " .. table.concat(notMoved, ", ")))
end

---Subscribe to the Shopping List add-on's change event and move the old lists into it. Called
---once, as the catalog loads (after the Shopping List add-on has loaded its lists).
function Shopping.Initialize()
    local library = Shopping.Library()
    if not library then
        FC.Log("shopping: the Shopping List add-on is not installed (or older than API %d): no lists", Shopping.LIBRARY_API)
        return
    end
    library.RegisterCallback(library.EVENT_CHANGED, OnLibraryChanged)
    lists = nil
    Shopping.MoveSavedLists(library)
    FC.Log("shopping: kept in Shopping List %s, %d list(s)", tostring(library.version), #Shopping.Lists())
end

---@return string
function Shopping.StateText()
    if not Shopping.Library() then
        return "the Shopping List add-on is not installed"
    end
    local all = Shopping.Lists()
    return FC.Fmt("%d, holding %d furnishing(s), kept in Shopping List", #all, ShoppingUtils.NumListed(all))
end

-- ---------------------------------------------------------------- dialogs

local function RegisterAddDialog()
    local function Setup(dialog, data)
        local parametricList = dialog.info.parametricList
        ZO_ClearNumericallyIndexedTable(parametricList)
        for _, list in ipairs(ShoppingUtils.OfferOrder(Shopping.Lists())) do
            local label = BrowseUtils.CountLabel(list.name, #list.items)
            if ShoppingUtils.IndexOf(list, data.item.id) then
                label = label .. "  (has it)"
            end
            local entryData = ZO_GamepadEntryData:New(label)
            entryData.shoppingList = list
            entryData.setup = ZO_SharedGamepadEntry_OnSetup
            table.insert(parametricList, { template = "ZO_GamepadItemEntryTemplate", entryData = entryData })
        end
        local newEntry = ZO_GamepadEntryData:New("New List")
        newEntry.newShoppingList = true
        newEntry.setup = ZO_SharedGamepadEntry_OnSetup
        table.insert(parametricList, { template = "ZO_GamepadItemEntryTemplate", entryData = newEntry })
        dialog:setupFunc()
    end

    ZO_Dialogs_RegisterCustomDialog(Shopping.ADD_DIALOG,
    {
        canQueue = true,
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
        setup = function(dialog, data) FC.SafeCall("AddDialogSetup", Setup, dialog, data) end,
        title = { text = "Add to List" },
        mainText = { text = function(dialog) return dialog.data and dialog.data.item and dialog.data.item.name or "" end },
        parametricList = {}, -- filled on setup
        buttons =
        {
            {
                keybind = "DIALOG_NEGATIVE",
                text = GetString(SI_DIALOG_CANCEL),
            },
            {
                keybind = "DIALOG_PRIMARY",
                -- On a list that has the furnishing, choosing it takes the furnishing off.
                text = function(dialog)
                    local data = dialog.data
                    local target = dialog.entryList:GetTargetData()
                    if data and target and target.shoppingList and ShoppingUtils.IndexOf(target.shoppingList, data.item.id) then
                        return "Remove"
                    end
                    return GetString(SI_GAMEPAD_SELECT_OPTION)
                end,
                callback = FC.Guard("AddDialogSelect", function(dialog)
                    local data = dialog.data
                    local target = dialog.entryList:GetTargetData()
                    if not (data and target) then
                        return
                    end
                    if target.newShoppingList then
                        -- Name the new list first; the item goes onto it once it exists.
                        Shopping.ShowNameDialog({ item = data.item, onDone = data.onDone })
                    elseif target.shoppingList then
                        Shopping.ToggleItem(target.shoppingList, data.item)
                        if data.onDone then
                            data.onDone()
                        end
                    end
                end),
            },
        },
    })
end

local function RegisterNameDialog()
    local parametricDialog = ZO_GenericGamepadDialog_GetControl(GAMEPAD_DIALOGS.PARAMETRIC)

    local function Save(dialog)
        local data = dialog.data
        local library = Shopping.Library()
        if not library then
            Shopping.Notify(Shopping.UNAVAILABLE_TEXT)
            return
        end
        local all = Shopping.Lists()
        local clean, reason, listId
        if data.list then
            clean, reason = ShoppingUtils.ValidateName(all, data.name, data.list.id)
            if clean and library.RenameList(data.list.id, clean) then
                listId = data.list.id
            end
        elseif #all >= ShoppingUtils.MAX_LISTS then
            reason = "full"
        else
            clean, reason = ShoppingUtils.ValidateName(all, data.name, nil)
            if clean then
                listId = library.CreateList(clean)
            end
        end
        local list = listId and Shopping.Find(listId)
        if not list then
            -- The dialog stays open (blockDialogReleaseOnPress) so the name can be changed.
            Shopping.Notify(ShoppingUtils.ReasonText(reason))
            return
        end
        FC.Log("shopping: list %d %s '%s'", list.id, data.list and "renamed to" or "created as", list.name)
        ZO_Dialogs_ReleaseDialogOnButtonPress(Shopping.NAME_DIALOG)
        if data.item then
            Shopping.ToggleItem(list, data.item)
        end
        if data.onDone then
            data.onDone(list)
        end
    end

    ZO_Dialogs_RegisterCustomDialog(Shopping.NAME_DIALOG,
    {
        canQueue = true,
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
        setup = function(dialog) dialog:setupFunc() end,
        title = { text = function(dialog) return dialog.data and dialog.data.list and "Rename List" or "New List" end },
        mainText = { text = FC.Fmt("Up to %d characters.", ShoppingUtils.MAX_NAME_LENGTH) },
        parametricList =
        {
            {
                template = "ZO_Gamepad_GenericDialog_Parametric_TextFieldItem",
                templateData =
                {
                    nameField = true,
                    textChangedCallback = function(control)
                        if parametricDialog.data then
                            parametricDialog.data.name = control:GetText()
                        end
                    end,
                    setup = function(control, data, selected, reselectingDuringRebuild, enabled, active)
                        control.editBoxControl.textChangedCallback = data.textChangedCallback
                        control.editBoxControl:SetMaxInputChars(ShoppingUtils.MAX_NAME_LENGTH)
                        data.control = control
                        if parametricDialog.data then
                            control.editBoxControl:SetText(parametricDialog.data.name or "")
                        end
                    end,
                    narrationText = rawget(_G, "ZO_GetDefaultParametricListEditBoxNarrationText"),
                },
            },
        },
        blockDialogReleaseOnPress = true,
        buttons =
        {
            {
                keybind = "DIALOG_PRIMARY",
                text = SI_GAMEPAD_SELECT_OPTION,
                callback = FC.Guard("NameDialogEdit", function(dialog)
                    local target = dialog.entryList:GetTargetData()
                    if target and target.control then
                        target.control.editBoxControl:TakeFocus()
                    end
                end),
            },
            {
                keybind = "DIALOG_SECONDARY",
                text = "Save",
                callback = FC.Guard("NameDialogSave", Save),
                clickSound = SOUNDS.DIALOG_ACCEPT,
            },
            {
                keybind = "DIALOG_NEGATIVE",
                text = SI_DIALOG_CANCEL,
                callback = function()
                    ZO_Dialogs_ReleaseDialogOnButtonPress(Shopping.NAME_DIALOG)
                end,
            },
        },
    })
end

local function RegisterDeleteDialog()
    ZO_Dialogs_RegisterCustomDialog(Shopping.DELETE_DIALOG,
    {
        canQueue = true,
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = "Delete List" },
        mainText =
        {
            text = function(dialog)
                local list = dialog.data and dialog.data.list
                if not list then
                    return ""
                end
                return FC.Fmt("Delete \"%s\" and the %d furnishing(s) on it?", list.name, #list.items)
            end,
        },
        buttons =
        {
            {
                keybind = "DIALOG_PRIMARY",
                text = SI_DIALOG_ACCEPT,
                callback = FC.Guard("DeleteDialogAccept", function(dialog)
                    local data = dialog.data
                    local library = Shopping.Library()
                    if not (library and library.DeleteList(data.list.id)) then
                        Shopping.Notify(library and ShoppingUtils.ReasonText(nil) or Shopping.UNAVAILABLE_TEXT)
                        return
                    end
                    FC.Log("shopping: list %d '%s' deleted", data.list.id, data.list.name)
                    if data.onDone then
                        data.onDone()
                    end
                end),
            },
            {
                keybind = "DIALOG_NEGATIVE",
                text = SI_DIALOG_CANCEL,
            },
        },
    })
end

---Register the dialogs, once. Called when the catalog screen is created.
---@return boolean registered
function Shopping.RegisterDialogs()
    if dialogsRegistered then
        return true
    end
    if not (rawget(_G, "ZO_Dialogs_RegisterCustomDialog") and rawget(_G, "GAMEPAD_DIALOGS")) then
        FC.Log("shopping: the gamepad dialog system is not there; lists cannot be edited")
        return false
    end
    RegisterAddDialog()
    RegisterNameDialog()
    RegisterDeleteDialog()
    dialogsRegistered = true
    return true
end

---Ask which list an item goes onto; choosing a list that has it takes it off that list.
---@param item FurnishingCatalogItem
---@param onDone fun()|nil called after the item was put on a list or taken off one
function Shopping.ShowAddDialog(item, onDone)
    if Shopping.Require() and Shopping.RegisterDialogs() then
        ZO_Dialogs_ShowGamepadDialog(Shopping.ADD_DIALOG, { item = item, onDone = onDone })
    end
end

---Ask for a list name: a new list, or a new name for options.list.
---@param options { list: FurnishingCatalogShoppingList|nil, item: FurnishingCatalogItem|nil, onDone: fun(list: FurnishingCatalogShoppingList)|nil }
function Shopping.ShowNameDialog(options)
    if Shopping.RegisterDialogs() then
        ZO_Dialogs_ShowGamepadDialog(Shopping.NAME_DIALOG, { list = options.list, item = options.item, onDone = options.onDone, name = options.list and options.list.name or "" })
    end
end

---Ask before deleting a list.
---@param list FurnishingCatalogShoppingList
---@param onDone fun()|nil called after the list was deleted
function Shopping.ShowDeleteDialog(list, onDone)
    if Shopping.RegisterDialogs() then
        ZO_Dialogs_ShowGamepadDialog(Shopping.DELETE_DIALOG, { list = list, onDone = onDone })
    end
end

FC.Shopping = Shopping
