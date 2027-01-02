local GUI = AriesHousingAssistant.GUI
local Appearance = {}
GUI.CatalogAppearance = Appearance
local wm = WINDOW_MANAGER
local SHOW_PLANNED_TABS = false

local function Texture(parent, layer)
    local texture = wm:CreateControl(nil, parent, CT_TEXTURE)
    texture:SetMouseEnabled(false)
    texture:SetDrawLayer(layer)
    return texture
end

local function Band(parent, top, height)
    local texture = Texture(parent, DL_BACKGROUND)
    local left, right = top and TOPLEFT or BOTTOMLEFT, top and TOPRIGHT or BOTTOMRIGHT
    texture:SetAnchor(left, parent, left)
    texture:SetAnchor(right, parent, right)
    texture:SetHeight(height)
    return texture
end

function Appearance.StyleRow(line, index)
    line.rowFill = Texture(line, DL_BACKGROUND)
    line.rowFill:SetAnchor(TOPLEFT, line, TOPLEFT)
    line.rowFill:SetAnchor(BOTTOMRIGHT, line, BOTTOMRIGHT, 0, -1)
    line.rowAlpha = index % 2 == 1 and 0.20 or 0
    Appearance.UpdateRowFill(line, false)
    Band(line, false, 1):SetColor(0.92, 0.78, 0.49, 0.36)
end

function Appearance.UpdateRowFill(line, hovered)
    if GUI.IsSelected(line.itemId) then
        line.rowFill:SetColor(0.22, 0.52, 0.58, hovered and 0.67 or 0.55)
    elseif hovered then
        line.rowFill:SetColor(0.19, 0.42, 0.48, 0.45)
    else
        line.rowFill:SetColor(0.10, 0.20, 0.24, line.rowAlpha)
    end
end

local function TitleLine(parent, text, font, y, height, r, g, b)
    local label = wm:CreateControl(nil, parent, CT_LABEL)
    label:SetMouseEnabled(false)
    label:SetMaxLineCount(1)
    label:SetFont(font)
    label:SetText(text)
    label:SetColor(r, g, b, 1)
    local w, h = label:GetTextDimensions()
    local scale = math.min(1, 196 / math.max(w, 1), height / math.max(h, 1))
    label:SetScale(scale)
    label:SetAnchor(CENTER, parent, CENTER, -98 + w * scale / 2, y)
end

local function CreateTab(parent, index, nameId, iconPath)
    local tab = wm:CreateControl(nil, parent, CT_BUTTON)
    tab:SetDimensions(147, 40)
    tab:SetAnchor(TOPLEFT, parent, TOPLEFT, 310 + (index - 1) * 151, 17)
    tab:SetMouseEnabled(true)
    local icon = Texture(tab, DL_OVERLAY)
    icon:SetTexture("/esoui/art/" .. iconPath .. ".dds")
    icon:SetDimensions(32, 32)
    icon:SetAnchor(LEFT, tab, LEFT, 7, 0)
    local label = wm:CreateControl(nil, tab, CT_LABEL)
    label:SetMouseEnabled(false)
    label:SetDrawLayer(DL_OVERLAY)
    label:SetFont("$(BOLD_FONT)|20|soft-shadow-thin")
    label:SetAnchor(LEFT, icon, RIGHT, 3, 0)
    label:SetText(GetString(nameId))

    -- Follow both edges of the localized content, independent of the hit area.
    local line = Texture(tab, DL_OVERLAY)
    line:SetAnchor(LEFT, icon, LEFT, -2, 17)
    line:SetAnchor(RIGHT, label, RIGHT, 2, 17)
    local function Highlight(on)
        icon:SetAlpha(on and 1 or 0.75)
        if on then
            label:SetColor(1, 1, 1, 1)
        else
            label:SetColor(0.79, 0.75, 0.59, 1)
        end
        line:SetHidden(not on)
    end
    if index == 1 then
        local glow = Texture(tab, DL_BACKGROUND)
        glow:SetAnchor(LEFT, icon, LEFT, -6, 0)
        glow:SetAnchor(RIGHT, label, RIGHT, 6, 0)
        glow:SetHeight(36)
        glow:SetTexture("/esoui/art/tabs/tab_top_highlightblob.dds")
        glow:SetDesaturation(1)
        glow:SetColor(0.90, 0.90, 0.90, 0.56)
        line:SetHeight(2)
        line:SetColor(0.92, 0.89, 0.76, 1)
        Highlight(true)
    else
        -- Only the catalog has a view yet.
        line:SetHeight(1)
        line:SetColor(0.88, 0.85, 0.74, 0.48)
        Highlight(false)
        tab:SetHandler("OnMouseEnter", function()
            Highlight(true)
            GUI.Tooltip.ShowUITooltip(tab, GetString(SI_NAME__AHA__TAB_PLANNED))
        end)
        tab:SetHandler("OnMouseExit", function()
            Highlight(false)
            GUI.Tooltip.HideUITooltip()
        end)
    end
