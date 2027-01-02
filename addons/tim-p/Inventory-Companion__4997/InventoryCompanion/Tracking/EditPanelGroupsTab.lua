-- Tracking/EditPanelGroupsTab.lua
-- The Groups tab: the list of groups, and the name, icon and buttons of the one that is selected.
local this = InventoryCompanion
local patterns = this.GroupsTabPatterns
local ClearPatternDrafts = patterns.ClearPatternDrafts
local ClearMarkerDrafts = patterns.ClearMarkerDrafts
local ClearFilterDrafts = patterns.ClearFilterDrafts
local PrepareGroupRules = patterns.PrepareGroupRules
local ShowGroupRules = patterns.ShowGroupRules
local HideGroupRules = patterns.HideGroupRules
local ClearDepartedDrafts = patterns.ClearDepartedDrafts

local groupRows = {}

local selectedGroupName = nil
local iconPickerGroup, iconPickerProfile
local iconDraftGroup, iconDraftProfile
local searchQuery = ""
local filterTransferEnabled, filterTransferDisabled = true, true
local filteredSelectionCleared = false
local SetActionButtons

------------------------------------------------------------------
-- Constants
------------------------------------------------------------------
local constants = {
    newGroupBaseName = "New Group",
	quirkyNameList = {"%s","Another %s", "Yet another %s", "Now you are starting to annoy me"}
}

------------------------------------------------------------------
-- Group Names
------------------------------------------------------------------
local function GetSortedGroupNames()
    local activeRules = this.GetActiveTrackedRules(true)
    local groupNames = {}
    for name in pairs(activeRules) do
        if not activeRules[name].isInactive
            and (searchQuery == "" or activeRules[name].displayName:lower():find(searchQuery, 1, true))
            and (activeRules[name].transferEnabled and filterTransferEnabled
                or not activeRules[name].transferEnabled and filterTransferDisabled) then
            table.insert(groupNames, name)
        end
    end
	
	table.sort(groupNames, function(a, b)
        local nameA = activeRules[a].displayName
        local nameB = activeRules[b].displayName
        return nameA:lower() < nameB:lower()
    end)
    
    return groupNames, activeRules
end

------------------------------------------------------------------
-- Populate Group List Pane
------------------------------------------------------------------
local function HideAllGroupRows()
    for _, row in ipairs(groupRows) do
        row:SetHidden(true)
    end
end

local function GetOrCreateGroupRow(scrollChild, index)
    local row = groupRows[index]
    if not row then
        row = CreateControlFromVirtual("InventoryCompanion_GroupRow_", scrollChild, "InventoryCompanion_GroupRow_Template", index)
        table.insert(groupRows, row)
    end
    return row
end

