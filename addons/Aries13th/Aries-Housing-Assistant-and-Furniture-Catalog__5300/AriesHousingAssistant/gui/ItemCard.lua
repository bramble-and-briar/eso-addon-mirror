local AHA = AriesHousingAssistant
local GUI, Data = AHA.GUI, AHA.Data
local ItemCard = {}
GUI.ItemCard = ItemCard

local window, scroll, child, icon
local lastItemId

local BOUND_ICON = "|t18:18:esoui/art/miscellaneous/gamepad/gp_icon_locked32.dds|t"
local UNBOUND_ICON = "|t18:18:esoui/art/notifications/gamepad/gp_notificationicon_trade.dds|t"

local function ShouldShowBinding(binding)
    local mode = AHA.settings.appearance.ItemCardBindingMode
    if mode == "always" then return true end
    if mode == "never" then return false end
    return binding == "bound" or binding == "unbound"
end

local function GetOwnedText(selected, link)
    local inventory = AHA.Inventory
    if not inventory.IsEnabled() then return end

    local binding, includeExcluded = GUI.AdvancedFilters.GetAppliedOwnedOptions()
    local showBinding, hasIcons = ShouldShowBinding(binding), false
    local function FormatCounts(line, count, bound, unbound)
        if not showBinding or not count or count == 0 then return line end
        -- Older inventory records may lack binding data for some copies.
        if not bound or not unbound or bound + unbound ~= count then return line end
        hasIcons = true
        return string.format("%s (%d%s / %d%s)", line, bound, BOUND_ICON, unbound, UNBOUND_ICON)
    end

    local count, locations, bound, unbound = inventory.GetItemInfo(selected, link, includeExcluded)
    local header = zo_strformat(GetString(SI_NAME__AHA__OWNED_TOTAL_COUNT), count or "-")
    header = FormatCounts(header, count, bound, unbound)
    if not count or count == 0 or not locations or #locations == 0 then return header, hasIcons end

    local lines = { header, "" }
    for _, location in ipairs(locations) do
        local line = string.format("%s: %d", location.name, location.count)
        lines[#lines + 1] = FormatCounts(line, location.count, location.boundCount, location.unboundCount)
    end
    return table.concat(lines, "\n"), hasIcons
end

local tooltipOwner

local function OnOwnedEnter(label)
    local text = GetString(SI_NAME__AHA__CARD_OWNED_TOOLTIP)
    if label.hasBindingIcons then
        local legend = GetString(SI_NAME__AHA__CARD_BINDING_LEGEND)
        text = text .. "\n\n" .. zo_strformat(legend, BOUND_ICON, UNBOUND_ICON)
    end
    tooltipOwner = label
    GUI.Tooltip.ShowUITooltip(label, text)
end

local function OnOwnedExit(label)
    if tooltipOwner ~= label then return end
    tooltipOwner = nil
    GUI.Tooltip.HideUITooltip()
end

-- Reuse controls when switching items. Only visible rows contribute to scroll height.
local labels, dividers = {}, {}
local ownedLabel

local function UpdateDetails(selected, item)
    -- The same label may display tags or sources on the next item.
    if ownedLabel then
        OnOwnedExit(ownedLabel)
        ownedLabel:SetMouseEnabled(false)
        ownedLabel:SetHandler("OnMouseEnter", nil)
        ownedLabel:SetHandler("OnMouseExit", nil)
        ownedLabel:SetHandler("OnEffectivelyHidden", nil)
        ownedLabel = nil
    end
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
        return label
    end

    local function AddSection(text, font, inset)
        if not text or text == "" then return end
        AddDivider()
        return AddLabel(text, font or "ZoFontGame", inset or 0)
    end

    AddSection(item.tagText, "ZoFontWinH5", 20)
    AddSection(item.styleText, "ZoFontWinH5", 20)
    AddSection(Data.GenTTCTooltipText(item.link))
    local ownedText, hasIcons = GetOwnedText(selected, item.link)
    ownedLabel = AddSection(ownedText)
    if ownedLabel then
        ownedLabel.hasBindingIcons = hasIcons
        ownedLabel:SetHandler("OnMouseEnter", OnOwnedEnter)
        ownedLabel:SetHandler("OnMouseExit", OnOwnedExit)
        ownedLabel:SetHandler("OnEffectivelyHidden", OnOwnedExit)
        ownedLabel:SetMouseEnabled(true)
    end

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
    window = AriesHousingAssistantGuiSecondWindow
    scroll = AriesHousingAssistantGuiSecondWindow_Details
    child = AriesHousingAssistantGuiSecondWindow_DetailsScrollChild
    icon = AriesHousingAssistantGuiSecondWindow_Ico:GetNamedChild("Icon")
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
    if not selected or AriesHousingAssistantGuiMainWindow:IsHidden() then
        ItemCard.Hide()
        return
    end

    window:SetHidden(false)
    local item = Data.GenIngameFurnitureInfo(selected)
    icon:SetTexture(GetItemLinkIcon(item.link))
    icon:SetAlpha(1)
    AriesHousingAssistantGuiSecondWindow_Category:SetText(item.category)
    AriesHousingAssistantGuiSecondWindow_SubCategory:SetText(item.subcategory or "")
    AriesHousingAssistantGuiSecondWindow_LimitType:SetText(item.limitTypeName)
    AriesHousingAssistantGuiSecondWindow_Name:SetText((string.gsub(item.link, "H1", "H0")))
    UpdateDetails(selected, item)
end
