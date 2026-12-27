AriesFurnitureCatalog = AriesFurnitureCatalog or {}
AriesFurnitureCatalog.GUI = AriesFurnitureCatalog.GUI or {}
AriesFurnitureCatalog.GUI.Callbacks = AriesFurnitureCatalog.GUI.Callbacks or {}
local Callbacks = AriesFurnitureCatalog.GUI.Callbacks

Callbacks.MainWindow = {
	OnMoveStop = function()
		AriesFurnitureCatalog.savedVariables.MainWindowLeft = AriesFurnitureCatalogGuiMainWindow:GetLeft()
		AriesFurnitureCatalog.savedVariables.MainWindowTop = AriesFurnitureCatalogGuiMainWindow:GetTop()
	end,
	OnResizeStop = function()
        -- The window's XML constraints already include both filter rows.
        AriesFurnitureCatalog.savedVariables.MainWindowWidth = AriesFurnitureCatalogGuiMainWindow:GetWidth()
        AriesFurnitureCatalog.savedVariables.MainWindowHeight = AriesFurnitureCatalogGuiMainWindow:GetHeight()
        if AriesFurnitureCatalogGuiSecondWindow then
            AriesFurnitureCatalogGuiSecondWindow:SetHeight(AriesFurnitureCatalog.savedVariables.MainWindowHeight)
        end
		AriesFurnitureCatalog.GUI.List.UpdateInventoryScroll()
	end,
	OnScroll = function(control, delta)
        local List = AriesFurnitureCatalog.GUI.List
        if not delta or delta == 0 then return end
        local holder = List.Holder
        local offset = math.max(0, math.min(math.floor(holder.dataOffset - delta + 0.5), #holder.dataLines - holder.maxLines))
        if offset ~= holder.dataOffset then
            holder.dataOffset = offset
            List.UpdateInventoryScroll()
        end
    end,
    OnSliderUpdate = function(slider, value)
        local List = AriesFurnitureCatalog.GUI.List
        if not value or List.syncingSlider then return end
        local offset = math.floor(value + 0.5)
        if offset ~= List.Holder.dataOffset then
            List.Holder.dataOffset = offset
            List.UpdateInventoryScroll()
        end
    end,
    OnItemNameMouseEnter = function(element)
        if AriesFurnitureCatalog.savedVariables.ShowListItemTooltip ~= false and element.link and element.link ~= "" then
            local offset = ((AriesFurnitureCatalog.savedVariables.advancedFilter == nil) and 125) or 425
            InitializeTooltip(ItemTooltip, element, RIGHT, -offset, 0, 0)
            ItemTooltip:SetLink(element.link)
        end
        Callbacks.MainWindow.OnItemMouseEnter(element:GetParent())
    end,
    OnItemNameMouseExit = function(element)
        Callbacks.MainWindow.OnItemMouseExit(element:GetParent())
    end,
    OnItemMouseEnter = function(element)
        AriesFurnitureCatalog.GUI.CatalogAppearance.UpdateRowFill(element, true)
    end,
    OnItemMouseExit = function(element)
        ItemTooltip:SetHidden(true)
        AriesFurnitureCatalog.GUI.CatalogAppearance.UpdateRowFill(element, false)
    end,
    OnItemMouseUp = function(element, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            if element == nil or element.itemId == nil or element.itemId == 0 then
                return
            end
            AriesFurnitureCatalog.GUI.SetSelected(element.itemId)
            return
        end
        if button ~= MOUSE_BUTTON_INDEX_RIGHT then
            return
        end
        if element == nil or element.link == nil or element.link == "" then
            return
        end

        ItemTooltip:SetHidden(true)
        ClearMenu()
        AriesFurnitureCatalog.GUI.ContextMenu.ShowMenuForLink(element.link)
    end,
    OnSearch = function(search)
        AriesFurnitureCatalog.GUI.UpdateSearch()
    end
}