local function PopulateGroupRow(row, groupName, index, scrollChild, activeRules)
    local rowHeight = 32
    row:ClearAnchors()
    row:SetAnchor(TOPLEFT, scrollChild, TOPLEFT, 0, (index - 1) * rowHeight)
    row:SetHidden(false)

    local isSelected = (groupName == selectedGroupName)
    local nameLabel = GetControl(row, "Name")

    local ruleData = activeRules[groupName]
    local displayName = ruleData.displayName

    if ruleData.isInactive then
        displayName = displayName .. " (inactive: " .. tostring(ruleData.inactiveReason) .. ")"
    end
    -- Apply hidden styling (Red text with "(hidden)" suffix)
    if ruleData.display.isHidden == true and not ruleData.isInactive then
        displayName = string.format("|cFF5252%s (hidden)|r", displayName)
    elseif ruleData.display.isHidden == true then
        displayName = displayName .. " (hidden)"
    end

    nameLabel:SetText(displayName)
    local transfer = GetControl(row, "Transfer")
    transfer:SetHidden(groupName == "miscellaneous" or ruleData.isVirtual == true)
    local detail = GetControl(transfer, "Detail")
    detail:SetText(ruleData.transferEnabled and "On" or "Off")
    detail:SetColor(ruleData.transferEnabled and 0.95 or 0.60, ruleData.transferEnabled and 0.95 or 0.60,
        ruleData.transferEnabled and 0.95 or 0.60, 1)
    transfer:SetHandler("OnClicked", function()
        this.SetRuleTransferEnabled(groupName, not this.GetRuntimeRules()[groupName].transferEnabled)
        this.RefreshGroupsEditor()
        this.RefreshItemTransfersPanel()
    end)

    -- Styling based on selection state
    if ruleData.isInactive then
        nameLabel:SetFont(isSelected and "ZoFontGameBold" or "ZoFontGame")
        nameLabel:SetColor(0.69, 0.69, 0.69, 1)
    elseif isSelected then
        nameLabel:SetFont("ZoFontGameBold")
        nameLabel:SetColor(0.95, 0.95, 0.95, 1.0)
    else
        nameLabel:SetFont("ZoFontGame")
        nameLabel:SetColor(0.60, 0.60, 0.60, 1.0)
    end

    local bgTex = GetControl(row, "BG")
    bgTex:SetAlpha(isSelected and 0.4 or 0.0)

    -- Mouse handlers for hover and click effects
    row:SetHandler("OnMouseEnter", function()
        if not isSelected then
            nameLabel:SetColor(ruleData.isInactive and 0.69 or 0.85,
                ruleData.isInactive and 0.69 or 0.85, ruleData.isInactive and 0.69 or 0.85, 1.0)
            bgTex:SetAlpha(0.2)
        end
    end)

    row:SetHandler("OnMouseExit", function()
        if not isSelected then
            local color = ruleData.isInactive and 0.69 or 0.60
            nameLabel:SetColor(color, color, color, 1.0)
            bgTex:SetAlpha(0.0)
        end
    end)

    row:SetHandler("OnMouseDown", function()
        filteredSelectionCleared = false
        selectedGroupName = groupName
        this.RefreshGroupsEditor()
    end)
end

local function PopulateGroupListPane(groupNames, activeRules)
    HideAllGroupRows()

    local scrollChild = GetControl(InventoryCompanion_GroupsWindowLeftPane, "ScrollChild")
    assert(scrollChild, "Groups editor is missing its group-list ScrollChild")

    if selectedGroupName then
        if not activeRules[selectedGroupName] or activeRules[selectedGroupName].isInactive then
            selectedGroupName = groupNames[1]
        end
        local selected = selectedGroupName and activeRules[selectedGroupName]
        if selected and not (selected.transferEnabled and filterTransferEnabled
            or not selected.transferEnabled and filterTransferDisabled) then
            selectedGroupName = nil
            filteredSelectionCleared = true
        end
    elseif not filteredSelectionCleared then
        selectedGroupName = groupNames[1]
    end

    for index, groupName in ipairs(groupNames) do
        local row = GetOrCreateGroupRow(scrollChild, index)
        PopulateGroupRow(row, groupName, index, scrollChild, activeRules)
    end
end

------------------------------------------------------------------
-- Group Name Editing
------------------------------------------------------------------
local function GetQuirkyDefaultNames()
    local base = constants.newGroupBaseName
    local names = {}
    for _, pattern in ipairs(constants.quirkyNameList) do
        if pattern:find("%%s") then
            table.insert(names, string.format(pattern, base))
        else
            table.insert(names, pattern)
        end
    end
    return names
end

local function DoesGroupNameExist(targetName, excludeKey)
    local activeRules = this.GetActiveTrackedRules(true)
    for key, rule in pairs(activeRules) do
        if key ~= excludeKey and rule.displayName:lower() == targetName:lower() then
            return true
        end
    end
    return false
end

local function GenerateUniqueGroupName(baseName, excludeKey)
    baseName = baseName or constants.newGroupBaseName

    if baseName ~= constants.newGroupBaseName and baseName ~= "" then
        if not DoesGroupNameExist(baseName, excludeKey) then
            return baseName
        end
        
        local counter = 2
        while true do
            local candidate = string.format("%s %d", baseName, counter)
            if not DoesGroupNameExist(candidate, excludeKey) then
                return candidate
            end
            counter = counter + 1
        end
    end

    local quirkyNames = GetQuirkyDefaultNames()
    for _, name in ipairs(quirkyNames) do
        if not DoesGroupNameExist(name, excludeKey) then
            return name
        end
    end

    local counter = 5
    while true do
        local candidate = string.format("%s %d", constants.newGroupBaseName, counter)
        if not DoesGroupNameExist(candidate, excludeKey) then
            return candidate
        end
        counter = counter + 1
    end
