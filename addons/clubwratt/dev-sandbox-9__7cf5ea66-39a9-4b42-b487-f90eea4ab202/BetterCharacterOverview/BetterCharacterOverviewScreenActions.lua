-- BetterCharacterOverviewScreenActions.lua: All Inventories as BCO's own gamepad screen.
-- Its scene, lists, header, search box and keybinds are BCO's; the game's
-- Inventory is never entered, read for state or written to from here.
-- See ARCHITECTURE.md (rules 2, 4, 5 and 6).
local BCO = BetterCharacterOverview
local I = BCO.internal
-- @imports begin
local CollectNow = I.CollectNow
local CollectedText = I.CollectedText
local DebugLog = I.DebugLog
local GameMs = I.GameMs
local Guard = I.Guard
local HeapMB = I.HeapMB
local IsGuildCategoryKey = I.IsGuildCategoryKey
local LocationCount = I.LocationCount
local Lower = I.Lower
local MemoryFigure = I.MemoryFigure
local MemoryLog = I.MemoryLog
local StepLog = I.StepLog
local Msg = I.Msg
local PoolMB = I.PoolMB
local SetLocationTooltipInputEnabled = I.SetLocationTooltipInputEnabled
local SetupCategoryList = I.SetupCategoryList
local SetupItemList = I.SetupItemList
local Trim = I.Trim
-- @imports end

BCO.SCENE_NAME = "BetterCharacterOverviewScene"
BCO.CONTROL_NAME = "BetterCharacterOverview_GamepadTopLevel"
BCO.screen = nil
BCO.scene = nil
BCO.screenError = nil
BCO.releaseCollectGeneration = 0
BCO.releaseCollectionOwed = false
BCO.jumpToSearchRegistered = false
BCO.jumpToSearchStatus = "not asked yet"

local TITLE = "ALL INVENTORIES"

-- How long after the screen has hidden the collection runs: clear of the
-- frames in which the scene behind it comes back.
local RELEASE_COLLECT_DELAY_MS = 500

-- ---------------------------------------------------------------------
-- What the other files ask of the screen
-- ---------------------------------------------------------------------

---@return table|nil list the list the screen is on, nil while it is closed
function BCO:GetCurrentList()
    local screen = self.screen
    return screen and screen:GetCurrentList() or nil
end

---@return string text the search box's text, trimmed and in lower case
function BCO:ReadSearchText(callbackText)
    local text = callbackText

    if type(text) ~= "string" then
        local focus = self.screen
            and self.screen.textSearchHeaderFocus
        text = focus and focus:GetText() or ""
    end

    return Lower(Trim(text or ""))
end

local function UpdateKeybindGroup(group)
    if group and KEYBIND_STRIP then
        pcall(
            KEYBIND_STRIP.UpdateKeybindButtonGroup,
            KEYBIND_STRIP,
            group
        )
    end
end

function BCO:RefreshCategoryKeybinds()
    UpdateKeybindGroup(self.categoryKeybinds)
end

function BCO:RefreshCurrentKeybinds()
    local current = self:GetCurrentList()

    if current == self.categoryList then
        UpdateKeybindGroup(self.categoryKeybinds)
    elseif current == self.itemList then
        UpdateKeybindGroup(self.itemKeybinds)
    end
end

-- ---------------------------------------------------------------------
-- Keybinds
-- ---------------------------------------------------------------------

local function IsCurrencyRow(data)
    return data ~= nil and data.bcoKey == "currencies"
end

-- Square cycles the source shown (All, Banked, Characters, Storage, Listed).
-- Not in a guild's list, which is that guild's listings under every source.
local function CreateInventoryFilterKeybind()
    return {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        name = function()
            return BCO:GetInventoryFilterKeybindName()
        end,
        keybind = "UI_SHORTCUT_SECONDARY",
        visible = function()
            if BCO:GetCurrentList() ~= BCO.categoryList then
                return not IsGuildCategoryKey(BCO.selectedCategoryKey)
            end
            return not IsCurrencyRow(BCO.categoryList:GetTargetData())
        end,
        callback = Guard("CycleInventoryFilter", function()
            BCO:CycleInventoryFilter()
        end),
    }