end

local groupLine = { r = 0.92, g = 0.84, b = 0.64, a = 0.62 }

local function StyleCombo(control, framed)
    local bg = control:GetNamedChild("BG")
    if bg then bg:SetAlpha(0) end
    local panel = Band(control, true, control:GetHeight())
    panel:SetTexture("/esoui/art/miscellaneous/listitem_backdrop.dds")
    panel:SetTextureCoords(0, 1, 0, 0.8125)
    panel:SetColor(0.63, 0.77, 0.82, 0.68)
    local edges = { Band(control, false, 1) }
    if framed then
        edges[2] = Band(control, true, 1)
        local function Side(top, bottom)
            local edge = Texture(control, DL_BACKGROUND)
            edge:SetAnchor(top, control, top, 0, 1)
            edge:SetAnchor(bottom, control, bottom, 0, -1)
            edge:SetWidth(1)
            return edge
        end
        edges[3] = Side(TOPLEFT, BOTTOMLEFT)
        edges[4] = Side(TOPRIGHT, BOTTOMRIGHT)
    end
    for _, edge in ipairs(edges) do
        edge:SetColor(groupLine.r, groupLine.g, groupLine.b, groupLine.a)
    end
    local function Highlight(on)
        for _, edge in ipairs(edges) do
            edge:SetAlpha(on and 1 or groupLine.a)
        end
        panel:SetAlpha(on and 1 or 0.68)
    end
    ZO_PostHookHandler(control, "OnMouseEnter", function() Highlight(true) end)
    ZO_PostHookHandler(control, "OnMouseExit", function() Highlight(false) end)
end

-- Ordered like the craft, currency and drop entries in AdvancedFilters.CheckLabels.
local craftIcons = {
    "alchemy",
    "enchanting",
    "provisioning",
    "blacksmithing",
    "clothing",
    "woodworking",
    "jewelrycrafting",
}
local currencies = { CURT_MONEY, CURT_WRIT_VOUCHERS, CURT_ALLIANCE_POINTS, CURT_TELVAR_STONES, CURT_ARCHIVAL_FORTUNES }
local dropIcons = {
    "inventory/inventory_stolenitem_icon",
    "tooltips/icon_bag",
    "icons/housing_bre_con_treasurechest001",
    "inventory/gamepad/gp_inventory_icon_craftbag_all",
    "inventory/gamepad/gp_inventory_icon_craftbag_fishing",
    "deathrecap/deathrecap_killingblow_icon",
    "menubar/gamepad/gp_playermenu_icon_quests",
    "compass/repeatablequest_available_icon",
    "lfg/gamepad/gp_lfg_menuicon_dungeon",
    "treeicons/gamepad/lfg_menuicon_promotionalevents_white",
    "inventory/gamepad/gp_inventory_icon_miscellaneous",
    "treeicons/gamepad/gp_store_indexicon_trophy",
}

function Appearance.CraftIcon(i)
    local profession = craftIcons[i]
    local prefix = profession == "jewelrycrafting" and "gp_inventory_tabicon_craftbag_" or "gp_inventory_icon_craftbag_"
    return "/esoui/art/inventory/gamepad/" .. prefix .. profession .. ".dds"
end

function Appearance.CurrencyIcon(i)
    -- Return only the texture path, not the extra values from the currency API.
    local path = GetCurrencyKeyboardIcon(currencies[i])
    return path
end

function Appearance.DropIcon(i)
    return "/esoui/art/" .. dropIcons[i] .. ".dds"
end

local housingIcons = {
    [2] = "suite",
    [3] = "parlor",
    [4] = "library",
    [5] = "dining",
    [6] = "courtyard",
    [7] = "undercroft",
    [8] = "hearth",
    [9] = "gallery",
    [10] = "workshop",
    [11] = "shrine",
    [12] = "conservatory",
    [13] = "structures",
    [14] = "miscellaneous",
}

function Appearance.CategoryIcon(id)
    if id == 25 then return "/esoui/art/treeicons/gamepad/gp_collection_indexicon_assistants.dds" end
    return "/esoui/art/treeicons/gamepad/gp_housing_categoryicon_" .. (housingIcons[id] or "miscellaneous") .. ".dds"
end

local function StyleSourceRow(row, path, tooltip)
    row:GetNamedChild("State"):SetTexture(path)
    local hover = Texture(row, DL_BACKGROUND)
    hover:SetAnchorFill(row)
    hover:SetGradientColors(ORIENTATION_HORIZONTAL, 0.85, 0.81, 0.68, 0.12, 0.85, 0.81, 0.68, 0)
    hover:SetHidden(true)
    row:SetHandler("OnMouseEnter", function()
        hover:SetHidden(false)
        if tooltip then GUI.Tooltip.ShowUITooltip(row, row:GetNamedChild("Label"):GetText() .. "\n\n" .. tooltip) end
    end)
    local function OnMouseExit()
        if tooltip and not hover:IsControlHidden() then GUI.Tooltip.HideUITooltip() end
        hover:SetHidden(true)
    end
    row:SetHandler("OnMouseExit", OnMouseExit)
    if tooltip then row:SetHandler("OnEffectivelyHidden", OnMouseExit) end