end

local function CommitGroupNameEdit(editBox, titleLabel, pencilBtn)
    local rawText = editBox:GetText()
    -- The "|" is escaped, so that a name can't change the game's formatting.
    local sanitized = LibTimsUtilities.Text.EscapeEsoMarkup(LibTimsUtilities.Text.Clean(rawText))

    if sanitized == "" then
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Group name cannot be empty. Changes reverted.")
        editBox:SetHidden(true)
        titleLabel:SetHidden(false)
        pencilBtn:SetHidden(false)
        this.RefreshGroupsEditor()
        return
    end

    local finalName = GenerateUniqueGroupName(sanitized, selectedGroupName)

    if finalName ~= sanitized then
        LibTimsUtilities.Messages.UserMessage(this.LibraryRegistration, string.format("Group name already exists. Automatically renamed to '%s'.", finalName))
    end

    this.UpdateRuleProperty(selectedGroupName, "displayName", finalName)

    editBox:SetHidden(true)
    titleLabel:SetHidden(false)
    pencilBtn:SetHidden(false)
    this.RefreshGroupsEditor()
    this.RefreshItemTrackerPanel()
end

local function HandlePencilClick(titleLabel, pencilBtn, editBox, activeRules)
    local ruleData = activeRules[selectedGroupName]
    local displayName = ruleData.displayName

    editBox:SetText(displayName)
    titleLabel:SetHidden(true)
    pencilBtn:SetHidden(true)
    editBox:SetHidden(false)
    editBox:TakeFocus()
end

local function ConfigureCustomGroupActionBar(btnReset, btnHide, btnDelete, actionBar, groupId, activeRules, isHidden)
    btnReset:SetHidden(true)
    
    -- Show and position the Hide/Unhide button on the far left
    btnHide:SetHidden(false)
    btnHide:ClearAnchors()
    btnHide:SetAnchor(TOPLEFT, actionBar, TOPLEFT, 0, 0)
    
    if isHidden then
        btnHide:SetText("Unhide Group")
        btnHide:SetHandler("OnClicked", function()
            this.SetRuleFlag(groupId, "isHidden", false)
            this.RefreshGroupsEditor()
            this.RefreshItemTrackerPanel()
        end)
    else
        btnHide:SetText("Hide Group")
        btnHide:SetHandler("OnClicked", function()
            this.SetRuleFlag(groupId, "isHidden", true)
            this.RefreshGroupsEditor()
            this.RefreshItemTrackerPanel()
        end)
    end

    -- Show and position the Delete button to the right of the Hide button
    btnDelete:SetHidden(false)
    btnDelete:ClearAnchors()
    btnDelete:SetAnchor(TOPLEFT, btnHide, TOPRIGHT, 10, 0)
    btnDelete:SetHandler("OnClicked", function()
        local ruleData = activeRules[groupId]
        local displayName = ruleData.displayName

        ZO_Dialogs_ShowDialog("InventoryCompanion_CONFIRM_DELETE_GROUP_DIALOG", {
            groupId = groupId,
            groupName = displayName,
        })
    end)
end

local function ConfigurePreloadedHideButton(btnHide, groupId, isHidden)
    btnHide:SetHidden(false)
    if isHidden then
        btnHide:SetText("Unhide Group")
        btnHide:SetHandler("OnClicked", function()
            this.SetRuleFlag(groupId, "isHidden", false)
            this.RefreshGroupsEditor()
            this.RefreshItemTrackerPanel()
        end)
    else
        btnHide:SetText("Hide Group")
        btnHide:SetHandler("OnClicked", function()
            this.SetRuleFlag(groupId, "isHidden", true)
            this.RefreshGroupsEditor()
            this.RefreshItemTrackerPanel()
        end)
    end
end

