-- Tracking/EditPanelGroupsTabPatterns.lua
-- The patterns, markers and filters of the group that the Groups tab shows.
local this = InventoryCompanion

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
    if targetGroup == this.GroupsTab.GetSelectedGroupName() then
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
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Pattern text cannot end with the reserved exclusion marker.")
        row.pattern = row.lastSavedPattern
        self:SetText(row.pattern)
        patternDrafts[PatternDraftKey(row)] = nil
        return
    end
    row.pattern = pattern

    if targetGroup == this.GroupsTab.GetSelectedGroupName() then
        SaveRulePatterns(targetGroup, rows)
        this.RefreshItemTrackerPanel()
        this.GroupsTab.SetActionButtons(this.GetActiveTrackedRules(true))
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
    if targetGroup == this.GroupsTab.GetSelectedGroupName() then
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
                    LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "The selected FCO marker is no longer available.", "FCO")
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
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, reason)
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
        if row.filterToken ~= token or this.GroupsTab.GetSelectedGroupName() ~= groupName
            or this.GetSettingsProfile() ~= profile or profile.trackedRules ~= rules then
            LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "The group changed while editing the filter. Please try again.")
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

-- The group's patterns, with the text that the player typed and that isn't saved yet.
local function CollectPatterns(ruleData)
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
    return rows
end

-- The markers to choose from, and whether the player can choose one now.
local function GetMarkerChoices(state)
    local canSelect = state == "enabled" and this.FCOItemSaver.IsReady()
    local choices = {}
    if canSelect then
        local reason
        choices, reason = this.FCOItemSaver.GetAvailableMarkerChoices()
        if not choices then
            assert(type(reason) == "string" and reason ~= "", "Missing FCO marker metadata error")
            if lastMarkerMetadataError ~= reason then
                LibTimsUtilities.Messages.UserError(this.LibraryRegistration, reason, "FCO")
                lastMarkerMetadataError = reason
            end
            choices = {}
            canSelect = false
        else
            lastMarkerMetadataError = nil
        end
    end
    return choices, canSelect
end

-- The group's markers, and then those that were added but have no marker yet.
local function CollectMarkers(ruleData, choices)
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
    return markers
end

-- The same for the filters.
local function CollectFilters(ruleData)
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
    return filters
end

local function SetUpAddFilter(btnAddFilter)
    btnAddFilter:SetHandler("OnClicked", function()
        local profile = this.GetSettingsProfile()
        filterDraftGroup, filterDraftProfile, filterDraftRules = this.GroupsTab.GetSelectedGroupName(), profile, profile.trackedRules
        draftFilters[#draftFilters + 1] = { isExclusion = false }
        this.RefreshGroupsEditor()
    end)
end

local function SetUpAddMarker(btnAddMarker, state, canSelect)
    btnAddMarker:SetHidden(state == "off")
    btnAddMarker:SetEnabled(canSelect)
    btnAddMarker:SetHandler("OnClicked", function()
        if this.accountWide.fcoIntegrationState ~= "enabled" or not this.FCOItemSaver.IsReady() then
            LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "FCO ItemSaver is no longer available.", "FCO")
            this.RefreshGroupsEditor()
            return
        end
        AddMarkerDraft(this.GroupsTab.GetSelectedGroupName(), this.GetSettingsProfile())
        this.RefreshGroupsEditor()
    end)
end

-- Collects all rules of the group, and gets the buttons that add one ready.
local function PrepareGroupRules(rightPane, ruleData)
    GetControl(rightPane, "PatternScrollContainer"):SetHidden(false)
    GetControl(rightPane, "BtnAddRule"):SetHidden(false)
    local btnAddFilter = GetControl(rightPane, "BtnAddFilter")
    btnAddFilter:SetHidden(false)
    SetUpAddFilter(btnAddFilter)
    local rows = CollectPatterns(ruleData)
    local state = this.accountWide.fcoIntegrationState
    local choices, canSelect = GetMarkerChoices(state)
    SetUpAddMarker(GetControl(rightPane, "BtnAddMarker"), state, canSelect)
    local markers = CollectMarkers(ruleData, choices)
    local definitions = this.ItemFilters.GetDefinitions()
    local filters = CollectFilters(ruleData)
    local filterRoster
    if #filters.include + #filters.exclude > 0 then filterRoster = GetFilterRoster() end
    return {
        rows = rows, markers = markers, markerChoices = choices,
        filters = filters, filterDefinitions = definitions, filterRoster = filterRoster,
        count = #rows + #markers.include + #markers.exclude + #filters.include + #filters.exclude,
    }
