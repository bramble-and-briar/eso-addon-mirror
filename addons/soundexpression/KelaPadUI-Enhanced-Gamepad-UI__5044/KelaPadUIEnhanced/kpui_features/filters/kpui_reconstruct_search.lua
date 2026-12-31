local KelaPadUI = KelaPadUI

-- Set-name search for the gamepad reconstruction and item-set collection books.
-- Each book owns its query and uses its existing pieceFilters pipeline.
local DIALOG_NAME = "KELA_RECONSTRUCT_SEARCH"
local reconstructState = { text = "", needle = "" }
local collectionsState = { text = "", needle = "" }
-- The search state of each book, by the book object, for the one class hook below.
local statesByBook = {}
local pieceFilterHooked = false
local dialogRegistered = false
local retryRegistered = false
local RETRY_EVENT_NAME = "KelaPadUI_GamepadFilters"

local function MatchesSetName(state, piece)
    if state.needle == "" then
        return true
    end
    local collection = piece and piece.GetItemSetCollectionData and piece:GetItemSetCollectionData()
    local name = collection and collection.GetFormattedName and collection:GetFormattedName()
    return type(name) == "string" and zo_plainstrfind(zo_strlower(name), state.needle) and true or false
end

-- A search can remove the current category.  Return to the category list
-- before its asynchronous refresh so core never rebuilds a missing parent.
local function ReturnToCategories(screen)
    if screen.gridListPanelList and screen.gridListPanelList:IsActive() then
        screen:ExitGridList()
    end
    if screen.categoryListDescriptor then
        screen:ShowListDescriptor(screen.categoryListDescriptor)
    end
end

local function ApplySearch(state, text)
    local screen = state.screen
    if not screen or not screen.RefreshFilters then
        return
    end
    text = text or ""
    if text == state.text then
        return
    end

    ReturnToCategories(screen)
    state.text = text
    state.needle = zo_strlower(text)
    screen:RefreshFilters()
end

