local AHA = AriesHousingAssistant
local GUI, Data = AHA.GUI, AHA.Data
local selectedItemId

GUI.Header = nil
GUI.Footer = nil
GUI.CurrentFilters = {}
GUI.CurrentData = {}

function GUI.Init()
    GUI.Header = AriesHousingAssistantGuiMainWindow_Header
    GUI.Header.SearchBox = AriesHousingAssistantGuiMainWindow_Header_Bar2_SearchBoxInput
    GUI.Header.ClearSearchButton = AriesHousingAssistantGuiMainWindow_Header_Bar2_ClearSearch
    GUI.Footer = AriesHousingAssistantGuiMainWindow_Footer
    GUI.Footer.FooterLabel = AriesHousingAssistantGuiMainWindow_FooterLabel

    GUI.ItemCard.Init()
    SCENE_MANAGER:RegisterTopLevel(AriesHousingAssistantGuiMainWindow, false)
    AriesHousingAssistantGuiMainWindow:SetHandler("OnHide", GUI.OnMainWindowHidden)
    AriesHousingAssistantGuiMainWindow:ClearAnchors()
    if (AHA.settings.appearance.MainWindowLeft == -666) and (AHA.settings.appearance.MainWindowTop == -666) then
        AriesHousingAssistantGuiMainWindow:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    else
        AriesHousingAssistantGuiMainWindow:SetAnchor(
            TOPLEFT,
            GuiRoot,
            TOPLEFT,
            AHA.settings.appearance.MainWindowLeft,
            AHA.settings.appearance.MainWindowTop
        )
    end
    if AHA.settings.appearance.MainWindowWidth then
        AriesHousingAssistantGuiMainWindow:SetWidth(AHA.settings.appearance.MainWindowWidth)
        AriesHousingAssistantGuiMainWindow:SetHeight(AHA.settings.appearance.MainWindowHeight)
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

function GUI.GetSelectedId()
    return selectedItemId
end

function GUI.IsSelected(itemId)
    return itemId ~= nil and selectedItemId == itemId
end

function GUI.SetSelected(itemId)
    if itemId == 0 or GUI.IsSelected(itemId) then itemId = nil end
    selectedItemId = itemId
    GUI.ItemCard.Refresh()
    GUI.List.UpdateLineVisibility()
    return selectedItemId ~= nil
end

function GUI.RefreshMainWindowFooter()
    local text = zo_strformat(GetString(SI_NAME__AHA__GUI__FURNISHINGS_FOUND), #GUI.CurrentData)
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
    if
        GUI.CurrentFilters.Search
        or GUI.CurrentFilters.sourceMatch
        or GUI.CurrentFilters.advancedFilters
        or GUI.CurrentFilters.basicMatch
    then
        GUI.CurrentData = Data.GetFilteredItems(GUI.CurrentFilters)
    else
        GUI.CurrentData = Data.GetAllItems()
    end
    -- draw data (sorting is handled by List.UpdateData)
    GUI.List.UpdateData(GUI.CurrentData)
    GUI.RefreshMainWindowFooter()
end

function GUI.ClearSearch()
    GUI.Header.SearchBox:SetText("")
end

function GUI.UpdateSearch()
    local text = GUI.Header.SearchBox:GetText()
    GUI.Header.ClearSearchButton:SetHidden(text == "")
    if text == "" then GUI.Header.ClearSearchButton:SetAlpha(0.55) end
    if string.len(text) > 2 then
        GUI.CurrentFilters.Search = text
        GUI.RefreshMainWindow()
    else
        if (text ~= GUI.CurrentFilters.Search) and GUI.CurrentFilters.Search then
            GUI.CurrentFilters.Search = nil
            GUI.RefreshMainWindow()
        end
    end
end

function GUI.ToggleMainWindow()
    SCENE_MANAGER:ToggleTopLevel(AriesHousingAssistantGuiMainWindow)
    if not AriesHousingAssistantGuiMainWindow:IsHidden() then
        GUI.ItemCard.SetHeight(AriesHousingAssistantGuiMainWindow:GetHeight())
        GUI.ItemCard.Refresh()
        GUI.AdvancedFilters.UpdateVisibility()
        GUI.RefreshMainWindow()
    end
end

-- Event handlers

function GUI.OnMoveStop()
    AHA.settings.appearance.MainWindowLeft = AriesHousingAssistantGuiMainWindow:GetLeft()
    AHA.settings.appearance.MainWindowTop = AriesHousingAssistantGuiMainWindow:GetTop()
end

function GUI.OnResizeStop()
    -- The window's XML constraints already include both filter rows.
    AHA.settings.appearance.MainWindowWidth = AriesHousingAssistantGuiMainWindow:GetWidth()
    AHA.settings.appearance.MainWindowHeight = AriesHousingAssistantGuiMainWindow:GetHeight()
    GUI.ItemCard.SetHeight(AHA.settings.appearance.MainWindowHeight)
    GUI.List.UpdateInventoryScroll()
end

function GUI.OnMainWindowHidden()
    GUI.BasicFilters.CloseRange()
    if AriesHousingAssistantSavedFilterTemplates then
        AriesHousingAssistantSavedFilterTemplates:SetHidden(true)
    end
    if AriesHousingAssistantTemplateRenameDialog then
        if not AriesHousingAssistantTemplateRenameDialog:IsHidden() then
            AriesHousingAssistantTemplateRenameDialog:SetHidden(true)
            AriesHousingAssistantTemplateRenameDialogEditBox:LoseFocus()
        end
        GUI.AdvancedFilters.renameTemplateId = nil
    end
    GUI.ItemCard.Hide()
end

function GUI.ToggleSettings()
    local LAM = LibAddonMenu2
    if LAM then
        LAM:OpenToPanel(AHA.Menu.panel)
    end
end
