local ADDON_NAME = "HoverPreview"
local PREVIEW_KEYBIND = "UI_SHORTCUT_QUINARY"
local GAMEPAD_PREVIEW_KEYBIND = "UI_SHORTCUT_QUATERNARY"
local UNLOAD_UPDATE = ADDON_NAME .. "Unload"
local CURSOR_UPDATE = ADDON_NAME .. "Cursor"
local STICK_UPDATE = ADDON_NAME .. "Stick"
local MOUSE_UP_EVENT = ADDON_NAME .. "MouseUp"
local UI_CHANGE_EVENT = ADDON_NAME .. "InputMode"
local LOAD_REFRESH_MS = 100
local CURSOR_REFRESH_MS = 50
local STICK_REFRESH_MS = 50
local STICK_THRESHOLD = 0.02
local GAMEPAD_LOAD_SETTLE_S = 0.02
local GAMEPAD_LOAD_TIMEOUT_S = 0.2

local loadedTile
local hoveredTile
local spinPendingTile
local spinning = false
local mouseUpWatching = false

local hoveredOutfitControl
local outfitHoveredData
local outfitBookLoaded
local outfitLoadedOriginalOnUpdate
local outfitSpinPending
local outfitSpinHeld = false
local outfitSpinReassert = false
local outfitExitPending
local gamepadOutfitPreviewing = false

local gamepadPreviewCallback
local gamepadTargetData
local gamepadTargetSince = 0
local gamepadPreviewedId
local gamepadLoadedList
local gamepadLoadedAt = 0
local stickSpinning = false
local stickUpdateActive = false

local gamepadOutfitPreviewCallback
local gamepadOutfitLoadedDescriptor
local gamepadOutfitOriginalEnabled
local gamepadOutfitLoadedAt = 0
local gamepadOutfitPreviewedData
local gamepadOutfitOwnPreview = false
local gamepadOutfitSelectionHook
local gamepadOutfitSelectionOriginal
local gamepadOutfitRefreshHook
local gamepadOutfitRefreshOriginal

local function Unload()
    if loadedTile then
        loadedTile.OnUpdate = nil
        loadedTile = nil
    end
    EVENT_MANAGER:UnregisterForUpdate(UNLOAD_UPDATE)
end

local function FindDescriptorCallback(descriptors, keybind, name)
    for index = 1, #descriptors do
        local descriptor = descriptors[index]
        if type(descriptor.callback) == "function"
            and (descriptor.keybind == keybind or (name and descriptor.name == name)) then
            return descriptor.callback
        end
    end
end

local function GetPreviewCallback(tile)
    return FindDescriptorCallback(tile.keybindStripDescriptor, PREVIEW_KEYBIND, GetString(SI_COLLECTIBLE_ACTION_PREVIEW))
end

local function CanSpinTile(tile)
    -- categories that show the utility wheel are left alone
    if not tile or tile.utilityWheel then
        return false
    end

    local collectibleData = tile.collectibleData
    if not collectibleData then
        return false
    end
    if not ITEM_PREVIEW_KEYBOARD:IsCurrentlyPreviewing(ZO_ITEM_PREVIEW_COLLECTIBLE, collectibleData:GetId()) then
        return false
    end
    return GetCursorContentType() == MOUSE_CONTENT_EMPTY and CanSpinPreviewCharacter()
end

local function StartSpin(tile)
    if spinning or not CanSpinTile(tile) then
        return
    end
    spinPendingTile = nil
    spinning = true
    BeginItemPreviewSpin()
end

local function CanSpinOutfitStyle()
    local data = outfitHoveredData
    if not data or ZO_RestyleCanApplyChanges() or not IsCharacterPreviewingAvailable() then
        return false
    end
    if not ZO_OUTFIT_STYLES_PANEL_KEYBOARD:IsPreviewingOutfitStyle(data) then
        return false
    end
    return GetCursorContentType() == MOUSE_CONTENT_EMPTY and CanSpinPreviewCharacter()
end

local function StartOutfitSpin()
    if spinning or not CanSpinOutfitStyle() then
        return
    end
    spinning = true
    BeginItemPreviewSpin()
    outfitSpinReassert = true
end

