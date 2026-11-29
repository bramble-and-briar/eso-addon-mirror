local this = InventoryCompanion

local groupRows = {}
local patternRows = {}
local markerRows = {}
local draftMarkers = {}
local draftGroupName
local draftProfile
local lastMarkerMetadataError
local patternDrafts = {}
local patternDraftGroup
local patternDraftProfile
local patternDraftRules
local patternExclusionDivider
local selectedGroupName = nil
local searchQuery = ""
local SetActionButtons

------------------------------------------------------------------
-- Constants
------------------------------------------------------------------
local constants = {
    newGroupBaseName = "New Group",
	quirkyNameList = {"%s","Another %s", "Yet another %s", "Now you are starting to annoy me"}
}

------------------------------------------------------------------
-- Sanitization & Commit Logic
------------------------------------------------------------------
local function SanitizeGroupName(name)
    -- Trim whitespace
    name = name:match("^%s*(.-)%s*$")
    -- Strip control characters (\0-\31, \127)
    name = name:gsub("[%z\1-\31\127]", "")
    -- Escape pipes (| to ||) to prevent ESO formatting injection
    name = name:gsub("|", "||")
    return name
end

local function GetSortedGroupNames()
    local activeRules = this.GetActiveTrackedRules(true)
    local groupNames = {}
    for name in pairs(activeRules) do
        if not activeRules[name].isInactive
            and (searchQuery == "" or activeRules[name].displayName:lower():find(searchQuery, 1, true)) then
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
        selectedGroupName = groupName
        this.RefreshGroupsEditor()
    end)
end

local function PopulateGroupListPane(groupNames, activeRules)
    HideAllGroupRows()

    local scrollChild = GetControl(InventoryCompanion_GroupsWindowLeftPane, "ScrollChild")
    assert(scrollChild, "Groups editor is missing its group-list ScrollChild")

    if not selectedGroupName or not activeRules[selectedGroupName] or activeRules[selectedGroupName].isInactive then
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
    local sanitized = SanitizeGroupName(rawText)

    if sanitized == "" then
        this.Utils.UserWarning("Group name cannot be empty. Changes reverted.")
        editBox:SetHidden(true)
        titleLabel:SetHidden(false)
        pencilBtn:SetHidden(false)
        this.RefreshGroupsEditor()
        return
    end

    local finalName = GenerateUniqueGroupName(sanitized, selectedGroupName)

    if finalName ~= sanitized then
        this.Utils.UserMessage(string.format("Group name already exists. Automatically renamed to '%s'.", finalName))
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

------------------------------------------------------------------
-- PopulateSingleGroupPane (Pattern Helpers & Handlers)
------------------------------------------------------------------
local function HideAllPatternRows()
    for _, row in ipairs(patternRows) do
        row:SetHidden(true)
    end
    for _, row in ipairs(markerRows) do
        row:SetHidden(true)
    end
    if patternExclusionDivider then patternExclusionDivider:SetHidden(true) end
end

local function GetOrCreatePatternRow(scrollChild, index)
    local row = patternRows[index]
    if not row then
        row = CreateControlFromVirtual("InventoryCompanion_PatternEditRow_", scrollChild, "InventoryCompanion_PatternEditRow_Template", index)
        table.insert(patternRows, row)
    end
    return row
end

local function GetOrCreatePatternExclusionDivider(scrollChild)
    if not patternExclusionDivider then
        patternExclusionDivider = CreateControlFromVirtual(
            "InventoryCompanion_PatternExclusionDivider_", scrollChild,
            "InventoryCompanion_PatternExclusionDivider_Template", 1)
    end
    return patternExclusionDivider
end