local function ConfigurePreloadedResetButton(btnReset, btnHide, actionBar, hasOverride, groupId, activeRules)
    if hasOverride then
        btnReset:SetHidden(false)
        btnReset:ClearAnchors()
        btnReset:SetAnchor(TOPLEFT, actionBar, TOPLEFT, 0, 0)

        btnHide:ClearAnchors()
        btnHide:SetAnchor(TOPLEFT, btnReset, TOPRIGHT, 10, 0)

        btnReset:SetHandler("OnClicked", function()
            local ruleData = activeRules[groupId]
            local displayName = ruleData.displayName

            ZO_Dialogs_ShowDialog("InventoryCompanion_CONFIRM_RESET_GROUP_DIALOG", {
                groupId = groupId,
                groupName = displayName,
            })
        end)
    else
        btnReset:SetHidden(true)
        btnHide:ClearAnchors()
        btnHide:SetAnchor(TOPLEFT, actionBar, TOPLEFT, 0, 0)
    end
end

SetActionButtons = function(activeRules)
    local rightPane = InventoryCompanion_GroupsWindowRightPane
    local actionBar = GetControl(rightPane, "ActionBar")
    local btnReset = GetControl(actionBar, "BtnReset")
    local btnHide = GetControl(actionBar, "BtnHide")
    local btnDelete = GetControl(actionBar, "BtnDelete")

    local groupId = selectedGroupName
    
    -- Miscellaneous can never be hidden or deleted.
    if groupId == "miscellaneous" then
        btnHide:SetHidden(true)
        btnDelete:SetHidden(true)
        
        local hasOverride = this.HasResettableRuleOverrides(groupId)
        if hasOverride then
            btnReset:SetHidden(false)
            btnReset:ClearAnchors()
            btnReset:SetAnchor(TOPLEFT, actionBar, TOPLEFT, 0, 0)
            btnReset:SetHandler("OnClicked", function()
                local ruleData = activeRules[groupId]
                local displayName = ruleData.displayName

                ZO_Dialogs_ShowDialog("InventoryCompanion_CONFIRM_RESET_GROUP_DIALOG", {
                    groupId = groupId,
                    groupName = displayName,
                })
            end)
        else
            btnReset:SetHidden(true)
        end
        return
    end

    local basePreloaded = this.preLoadedRulesets[groupId]
    local hasOverride = this.HasResettableRuleOverrides(groupId)

    local ruleData = activeRules[groupId]
    local isHidden = ruleData.display.isHidden == true

    if not basePreloaded then
		ConfigureCustomGroupActionBar(btnReset, btnHide, btnDelete, actionBar, groupId, activeRules, isHidden)
    else
        btnDelete:SetHidden(true)
        ConfigurePreloadedHideButton(btnHide, groupId, isHidden)
        ConfigurePreloadedResetButton(btnReset, btnHide, actionBar, hasOverride, groupId, activeRules)
    end	
end