local function UpdateCursor()
    if spinPendingTile and CanSpinTile(spinPendingTile) then
        StartSpin(spinPendingTile)
    end
    local canSpinOutfit = CanSpinOutfitStyle()
    local startedNow = false
    if outfitSpinPending and canSpinOutfit then
        outfitSpinPending = false
        StartOutfitSpin()
        startedNow = spinning
    end

    if not startedNow and outfitSpinReassert and spinning and outfitSpinHeld and canSpinOutfit then
        outfitSpinReassert = false
        BeginItemPreviewSpin()
    end
    local rotatable = spinning
        or (hoveredTile and hoveredTile:IsMousedOver() and CanSpinTile(hoveredTile))
        or (hoveredOutfitControl and (outfitSpinHeld or CanSpinOutfitStyle()))
    if rotatable then
        WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_ROTATE)
    elseif WINDOW_MANAGER:GetMouseCursor() == MOUSE_CURSOR_ROTATE then
        WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE)
    end
end

local function SetCursorUpdateActive(active)
    if active then
        EVENT_MANAGER:RegisterForUpdate(CURSOR_UPDATE, CURSOR_REFRESH_MS, UpdateCursor)
    else
        EVENT_MANAGER:UnregisterForUpdate(CURSOR_UPDATE)
    end
end

local function StopSpin()
    spinPendingTile = nil
    outfitSpinPending = nil
    outfitSpinReassert = false
    if not spinning then
        return
    end
    spinning = false
    EndItemPreviewSpin()
    UpdateCursor()
    if not hoveredTile and not hoveredOutfitControl then
        SetCursorUpdateActive(false)
    end
end

local function StopWatchingMouseUp()
    if not mouseUpWatching then
        return
    end
    mouseUpWatching = false
    EVENT_MANAGER:UnregisterForEvent(MOUSE_UP_EVENT, EVENT_GLOBAL_MOUSE_UP)
end

local function ResetOutfitHover()
    hoveredOutfitControl = nil
    outfitHoveredData = nil
end

local function UnloadOutfitPreview()
    if outfitBookLoaded then
        outfitBookLoaded.OnUpdate = outfitLoadedOriginalOnUpdate
        outfitBookLoaded = nil
        outfitLoadedOriginalOnUpdate = nil
    end
end

local function ClearOutfitHoverPreview()
    local data = outfitHoveredData
    outfitSpinHeld = false
    outfitExitPending = nil
    ResetOutfitHover()
    UnloadOutfitPreview()
    StopWatchingMouseUp()
    StopSpin()

    if not hoveredTile and not spinning then
        SetCursorUpdateActive(false)
    end
    UpdateCursor()
    if data and ZO_OUTFIT_STYLES_PANEL_KEYBOARD:IsPreviewingOutfitStyle(data) then
        ZO_OUTFIT_STYLES_PANEL_KEYBOARD:TogglePreviewOutfitStyle(data)
    end
end

local function EndSpin()
    StopWatchingMouseUp()
    outfitSpinHeld = false
    StopSpin()
    local pendingExit = outfitExitPending
    outfitExitPending = nil
    if pendingExit then
        ClearOutfitHoverPreview()
    end
end

local function OnGlobalMouseUp(_, button)
    if 
    -- IsCurrentlyPreviewing() and 
    button == MOUSE_BUTTON_INDEX_LEFT then
        EndSpin()
    end
end

local function WatchMouseUp()
    if mouseUpWatching then
        return
    end
    mouseUpWatching = true
    EVENT_MANAGER:RegisterForEvent(MOUSE_UP_EVENT, EVENT_GLOBAL_MOUSE_UP, OnGlobalMouseUp)
end

local function HookTileMouse(tile)
    local control = tile.control
    if not control or control.collectiblesHoverPreviewHooked then
        return
    end
    control.collectiblesHoverPreviewHooked = true

    ZO_PreHookHandler(control, "OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            -- the preview may still be loading, so retry until it can spin
            spinPendingTile = tile
            WatchMouseUp()
            StartSpin(tile)
            if spinning then
                UpdateCursor()
            end
            SetCursorUpdateActive(true)
        end
    end)
end

