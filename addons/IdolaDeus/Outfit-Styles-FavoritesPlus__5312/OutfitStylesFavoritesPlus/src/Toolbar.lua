local OSF = OutfitStylesFavoritesPlus

-- Toolbar.lua
-- Adds a compact second row below TypeFilter containing:
--   - Tag Filter dropdown (All Favorites / Untagged / custom tags with counts)
--   - Tag Management menu button (Create / Rename / Delete custom tags)
--   - Batch Edit mode toggle button
-- And an expandable third row (Batch Action Bar) shown only while Batch Edit
-- mode is active, with Select All, Clear, Batch Favorite, and Batch Tag actions.

local TOOLBAR_HEIGHT = 30
local BATCHBAR_HEIGHT = 30
local ROW_GAP = 6
local PANE_GAP = 8

local function ShowProfileMenu(anchorControl)
    ClearMenu()

    local activeKey = OSF:GetActiveProfileName()
    local activeDisplay = OSF:GetProfileDisplayName(activeKey)
    local allProfiles = OSF:GetAllProfileNames()

    -- 1. Selectable saved profiles
    for _, profileKey in ipairs(allProfiles) do
        local key = profileKey
        local display = OSF:GetProfileDisplayName(key)
        local count = OSF:GetProfileFavoriteCount(key)
        local label = (key == activeKey)
            and zo_strformat(SI_OSFP_PROFILE_ITEM_ACTIVE, display, count)
            or  zo_strformat(SI_OSFP_PROFILE_ITEM_INACTIVE, display, count)
        AddMenuItem(label, function()
            OSF:SwitchProfile(key)
        end)
    end

    -- 2. Profile management actions
    AddMenuItem(GetString(SI_OSFP_PROFILE_NEW_MENU), function()
        OSF:ShowCreateProfileDialog()
    end)

    AddMenuItem(GetString(SI_OSFP_PROFILE_DUPLICATE_MENU), function()
        OSF:ShowDuplicateProfileDialog()
    end)

    AddMenuItem(zo_strformat(SI_OSFP_PROFILE_RENAME_MENU, activeDisplay), function()
        OSF:ShowRenameProfileDialog(activeKey)
    end)

    if activeKey ~= OSF.DEFAULT_PROFILE_KEY then
        AddMenuItem(zo_strformat(SI_OSFP_PROFILE_SAVE_DEFAULT_MENU, OSF:GetDefaultProfileName()), function()
            OSF:ShowSaveToDefaultProfileDialog()
        end)
    end

    if #allProfiles > 1 then
        AddMenuItem(zo_strformat(SI_OSFP_PROFILE_DELETE_MENU, activeDisplay), function()
            OSF:ShowDeleteProfileDialog(activeKey)
        end)
    end

    AddMenuItem(zo_strformat(SI_OSFP_PROFILE_RESTORE_BUILTIN_MENU, OSF:GetDefaultProfileName()), function()
        OSF:ShowRestoreBuiltinPresetDialog()
    end)

    ShowMenu(anchorControl)
end

local function ShowTagManageMenu(anchorControl)
    ClearMenu()

    AddMenuItem(GetString(SI_OSFP_NEW_TAG_MENU), function()
        OSF:ShowCreateTagDialog()
    end)

    local allTags = OSF:GetAllTags()
    if #allTags > 0 then
        local currentTag = OSF.selectedTag
        if currentTag and currentTag ~= OSF.TAG_FILTER_UNTAGGED and OSF:TagExists(currentTag) then
            local display = OSF:GetTagDisplayName(currentTag)
            AddMenuItem(zo_strformat(SI_OSFP_RENAME_CURRENT_TAG, display), function()
                OSF:ShowRenameTagDialog(currentTag)
            end)
            AddMenuItem(zo_strformat(SI_OSFP_DELETE_CURRENT_TAG, display), function()
                OSF:ShowDeleteTagDialog(currentTag)
            end)
        end

        AddMenuItem(GetString(SI_OSFP_RENAME_TAG_PICK), function()
            zo_callLater(function()
                ClearMenu()
                for _, tagKey in ipairs(OSF:GetAllTags()) do
                    local key = tagKey
                    AddMenuItem(OSF:GetTagDisplayName(key), function()
                        OSF:ShowRenameTagDialog(key)
                    end)
                end
                ShowMenu(anchorControl)
            end, 10)
        end)

        AddMenuItem(GetString(SI_OSFP_DELETE_TAG_PICK), function()
            zo_callLater(function()
                ClearMenu()
                for _, tagKey in ipairs(OSF:GetAllTags()) do
                    local key = tagKey
                    AddMenuItem(OSF:GetTagDisplayName(key), function()
                        OSF:ShowDeleteTagDialog(key)
                    end)
                end
                ShowMenu(anchorControl)
            end, 10)
        end)
    end

    ShowMenu(anchorControl)