end

function BCO:InitializeKeybinds()
    local function CanOpenCategory()
        local data = BCO.categoryList
            and BCO.categoryList:GetTargetData()
        return data ~= nil
            and not data.bcoLoading
            and not IsCurrencyRow(data)
    end

    self.categoryKeybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = GetString(SI_GAMEPAD_SELECT_OPTION),
            keybind = "UI_SHORTCUT_PRIMARY",
            visible = CanOpenCategory,
            enabled = CanOpenCategory,
            callback = Guard("OpenCategory", function()
                if CanOpenCategory() then
                    BCO:ActivateItemList(true)
                    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
                end
            end),
        },
        CreateInventoryFilterKeybind(),
        -- The game's own back button (its callback is the game's): leaving
        -- the screen runs on the game's stack, so the Inventory behind it
        -- re-shows with trusted item actions (ARCHITECTURE.md, rule 5).
        KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor(),
        -- L1 is that same Back, with no button drawn: All Inventories
        -- stands past the Inventory's last tab (EntryActions, the tab
        -- doorway), so a tab back leaves it. The function is the game's
        -- own, for the reason above.
        {
            name = GetString(SI_GAMEPAD_BACK_OPTION),
            keybind = "UI_SHORTCUT_LEFT_SHOULDER",
            ethereal = true,
            callback = KEYBIND_STRIP
                :GetDefaultGamepadBackButtonDescriptor().callback,
        },
    }

    self.itemKeybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = GetString(SI_GAMEPAD_BACK_OPTION),
            keybind = "UI_SHORTCUT_NEGATIVE",
            order = -1500,
            callback = Guard("BackToCategories", function()
                BCO:ActivateCategoryList(false)
                PlaySound(SOUNDS.GAMEPAD_MENU_BACK)
            end),
        },
        CreateInventoryFilterKeybind(),
        {
            alignment = KEYBIND_STRIP_ALIGN_CENTER,
            name = function()
                if BCO:IsFurnishingPreviewActive() then
                    return SI_PREVIEW_CLEAR_INVENTORY_PREVIEW
                        and GetString(SI_PREVIEW_CLEAR_INVENTORY_PREVIEW)
                        or "End Preview"
                end
                return SI_CRAFTING_ENTER_PREVIEW_MODE
                    and GetString(SI_CRAFTING_ENTER_PREVIEW_MODE)
                    or "Preview"
            end,
            keybind = "UI_SHORTCUT_QUATERNARY",
            order = 2500,
            visible = function()
                return BCO:IsFurnishingPreviewActive()
                    or BCO:CanPreviewFurnishing(BCO:GetSelectedItemData())
            end,
            callback = Guard("TogglePreview", function()
                if BCO:IsFurnishingPreviewActive() then
                    BCO:EndFurnishingPreview()
                else
                    local data = BCO:GetSelectedItemData()
                    BCO:PreviewFurnishing(data and data.bcoItem)
                end
                BCO:RefreshItemKeybinds()
            end),
        },
        {
            name = function()
                return BCO.locationViewExpanded
                    and "Collapse Locations"
                    or "Show All Locations"
            end,
            keybind = "UI_SHORTCUT_TERTIARY",
            visible = function()
                local data = BCO.itemList
                    and BCO.itemList:GetTargetData()
                local item = data and data.bcoItem
                return item ~= nil
                    and LocationCount(item) > BCO.collapsedLocationRows
            end,
            callback = Guard("ToggleLocations", function()
                local data = BCO.itemList:GetTargetData()
                if not data or not data.bcoItem then
                    return
                end
                local expanding = not BCO.locationViewExpanded
                BCO:SetLocationViewExpanded(expanding, data)
                PlaySound(
                    expanding
                    and SOUNDS.GAMEPAD_MENU_FORWARD
                    or SOUNDS.GAMEPAD_MENU_BACK
                )
            end),
        },
    }

    -- Shown in place of a list's buttons while the search box is selected:
    -- one group per list, since Back leads where the list's own Back does.
    local function SearchKeybinds(back)
        return {
            alignment = KEYBIND_STRIP_ALIGN_LEFT,
            {
                name = GetString(SI_GAMEPAD_SELECT_OPTION),
                keybind = "UI_SHORTCUT_PRIMARY",
                callback = Guard("FocusSearch", function()
                    BCO.screen:SetTextSearchFocused(true)
                end),
            },
            {
                name = "Clear",
                keybind = "UI_SHORTCUT_SECONDARY",
                visible = function()
                    return BCO:ReadSearchText() ~= ""
                end,
                callback = Guard("ClearSearch", function()
                    BCO.screen:ClearSearchText()
                end),
            },
            back,
        }
    end

    -- On the categories Back closes the screen: the game's own button.
    self.searchKeybinds = SearchKeybinds(
        KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor()
    )
    -- On the items it returns to the categories, as the list's Back does.
    self.itemSearchKeybinds = SearchKeybinds({
        name = GetString(SI_GAMEPAD_BACK_OPTION),
        keybind = "UI_SHORTCUT_NEGATIVE",
        callback = Guard("BackToCategoriesFromSearch", function()
            BCO:ActivateCategoryList(false)
            PlaySound(SOUNDS.GAMEPAD_MENU_BACK)
        end),
    })