local function OnCollectibleTileFocusChanged(tile, isFocused)
    if not tile.collectibleData then
        return
    end
    if tile.utilityWheel then
        return
    end

    if not isFocused then
        if spinPendingTile == tile then
            spinPendingTile = nil
            if not spinning then
                StopWatchingMouseUp()
            end
        end
        if loadedTile == tile then
            Unload()
        end
        if hoveredTile == tile then
            hoveredTile = nil
            if not spinning and not hoveredOutfitControl then
                SetCursorUpdateActive(false)
                UpdateCursor()
            end
        end
        return
    end

    if not IsCharacterPreviewingAvailable() or not tile:CanPreview() then
        return
    end

    local collectibleId = tile.collectibleData:GetId()
    if ITEM_PREVIEW_KEYBOARD:IsCurrentlyPreviewing(ZO_ITEM_PREVIEW_COLLECTIBLE, collectibleId) then
        return
    end
    local previewCallback = GetPreviewCallback(tile)
    if not previewCallback then
        return
    end

    hoveredTile = tile
    SetCursorUpdateActive(true)
    UpdateCursor()
    HookTileMouse(tile)

    if loadedTile then
        Unload()
    end

    loadedTile = tile
    tile.OnUpdate = previewCallback
    EVENT_MANAGER:RegisterForUpdate(UNLOAD_UPDATE, LOAD_REFRESH_MS, Unload, true)
end

local function IsUtilityWheelOpen(book)
    if book and book.pendingUtilityWheelCollectibleData then
        return true
    end
    return GAMEPAD_ACCESSIBLE_ASSIGNABLE_UTILITY_WHEEL_SCENE:IsShowing()
end

local function GetGamepadTargetData(book)
    if not book.currentList then
        return
    end
    return book:GetCurrentTargetData()
end

local function RestoreGamepadUpdate()
    if gamepadLoadedList then
        gamepadLoadedList.OnUpdate = nil
        gamepadLoadedList = nil
    end
end

local function LoadGamepadPreview(book, collectibleId)
    local currentList = book.currentList
    local list = currentList and currentList.list
    if not list then
        return
    end

    if not gamepadPreviewCallback then
        gamepadPreviewCallback = FindDescriptorCallback(book.collectionKeybindStripDescriptor,
            GAMEPAD_PREVIEW_KEYBIND, GetString(SI_COLLECTIBLE_ACTION_PREVIEW))
    end
    if not gamepadPreviewCallback then
        return
    end

    gamepadLoadedList = list
    gamepadLoadedAt = GetFrameTimeSeconds()
    gamepadPreviewedId = collectibleId
    list.OnUpdate = gamepadPreviewCallback
end

local function UnloadGamepadOutfitPreview()
    if gamepadOutfitLoadedDescriptor then
        if gamepadOutfitLoadedDescriptor.enabled == gamepadOutfitPreviewCallback then
            gamepadOutfitLoadedDescriptor.enabled = gamepadOutfitOriginalEnabled
        end
        gamepadOutfitLoadedDescriptor = nil
        gamepadOutfitOriginalEnabled = nil
    end
    if gamepadOutfitRefreshHook then
        if ApplyChangesToPreviewCollectionShown == gamepadOutfitRefreshHook then
            ApplyChangesToPreviewCollectionShown = gamepadOutfitRefreshOriginal
        end
        gamepadOutfitRefreshHook = nil
        gamepadOutfitRefreshOriginal = nil
    end
end

local function UpdateGamepadOutfitPreviewing()
    local book = GAMEPAD_COLLECTIONS_BOOK
    gamepadOutfitPreviewing = book ~= nil and book:HasAnyCurrentSlotPreviews()
end

local function SetStickSpin(active)
    if active == stickSpinning then
        return
    end
    stickSpinning = active
    if active then
        BeginItemPreviewSpin()
    else
        EndItemPreviewSpin()
    end
end