end

local function ShowBatchFavoritesMenu(anchorControl)
    local keys = OSF:GetSelectedStyleKeys()
    if #keys == 0 then return end

    ClearMenu()
    AddMenuItem(GetString(SI_OSFP_BATCH_ADD_FAVORITES), function()
        OSF:BatchAddFavorites(keys)
    end)
    AddMenuItem(GetString(SI_OSFP_BATCH_REMOVE_FAVORITES), function()
        OSF:BatchRemoveFavorites(keys)
    end)
    ShowMenu(anchorControl)
end

local function ShowBatchTagsMenu(anchorControl)
    local keys = OSF:GetSelectedStyleKeys()
    if #keys == 0 then return end

    ClearMenu()

    -- Create a new tag and immediately apply it to all selected styles.
    AddMenuItem(GetString(SI_OSFP_BATCH_NEW_TAG), function()
        OSF:ShowCreateTagDialog({ styleKeys = keys })
    end)

    local allTags = OSF:GetAllTags()
    -- Quick-add any existing custom tag to all selected styles.
    for _, tagKey in ipairs(allTags) do
        local key = tagKey
        AddMenuItem(zo_strformat(SI_OSFP_BATCH_ADD_TAG_FMT, OSF:GetTagDisplayName(key)), function()
            OSF:BatchAddTag(keys, key)
        end)
    end

    -- Single-pass O(S + T) scan to collect tags present on any selected style.
    local presentTags = {}
    local styleTags = OSF.savedVars and OSF.savedVars.styleTags
    if styleTags then
        for _, styleKey in ipairs(keys) do
            local tagMap = styleTags[styleKey]
            if tagMap then
                for tagKey, assigned in pairs(tagMap) do
                    if assigned then
                        presentTags[tagKey] = true
                    end
                end
            end
        end
    end

    for _, tagKey in ipairs(allTags) do
        if presentTags[tagKey] then
            local key = tagKey
            AddMenuItem(zo_strformat(SI_OSFP_BATCH_REMOVE_TAG_FMT, OSF:GetTagDisplayName(key)), function()
                OSF:BatchRemoveTag(keys, key)
            end)
        end
    end

    ShowMenu(anchorControl)
end