end

local function ShowRuleSection(scrollChild, index, isExclusion, hasRules, offsetY)
    local heading = GetOrCreateRuleSection(scrollChild, index)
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
    heading:SetAnchor(TOPLEFT, scrollChild, TOPLEFT, 0, offsetY)
    heading:SetHidden(false)
    return headingHeight
end

local function PlaceRuleRow(row, scrollChild, offsetY)
    row:ClearAnchors()
    row:SetAnchor(TOPLEFT, scrollChild, TOPLEFT, 0, offsetY)
    row:SetHidden(false)
end

local function PopulatePatternRow(row, patternRow, index, rows, targetGroup)
    local rowEditBox = GetControl(row, "Edit")
    rowEditBox:SetHandler("OnTextChanged", nil)
    rowEditBox:SetHandler("OnFocusLost", nil)
    rowEditBox:SetText(patternRow.pattern)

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
    btnDelete:SetHandler("OnClicked", function() HandlePatternDelete(rows, index, targetGroup) end)
end

-- Draws the rules that PrepareGroupRules collected.
local function ShowGroupRules(rightPane, rules, groupName)
    local rows, markers, filters = rules.rows, rules.markers, rules.filters
    HideAllPatternRows()
    local patternScrollContainer = GetControl(rightPane, "PatternScrollContainer")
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
        offsetY = offsetY + ShowRuleSection(patternScrollChild, sectionIndex, isExclusion, hasRules, offsetY)
        for i, patternRow in ipairs(rows) do
            if patternRow.isExclusion == isExclusion then
                local row = GetOrCreatePatternRow(patternScrollChild, i)
                PlaceRuleRow(row, patternScrollChild, offsetY)
                offsetY = offsetY + rowHeight
                PopulatePatternRow(row, patternRow, i, rows, groupName)
            end
        end
        for _, filter in ipairs(filters[section]) do
            filterIndex = filterIndex + 1
            local row = GetOrCreateFilterRow(patternScrollChild, filterIndex)
            PlaceRuleRow(row, patternScrollChild, offsetY)
            offsetY = offsetY + rowHeight
            PopulateFilterRow(row, filter, rules.filterDefinitions, groupName, filters, rules.filterRoster)
        end
        for _, marker in ipairs(markers[section]) do
            markerIndex = markerIndex + 1
            local row = GetOrCreateMarkerRow(patternScrollChild, markerIndex)
            PlaceRuleRow(row, patternScrollChild, offsetY)
            offsetY = offsetY + rowHeight
            PopulateMarkerRow(row, marker, rules.markerChoices, groupName)
        end
    end
    patternScrollChild:SetHeight(offsetY)
    ZO_Scroll_UpdateScrollBar(patternScrollContainer)

    GetControl(rightPane, "BtnAddRule"):SetHandler("OnClicked", function() HandleAddRule(rows, this.GroupsTab.GetSelectedGroupName()) end)
end

-- For the special group, which has no rules.
local function HideGroupRules(rightPane)
    GetControl(rightPane, "PatternScrollContainer"):SetHidden(true)
    GetControl(rightPane, "BtnAddRule"):SetHidden(true)
    GetControl(rightPane, "BtnAddMarker"):SetHidden(true)
    GetControl(rightPane, "BtnAddFilter"):SetHidden(true)
    HideAllPatternRows()
end

-- Drops what belongs to another group or profile than the one that is shown now.
local function ClearDepartedDrafts(groupName)
    ClearDepartedMarkerDrafts(groupName, this.GetSettingsProfile())
    if filterDraftGroup and (filterDraftGroup ~= groupName
        or filterDraftProfile ~= this.GetSettingsProfile()
        or filterDraftRules ~= filterDraftProfile.trackedRules) then
        ClearFilterDrafts()
    end
    if patternDraftGroup and (patternDraftGroup ~= groupName
        or patternDraftProfile ~= this.GetSettingsProfile()
        or patternDraftRules ~= patternDraftProfile.trackedRules) then
        ClearPatternDrafts()
    end
end

local patterns = {}
this.GroupsTabPatterns = patterns
patterns.ClearPatternDrafts = ClearPatternDrafts
patterns.ClearMarkerDrafts = ClearMarkerDrafts
patterns.ClearFilterDrafts = ClearFilterDrafts
patterns.PrepareGroupRules = PrepareGroupRules
patterns.ShowGroupRules = ShowGroupRules
patterns.HideGroupRules = HideGroupRules
patterns.ClearDepartedDrafts = ClearDepartedDrafts