local function UpdateGamepad()
    local book = GAMEPAD_COLLECTIONS_BOOK
    if not GAMEPAD_COLLECTIONS_BOOK_SCENE:IsShowing() then
        RestoreGamepadUpdate()
        SetStickSpin(false)
        return
    end

    local now = GetFrameTimeSeconds()
    if gamepadLoadedList and now - gamepadLoadedAt >= GAMEPAD_LOAD_TIMEOUT_S then
        RestoreGamepadUpdate()
    end
    if gamepadOutfitLoadedDescriptor and now - gamepadOutfitLoadedAt >= GAMEPAD_LOAD_TIMEOUT_S then
        UnloadGamepadOutfitPreview()
    end

    local targetData = GetGamepadTargetData(book)
    if targetData ~= gamepadTargetData then
        gamepadTargetData = targetData
        gamepadTargetSince = now
        gamepadPreviewedId = nil
    end

    local wheelOpen = IsUtilityWheelOpen(book)
    UpdateGamepadOutfitPreviewing()
    local isOutfitStyles = book.currentCategoryData and book.currentCategoryData:IsOutfitStylesCategory()
    if not isOutfitStyles and not wheelOpen and not gamepadLoadedList and targetData
        and now - gamepadTargetSince >= GAMEPAD_LOAD_SETTLE_S
        and IsCharacterPreviewingAvailable() and book:CanPreview(targetData) then
        local collectibleId = targetData:GetId()
        if collectibleId ~= gamepadPreviewedId
            and not ITEM_PREVIEW_GAMEPAD:IsCurrentlyPreviewing(ZO_ITEM_PREVIEW_COLLECTIBLE, collectibleId) then
            LoadGamepadPreview(book, collectibleId)
        end
    end

    if wheelOpen or not (IsCurrentlyPreviewing() or gamepadOutfitPreviewing) or not CanSpinPreviewCharacter() then
        SetStickSpin(false)
        return
    end
    SetStickSpin(zo_abs(GetGamepadRightStickX(false)) >= STICK_THRESHOLD)
end

local function SetStickUpdateActive(active)
    if active == stickUpdateActive then
        return
    end
    stickUpdateActive = active
    if active then
        EVENT_MANAGER:RegisterForUpdate(STICK_UPDATE, STICK_REFRESH_MS, UpdateGamepad)
    else
        EVENT_MANAGER:UnregisterForUpdate(STICK_UPDATE)
        SetStickSpin(false)
    end
end

local function OnGamepadPreviewEnded()
    SetStickSpin(false)
end

local function StopGamepadActivity()
    SetStickUpdateActive(false)
    RestoreGamepadUpdate()
    gamepadTargetData = nil
    gamepadPreviewedId = nil
    UnloadGamepadOutfitPreview()
    gamepadOutfitPreviewedData = nil
    gamepadOutfitOwnPreview = false
    gamepadOutfitPreviewing = false
end

local function OnGamepadSceneStateChanged(_, newState)
    if newState == SCENE_SHOWING or newState == SCENE_SHOWN then
        gamepadTargetData = nil
        gamepadPreviewedId = nil
        SetStickUpdateActive(true)
    elseif newState == SCENE_HIDING or newState == SCENE_HIDDEN then
        StopGamepadActivity()
    end
end

local outfitEnterHook
local outfitEnterOriginal
local outfitExitHook
local outfitExitOriginal
local outfitHidingHook
local outfitHidingOriginal

local function GetOutfitStyleData(control)
    local entry = control and control.dataEntry
    local data = entry and entry.data
    if not data or data.isEmptyCell or data.clearAction then
        return
    end
    return data
end

local function GetOutfitStylePreviewCallback(book)
    local descriptors = book and book.keybindStripDescriptor
    if not descriptors then
        return
    end
    for index = 1, #descriptors do
        local descriptor = descriptors[index]
        if descriptor.keybind == "UI_SHORTCUT_PRIMARY" and type(descriptor.callback) == "function" then
            return descriptor.callback
        end
    end
end

local function HookOutfitStyleMouse(control)
    if not control or control.collectiblesHoverPreviewOutfitHooked then
        return
    end
    control.collectiblesHoverPreviewOutfitHooked = true

    ZO_PreHookHandler(control, "OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            outfitSpinHeld = true
            outfitExitPending = nil
            outfitSpinPending = true
            WatchMouseUp()
            StartOutfitSpin()
            SetCursorUpdateActive(true)
            UpdateCursor()
        end
    end)

    ZO_PreHookHandler(control, "OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            EndSpin()
        end
    end)

    ZO_PreHookHandler(control, "OnDragStart", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and not outfitSpinHeld then
            outfitSpinHeld = true
            outfitExitPending = nil
            outfitSpinPending = true
            WatchMouseUp()
            StartOutfitSpin()
            SetCursorUpdateActive(true)
            UpdateCursor()
        end
    end)
