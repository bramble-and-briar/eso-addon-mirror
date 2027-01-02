local AHA = AriesHousingAssistant
local Data = AHA.Data
local Tooltip = AHA.GUI.Tooltip
local HousingInfo = {}
AHA.GUI.HousingInfo = HousingInfo

local WIDTH, PAD, ICON = 392, 14, 52
local window, icon, title, details, category, divider, scroll, sources

local function CreateLabel(parent, width, font)
    local label = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    label:SetFont(font)
    label:SetWidth(width)
    label:SetMouseEnabled(false)
    return label
end

local function CreateWindow()
    window = WINDOW_MANAGER:CreateTopLevelWindow("AriesHousingAssistantHousingInfo")
    window:SetHidden(true)
    window:SetDimensions(WIDTH, 120)
    window:SetClampedToScreen(true)
    window:SetMouseEnabled(true)
    window:SetMovable(true)
    local position = AHA.settings.housingEditor.housingInfoPosition
    if position then
        window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, position.left, position.top)
    else
        window:SetAnchor(LEFT, GuiRoot, LEFT, 10, 0)
    end
    window:SetHandler("OnMoveStop", function(self)
        AHA.settings.housingEditor.housingInfoPosition = { left = self:GetLeft(), top = self:GetTop() }
    end)

    local backdrop = WINDOW_MANAGER:CreateControlFromVirtual(
        "AriesHousingAssistantHousingInfoBackdrop",
        window,
        "ZO_DefaultBackdrop"
    )
    backdrop:SetAnchorFill(window)
    backdrop:SetMouseEnabled(false)

    icon = WINDOW_MANAGER:CreateControl(nil, window, CT_TEXTURE)
    icon:SetDimensions(ICON, ICON)
    icon:SetAnchor(TOPLEFT, window, TOPLEFT, PAD, PAD)

    local headerWidth = WIDTH - 2 * PAD - ICON - 10
    title = CreateLabel(window, headerWidth, "ZoFontWinH4")
    title:SetAnchor(TOPLEFT, icon, TOPRIGHT, 10, 0)
    details = CreateLabel(window, headerWidth, "ZoFontGame")
    details:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 2)
    category = CreateLabel(window, WIDTH - 2 * PAD, "ZoFontGame")
    category:SetColor(0.85, 0.77, 0.58, 1)

    divider = WINDOW_MANAGER:CreateControl(nil, window, CT_TEXTURE)
    divider:SetDimensions(WIDTH - 2 * PAD, 1)
    divider:SetColor(0.85, 0.77, 0.58, 0.5)
    divider:SetAnchor(TOPLEFT, category, BOTTOMLEFT, 0, 8)
    scroll =
        WINDOW_MANAGER:CreateControlFromVirtual("AriesHousingAssistantHousingSources", window, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, divider, BOTTOMLEFT, 0, 8)
    scroll:SetWidth(WIDTH - 2 * PAD)
    local child = scroll:GetNamedChild("ScrollChild")
    sources = CreateLabel(child, WIDTH - 2 * PAD - 18, "ZoFontGame")
    sources:SetAnchor(TOPLEFT, child, TOPLEFT)
end

local function ShowFurniture(info, name, texture, count, lines)
    icon:SetTexture(texture)
    title:SetText(name)
    local detailText = info.limitTypeName
    if count ~= nil then
        detailText = detailText .. "\n" .. zo_strformat(GetString(SI_NAME__AHA__OWNED_DETAIL_COUNT), count)
    end
    details:SetText(detailText)
    local path = info.category
    if info.subcategory ~= "" then
        path = path .. "  /  " .. info.subcategory
    end
    if info.tagText and info.tagText ~= "" then
        path = path .. "\n" .. info.tagText
    end
    if info.styleText and info.styleText ~= "" then
        path = path .. "\n" .. info.styleText
    end
    category:SetText(path)
    local headerHeight = math.max(ICON, title:GetTextHeight() + 2 + details:GetTextHeight())
    category:ClearAnchors()
    category:SetAnchor(TOPLEFT, window, TOPLEFT, PAD, PAD + headerHeight + 6)
    local height = 2 * PAD + headerHeight + 6 + category:GetTextHeight()

    local hasSources = #lines > 0
    divider:SetHidden(not hasSources)
    scroll:SetHidden(not hasSources)
    if hasSources then
        sources:SetText(table.concat(lines, "\n"))
        local bodyHeight = math.min(sources:GetTextHeight(), GuiRoot:GetHeight() * 0.5)
        scroll:SetHeight(bodyHeight)
        ZO_Scroll_ResetToTop(scroll)
        height = height + 17 + bodyHeight
    end
    window:SetHeight(height)
    window:SetHidden(false)
end

local function Hide()
    window:SetHidden(true)
end

function HousingInfo.Refresh()
    if not window then return end
    if not AHA.settings.housingEditor.ShowHousingInfo then return Hide() end

    local mode = GetHousingEditorMode()
    local id
    if mode == HOUSING_EDITOR_MODE_SELECTION then
        id = HousingEditorGetTargetInfo()
    elseif mode == HOUSING_EDITOR_MODE_PLACEMENT then
        id = HousingEditorGetSelectedFurnitureId()
    end
    if not id or id == 0 then return Hide() end

    local link = Tooltip.GetPlacedFurnitureLink(id)
    if not link or link == "" then return Hide() end
    local collectibleId = GetCollectibleIdFromLink(link)
    if collectibleId and collectibleId ~= 0 then
        -- Collectible IDs and inventory item IDs use different catalogs.
        local dataId = GetCollectibleFurnitureDataId(collectibleId)
        if not dataId or dataId == 0 then return Hide() end
        local name, _, texture = GetCollectibleInfo(collectibleId)
        local count = AHA.Inventory.IsEnabled() and (IsCollectibleUnlocked(collectibleId) and 1 or 0) or nil
        local info = Data.GetFurnitureDetails(dataId)
        info.styleText = Data.GetStyleText(nil, info.theme)
        return ShowFurniture(info, zo_strformat("<<C:1>>", name), texture, count, {})
    end

    local itemId = GetItemLinkItemId(link)
    if not itemId or itemId == 0 then return Hide() end
    local info = Data.GenIngameFurnitureInfo(itemId)
    local count = AHA.Inventory.GetItemInfo(itemId, info.link)
    ShowFurniture(info, info.link, GetItemLinkIcon(link), count, Tooltip.GetSourceLines(itemId))
end

function HousingInfo.Init()
    CreateWindow()
    local namespace = AHA.Name .. "HousingInfo"
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_HOUSING_EDITOR_MODE_CHANGED, HousingInfo.Refresh)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_HOUSING_TARGET_FURNITURE_CHANGED, HousingInfo.Refresh)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_PLAYER_DEACTIVATED, Hide)
    CALLBACK_MANAGER:RegisterCallback("AriesHousingAssistant_DataReady", HousingInfo.Refresh)
    HousingInfo.Refresh()
end