-- The icon that the Summary panel shows for the group.
local function PopulateIconSettings(rightPane, ruleData)
    local iconSettings = GetControl(rightPane, "IconSettings")
    iconSettings:SetHidden(false)
    local automatic, choose, preview = GetControl(iconSettings, "Automatic"),
        GetControl(iconSettings, "Choose"), GetControl(iconSettings, "Preview")
    local automaticLabel = GetControl(iconSettings, "AutomaticLabel")
    this.ConfigureFlatEditorButton(choose)
    local checked = ruleData.iconAutomatic and iconDraftGroup ~= selectedGroupName
    ZO_CheckButton_SetCheckState(automatic, checked)
    choose:SetEnabled(not checked)
    this.SetFlatEditorButtonCurrent(choose, not checked and ruleData.icon ~= nil)
    preview:SetHidden(checked or ruleData.icon == nil)
    if not checked and ruleData.icon then
        preview:SetTexture(ruleData.icon)
        if ruleData.iconColor then preview:SetColor(unpack(ruleData.iconColor))
        else preview:SetColor(1, 1, 1, 1) end
    end
    local groupKey, profile = selectedGroupName, this.GetSettingsProfile()
    local function RefreshIcon()
        if not this.TrackingSnapshot.GetSnapshot() then
            this.TrackingSnapshot.RequestRefresh()
        end
        this.RefreshItemTrackerPanel()
        this.TrackingSnapshot.UpdateConsumers()
        this.RefreshCurrencyPanel()
        this.UpdateEventRegistry()
        this.RefreshGroupsEditor()
    end
    local function SetAutomatic(enabled)
        assert(selectedGroupName == groupKey and this.GetSettingsProfile() == profile,
            "Group icon action targets a previous selection")
        local current = assert(this.GetRuntimeRules()[groupKey], "Group icon target disappeared")
        iconDraftGroup, iconDraftProfile = nil, nil
        if not enabled and current.icon == nil then
            iconDraftGroup, iconDraftProfile = groupKey, profile
            this.RefreshGroupsEditor()
        elseif current.iconAutomatic == enabled then
            this.RefreshGroupsEditor()
        else
            this.SetRuleIconAutomatic(groupKey, enabled)
            RefreshIcon()
        end
    end
    ZO_CheckButton_SetToggleFunction(automatic, function(_, enabled) SetAutomatic(enabled) end)
    automaticLabel:SetHandler("OnMouseDown", function() SetAutomatic(not checked) end)
    choose:SetHandler("OnClicked", function()
        assert(selectedGroupName == groupKey and this.GetSettingsProfile() == profile,
            "Group icon action targets a previous selection")
        local current = assert(this.GetRuntimeRules()[groupKey], "Group icon target disappeared")
        assert(not current.iconAutomatic or iconDraftGroup == groupKey and iconDraftProfile == profile,
            "Choose icon is disabled in automatic mode")
        LibTimsUtilities.IconPicker.Open(InventoryCompanion_GroupsWindow, "Select Group Icon",
            current.icon, current.iconColor, function(icon, color)
            assert(selectedGroupName == groupKey and this.GetSettingsProfile() == profile,
                "Group icon selection targets a previous selection")
            iconPickerGroup, iconPickerProfile = nil, nil
            iconDraftGroup, iconDraftProfile = nil, nil
            this.SetRuleIcon(groupKey, icon, color)
            RefreshIcon()
        end, function()
            iconPickerGroup, iconPickerProfile = nil, nil
            if iconDraftGroup == groupKey and iconDraftProfile == profile then
                iconDraftGroup, iconDraftProfile = nil, nil
                if selectedGroupName == groupKey and this.GetSettingsProfile() == profile then
                    this.RefreshGroupsEditor()
                end
            end
        end)
        -- Only now is the picker ours: Open fails while another addon has it open.
        iconPickerGroup, iconPickerProfile = groupKey, profile
    end)
end

local function PopulateSingleGroupPane(activeRules)
    if not selectedGroupName then return end

    local rightPane = InventoryCompanion_GroupsWindowRightPane
    local titleLabel = GetControl(rightPane, "GroupTitleLabel")
    local editBox = GetControl(rightPane, "GroupEditBox")
    local pencilBtn = GetControl(rightPane, "BtnEditGroupName")
    local descLabel = GetControl(rightPane, "DescriptionLabel")

    editBox:SetHidden(true)
    titleLabel:SetHidden(false)
    pencilBtn:SetHidden(false)

    local ruleData = activeRules[selectedGroupName]
    local displayName = ruleData.displayName
    PopulateIconSettings(rightPane, ruleData)

    if selectedGroupName == "miscellaneous" then
        titleLabel:SetText(string.format("Group Name: %s (Special Group)", displayName))

        HideGroupRules(rightPane)

        descLabel:SetText("This is a special catch-all group which collects items not matched by any other active group. It does not use custom pattern rules, but you can customize its display name above.")
        descLabel:SetHidden(false)
    else
        descLabel:SetHidden(true)
        local rules = PrepareGroupRules(rightPane, ruleData)
        titleLabel:SetText(string.format("Group Name: %s (%d patterns/rules)", displayName, rules.count))
        ShowGroupRules(rightPane, rules, selectedGroupName)
    end

    pencilBtn:SetHandler("OnClicked", function() HandlePencilClick(titleLabel, pencilBtn, editBox, activeRules) end)
    editBox:SetHandler("OnFocusLost", function() CommitGroupNameEdit(editBox, titleLabel, pencilBtn) end)
    editBox:SetHandler("OnEnter", function(self)
        self:LoseFocus()
        CommitGroupNameEdit(editBox, titleLabel, pencilBtn)
    end)
end

------------------------------------------------------------------
--	Refresh Groups Editor
------------------------------------------------------------------
local function InitEditItemsButton()
    local btnEditItems = GetControl(InventoryCompanion_GroupsWindow, "BtnEditItems")
	btnEditItems:SetHandler("OnClicked", function() this.OpenEditItemsPanel() end)
    GetControl(InventoryCompanion_GroupsWindow, "BtnAutoCategory"):SetHidden(not this.AutoCategoryIntegration.IsPanelAvailable())
