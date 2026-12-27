AriesFurnitureCatalog = AriesFurnitureCatalog or {}
AriesFurnitureCatalog.GUI = AriesFurnitureCatalog.GUI or {}
AriesFurnitureCatalog.GUI.AdvancedFilters = AriesFurnitureCatalog.GUI.AdvancedFilters or {}

local GUI = AriesFurnitureCatalog.GUI
local AdvancedFilters = GUI.AdvancedFilters
local Data = AriesFurnitureCatalog.Data
local Inventory = AriesFurnitureCatalog.Inventory

local TEMPLATE_RENAME_LABEL = GetString(SI_NAME__AFC__ADVANCED_FILTER__TEMPLATE__RENAME)
local TEMPLATE_DELETE_LABEL = GetString(SI_NAME__AFC__ADVANCED_FILTER__TEMPLATE__DELETE)
local TEMPLATE_MOVE_UP_LABEL = GetString(SI_NAME__AFC__ADVANCED_FILTER__TEMPLATE__MOVE_UP)
local TEMPLATE_MOVE_DOWN_LABEL = GetString(SI_NAME__AFC__ADVANCED_FILTER__TEMPLATE__MOVE_DOWN)

AdvancedFilters.GroupOrder = { "basic", "price", "owned", "craft", "traders", "drops", "antiquity", "shops", "houses" }
AdvancedFilters.Groups = {
    basic = { controlName = "Basic", open = true },
    price = { controlName = "Price", open = false, rangeIndex = 1 },
    owned = { controlName = "Owned", open = false, rangeIndex = 2 },
    craft = { controlName = "Craft", open = false },
    antiquity = { controlName = "Antiquity", open = false },
    traders = { controlName = "Traders", open = false },
    drops = { controlName = "Drops", open = false },
    shops = { controlName = "Shops", open = false },
    houses = { controlName = "Houses", open = false },
}
AdvancedFilters.LegacyGroupIds = { ["1"] = "basic", ["2"] = "craft", ["3"] = "antiquity", ["4"] = "traders", ["5"] = "drops", ["6"] = "shops", ["7"] = "houses", ["8"] = "categories" }

local rangeModes = {
    { "ignore", SI_NAME__AFC__ADVANCED_FILTER__MODE__IGNORE_RANGE },
    { "include", SI_NAME__AFC__ADVANCED_FILTER__MODE__INCLUDE_RANGE },
    { "exclude", SI_NAME__AFC__ADVANCED_FILTER__MODE__EXCLUDE_RANGE },
}

AdvancedFilters.ComboChoices = {
    price = { rangeModes },
    owned = { rangeModes },
    craft = {
        {
            { "ignore", SI_NAME__AFC__ADVANCED_FILTER__MODE__IGNORE_CRAFT },
            { "or_include", SI_NAME__AFC__ADVANCED_FILTER__MODE__OR_INCLUDE_CRAFT },
            { "include", SI_NAME__AFC__ADVANCED_FILTER__MODE__INCLUDE_CRAFT },
            { "exclude", SI_NAME__AFC__ADVANCED_FILTER__MODE__EXCLUDE_CRAFT },
        },
        {
            { "all", SI_NAME__AFC__ADVANCED_FILTER__OPTION__ALL_CRAFT },
            { "known", SI_NAME__AFC__ADVANCED_FILTER__OPTION__KNOWN_CRAFT },
            { "unknown", SI_NAME__AFC__ADVANCED_FILTER__OPTION__UNKNOWN_CRAFT },
        },
        {
            { "all", SI_NAME__AFC__ADVANCED_FILTER__OPTION__ALL_CHARACTERS },
        },
    },
    antiquity = {
        {
            { "ignore", SI_NAME__AFC__ADVANCED_FILTER__MODE__IGNORE_ANT },
            { "or_include", SI_NAME__AFC__ADVANCED_FILTER__MODE__OR_INCLUDE_ANT },
            { "include", SI_NAME__AFC__ADVANCED_FILTER__MODE__INCLUDE_ANT },
            { "exclude", SI_NAME__AFC__ADVANCED_FILTER__MODE__EXCLUDE_ANT },
        },
        {
            { "all", SI_NAME__AFC__ADVANCED_FILTER__OPTION__ALL_ANT },
            { "purchasable", SI_NAME__AFC__ADVANCED_FILTER__OPTION__PURCHASABLE_ANT },
            { "not_purchasable", SI_NAME__AFC__ADVANCED_FILTER__OPTION__NOT_PURCHASABLE_ANT },
        },
    },
    traders = {
        {
            { "ignore", SI_NAME__AFC__ADVANCED_FILTER__MODE__IGNORE_TRADE },
            { "or_include", SI_NAME__AFC__ADVANCED_FILTER__MODE__OR_INCLUDE_TRADE },
            { "include", SI_NAME__AFC__ADVANCED_FILTER__MODE__INCLUDE_TRADE },
            { "exclude", SI_NAME__AFC__ADVANCED_FILTER__MODE__EXCLUDE_TRADE },
        },
        {
            { "all", SI_NAME__AFC__ADVANCED_FILTER__OPTION__ALL_TRADE },
            { "has_requirement", SI_NAME__AFC__ADVANCED_FILTER__OPTION__HAS_REQUIREMENT_TRADE },
            { "no_requirement", SI_NAME__AFC__ADVANCED_FILTER__OPTION__NO_REQUIREMENT_TRADE },
            { "achievement_completed", SI_NAME__AFC__ADVANCED_FILTER__OPTION__ACHIEVEMENT_COMPLETED_TRADE },
            { "achievement_not_completed", SI_NAME__AFC__ADVANCED_FILTER__OPTION__ACHIEVEMENT_NOT_COMPLETED_TRADE },
            { "quest", SI_NAME__AFC__ADVANCED_FILTER__OPTION__QUEST_TRADE },
        },
    },
    drops = {
        {
            { "ignore", SI_NAME__AFC__ADVANCED_FILTER__MODE__IGNORE_DROP },
            { "or_include", SI_NAME__AFC__ADVANCED_FILTER__MODE__OR_INCLUDE_DROP },
            { "include", SI_NAME__AFC__ADVANCED_FILTER__MODE__INCLUDE_DROP },
            { "exclude", SI_NAME__AFC__ADVANCED_FILTER__MODE__EXCLUDE_DROP },
        },
    },
    shops = {
        {
            { "ignore", SI_NAME__AFC__ADVANCED_FILTER__MODE__IGNORE_CROWNS },
            { "or_include", SI_NAME__AFC__ADVANCED_FILTER__MODE__OR_INCLUDE_CROWNS },
            { "include", SI_NAME__AFC__ADVANCED_FILTER__MODE__INCLUDE_CROWNS },
            { "exclude", SI_NAME__AFC__ADVANCED_FILTER__MODE__EXCLUDE_CROWNS },
        },
        {
            { "ignore", SI_NAME__AFC__ADVANCED_FILTER__MODE__IGNORE_TB },
            { "or_include", SI_NAME__AFC__ADVANCED_FILTER__MODE__OR_INCLUDE_TB },
            { "include", SI_NAME__AFC__ADVANCED_FILTER__MODE__INCLUDE_TB },
            { "exclude", SI_NAME__AFC__ADVANCED_FILTER__MODE__EXCLUDE_TB },
        },
        {
            { "ignore", SI_NAME__AFC__ADVANCED_FILTER__MODE__IGNORE_CRATES },
            { "or_include", SI_NAME__AFC__ADVANCED_FILTER__MODE__OR_INCLUDE_CRATES },
            { "include", SI_NAME__AFC__ADVANCED_FILTER__MODE__INCLUDE_CRATES },
            { "exclude", SI_NAME__AFC__ADVANCED_FILTER__MODE__EXCLUDE_CRATES },
        },
        {
            { "ignore", SI_NAME__AFC__ADVANCED_FILTER__MODE__IGNORE_FOL },
            { "or_include", SI_NAME__AFC__ADVANCED_FILTER__MODE__OR_INCLUDE_FOL },
            { "include", SI_NAME__AFC__ADVANCED_FILTER__MODE__INCLUDE_FOL },
            { "exclude", SI_NAME__AFC__ADVANCED_FILTER__MODE__EXCLUDE_FOL },
        },
    },
    houses = {
        {
            { "ignore", SI_NAME__AFC__ADVANCED_FILTER__MODE__IGNORE_HOUSE },
            { "or_include", SI_NAME__AFC__ADVANCED_FILTER__MODE__OR_INCLUDE_HOUSE },
            { "include", SI_NAME__AFC__ADVANCED_FILTER__MODE__INCLUDE_HOUSE },
            { "exclude", SI_NAME__AFC__ADVANCED_FILTER__MODE__EXCLUDE_HOUSE },
        },
        {
            { "all", SI_NAME__AFC__ADVANCED_FILTER__OPTION__ALL_HOUSES },
            { "in_collection", SI_NAME__AFC__ADVANCED_FILTER__OPTION__IN_COLLECTION_HOUSES },
            { "not_in_collection", SI_NAME__AFC__ADVANCED_FILTER__OPTION__NOT_IN_COLLECTION_HOUSES },
        },
    },
}

AdvancedFilters.RangeDefinitions = {
    { group = "price", minimum = 0, maximum = 100000000 },
    { group = "owned", minimum = 0, maximum = 100000 },
}

AdvancedFilters.ConditionalGroups = {
    price = true,
    owned = true,
    craft = true,
    antiquity = true,
    traders = true,
    drops = true,
    houses = true,
}

AdvancedFilters.CopyFilterValues = function(values)
    local copy = {}
    for key, value in pairs(values or {}) do
        copy[key] = value
    end
    return copy
end

AdvancedFilters.ClampRangeValue = function(value, minimum, maximum, fallback)
    value = tonumber(value)
    if value == nil then value = fallback end
    value = math.floor(value)
    return math.max(minimum, math.min(maximum, value))
end

AdvancedFilters.GetControl = function(name)
	if name == "ScrollChild" then
		return _G["AriesFurnitureCatalogGuiMainWindow_ListContainer_FilterPanelScrollChild"]
	end
	return _G[name]
end

AdvancedFilters.SortGroupOrderByXmlAnchors = function()
    local positions = {}
    for fallbackIndex, groupId in ipairs(AdvancedFilters.GroupOrder) do
        local group = AdvancedFilters.Groups[groupId]
        local header = AdvancedFilters.GetControl("AFCFilterGroupHeader" .. group.controlName)
        local _, relativeTo, _, _, offsetY = header:GetAnchor(0)
        positions[groupId] = relativeTo == AdvancedFilters.scrollChild and tonumber(offsetY) or nil
        if positions[groupId] == nil then positions[groupId] = fallbackIndex * 100000 end
    end
    table.sort(AdvancedFilters.GroupOrder, function(left, right)
        return positions[left] < positions[right]
    end)
end

AdvancedFilters.GetSavedState = function()
    return AdvancedFilters.saved or { controls = {} }
end