end

local function OnOutfitPreviewSlotsChanged()
    UnloadOutfitPreview()
end

local function OnOutfitStyleEnter(_, control)
    -- dragging to rotate moves the cursor off the tile; keep the preview and spin alive
    if outfitSpinHeld then
        if hoveredOutfitControl == control then
            outfitExitPending = nil
        end
        return
    end
    ClearOutfitHoverPreview()
    local data = GetOutfitStyleData(control)
    if not data or ZO_RestyleCanApplyChanges() or not IsCharacterPreviewingAvailable() then
        return
    end
    local panel = ZO_OUTFIT_STYLES_PANEL_KEYBOARD
    local actorCategory = panel:GetActorCategory()
    if data.IsBlocked and data:IsBlocked(actorCategory) then
        return
    end
    if panel:IsPreviewingOutfitStyle(data) then
        return
    end
    local book = ZO_OUTFIT_STYLES_BOOK_KEYBOARD
    if not book or type(book.OnUpdate) ~= "function" then
        return
    end
    local previewCallback = GetOutfitStylePreviewCallback(book)
    if not previewCallback then
        return
    end
    hoveredOutfitControl = control
    outfitHoveredData = data
    HookOutfitStyleMouse(control)
    SetCursorUpdateActive(true)
    UpdateCursor()
    outfitBookLoaded = book
    outfitLoadedOriginalOnUpdate = book.OnUpdate
    book.OnUpdate = previewCallback
end

local function OnOutfitStyleExit(_, control)
    if hoveredOutfitControl ~= control then
        return
    end
    if outfitSpinHeld then
        outfitExitPending = control
        return
    end
    ClearOutfitHoverPreview()
end

local function OnOutfitStylesHiding()
    ClearOutfitHoverPreview()
end

local function InstallOutfitStyleHooks()
    if outfitEnterHook then
        return
    end
    local panel = ZO_OUTFIT_STYLES_PANEL_KEYBOARD
    outfitEnterOriginal = panel.OnOutfitStyleEntryMouseEnter
    SecurePostHook(panel, "OnOutfitStyleEntryMouseEnter", OnOutfitStyleEnter)
    outfitEnterHook = panel.OnOutfitStyleEntryMouseEnter
    outfitExitOriginal = panel.OnOutfitStyleEntryMouseExit
    SecurePostHook(panel, "OnOutfitStyleEntryMouseExit", OnOutfitStyleExit)
    outfitExitHook = panel.OnOutfitStyleEntryMouseExit
    outfitHidingOriginal = panel.OnHiding
    ZO_PostHook(panel, "OnHiding", OnOutfitStylesHiding)
    outfitHidingHook = panel.OnHiding
    panel:RegisterCallback("PreviewSlotsChanged", OnOutfitPreviewSlotsChanged)
end

local function RemoveOutfitStyleHooks()
    ClearOutfitHoverPreview()
    local panel = ZO_OUTFIT_STYLES_PANEL_KEYBOARD
    panel:UnregisterCallback("PreviewSlotsChanged", OnOutfitPreviewSlotsChanged)
    if outfitEnterHook and panel.OnOutfitStyleEntryMouseEnter == outfitEnterHook then
        panel.OnOutfitStyleEntryMouseEnter = outfitEnterOriginal
    end
    if outfitExitHook and panel.OnOutfitStyleEntryMouseExit == outfitExitHook then
        panel.OnOutfitStyleEntryMouseExit = outfitExitOriginal
    end
    if outfitHidingHook and panel.OnHiding == outfitHidingHook then
        panel.OnHiding = outfitHidingOriginal
    end
    outfitEnterHook = nil
    outfitEnterOriginal = nil
    outfitExitHook = nil
    outfitExitOriginal = nil
    outfitHidingHook = nil
    outfitHidingOriginal = nil
end

local function GetGamepadOutfitDescriptor(book)
    local descriptors = book and book.gridKeybindStripDescriptor
    if not descriptors then
        return
    end
    for index = 1, #descriptors do
        local descriptor = descriptors[index]
        if descriptor.keybind == "UI_SHORTCUT_PRIMARY" and type(descriptor.callback) == "function" then
            return descriptor
        end
    end
