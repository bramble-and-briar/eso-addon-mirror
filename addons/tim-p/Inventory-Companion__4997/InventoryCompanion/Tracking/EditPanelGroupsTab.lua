local this = InventoryCompanion

local groupRows = {}
local patternRows = {}
local markerRows = {}
local filterRows = {}
local draftMarkers = {}
local draftFilters = {}
local filterDraftGroup, filterDraftProfile, filterDraftRules, editingFilter
local draftGroupName
local draftProfile
local lastMarkerMetadataError
local patternDrafts = {}
local patternDraftGroup
local patternDraftProfile
local patternDraftRules
local ruleSections = {}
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
    for _, row in ipairs(filterRows) do
        row:SetHidden(true)
        row.filterToken = nil
    end
    for _, section in ipairs(ruleSections) do section:SetHidden(true) end
end

local function GetOrCreatePatternRow(scrollChild, index)
    local row = patternRows[index]
    if not row then
        row = CreateControlFromVirtual("InventoryCompanion_PatternEditRow_", scrollChild, "InventoryCompanion_PatternEditRow_Template", index)
        table.insert(patternRows, row)
    end
    return row
end

local function GetOrCreateRuleSection(scrollChild, index)
    if not ruleSections[index] then
        ruleSections[index] = CreateControlFromVirtual(
            "InventoryCompanion_GroupRuleSection_", scrollChild,
            "InventoryCompanion_GroupRuleSection_Template", index)
    end
    return ruleSections[index]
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
    local subject = row.isMarker and "marker" or row.isFilter and "filter" or "pattern"
    InitializeTooltip(InformationTooltip, control, TOP, 0, -5)
    if isAction then
        InformationTooltip:AddLine(row.isExclusion and "Make this an Include rule" or "Make this an Exclude rule",
            "ZoFontGame", 1, 1, 1, 1)
    else
        InformationTooltip:AddLine(row.isExclusion and "Exclude rule" or "Include rule",
            "ZoFontGame", 1, 1, 1, 1)
        InformationTooltip:AddLine(row.isExclusion
            and ("This " .. subject .. " removes matching items from this group.")
            or ("Matching this " .. subject .. " adds an item to this group."),
            "ZoFontGame", 0.8, 0.8, 0.8, 1)
    end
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
end

local function ClearFilterDrafts()
    draftFilters = {}
    filterDraftGroup, filterDraftProfile, filterDraftRules, editingFilter = nil, nil, nil, nil
end

local function RemoveFilterDraft(draft)
    for index, value in ipairs(draftFilters) do
        if value == draft then table.remove(draftFilters, index); return end
    end
    error("Unknown filter draft")
end

local function SameFilter(a, b)
    return a.id == b.id and a.characterName == b.characterName
end

local function RemoveFilter(list, condition)
    for index = #list, 1, -1 do
        if SameFilter(list[index], condition) then table.remove(list, index) end
    end
end