AdvancedFilters.GetActiveState = function()
    return AriesFurnitureCatalog.savedVariables.advancedFilter
end

AdvancedFilters.FindTemplateIndex = function(templateId)
    for index, template in ipairs(AdvancedFilters.templates or {}) do
        if template.id == templateId then return index end
    end
end

AdvancedFilters.GetNextTemplateName = function()
    local suffix = 1
    local existingNames = {}
    for _, template in ipairs(AdvancedFilters.templates or {}) do
        existingNames[template.name] = true
    end
    while existingNames[zo_strformat(GetString(SI_NAME__AFC__ADVANCED_FILTER__TEMPLATE__DEFAULT_NAME), suffix)] do
        suffix = suffix + 1
    end
    return zo_strformat(GetString(SI_NAME__AFC__ADVANCED_FILTER__TEMPLATE__DEFAULT_NAME), suffix)
end

AdvancedFilters.CreateTemplateRow = function(index)
    local child = AdvancedFilters.templateScrollChild
    local row = WINDOW_MANAGER:CreateControl("AFCFilterTemplateRow" .. index, child, CT_BUTTON)
    row:SetHeight(51)
    row:SetMouseEnabled(true)
    local background = WINDOW_MANAGER:CreateControl("AFCFilterTemplateRow" .. index .. "Background", row, CT_TEXTURE)
    background:SetTexture("EsoUI/Art/Miscellaneous/listItem_backdrop.dds")
    background:SetTextureCoords(0, 1, 0, 0.8125)
    background:SetAnchorFill()
    local background_static = WINDOW_MANAGER:CreateControl("AFCFilterTemplateRow" .. index .. "BackgroundStatic", row, CT_TEXTURE)
    background_static:SetTexture("EsoUI/Art/Miscellaneous/listItem_backdrop.dds")
    background_static:SetTextureCoords(0, 1, 0, 0.8125)
    background_static:SetAlpha(0.8)
    background_static:SetAnchorFill()
    local highlight = WINDOW_MANAGER:CreateControl("AFCFilterTemplateRow" .. index .. "Highlight", row, CT_TEXTURE)
    highlight:SetTexture("EsoUI/Art/Miscellaneous/listItem_highlight.dds")
    highlight:SetTextureCoords(0, 1, 0, 0.6)
    highlight:SetAlpha(0)
    highlight:SetAnchorFill()
    local label = WINDOW_MANAGER:CreateControl("AFCFilterTemplateRow" .. index .. "Label", row, CT_LABEL)
    label:SetFont("$(BOLD_FONT)|20|soft-shadow-thin")
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetMaxLineCount(1)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetAnchor(TOPLEFT, row, TOPLEFT, 14, 0)
    label:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, -10, 0)
    row.background = background
    row.highlight = highlight
    row.label = label
    row:SetHandler("OnMouseEnter", function(control)
        control.highlight:SetAlpha(0.65)
    end)
    row:SetHandler("OnMouseExit", function(control)
        control.highlight:SetAlpha(0)
    end)
    row:SetHandler("OnMouseUp", function(control, button, upInside)
        if not upInside then return end
        if control.isAddRow then
            if button == MOUSE_BUTTON_INDEX_LEFT then AdvancedFilters.AddTemplate() end
        elseif button == MOUSE_BUTTON_INDEX_LEFT then
            AdvancedFilters.SetActiveTemplate(control.templateId)
        elseif button == MOUSE_BUTTON_INDEX_RIGHT then
            AdvancedFilters.ShowTemplateMenu(control)
        end
    end)
    return row
end

local TEMPLATE_ROW_HEIGHT = 54

local function InitializeTemplateArrows(panel)
    local scroll = panel:GetNamedChild("Scroll")
    local bar = panel:GetNamedChild("ScrollBar")
    local function UpdateArrowAlpha(button, hovered)
        button:SetAlpha(button.canScroll and (hovered and 0.95 or 0.70) or 0.06)
    end
    local function CreateArrow(direction, texture, point, relativePoint)
        local button = WINDOW_MANAGER:CreateControl(nil, panel, CT_BUTTON)
        button:SetDimensions(84, 40)
        button:SetAnchor(point, scroll, relativePoint, 0, direction * 4)
        button:SetMouseEnabled(true)
        button:SetNormalTexture(texture)
        button:SetPressedTexture(texture)
        button:SetDisabledTexture(texture)
        button:SetHandler("OnMouseEnter", function(self)
            UpdateArrowAlpha(self, true)
        end)
        button:SetHandler("OnMouseExit", function(self)
            UpdateArrowAlpha(self, false)
        end)
        button:SetHandler("OnClicked", function()
            local minimum, maximum = bar:GetMinMax()
            bar:SetValue(zo_clamp(bar:GetValue() + direction * TEMPLATE_ROW_HEIGHT, minimum, maximum))
        end)
        return button
    end

    local up = CreateArrow(-1, "EsoUI/Art/buttons/large_uparrow_up.dds", BOTTOM, TOP)
    local down = CreateArrow(1, "EsoUI/Art/buttons/large_downarrow_up.dds", TOP, BOTTOM)
    AdvancedFilters.templateArrowUp, AdvancedFilters.templateArrowDown = up, down
    local function UpdateArrow(button, visible, enabled)
        button.canScroll = enabled
        button:SetHidden(not visible)
        button:SetEnabled(enabled)
        UpdateArrowAlpha(button, enabled and MouseIsOver(button, 0, 0, 0, 0))
    end
    local function UpdateArrows()
        local _, extent = scroll:GetScrollExtents()
        -- The scroll extent and the slider range can differ at non-default UI scales.
        local minimum, maximum = bar:GetMinMax()
        local value = bar:GetValue()
        local tolerance = math.min(0.5, (maximum - minimum) / 4)
        UpdateArrow(up, extent > 0, value > minimum + tolerance)
        UpdateArrow(down, extent > 0, value < maximum - tolerance)
    end
    ZO_PostHookHandler(bar, "OnValueChanged", UpdateArrows)
    ZO_PostHookHandler(bar, "OnMinMaxValueChanged", UpdateArrows)
    ZO_PostHookHandler(scroll, "OnRectChanged", UpdateArrows)
    ZO_PostHookHandler(AdvancedFilters.templateScrollChild, "OnRectChanged", UpdateArrows)
    ZO_PostHookHandler(panel, "OnEffectivelyShown", UpdateArrows)
    UpdateArrows()
end

AdvancedFilters.UpdateTemplateList = function()
    if not AdvancedFilters.templateScrollChild then return end
    local templates = AdvancedFilters.templates or {}
    local rowHeight = TEMPLATE_ROW_HEIGHT
    local needed = #templates + 1
    AdvancedFilters.templateRows = AdvancedFilters.templateRows or {}
    for index = 1, needed do
        local row = AdvancedFilters.templateRows[index]
        if not row then
            row = AdvancedFilters.CreateTemplateRow(index)
            AdvancedFilters.templateRows[index] = row
        end
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, AdvancedFilters.templateScrollChild, TOPLEFT, 0, (index - 1) * rowHeight)
        row:SetAnchor(TOPRIGHT, AdvancedFilters.templateScrollChild, TOPRIGHT, 0, (index - 1) * rowHeight)
        row:SetHidden(false)
        local template = templates[index]
        if template then
            row.templateId = template.id
            row.templateName = template.name
            row.isAddRow = false
            row.label:SetText(template.name or AdvancedFilters.GetNextTemplateName())
            local selected = template.id == AriesFurnitureCatalog.savedVariables.activeAdvancedFilterTemplate
            row.background:SetAlpha(selected and 1 or 0.1)
            row.label:SetColor((selected and ZO_SELECTED_TEXT or ZO_NORMAL_TEXT):UnpackRGBA())
        else
            row.templateId = nil
            row.isAddRow = true
            row.label:SetText(GetString(SI_NAME__AFC__ADVANCED_FILTER__TEMPLATE__ADD))
            row.background:SetAlpha(0.1)
            row.label:SetColor(ZO_NORMAL_TEXT:UnpackRGBA())
        end
    end
    for index = needed + 1, #AdvancedFilters.templateRows do
        AdvancedFilters.templateRows[index]:SetHidden(true)
    end
    AdvancedFilters.templateScrollChild:SetWidth(math.max(120, AdvancedFilters.templatePanel:GetWidth() - 18))
    AdvancedFilters.templateScrollChild:SetHeight(math.max(1, needed * rowHeight))
end

AdvancedFilters.MoveTemplate = function(templateId, direction)
    local index = AdvancedFilters.FindTemplateIndex(templateId)
    if not index then return end

    local targetIndex = index + direction
    if targetIndex < 1 or targetIndex > #AdvancedFilters.templates then return end

    local template = table.remove(AdvancedFilters.templates, index)
    table.insert(AdvancedFilters.templates, targetIndex, template)
    AdvancedFilters.UpdateTemplateList()
end

AdvancedFilters.ShowTemplateMenu = function(row)
    ClearMenu()
    local index = AdvancedFilters.FindTemplateIndex(row.templateId)
    local templateId = row.templateId
    if index and index > 1 then
        AddCustomMenuItem(TEMPLATE_MOVE_UP_LABEL, function()
            AdvancedFilters.MoveTemplate(templateId, -1)
        end)
    end
    if index and index < #AdvancedFilters.templates then
        AddCustomMenuItem(TEMPLATE_MOVE_DOWN_LABEL, function()
            AdvancedFilters.MoveTemplate(templateId, 1)
        end)
    end
    AddCustomMenuItem(TEMPLATE_RENAME_LABEL, function()
        AdvancedFilters.OpenRenameDialog(templateId)
    end)
    if #AdvancedFilters.templates > 1 then
        AddCustomMenuItem(TEMPLATE_DELETE_LABEL, function()
            AdvancedFilters.DeleteTemplate(templateId)
        end)
    end
    ShowMenu(row)
end

AdvancedFilters.RaiseRenameDialog = function()
    local dialog = AriesFurnitureCatalogTemplateRenameDialog
    local editBox = AriesFurnitureCatalogTemplateRenameDialogEditBox
    local controls = {
        { dialog, 9100 },
        { dialog:GetNamedChild("Backdrop"), 9100 },
        { dialog:GetNamedChild("Title"), 9101 },
        { dialog:GetNamedChild("Description"), 9102 },
        { editBox:GetNamedChild("Backdrop"), 9103 },
        { editBox, 9104 },
        { AriesFurnitureCatalogTemplateRenameDialogSave, 9105 },
        { AriesFurnitureCatalogTemplateRenameDialogCancel, 9105 },
    }
    for _, entry in ipairs(controls) do
        local control = entry[1]
        if control then
            control:SetDrawTier(DT_HIGH)
            control:SetDrawLayer(DL_OVERLAY)
            control:SetDrawLevel(entry[2])
        end
    end
    -- ZO_DefaultButton renders its caption in a child label. Keep that label
    -- above the button's background after lifting the dialog draw order.
    for _, button in ipairs({
        AriesFurnitureCatalogTemplateRenameDialogSave,
        AriesFurnitureCatalogTemplateRenameDialogCancel,
    }) do
        local label = button:GetLabelControl()
        if label then
            label:SetDrawTier(DT_HIGH)
            label:SetDrawLayer(DL_OVERLAY)
            label:SetDrawLevel(9106)
            label:SetColor(1, 1, 1, 1)
        end
    end
