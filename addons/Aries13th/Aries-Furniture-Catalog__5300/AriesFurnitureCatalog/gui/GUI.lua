AriesFurnitureCatalog = AriesFurnitureCatalog or {}
AriesFurnitureCatalog.GUI = AriesFurnitureCatalog.GUI or {}
local GUI = AriesFurnitureCatalog.GUI

GUI.Header = nil
GUI.Footer = nil
GUI.CurrentFilters = {}
GUI.CurrentData = {}

function GUI.Init()
    GUI.Header = AriesFurnitureCatalogGuiMainWindow_Header
    GUI.Header.SearchBox = AriesFurnitureCatalogGuiMainWindow_Header_Bar2_SearchBox
    GUI.Footer = AriesFurnitureCatalogGuiMainWindow_Footer
    GUI.Footer.FooterLabel = AriesFurnitureCatalogGuiMainWindow_FooterLabel

    SCENE_MANAGER:RegisterTopLevel(AriesFurnitureCatalogGuiMainWindow, false)
	AriesFurnitureCatalogGuiMainWindow:SetHandler("OnHide", GUI.OnMainWindowHidden)
	AriesFurnitureCatalogGuiMainWindow:ClearAnchors()
    if (AriesFurnitureCatalog.savedVariables.MainWindowLeft == -666) and (AriesFurnitureCatalog.savedVariables.MainWindowTop == -666) then
        AriesFurnitureCatalogGuiMainWindow:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    else
        AriesFurnitureCatalogGuiMainWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, AriesFurnitureCatalog.savedVariables.MainWindowLeft, AriesFurnitureCatalog.savedVariables.MainWindowTop)
    end
    if AriesFurnitureCatalog.savedVariables.MainWindowWidth then
        AriesFurnitureCatalogGuiMainWindow:SetWidth(AriesFurnitureCatalog.savedVariables.MainWindowWidth)
        AriesFurnitureCatalogGuiMainWindow:SetHeight(AriesFurnitureCatalog.savedVariables.MainWindowHeight)
    end
    GUI.BasicFilters.Initialize()
    GUI.AdvancedFilters.Initialize()
    GUI.SourceFilters.Initialize()
    GUI.CatalogAppearance.Initialize()

    GUI.List.Init()
    GUI.Tooltip.Init()
    GUI.ContextMenu.Init()

    GUI.SetSelected(0)
    GUI.AdvancedFilters.UpdateVisibility()
end

local function GetOwnedText(selected, link)
    local inventory = AriesFurnitureCatalog.Inventory
    if not inventory.IsEnabled() then return end

    local count, locations = inventory.GetItemInfo(selected, link)
    if count == nil or not locations or #locations == 0 then
        return zo_strformat(GetString(SI_NAME__AFC__OWNED_DETAIL_COUNT), count or "-")
    end

    local lines = {}
    for _, location in ipairs(locations) do
        table.insert(lines, string.format("%s: %d", location.name, location.count))
    end
    return table.concat(lines, "\n")
end

-- Reuse controls when switching items. Only visible rows contribute to scroll height.
local labels, dividers = {}, {}

local function UpdateCardDetails(selected, item)
    local scroll = AriesFurnitureCatalogGuiSecondWindow_Details
    local child = AriesFurnitureCatalogGuiSecondWindow_DetailsScrollChild
    local width = math.max(1, scroll:GetWidth() - 24)
    child:SetWidth(width)
    local y, labelCount, dividerCount = 0, 0, 0

    local function AddDivider()
        dividerCount = dividerCount + 1
        local divider = dividers[dividerCount]
        if not divider then
            divider = WINDOW_MANAGER:CreateControlFromVirtual(child:GetName() .. "Divider" .. dividerCount, child, "ZO_HorizontalDivider")
            divider:SetMouseEnabled(false)
            dividers[dividerCount] = divider
        end
        divider:ClearAnchors()
        divider:SetAnchor(TOPLEFT, child, TOPLEFT, 0, y)
        divider:SetWidth(width)
        divider:SetHidden(false)
        y = y + divider:GetHeight() + 12
    end

    local function AddLabel(text, font, inset)
        labelCount = labelCount + 1
        local label = labels[labelCount]
        if not label then
            label = WINDOW_MANAGER:CreateControl(nil, child, CT_LABEL)
            label:SetMouseEnabled(false)
            label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            labels[labelCount] = label
        end
        label:ClearAnchors()
        label:SetAnchor(TOPLEFT, child, TOPLEFT, inset, y)
        label:SetFont(font)
        label:SetWidth(math.max(1, width - 2 * inset))
        label:SetText(text)
        label:SetHidden(false)
        y = y + label:GetTextHeight() + 12
    end

    local function AddSection(text, font, inset)
        if not text or text == "" then return end
        AddDivider()
        AddLabel(text, font or "ZoFontGame", inset or 0)
    end

    local data = AriesFurnitureCatalog.Data
    AddSection(item.tagText, "ZoFontWinH5", 20)
    AddSection(item.styleText, "ZoFontWinH5", 20)
    AddSection(data.GenTTCTooltipText(item.link))
    AddSection(GetOwnedText(selected, item.link))

    local sources = data.GenItemSrcInfo(selected, 999, false, "card")
    if #sources > 0 then
        AddDivider()
        for _, source in ipairs(sources) do
            AddLabel(source, "ZoFontGame", 0)
        end
    end

    for i = labelCount + 1, #labels do labels[i]:SetHidden(true) end
    for i = dividerCount + 1, #dividers do dividers[i]:SetHidden(true) end
    child:SetHeight(math.max(1, y))
    if scroll._afcItemId ~= selected then
        ZO_Scroll_ResetToTop(scroll)
        scroll._afcItemId = selected
    end