end

local function StyleAdvancedFilters()
    local advanced = GUI.AdvancedFilters
    StyleCombo(AHAAdvancedHeaderType)
    StyleCombo(AHAAdvancedHeaderCategories)
    StyleCombo(AHAFilterTagsBasic, true)
    StyleCombo(AHAFilterStylesBasic, true)
    for _, widget in pairs(advanced.combos) do
        -- The combo's container is the visible part of the row.
        StyleCombo(widget.container, true)
    end
    for _, groupId in ipairs(advanced.GroupOrder) do
        local group = advanced.Groups[groupId]
        local header = advanced.GetControl("AHAFilterGroupHeader" .. group.controlName)
        local rule = Band(header, false, 1)
        rule:SetGradientColors(
            ORIENTATION_HORIZONTAL,
            groupLine.r,
            groupLine.g,
            groupLine.b,
            groupLine.a,
            groupLine.r,
            groupLine.g,
            groupLine.b,
            0.12
        )
        header:GetNamedChild("Title"):SetColor(0.95, 0.92, 0.82, 1)
    end
    for i in ipairs(craftIcons) do
        StyleSourceRow(advanced.GetControl("AHAFilterCheckCraft_" .. i), Appearance.CraftIcon(i))
    end
    for i in ipairs(currencies) do
        StyleSourceRow(advanced.GetControl("AHAFilterCheckTraders_" .. i), Appearance.CurrencyIcon(i))
    end
    for i in ipairs(dropIcons) do
        StyleSourceRow(advanced.GetControl("AHAFilterCheckDrops_" .. i), Appearance.DropIcon(i))
    end
    local ownedRow = advanced.GetControl("AHAFilterCheckOwned_1")
    local ownedTooltip = zo_strformat(
        GetString(SI_NAME__AHA__ADVANCED_FILTER__OWNED__INCLUDE_EXCLUDED_TOOLTIP),
        GetString(SI_NAME__AHA__MENU__INVENTORY),
        GetString(SI_NAME__AHA__MENU__EXCLUDED_HOUSES)
    )
    StyleSourceRow(ownedRow, "/esoui/art/treeicons/gamepad/gp_collectionicon_housing.dds", ownedTooltip)
    for _, widget in ipairs(advanced.rangeWidgets) do
        widget.row:GetNamedChild("Label"):SetColor(0.84, 0.8, 0.67, 1)
    end
end

function Appearance.Initialize()
    local title = AriesHousingAssistantGuiMainWindow_Header_Bar1_Title
    TitleLine(title, "Aries Housing Assistant", "$(BOLD_FONT)|22|soft-shadow-thin", -10, 24, 1, 0.99, 0.94)
    TitleLine(title, "& Furniture catalog", "ZoFontGame", 12, 20, 0.81, 0.79, 0.70)

    if SHOW_PLANNED_TABS then
        local window = AriesHousingAssistantGuiMainWindow
        CreateTab(window, 1, SI_NAME__AHA__TAB_CATALOG, "menubar/gamepad/gp_playermenu_icon_lorelibrary")
        CreateTab(window, 2, SI_NAME__AHA__TAB_LISTS, "menubar/gamepad/gp_playermenu_icon_quests")
        CreateTab(window, 3, SI_NAME__AHA__TAB_COLLECTION, "menubar/gamepad/gp_playermenu_icon_collections")
        CreateTab(window, 4, SI_NAME__AHA__TAB_HOMES, "treeicons/gamepad/gp_collectionicon_housing")
    end

    local headerColor = { 0.83, 0.82, 0.76, 0.21 }
    local footerColor = { 0.78, 0.86, 0.87, 0.32 }
    Band(AriesHousingAssistantGuiMainWindow_Header_Bar1, false, 1):SetColor(unpack(headerColor))
    Band(AriesHousingAssistantGuiMainWindow_Footer, true, 1):SetColor(unpack(footerColor))
    GUI.AdvancedFilters.panel:GetNamedChild("Divider"):SetGradientColors(
        ORIENTATION_VERTICAL,
        headerColor[1],
        headerColor[2],
        headerColor[3],
        headerColor[4],
        unpack(footerColor)
    )

    StyleCombo(AHABasicFiltersGroupsBox)
    StyleCombo(AHABasicFiltersCategoriesBox)
    StyleCombo(AHABasicFiltersType)
    StyleCombo(AHABasicFiltersStyles)
    StyleCombo(AHABasicFiltersTags)
    StyleAdvancedFilters()
end