end

AdvancedFilters.OpenRenameDialog = function(templateId)
    local index = AdvancedFilters.FindTemplateIndex(templateId)
    if not index then return end

    local dialog = AriesFurnitureCatalogTemplateRenameDialog
    local editBox = AriesFurnitureCatalogTemplateRenameDialogEditBox
    AdvancedFilters.renameTemplateId = templateId
    editBox:SetText(AdvancedFilters.templates[index].name or "")
    dialog:ClearAnchors()
    dialog:SetAnchor(CENTER, AriesFurnitureCatalogGuiMainWindow, CENTER, 0, 0)
    dialog:SetHidden(false)
    AdvancedFilters.RaiseRenameDialog()
    zo_callLater(function()
        if not dialog:IsHidden() then
            AdvancedFilters.RaiseRenameDialog()
            editBox:TakeFocus()
            editBox:SelectAll()
        end
    end, 50)
end

AdvancedFilters.SaveRenameDialog = function()
    local index = AdvancedFilters.FindTemplateIndex(AdvancedFilters.renameTemplateId)
    local name = AriesFurnitureCatalogTemplateRenameDialogEditBox:GetText()
    if not index or not name or not name:match("%S") then return end

    AdvancedFilters.templates[index].name = name
    AdvancedFilters.renameTemplateId = nil
    AriesFurnitureCatalogTemplateRenameDialog:SetHidden(true)
    AriesFurnitureCatalogTemplateRenameDialogEditBox:LoseFocus()
    AdvancedFilters.UpdateTemplateList()
end

AdvancedFilters.CancelRenameDialog = function()
    AdvancedFilters.renameTemplateId = nil
    AriesFurnitureCatalogTemplateRenameDialog:SetHidden(true)
    AriesFurnitureCatalogTemplateRenameDialogEditBox:LoseFocus()
end

local function GetChoiceText(option)
    return option.text or GetString(option[2])
end