function OSF:RefreshTagDropdown()
    local comboBox = self.tagFilterDropDown
    if not comboBox then return end

    comboBox:ClearItems()

    local selectedEntry = nil

    local function OnTagFilterSelected(_, _, entry)
        OSF.selectedTag = entry.tagValue
        -- Selecting a specific tag (or Untagged) automatically enables Show Favorites
        -- so the user immediately sees the filtered group.
        if entry.tagValue ~= nil and not OSF.showFavorites then
            OSF.showFavorites = true
            if OSF.showFavoritesCheckBox then
                ZO_CheckButton_SetCheckState(OSF.showFavoritesCheckBox, true)
            end
        end
        OSF:RefreshPanel()
    end

    local totalFavs, untaggedFavs, countsByTag = self:ComputeTagCounts()

    -- 1. All Favorites
    local allLabel = zo_strformat(SI_OSFP_TAG_FILTER_ALL_FMT, totalFavs)
    local allEntry = comboBox:CreateItemEntry(allLabel, OnTagFilterSelected)
    allEntry.tagValue = nil
    comboBox:AddItem(allEntry, ZO_COMBOBOX_SUPPRESS_UPDATE)
    if self.selectedTag == nil then
        selectedEntry = allEntry
    end

    -- 2. Untagged Favorites
    local untaggedLabel = zo_strformat(SI_OSFP_TAG_FILTER_UNTAGGED_FMT, untaggedFavs)
    local untaggedEntry = comboBox:CreateItemEntry(untaggedLabel, OnTagFilterSelected)
    untaggedEntry.tagValue = OSF.TAG_FILTER_UNTAGGED
    comboBox:AddItem(untaggedEntry, ZO_COMBOBOX_SUPPRESS_UPDATE)
    if self.selectedTag == OSF.TAG_FILTER_UNTAGGED then
        selectedEntry = untaggedEntry
    end

    -- 3. Custom / preset tags
    for _, tagKey in ipairs(self:GetAllTags()) do
        local label = zo_strformat(SI_OSFP_TAG_FILTER_ITEM_FMT, self:GetTagDisplayName(tagKey), countsByTag[tagKey] or 0)
        local entry = comboBox:CreateItemEntry(label, OnTagFilterSelected)
        entry.tagValue = tagKey
        comboBox:AddItem(entry, ZO_COMBOBOX_SUPPRESS_UPDATE)
        if self.selectedTag == tagKey then
            selectedEntry = entry
        end
    end

    comboBox:UpdateItems()
    comboBox:SelectItem(selectedEntry or allEntry, true)
end

function OSF:RefreshProfileButton()
    if not self.profileButton then return end
    self.profileButton:SetText(GetString(SI_OSFP_PROFILE_BTN))
end

function OSF:RefreshBatchBar()
    if not self.batchBar then return end

    local count = self:GetSelectedCount()
    self.batchCountLabel:SetText(zo_strformat(SI_OSFP_BATCH_SELECTED_COUNT, count))

    local hasSelection = count > 0
    self.batchClearButton:SetEnabled(hasSelection)
    self.batchFavButton:SetEnabled(hasSelection)
    self.batchTagButton:SetEnabled(hasSelection)

    if self.batchToggleButton then
        if self.batchMode then
            self.batchToggleButton:SetText(GetString(SI_OSFP_BATCH_DONE))
        else
            self.batchToggleButton:SetText(GetString(SI_OSFP_BATCH_EDIT))
        end
    end
end

function OSF:UpdateToolbarLayout()
    if not self.toolbarContainer or not self.batchBar then return end

    -- Resize the single container instead of re-anchoring Pane on every toggle.
    -- Because Pane (or any other addon anchored below us) attaches to
    -- toolbarContainer's BOTTOMRIGHT, changing height shifts everything cleanly
    -- without clobbering anchors added by other addons.
    if self.batchMode then
        self.batchBar:SetHidden(false)
        self.toolbarContainer:SetHeight(TOOLBAR_HEIGHT + ROW_GAP + BATCHBAR_HEIGHT)
    else
        self.batchBar:SetHidden(true)
        self.toolbarContainer:SetHeight(TOOLBAR_HEIGHT)
    end
end