local function RegisterSearchDialog()
    local refreshScheduled = false
    local function QueueSearch(state, text)
        state.pendingText = text
        if refreshScheduled then return end
        refreshScheduled = true
        zo_callLater(function()
            refreshScheduled = false
            if state.screen:GetFragment():IsShowing() then
                ApplySearch(state, state.pendingText)
            end
        end, 0)
    end

    KelaPadUI.RegisterFilterDialog(DIALOG_NAME, KELA_RECONSTRUCT_SEARCH_TITLE, function(rows, dialog)
        local state = dialog.data.state
        local manager = ITEM_SET_COLLECTIONS_DATA_MANAGER
        table.insert(rows, KelaPadUI.FilterSearchRow(KELA_RECONSTRUCT_SEARCH_HINT,
            function() return dialog.data.text end,
            function(data, text)
                data.text = text
                QueueSearch(state, text)
            end))
        table.insert(rows, KelaPadUI.FilterCheckboxRow(GetString(KELA_SET_FILTER_SHOW_LOCKED), GetString(KELA_SET_FILTER_BASE_HEADER),
            function() return manager:GetShowLocked() end,
            function(checked)
                ReturnToCategories(state.screen)
                manager:SetShowLocked(checked)
            end))
        local function AddEquipment(filterTypes, header)
            for index, filterType in ipairs(filterTypes) do
                table.insert(rows, KelaPadUI.FilterCheckboxRow(GetString("SI_EQUIPMENTFILTERTYPE", filterType),
                    index == 1 and GetString(header) or nil,
                    function()
                        return ZO_IsElementInNumericallyIndexedTable(manager:GetEquipmentFilterTypes(), filterType)
                    end,
                    function(checked)
                        local selected = {}
                        for _, current in ipairs(manager:GetEquipmentFilterTypes()) do
                            if current ~= filterType then selected[#selected + 1] = current end
                        end
                        if checked then selected[#selected + 1] = filterType end
                        ReturnToCategories(state.screen)
                        manager:SetEquipmentFilterTypes(selected)
                    end))
            end
        end
        AddEquipment(ZO_ItemSetCollectionsDataManager.GetApparelFilterTypes(), KELA_SET_FILTER_APPAREL)
        AddEquipment(ZO_ItemSetCollectionsDataManager.GetWeaponFilterTypes(), KELA_SET_FILTER_WEAPONS)
        table.insert(rows, KelaPadUI.FilterClearRow(KELA_RECONSTRUCT_SEARCH_CLEAR, function(data)
            data.text = ""
            QueueSearch(state, "")
            ReturnToCategories(state.screen)
            manager:SetShowLocked(true)
            manager:SetEquipmentFilterTypes({})
        end))
    end)
end

local function InitializeBook(state, screen, scene)
    if state.screen then
        return true
    end
    if not screen or not scene or not screen.RefreshPieceFilters
        or not screen.categoryKeybindStripDescriptor or not screen.subcategoryKeybindStripDescriptor
        or not screen.gridKeybindStripDescriptor then
        return false
    end
    state.screen = screen
    if not dialogRegistered then
        RegisterSearchDialog()
        dialogRegistered = true
    end

    -- RefreshPieceFilters is defined once, on the class both books share (ZO_ItemSetsBook_Shared,
    -- global in the base game), so it is hooked on the class, once, and picks the book's own state.
    statesByBook[screen] = state
    if not pieceFilterHooked then
        pieceFilterHooked = true
        SecurePostHook(ZO_ItemSetsBook_Shared, "RefreshPieceFilters", function(book)
            local bookState = statesByBook[book]
            if bookState and bookState.needle ~= "" then
                table.insert(book.pieceFilters, function(piece) return MatchesSetName(bookState, piece) end)
            end
        end)
    end

    local searchKeybind =
    {
        name = function()
            if state.text ~= "" then
                return zo_strformat(GetString(KELA_RECONSTRUCT_SEARCH_ACTIVE), state.text)
            end
            return GetString(KELA_RECONSTRUCT_SEARCH_TITLE)
        end,
        keybind = KelaPadUI.Const.GamepadFilterKeybind,
        callback = function()
            ZO_Dialogs_ShowGamepadDialog(DIALOG_NAME, { text = state.text, state = state })
        end,
    }
    table.insert(screen.categoryKeybindStripDescriptor, searchKeybind)
    table.insert(screen.subcategoryKeybindStripDescriptor, searchKeybind)
    table.insert(screen.gridKeybindStripDescriptor, searchKeybind)

    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_HIDING and state.text ~= "" then
            state.text = ""
            state.needle = ""
            screen:RefreshFilters()
        end
    end)
    return true
end

function KelaPadUI.SetupMenuFilters()
    local reconstructReady = InitializeBook(reconstructState, ZO_RETRAIT_STATION_RECONSTRUCT_GAMEPAD, GAMEPAD_RECONSTRUCT_SCENE)
    local collectionsReady = InitializeBook(collectionsState, GAMEPAD_ITEM_SETS_BOOK, GAMEPAD_ITEM_SETS_BOOK_SCENE)
    if reconstructReady and collectionsReady then
        if retryRegistered then
            EVENT_MANAGER:UnregisterForEvent(RETRY_EVENT_NAME, EVENT_PLAYER_ACTIVATED)
            EVENT_MANAGER:UnregisterForEvent(RETRY_EVENT_NAME, EVENT_RETRAIT_STATION_INTERACT_START)
            retryRegistered = false
        end
    elseif not retryRegistered then
        -- Retry when entering the world or a station if a core screen was not
        -- created yet at add-on load.  Each book is installed only once.
        retryRegistered = true
        local function RetrySetup()
            zo_callLater(KelaPadUI.SetupMenuFilters, 0)
        end
        EVENT_MANAGER:RegisterForEvent(RETRY_EVENT_NAME, EVENT_PLAYER_ACTIVATED, RetrySetup)
        EVENT_MANAGER:RegisterForEvent(RETRY_EVENT_NAME, EVENT_RETRAIT_STATION_INTERACT_START, RetrySetup)
    end
end