end

function GUI.UpdateRightPanelVisibility()
    if AriesFurnitureCatalogGuiMainWindow:IsHidden() then return end
    local selected = GUI.GetSelectedId()
    AriesFurnitureCatalogGuiSecondWindow:SetHidden(selected == nil)
    if not selected then return end

    local item = AriesFurnitureCatalog.Data.GenIngameFurnitureInfo(selected)
    local icon = AriesFurnitureCatalogGuiSecondWindow_Ico:GetNamedChild("Icon")
    icon:SetTexture(GetItemLinkIcon(item.link))
    icon:SetAlpha(1)
    AriesFurnitureCatalogGuiSecondWindow_Category:SetText(item.category)
    AriesFurnitureCatalogGuiSecondWindow_SubCategory:SetText(item.subcategory or "")
    AriesFurnitureCatalogGuiSecondWindow_LimitType:SetText(item.limitTypeName)
    AriesFurnitureCatalogGuiSecondWindow_Name:SetText((string.gsub(item.link, "H1", "H0")))
    UpdateCardDetails(selected, item)
end

function GUI.GetSelectedId()
    return AriesFurnitureCatalog.savedVariables.selectedItemId
end

function GUI.IsSelected(itemId)
    if itemId == nil or itemId == 0 then
        return false
    end
    return GUI.GetSelectedId() == itemId
end

function GUI.SetSelected(itemId)
    if itemId == nil or itemId == 0 or GUI.GetSelectedId() == itemId then
        AriesFurnitureCatalog.savedVariables.selectedItemId = nil
        GUI.UpdateRightPanelVisibility()
        GUI.List.updateLineVisibility()
        return false
    end
    AriesFurnitureCatalog.savedVariables.selectedItemId = itemId
    GUI.UpdateRightPanelVisibility()
    GUI.List.updateLineVisibility()
    return true
end

function GUI.RefreshMainWindowFooter()
    local text = zo_strformat(GetString(SI_NAME__AFC__GUI__FURNISHINGS_FOUND), #GUI.CurrentData)
    GUI.Footer.FooterLabel:SetText("|c999999" .. text .. "|r")
end

function GUI.RefreshMainWindow()
    -- get all data
    GUI.CurrentFilters.advancedFilters = GUI.AdvancedFilters.GetActiveState()
    GUI.CurrentFilters.sourceMatch = nil
    GUI.CurrentFilters.craftOnly = nil
    GUI.CurrentFilters.basicMatch = nil
    if not GUI.CurrentFilters.advancedFilters then
        GUI.CurrentFilters.sourceMatch = GUI.SourceFilters.match
        GUI.CurrentFilters.craftOnly = GUI.SourceFilters.craftOnly
        GUI.CurrentFilters.basicMatch = GUI.BasicFilters.BuildMatcher()
    end
    if GUI.CurrentFilters.Search or GUI.CurrentFilters.sourceMatch or GUI.CurrentFilters.advancedFilters or GUI.CurrentFilters.basicMatch then
        GUI.CurrentData = AriesFurnitureCatalog.Data.GetFilteredItems(GUI.CurrentFilters)
    else
        GUI.CurrentData = AriesFurnitureCatalog.Data.GetAllItems()
    end
    -- draw data (sorting is handled by List.UpdateData)
    GUI.List.UpdateData(GUI.CurrentData)
    GUI.RefreshMainWindowFooter()
end

function GUI.UpdateSearch()
    local text = GUI.Header.SearchBox:GetText()
    if string.len(text) > 2 then
        GUI.CurrentFilters.Search = text
        GUI.RefreshMainWindow()
    else
        if ((text ~= GUI.CurrentFilters.Search) and GUI.CurrentFilters.Search) then
            GUI.CurrentFilters.Search = nil
            GUI.RefreshMainWindow()
        end
    end
end

function GUI.ToggleMainWindow()
    SCENE_MANAGER:ToggleTopLevel(AriesFurnitureCatalogGuiMainWindow)
    AriesFurnitureCatalogGuiSecondWindow:SetHeight(AriesFurnitureCatalogGuiMainWindow:GetHeight())
    if AriesFurnitureCatalogGuiMainWindow:IsHidden() then
        AriesFurnitureCatalogGuiSecondWindow:SetHidden(true)
    else
        AriesFurnitureCatalogGuiSecondWindow:SetHidden(AriesFurnitureCatalog.GUI.GetSelectedId() == nil)
        GUI.AdvancedFilters.UpdateVisibility()
        GUI.RefreshMainWindow()
    end
end

function GUI.OnMainWindowHidden()
    GUI.BasicFilters.CloseRange()
    if AriesFurnitureCatalogSavedFilterTemplates then
        AriesFurnitureCatalogSavedFilterTemplates:SetHidden(true)
    end
    if AriesFurnitureCatalogTemplateRenameDialog then
        if not AriesFurnitureCatalogTemplateRenameDialog:IsHidden() then
            AriesFurnitureCatalogTemplateRenameDialog:SetHidden(true)
            AriesFurnitureCatalogTemplateRenameDialogEditBox:LoseFocus()
        end
        GUI.AdvancedFilters.renameTemplateId = nil
    end
    if AriesFurnitureCatalogGuiSecondWindow then
        AriesFurnitureCatalogGuiSecondWindow:SetHidden(true)
    end
end

function GUI.ToggleSettings()
    local LAM = LibAddonMenu2
    if LAM then
        LAM:OpenToPanel(AriesFurnitureCatalog.Menu.panel)
    end
end