function OSF:InitializeToolbar()
    local panel      = ZO_OUTFIT_STYLES_PANEL_KEYBOARD
    local typeFilter = panel.typeFilterControl
    local pane       = panel.gridListPanelControl

    -- Inspect Pane's existing anchors so we chain cleanly after any addon that
    -- already inserted a control above Pane, rather than hardcoding TypeFilter.
    local topValid, topPoint, topRelTo, topRelPoint, topOffX, topOffY = pane:GetAnchor(0)
    local botValid, botPoint, botRelTo, botRelPoint, botOffX, botOffY = pane:GetAnchor(1)

    local anchorRelTo    = (topValid and topRelTo) or typeFilter
    local anchorRelPoint = (topValid and topRelPoint) or BOTTOMRIGHT
    local anchorOffX     = (topValid and topOffX) or 0
    local paneTopPoint   = (topValid and topPoint) or TOPRIGHT
    local paneTopOffY    = (topValid and topOffY) or PANE_GAP

    -- Single resizable container holding Row 2 (toolbar) and Row 3 (batchBar).
    local container = WINDOW_MANAGER:CreateControl("OutfitStylesFavoritesPlus_ToolbarContainer", panel.control, CT_CONTROL)
    container:SetHeight(TOOLBAR_HEIGHT)
    container:SetAnchor(TOPRIGHT, anchorRelTo, anchorRelPoint, anchorOffX, ROW_GAP)
    container:SetAnchor(LEFT, panel.control, LEFT, 0, 0, ANCHOR_CONSTRAINS_X)
    self.toolbarContainer = container

    -- Row 2: Tag Filter + Profile + Tag Manage + Batch Edit toggle
    local toolbar = WINDOW_MANAGER:CreateControl("OutfitStylesFavoritesPlus_Toolbar", container, CT_CONTROL)
    toolbar:SetHeight(TOOLBAR_HEIGHT)
    toolbar:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)
    toolbar:SetAnchor(TOPRIGHT, container, TOPRIGHT, 0, 0)
    self.toolbar = toolbar

    -- Tag Filter ComboBox
    local tagFilterControl = CreateControlFromVirtual("OutfitStylesFavoritesPlus_TagFilter", toolbar, "ZO_ComboBox")
    tagFilterControl:SetWidth(185)
    tagFilterControl:SetAnchor(LEFT, toolbar, LEFT, 0, 0)
    self.tagFilterControl = tagFilterControl

    local tagDropDown = ZO_ComboBox_ObjectFromContainer(tagFilterControl)
    tagDropDown:SetSortsItems(false)
    tagDropDown:SetFont("ZoFontWinT1")
    tagDropDown:SetSpacing(4)
    self.tagFilterDropDown = tagDropDown

    -- Batch Edit Toggle Button (rightmost)
    local batchToggleButton = CreateControlFromVirtual("OutfitStylesFavoritesPlus_BatchToggle", toolbar, "ZO_DefaultButton")
    batchToggleButton:SetDimensions(92, 28)
    batchToggleButton:SetAnchor(RIGHT, toolbar, RIGHT, 0, 0)
    batchToggleButton:SetText(GetString(SI_OSFP_BATCH_EDIT))
    batchToggleButton:SetHandler("OnClicked", function()
        OSF:ToggleBatchMode()
    end)
    self.batchToggleButton = batchToggleButton

    -- Tag Manage Button (left of Batch Toggle)
    local tagManageButton = CreateControlFromVirtual("OutfitStylesFavoritesPlus_TagManage", toolbar, "ZO_DefaultButton")
    tagManageButton:SetDimensions(84, 28)
    tagManageButton:SetAnchor(RIGHT, batchToggleButton, LEFT, -4, 0)
    tagManageButton:SetText(GetString(SI_OSFP_TAG_MANAGE))
    tagManageButton:SetHandler("OnClicked", function(control)
        ShowTagManageMenu(control)
    end)
    self.tagManageButton = tagManageButton

    -- Profile Switcher Button (left of Tag Manage)
    local profileButton = CreateControlFromVirtual("OutfitStylesFavoritesPlus_ProfileBtn", toolbar, "ZO_DefaultButton")
    profileButton:SetDimensions(92, 28)
    profileButton:SetAnchor(RIGHT, tagManageButton, LEFT, -4, 0)
    profileButton:SetText(GetString(SI_OSFP_PROFILE_BTN))
    profileButton:SetHandler("OnClicked", function(control)
        ShowProfileMenu(control)
    end)
    profileButton:SetHandler("OnMouseEnter", function(control)
        InitializeTooltip(InformationTooltip, control, BOTTOM, 0, -5)
        SetTooltipText(InformationTooltip, zo_strformat(SI_OSFP_PROFILE_TOOLTIP, OSF:GetProfileDisplayName(OSF:GetActiveProfileName())))
    end)
    profileButton:SetHandler("OnMouseExit", function()
        ClearTooltip(InformationTooltip)
    end)
    self.profileButton = profileButton

    -- Row 3: Batch Action Bar (hidden until Batch Edit mode is enabled)
    local batchBar = WINDOW_MANAGER:CreateControl("OutfitStylesFavoritesPlus_BatchBar", container, CT_CONTROL)
    batchBar:SetHeight(BATCHBAR_HEIGHT)
    batchBar:SetAnchor(TOPLEFT, toolbar, BOTTOMLEFT, 0, ROW_GAP)
    batchBar:SetAnchor(TOPRIGHT, toolbar, BOTTOMRIGHT, 0, ROW_GAP)
    batchBar:SetHidden(true)
    self.batchBar = batchBar

    -- Selected count label
    local countLabel = WINDOW_MANAGER:CreateControl("OutfitStylesFavoritesPlus_BatchCount", batchBar, CT_LABEL)
    countLabel:SetFont("ZoFontGameBold")
    countLabel:SetColor(1, 0.85, 0.35, 1)
    countLabel:SetAnchor(LEFT, batchBar, LEFT, 2, 0)
    self.batchCountLabel = countLabel

    -- Batch Tags menu button
    local batchTagButton = CreateControlFromVirtual("OutfitStylesFavoritesPlus_BatchTagBtn", batchBar, "ZO_DefaultButton")
    batchTagButton:SetDimensions(86, 26)
    batchTagButton:SetAnchor(RIGHT, batchBar, RIGHT, 0, 0)
    batchTagButton:SetText(GetString(SI_OSFP_BATCH_TAGS_BTN))
    batchTagButton:SetHandler("OnClicked", function(control)
        ShowBatchTagsMenu(control)
    end)
    self.batchTagButton = batchTagButton

    -- Batch Favorites menu button
    local batchFavButton = CreateControlFromVirtual("OutfitStylesFavoritesPlus_BatchFavBtn", batchBar, "ZO_DefaultButton")
    batchFavButton:SetDimensions(86, 26)
    batchFavButton:SetAnchor(RIGHT, batchTagButton, LEFT, -4, 0)
    batchFavButton:SetText(GetString(SI_OSFP_BATCH_FAVS_BTN))
    batchFavButton:SetHandler("OnClicked", function(control)
        ShowBatchFavoritesMenu(control)
    end)
    self.batchFavButton = batchFavButton

    -- Clear Selection button
    local batchClearButton = CreateControlFromVirtual("OutfitStylesFavoritesPlus_BatchClearBtn", batchBar, "ZO_DefaultButton")
    batchClearButton:SetDimensions(68, 26)
    batchClearButton:SetAnchor(RIGHT, batchFavButton, LEFT, -4, 0)
    batchClearButton:SetText(GetString(SI_OSFP_BATCH_CLEAR))
    batchClearButton:SetHandler("OnClicked", function()
        OSF:ClearBatchSelection()
    end)
    self.batchClearButton = batchClearButton

    -- Select All Visible button
    local batchSelectAllButton = CreateControlFromVirtual("OutfitStylesFavoritesPlus_BatchSelectAllBtn", batchBar, "ZO_DefaultButton")
    batchSelectAllButton:SetDimensions(68, 26)
    batchSelectAllButton:SetAnchor(RIGHT, batchClearButton, LEFT, -4, 0)
    batchSelectAllButton:SetText(GetString(SI_OSFP_BATCH_SELECT_ALL))
    batchSelectAllButton:SetHandler("OnClicked", function()
        OSF:SelectAllVisibleStyles()
    end)
    self.batchSelectAllButton = batchSelectAllButton

    -- Re-anchor Pane ONCE below our resizable container (preserving its original bottom anchor).
    pane:ClearAnchors()
    pane:SetAnchor(paneTopPoint, container, BOTTOMRIGHT, 0, paneTopOffY)
    if botValid then
        pane:SetAnchor(botPoint, botRelTo, botRelPoint, botOffX, botOffY)
    else
        pane:SetAnchor(BOTTOMLEFT, panel.control, BOTTOMLEFT, 0, 0)
    end

    -- Populate initial dropdown/bar state.
    self:UpdateToolbarLayout()
    self:RefreshProfileButton()
    self:RefreshTagDropdown()
    self:RefreshBatchBar()

    -- Refresh counts whenever the panel opens.
    KEYBOARD_OUTFIT_STYLES_PANEL_FRAGMENT:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            OSF:RefreshProfileButton()
            OSF:RefreshTagDropdown()
            OSF:RefreshBatchBar()
        end
    end)
end