end

-- ---------------------------------------------------------------------
-- The two lists
-- ---------------------------------------------------------------------

local function ResetTooltips()
    if GAMEPAD_TOOLTIPS then
        GAMEPAD_TOOLTIPS:Reset(GAMEPAD_LEFT_TOOLTIP)
        GAMEPAD_TOOLTIPS:Reset(GAMEPAD_RIGHT_TOOLTIP)
    end
end

function BCO:ActivateCategoryList(selectDefault)
    local screen = self.screen

    if not screen or not self.active then
        return
    end

    self:EndFurnishingPreview()
    self:CollapseLocationView(false)
    self.searchText = self:ReadSearchText()
    ResetTooltips()

    screen:SetListKeybinds(self.categoryKeybinds)
    screen:SetCurrentList(self.categoryList)
    self:RefreshCategoryList(selectDefault)
    screen:RefreshHeader()

    self:UpdateCategoryTooltip(self.categoryList:GetTargetData())
end

function BCO:ActivateItemList(selectDefault)
    local screen = self.screen

    if not screen or not self.active then
        return
    end

    self:CollapseLocationView(false)

    local categoryData = self.categoryList:GetTargetData()

    if IsCurrencyRow(categoryData) then
        self:UpdateCategoryTooltip(categoryData)
        return
    end

    ResetTooltips()
    self:RefreshItemList(selectDefault)
    screen:SetListKeybinds(self.itemKeybinds)
    screen:SetCurrentList(self.itemList)

    local selectedData = self.itemList:GetTargetData()
        or self.firstItemEntryData

    self.lastSelectedItemData = selectedData
    screen:RefreshHeader()
    self:HandleItemSelectionChanged(selectedData)
    self:ScheduleItemKeybindRefresh()
end

-- ---------------------------------------------------------------------
-- Opening and closing
-- ---------------------------------------------------------------------

function BCO:OnScreenShowing()
    local screen = self.screen

    self.active = true
    -- A collection still pending from the last close would stall this
    -- opening; it stays owed to the next close.
    self.releaseCollectGeneration = self.releaseCollectGeneration + 1
    self:StartVisitWatch()

    screen:SetTextSearchEntryHidden(false)
    self.searchText = self:ReadSearchText()
    ResetTooltips()

    -- The base class has just made the category list current.
    self:RefreshCategoryList(true)
    screen:RefreshHeader()
    self:UpdateCategoryTooltip(self.categoryList:GetTargetData())
end