end

local function InitNewGroupButton()
    local topBar = GetControl(InventoryCompanion_GroupsWindow, "TopActionBar")
    local btnNewGroup = GetControl(topBar, "BtnNewGroup")
    
    btnNewGroup:SetHandler("OnClicked", function()
        local timestampKey = string.format("custom_%d", GetGameTimeMilliseconds())
        local uniqueDisplayName = GenerateUniqueGroupName(nil, nil)
        
        this.CreateCustomRule(timestampKey, uniqueDisplayName)
        filterTransferDisabled = true
        searchQuery = ""
        GetControl(GetControl(InventoryCompanion_GroupsWindow, "TopActionBar"), "FindBox"):SetText("")
        
        selectedGroupName = timestampKey
        this.RefreshGroupsEditor()

        local rightPane = InventoryCompanion_GroupsWindowRightPane
        local titleLabel = GetControl(rightPane, "GroupTitleLabel")
        local editBox = GetControl(rightPane, "GroupEditBox")
        local pencilBtn = GetControl(rightPane, "BtnEditGroupName")

        editBox:SetText(uniqueDisplayName)
        titleLabel:SetHidden(true)
        pencilBtn:SetHidden(true)
        editBox:SetHidden(false)
        editBox:TakeFocus()
        editBox:SelectAll()

        this.RefreshItemTrackerPanel()
    end)
end

local function InitToolbar()
    InitEditItemsButton()
    InitNewGroupButton()
    local heading = GetControl(GetControl(InventoryCompanion_GroupsWindow, "GroupHeaders"), "Transfer")
    heading:SetHandler("OnMouseEnter", function(control)
        InitializeTooltip(InformationTooltip, control, TOP, 0, -5)
        InformationTooltip:AddLine("Groups switched On appear in the Quick Transfers panel, which you can open at a bank or house chest. Move eligible matching items between your backpack and storage.")
    end)
    local function HideInfoTooltip(control)
        if InformationTooltip:GetOwner() == control then ClearTooltip(InformationTooltip) end
    end
    heading:SetHandler("OnMouseExit", HideInfoTooltip)
    heading:SetHandler("OnEffectivelyHidden", HideInfoTooltip)
    local bar = GetControl(InventoryCompanion_GroupsWindow, "TopActionBar")
    for _, entry in ipairs({ { "Enabled", filterTransferEnabled }, { "Disabled", filterTransferDisabled } }) do
        local check = GetControl(bar, "FilterTransfer" .. entry[1])
        local label = GetControl(bar, "FilterTransfer" .. entry[1] .. "Label")
        ZO_CheckButton_SetCheckState(check, entry[2])
        local function SetFilter(enabled)
            if entry[1] == "Enabled" then filterTransferEnabled = enabled else filterTransferDisabled = enabled end
            this.RefreshGroupsEditor()
        end
        ZO_CheckButton_SetToggleFunction(check, function(_, enabled) SetFilter(enabled) end)
        label:SetHandler("OnMouseDown", function()
            SetFilter(not (entry[1] == "Enabled" and filterTransferEnabled
                or entry[1] == "Disabled" and filterTransferDisabled))
        end)
    end
    GetControl(GetControl(InventoryCompanion_GroupsWindow, "TopActionBar"), "FindBox"):SetHandler(
        "OnTextChanged", function(control)
            searchQuery = control:GetText():match("^%s*(.-)%s*$"):lower()
            this.RefreshGroupsEditor()
        end)
end

function this.RefreshGroupsEditor()
    InitToolbar()

    local groupNames, activeRules = GetSortedGroupNames()

    PopulateGroupListPane(groupNames, activeRules)
    if iconDraftGroup and (iconDraftGroup ~= selectedGroupName
        or iconDraftProfile ~= this.GetSettingsProfile()) then
        iconDraftGroup, iconDraftProfile = nil, nil
    end
    if iconPickerGroup and (iconPickerGroup ~= selectedGroupName
        or iconPickerProfile ~= this.GetSettingsProfile()) then
        LibTimsUtilities.IconPicker.Cancel()
        iconPickerGroup, iconPickerProfile = nil, nil
    end
    ClearDepartedDrafts(selectedGroupName)
    InventoryCompanion_GroupsWindowRightPane:SetHidden(selectedGroupName == nil)
    if selectedGroupName then
        PopulateSingleGroupPane(activeRules)
        SetActionButtons(activeRules)
    end
    this.UpdateEventRegistry()
    this.RefreshEditorChrome(InventoryCompanion_GroupsWindow, "groups")
