local AFC = AriesFurnitureCatalog
local GUI, Data = AFC.GUI, AFC.Data
local ItemCard = {}
GUI.ItemCard = ItemCard

local window, scroll, child, icon
local lastItemId

local function GetOwnedText(selected, link)
    local inventory = AFC.Inventory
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

local function UpdateDetails(selected, item)
    local width = math.max(1, scroll:GetWidth() - 24)
    child:SetWidth(width)
    local y, labelCount, dividerCount = 0, 0, 0

    local function AddDivider()
        dividerCount = dividerCount + 1
        local divider = dividers[dividerCount]
        if not divider then
            divider = WINDOW_MANAGER:CreateControlFromVirtual(
                child:GetName() .. "Divider" .. dividerCount,
                child,
                "ZO_HorizontalDivider"
            )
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

    AddSection(item.tagText, "ZoFontWinH5", 20)
    AddSection(item.styleText, "ZoFontWinH5", 20)
    AddSection(Data.GenTTCTooltipText(item.link))
    AddSection(GetOwnedText(selected, item.link))

    local sources = Data.GenItemSrcInfo(selected, 999, false, "card")
    if #sources > 0 then
        AddDivider()
        for _, source in ipairs(sources) do
            AddLabel(source, "ZoFontGame", 0)
        end
    end

    for i = labelCount + 1, #labels do
        labels[i]:SetHidden(true)
    end
    for i = dividerCount + 1, #dividers do
        dividers[i]:SetHidden(true)
    end
    child:SetHeight(math.max(1, y))
    if lastItemId ~= selected then
        ZO_Scroll_ResetToTop(scroll)
        lastItemId = selected
    end
end

function ItemCard.Init()
    window = AriesFurnitureCatalogGuiSecondWindow
    scroll = AriesFurnitureCatalogGuiSecondWindow_Details
    child = AriesFurnitureCatalogGuiSecondWindow_DetailsScrollChild
    icon = AriesFurnitureCatalogGuiSecondWindow_Ico:GetNamedChild("Icon")
end

function ItemCard.SetHeight(height)
    window:SetHeight(height)
end

function ItemCard.Hide()
    window:SetHidden(true)
end

function ItemCard.Refresh()
    if not window then return end
    local selected = GUI.GetSelectedId()
    if not selected or AriesFurnitureCatalogGuiMainWindow:IsHidden() then
        ItemCard.Hide()
        return
    end

    window:SetHidden(false)
    local item = Data.GenIngameFurnitureInfo(selected)
    icon:SetTexture(GetItemLinkIcon(item.link))
    icon:SetAlpha(1)
    AriesFurnitureCatalogGuiSecondWindow_Category:SetText(item.category)
    AriesFurnitureCatalogGuiSecondWindow_SubCategory:SetText(item.subcategory or "")
    AriesFurnitureCatalogGuiSecondWindow_LimitType:SetText(item.limitTypeName)
    AriesFurnitureCatalogGuiSecondWindow_Name:SetText((string.gsub(item.link, "H1", "H0")))
    UpdateDetails(selected, item)
end