function BCO:LeaveBCOMode(clearTooltips)
    self:EndFurnishingPreview()
    self:HidePreviewFragments()
    self:CollapseLocationView(false)
    self.active = false
    self:StopVisitWatch()

    -- Every timer still pending reads one of these and stands down.
    self.searchRefreshGeneration = self.searchRefreshGeneration + 1
    self.tooltipRefreshGeneration = self.tooltipRefreshGeneration + 1
    self.currencyTooltipGeneration = self.currencyTooltipGeneration + 1
    self.renderedItemTooltipKey = nil

    -- The left tooltip's scroll input is shared with every other screen:
    -- it goes back to the game's enabled default.
    SetLocationTooltipInputEnabled(true)

    if clearTooltips ~= false and GAMEPAD_TOOLTIPS then
        GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
        GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
    end
end

-- The console's collector leaves released memory standing, so a release is
-- followed by one full collection, made once the scene behind has settled.
function BCO:ScheduleReleaseCollection(itemCount, rowCount)
    self.releaseCollectionOwed = true
    self.releaseCollectGeneration = self.releaseCollectGeneration + 1

    local generation = self.releaseCollectGeneration
    local closedMs = GameMs()

    MemoryLog(
        "All Inventories closed: released the index (%d items) and %d list rows; add-on pool %s MB, Lua heap %s MB",
        itemCount,
        rowCount,
        MemoryFigure(PoolMB()),
        MemoryFigure(HeapMB())
    )

    zo_callLater(function()
        if generation ~= BCO.releaseCollectGeneration then
            MemoryLog(
                "no collection: All Inventories was opened again within %d ms of the close; the next close runs it",
                GameMs() - closedMs
            )
            return
        end

        BCO.releaseCollectionOwed = false

        local poolBefore, heapBefore = PoolMB(), HeapMB()
        local startedMs = GameMs()
        local collected, again, heapAfter = CollectNow(heapBefore)

        MemoryLog(
            "full collection %d ms after the close (%s, %d ms): add-on pool %s -> %s MB, Lua heap %s -> %s MB",
            startedMs - closedMs,
            CollectedText(collected, again),
            GameMs() - startedMs,
            MemoryFigure(poolBefore),
            MemoryFigure(PoolMB()),
            MemoryFigure(heapBefore),
            MemoryFigure(heapAfter)
        )
    end, RELEASE_COLLECT_DELAY_MS)
end

-- The index and the rows exist while the screen is open (rule 6).
function BCO:ReleaseSceneResources()
    local lists = { self.categoryList, self.itemList }
    local itemCount, rowCount = 0, 0

    for _ in pairs(self.aggregatedItems) do
        itemCount = itemCount + 1
    end

    for _, list in ipairs(lists) do
        if type(list.dataList) == "table" then
            rowCount = rowCount + #list.dataList
        end
    end

    local visited = itemCount > 0
        or rowCount > 0
        or self.indexBuilding == true

    self:ReleaseIndex()

    for _, list in ipairs(lists) do
        list:Clear()
    end

    self.firstItemEntryData = nil
    self.lastSelectedItemData = nil

    if visited or self.releaseCollectionOwed then
        self:ScheduleReleaseCollection(itemCount, rowCount)
    end
end

-- ---------------------------------------------------------------------
-- The screen object
-- ---------------------------------------------------------------------

