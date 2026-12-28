local AFC = AriesFurnitureCatalog
local GUI, Data = AFC.GUI, AFC.Data
local Inventory = AFC.Inventory
local List = {}
GUI.List = List

List.SortColumn = "name"
List.SortAscending = true

-- XML anchors already reserve the filter bars, column headers and footer.
local function VisibleRowCount()
    local holder = List.Holder
    return math.max(0, math.min(#holder.lines, math.floor(holder:GetHeight() / holder.lines[1]:GetHeight())))
end

function List.UpdateInventoryScroll()
    List.UpdateLineVisibility()
end

local function FillLine(curLine, curData, lineIndex, hasInventory, hovered, hoveredParent)
    local hidden = not curData or lineIndex > List.Holder.maxLines
    curLine:SetHidden(hidden)
    if hidden then
        curLine.link = ""
        curLine.itemId = 0
        curLine.icon:SetTexture(nil)
        curLine.icon:SetAlpha(0)
        curLine.text:SetText("")
        curLine.text.link = ""
        curLine.favorite:SetText("")
        curLine.price:SetText("-")
        curLine.info:SetText("")
        curLine.owned:SetText("-")
    else
        curLine.link = curData.link
        curLine.itemId = curData.id
        curLine.icon:SetTexture(GetItemLinkIcon(curData.link))
        curLine.icon:SetAlpha(1)
        local text = string.gsub(curData.link, "H1", "H0")
        curLine.text:SetText(text)
        curLine.text.link = curData.link
        curLine.favorite:SetText(Data.IsFavorite(curData.id) and "*" or "")
        if hasInventory then
            local ownedCount = Inventory.GetItemInfo(curData.id, curData.link)
            curLine.owned:SetText(ownedCount ~= nil and tostring(ownedCount) or "-")
        end
        if curData.ttcPrice == nil or curData.ttcPrice < 0 then
            curLine.price:SetText("-")
        else
            curLine.price:SetText(Data.GenPrice(CURT_MONEY, curData.ttcPrice))
        end
        local info = ""
        if AFC.settings.sources.DisplayShortSrcInfo then
            info = Data.GenItemLabelsInfo(curData.id)
        else
            info = Data.GenStringifiedItemSrcInfo(curData.id, 999)
        end
        curLine.info:SetText(info)
        GUI.CatalogAppearance.UpdateRowFill(curLine, hovered == curLine or hoveredParent == curLine)
    end
end

function List.UpdateLineVisibility()
    local hasInventory = Inventory.IsEnabled()
    local hovered = moc()
    local hoveredParent = hovered and hovered:GetParent()
    local holder = List.Holder
    local data = holder.dataLines
    holder.maxLines = VisibleRowCount()
    local total = math.max(0, #data - holder.maxLines)
    holder.dataOffset = math.max(0, math.min(holder.dataOffset, total))

    -- SetMinMax can fire OnValueChanged when the last page becomes shorter.
    List.syncingSlider = true
    List.Slider:SetMinMax(0, total)
    List.Slider:SetValue(holder.dataOffset)
    List.syncingSlider = false
    List.Slider:SetHidden(total == 0)
    holder:SetHidden(#data == 0)
    if #data == 0 then return end

    for i, line in ipairs(holder.lines) do
        FillLine(line, data[holder.dataOffset + i], i, hasInventory, hovered, hoveredParent)
    end
    ItemTooltip:SetHidden(true)
end

function List.SortData(data)
    table.sort(data, function(a, b)
        local valA, valB
        if List.SortColumn == "name" then
            valA = Data.vars.ItemsNameSort[a.id] or 0
            valB = Data.vars.ItemsNameSort[b.id] or 0
        elseif List.SortColumn == "price" then
            valA = a.ttcPrice or 0
            valB = b.ttcPrice or 0
        else
            valA = a.id or 0
            valB = b.id or 0
        end
        if List.SortAscending then
            return valA < valB
        else
            return valA > valB
        end
    end)
end

function List.UpdateHeaderSortState()
    local nameIcon = AriesFurnitureCatalogGuiMainWindow_ListContainer_Headers_NameHeader_SortIcon
    local priceIcon = AriesFurnitureCatalogGuiMainWindow_ListContainer_Headers_PriceHeader_SortIcon

    if nameIcon then
        if List.SortColumn == "name" then
            nameIcon:SetHidden(false)
            nameIcon:SetText(List.SortAscending and " ↓" or " ↑")
        else
            nameIcon:SetHidden(true)
        end
    end
    if priceIcon then
        if List.SortColumn == "price" then
            priceIcon:SetHidden(false)
            priceIcon:SetText(List.SortAscending and " ↓" or " ↑")
        else
            priceIcon:SetHidden(true)
        end
    end
end

function List.UpdateData(newData)
    List.Holder.dataLines = newData
    List.SortData(List.Holder.dataLines)
    List.UpdateHeaderSortState()
    List.UpdateLineVisibility()
end

function List.SetSort(column)
    if List.SortColumn == column then
        List.SortAscending = not List.SortAscending
    else
        List.SortColumn = column
        List.SortAscending = true
    end
    if List.Holder and List.Holder.dataLines then
        List.SortData(List.Holder.dataLines)
        List.UpdateHeaderSortState()
        List.UpdateLineVisibility()
    end
end

function List.Init()
    List.Holder = AriesFurnitureCatalogGuiMainWindow_ListContainer_ListHolder
    List.Slider = AriesFurnitureCatalogGuiMainWindow_ListContainer_ListHolder_Slider

    local function CreateLine(i, predecessor)
        local line = WINDOW_MANAGER:CreateControlFromVirtual(
            "AriesFurnitureCatalogGuiMainWindow_ListItem_" .. i,
            List.Holder,
            "AriesFurnitureCatalogGui_SlotTemplate"
        )

        line.icon = line:GetNamedChild("Button"):GetNamedChild("Icon")
        line.text = line:GetNamedChild("Name")
        line.favorite = line:GetNamedChild("Favorite")
        line.price = line:GetNamedChild("Price")
        line.owned = line:GetNamedChild("Owned")
        line.info = line:GetNamedChild("Info")
        GUI.CatalogAppearance.StyleRow(line, i)

        if not line.owned then
            line.owned = WINDOW_MANAGER:CreateControl(line:GetName() .. "Owned", line, CT_LABEL)
            line.owned:SetDimensions(70, 50)
            line.owned:SetFont("ZoFontGameBold")
            line.owned:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            line.owned:SetVerticalAlignment(TEXT_ALIGN_CENTER)
            line.owned:SetAnchor(LEFT, line.price, RIGHT, 10, 0)
        end
        line:SetHidden(false)
        line:SetMouseEnabled(true)

        if i == 1 then
            line:SetAnchor(TOPLEFT, List.Holder, TOPLEFT, 0, 0)
            line:SetAnchor(TOPRIGHT, List.Holder, TOPRIGHT, 0, 0)
        else
            line:SetAnchor(TOPLEFT, predecessor, BOTTOMLEFT, 0, 0)
            line:SetAnchor(TOPRIGHT, predecessor, BOTTOMRIGHT, 0, 0)
        end
        return line
    end

    List.Holder.dataOffset = 0
    List.Holder.maxLines = 60
    List.Holder.dataLines = {}
    List.Holder.lines = {}

    local predecessor
    for i = 1, List.Holder.maxLines do
        List.Holder.lines[i] = CreateLine(i, predecessor)
        predecessor = List.Holder.lines[i]
    end

    -- setup slider
    List.Slider:SetValueStep(1)
    List.UpdateInventoryScroll()

    -- Initialize header labels and click handlers
    local nameHeader = AriesFurnitureCatalogGuiMainWindow_ListContainer_Headers_NameHeader
    local priceHeader = AriesFurnitureCatalogGuiMainWindow_ListContainer_Headers_PriceHeader
    local infoHeader = AriesFurnitureCatalogGuiMainWindow_ListContainer_Headers_InfoHeader
    local ownedHeader = AriesFurnitureCatalogGuiMainWindow_ListContainer_Headers_OwnedHeader
    local headers = AriesFurnitureCatalogGuiMainWindow_ListContainer_Headers
    local nameLabel = AriesFurnitureCatalogGuiMainWindow_ListContainer_Headers_NameHeader_Label
    local priceLabel = AriesFurnitureCatalogGuiMainWindow_ListContainer_Headers_PriceHeader_Label
    local favoriteLabel = AriesFurnitureCatalogGuiMainWindow_ListContainer_Headers_FavoriteHeader_Label
    local infoLabel = AriesFurnitureCatalogGuiMainWindow_ListContainer_Headers_InfoHeader_Label
    local ownedHeaderLabel = AriesFurnitureCatalogGuiMainWindow_ListContainer_Headers_OwnedHeader_Label

    nameLabel:SetText(GetString(SI_NAME__AFC__COLUMN_NAME))
    priceLabel:SetText("TTC")
    favoriteLabel:SetText(GetString(SI_NAME__AFC__COLUMN_FAVORITE))
    infoLabel:SetText(GetString(SI_NAME__AFC__COLUMN_SOURCE))
    if not ownedHeader then
        ownedHeader = WINDOW_MANAGER:CreateControl(
            "AriesFurnitureCatalogGuiMainWindow_ListContainer_Headers_OwnedHeader",
            headers,
            CT_CONTROL
        )
        ownedHeader:SetDimensions(70, 24)
    end
    if not ownedHeaderLabel then
        ownedHeaderLabel = ownedHeader:GetNamedChild("Label")
            or WINDOW_MANAGER:CreateControl(ownedHeader:GetName() .. "_OwnedText", ownedHeader, CT_LABEL)
        if ownedHeaderLabel then
            ownedHeaderLabel:SetAnchorFill()
            ownedHeaderLabel:SetFont("ZoFontGame")
            ownedHeaderLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            ownedHeaderLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        end
    end
    ownedHeader:ClearAnchors()
    ownedHeader:SetAnchor(TOPLEFT, priceHeader, TOPRIGHT, 10, 0)
    if ownedHeaderLabel then
        ownedHeaderLabel:SetText(GetString(SI_NAME__AFC__COLUMN_OWNED))
    end

    for _, label in ipairs({ favoriteLabel, nameLabel, priceLabel, ownedHeaderLabel, infoLabel }) do
        label:SetFont("ZoFontGameBold")
        label:SetColor(0.84, 0.8, 0.67, 1)
    end

    -- Reserve 100 px for sources when the advanced panel narrows the list.
    local textWidth
    local function FitNameColumn()
        local beforeName = 40 + 10 + 40 + 16
        local afterName = 10 + 110 + 18
        if not ownedHeader:IsControlHidden() then afterName = afterName + 10 + 90 end
        local available = List.Holder:GetWidth() - beforeName - afterName - 100
        local width = math.max(100, math.min(294, available))
        if textWidth == width then return end
        textWidth = width
        nameHeader:SetWidth(width + 66)
        for _, line in ipairs(List.Holder.lines) do
            line.text:SetWidth(width)
        end
    end

    function List.UpdateInventoryLayout()
        local enabled = Inventory.IsEnabled()
        ownedHeader:SetHidden(not enabled)
        FitNameColumn()
        infoHeader:ClearAnchors()
        infoHeader:SetAnchor(TOPLEFT, enabled and ownedHeader or priceHeader, TOPRIGHT, 10, 0)
        infoHeader:SetAnchor(TOPRIGHT, headers, TOPRIGHT, 0, 0)
        for _, line in ipairs(List.Holder.lines) do
            line.owned:SetHidden(not enabled)
            line.info:ClearAnchors()
            line.info:SetAnchor(LEFT, enabled and line.owned or line.price, RIGHT, 18, 0)
            line.info:SetAnchor(RIGHT, line, RIGHT, 0, 0)
        end
    end
    List.UpdateInventoryLayout()

    -- The auto-sized header may settle after the data refresh on a filter toggle.
    List.Holder:SetHandler("OnRectChanged", function()
        FitNameColumn()
        if VisibleRowCount() ~= List.Holder.maxLines then
            List.UpdateLineVisibility()
        end
    end)

    nameHeader.key = "name"
    priceHeader.key = "price"
    infoHeader.key = "info"

    nameHeader:SetHandler("OnMouseUp", function(self, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            List.SetSort(self.key)
        end
    end)
    priceHeader:SetHandler("OnMouseUp", function(self, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            List.SetSort(self.key)
        end
    end)

    -- Set initial sort state
    List.UpdateHeaderSortState()
end

-- Event handlers

function List.OnScroll(control, delta)
    if not delta or delta == 0 then return end
    local holder = List.Holder
    local offset =
        math.max(0, math.min(math.floor(holder.dataOffset - delta + 0.5), #holder.dataLines - holder.maxLines))
    if offset ~= holder.dataOffset then
        holder.dataOffset = offset
        List.UpdateInventoryScroll()
    end
end

function List.OnSliderUpdate(slider, value)
    if not value or List.syncingSlider then return end
    local offset = math.floor(value + 0.5)
    if offset ~= List.Holder.dataOffset then
        List.Holder.dataOffset = offset
        List.UpdateInventoryScroll()
    end
end

function List.OnItemNameMouseEnter(element)
    if AFC.settings.appearance.ShowListItemTooltip ~= false and element.link and element.link ~= "" then
        local offset = GUI.AdvancedFilters.GetActiveState() and 425 or 125
        InitializeTooltip(ItemTooltip, element, RIGHT, -offset, 0, 0)
        ItemTooltip:SetLink(element.link)
    end
    List.OnItemMouseEnter(element:GetParent())
end

function List.OnItemNameMouseExit(element)
    List.OnItemMouseExit(element:GetParent())
end

function List.OnItemMouseEnter(element)
    GUI.CatalogAppearance.UpdateRowFill(element, true)
end

function List.OnItemMouseExit(element)
    ItemTooltip:SetHidden(true)
    GUI.CatalogAppearance.UpdateRowFill(element, false)
end

function List.OnItemMouseUp(element, button)
    if button == MOUSE_BUTTON_INDEX_LEFT then
        if element == nil or element.itemId == nil or element.itemId == 0 then
            return
        end
        GUI.SetSelected(element.itemId)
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
    GUI.ContextMenu.ShowMenuForLink(element.link)
end