end

local function RefreshGamepadOutfitEntry(book, data)
    local list = book.gridListPanelList
    if list and data then
        list:RefreshGridListEntryData(data, function(control, entryData)
            book:RefreshGridEntryMultiIcon(control, entryData)
        end)
    end
end

local function ClearGamepadOutfitPreview()
    local book = GAMEPAD_COLLECTIONS_BOOK
    local data = gamepadOutfitPreviewedData
    local own = gamepadOutfitOwnPreview
    gamepadOutfitPreviewedData = nil
    gamepadOutfitOwnPreview = false
    if own and data and book and book:IsPreviewingOutfitStyle(data) then
        local slot = ZO_OUTFIT_MANAGER:GetPreferredOutfitSlotForStyle(data)
        if slot then
            ClearOutfitSlotPreviewElementFromPreviewCollection(slot)
            ApplyChangesToPreviewCollectionShown()
            book.currentSlotPreviews[slot] = nil
            RefreshGamepadOutfitEntry(book, data)
        end
    end
    UpdateGamepadOutfitPreviewing()
end

local function GetGamepadOutfitStyleId(data)
    if not data or data.isEmptyCell or data.clearAction then
        return
    end
    return data:GetId()
end

local function OnGamepadOutfitPreviewChanged()
    if not gamepadOutfitLoadedDescriptor then
        return
    end
    -- the loaded descriptor is the only reason this hook exists
    gamepadOutfitOwnPreview = true
    UnloadGamepadOutfitPreview()
    UpdateGamepadOutfitPreviewing()
end

local function InstallGamepadOutfitRefreshHook()
    if gamepadOutfitRefreshHook then
        return
    end
    gamepadOutfitRefreshOriginal = ApplyChangesToPreviewCollectionShown
    ApplyChangesToPreviewCollectionShown = function(...)
        gamepadOutfitRefreshOriginal(...)
        OnGamepadOutfitPreviewChanged()
    end
    gamepadOutfitRefreshHook = ApplyChangesToPreviewCollectionShown
end

local function LoadGamepadOutfitPreview(book, data)
    local descriptor = GetGamepadOutfitDescriptor(book)
    if not descriptor then
        return
    end
    gamepadOutfitPreviewedData = data
    gamepadOutfitOwnPreview = false
    gamepadOutfitLoadedDescriptor = descriptor
    gamepadOutfitLoadedAt = GetFrameTimeSeconds()
    gamepadOutfitPreviewCallback = descriptor.callback
    gamepadOutfitOriginalEnabled = descriptor.enabled
    descriptor.enabled = gamepadOutfitPreviewCallback
    -- the book's own OnUpdate notices this flag and refreshes the grid keybinds, which is what runs the armed descriptor from the game's own trusted code
    book.isPreviewAvailable = nil
    InstallGamepadOutfitRefreshHook()
end

local function OnGamepadOutfitSelectionChanged(book, previousData, newData)
    UnloadGamepadOutfitPreview()
    local newId = GetGamepadOutfitStyleId(newData)
    local oldId = GetGamepadOutfitStyleId(previousData)
    if oldId ~= newId then
        ClearGamepadOutfitPreview()
    end
    if not newId or oldId == newId then
        return
    end
    if not book.gridListPanelList or not book.gridListPanelList:IsActive() then
        return
    end
    local category = book.currentCategoryData
    if not category or not category:IsOutfitStylesCategory() then
        return
    end
    -- werewolves cannot preview items, bad bad bad
    if not IsCharacterPreviewingAvailable() then
        return
    end
    if newData.IsBlocked and newData:IsBlocked(GAMEPLAY_ACTOR_CATEGORY_PLAYER) then
        return
    end
    if book:IsPreviewingOutfitStyle(newData) then
        return
    end
    LoadGamepadOutfitPreview(book, newData)
end

local function InstallGamepadOutfitHooks()
    local book = GAMEPAD_COLLECTIONS_BOOK
    if not book or gamepadOutfitSelectionHook then
        return
    end
    local selection = ZO_PostHook(book, "OnGridListSelectedDataChanged", OnGamepadOutfitSelectionChanged)
    if selection then
        gamepadOutfitSelectionOriginal = selection
        gamepadOutfitSelectionHook = book.OnGridListSelectedDataChanged
    end