-- ZO_Gamepad_ParametricList_Screen exists only in the game, so the class is
-- made with the screen, the first time All Inventories is opened.
local function CreateScreenClass()
    local Screen = ZO_Gamepad_ParametricList_Screen:Subclass()

    function Screen:Initialize(control, scene)
        local ACTIVATE_ON_SHOW = true

        ZO_Gamepad_ParametricList_Screen.Initialize(
            self,
            control,
            ZO_GAMEPAD_HEADER_TABBAR_DONT_CREATE,
            ACTIVATE_ON_SHOW,
            scene
        )

        self.categoryList = self:GetMainList()
        self.itemList = self:AddList("Items", SetupItemList)
        self.categoryList:SetNoItemText("No saved inventory data.")
        self.itemList:SetNoItemText("No saved items in this category.")

        -- The base class gives the header and each list a sliding fragment,
        -- whose end-of-animation closure would be born here, on BCO's
        -- stack, and could be the one that completes this scene's hiding
        -- and so starts the next scene's showing. Instant fragments have
        -- no closure: the game's own fragments finish the transition
        -- (ARCHITECTURE.md, rule 5).
        self.headerContainer:SetHidden(true)
        self.headerFragment =
            ZO_SimpleSceneFragment:New(self.headerContainer)

        for _, list in pairs(self.lists) do
            local container = list:GetControl():GetParent()
            container:SetHidden(true)
            list._fragment = ZO_SimpleSceneFragment:New(container)
        end

        -- Left and right trigger jump between section headers.
        self:SetListsUseTriggerKeybinds(true)

        -- The stock search box in the header: moving up from the first row
        -- enters it.
        self:AddSearch(
            self.textSearchKeybindStripDescriptor,
            Guard("OnSearchTextChanged", function()
                BCO:ScheduleSearchRefresh()
            end)
        )

        self.headerData = { titleText = TITLE }
    end

    -- The base class's main list is the category list.
    function Screen:SetupList(list)
        SetupCategoryList(list)
    end

    function Screen:InitializeKeybindStripDescriptors()
        BCO:InitializeKeybinds()
        self.keybindStripDescriptor = BCO.categoryKeybinds
        self.textSearchKeybindStripDescriptor = BCO.searchKeybinds
    end

    -- Each list has its own buttons; the base class adds and removes
    -- whichever group is in keybindStripDescriptor.
    function Screen:SetListKeybinds(group)
        if self.keybindStripDescriptor == group then
            return
        end

        -- A list switch lands on the list: out of the search box first,
        -- which puts the old list's buttons back for the swap below.
        if self:IsHeaderActive() then
            self:ExitHeader()
        end

        self:RemoveListKeybinds()
        self.keybindStripDescriptor = group
        self.textSearchKeybindStripDescriptor =
            group == BCO.itemKeybinds
            and BCO.itemSearchKeybinds
            or BCO.searchKeybinds
        self:AddListKeybinds()
    end

    function Screen:RefreshHeader()
        local headerData = self.headerData

        if self:GetCurrentList() == self.itemList then
            headerData.titleText = BCO.selectedCategoryName or TITLE
        else
            headerData.titleText = TITLE
        end

        ZO_GamepadGenericHeader_Refresh(self.header, headerData)
    end

    -- The lists are filled as the screen shows, not through the dirty flag.
    function Screen:PerformUpdate()
        self.dirty = false
    end

    function Screen:OnShowing()
        StepLog("All Inventories showing")
        ZO_Gamepad_ParametricList_Screen.OnShowing(self)
        Guard("OnScreenShowing", BCO.OnScreenShowing)(BCO)
        StepLog("its category list filled")
    end

    function Screen:OnShow()
        ZO_Gamepad_ParametricList_Screen.OnShow(self)
        StepLog("All Inventories shown")
    end

    function Screen:OnHiding()
        StepLog("All Inventories hiding")
        Guard("LeaveBCOMode", BCO.LeaveBCOMode)(BCO)
    end

    function Screen:OnHide()
        StepLog("All Inventories hidden")
        ZO_Gamepad_ParametricList_Screen.OnHide(self)
        -- The next opening starts on the category list and its buttons.
        self.keybindStripDescriptor = BCO.categoryKeybinds
        self.textSearchKeybindStripDescriptor = BCO.searchKeybinds
        Guard("ReleaseSceneResources", BCO.ReleaseSceneResources)(BCO)
    end

    local OnSelectionChanged = Guard(
        "OnSelectionChanged",
        function(self, list, selectedData)
            if not BCO.active or self:GetCurrentList() ~= list then
                return
            end

            if list == self.categoryList then
                BCO:UpdateCategoryTooltip(selectedData)
            elseif list == self.itemList then
                BCO:CollapseLocationView(false)
                BCO:HandleItemSelectionChanged(
                    list:GetTargetData() or selectedData
                )
            end
        end
    )

    function Screen:OnSelectionChanged(list, selectedData, oldSelectedData)
        -- The base class's part: with the search box selected, the list
        -- stays deactivated.
        ZO_Gamepad_ParametricList_Screen.OnSelectionChanged(
            self,
            list,
            selectedData,
            oldSelectedData
        )
        OnSelectionChanged(self, list, selectedData)
    end

    return Screen