local function InitializeCraftCharacters()
    local options = AdvancedFilters.ComboChoices.craft[3]
    for i = 1, GetNumCharacters() do
        local name, _, _, _, _, _, id = GetCharacterInfo(i)
        options[#options + 1] = { id, text = LocalizeString("<<1>>", name) }
    end
end

local function ValidateCraftCharacter(state)
    local key = "craft:combo:3"
    local function validate(controls)
        if not controls or not controls[key] then return end
        for _, option in ipairs(AdvancedFilters.ComboChoices.craft[3]) do
            if option[1] == controls[key] then return end
        end
        controls[key] = "all"
    end
    validate(state.controls)
    validate(state.appliedControls)
end

local TAG_KEY = "basic:tags"
local STYLE_KEY = "basic:styles"
local STYLE_GROUP_COLORS = {
    "D5B77A", "86BDD9", "A6CB95", "C4A5E0", "E6A58E",
    "80CAC3", "D6ABBE", "B4BCE6", "C6C88A", "D6B294",
}
local multiSelects, basicSelects = {}, {}

local function SortStyles(combo)
    local selected = {}
    for _, entry in ipairs(combo:GetSelectedItemData() or {}) do selected[entry.afcValue] = true end
    table.sort(combo:GetItems(), function(a, b)
        local aSelected = selected[a.afcValue] == true
        local bSelected = selected[b.afcValue] == true
        if aSelected ~= bSelected then return aSelected end
        return a.afcOrder < b.afcOrder
    end)
end

local function InitMultiSelect(key, controlName, countId, allId, basic)
    local combo = ZO_ComboBox_ObjectFromContainer(AdvancedFilters.GetControl(controlName))
    combo:SetSortsItems(false)
    combo:EnableMultiSelect(GetString(countId), GetString(allId))
    if key == STYLE_KEY then
        combo:SetHeight(440)
        combo:SetPreshowDropdownCallback(SortStyles)
    end
    local target = basic and basicSelects or multiSelects
    target[key] = combo
end

function AdvancedFilters.ClearBasicMultiSelects()
    for _, combo in pairs(basicSelects) do
        combo.afcRestoring = true
        combo:ClearAllSelections()
        combo:RefreshSelectedItemText()
        combo.afcRestoring = false
    end
end

local function RestoreMultiSelects()
    local state = AdvancedFilters.saved
    for key, combo in pairs(multiSelects) do
        if combo.afcValues then
            local function validate(controls)
                if not controls or not controls[key] then return end
                local selected = {}
                for value in pairs(controls[key]) do
                    if combo.afcValues[value] then selected[value] = true end
                end
                controls[key] = next(selected) and selected or nil
            end
            validate(state.controls)
            validate(state.appliedControls)
            combo.afcRestoring = true
            combo:ClearAllSelections()
            for value in pairs(state.controls[key] or {}) do
                combo:SetSelectedItemByEval(function(entry) return entry.afcValue == value end, true)
            end
            combo:RefreshSelectedItemText()
            combo.afcRestoring = false
        end
    end
end

local function PopulateMultiSelect(key, values, names, basic)
    local combo = basic and basicSelects[key] or multiSelects[key]
    combo:SetEnabled(values ~= nil)
    if not values then return end
    local function onChanged()
        if combo.afcRestoring then return end
        -- Replace the selection so pending edits never change the applied filter.
        local selected = {}
        for _, entry in ipairs(combo:GetSelectedItemData() or {}) do
            selected[entry.afcValue] = true
        end
        local selection = next(selected) and selected or nil
        if basic then
            GUI.BasicFilters.SetSelection(key, selection)
        else
            AdvancedFilters.saved.controls[key] = selection
            AdvancedFilters.UpdateGroupModified("basic")
        end
        if key == STYLE_KEY and combo:IsDropdownVisible() then
            -- Let ESO finish handling the clicked row before rebuilding the list.
            zo_callLater(function()
                if not combo:IsDropdownVisible() then return end
                SortStyles(combo)
                combo:AddMenuItems()
            end, 0)
        end
    end

    combo.afcRestoring = true
    combo:ClearItems()
    combo.afcValues = {}
    for index, value in ipairs(values) do
        local name = names and names[value] or value
        if key == STYLE_KEY then
            local groupId = math.floor(value / 1000)
            local color = STYLE_GROUP_COLORS[groupId % #STYLE_GROUP_COLORS + 1]
            name = name:gsub("^(%b[])%s*", "|c" .. color .. "%1|r  ")
        end
        local entry = combo:CreateItemEntry(name, onChanged)
        entry.afcValue = value
        entry.afcOrder = index
        combo.afcValues[value] = true
        combo:AddItem(entry)
    end
    if basic then combo:RefreshSelectedItemText() end
    combo.afcRestoring = false
end

local function PopulateMultiSelects()
    PopulateMultiSelect(TAG_KEY, Data.vars.FurnitureTags)
    local names = Data.vars.FurnitureStyles
    local ids
    if names then
        ids = {}
        for id in pairs(names) do ids[#ids + 1] = id end
        table.sort(ids, function(a, b)
            local groupA, groupB = math.floor(a / 1000), math.floor(b / 1000)
            if groupA ~= groupB then return groupA < groupB end
            return names[a] < names[b]
        end)
    end
    PopulateMultiSelect(STYLE_KEY, ids, names)
    PopulateMultiSelect(TAG_KEY, Data.vars.FurnitureTags, nil, true)
    PopulateMultiSelect(STYLE_KEY, ids, names, true)
    RestoreMultiSelects()
    AdvancedFilters.UpdateGroupModified("basic")
end

local function RestoreOpenGroups(state)
    for id, group in pairs(AdvancedFilters.Groups) do
        local open = state.openGroups and state.openGroups[id]
        if open == nil then
            open = id == "basic" or (group.rangeIndex ~= nil and state.controls[id .. ":combo:1"] ~= "ignore")
        end
        group.open = open
    end
end

AdvancedFilters.LoadTemplateState = function(template)
    local state = template.state or { controls = {} }
    state.controls = state.controls or {}
    AdvancedFilters.MigrateSavedGroupKeys(state.controls)
    AdvancedFilters.MigrateSavedGroupKeys(state.appliedControls)
    ValidateCraftCharacter(state)
    AdvancedFilters.saved = state
    AriesFurnitureCatalog.savedVariables.advancedFilter = state
    if AdvancedFilters.panel then AdvancedFilters.panel._afcSavedFilters = state end
    AdvancedFilters.initializing = true
    RestoreMultiSelects()

    local defaults = AdvancedFilters.GetDefaultFilterControls()
    for key, value in pairs(defaults) do
        if state.controls[key] == nil then state.controls[key] = value end
    end
    for groupIndex, labels in pairs(AdvancedFilters.CheckLabels) do
        for checkIndex in ipairs(labels) do
            AdvancedFilters.UpdateCheck(groupIndex, checkIndex)
        end
    end
    for groupIndex, choices in pairs(AdvancedFilters.ComboChoices) do
        for comboIndex, options in ipairs(choices) do
            local key = groupIndex .. ":combo:" .. comboIndex
            local selectedValue = state.controls[key] or options[1][1]
            local selectedText = GetString(options[1][2])
            for _, option in ipairs(options) do
                if option[1] == selectedValue then selectedText = GetChoiceText(option) break end
            end
            if AdvancedFilters.combos[key] then
                AdvancedFilters.combos[key].control:SetSelectedItem(selectedText)
            end
        end
    end
    for rangeIndex, definition in ipairs(AdvancedFilters.RangeDefinitions) do
        local key = definition.group .. ":range:1"
        local minValue = AdvancedFilters.ClampRangeValue(state.controls[key .. ":min"], definition.minimum, definition.maximum, definition.minimum)
        local maxValue = AdvancedFilters.ClampRangeValue(state.controls[key .. ":max"], definition.minimum, definition.maximum, definition.maximum)
        if minValue > maxValue then minValue, maxValue = maxValue, minValue end
        state.controls[key .. ":min"], state.controls[key .. ":max"] = minValue, maxValue
        AdvancedFilters.rangeWidgets[rangeIndex].minEdit:SetText(tostring(minValue))
        AdvancedFilters.rangeWidgets[rangeIndex].maxEdit:SetText(tostring(maxValue))
    end
    for groupIndex in pairs(AdvancedFilters.ConditionalGroups) do
        AdvancedFilters.UpdateConditionalGroup(groupIndex)
    end
    RestoreOpenGroups(state)
    GUI.BasicFilters.SyncHeader()
    AdvancedFilters.LayoutGroups()
    if state.appliedControls == nil then
        state.appliedControls = AdvancedFilters.CopyFilterValues(state.controls)
    end
    AdvancedFilters.initializing = false
    template.state = state
    AdvancedFilters.UpdateAllGroupModifiedMarkers()
    AdvancedFilters.UpdateTemplateList()
    GUI.RefreshMainWindow()
end

AdvancedFilters.SetActiveTemplate = function(templateId)
    local index = AdvancedFilters.FindTemplateIndex(templateId)
    if not index then return end
    local currentId = AriesFurnitureCatalog.savedVariables.activeAdvancedFilterTemplate
    local currentIndex = AdvancedFilters.FindTemplateIndex(currentId)
    if currentIndex then AdvancedFilters.templates[currentIndex].state = AdvancedFilters.saved end
    AriesFurnitureCatalog.savedVariables.activeAdvancedFilterTemplate = templateId
    AdvancedFilters.LoadTemplateState(AdvancedFilters.templates[index])
    AdvancedFilters.UpdateVisibility()
end

AdvancedFilters.AddTemplate = function()
    local savedVariables = AriesFurnitureCatalog.savedVariables
    local defaultControls = AdvancedFilters.GetDefaultFilterControls()
    local state = {
        controls = defaultControls,
        appliedControls = AdvancedFilters.CopyFilterValues(defaultControls),
        openGroups = {},
    }
    for groupId in pairs(AdvancedFilters.Groups) do
        state.openGroups[groupId] = groupId == "basic"
    end
    local templateId = tonumber(savedVariables.nextAdvancedFilterTemplateId) or 1
    savedVariables.nextAdvancedFilterTemplateId = templateId + 1
    local template = { id = templateId, name = AdvancedFilters.GetNextTemplateName(), state = state }
    table.insert(AdvancedFilters.templates, template)
    AdvancedFilters.SetActiveTemplate(templateId)
    PlaySound(SOUNDS.POSITIVE_CLICK)
end

AdvancedFilters.DeleteTemplate = function(templateId)
    if #AdvancedFilters.templates <= 1 then return end
    local index = AdvancedFilters.FindTemplateIndex(templateId)
    if not index then return end
    local wasActive = AriesFurnitureCatalog.savedVariables.activeAdvancedFilterTemplate == templateId
    table.remove(AdvancedFilters.templates, index)
    if wasActive then
        local nextTemplate = AdvancedFilters.templates[math.min(index, #AdvancedFilters.templates)]
        AriesFurnitureCatalog.savedVariables.activeAdvancedFilterTemplate = nextTemplate.id
        AdvancedFilters.LoadTemplateState(nextTemplate)
        AdvancedFilters.UpdateVisibility()
    else
        local activeIndex = AdvancedFilters.FindTemplateIndex(AriesFurnitureCatalog.savedVariables.activeAdvancedFilterTemplate)
        if not activeIndex then
            AriesFurnitureCatalog.savedVariables.activeAdvancedFilterTemplate = AdvancedFilters.templates[1].id
        end
        AdvancedFilters.UpdateTemplateList()
    end
end

AdvancedFilters.InitializeTemplateList = function()
    local savedVariables = AriesFurnitureCatalog.savedVariables
    AdvancedFilters.templatePanel = AriesFurnitureCatalogSavedFilterTemplates
    AdvancedFilters.templateScrollChild = AriesFurnitureCatalogSavedFilterTemplatesScrollChild
    AdvancedFilters.templateScrollChild:SetResizeToFitDescendents(true)
    InitializeTemplateArrows(AdvancedFilters.templatePanel)
    AdvancedFilters.templates = savedVariables.advancedFilterTemplates or {}
    savedVariables.advancedFilterTemplates = AdvancedFilters.templates

    if #AdvancedFilters.templates == 0 then
        local initialState = savedVariables.advancedFilter or { controls = {} }
        AdvancedFilters.templates[1] = { id = 1, name = AdvancedFilters.GetNextTemplateName(), state = initialState }
        savedVariables.activeAdvancedFilterTemplate = 1
    end
    local maxId = 0
    for index, template in ipairs(AdvancedFilters.templates) do
        template.id = tonumber(template.id) or index
        template.name = template.name or AdvancedFilters.GetNextTemplateName()
        template.state = template.state or { controls = {} }
        maxId = math.max(maxId, template.id)
    end
    local activeIndex = AdvancedFilters.FindTemplateIndex(savedVariables.activeAdvancedFilterTemplate)
    if not activeIndex then
        activeIndex = 1
        savedVariables.activeAdvancedFilterTemplate = AdvancedFilters.templates[activeIndex].id
    end
    savedVariables.nextAdvancedFilterTemplateId = math.max(tonumber(savedVariables.nextAdvancedFilterTemplateId) or 1, maxId + 1)

    local renameEditBox = AriesFurnitureCatalogTemplateRenameDialogEditBox
    renameEditBox:SetTextType(TEXT_TYPE_ALL)
    renameEditBox:SetMaxInputChars(40)
    renameEditBox:SetHandler("OnEnter", AdvancedFilters.SaveRenameDialog)
    renameEditBox:SetHandler("OnEscape", AdvancedFilters.CancelRenameDialog)
    AriesFurnitureCatalogTemplateRenameDialogSave:SetText(GetString(SI_NAME__AFC__ADVANCED_FILTER__TEMPLATE__SAVE))
    AriesFurnitureCatalogTemplateRenameDialogCancel:SetText(GetString(SI_DIALOG_CANCEL))
    for _, button in ipairs({
        AriesFurnitureCatalogTemplateRenameDialogSave,
        AriesFurnitureCatalogTemplateRenameDialogCancel,
    }) do
        button:SetNormalFontColor(1, 1, 1, 1)
        button:SetMouseOverFontColor(1, 1, 1, 1)
        button:SetPressedFontColor(1, 1, 1, 1)
    end
    AdvancedFilters.UpdateTemplateList()
end

AdvancedFilters.IsOrdinaryFurniture = function(item)
    return item.limitType == 0
end

AdvancedFilters.IsSpecialFurniture = function(item)
    return item.limitType == 1
end

AdvancedFilters.IsHouseInCollection = function(houseId)
    if type(GetCollectibleIdForHouse) ~= "function" or type(IsCollectibleUnlocked) ~= "function" then
        return nil
    end
    local collectibleId = GetCollectibleIdForHouse(houseId)
    if collectibleId == nil or collectibleId == 0 then
        return false
    end
    return IsCollectibleUnlocked(collectibleId)
end

AdvancedFilters.IsFurnitureAvailableFromOwnedHouse = function(item)
    if item.houses == nil then return false end
    local ownershipCouldBeChecked = false
    for _, houseInfo in pairs(item.houses) do
        local owned = AdvancedFilters.IsHouseInCollection(houseInfo[1])
        if owned ~= nil then
            ownershipCouldBeChecked = true
            if owned then return true end
        end
    end
    if not ownershipCouldBeChecked then return nil end
    return false
end

AdvancedFilters.UpdateCheck = function(groupIndex, checkIndex)
    if groupIndex == "basic" then return end -- The header owns quality and type.
    local group = AdvancedFilters.Groups[groupIndex]
    local key = groupIndex .. ":check:" .. checkIndex
    local row = AdvancedFilters.GetControl("AFCFilterCheck" .. group.controlName .. "_" .. checkIndex)
    local state = row:GetNamedChild("State")
    local label = row:GetNamedChild("Label")
    local enabled = AdvancedFilters.saved.controls[key] ~= false
    state:SetDesaturation(enabled and 0 or 1)
    state:SetAlpha(enabled and 1 or 0.38)
    label:SetText(GetString(AdvancedFilters.CheckLabels[groupIndex][checkIndex]))
    label:SetColor((enabled and ZO_DEFAULT_ENABLED_COLOR or ZO_DEFAULT_DISABLED_COLOR):UnpackRGBA())
end

AdvancedFilters.ToggleCheckbox = function(groupIndex, checkIndex)
    local key = groupIndex .. ":check:" .. checkIndex
    local controls = AdvancedFilters.saved.controls
    controls[key] = controls[key] == false
    if groupIndex == "basic" then return end -- Quality buttons are in the header.
    AdvancedFilters.UpdateCheck(groupIndex, checkIndex)
    AdvancedFilters.UpdateGroupModified(groupIndex)
end

AdvancedFilters.GetDefaultFilterControls = function()
    local defaults = {}
    for groupIndex, labels in pairs(AdvancedFilters.CheckLabels) do
        for checkIndex in ipairs(labels) do
            defaults[groupIndex .. ":check:" .. checkIndex] = true
        end
    end
    for groupIndex, choices in pairs(AdvancedFilters.ComboChoices) do
        for comboIndex, options in ipairs(choices) do
            defaults[groupIndex .. ":combo:" .. comboIndex] = options[1][1]
        end
    end
    for rangeIndex, definition in ipairs(AdvancedFilters.RangeDefinitions) do
        local key = definition.group .. ":range:1"
        defaults[key .. ":min"] = definition.minimum
        defaults[key .. ":max"] = definition.maximum
    end
    defaults[AdvancedFilters.GetCategoryControlKey("all")] = true
    for _, category in pairs(AdvancedFilters.FurnitureCategories or {}) do
        defaults[AdvancedFilters.GetCategoryControlKey("category", category.id)] = false
        for _, subcategory in pairs(category.subcategories) do
            defaults[AdvancedFilters.GetCategoryControlKey("subcategory", category.id, subcategory.id)] = true
        end
    end
    return defaults
end

function AdvancedFilters.IsDropTypeVisible(index)
    return not AdvancedFilters.DropCheckTypes[index].ones or AriesFurnitureCatalog.savedVariables.ShowOneTimeDrops ~= false
end

local function IsGroupModified(groupIndex, controls)
    if groupIndex == "basic" then
        -- Header filters still use legacy keys but do not belong to Appearance.
        return next(controls[TAG_KEY] or {}) ~= nil or next(controls[STYLE_KEY] or {}) ~= nil
    end
    local prefix = tostring(groupIndex) .. ":"
    if AdvancedFilters.Groups[groupIndex].rangeIndex and controls[prefix .. "combo:1"] == "ignore" then return false end
    for key, defaultValue in pairs(AdvancedFilters.GetDefaultFilterControls()) do
        if string.sub(key, 1, #prefix) == prefix and controls[key] ~= defaultValue then
            local index = tonumber(key:match("^drops:check:(%d+)$"))
            if not index or AdvancedFilters.IsDropTypeVisible(index) then return true end
        end
    end
    return false
end

AdvancedFilters.UpdateGroupModified = function(groupIndex)
    if not AdvancedFilters.saved or not AdvancedFilters.saved.controls then return end
    local modified = IsGroupModified(groupIndex, AdvancedFilters.saved.controls)
    local header = AdvancedFilters.GetControl("AFCFilterGroupHeader" .. AdvancedFilters.Groups[groupIndex].controlName)
    local marker = header and header:GetNamedChild("Changed")
    if marker then marker:SetHidden(not modified) end
end

AdvancedFilters.UpdateAllGroupModifiedMarkers = function()
    for _, groupIndex in ipairs(AdvancedFilters.GroupOrder) do
        AdvancedFilters.UpdateGroupModified(groupIndex)
    end
end

AdvancedFilters.UpdateConditionalGroup = function(groupIndex)
    local choices = AdvancedFilters.ComboChoices[groupIndex]
    if not AdvancedFilters.ConditionalGroups[groupIndex] or not choices then return end

    local controlName = AdvancedFilters.Groups[groupIndex].controlName
    local content = AdvancedFilters.GetControl("AFCFilterGroupContent" .. controlName)
    local mode = AdvancedFilters.saved.controls[groupIndex .. ":combo:1"] or choices[1][1][1]
    local showOtherElements = mode ~= "ignore"
    local y = 10

    for comboIndex = 1, #choices do
        local row = AdvancedFilters.GetControl("AFCFilterCombo" .. controlName .. "_" .. comboIndex)
        local visible = comboIndex == 1 or showOtherElements
        row:SetHidden(not visible)
        if visible then
            row:ClearAnchors()
            row:SetAnchor(TOPLEFT, content, TOPLEFT, 0, y)
            row:SetAnchor(TOPRIGHT, content, TOPRIGHT, 0, y)
            row:SetHeight(32)
            y = y + 34
        end
    end

    local rangeIndex = AdvancedFilters.Groups[groupIndex].rangeIndex
    if rangeIndex then
        local row = AdvancedFilters.rangeWidgets[rangeIndex].row
        row:SetHidden(not showOtherElements)
        if showOtherElements then
            row:ClearAnchors()
            row:SetAnchor(TOPLEFT, content, TOPLEFT, 0, y)
            row:SetAnchor(TOPRIGHT, content, TOPRIGHT, 0, y)
            y = y + 34
        end
    end

    local checkLabels = AdvancedFilters.CheckLabels[groupIndex] or {}
    for checkIndex = 1, #checkLabels do
        local row = AdvancedFilters.GetControl("AFCFilterCheck" .. controlName .. "_" .. checkIndex)
        local visible = showOtherElements and (groupIndex ~= "drops" or AdvancedFilters.IsDropTypeVisible(checkIndex))
        row:SetHidden(not visible)
        if visible then
            row:ClearAnchors()
            row:SetAnchor(TOPLEFT, content, TOPLEFT, 0, y)
            row:SetAnchor(TOPRIGHT, content, TOPRIGHT, 0, y)
            row:SetHeight(28)
            y = y + 28
        end
    end

    AdvancedFilters.Groups[groupIndex].contentHeight = y + 10
end

AdvancedFilters.MigrateSavedGroupKeys = function(values)
    if not values then return end
    local pending = {}
    for key, value in pairs(values or {}) do
        local numericId, suffix = tostring(key):match("^([1-8]):(.+)$")
        local groupId = numericId and AdvancedFilters.LegacyGroupIds[numericId]
        if groupId then pending[#pending + 1] = { key = groupId .. ":" .. suffix, value = value, oldKey = key } end
    end
    for _, entry in ipairs(pending) do
        if values[entry.key] == nil then values[entry.key] = entry.value end
        values[entry.oldKey] = nil
    end
    -- Old templates had no mode. Only a narrowed range was an active filter.
    for index, definition in ipairs(AdvancedFilters.RangeDefinitions) do
        local old = "basic:range:" .. index
        local low, high = values[old .. ":min"], values[old .. ":max"]
        if low ~= nil or high ~= nil then
            local key = definition.group .. ":range:1"
            local mode = definition.group .. ":combo:1"
            values[key .. ":min"] = values[key .. ":min"] or low
            values[key .. ":max"] = values[key .. ":max"] or high
            local active = (tonumber(low) or definition.minimum) > definition.minimum
                or (tonumber(high) or definition.maximum) < definition.maximum
            values[mode] = values[mode] or (active and "include" or "ignore")
            values[old .. ":min"], values[old .. ":max"] = nil, nil
        end
    end
end

AdvancedFilters.GetCategoryControlKey = function(kind, categoryId, subcategoryId)
    if kind == "all" then return "categories:category:all" end
    if kind == "category" then return "categories:category:" .. tostring(categoryId) end
    return "categories:subcategory:" .. tostring(categoryId) .. ":" .. tostring(subcategoryId)
end

AdvancedFilters.BuildFurnitureCategories = function()
    local tree = {}
    local allKey = AdvancedFilters.GetCategoryControlKey("all")
    if AdvancedFilters.saved.controls[allKey] == nil then AdvancedFilters.saved.controls[allKey] = true end
    local ignoredCategoryIds = {
        [16] = true,
        [33] = true,
        [31] = true,
        [32] = true,
        [172] = true,
        [186] = true,
        [187] = true,
        [189] = true,
        [200] = true,
        [201] = true,
        [203] = true,
        [207] = true,
        [218] = true,
        [168] = true,
        [90] = true,
        [157] = true,
        [184] = true,
    }
    if type(GetNumFurnitureCategories) ~= "function"
        or type(GetFurnitureCategoryId) ~= "function"
        or type(GetNumFurnitureSubcategories) ~= "function"
        or type(GetFurnitureSubcategoryId) ~= "function" then
        AdvancedFilters.FurnitureCategories = tree
        return
    end

    for categoryIndex = 1, GetNumFurnitureCategories() do
        local categoryId = GetFurnitureCategoryId(categoryIndex)
        local categoryName = GetFurnitureCategoryName(categoryId)
        if categoryId and not ignoredCategoryIds[categoryId] and categoryName and categoryName ~= "" then
            local category = { id = categoryId, name = categoryName, subcategories = {} }
            for subcategoryIndex = 1, GetNumFurnitureSubcategories(categoryIndex) do
                local subcategoryId = GetFurnitureSubcategoryId(categoryIndex, subcategoryIndex)
                local subcategoryName = subcategoryId and GetFurnitureCategoryName(subcategoryId)
                if subcategoryId and not ignoredCategoryIds[subcategoryId] and subcategoryName and subcategoryName ~= "" then
                    category.subcategories[subcategoryId] = { id = subcategoryId, name = subcategoryName }
                end
            end
            tree[categoryId] = category
        end
    end
    AdvancedFilters.FurnitureCategories = tree

    local controls = AdvancedFilters.saved.controls
    for _, category in pairs(tree) do
        local key = AdvancedFilters.GetCategoryControlKey("category", category.id)
        if controls[key] == nil then controls[key] = false end
        for _, child in pairs(category.subcategories) do
            local subKey = AdvancedFilters.GetCategoryControlKey("subcategory", category.id, child.id)
            if controls[subKey] == nil then controls[subKey] = true end
        end
    end
end

-- Preserve the existing flat template keys. The picker uses true for a whole
-- category and a set of IDs for a partial selection.
function AdvancedFilters.GetSelectedCategories(controls)
    local key = AdvancedFilters.GetCategoryControlKey
    local selected = {}
    if controls[key("all")] then return selected end
    for id, category in pairs(AdvancedFilters.FurnitureCategories) do
        if controls[key("category", id)] then
            local children, complete = {}, true
            for subId in pairs(category.subcategories) do
                if controls[key("subcategory", id, subId)] ~= false then
                    children[subId] = true
                else
                    complete = false
                end
            end
            -- Legacy templates with no checked children match the whole category.
            selected[id] = (complete or not next(children)) and true or children
        end
    end
    return selected
end

function AdvancedFilters.SetCategories(selected)
    local controls = AdvancedFilters.saved.controls
    local key = AdvancedFilters.GetCategoryControlKey
    controls[key("all")] = not next(selected)
    for id, category in pairs(AdvancedFilters.FurnitureCategories) do
        local choice = selected[id]
        controls[key("category", id)] = choice ~= nil
        for subId in pairs(category.subcategories) do
            controls[key("subcategory", id, subId)] = not choice or choice == true or choice[subId] == true
        end
    end
end

AdvancedFilters.SetComboChoice = function(groupIndex, comboIndex, value)
    local key = groupIndex .. ":combo:" .. comboIndex
    AdvancedFilters.saved.controls[key] = value
    if comboIndex == 1 and AdvancedFilters.ConditionalGroups[groupIndex] and not AdvancedFilters.initializing then
        AdvancedFilters.UpdateConditionalGroup(groupIndex)
        AdvancedFilters.LayoutGroups()
    end
    AdvancedFilters.UpdateGroupModified(groupIndex)
end

AdvancedFilters.CheckLabels = {
    basic = {
        SI_NAME__AFC__ADVANCED_FILTER__QUALITY__NORMAL,
        SI_NAME__AFC__ADVANCED_FILTER__QUALITY__GOOD,
        SI_NAME__AFC__ADVANCED_FILTER__QUALITY__SUPERIOR,
        SI_NAME__AFC__ADVANCED_FILTER__QUALITY__EPIC,
        SI_NAME__AFC__ADVANCED_FILTER__QUALITY__LEGENDARY,
        SI_NAME__AFC__ADVANCED_FILTER__BASIC__ORDINARY,
        SI_NAME__AFC__ADVANCED_FILTER__BASIC__SPECIAL,
    },
    craft = Data.CraftProfessionLabels,
    traders = {
        SI_NAME__AFC__ADVANCED_FILTER__TRADERS__GOLD,
        SI_NAME__AFC__ADVANCED_FILTER__TRADERS__VOUCHERS,
        SI_NAME__AFC__ADVANCED_FILTER__TRADERS__AP,
        SI_NAME__AFC__ADVANCED_FILTER__TRADERS__TELVAR,
        SI_NAME__AFC__ADVANCED_FILTER__TRADERS__FORTUNES,
    },
    drops = {
        SI_NAME__AFC__ADVANCED_FILTER__DROP__CRIME,
        SI_NAME__AFC__ADVANCED_FILTER__DROP__CONTAINER,
        SI_NAME__AFC__ADVANCED_FILTER__DROP__CHEST,
        SI_NAME__AFC__ADVANCED_FILTER__DROP__RESOURCES,
        SI_NAME__AFC__ADVANCED_FILTER__DROP__FISH,
        SI_NAME__AFC__ADVANCED_FILTER__DROP__ENEMIES,
        SI_NAME__AFC__ADVANCED_FILTER__DROP__QUESTS,
        SI_NAME__AFC__ADVANCED_FILTER__DROP__DAILY,
        SI_NAME__AFC__ADVANCED_FILTER__DROP__ACTIVITY,
        SI_NAME__AFC__ADVANCED_FILTER__DROP__EVENTS,
        SI_NAME__AFC__ADVANCED_FILTER__DROP__OTHER,
        SI_NAME__AFC__ADVANCED_FILTER__DROP__ONES,
    },
}

AdvancedFilters.LayoutGroups = function()
    local child = AdvancedFilters.scrollChild
    local y = 0
    for _, groupIndex in ipairs(AdvancedFilters.GroupOrder) do
        local group = AdvancedFilters.Groups[groupIndex]
        local header = AdvancedFilters.GetControl("AFCFilterGroupHeader" .. group.controlName)
        local content = AdvancedFilters.GetControl("AFCFilterGroupContent" .. group.controlName)
        local arrow = header:GetNamedChild("Arrow")
        header:ClearAnchors()
        header:SetAnchor(TOPLEFT, child, TOPLEFT, 6, y)
        header:SetAnchor(TOPRIGHT, child, TOPRIGHT, -4, y)
        content:ClearAnchors()
        content:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 12, 0)
        content:SetAnchor(TOPRIGHT, header, BOTTOMRIGHT, -10, 0)
		content:SetHeight(group.contentHeight)
        header:SetHidden(group.hidden == true)
        content:SetHidden(group.hidden or not group.open)
        arrow:SetTexture(group.open and "EsoUI\\Art\\Miscellaneous\\list_sortup.dds" or "EsoUI\\Art\\Miscellaneous\\list_sortdown.dds")
        if not group.hidden then
            y = y + 30
            if group.open then y = y + group.contentHeight end
        end
    end
    child:SetHeight(math.max(1, y))
end

AdvancedFilters.ToggleGroup = function(groupIndex)
    local group = AdvancedFilters.Groups[groupIndex]
    group.open = not group.open
    AdvancedFilters.saved.openGroups = AdvancedFilters.saved.openGroups or {}
    AdvancedFilters.saved.openGroups[groupIndex] = group.open
    AdvancedFilters.LayoutGroups()
end

AdvancedFilters.NormalizeRange = function(rangeIndex)
    local definition = AdvancedFilters.RangeDefinitions[rangeIndex]
    local key = definition.group .. ":range:1"
    local widget = AdvancedFilters.rangeWidgets[rangeIndex]
    local minimum = AdvancedFilters.ClampRangeValue(widget.minEdit:GetText(), definition.minimum, definition.maximum, definition.minimum)
    local maximum = AdvancedFilters.ClampRangeValue(widget.maxEdit:GetText(), definition.minimum, definition.maximum, definition.maximum)
    if minimum > maximum then minimum, maximum = maximum, minimum end
    widget.minEdit:SetText(tostring(minimum))
    widget.maxEdit:SetText(tostring(maximum))
    AdvancedFilters.saved.controls[key .. ":min"] = minimum
    AdvancedFilters.saved.controls[key .. ":max"] = maximum
    AdvancedFilters.UpdateGroupModified(definition.group)
end

AdvancedFilters.OnRangeTextChanged = function(edit, key, definition)
    local value = tonumber(edit:GetText())
    AdvancedFilters.saved.controls[key] = value ~= nil
        and AdvancedFilters.ClampRangeValue(value, definition.minimum, definition.maximum, definition.minimum)
        or nil
    AdvancedFilters.UpdateGroupModified(definition.group)
end

AdvancedFilters.UpdateInventoryLayout = function()
    AdvancedFilters.Groups.owned.hidden = not Inventory.IsEnabled()
end

AdvancedFilters.Initialize = function()
    local panel = AriesFurnitureCatalogGuiMainWindow_ListContainer_FilterPanel
    AdvancedFilters.panel = panel
    AdvancedFilters.scrollChild = AdvancedFilters.GetControl("ScrollChild")
    AdvancedFilters.scrollChild:SetResizeToFitDescendents(true)
    AdvancedFilters.SortGroupOrderByXmlAnchors()
    local savedVariables = AriesFurnitureCatalog.savedVariables
    AdvancedFilters.templates = savedVariables.advancedFilterTemplates or {}
    savedVariables.advancedFilterTemplates = AdvancedFilters.templates
    if #AdvancedFilters.templates == 0 then
        AdvancedFilters.templates[1] = {
            id = 1,
            name = AdvancedFilters.GetNextTemplateName(),
            state = savedVariables.advancedFilter or { controls = {} },
        }
        savedVariables.activeAdvancedFilterTemplate = 1
    end
    local maxTemplateId = 0
    for index, template in ipairs(AdvancedFilters.templates) do
        template.id = tonumber(template.id) or index
        template.name = template.name or AdvancedFilters.GetNextTemplateName()
        template.state = template.state or { controls = {} }
        maxTemplateId = math.max(maxTemplateId, template.id)
    end
    local activeTemplateIndex = AdvancedFilters.FindTemplateIndex(savedVariables.activeAdvancedFilterTemplate)
    if not activeTemplateIndex then
        activeTemplateIndex = 1
        savedVariables.activeAdvancedFilterTemplate = AdvancedFilters.templates[1].id
    end
    savedVariables.nextAdvancedFilterTemplateId = math.max(tonumber(savedVariables.nextAdvancedFilterTemplateId) or 1, maxTemplateId + 1)
    AdvancedFilters.saved = AdvancedFilters.templates[activeTemplateIndex].state
    savedVariables.advancedFilter = nil
    AdvancedFilters.saved.controls = AdvancedFilters.saved.controls or {}
    AdvancedFilters.MigrateSavedGroupKeys(AdvancedFilters.saved.controls)
    AdvancedFilters.MigrateSavedGroupKeys(AdvancedFilters.saved.appliedControls)
    InitializeCraftCharacters()
    ValidateCraftCharacter(AdvancedFilters.saved)
    AdvancedFilters.initializing = true
    panel._afcSavedFilters = AdvancedFilters.saved
    AdvancedFilters.FilterApplyButton = AriesFurnitureCatalogGuiMainWindow_ListContainer_FilterApply
    AdvancedFilters.FilterResetButton = AriesFurnitureCatalogGuiMainWindow_ListContainer_FilterReset
    AdvancedFilters.FilterApplyButton:SetText(GetString(SI_NAME__AFC__ADVANCED_FILTER__BUTTON__APPLY))
    AdvancedFilters.FilterResetButton:SetText(GetString(SI_NAME__AFC__ADVANCED_FILTER__BUTTON__RESET))
    AdvancedFilters.rangeWidgets = {}

    for groupIndex, labels in pairs(AdvancedFilters.CheckLabels) do
        for checkIndex in ipairs(labels) do
            local key = groupIndex .. ":check:" .. checkIndex
            if AdvancedFilters.saved.controls[key] == nil then AdvancedFilters.saved.controls[key] = true end
            AdvancedFilters.UpdateCheck(groupIndex, checkIndex)
        end
    end

    for groupIndex, choices in pairs(AdvancedFilters.ComboChoices) do
        for comboIndex, options in ipairs(choices) do
            local thisGroupIndex, thisComboIndex = groupIndex, comboIndex
            local key = groupIndex .. ":combo:" .. comboIndex
            local comboControl = AdvancedFilters.GetControl("AFCFilterCombo" .. AdvancedFilters.Groups[groupIndex].controlName .. "_" .. comboIndex .. "Control")
            local combo = ZO_ComboBox_ObjectFromContainer(comboControl)
            combo:SetSortsItems(false)
            local defaultValue = options[1][1]
            local selectedValue = AdvancedFilters.saved.controls[key] or defaultValue
            local selectedText = GetString(options[1][2])
            for _, option in ipairs(options) do
                local choice = option
                local text = GetChoiceText(choice)
                if choice[1] == selectedValue then selectedText = text end
                combo:AddItem(combo:CreateItemEntry(text, function()
                    AdvancedFilters.SetComboChoice(thisGroupIndex, thisComboIndex, choice[1])
                end))
            end
            AdvancedFilters.saved.controls[key] = selectedValue
            combo:SetSelectedItem(selectedText)
            AdvancedFilters.combos = AdvancedFilters.combos or {}
            AdvancedFilters.combos[key] = { control = combo, container = comboControl, defaultValue = defaultValue, defaultText = GetString(options[1][2]) }
        end
    end

    for rangeIndex, definition in ipairs(AdvancedFilters.RangeDefinitions) do
        local thisRangeIndex = rangeIndex
        local thisDefinition = definition
        local row = AdvancedFilters.GetControl("AFCFilterRange" .. AdvancedFilters.Groups[definition.group].controlName)
        local key = definition.group .. ":range:1"
        local minKey, maxKey = key .. ":min", key .. ":max"
        local thisMinKey, thisMaxKey = minKey, maxKey
        local minValue = AdvancedFilters.ClampRangeValue(AdvancedFilters.saved.controls[minKey], definition.minimum, definition.maximum, definition.minimum)
        local maxValue = AdvancedFilters.ClampRangeValue(AdvancedFilters.saved.controls[maxKey], definition.minimum, definition.maximum, definition.maximum)
        if minValue > maxValue then minValue, maxValue = maxValue, minValue end
        AdvancedFilters.saved.controls[minKey], AdvancedFilters.saved.controls[maxKey] = minValue, maxValue
        local minBackdrop = row:GetNamedChild("MinBackdrop")
        local maxBackdrop = row:GetNamedChild("MaxBackdrop")
        local minEdit = minBackdrop:GetNamedChild("Min")
        local maxEdit = maxBackdrop:GetNamedChild("Max")
        minEdit:ClearAnchors()
        minEdit:SetAnchor(TOPLEFT, minBackdrop, TOPLEFT, 2, 2)
        minEdit:SetAnchor(BOTTOMRIGHT, minBackdrop, BOTTOMRIGHT, -2, -2)
        maxEdit:ClearAnchors()
        maxEdit:SetAnchor(TOPLEFT, maxBackdrop, TOPLEFT, 2, 2)
        maxEdit:SetAnchor(BOTTOMRIGHT, maxBackdrop, BOTTOMRIGHT, -2, -2)
        minEdit:SetTextType(TEXT_TYPE_NUMERIC)
        maxEdit:SetTextType(TEXT_TYPE_NUMERIC)
        minEdit:SetFont("ZoFontGame")
        maxEdit:SetFont("ZoFontGame")
        minEdit:SetMaxInputChars(#tostring(definition.maximum))
        maxEdit:SetMaxInputChars(#tostring(definition.maximum))
        minEdit:SetText(tostring(minValue))
        maxEdit:SetText(tostring(maxValue))
        AdvancedFilters.rangeWidgets[rangeIndex] = { minEdit = minEdit, maxEdit = maxEdit, row = row }
        minEdit:SetHandler("OnTextChanged", function(edit)
            AdvancedFilters.OnRangeTextChanged(edit, thisMinKey, thisDefinition)
        end)
        maxEdit:SetHandler("OnTextChanged", function(edit)
            AdvancedFilters.OnRangeTextChanged(edit, thisMaxKey, thisDefinition)
        end)
        minEdit:SetHandler("OnFocusLost", function() AdvancedFilters.NormalizeRange(thisRangeIndex) end)
        maxEdit:SetHandler("OnFocusLost", function() AdvancedFilters.NormalizeRange(thisRangeIndex) end)
    end

    for _, groupId in ipairs(AdvancedFilters.GroupOrder) do
        local group = AdvancedFilters.Groups[groupId]
        group.contentHeight = AdvancedFilters.GetControl("AFCFilterGroupContent" .. group.controlName):GetHeight()
    end
    AdvancedFilters.Groups.price.hidden = TamrielTradeCentrePrice == nil
    AdvancedFilters.UpdateInventoryLayout()
    for groupIndex in pairs(AdvancedFilters.ConditionalGroups) do
        AdvancedFilters.UpdateConditionalGroup(groupIndex)
    end
    AdvancedFilters.BuildFurnitureCategories()
    GUI.BasicFilters.InitCategories(AdvancedFilters.FurnitureCategories)
    InitMultiSelect(TAG_KEY, "AFCFilterTagsBasic",
        SI_NAME__AFC__ADVANCED_FILTER__BASIC__TAG_COUNT, SI_NAME__AFC__ADVANCED_FILTER__BASIC__ALL_TAGS)
    InitMultiSelect(STYLE_KEY, "AFCFilterStylesBasic",
        SI_NAME__AFC__ADVANCED_FILTER__BASIC__STYLE_COUNT, SI_NAME__AFC__ADVANCED_FILTER__BASIC__ALL_STYLES)
    InitMultiSelect(TAG_KEY, "AFCBasicFiltersTags",
        SI_NAME__AFC__ADVANCED_FILTER__BASIC__TAG_COUNT, SI_NAME__AFC__ADVANCED_FILTER__BASIC__ALL_TAGS, true)
    InitMultiSelect(STYLE_KEY, "AFCBasicFiltersStyles",
        SI_NAME__AFC__ADVANCED_FILTER__BASIC__STYLE_COUNT, SI_NAME__AFC__ADVANCED_FILTER__BASIC__ALL_STYLES, true)
    CALLBACK_MANAGER:RegisterCallback("AriesFurnitureCatalog_DataReady", PopulateMultiSelects)
    PopulateMultiSelects()
    AdvancedFilters.initializing = false
    RestoreOpenGroups(AdvancedFilters.saved)
    AdvancedFilters.LayoutGroups()
    AdvancedFilters.UpdateAllGroupModifiedMarkers()
    if AdvancedFilters.saved.appliedControls == nil then
        AdvancedFilters.saved.appliedControls = AdvancedFilters.CopyFilterValues(AdvancedFilters.saved.controls)
    end
    AdvancedFilters.templates[activeTemplateIndex].state = AdvancedFilters.saved
    AdvancedFilters.InitializeTemplateList()
end

AdvancedFilters.ApplyChanges = function()
    for rangeIndex = 1, #AdvancedFilters.RangeDefinitions do
        AdvancedFilters.NormalizeRange(rangeIndex)
    end
    AdvancedFilters.saved.appliedControls = AdvancedFilters.CopyFilterValues(AdvancedFilters.saved.controls)
    local activeIndex = AdvancedFilters.FindTemplateIndex(AriesFurnitureCatalog.savedVariables.activeAdvancedFilterTemplate)
    if activeIndex then AdvancedFilters.templates[activeIndex].state = AdvancedFilters.saved end
    AriesFurnitureCatalog.savedVariables.advancedFilter = AdvancedFilters.saved
    AdvancedFilters.UpdateAllGroupModifiedMarkers()
    GUI.RefreshMainWindow()
end

AdvancedFilters.Reset = function()
    AdvancedFilters.saved.controls[TAG_KEY] = nil
    AdvancedFilters.saved.controls[STYLE_KEY] = nil
    RestoreMultiSelects()
    for groupIndex, labels in pairs(AdvancedFilters.CheckLabels) do
        for checkIndex in ipairs(labels) do
            AdvancedFilters.saved.controls[groupIndex .. ":check:" .. checkIndex] = true
            AdvancedFilters.UpdateCheck(groupIndex, checkIndex)
        end
    end
    for key, widget in pairs(AdvancedFilters.combos or {}) do
        widget.control:SetSelectedItem(widget.defaultText)
        AdvancedFilters.saved.controls[key] = widget.defaultValue
    end
    for groupIndex in pairs(AdvancedFilters.ConditionalGroups) do
        AdvancedFilters.UpdateConditionalGroup(groupIndex)
    end
    AdvancedFilters.SetCategories({})
    for _, groupIndex in ipairs(AdvancedFilters.GroupOrder) do
        AdvancedFilters.Groups[groupIndex].open = groupIndex == "basic"
    end
    AdvancedFilters.saved.openGroups = {}
    for groupIndex, group in pairs(AdvancedFilters.Groups) do
        AdvancedFilters.saved.openGroups[groupIndex] = group.open
    end
    GUI.BasicFilters.SyncHeader()
    AdvancedFilters.LayoutGroups()
    for rangeIndex, definition in ipairs(AdvancedFilters.RangeDefinitions) do
        local widget = AdvancedFilters.rangeWidgets[rangeIndex]
        widget.minEdit:SetText(tostring(definition.minimum))
        widget.maxEdit:SetText(tostring(definition.maximum))
        AdvancedFilters.saved.controls[definition.group .. ":range:1:min"] = definition.minimum
        AdvancedFilters.saved.controls[definition.group .. ":range:1:max"] = definition.maximum
    end
    AdvancedFilters.saved.appliedControls = AdvancedFilters.CopyFilterValues(AdvancedFilters.saved.controls)
    local activeIndex = AdvancedFilters.FindTemplateIndex(AriesFurnitureCatalog.savedVariables.activeAdvancedFilterTemplate)
    if activeIndex then AdvancedFilters.templates[activeIndex].state = AdvancedFilters.saved end
    AriesFurnitureCatalog.savedVariables.advancedFilter = AdvancedFilters.saved
    AdvancedFilters.UpdateAllGroupModifiedMarkers()
    GUI.RefreshMainWindow()
end

AdvancedFilters.UpdateVisibility = function()
    local hidden = AriesFurnitureCatalog.savedVariables.advancedFilter == nil
    local filterHeader = AriesFurnitureCatalogGuiMainWindow_ListContainer_Headers_FiltersHeader
    GUI.BasicFilters.SetVisible(hidden)
    AdvancedFilters.panel:SetHidden(hidden)
    filterHeader:SetHidden(hidden)
    AdvancedFilters.FilterApplyButton:SetHidden(hidden)
    AdvancedFilters.FilterResetButton:SetHidden(hidden)
    local mainWindowHidden = AriesFurnitureCatalogGuiMainWindow:IsHidden()
    AdvancedFilters.templatePanel:SetHidden(hidden or mainWindowHidden)
    if hidden or mainWindowHidden then
        AdvancedFilters.renameTemplateId = nil
        if not AriesFurnitureCatalogTemplateRenameDialog:IsHidden() then
            AriesFurnitureCatalogTemplateRenameDialog:SetHidden(true)
            AriesFurnitureCatalogTemplateRenameDialogEditBox:LoseFocus()
        end
    end
    local panelWidth = hidden and 1 or 300
    AdvancedFilters.panel:SetWidth(panelWidth)
    filterHeader:SetWidth(panelWidth)
    AdvancedFilters.scrollChild:SetWidth(math.max(1, AdvancedFilters.panel:GetWidth() - 24))
end

AdvancedFilters.TogglePanel = function()
    if AriesFurnitureCatalog.savedVariables.advancedFilter == nil then
        AriesFurnitureCatalog.savedVariables.advancedFilter = AdvancedFilters.saved
    else
        AdvancedFilters.saved = AriesFurnitureCatalog.savedVariables.advancedFilter
        AriesFurnitureCatalog.savedVariables.advancedFilter = nil
    end
    AdvancedFilters.UpdateVisibility()
    AdvancedFilters.UpdateTemplateList()
    GUI.RefreshMainWindow()
end


AdvancedFilters.GetAdvancedControl = function(controls, group, controlType, index, defaultValue)
    local value = controls and controls[tostring(group) .. ":" .. controlType .. ":" .. tostring(index)]
    if value == nil then return defaultValue end
    return value
end

AdvancedFilters.IsAdvancedChecked = function(controls, group, index, defaultValue)
    local value = controls and controls[tostring(group) .. ":check:" .. tostring(index)]
    if value == nil then return defaultValue end
    return value == true
end

AdvancedFilters.GetAdvancedRange = function(controls, group, index, minimum, maximum)
    local key = tostring(group) .. ":range:" .. tostring(index)
    local rangeMinimum = tonumber(controls and controls[key .. ":min"]) or minimum
    local rangeMaximum = tonumber(controls and controls[key .. ":max"]) or maximum
    rangeMinimum = math.max(minimum, math.min(maximum, math.floor(rangeMinimum)))
    rangeMaximum = math.max(minimum, math.min(maximum, math.floor(rangeMaximum)))
    if rangeMinimum > rangeMaximum then
        rangeMinimum, rangeMaximum = rangeMaximum, rangeMinimum
    end
    return rangeMinimum, rangeMaximum
end

AdvancedFilters.IsWithinAdvancedRange = function(value, rangeMinimum, rangeMaximum)
    value = tonumber(value) or 0
    return value >= rangeMinimum and value <= rangeMaximum
end

AdvancedFilters.MatchGroupMode = function(mode, matches)
    if mode == "include" then return matches end
    if mode == "exclude" then return not matches end
    return true
end

local function MatchesRange(controls, index, mode, value)
    local def = AdvancedFilters.RangeDefinitions[index]
    local low, high = AdvancedFilters.GetAdvancedRange(controls, def.group, 1, def.minimum, def.maximum)
    return AdvancedFilters.MatchGroupMode(mode, AdvancedFilters.IsWithinAdvancedRange(value, low, high))
end

AdvancedFilters.HasAnySelectedCheckbox = function(controls, group, firstIndex, lastIndex)
    for index = firstIndex, lastIndex do
        if AdvancedFilters.IsAdvancedChecked(controls, group, index, true) then return true end
    end
    return false
end

local QUALITY_CHECKS = {
    [ITEM_QUALITY_NORMAL] = 1,
    [ITEM_QUALITY_MAGIC] = 2,
    [ITEM_QUALITY_ARCANE] = 3,
    [ITEM_QUALITY_ARTIFACT] = 4,
    [ITEM_QUALITY_LEGENDARY] = 5,
}

AdvancedFilters.DropCheckTypes = {
    [1] = { crime = true },
    [2] = { container = true },
    [3] = { chest = true },
    [4] = { res = true },
    [5] = { fish = true },
    [6] = { enemy = true },
    [7] = { quest_ach = true },
    [8] = { daily = true },
    [9] = { acti = true },
    [10] = { event = true },
    [11] = { other = true },
    [12] = { ones = true },
}

AdvancedFilters.GetItemDropTypes = function(item)
    local result = {}
    if item.drop then
        for dataType, dropIds in pairs(item.drop) do
            for _, dropId in pairs(dropIds) do
                local drop = Data.Consts.Drops[dropId]
                local dropType = drop and drop.type or dataType
                if dropType then result[dropType] = true end
            end
        end
    end
    if item.bundles and item.bundles.drop then
        result.quest_ach = true
    end
    return result
end

AdvancedFilters.MatchesCraftFilter = function(item, controls)
    if item.bp == nil then return false end

    local recipeMode = AdvancedFilters.GetAdvancedControl(controls, "craft", "combo", 2, "all")
    if recipeMode ~= "all" then
        local characterId = AdvancedFilters.GetAdvancedControl(controls, "craft", "combo", 3, "all")
        local known = Data.IsRecipeKnown(item.bp, characterId)
        if known == nil or known ~= (recipeMode == "known") then return false end
    end

    if not AdvancedFilters.HasAnySelectedCheckbox(controls, "craft", 1, 7) then return true end

    local allProfessionsSelected = true
    for i = 1, 7 do
        if not AdvancedFilters.IsAdvancedChecked(controls, "craft", i, true) then
            allProfessionsSelected = false
            break
        end
    end
    if allProfessionsSelected then return true end

    local profession = Data.GetFurnitureCraftProfession(item.id)
    if profession then
        if profession and AdvancedFilters.IsAdvancedChecked(controls, "craft", profession, true) then return true end
    end
    return false
end

AdvancedFilters.MatchesAntiquityFilter = function(item, controls)
    if item.ant ~= true then return false end
    local acquisition = AdvancedFilters.GetAdvancedControl(controls, "antiquity", "combo", 2, "all")
    if acquisition == "all" then return true end
    local purchasable = item.sell ~= nil
    if purchasable == nil then return false end
    if acquisition == "purchasable" then return purchasable end
    if acquisition == "not_purchasable" then return not purchasable end
    return true
end

AdvancedFilters.MerchantCurrencies = { "gold", "vouchers", "ap", "telvars", "fortunes" }
AdvancedFilters.MatchesMerchantFilter = function(item, controls)
    local hasSelectedCurrency = false
    local hasMatchingCurrency = false
    for index, currency in ipairs(AdvancedFilters.MerchantCurrencies) do
        if AdvancedFilters.IsAdvancedChecked(controls, "traders", index, true) then
            hasSelectedCurrency = true
            if item.sell and item.sell[currency] ~= nil then hasMatchingCurrency = true end
            if currency == "gold" and item.bundles and item.bundles.gold then hasMatchingCurrency = true end
        end
    end
    if hasSelectedCurrency and not hasMatchingCurrency then return false end

    local requirement = AdvancedFilters.GetAdvancedControl(controls, "traders", "combo", 2, "all")
    local hasRequirement = item.req_a ~= nil or item.req_q ~= nil
    if requirement == "has_requirement" and not hasRequirement then return false end
    if requirement == "no_requirement" and hasRequirement then return false end
    if requirement == "achievement_completed" and not (item.req_a and item.req_a > 1 and item.req_a_completed == true) then return false end
    if requirement == "achievement_not_completed" and not (item.req_a and item.req_a > 1 and item.req_a_completed ~= true) then return false end
    if requirement == "quest" and item.req_q == nil then return false end
    return true
end

AdvancedFilters.MatchesDropFilter = function(item, controls)
    if item.drop == nil and (item.bundles == nil or item.bundles.drop == nil) then return false end
    local dropTypes = AdvancedFilters.GetItemDropTypes(item)
    if AriesFurnitureCatalog.savedVariables.ShowOneTimeDrops == false then
        dropTypes.ones = nil
        if not next(dropTypes) then return false end
    end
    local hasSelection = false
    for index, types in pairs(AdvancedFilters.DropCheckTypes) do
        if AdvancedFilters.IsDropTypeVisible(index) and AdvancedFilters.IsAdvancedChecked(controls, "drops", index, true) then
            hasSelection = true
            for dropType in pairs(types) do
                if dropTypes[dropType] then return true end
            end
        end
    end
    return not hasSelection
end

AdvancedFilters.ShopSources = {
    function(item) return item.sell and item.sell.crowns ~= nil or item.bundles and item.bundles.crowns ~= nil end,
    function(item) return item.sell and item.sell.trade_bars ~= nil end,
    function(item) return item.crates ~= nil end,
    function(item) return item.bundles and item.bundles.tomes ~= nil end,
}

AdvancedFilters.MatchesShopFilters = function(item, controls)
    local hasIncludedSource = false
    local hasAnyIncludedMode = false
    local hasOrIncludedSource = false
    local hasAnyOrIncludeMode = false
    for index, sourceCheck in ipairs(AdvancedFilters.ShopSources) do
        local mode = AdvancedFilters.GetAdvancedControl(controls, "shops", "combo", index, "ignore")
        local hasSource = sourceCheck(item) == true
        if mode == "include" then
            hasAnyIncludedMode = true
            if hasSource then hasIncludedSource = true end
        elseif mode == "or_include" then
            hasAnyOrIncludeMode = true
            if hasSource then hasOrIncludedSource = true end
        elseif mode == "exclude" and hasSource then
            return false, hasAnyOrIncludeMode, hasOrIncludedSource
        end
    end
    local passesRequiredIncludes = not hasAnyIncludedMode or hasIncludedSource
    return passesRequiredIncludes, hasAnyOrIncludeMode, hasOrIncludedSource
end

AdvancedFilters.MatchesHouseFilter = function(item, controls)
    if item.houses == nil then return false end
    local ownership = AdvancedFilters.GetAdvancedControl(controls, "houses", "combo", 2, "all")
    if ownership == "all" then return true end
    local inOwnedHouse = AdvancedFilters.IsFurnitureAvailableFromOwnedHouse(item)
    if inOwnedHouse == nil then return false end
    if ownership == "in_collection" then return inOwnedHouse end
    if ownership == "not_in_collection" then return not inOwnedHouse end
    return true
end

AdvancedFilters.MatchesStylesAndTags = function(item, controls)
    local selectedStyles = controls[STYLE_KEY]
    if selectedStyles and next(selectedStyles) then
        local matched = false
        for _, id in ipairs(item.styles or {}) do
            if selectedStyles[id] then
                matched = true
                break
            end
        end
        if not matched then return false end
    end
    local selectedTags = controls[TAG_KEY]
    if selectedTags and next(selectedTags) then
        local matched = false
        for tag in pairs(item.tags or {}) do
            if selectedTags[tag] then
                matched = true
                break
            end
        end
        if not matched then return false end
    end
    return true
end

AdvancedFilters.MatchesAdvancedFilters = function(item, controls)
    controls = controls or {}
    if not AdvancedFilters.MatchesStylesAndTags(item, controls) then return false end
    local hasOrIncludeMode = false
    local matchesAnyOrIncludeMode = false
    local function applyMode(mode, matchFunction)
        if mode == "ignore" then return true end
        local matches = matchFunction()
        if mode == "or_include" then
            hasOrIncludeMode = true
            if matches then matchesAnyOrIncludeMode = true end
            return true
        end
        return AdvancedFilters.MatchGroupMode(mode, matches)
    end

    local ordinary = AdvancedFilters.IsAdvancedChecked(controls, "basic", 6, true)
    local special = AdvancedFilters.IsAdvancedChecked(controls, "basic", 7, true)
    if ordinary ~= special then
        local matchesType = ordinary and AdvancedFilters.IsOrdinaryFurniture(item) == true
            or special and AdvancedFilters.IsSpecialFurniture(item) == true
        if not matchesType then return false end
    end

    local selectedAnyQuality = false
    for _, checkboxIndex in pairs(QUALITY_CHECKS) do
        if AdvancedFilters.IsAdvancedChecked(controls, "basic", checkboxIndex, true) then
            selectedAnyQuality = true
            break
        end
    end
    if selectedAnyQuality then
        local quality = item.link and GetItemLinkQuality(item.link)
        local qualityCheckbox = quality and QUALITY_CHECKS[quality]
        if qualityCheckbox and not AdvancedFilters.IsAdvancedChecked(controls, "basic", qualityCheckbox, true) then
            return false
        elseif qualityCheckbox == nil then
            return false
        end
    end

    local priceMode = controls["price:combo:1"]
    if priceMode and priceMode ~= "ignore" and TamrielTradeCentrePrice then
        local price = tonumber(item.ttcPrice)
        if not price or price < 0 then price = tonumber(Data.GetTTCPrice(item.link)) or 0 end
        if not MatchesRange(controls, 1, priceMode, price) then return false end
    end

    local ownedMode = controls["owned:combo:1"]
    if ownedMode and ownedMode ~= "ignore" and Inventory.IsEnabled() then
        local count = Inventory.GetItemInfo(item.id, item.link)
        if not MatchesRange(controls, 2, ownedMode, count) then return false end
    end

    local craftMode = AdvancedFilters.GetAdvancedControl(controls, "craft", "combo", 1, "ignore")
    if not applyMode(craftMode, function() return AdvancedFilters.MatchesCraftFilter(item, controls) end) then return false end
    local antiquityMode = AdvancedFilters.GetAdvancedControl(controls, "antiquity", "combo", 1, "ignore")
    if not applyMode(antiquityMode, function() return AdvancedFilters.MatchesAntiquityFilter(item, controls) end) then return false end
    local merchantMode = AdvancedFilters.GetAdvancedControl(controls, "traders", "combo", 1, "ignore")
    if not applyMode(merchantMode, function() return AdvancedFilters.MatchesMerchantFilter(item, controls) end) then return false end
    local dropMode = AdvancedFilters.GetAdvancedControl(controls, "drops", "combo", 1, "ignore")
    if not applyMode(dropMode, function() return AdvancedFilters.MatchesDropFilter(item, controls) end) then return false end
    local shopMatches, shopHasOrMode, shopMatchesOrMode = AdvancedFilters.MatchesShopFilters(item, controls)
    if not shopMatches then return false end
    if shopHasOrMode then
        hasOrIncludeMode = true
        if shopMatchesOrMode then matchesAnyOrIncludeMode = true end
    end
    local houseMode = AdvancedFilters.GetAdvancedControl(controls, "houses", "combo", 1, "ignore")
    if not applyMode(houseMode, function() return AdvancedFilters.MatchesHouseFilter(item, controls) end) then return false end

    local allCategoriesKey = AdvancedFilters.GetCategoryControlKey("all")
    if controls[allCategoriesKey] ~= true then
        local selectedCategoryCount = 0
        local categoryMatched = false
        for _, category in pairs(AdvancedFilters.FurnitureCategories or {}) do
            local categoryKey = AdvancedFilters.GetCategoryControlKey("category", category.id)
            if controls[categoryKey] == true then
                selectedCategoryCount = selectedCategoryCount + 1
                if item.categoryId == category.id then
                    if next(category.subcategories) == nil then
                        categoryMatched = true
                    else
                        local hasSelectedSubcategory = false
                        for _, subcategory in pairs(category.subcategories) do
                            local subcategoryKey = AdvancedFilters.GetCategoryControlKey("subcategory", category.id, subcategory.id)
                            if controls[subcategoryKey] ~= false and item.subcategoryId == subcategory.id then
                                categoryMatched = true
                            end
                            if controls[subcategoryKey] ~= false then hasSelectedSubcategory = true end
                        end
                        if not hasSelectedSubcategory then categoryMatched = true end
                    end
                end
            end
        end
        if selectedCategoryCount > 0 and not categoryMatched then return false end
    end
    if hasOrIncludeMode and not matchesAnyOrIncludeMode then return false end
    return true
end