end

local function RemoveGamepadOutfitHooks()
    UnloadGamepadOutfitPreview()
    gamepadOutfitPreviewedData = nil
    gamepadOutfitOwnPreview = false
    local book = GAMEPAD_COLLECTIONS_BOOK
    if book and gamepadOutfitSelectionHook and book.OnGridListSelectedDataChanged == gamepadOutfitSelectionHook then
        book.OnGridListSelectedDataChanged = gamepadOutfitSelectionOriginal
    end
    gamepadOutfitSelectionHook = nil
    gamepadOutfitSelectionOriginal = nil
end

-- this is mainly to handle players switching back and forth between keyboard/gamepad UI on PC
local keyboardHook
local keyboardOriginalOnFocusChanged

local function InstallKeyboardHooks()
    if keyboardHook then
        return
    end
    keyboardOriginalOnFocusChanged = ZO_PostHook(ZO_CollectibleTile_Keyboard, "OnFocusChanged",
        OnCollectibleTileFocusChanged)
    keyboardHook = ZO_CollectibleTile_Keyboard.OnFocusChanged
    ITEM_PREVIEW_KEYBOARD:RegisterCallback("EndCurrentPreview", EndSpin)
    InstallOutfitStyleHooks()
end

local function RemoveKeyboardHooks()
    EndSpin()
    hoveredTile = nil
    Unload()
    SetCursorUpdateActive(false)
    UpdateCursor()
    ITEM_PREVIEW_KEYBOARD:UnregisterCallback("EndCurrentPreview", EndSpin)
    RemoveOutfitStyleHooks()
    if keyboardHook and ZO_CollectibleTile_Keyboard.OnFocusChanged == keyboardHook then
        ZO_CollectibleTile_Keyboard.OnFocusChanged = keyboardOriginalOnFocusChanged
    end
    keyboardHook = nil
    keyboardOriginalOnFocusChanged = nil
end

local function InstallGamepadHooks()
    GAMEPAD_COLLECTIONS_BOOK_SCENE:UnregisterCallback("StateChange", OnGamepadSceneStateChanged)
    ITEM_PREVIEW_GAMEPAD:UnregisterCallback("EndCurrentPreview", OnGamepadPreviewEnded)
    ITEM_PREVIEW_GAMEPAD:UnregisterCallback("RefreshActions", RestoreGamepadUpdate)
    GAMEPAD_COLLECTIONS_BOOK_SCENE:RegisterCallback("StateChange", OnGamepadSceneStateChanged)
    ITEM_PREVIEW_GAMEPAD:RegisterCallback("EndCurrentPreview", OnGamepadPreviewEnded)
    ITEM_PREVIEW_GAMEPAD:RegisterCallback("RefreshActions", RestoreGamepadUpdate)
    InstallGamepadOutfitHooks()
end

local function RemoveGamepadHooks()
    StopGamepadActivity()
    RemoveGamepadOutfitHooks()
    GAMEPAD_COLLECTIONS_BOOK_SCENE:UnregisterCallback("StateChange", OnGamepadSceneStateChanged)
    ITEM_PREVIEW_GAMEPAD:UnregisterCallback("EndCurrentPreview", OnGamepadPreviewEnded)
    ITEM_PREVIEW_GAMEPAD:UnregisterCallback("RefreshActions", RestoreGamepadUpdate)
end

local function OnUIChanged(_, gamepadPreferred)
    if gamepadPreferred then
        RemoveKeyboardHooks()
        InstallGamepadHooks()
    else
        RemoveGamepadHooks()
        InstallKeyboardHooks()
    end
end

local function OnLoadHook()
    -- console don't need ui mode changing hook
    if ZO_IsConsoleOrGameCoreUI() then
        InstallGamepadHooks()
        return
    end
    if IsInGamepadPreferredMode() then
        InstallGamepadHooks()
    else
        InstallKeyboardHooks()
    end
    EVENT_MANAGER:RegisterForEvent(UI_CHANGE_EVENT, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, OnUIChanged)
end

local function OnAddOnLoaded(eventCode, addonName)
    if addonName ~= ADDON_NAME then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    OnLoadHook()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