end

-- The fragments of the game's Inventory scene (gamepadingamescenes.lua), in
-- its order, with BCO's control in place of the Inventory's and without the
-- preview's two, which join the scene only while BCO shows a preview
-- (PreviewActions).
local function CreateScreen()
    local control = rawget(_G, BCO.CONTROL_NAME)

    if not control then
        -- The XML did not load: the same control from the stock template.
        control = CreateControlFromVirtual(
            BCO.CONTROL_NAME,
            GuiRoot,
            "ZO_Gamepad_ParametricList_Screen"
        )
    end

    control:SetHidden(true)

    local Screen = CreateScreenClass()
    local scene = ZO_Scene:New(BCO.SCENE_NAME, SCENE_MANAGER)
    local screen = Screen:New(control, scene)

    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    scene:AddFragmentGroup(FRAGMENT_GROUP.FRAME_TARGET_GAMEPAD)
    scene:AddFragment(ZO_SimpleSceneFragment:New(control))
    scene:AddFragment(FRAME_EMOTE_FRAGMENT_INVENTORY)
    scene:AddFragment(GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT)
    scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
    scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)

    BCO.scene = scene
    BCO.screen = screen
    BCO.categoryList = screen.categoryList
    BCO.itemList = screen.itemList
end

---@return boolean created the screen exists
function BCO:EnsureScreen()
    if self.screen then
        return true
    end

    if self.screenError then
        return false
    end

    if not (
        rawget(_G, "ZO_Gamepad_ParametricList_Screen")
        and rawget(_G, "ITEM_PREVIEW_GAMEPAD")
        and rawget(_G, "SCENE_MANAGER")
    ) then
        self.screenError = "the gamepad UI is not available"
        return false
    end

    local ok, failure = pcall(CreateScreen)

    if not ok then
        self.screenError = tostring(failure)
        DebugLog("error: ", "CreateScreen: %s", self.screenError)
        return false
    end

    return true
end

-- Jump to Search (another add-on, optional) sends D-pad Right to the search
-- box of a screen built on the stock search header, from wherever the list
-- is; from 0.3.0 it takes other add-ons' screens. BCO's screen is one: the
-- jump is Jump to Search's code on BCO's own screen, and the way back is
-- the game's own down. Asked as the screen opens, until it holds; the
-- outcome is on record for /bcostatus.
function BCO:RegisterWithJumpToSearch()
    if self.jumpToSearchRegistered then
        return
    end

    local jumpToSearch = rawget(_G, "JumpToSearch")

    if type(jumpToSearch) ~= "table" then
        self.jumpToSearchStatus = "not installed"
    elseif type(jumpToSearch.RegisterScreen) ~= "function" then
        self.jumpToSearchStatus =
            "installed, but older than 0.3.0: it cannot take this screen"
    else
        local ok, registered = pcall(
            jumpToSearch.RegisterScreen,
            "allinventories",
            self.SCENE_NAME,
            function()
                return BCO.screen
            end
        )

        if ok and registered == true then
            self.jumpToSearchRegistered = true
            self.jumpToSearchStatus =
                "registered: D-pad Right goes to the search box"
        else
            self.jumpToSearchStatus =
                "refused (" .. tostring(registered) .. ")"
        end
    end
end

---@return boolean showing the screen's scene is up
function BCO:IsScreenShowing()
    return self.scene ~= nil and self.scene:IsShowing()
end

-- Opens All Inventories over whatever is showing; Back returns there.
---@return boolean opened
function BCO:Open()
    if type(IsInGamepadPreferredMode) == "function"
        and not IsInGamepadPreferredMode()
    then
        Msg("All Inventories is a gamepad screen.")
        return false
    end

    if not self:EnsureScreen() then
        Msg(
            "Could not create All Inventories: "
                .. tostring(self.screenError)
        )
        return false
    end

    if self:IsScreenShowing() then
        return true
    end

    Guard("RegisterWithJumpToSearch", self.RegisterWithJumpToSearch)(self)
    SCENE_MANAGER:Push(self.SCENE_NAME)
    return true
end