end
this.Changes.SignUp("Groups", function() this.RefreshGroupsEditor() end)
this.Changes.SignUp("MarkerAvailability", function() this.RefreshGroupsEditor() end)

------------------------------------------------------------------
-- Scene Integration & Endpoints
------------------------------------------------------------------
local groupsScene = ZO_Scene:New("InventoryCompanion_GroupsScene", SCENE_MANAGER)
groupsScene:AddFragment(ZO_FadeSceneFragment:New(InventoryCompanion_GroupsWindow))

--these don't seem to ever fire...
groupsScene:RegisterCallback(SCENE_SHOWING, function()
    SetGameCameraUIMode(true)
    this.RefreshGroupsEditor()
	this.UpdateEditorLayout()
end)

groupsScene:RegisterCallback(SCENE_HIDDEN, function()
    SetGameCameraUIMode(false)
	this.UpdateEditorLayout()
end)

-- ...so I put these in
InventoryCompanion_GroupsWindow:SetHandler("OnEffectivelyShown", function()
    filterTransferEnabled, filterTransferDisabled = true, true
    filteredSelectionCleared = false
    SetGameCameraUIMode(true)
    this.RefreshGroupsEditor()
    this.UpdateEditorLayout()
end)

InventoryCompanion_GroupsWindow:SetHandler("OnEffectivelyHidden", function()
    iconDraftGroup, iconDraftProfile = nil, nil
    if iconPickerGroup then -- The picker is shared: leave one that another addon opened.
        LibTimsUtilities.IconPicker.Cancel()
        iconPickerGroup, iconPickerProfile = nil, nil
    end
    ClearMarkerDrafts()
    ClearFilterDrafts()
    ClearPatternDrafts()
    this.EndEditorVisit(InventoryCompanion_GroupsWindow)
    SetGameCameraUIMode(false)
    this.UpdateEditorLayout()
end)
------------------------------------------------------------------
-- Custom Confirmation Dialog Registrations
------------------------------------------------------------------
local function RestoreCursor()
    zo_callLater(function() SetGameCameraUIMode(true) end, 50)
end

LibTimsUtilities.RegisterConfirmation("InventoryCompanion_CONFIRM_DELETE_GROUP_DIALOG", {
    title = "Confirm Group Deletion",
    text = function(data)
        return string.format(
            "Are you sure you want to delete the custom group '%s'?\n\n|cFF5252This action cannot be undone.|r",
            data.groupName
        )
    end,
    confirmText = "Delete",
    onConfirm = function(data)
        this.DeleteCustomRule(data.groupId)
        selectedGroupName = nil
        this.RefreshGroupsEditor()
        this.RefreshItemTrackerPanel()
        RestoreCursor()
    end,
    onDecline = RestoreCursor,
})

LibTimsUtilities.RegisterConfirmation("InventoryCompanion_CONFIRM_RESET_GROUP_DIALOG", {
    title = "Confirm Group Reset",
    text = function(data)
        return string.format(
            "Are you sure you want to reset the name, patterns and markers for '%s' to their defaults?\n\n|cFF5252Its custom name, pattern and marker edits will be cleared. Display settings will be kept.|r",
            data.groupName
        )
    end,
    confirmText = "Reset",
    onConfirm = function(data)
        local groupId = data.groupId
        assert(type(groupId) == "string" and groupId ~= "", "Reset dialog requires a group ID")
        this.ResetRule(groupId)
        this.RefreshGroupsEditor()
        this.RefreshItemTrackerPanel()
        RestoreCursor()
    end,
    onDecline = RestoreCursor,
})

local function GetSelectedGroupName()
    return selectedGroupName
end

local groupsTab = {}
this.GroupsTab = groupsTab
groupsTab.GetSelectedGroupName = GetSelectedGroupName
groupsTab.SetActionButtons = SetActionButtons