local function SaveFilterChange(groupName, oldCondition, oldKind, newCondition, newKind)
    local rule = this.GetActiveTrackedRules(true)[groupName]
    assert(rule ~= nil, "Filter edit references an unavailable group: " .. groupName)
    local conditions = rule.itemFilters and this.CopySavedValue(rule.itemFilters) or { include = {}, exclude = {} }
    if oldCondition then RemoveFilter(conditions[oldKind], oldCondition) end
    if newCondition then
        RemoveFilter(conditions.include, newCondition)
        RemoveFilter(conditions.exclude, newCondition)
        conditions[newKind][#conditions[newKind] + 1] = newCondition
    end
    if #conditions.include + #conditions.exclude == 0 then conditions = nil end
    editingFilter = nil
    this.UpdateRuleItemFilters(groupName, conditions)
    this.RefreshGroupsEditor()
    this.RefreshItemTrackerPanel()
end

local function GetFilterRoster()
    local names, reason = this.ItemFilters.GetCharacterNames()
    if not names then
        this.Utils.UserError(reason)
        return nil
    end
    table.sort(names)
    return names
end

local function GetOrCreateFilterRow(scrollChild, index)
    local row = filterRows[index]
    if not row then
        row = CreateControlFromVirtual("InventoryCompanion_FilterEditRow_", scrollChild,
            "InventoryCompanion_FilterEditRow_Template", index)
        filterRows[index] = row
    end
    return row
end

local function PopulateFilterRow(row, filter, definitions, groupName, groupFilters, roster)
    local token, profile = {}, this.GetSettingsProfile()
    local rules = profile.trackedRules
    row.filterToken = token
    local function IsCurrentRow()
        if row.filterToken ~= token or selectedGroupName ~= groupName
            or this.GetSettingsProfile() ~= profile or profile.trackedRules ~= rules then
            this.Utils.UserError("The group changed while editing the filter. Please try again.")
            return false
        end
        return true
    end
    local kind = filter.isExclusion and "exclude" or "include"
    local original = filter.condition
    local draft = filter.draft
    local isEditing = original and editingFilter and editingFilter.kind == kind
        and SameFilter(editingFilter.original, original)
    local selectedId = draft and draft.id or isEditing and editingFilter.id or original and original.id
    local icon = GetControl(row, "Icon")
    local function IsTTCFilter(id)
        return id == "ttcTrash" or id == "ttcTreasure" or id == "ttcJackpot" or id == "ttcUnknown"
    end
    local ttcReason = this.TamrielTradeCentre.GetConditionsInactiveReason({
        include = { { id = "ttcTrash" } }, exclude = {},
    })
    local isTTC = IsTTCFilter(selectedId)
    icon:SetTexture(isTTC and "EsoUI/Art/TradingHouse/tradinghouse_sell_tabicon_disabled.dds"
        or "EsoUI/Art/WorldMap/map_indexIcon_filters_up.dds")
    local usedIds, usedCharacters = {}, {}
    for _, section in ipairs({ "include", "exclude" }) do
        for _, other in ipairs(groupFilters[section]) do
            local condition = other.condition
            if condition and condition ~= original then
                if condition.id == "craftedByCharacter" then
                    usedCharacters[condition.characterName] = true
                else
                    usedIds[condition.id] = true
                end
            end
        end
    end
    local availableCharacters = {}
    if roster then
        for _, name in ipairs(roster) do
            if not usedCharacters[name] then availableCharacters[#availableCharacters + 1] = name end
        end
    end
    local selectedDefinition
    for _, definition in ipairs(definitions) do
        if definition.id == selectedId then selectedDefinition = definition; break end
    end
    local isCharacter = selectedDefinition and selectedDefinition.characterParameter
    local showSummary = original and original.id == "craftedByCharacter" and not isEditing
    local label = GetControl(row, "LblKind")
    SetPatternKindLabel(label, filter.isExclusion)
    label:SetHandler("OnMouseEnter", function(control) ShowPatternKindTooltip(control, filter, false) end)
    label:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    local filterControl, characterControl, summary = GetControl(row, "Filter"), GetControl(row, "Character"),
        GetControl(row, "Summary")
    filterControl:SetHidden(showSummary == true)
    characterControl:SetHidden(not isCharacter or showSummary == true)
    summary:SetHidden(not showSummary)
    filterControl:SetWidth(isCharacter and not showSummary and 149 or 298)
    local combo = ZO_ComboBox_ObjectFromContainer(filterControl)
    assert(combo, "Groups editor is missing a filter selector")
    combo:SetSortsItems(false)
    combo:ClearItems()
    for _, definition in ipairs(definitions) do
        if definition.id ~= selectedId and not usedIds[definition.id]
            and (not definition.characterParameter or #availableCharacters > 0) then
            local reason = IsTTCFilter(definition.id) and ttcReason or nil
            local entry = combo:CreateItemEntry(definition.name .. (reason and " (" .. reason .. ")" or ""),
                function(_, _, itemData, selectionChanged)
                if not selectionChanged then return end
                if reason then return end
                if not IsCurrentRow() then return end
                assert(itemData and itemData.filterId, "Filter selection is missing its ID")
                if itemData.characterParameter then
                    if draft then draft.id = itemData.filterId
                    else
                        local profile = this.GetSettingsProfile()
                        filterDraftGroup, filterDraftProfile, filterDraftRules = groupName, profile, profile.trackedRules
                        editingFilter = { original = original, kind = kind, id = itemData.filterId }
                    end
                    this.RefreshGroupsEditor()
                else
                    if draft then RemoveFilterDraft(draft) end
                    SaveFilterChange(groupName, original, kind, { id = itemData.filterId }, kind)
                end
            end, reason == nil)
            entry.filterId, entry.characterParameter = definition.id, definition.characterParameter
            combo:AddItem(entry)
        end
    end
    local selectedLabel = selectedDefinition and selectedDefinition.label or "Select a filter"
    combo:SetSelectedItem(selectedLabel .. (isTTC and ttcReason and " (" .. ttcReason .. ")" or ""))

    if isCharacter or showSummary then
        local available = false
        if roster and original and original.characterName then
            for _, name in ipairs(roster) do
                if name == original.characterName then available = true; break end
            end
        end
        if showSummary then
            local text = GetControl(summary, "Text")
            text:SetText("Crafted by " .. zo_strformat(SI_UNIT_NAME, original.characterName)
                .. (available and "" or " (unavailable)"))
            if available then text:SetColor(1, 1, 1, 1) else text:SetColor(1, 0.3, 0.3, 1) end
            summary:SetHandler("OnMouseUp", function()
                if not IsCurrentRow() then return end
                local profile = this.GetSettingsProfile()
                filterDraftGroup, filterDraftProfile, filterDraftRules = groupName, profile, profile.trackedRules
                editingFilter = { original = original, kind = kind, id = original.id }
                this.RefreshGroupsEditor()
            end)
        else
            local characters = ZO_ComboBox_ObjectFromContainer(characterControl)
            assert(characters, "Groups editor is missing a character selector")
            characters:SetSortsItems(false)
            characters:ClearItems()
            for _, name in ipairs(availableCharacters) do
                local entry = characters:CreateItemEntry(zo_strformat(SI_UNIT_NAME, name),
                    function(_, _, itemData, selectionChanged)
                        if not selectionChanged then return end
                        if not IsCurrentRow() then return end
                        assert(itemData and itemData.characterName, "Character selection is missing its name")
                        if draft then RemoveFilterDraft(draft) end
                        SaveFilterChange(groupName, original, kind,
                            { id = "craftedByCharacter", characterName = itemData.characterName }, kind)
                    end)
                entry.characterName = name
                characters:AddItem(entry)
            end
            local selectedName = original and original.id == "craftedByCharacter" and original.characterName
            characters:SetSelectedItem(selectedName and zo_strformat(SI_UNIT_NAME, selectedName) or "Select character")
        end
    end
    local button = GetControl(row, "BtnKind")
    button:SetNormalTexture("EsoUI/Art/CharacterWindow/swap_button_up.dds")
    button:SetPressedTexture("EsoUI/Art/CharacterWindow/swap_button_down.dds")
    button:SetMouseOverTexture("EsoUI/Art/CharacterWindow/swap_button_over.dds")
    button:SetDisabledTexture("EsoUI/Art/CharacterWindow/swap_button_disabled.dds")
    button:SetHandler("OnClicked", function()
        if not IsCurrentRow() then return end
        ClearTooltip(InformationTooltip)
        if draft then
            draft.isExclusion = not draft.isExclusion
            this.RefreshGroupsEditor()
        else
            SaveFilterChange(groupName, original, kind, original, filter.isExclusion and "include" or "exclude")
        end
    end)
    button:SetHandler("OnMouseEnter", function(control) ShowPatternKindTooltip(control, filter, true) end)
    button:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    local delete = GetControl(row, "BtnDelete")
    delete:SetHandler("OnClicked", function()
        if not IsCurrentRow() then return end
        if draft then RemoveFilterDraft(draft); this.RefreshGroupsEditor()
        else SaveFilterChange(groupName, original, kind, nil, nil) end
    end)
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
    local btnAddFilter = GetControl(rightPane, "BtnAddFilter")

    editBox:SetHidden(true)
    titleLabel:SetHidden(false)
    pencilBtn:SetHidden(false)

    local ruleData = activeRules[selectedGroupName]
    local displayName = ruleData.displayName
    local iconSettings = GetControl(rightPane, "IconSettings")
    iconSettings:SetHidden(this.SettingsVersion < 17)
    if this.SettingsVersion >= 17 then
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
            iconPickerGroup, iconPickerProfile = groupKey, profile
            this.IconPicker.Open(current.icon, current.iconColor, function(icon, color)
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
        end)
    end

    if selectedGroupName == "miscellaneous" then
        titleLabel:SetText(string.format("Group Name: %s (Special Group)", displayName))

        patternScrollContainer:SetHidden(true)
        btnAddRule:SetHidden(true)
        btnAddMarker:SetHidden(true)
        btnAddFilter:SetHidden(true)
        HideAllPatternRows()

        descLabel:SetText("This is a special catch-all group which collects items not matched by any other active group. It does not use custom pattern rules, but you can customize its display name above.")
        descLabel:SetHidden(false)
    else
        descLabel:SetHidden(true)
        patternScrollContainer:SetHidden(false)
        btnAddRule:SetHidden(false)
        btnAddFilter:SetHidden(false)
        btnAddFilter:SetHandler("OnClicked", function()
            local profile = this.GetSettingsProfile()
            filterDraftGroup, filterDraftProfile, filterDraftRules = selectedGroupName, profile, profile.trackedRules
            draftFilters[#draftFilters + 1] = { isExclusion = false }
            this.RefreshGroupsEditor()
        end)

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

        local definitions = this.ItemFilters.GetDefinitions()
        local filters = { include = {}, exclude = {} }
        if ruleData.itemFilters then
            for _, kind in ipairs({ "include", "exclude" }) do
                for _, condition in ipairs(ruleData.itemFilters[kind]) do
                    filters[kind][#filters[kind] + 1] = {
                        isFilter = true, condition = condition, isExclusion = kind == "exclude",
                    }
                end
            end
        end
        for _, draft in ipairs(draftFilters) do
            local kind = draft.isExclusion and "exclude" or "include"
            filters[kind][#filters[kind] + 1] = {
                isFilter = true, isExclusion = draft.isExclusion, draft = draft,
            }
        end
        local filterRoster
        if #filters.include + #filters.exclude > 0 then filterRoster = GetFilterRoster() end
        titleLabel:SetText(string.format("Group Name: %s (%d patterns/rules)", displayName,
            #rows + #markers.include + #markers.exclude + #filters.include + #filters.exclude))

        HideAllPatternRows()
        local patternScrollChild = GetControl(patternScrollContainer, "ScrollChild")
        local rowHeight = 36
        local offsetY = 0
        local markerIndex = 0
        local filterIndex = 0
        for sectionIndex, section in ipairs({ "include", "exclude" }) do
            local isExclusion = section == "exclude"
            local hasRules = #markers[section] > 0 or #filters[section] > 0
            for _, patternRow in ipairs(rows) do
                if patternRow.isExclusion == isExclusion then hasRules = true; break end
            end
            local heading = GetOrCreateRuleSection(patternScrollChild, sectionIndex)
            local explanation = GetControl(heading, "Explanation")
            GetControl(heading, "Title"):SetText(isExclusion and "Exclusions" or "Inclusions")
            explanation:SetText(isExclusion
                and "Any item matching ANY rule below will not be included in this group."
                or "Any item matching ANY rule below can be included in this group, unless an exclusion rule applies.")
            local explanationHeight = explanation:GetTextHeight()
            explanation:SetHeight(explanationHeight)
            GetControl(heading, "None"):SetHidden(hasRules)
            local headingHeight = 26 + explanationHeight + (hasRules and 8 or 30)
            heading:SetHeight(headingHeight)
            heading:ClearAnchors()
            heading:SetAnchor(TOPLEFT, patternScrollChild, TOPLEFT, 0, offsetY)
            heading:SetHidden(false)
            offsetY = offsetY + headingHeight
        for i, patternRow in ipairs(rows) do
          if patternRow.isExclusion == isExclusion then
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
          end
        end
        for _, filter in ipairs(filters[section]) do
            filterIndex = filterIndex + 1
            local row = GetOrCreateFilterRow(patternScrollChild, filterIndex)
            row:ClearAnchors()
            row:SetAnchor(TOPLEFT, patternScrollChild, TOPLEFT, 0, offsetY)
            row:SetHidden(false)
            offsetY = offsetY + rowHeight
            PopulateFilterRow(row, filter, definitions, selectedGroupName, filters, filterRoster)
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
        patternScrollChild:SetHeight(offsetY)
        ZO_Scroll_UpdateScrollBar(patternScrollContainer)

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
        this.IconPicker.Cancel()
        iconPickerGroup, iconPickerProfile = nil, nil
    end
    ClearDepartedMarkerDrafts(selectedGroupName, this.GetSettingsProfile())
    if filterDraftGroup and (filterDraftGroup ~= selectedGroupName
        or filterDraftProfile ~= this.GetSettingsProfile()
        or filterDraftRules ~= filterDraftProfile.trackedRules) then
        ClearFilterDrafts()
    end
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
    filterTransferEnabled, filterTransferDisabled = true, true
    filteredSelectionCleared = false
    SetGameCameraUIMode(true)
    this.RefreshGroupsEditor()
    this.UpdateEditorLayout()
end)

InventoryCompanion_GroupsWindow:SetHandler("OnEffectivelyHidden", function()
    iconDraftGroup, iconDraftProfile = nil, nil
    if this.SettingsVersion >= 17 then
        this.IconPicker.Cancel()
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