local function DecodePatternRows(patterns)
    local includes, excludes = {}, {}
    local suffix = this.constants.RULE_PATTERN_EXCLUSION_SUFFIX
    for _, storedPattern in ipairs(patterns) do
        local isExclusion = storedPattern:sub(-#suffix) == suffix
        local pattern = isExclusion and storedPattern:sub(1, #storedPattern - #suffix) or storedPattern
        table.insert(isExclusion and excludes or includes, {
            pattern = pattern,
            isExclusion = isExclusion,
            lastSavedPattern = pattern,
        })
    end
    for _, row in ipairs(excludes) do table.insert(includes, row) end
    return includes, #includes - #excludes
end

local function EncodePatternRows(rows)
    local patterns = {}
    local suffix = this.constants.RULE_PATTERN_EXCLUSION_SUFFIX
    for _, row in ipairs(rows) do
        assert(type(row.pattern) == "string", "Pattern row text must be a string")
        assert(row.pattern:sub(-#suffix) ~= suffix, "Pattern text cannot end with the reserved exclusion marker")
        table.insert(patterns, row.pattern .. (row.isExclusion and suffix or ""))
    end
    return patterns
end

local function ClearPatternDrafts()
    patternDrafts = {}
    patternDraftGroup = nil
    patternDraftProfile = nil
    patternDraftRules = nil
end

local function PatternDraftKey(row)
    return (row.isExclusion and "-" or "+") .. row.lastSavedPattern
end

local function SaveRulePatterns(groupName, rows)
    this.UpdateRulePatterns(groupName, EncodePatternRows(rows))
    for _, row in ipairs(rows) do row.lastSavedPattern = row.pattern end
    ClearPatternDrafts()
    this.RefreshEditorChrome(InventoryCompanion_GroupsWindow, "groups")
end

local function HandlePatternTextChanged(self, row, targetGroup)
    row.pattern = self:GetText()
    if targetGroup == selectedGroupName then
        local profile = this.GetSettingsProfile()
        if patternDraftGroup ~= targetGroup or patternDraftProfile ~= profile
            or patternDraftRules ~= profile.trackedRules then
            ClearPatternDrafts()
            patternDraftGroup, patternDraftProfile, patternDraftRules = targetGroup, profile, profile.trackedRules
        end
        patternDrafts[PatternDraftKey(row)] = row.pattern ~= row.lastSavedPattern and row.pattern or nil
    end
end

local function HandlePatternFocusLost(self, row, rows, targetGroup)
    local pattern = self:GetText()
    local suffix = this.constants.RULE_PATTERN_EXCLUSION_SUFFIX
    if pattern:sub(-#suffix) == suffix then
        this.Utils.UserWarning("Pattern text cannot end with the reserved exclusion marker.")
        row.pattern = row.lastSavedPattern
        self:SetText(row.pattern)
        patternDrafts[PatternDraftKey(row)] = nil
        return
    end
    row.pattern = pattern

    if targetGroup == selectedGroupName then
        SaveRulePatterns(targetGroup, rows)
        this.RefreshItemTrackerPanel()
        SetActionButtons(this.GetActiveTrackedRules(true))
    end
end

local function HandlePatternDelete(rows, index, targetGroup)
    table.remove(rows, index)
    SaveRulePatterns(targetGroup, rows)
    this.RefreshGroupsEditor()
    this.RefreshItemTrackerPanel()
end

local function HandleAddRule(rows, targetGroup)
    table.insert(rows, { pattern = "", isExclusion = false, lastSavedPattern = "" })
    SaveRulePatterns(targetGroup, rows)
    this.RefreshGroupsEditor()
end

local function SetPatternKindLabel(label, isExclusion)
    if isExclusion then
        label:SetTexture("EsoUI/Art/Bank/bank_tabicon_withdraw_up.dds")
        label:SetColor(1.0, 0.3, 0.3, 1.0)
    else
        label:SetTexture("EsoUI/Art/Bank/bank_tabicon_deposit_up.dds")
        label:SetColor(0.2, 0.8, 0.4, 1.0)
    end
end

local function ShowPatternKindTooltip(control, row, isAction)
    local subject = row.isMarker and "marker" or "pattern"
    InitializeTooltip(InformationTooltip, control, TOP, 0, -5)
    if isAction then
        InformationTooltip:AddLine(row.isExclusion and "Make this an Include rule" or "Make this an Exclude rule",
            "ZoFontGame", 1, 1, 1, 1)
        InformationTooltip:AddLine(row.isExclusion
            and ("The " .. subject .. " will move above the Exclusions section.")
            or ("The " .. subject .. " will move to the Exclusions section below."),
            "ZoFontGame", 0.8, 0.8, 0.8, 1)
    else
        InformationTooltip:AddLine(row.isExclusion and "Exclude rule" or "Include rule",
            "ZoFontGame", 1, 1, 1, 1)
        InformationTooltip:AddLine(row.isExclusion
            and ("This " .. subject .. " removes matching items from this group.")
            or ("Matching this " .. subject .. " adds an item to this group."),
            "ZoFontGame", 0.8, 0.8, 0.8, 1)
    end
end

local function ShowPatternDeleteTooltip(control, row)
    InitializeTooltip(InformationTooltip, control, TOP, 0, -5)
    InformationTooltip:AddLine("Remove pattern", "ZoFontGame", 1, 1, 1, 1)
    InformationTooltip:AddLine("Remove this " .. (row.isExclusion and "Exclude" or "Include")
        .. " rule from the group.", "ZoFontGame", 0.8, 0.8, 0.8, 1)
end

local function HandlePatternKindToggle(label, row, rows, targetGroup)
    row.isExclusion = not row.isExclusion
    SetPatternKindLabel(label, row.isExclusion)
    if targetGroup == selectedGroupName then
        SaveRulePatterns(targetGroup, rows)
        this.RefreshGroupsEditor()
        this.RefreshItemTrackerPanel()
    end
end

local function ClearMarkerDrafts()
    draftMarkers = {}
    draftGroupName = nil
    draftProfile = nil
end

local function AddMarkerDraft(groupName, profile)
    draftGroupName, draftProfile = groupName, profile
    local draft = { isExclusion = false }
    draftMarkers[#draftMarkers + 1] = draft
    return draft
end

local function ClearDepartedMarkerDrafts(groupName, profile)
    if draftGroupName and (draftGroupName ~= groupName or draftProfile ~= profile) then
        ClearMarkerDrafts()
    end
end

local function RemoveMarkerDraft(draft)
    for index, value in ipairs(draftMarkers) do
        if value == draft then
            table.remove(draftMarkers, index)
            return
        end
    end
    error("Unknown marker draft")
end

local function RemoveMarker(list, markerId)
    for index = #list, 1, -1 do
        if list[index] == markerId then table.remove(list, index) end
    end
end

local function SaveMarkerChange(groupName, oldId, oldKind, newId, newKind)
    local rule = this.GetActiveTrackedRules(true)[groupName]
    assert(rule ~= nil, "Marker edit references an unavailable group: " .. groupName)
    local conditions = { include = {}, exclude = {} }
    if rule.markerConditions then
        for _, kind in ipairs({ "include", "exclude" }) do
            for _, markerId in ipairs(rule.markerConditions[kind]) do
                conditions[kind][#conditions[kind] + 1] = markerId
            end
        end
    end
    if oldId then RemoveMarker(conditions[oldKind], oldId) end
    if newId then
        RemoveMarker(conditions.include, newId)
        RemoveMarker(conditions.exclude, newId)
        conditions[newKind][#conditions[newKind] + 1] = newId
    end
    if #conditions.include + #conditions.exclude == 0 then conditions = nil end
    this.UpdateRuleMarkerConditions(groupName, conditions)
    this.RefreshGroupsEditor()
    this.RefreshItemTrackerPanel()
    this.StartTrackerMarkerPolling()
end

-- Called only inside the acceptance runner's isolated profile/side-effect scope.
function this.RunGroupMarkerAcceptanceTests()
    local originalDrafts, originalGroup, originalProfile = draftMarkers, draftGroupName, draftProfile
    local results = {}
    local function Run(name, callback)
        local ok, err = pcall(callback)
        results[#results + 1] = (ok and "PASS " or "FAIL ") .. "Acceptance editor: " .. name
            .. (ok and "" or ": " .. tostring(err))
    end
    ClearMarkerDrafts()
    Run("add, replace, deduplicate, move and delete markers", function()
        local key = "acceptance"
        SaveMarkerChange(key, nil, nil, 1, "include")
        SaveMarkerChange(key, nil, nil, 2, "include")
        SaveMarkerChange(key, 1, "include", 2, "exclude")
        local conditions = this.GetRuntimeRules()[key].markerConditions
        assert(#conditions.include == 0 and #conditions.exclude == 1 and conditions.exclude[1] == 2)
        SaveMarkerChange(key, 2, "exclude", 2, "include")
        conditions = this.GetRuntimeRules()[key].markerConditions
        assert(#conditions.include == 1 and conditions.include[1] == 2 and #conditions.exclude == 0)
        SaveMarkerChange(key, 2, "include", nil, nil)
        assert(this.GetRuntimeRules()[key].markerConditions == nil)
    end)
    Run("drafts stay unsaved and clear on group/profile departure and close", function()
        local before = this.CopySavedValue(this.GetSettingsProfile())
        local profile = this.GetSettingsProfile()
        local draft = AddMarkerDraft("acceptance", profile)
        assert(#draftMarkers == 1 and draft.isExclusion == false)
        ClearDepartedMarkerDrafts("acceptance", profile)
        assert(#draftMarkers == 1)
        RemoveMarkerDraft(draft)
        assert(#draftMarkers == 0)
        AddMarkerDraft("acceptance", profile)
        ClearDepartedMarkerDrafts("another", profile)
        assert(#draftMarkers == 0)
        AddMarkerDraft("acceptance", profile)
        ClearDepartedMarkerDrafts("acceptance", {})
        assert(#draftMarkers == 0)
        AddMarkerDraft("acceptance", profile)
        ClearMarkerDrafts()
        assert(#draftMarkers == 0 and draftGroupName == nil and draftProfile == nil)
        assert(this.SavedValuesEqual(before, profile), "Draft changed saved profile")
    end)
    draftMarkers, draftGroupName, draftProfile = originalDrafts, originalGroup, originalProfile
    return results
end

local function GetOrCreateMarkerRow(scrollChild, index)
    local row = markerRows[index]
    if not row then
        row = CreateControlFromVirtual("InventoryCompanion_MarkerEditRow_", scrollChild,
            "InventoryCompanion_MarkerEditRow_Template", index)
        markerRows[index] = row
    end
    return row
end

local function PopulateMarkerRow(row, marker, choices, groupName)
    local kind = marker.isExclusion and "exclude" or "include"
    local label = GetControl(row, "LblKind")
    SetPatternKindLabel(label, marker.isExclusion)
    label:SetHandler("OnMouseEnter", function(control) ShowPatternKindTooltip(control, marker, false) end)
    label:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)

    local combo = ZO_ComboBox_ObjectFromContainer(GetControl(row, "Marker"))
    assert(combo, "Groups editor is missing a marker selector")
    combo:SetSortsItems(false)
    combo:ClearItems()
    local selectedLabel
    if not marker.markerId then
        selectedLabel = "|t20:20:EsoUI/Art/Miscellaneous/help_icon.dds|t Select a marker"
    end
    for _, choice in ipairs(choices) do
        if choice.id == marker.markerId then
            selectedLabel = choice.label
        else
            local entry = combo:CreateItemEntry(choice.label, function(_, _, itemData, selectionChanged)
                if not selectionChanged then return end
                assert(itemData and itemData.markerId, "Marker selection is missing its ID")
                if this.accountWide.fcoIntegrationState ~= "enabled" or not this.FCOItemSaver.IsReady()
                    or not this.FCOItemSaver.IsMarkerIdAvailable(itemData.markerId) then
                    this.Utils.UserError("The selected FCO marker is no longer available.", "FCO")
                    this.RefreshGroupsEditor()
                    return
                end
                if marker.draft then RemoveMarkerDraft(marker.draft) end
                SaveMarkerChange(groupName, marker.markerId, kind, itemData.markerId, kind)
            end)
            entry.markerId = choice.id
            combo:AddItem(entry)
        end
    end
    if marker.markerId and not selectedLabel then
        selectedLabel = "FCO marker " .. marker.markerId .. " (name unavailable)"
    end
    combo:SetSelectedItem(selectedLabel)

    local button = GetControl(row, "BtnKind")
    button:SetNormalTexture("EsoUI/Art/CharacterWindow/swap_button_up.dds")
    button:SetPressedTexture("EsoUI/Art/CharacterWindow/swap_button_down.dds")
    button:SetMouseOverTexture("EsoUI/Art/CharacterWindow/swap_button_over.dds")
    button:SetDisabledTexture("EsoUI/Art/CharacterWindow/swap_button_disabled.dds")
    button:SetHandler("OnClicked", function()
        ClearTooltip(InformationTooltip)
        if marker.draft then
            marker.draft.isExclusion = not marker.draft.isExclusion
            this.RefreshGroupsEditor()
        else
            SaveMarkerChange(groupName, marker.markerId, kind, marker.markerId,
                marker.isExclusion and "include" or "exclude")
        end
    end)
    button:SetHandler("OnMouseEnter", function(control) ShowPatternKindTooltip(control, marker, true) end)
    button:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)

    local delete = GetControl(row, "BtnDelete")
    delete:SetHandler("OnClicked", function()
        if marker.draft then
            RemoveMarkerDraft(marker.draft)
            this.RefreshGroupsEditor()
        else
            SaveMarkerChange(groupName, marker.markerId, kind, nil, nil)
        end
    end)
    delete:SetHandler("OnMouseEnter", function(control)
        InitializeTooltip(InformationTooltip, control, TOP, 0, -5)
        InformationTooltip:AddLine("Remove marker", "ZoFontGame", 1, 1, 1, 1)
        InformationTooltip:AddLine("Remove this " .. (marker.isExclusion and "Exclude" or "Include")
            .. " rule from the group.", "ZoFontGame", 0.8, 0.8, 0.8, 1)
    end)
    delete:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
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

local function PopulateSingleGroupPane(activeRules)
    if not selectedGroupName then return end

    local rightPane = InventoryCompanion_GroupsWindowRightPane
    local titleLabel = GetControl(rightPane, "GroupTitleLabel")
    local editBox = GetControl(rightPane, "GroupEditBox")
    local pencilBtn = GetControl(rightPane, "BtnEditGroupName")
    local descLabel = GetControl(rightPane, "DescriptionLabel")
    local patternScrollContainer = GetControl(rightPane, "PatternScrollContainer")
    local btnAddRule = GetControl(rightPane, "BtnAddRule")
    local btnAddMarker = GetControl(rightPane, "BtnAddMarker")

    editBox:SetHidden(true)
    titleLabel:SetHidden(false)
    pencilBtn:SetHidden(false)

    local ruleData = activeRules[selectedGroupName]
    local displayName = ruleData.displayName

    if selectedGroupName == "miscellaneous" then
        titleLabel:SetText(string.format("Group Name: %s (Special Group)", displayName))

        patternScrollContainer:SetHidden(true)
        btnAddRule:SetHidden(true)
        btnAddMarker:SetHidden(true)
        HideAllPatternRows()

        descLabel:SetText("This is a special catch-all group which collects items not matched by any other active group. It does not use custom pattern rules, but you can customize its display name above.")
        descLabel:SetHidden(false)
    else
        descLabel:SetHidden(true)
        patternScrollContainer:SetHidden(false)
        btnAddRule:SetHidden(false)

        local rows = DecodePatternRows(ruleData.patterns)
        local retainedDrafts = {}
        for _, row in ipairs(rows) do
            local key = PatternDraftKey(row)
            local draft = patternDrafts[key]
            if draft ~= nil then
                row.pattern = draft
                retainedDrafts[key] = draft
            end
        end
        patternDrafts = retainedDrafts
        local state = this.accountWide.fcoIntegrationState
        local canSelect = state == "enabled" and this.FCOItemSaver.IsReady()
        local choices = {}
        if canSelect then
            local reason
            choices, reason = this.FCOItemSaver.GetAvailableMarkerChoices()
            if not choices then
                assert(type(reason) == "string" and reason ~= "", "Missing FCO marker metadata error")
                if lastMarkerMetadataError ~= reason then
                    this.Utils.UserError(reason, "FCO")
                    lastMarkerMetadataError = reason
                end
                choices = {}
                canSelect = false
            else
                lastMarkerMetadataError = nil
            end
        end
        btnAddMarker:SetHidden(state == "off")
        btnAddMarker:SetEnabled(canSelect)
        btnAddMarker:SetHandler("OnClicked", function()
            if this.accountWide.fcoIntegrationState ~= "enabled" or not this.FCOItemSaver.IsReady() then
                this.Utils.UserError("FCO ItemSaver is no longer available.", "FCO")
                this.RefreshGroupsEditor()
                return
            end
            AddMarkerDraft(selectedGroupName, this.GetSettingsProfile())
            this.RefreshGroupsEditor()
        end)

        local markerNames, markers = {}, { include = {}, exclude = {} }
        for _, choice in ipairs(choices) do markerNames[choice.id] = choice.name end
        if ruleData.markerConditions then
            for _, kind in ipairs({ "include", "exclude" }) do
                for _, markerId in ipairs(ruleData.markerConditions[kind]) do
                    markers[kind][#markers[kind] + 1] = {
                        isMarker = true, markerId = markerId, isExclusion = kind == "exclude",
                    }
                end
                table.sort(markers[kind], function(a, b)
                    local aName = (markerNames[a.markerId] or ""):lower()
                    local bName = (markerNames[b.markerId] or ""):lower()
                    if aName == bName then return a.markerId < b.markerId end
                    return aName < bName
                end)
            end
        end
        for _, draft in ipairs(draftMarkers) do
            local kind = draft.isExclusion and "exclude" or "include"
            markers[kind][#markers[kind] + 1] = {
                isMarker = true, isExclusion = draft.isExclusion, draft = draft,
            }
        end

        titleLabel:SetText(string.format("Group Name: %s (%d patterns/rules)", displayName,
            #rows + #markers.include + #markers.exclude))

        HideAllPatternRows()
        local patternScrollChild = GetControl(patternScrollContainer, "ScrollChild")
        local rowHeight = 36
        local offsetY = 0
        local markerIndex = 0
        for _, section in ipairs({ "include", "exclude" }) do
            if section == "exclude" and offsetY > 0 then
                local hasExclusions = #markers.exclude > 0
                for _, patternRow in ipairs(rows) do
                    if patternRow.isExclusion then hasExclusions = true; break end
                end
                if hasExclusions then
                local divider = GetOrCreatePatternExclusionDivider(patternScrollChild)
                divider:ClearAnchors()
                divider:SetAnchor(TOPLEFT, patternScrollChild, TOPLEFT, 0, offsetY)
                divider:SetHidden(false)
                offsetY = offsetY + 28
                end
            end
        for i, patternRow in ipairs(rows) do
          if patternRow.isExclusion == (section == "exclude") then
            local row = GetOrCreatePatternRow(patternScrollChild, i)
            row:ClearAnchors()
            row:SetAnchor(TOPLEFT, patternScrollChild, TOPLEFT, 0, offsetY)
            row:SetHidden(false)
            offsetY = offsetY + rowHeight

            local rowEditBox = GetControl(row, "Edit")
            rowEditBox:SetHandler("OnTextChanged", nil)
            rowEditBox:SetHandler("OnFocusLost", nil)
            rowEditBox:SetText(patternRow.pattern)
            
            local targetGroup = selectedGroupName

            rowEditBox:SetHandler("OnTextChanged", function(self)
                HandlePatternTextChanged(self, patternRow, targetGroup)
            end)
            rowEditBox:SetHandler("OnFocusLost", function(self)
                HandlePatternFocusLost(self, patternRow, rows, targetGroup)
            end)

            local lblKind = GetControl(row, "LblKind")
            SetPatternKindLabel(lblKind, patternRow.isExclusion)
            lblKind:SetHandler("OnMouseEnter", function(self)
                ShowPatternKindTooltip(self, patternRow, false)
            end)
            lblKind:SetHandler("OnMouseExit", function()
                ClearTooltip(InformationTooltip)
            end)
            local btnKind = GetControl(row, "BtnKind")
            btnKind:SetNormalTexture("EsoUI/Art/CharacterWindow/swap_button_up.dds")
            btnKind:SetPressedTexture("EsoUI/Art/CharacterWindow/swap_button_down.dds")
            btnKind:SetMouseOverTexture("EsoUI/Art/CharacterWindow/swap_button_over.dds")
            btnKind:SetDisabledTexture("EsoUI/Art/CharacterWindow/swap_button_disabled.dds")
            btnKind:SetHandler("OnClicked", function()
                ClearTooltip(InformationTooltip)
                HandlePatternKindToggle(lblKind, patternRow, rows, targetGroup)
            end)
            btnKind:SetHandler("OnMouseEnter", function(self)
                ShowPatternKindTooltip(self, patternRow, true)
            end)
            btnKind:SetHandler("OnMouseExit", function()
                ClearTooltip(InformationTooltip)
            end)

            local btnDelete = GetControl(row, "BtnDelete")
            btnDelete:SetHandler("OnClicked", function() HandlePatternDelete(rows, i, targetGroup) end)
            btnDelete:SetHandler("OnMouseEnter", function(self)
                ShowPatternDeleteTooltip(self, patternRow)
            end)
            btnDelete:SetHandler("OnMouseExit", function()
                ClearTooltip(InformationTooltip)
            end)
          end
        end
        for _, marker in ipairs(markers[section]) do
            markerIndex = markerIndex + 1
            local row = GetOrCreateMarkerRow(patternScrollChild, markerIndex)
            row:ClearAnchors()
            row:SetAnchor(TOPLEFT, patternScrollChild, TOPLEFT, 0, offsetY)
            row:SetHidden(false)
            offsetY = offsetY + rowHeight
            PopulateMarkerRow(row, marker, choices, selectedGroupName)
        end
        end

        btnAddRule:SetHandler("OnClicked", function() HandleAddRule(rows, selectedGroupName) end)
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
    ClearDepartedMarkerDrafts(selectedGroupName, this.GetSettingsProfile())
    if patternDraftGroup and (patternDraftGroup ~= selectedGroupName
        or patternDraftProfile ~= this.GetSettingsProfile()
        or patternDraftRules ~= patternDraftProfile.trackedRules) then
        ClearPatternDrafts()
    end
    InventoryCompanion_GroupsWindowRightPane:SetHidden(selectedGroupName == nil)
    if selectedGroupName then
        PopulateSingleGroupPane(activeRules)
        SetActionButtons(activeRules)
    end
    this.UpdateEventRegistry()
    this.RefreshEditorChrome(InventoryCompanion_GroupsWindow, "groups")
end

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
    SetGameCameraUIMode(true)
    this.RefreshGroupsEditor()
    this.UpdateEditorLayout()
end)

InventoryCompanion_GroupsWindow:SetHandler("OnEffectivelyHidden", function()
    ClearMarkerDrafts()
    ClearPatternDrafts()
    this.EndEditorVisit(InventoryCompanion_GroupsWindow)
    SetGameCameraUIMode(false)
    this.UpdateEditorLayout()
end)
------------------------------------------------------------------
-- Custom Confirmation Dialog Registrations
------------------------------------------------------------------
local function DoDeleteGroup(dialog)
    local data = dialog.data
    this.DeleteCustomRule(data.groupId)
    selectedGroupName = nil
    this.RefreshGroupsEditor()
    this.RefreshItemTrackerPanel()
    
    zo_callLater(function() SetGameCameraUIMode(true) end, 50)
end

local function DoResetGroup(dialog)
    -- Support dialog.data being either a table with .groupId or a direct string key
    local groupId = type(dialog.data) == "table" and dialog.data.groupId or dialog.data
    assert(type(groupId) == "string" and groupId ~= "", "Reset dialog requires a group ID")
    
    this.ResetRule(groupId)
    
    this.RefreshGroupsEditor()
    this.RefreshItemTrackerPanel()
    
    zo_callLater(function() SetGameCameraUIMode(true) end, 50)
end

ZO_Dialogs_RegisterCustomDialog("InventoryCompanion_CONFIRM_DELETE_GROUP_DIALOG", {
    gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
    title = { text = "Confirm Group Deletion" },
    mainText = {
        text = function(dialog)
            local data = dialog.data
            return string.format(
                "Are you sure you want to delete the custom group '%s'?\n\n|cFF5252This action cannot be undone.|r",
                data.groupName
            )
        end
    },
    buttons = {
        [1] = {
            text = "Delete",
            callback = DoDeleteGroup
        },
        [2] = {
            text = SI_DIALOG_CANCEL,
            callback = function(dialog)
                zo_callLater(function() SetGameCameraUIMode(true) end, 50)
            end
        }
    }
})

ZO_Dialogs_RegisterCustomDialog("InventoryCompanion_CONFIRM_RESET_GROUP_DIALOG", {
    gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
    title = { text = "Confirm Group Reset" },
    mainText = {
        text = function(dialog)
            local data = dialog.data
            return string.format(
                "Are you sure you want to reset the name, patterns and markers for '%s' to their defaults?\n\n|cFF5252Its custom name, pattern and marker edits will be cleared. Display settings will be kept.|r",
                data.groupName
            )
        end
    },
    buttons = {
        [1] = {
            text = "Reset",
            callback = DoResetGroup
        },
        [2] = {
            text = SI_DIALOG_CANCEL,
            callback = function(dialog)
                zo_callLater(function() SetGameCameraUIMode(true) end, 50)
            end
        }
    }
})