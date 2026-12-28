local AFC = AriesFurnitureCatalog
local GUI, Data = AFC.GUI, AFC.Data
local selectedItemId

GUI.Header = nil
GUI.Footer = nil
GUI.CurrentFilters = {}
GUI.CurrentData = {}

function GUI.Init()
    GUI.Header = AriesFurnitureCatalogGuiMainWindow_Header
    GUI.Header.SearchBox = AriesFurnitureCatalogGuiMainWindow_Header_Bar2_SearchBox
    GUI.Footer = AriesFurnitureCatalogGuiMainWindow_Footer
    GUI.Footer.FooterLabel = AriesFurnitureCatalogGuiMainWindow_FooterLabel

    GUI.ItemCard.Init()
    SCENE_MANAGER:RegisterTopLevel(AriesFurnitureCatalogGuiMainWindow, false)
    AriesFurnitureCatalogGuiMainWindow:SetHandler("OnHide", GUI.OnMainWindowHidden)
    AriesFurnitureCatalogGuiMainWindow:ClearAnchors()
    if (AFC.settings.appearance.MainWindowLeft == -666) and (AFC.settings.appearance.MainWindowTop == -666) then
        AriesFurnitureCatalogGuiMainWindow:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    else
        AriesFurnitureCatalogGuiMainWindow:SetAnchor(
            TOPLEFT,
            GuiRoot,
            TOPLEFT,
            AFC.settings.appearance.MainWindowLeft,
            AFC.settings.appearance.MainWindowTop
        )
    end
    if AFC.settings.appearance.MainWindowWidth then
        AriesFurnitureCatalogGuiMainWindow:SetWidth(AFC.settings.appearance.MainWindowWidth)
        AriesFurnitureCatalogGuiMainWindow:SetHeight(AFC.settings.appearance.MainWindowHeight)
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

function GUI.UpdateSearch()
    local text = GUI.Header.SearchBox:GetText()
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
    SCENE_MANAGER:ToggleTopLevel(AriesFurnitureCatalogGuiMainWindow)
    if not AriesFurnitureCatalogGuiMainWindow:IsHidden() then
        GUI.ItemCard.SetHeight(AriesFurnitureCatalogGuiMainWindow:GetHeight())
        GUI.ItemCard.Refresh()
        GUI.AdvancedFilters.UpdateVisibility()
        GUI.RefreshMainWindow()
    end
end

-- Event handlers

function GUI.OnMoveStop()
    AFC.settings.appearance.MainWindowLeft = AriesFurnitureCatalogGuiMainWindow:GetLeft()
    AFC.settings.appearance.MainWindowTop = AriesFurnitureCatalogGuiMainWindow:GetTop()
end

function GUI.OnResizeStop()
    -- The window's XML constraints already include both filter rows.
    AFC.settings.appearance.MainWindowWidth = AriesFurnitureCatalogGuiMainWindow:GetWidth()
    AFC.settings.appearance.MainWindowHeight = AriesFurnitureCatalogGuiMainWindow:GetHeight()
    GUI.ItemCard.SetHeight(AFC.settings.appearance.MainWindowHeight)
    GUI.List.UpdateInventoryScroll()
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
    GUI.ItemCard.Hide()
end

function GUI.ToggleSettings()
    local LAM = LibAddonMenu2
    if LAM then
        LAM:OpenToPanel(AFC.Menu.panel)
    end
end
