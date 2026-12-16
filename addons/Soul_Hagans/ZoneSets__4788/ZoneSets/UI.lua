local ZS = ZoneSets

local WM = WINDOW_MANAGER
local string_format = string.format
local table_insert = table.insert
local math_floor = math.floor
local math_ceil = math.ceil
local math_max = math.max
local math_min = math.min

local win
local optionsWin
local scroll
local scrollChild
local zoneLabel
local tabZoneBtn
local tabHistoryBtn
local chkAutoBind
local chkGroupToast
local filterBar
local filterAllBtn
local filterMissingBtn
local filterCollectedBtn
local filterCountLabel
local shareBtn
local emptyLabel
local groupSectionHeader
local mainScene
local optionsScene
local mainFragment
local optionsFragment

local optMyToastCheck
local optGroupToastCheck
local optDurationLabel
local optMoveGoldBtn
local optMoveBlueBtn

local setRowPool = {}
local playerHeaderPool = {}
local lootRowPool = {}
local expandedSets = {}

local function CreateSimpleButton(name, parent, width, height, text, onClick)
    local btn = WM:CreateControl(name, parent, CT_BUTTON)
    btn:SetDimensions(width, height)
    btn:SetMouseEnabled(true)

    local bg = WM:CreateControl("$(parent)Bg", btn, CT_BACKDROP)
    bg:SetAnchorFill(btn)
    bg:SetCenterColor(0.06, 0.06, 0.08, 0.95)
    bg:SetEdgeColor(0.28, 0.28, 0.34, 0.9)
    bg:SetEdgeTexture("", 1, 1, 1, 0)

    local label = WM:CreateControl("$(parent)Label", btn, CT_LABEL)
    label:SetAnchorFill(btn)
    label:SetFont("ZoFontWinH4")
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetColor(0.92, 0.92, 0.95, 1)
    label:SetText(text or "")

    btn.bg = bg
    btn.label = label
    btn.defaultCenter = { 0.06, 0.06, 0.08, 0.95 }
    btn.defaultEdge = { 0.28, 0.28, 0.34, 0.9 }
    btn.hoverCenter = { 0.16, 0.13, 0.05, 1 }
    btn.hoverEdge = { 0.95, 0.78, 0.28, 1 }

    btn:SetHandler("OnMouseEnter", function(self)
        self.bg:SetCenterColor(unpack(self.hoverCenter))
        self.bg:SetEdgeColor(unpack(self.hoverEdge))
    end)

    btn:SetHandler("OnMouseExit", function(self)
        self.bg:SetCenterColor(unpack(self.defaultCenter))
        self.bg:SetEdgeColor(unpack(self.defaultEdge))
    end)

    btn:SetHandler("OnClicked", onClick)

    return btn
end

local function SetButtonColors(btn, centerColor, edgeColor, textColor)
    btn.defaultCenter = centerColor
    btn.defaultEdge = edgeColor
    btn.bg:SetCenterColor(unpack(centerColor))
    btn.bg:SetEdgeColor(unpack(edgeColor))
    if textColor then
        btn.label:SetColor(unpack(textColor))
    end
end

local function UpdateFilterVisuals()
    if not filterAllBtn then return end
    local mode = (ZS.SavedVars and ZS.SavedVars.setFilter) or "all"

    local inactiveCenter = { 0.06, 0.06, 0.08, 0.95 }
    local inactiveEdge = { 0.25, 0.25, 0.30, 0.85 }
    local inactiveText = { 0.65, 0.65, 0.70, 1 }

    local activeCenter = { 0.16, 0.13, 0.05, 0.98 }
    local activeEdge = { 0.92, 0.75, 0.25, 1 }
    local activeText = { 1, 0.86, 0.38, 1 }

    SetButtonColors(filterAllBtn, mode == "all" and activeCenter or inactiveCenter, mode == "all" and activeEdge or inactiveEdge, mode == "all" and activeText or inactiveText)
    SetButtonColors(filterMissingBtn, mode == "missing" and activeCenter or inactiveCenter, mode == "missing" and activeEdge or inactiveEdge, mode == "missing" and activeText or inactiveText)
    SetButtonColors(filterCollectedBtn, mode == "collected" and activeCenter or inactiveCenter, mode == "collected" and activeEdge or inactiveEdge, mode == "collected" and activeText or inactiveText)
end

local function UpdateTabVisuals()
    if not tabZoneBtn or not tabHistoryBtn then return end
    if ZS.CurrentTab == "history" then
        SetButtonColors(tabZoneBtn, { 0.06, 0.06, 0.08, 0.95 }, { 0.25, 0.25, 0.30, 0.85 }, { 0.65, 0.65, 0.70, 1 })
        SetButtonColors(tabHistoryBtn, { 0.16, 0.13, 0.05, 0.98 }, { 0.92, 0.75, 0.25, 1 }, { 1, 0.86, 0.38, 1 })
        if filterBar then filterBar:SetHidden(true) end
        if scroll then
            scroll:ClearAnchors()
            scroll:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 116)
            scroll:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -54)
        end
    else
        SetButtonColors(tabZoneBtn, { 0.16, 0.13, 0.05, 0.98 }, { 0.92, 0.75, 0.25, 1 }, { 1, 0.86, 0.38, 1 })
        SetButtonColors(tabHistoryBtn, { 0.06, 0.06, 0.08, 0.95 }, { 0.25, 0.25, 0.30, 0.85 }, { 0.65, 0.65, 0.70, 1 })
        if filterBar then filterBar:SetHidden(false) end
        if scroll then
            scroll:ClearAnchors()
            scroll:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 148)
            scroll:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -54)
        end
    end
    UpdateFilterVisuals()
end

function ZS.RefreshMainControls()
    if chkAutoBind then
        ZO_CheckButton_SetCheckState(chkAutoBind, ZS.SavedVars.autoBind == true)
    end
    if chkGroupToast then
        ZO_CheckButton_SetCheckState(chkGroupToast, ZS.SavedVars.groupToast == true)
    end
end

function ZS.RefreshOptionsUI()
    if not optionsWin then return end

    ZO_CheckButton_SetCheckState(optMyToastCheck, ZS.SavedVars.showToast ~= false)
    ZO_CheckButton_SetCheckState(optGroupToastCheck, ZS.SavedVars.groupToast == true)

    local secs = math_floor((ZS.SavedVars.toastDuration or 4000) / 1000)
    optDurationLabel:SetText(string_format(GetString(ZONESETS_OPT_TOAST_DURATION), secs))

    if ZS:IsTestToastVisible() then
        optMoveGoldBtn.label:SetText(GetString(ZONESETS_OPT_LOCK_TOAST))
        SetButtonColors(optMoveGoldBtn, { 0.18, 0.14, 0.04, 0.98 }, { 0.95, 0.78, 0.28, 1 }, { 1, 0.88, 0.40, 1 })
    else
        optMoveGoldBtn.label:SetText(GetString(ZONESETS_OPT_MOVE_GOLD))
        SetButtonColors(optMoveGoldBtn, { 0.06, 0.06, 0.08, 0.95 }, { 0.55, 0.44, 0.16, 0.9 }, { 0.92, 0.85, 0.65, 1 })
    end

    if ZS:IsTestGroupToastVisible() then
        optMoveBlueBtn.label:SetText(GetString(ZONESETS_OPT_LOCK_TOAST))
        SetButtonColors(optMoveBlueBtn, { 0.06, 0.16, 0.22, 0.98 }, { 0.25, 0.80, 0.98, 1 }, { 0.50, 0.92, 1, 1 })
    else
        optMoveBlueBtn.label:SetText(GetString(ZONESETS_OPT_MOVE_BLUE))
        SetButtonColors(optMoveBlueBtn, { 0.06, 0.06, 0.08, 0.95 }, { 0.20, 0.52, 0.65, 0.9 }, { 0.70, 0.90, 0.98, 1 })
    end
end

local function CreateOptionsWindow()
    if optionsWin then return end

    optionsWin = WM:CreateTopLevelWindow("ZoneSets_OptionsWindow")
    optionsWin:SetDimensions(390, 276)
    optionsWin:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    optionsWin:SetMovable(true)
    optionsWin:SetMouseEnabled(true)
    optionsWin:SetClampedToScreen(true)
    optionsWin:SetHidden(true)

    local bg = WM:CreateControl("$(parent)Bg", optionsWin, CT_BACKDROP)
    bg:SetAnchorFill(optionsWin)
    bg:SetCenterColor(0.02, 0.02, 0.03, 0.97)
    bg:SetEdgeColor(0.85, 0.68, 0.22, 0.9)
    bg:SetEdgeTexture("", 1, 1, 1, 0)

    local title = WM:CreateControl("$(parent)Title", optionsWin, CT_LABEL)
    title:SetAnchor(TOPLEFT, optionsWin, TOPLEFT, 16, 12)
    title:SetFont("ZoFontWinH3")
    title:SetColor(0.95, 0.78, 0.28, 1)
    title:SetText(GetString(ZONESETS_OPTIONS_TITLE))

    local closeBtn = CreateSimpleButton("$(parent)Close", optionsWin, 26, 26, "X", function()
        optionsWin:SetHidden(true)
    end)
    closeBtn:SetAnchor(TOPRIGHT, optionsWin, TOPRIGHT, -10, 10)

    local divider = WM:CreateControl("$(parent)Div", optionsWin, CT_TEXTURE)
    divider:SetHeight(1)
    divider:SetAnchor(TOPLEFT, optionsWin, TOPLEFT, 16, 44)
    divider:SetAnchor(TOPRIGHT, optionsWin, TOPRIGHT, -16, 44)
    divider:SetColor(0.85, 0.68, 0.22, 0.35)

    optMyToastCheck = WM:CreateControlFromVirtual("$(parent)MyToastCheck", optionsWin, "ZO_CheckButton")
    optMyToastCheck:SetAnchor(TOPLEFT, optionsWin, TOPLEFT, 18, 58)
    ZO_CheckButton_SetLabelText(optMyToastCheck, GetString(ZONESETS_OPT_ENABLE_MY_TOAST))
    ZO_CheckButton_SetToggleFunction(optMyToastCheck, function(_, isChecked)
        ZS.SavedVars.showToast = isChecked
    end)

    optGroupToastCheck = WM:CreateControlFromVirtual("$(parent)GroupToastCheck", optionsWin, "ZO_CheckButton")
    optGroupToastCheck:SetAnchor(TOPLEFT, optionsWin, TOPLEFT, 18, 88)
    ZO_CheckButton_SetLabelText(optGroupToastCheck, GetString(ZONESETS_OPT_ENABLE_GROUP_TOAST))
    ZO_CheckButton_SetToggleFunction(optGroupToastCheck, function(_, isChecked)
        ZS.SavedVars.groupToast = isChecked
        ZS.RefreshMainControls()
    end)

    local durMinusBtn = CreateSimpleButton("$(parent)DurMinus", optionsWin, 28, 26, "-", function()
        local secs = math_floor((ZS.SavedVars.toastDuration or 4000) / 1000)
        secs = math_max(1, secs - 1)
        ZS.SavedVars.toastDuration = secs * 1000
        ZS.RefreshOptionsUI()
    end)
    durMinusBtn:SetAnchor(TOPLEFT, optionsWin, TOPLEFT, 18, 126)

    local durPlusBtn = CreateSimpleButton("$(parent)DurPlus", optionsWin, 28, 26, "+", function()
        local secs = math_floor((ZS.SavedVars.toastDuration or 4000) / 1000)
        secs = math_min(15, secs + 1)
        ZS.SavedVars.toastDuration = secs * 1000
        ZS.RefreshOptionsUI()
    end)
    durPlusBtn:SetAnchor(TOPRIGHT, optionsWin, TOPRIGHT, -18, 126)

    optDurationLabel = WM:CreateControl("$(parent)DurLabel", optionsWin, CT_LABEL)
    optDurationLabel:SetFont("ZoFontWinH4")
    optDurationLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    optDurationLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    optDurationLabel:SetColor(0.90, 0.90, 0.94, 1)
    optDurationLabel:SetAnchor(LEFT, durMinusBtn, RIGHT, 8, 0)
    optDurationLabel:SetAnchor(RIGHT, durPlusBtn, LEFT, -8, 0)

    optMoveGoldBtn = CreateSimpleButton("$(parent)MoveGold", optionsWin, 170, 30, "", function()
        if ZS:IsTestToastVisible() then
            ZS:HideTestToast()
        else
            ZS:ShowTestToast()
        end
        ZS.RefreshOptionsUI()
    end)
    optMoveGoldBtn:SetAnchor(TOPLEFT, optionsWin, TOPLEFT, 18, 172)

    optMoveBlueBtn = CreateSimpleButton("$(parent)MoveBlue", optionsWin, 170, 30, "", function()
        if ZS:IsTestGroupToastVisible() then
            ZS:HideTestGroupToast()
        else
            ZS:ShowTestGroupToast()
        end
        ZS.RefreshOptionsUI()
    end)
    optMoveBlueBtn:SetAnchor(TOPRIGHT, optionsWin, TOPRIGHT, -18, 172)

    local resetBtn = CreateSimpleButton("$(parent)ResetPos", optionsWin, 354, 30, GetString(ZONESETS_OPT_RESET_POS), function()
        ZS.ResetAllPositions()
    end)
    resetBtn:SetAnchor(BOTTOM, optionsWin, BOTTOM, 0, -14)
end

function ZS.ToggleOptionsWindow()
    if not optionsWin then
        CreateOptionsWindow()
    end
    if optionsWin:IsHidden() then
        optionsWin:SetHidden(false)
        ZS.RefreshOptionsUI()
        optionsWin:BringWindowToTop()
    else
        optionsWin:SetHidden(true)
    end
end

-- ================= ПУЛЫ КОНТРОЛОВ ГЛАВНОГО ОКНА =================

local function HideAllPooledControls()
    for i = 1, #setRowPool do
        setRowPool[i]:SetHidden(true)
        setRowPool[i]:ClearAnchors()
    end
    for i = 1, #playerHeaderPool do
        playerHeaderPool[i]:SetHidden(true)
        playerHeaderPool[i]:ClearAnchors()
    end
    for i = 1, #lootRowPool do
        lootRowPool[i]:SetHidden(true)
        lootRowPool[i]:ClearAnchors()
    end
    if groupSectionHeader then
        groupSectionHeader:SetHidden(true)
        groupSectionHeader:ClearAnchors()
    end
    if emptyLabel then
        emptyLabel:SetHidden(true)
    end
end

local function LayoutScrollRows(layoutRows)
    local totalHeight = 4
    local prevControl = nil

    for i = 1, #layoutRows do
        local ctrl = layoutRows[i]
        ctrl:ClearAnchors()
        if prevControl then
            ctrl:SetAnchor(TOPLEFT, prevControl, BOTTOMLEFT, 0, ctrl.gapBefore or 8)
            totalHeight = totalHeight + (ctrl.gapBefore or 8)
        else
            ctrl:SetAnchor(TOPLEFT, scrollChild, TOPLEFT, 0, 4)
        end
        totalHeight = totalHeight + ctrl:GetHeight()
        prevControl = ctrl
    end

    scrollChild:SetHeight(math_max(totalHeight + 12, scroll:GetHeight() + 1))
    ZO_Scroll_UpdateScrollBar(scroll)
end

local function GetOrCreateTile(row, index)
    local tile = row.tiles[index]
    if tile then return tile end

    tile = WM:CreateControl("$(parent)Tile" .. index, row.piecesContainer, CT_BUTTON)
    tile:SetDimensions(40, 40)
    tile:SetMouseEnabled(true)

    local tileBg = WM:CreateControl("$(parent)Bg", tile, CT_BACKDROP)
    tileBg:SetAnchorFill(tile)
    tileBg:SetCenterColor(0.03, 0.03, 0.04, 0.95)
    tileBg:SetEdgeTexture("", 1, 1, 1, 0)

    local icon = WM:CreateControl("$(parent)Icon", tile, CT_TEXTURE)
    icon:SetDimensions(34, 34)
    icon:SetAnchor(CENTER, tile, CENTER, 0, 0)

    tile.bg = tileBg
    tile.icon = icon

    tile:SetHandler("OnMouseEnter", function(self)
        self.bg:SetCenterColor(0.16, 0.13, 0.05, 0.95)
        local tileCenterX = self:GetCenter()
        local screenCenterX = GuiRoot:GetWidth() / 2
        if tileCenterX and tileCenterX < screenCenterX then
            InitializeTooltip(ItemTooltip, self, LEFT, 10, 0, RIGHT)
        else
            InitializeTooltip(ItemTooltip, self, RIGHT, -10, 0, LEFT)
        end
        if self.itemLink and self.itemLink ~= "" then
            ItemTooltip:SetLink(self.itemLink)
        end
    end)

    tile:SetHandler("OnMouseExit", function(self)
        self.bg:SetCenterColor(0.03, 0.03, 0.04, 0.95)
        ClearTooltip(ItemTooltip)
    end)

    tile:SetHandler("OnClicked", function(self)
        if self.itemLink and self.itemLink ~= "" then
            ZO_LinkHandler_InsertLink(self.itemLink)
        end
    end)

    row.tiles[index] = tile
    return tile
end

local function PopulateSetPieces(row, rowWidth)
    local setInfo = row.setInfo
    if not setInfo then return end

    local piecesList = ZS:GetSetPiecesList(setInfo.itemSetData)
    local containerWidth = math_max(rowWidth - 20, 120)
    local tileSize = 40
    local spacing = 6
    local cols = math_max(math_floor((containerWidth + spacing) / (tileSize + spacing)), 1)

    for i = 1, #piecesList do
        local piece = piecesList[i]
        local tile = GetOrCreateTile(row, i)
        local colIdx = (i - 1) % cols
        local rowIdx = math_floor((i - 1) / cols)

        tile:ClearAnchors()
        tile:SetAnchor(TOPLEFT, row.piecesContainer, TOPLEFT, colIdx * (tileSize + spacing), rowIdx * (tileSize + spacing))

        tile.itemLink = piece.itemLink
        tile.icon:SetTexture(piece.icon)

        if piece.isUnlocked then
            tile.bg:SetEdgeColor(0.85, 0.68, 0.22, 0.95)
            tile.icon:SetColor(1, 1, 1, 1)
        else
            tile.bg:SetEdgeColor(0.45, 0.14, 0.14, 0.75)
            tile.icon:SetColor(0.30, 0.30, 0.32, 0.70)
        end

        tile:SetHidden(false)
    end

    for i = #piecesList + 1, #row.tiles do
        row.tiles[i]:SetHidden(true)
    end

    local totalRows = math_max(math_ceil(#piecesList / cols), 1)
    local gridHeight = totalRows * (tileSize + spacing) - spacing
    row.piecesContainer:SetHeight(gridHeight)
end

local function UpdateSetRowHeight(row, rowWidth)
    if row.isExpanded then
        PopulateSetPieces(row, rowWidth)
        row.piecesContainer:SetHidden(false)
        row.toggleBtn.label:SetText("-")
        local gridH = row.piecesContainer:GetHeight() or 40
        row:SetHeight(64 + gridH + 10)
    else
        row.piecesContainer:SetHidden(true)
        row.toggleBtn.label:SetText("+")
        row:SetHeight(62)
    end
end

local function GetOrCreateSetRow(index, activeLayoutRef)
    local row = setRowPool[index]
    if row then return row end

    row = WM:CreateControl("$(parent)SetRow" .. index, scrollChild, CT_CONTROL)
    row:SetHeight(62)
    row.tiles = {}
    row.gapBefore = 8

    local bg = WM:CreateControl("$(parent)Bg", row, CT_BACKDROP)
    bg:SetAnchorFill(row)
    bg:SetCenterColor(0.06, 0.06, 0.08, 0.92)
    bg:SetEdgeColor(0.22, 0.22, 0.26, 0.85)
    bg:SetEdgeTexture("", 1, 1, 1, 0)

    local headerArea = WM:CreateControl("$(parent)HeaderArea", row, CT_CONTROL)
    headerArea:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 0)
    headerArea:SetAnchor(TOPRIGHT, row, TOPRIGHT, 0, 0)
    headerArea:SetHeight(60)
    headerArea:SetMouseEnabled(true)

    headerArea:SetHandler("OnMouseEnter", function(self)
        self:GetParent().bg:SetEdgeColor(0.85, 0.68, 0.22, 0.85)
    end)
    headerArea:SetHandler("OnMouseExit", function(self)
        self:GetParent().bg:SetEdgeColor(0.22, 0.22, 0.26, 0.85)
    end)
    headerArea:SetHandler("OnMouseUp", function(self, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            local parentRow = self:GetParent()
            if parentRow.setInfo then
                ZS:ShowItemSetInJournal(parentRow.setInfo.itemSetData)
            end
        end
    end)

    local toggleBtn = CreateSimpleButton("$(parent)Toggle", row, 22, 22, "+", function(self)
        local parentRow = self:GetParent()
        if not parentRow.setInfo then return end
        parentRow.isExpanded = not parentRow.isExpanded
        expandedSets[parentRow.setInfo.id] = parentRow.isExpanded or nil
        UpdateSetRowHeight(parentRow, parentRow:GetWidth())
        LayoutScrollRows(activeLayoutRef())
    end)
    toggleBtn:SetAnchor(TOPLEFT, row, TOPLEFT, 8, 8)

    local chatBtn = CreateSimpleButton("$(parent)LF", row, 38, 22, "LF", function(self)
        local parentRow = self:GetParent()
        if parentRow.setInfo then
            ZS:RequestSetInChat(parentRow.setInfo)
        end
    end)
    chatBtn:SetAnchor(TOPRIGHT, row, TOPRIGHT, -8, 8)
    SetButtonColors(chatBtn, { 0.14, 0.11, 0.04, 0.95 }, { 0.80, 0.64, 0.20, 0.9 }, { 1, 0.86, 0.35, 1 })

    chatBtn:SetHandler("OnMouseEnter", function(self)
        self.bg:SetCenterColor(0.22, 0.17, 0.06, 1)
        self.bg:SetEdgeColor(1, 0.84, 0.32, 1)
        InitializeTooltip(InformationTooltip, self, TOP, 0, -5)
        SetTooltipText(InformationTooltip, GetString(ZONESETS_CHAT_BTN_TOOLTIP))
    end)
    chatBtn:SetHandler("OnMouseExit", function(self)
        self.bg:SetCenterColor(unpack(self.defaultCenter))
        self.bg:SetEdgeColor(unpack(self.defaultEdge))
        ClearTooltip(InformationTooltip)
    end)

    local nameLabel = WM:CreateControl("$(parent)Name", row, CT_LABEL)
    nameLabel:SetFont("ZoFontWinH4")
    nameLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    nameLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    nameLabel:SetAnchor(LEFT, toggleBtn, RIGHT, 8, 0)
    nameLabel:SetAnchor(RIGHT, chatBtn, LEFT, -8, 0)

    local barFrame = WM:CreateControl("$(parent)BarFrame", row, CT_BACKDROP)
    barFrame:SetHeight(18)
    barFrame:SetAnchor(TOPLEFT, row, TOPLEFT, 8, 36)
    barFrame:SetAnchor(TOPRIGHT, row, TOPRIGHT, -8, 36)
    barFrame:SetCenterColor(0.02, 0.02, 0.03, 0.95)
    barFrame:SetEdgeColor(0.68, 0.54, 0.18, 0.85)
    barFrame:SetEdgeTexture("", 1, 1, 1, 0)

    local bar = WM:CreateControl("$(parent)Bar", barFrame, CT_STATUSBAR)
    bar:SetAnchor(TOPLEFT, barFrame, TOPLEFT, 2, 2)
    bar:SetAnchor(BOTTOMRIGHT, barFrame, BOTTOMRIGHT, -2, -2)

    local progLabel = WM:CreateControl("$(parent)Prog", bar, CT_LABEL)
    progLabel:SetFont("ZoFontGameSmall")
    progLabel:SetAnchor(CENTER, bar, CENTER, 0, 0)
    progLabel:SetColor(1, 1, 1, 1)

    local piecesContainer = WM:CreateControl("$(parent)Pieces", row, CT_CONTROL)
    piecesContainer:SetAnchor(TOPLEFT, barFrame, BOTTOMLEFT, 2, 8)
    piecesContainer:SetAnchor(TOPRIGHT, barFrame, BOTTOMRIGHT, -2, 8)
    piecesContainer:SetHidden(true)

    row.bg = bg
    row.toggleBtn = toggleBtn
    row.nameLabel = nameLabel
    row.bar = bar
    row.progLabel = progLabel
    row.piecesContainer = piecesContainer

    setRowPool[index] = row
    return row
end

local function GetOrCreatePlayerHeader(index)
    local header = playerHeaderPool[index]
    if header then return header end

    header = WM:CreateControl("$(parent)PlayerHdr" .. index, scrollChild, CT_CONTROL)
    header:SetHeight(34)
    header.gapBefore = 10

    local bg = WM:CreateControl("$(parent)Bg", header, CT_BACKDROP)
    bg:SetAnchorFill(header)
    bg:SetCenterColor(0.09, 0.09, 0.12, 0.95)
    bg:SetEdgeColor(0.85, 0.68, 0.22, 0.65)
    bg:SetEdgeTexture("", 1, 1, 1, 0)

    local askAllBtn = CreateSimpleButton("$(parent)AskAll", header, 118, 24, GetString(ZONESETS_ASK_ALL_BTN), function(self)
        local hdr = self:GetParent()
        if hdr.playerName and hdr.playerItems then
            ZS:QueueChatMessages(hdr.playerName, hdr.playerItems)
        end
    end)
    askAllBtn:SetAnchor(RIGHT, header, RIGHT, -6, 0)
    SetButtonColors(askAllBtn, { 0.16, 0.13, 0.05, 0.95 }, { 0.85, 0.68, 0.22, 0.9 }, { 1, 0.86, 0.38, 1 })

    local label = WM:CreateControl("$(parent)Label", header, CT_LABEL)
    label:SetFont("ZoFontWinH4")
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetAnchor(LEFT, header, LEFT, 10, 0)
    label:SetAnchor(RIGHT, askAllBtn, LEFT, -8, 0)

    header.label = label

    playerHeaderPool[index] = header
    return header
end

local function GetOrCreateLootRow(index)
    local row = lootRowPool[index]
    if row then return row end

    row = WM:CreateControl("$(parent)LootRow" .. index, scrollChild, CT_BUTTON)
    row:SetHeight(48)
    row:SetMouseEnabled(true)
    row.gapBefore = 4

    local bg = WM:CreateControl("$(parent)Bg", row, CT_BACKDROP)
    bg:SetAnchorFill(row)
    bg:SetCenterColor(0.05, 0.05, 0.07, 0.90)
    bg:SetEdgeColor(0.35, 0.14, 0.14, 0.70)
    bg:SetEdgeTexture("", 1, 1, 1, 0)

    local iconFrame = WM:CreateControl("$(parent)IconBg", row, CT_BACKDROP)
    iconFrame:SetDimensions(36, 36)
    iconFrame:SetAnchor(LEFT, row, LEFT, 8, 0)
    iconFrame:SetCenterColor(0.02, 0.02, 0.03, 1)
    iconFrame:SetEdgeColor(0.50, 0.18, 0.18, 0.8)
    iconFrame:SetEdgeTexture("", 1, 1, 1, 0)

    local icon = WM:CreateControl("$(parent)Icon", iconFrame, CT_TEXTURE)
    icon:SetDimensions(32, 32)
    icon:SetAnchor(CENTER, iconFrame, CENTER, 0, 0)

    local askBtn = CreateSimpleButton("$(parent)Ask", row, 88, 24, GetString(ZONESETS_ASK_SINGLE_BTN), function(self)
        local parentRow = self:GetParent()
        if parentRow.playerName and parentRow.itemData then
            ZS:QueueChatMessages(parentRow.playerName, { parentRow.itemData })
        end
    end)
    askBtn:SetAnchor(RIGHT, row, RIGHT, -8, 0)
    SetButtonColors(askBtn, { 0.06, 0.14, 0.16, 0.95 }, { 0.22, 0.65, 0.75, 0.9 }, { 0.45, 0.92, 1, 1 })

    local nameLabel = WM:CreateControl("$(parent)Name", row, CT_LABEL)
    nameLabel:SetFont("ZoFontWinH4")
    nameLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    nameLabel:SetColor(0.95, 0.95, 0.97, 1)
    nameLabel:SetAnchor(TOPLEFT, iconFrame, TOPRIGHT, 10, 0)
    nameLabel:SetAnchor(TOPRIGHT, row, TOPRIGHT, -104, 6)

    local subLabel = WM:CreateControl("$(parent)Sub", row, CT_LABEL)
    subLabel:SetFont("ZoFontGameSmall")
    subLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    subLabel:SetAnchor(TOPLEFT, nameLabel, BOTTOMLEFT, 0, 2)
    subLabel:SetAnchor(TOPRIGHT, nameLabel, BOTTOMRIGHT, 0, 2)

    row:SetHandler("OnMouseEnter", function(self)
        self.bg:SetCenterColor(0.14, 0.11, 0.05, 0.95)
        self.bg:SetEdgeColor(0.85, 0.68, 0.22, 0.9)
        local rCenterX = self:GetCenter()
        local sCenterX = GuiRoot:GetWidth() / 2
        if rCenterX and rCenterX < sCenterX then
            InitializeTooltip(ItemTooltip, self, LEFT, 10, 0, RIGHT)
        else
            InitializeTooltip(ItemTooltip, self, RIGHT, -10, 0, LEFT)
        end
        if self.itemData and self.itemData.itemLink and self.itemData.itemLink ~= "" then
            ItemTooltip:SetLink(self.itemData.itemLink)
        end
    end)

    row:SetHandler("OnMouseExit", function(self)
        self.bg:SetCenterColor(0.05, 0.05, 0.07, 0.90)
        self.bg:SetEdgeColor(0.35, 0.14, 0.14, 0.70)
        ClearTooltip(ItemTooltip)
    end)

    row:SetHandler("OnMouseUp", function(self, button, upInside)
        if not upInside or not self.itemData then return end
        if button == MOUSE_BUTTON_INDEX_LEFT then
            if self.itemData.itemLink and self.itemData.itemLink ~= "" then
                ZO_LinkHandler_InsertLink(self.itemData.itemLink)
            end
        elseif button == MOUSE_BUTTON_INDEX_RIGHT then
            ZS:ShowItemSetInJournal(self.itemData.setName)
        end
    end)

    row.bg = bg
    row.icon = icon
    row.nameLabel = nameLabel
    row.subLabel = subLabel

    lootRowPool[index] = row
    return row
end

-- ================= ПОСТРОЕНИЕ СПИСКОВ =================

local currentLayoutRows = {}

local function GetCurrentLayoutRows()
    return currentLayoutRows
end

local function RebuildContent(resetScroll)
    if not win or win:IsHidden() then return end

    local zoneId, zoneName = ZS:GetCurrentZoneInfo()
    if ZS.CurrentTab == "history" then
        zoneLabel:SetText(string_format("|cE6B84C%s:|r %s", GetString(ZONESETS_HISTORY_TITLE), zoneName))
    else
        local soloTag = ZS.IsSoloDungeon(zoneId) and string_format(" |c00FFFF[%s]|r", GetString(ZONESETS_SOLO_TAG)) or ""
        zoneLabel:SetText(string_format("%s%s |c888890(ID: %d)|r", zoneName, soloTag, zoneId))
    end

    HideAllPooledControls()
    currentLayoutRows = {}

    local rowWidth = math_max(scroll:GetWidth() - 22, 200)
    scrollChild:SetWidth(rowWidth)

    if ZS.CurrentTab == "history" then
        groupSectionHeader:SetWidth(rowWidth)
        groupSectionHeader:SetHidden(false)
        table_insert(currentLayoutRows, groupSectionHeader)

        ZS.SavedVars.ZoneGroupLoot = ZS.SavedVars.ZoneGroupLoot or {}
        local rawGroupLoot = ZS.SavedVars.ZoneGroupLoot[zoneId] or {}

        local playersMap = {}
        local playersOrder = {}
        for _, entry in ipairs(rawGroupLoot) do
            if entry.pieceId and not IsItemSetCollectionPieceUnlocked(entry.pieceId) then
                local pName = entry.player or "Unknown"
                if not playersMap[pName] then
                    playersMap[pName] = {}
                    table_insert(playersOrder, pName)
                end
                table_insert(playersMap[pName], entry)
            end
        end

        if #playersOrder == 0 then
            emptyLabel:SetText(GetString(ZONESETS_NO_GROUP_LOOT))
            emptyLabel:SetHidden(false)
        else
            local lootIdx = 0
            local countFmt = GetString(ZONESETS_ITEMS_NEEDED_COUNT)

            for hdrIdx, pName in ipairs(playersOrder) do
                local pItems = playersMap[pName]
                local hdr = GetOrCreatePlayerHeader(hdrIdx)
                hdr:SetWidth(rowWidth)
                hdr.playerName = pName
                hdr.playerItems = pItems
                hdr.label:SetText(string_format("|c00FFFF%s|r  |c9999A0(%s)|r", pName, string_format(countFmt, #pItems)))
                hdr:SetHidden(false)
                table_insert(currentLayoutRows, hdr)

                for _, item in ipairs(pItems) do
                    lootIdx = lootIdx + 1
                    local lRow = GetOrCreateLootRow(lootIdx)
                    lRow:SetWidth(rowWidth)
                    lRow.playerName = pName
                    lRow.itemData = item
                    lRow.icon:SetTexture(item.icon)
                    lRow.nameLabel:SetText(item.name)
                    lRow.subLabel:SetText(string_format("|cE6B84C%s|r  |c888890(%s)|r", item.setName, ZS:FormatTimeElapsed(item.timestamp)))
                    lRow:SetHidden(false)
                    table_insert(currentLayoutRows, lRow)
                end
            end
        end
    else
        local sets = ZS:GetZoneSets(zoneId, zoneName)
        local filterMode = ZS.SavedVars.setFilter or "all"
        local filteredSets = {}

        for _, setInfo in ipairs(sets) do
            local isComplete = (setInfo.numUnlocked >= setInfo.numPieces and setInfo.numPieces > 0)
            if filterMode == "all"
                or (filterMode == "missing" and not isComplete)
                or (filterMode == "collected" and isComplete) then
                table_insert(filteredSets, setInfo)
            end
        end

        if filterCountLabel then
            filterCountLabel:SetText(#sets > 0 and string_format("%d / %d", #filteredSets, #sets) or "")
        end

        if #sets == 0 then
            emptyLabel:SetText(GetString(ZONESETS_NO_SETS_FOUND))
            emptyLabel:SetHidden(false)
        elseif #filteredSets == 0 then
            emptyLabel:SetText(GetString(ZONESETS_NO_SETS_FILTERED))
            emptyLabel:SetHidden(false)
        else
            for i, setInfo in ipairs(filteredSets) do
                local row = GetOrCreateSetRow(i, GetCurrentLayoutRows)
                row:SetWidth(rowWidth)
                row.setInfo = setInfo
                row.isExpanded = (expandedSets[setInfo.id] == true)

                local done, total = setInfo.numUnlocked, setInfo.numPieces
                local isComplete = (done >= total and total > 0)
                local percent = total > 0 and math_floor((done / total) * 100) or 0
                local statusColor = isComplete and "4CE670" or "EAEAF0"

                row.nameLabel:SetText(string_format("|c%s%s|r  |c888890(%d%%)|r", statusColor, setInfo.name, percent))
                row.bar:SetMinMax(0, total > 0 and total or 1)
                row.bar:SetValue(done)
                if isComplete then
                    row.bar:SetColor(0.14, 0.58, 0.28, 1)
                else
                    row.bar:SetColor(0.62, 0.16, 0.16, 1)
                end
                row.progLabel:SetText(string_format("%d / %d", done, total))

                UpdateSetRowHeight(row, rowWidth)
                row:SetHidden(false)
                table_insert(currentLayoutRows, row)
            end
        end
    end

    LayoutScrollRows(currentLayoutRows)

    if resetScroll then
        ZO_Scroll_ResetToTop(scroll)
    end
end

-- ================= СОЗДАНИЕ ГЛАВНОГО ОКНА =================

function ZS.ApplyMainWindowPosition()
    if not win then return end
    win:ClearAnchors()
    if ZS.SavedVars.left and ZS.SavedVars.top then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, ZS.SavedVars.left, ZS.SavedVars.top)
    else
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
    if optionsWin then
        optionsWin:ClearAnchors()
        optionsWin:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
end

local function CreateMainWindow()
    if win then return end

    local width = ZS.SavedVars.width or ZS.DEFAULT_WIDTH
    local height = ZS.SavedVars.height or ZS.DEFAULT_HEIGHT

    win = WM:CreateTopLevelWindow("ZoneSets_Window")
    win:SetDimensions(width, height)
    win:SetDimensionConstraints(440, 340, 900, 900)
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetResizeHandleSize(8)
    win:SetHidden(true)


    ZS.ApplyMainWindowPosition()

    win:SetHandler("OnMoveStop", function(self)
        ZS.SavedVars.left = self:GetLeft()
        ZS.SavedVars.top = self:GetTop()
    end)

    win:SetHandler("OnResizeStop", function(self)
        ZS.SavedVars.width = self:GetWidth()
        ZS.SavedVars.height = self:GetHeight()
        RebuildContent(false)
    end)

    local bg = WM:CreateControl("$(parent)Bg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(0.02, 0.02, 0.03, 0.96)
    bg:SetEdgeColor(0.85, 0.68, 0.22, 0.85)
    bg:SetEdgeTexture("", 1, 1, 1, 0)

    local title = WM:CreateControl("$(parent)Title", win, CT_LABEL)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 12)
    title:SetFont("ZoFontWinH2")
    title:SetColor(0.95, 0.78, 0.28, 1)
    title:SetText(GetString(ZONESETS_TITLE))

    local closeBtn = CreateSimpleButton("$(parent)Close", win, 28, 28, "X", function()
        ZS.CloseUI()
    end)
    closeBtn:SetAnchor(TOPRIGHT, win, TOPRIGHT, -12, 12)

    local optionsBtn = CreateSimpleButton("$(parent)Options", win, 84, 28, GetString(ZONESETS_OPTIONS_BTN), function()
        ZS.ToggleOptionsWindow()
    end)
    optionsBtn:SetAnchor(RIGHT, closeBtn, LEFT, -6, 0)

    zoneLabel = WM:CreateControl("$(parent)Zone", win, CT_LABEL)
    zoneLabel:SetFont("ZoFontGameLargeBold")
    zoneLabel:SetColor(0.92, 0.92, 0.95, 1)
    zoneLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    zoneLabel:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 42)
    zoneLabel:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 42)

    local dividerTop = WM:CreateControl("$(parent)DivTop", win, CT_TEXTURE)
    dividerTop:SetHeight(1)
    dividerTop:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 68)
    dividerTop:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 68)
    dividerTop:SetColor(0.85, 0.68, 0.22, 0.35)

    tabZoneBtn = CreateSimpleButton("$(parent)TabZone", win, 86, 26, GetString(ZONESETS_TAB_ZONE), function()
        ZS.CurrentTab = "zone"
        UpdateTabVisuals()
        RebuildContent(true)
    end)
    tabZoneBtn:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 76)

    tabHistoryBtn = CreateSimpleButton("$(parent)TabHistory", win, 86, 26, GetString(ZONESETS_TAB_HISTORY), function()
        ZS.CurrentTab = "history"
        UpdateTabVisuals()
        RebuildContent(true)
    end)
    tabHistoryBtn:SetAnchor(LEFT, tabZoneBtn, RIGHT, 6, 0)

    chkAutoBind = WM:CreateControlFromVirtual("$(parent)ChkAutoBind", win, "ZO_CheckButton")
    chkAutoBind:SetAnchor(LEFT, tabHistoryBtn, RIGHT, 20, 0)
    ZO_CheckButton_SetLabelText(chkAutoBind, GetString(ZONESETS_AUTO_BIND))
    ZO_CheckButton_SetToggleFunction(chkAutoBind, function(_, isChecked)
        ZS.SavedVars.autoBind = isChecked
    end)

    local autoBindLabel = chkAutoBind.label or chkAutoBind:GetNamedChild("Label")
    chkGroupToast = WM:CreateControlFromVirtual("$(parent)ChkGroupToast", win, "ZO_CheckButton")
    chkGroupToast:SetAnchor(LEFT, autoBindLabel, RIGHT, 18, 0)
    ZO_CheckButton_SetLabelText(chkGroupToast, GetString(ZONESETS_GROUP_TOAST))
    ZO_CheckButton_SetToggleFunction(chkGroupToast, function(_, isChecked)
        ZS.SavedVars.groupToast = isChecked
        ZS.RefreshOptionsUI()
    end)

    local dividerMid = WM:CreateControl("$(parent)DivMid", win, CT_TEXTURE)
    dividerMid:SetHeight(1)
    dividerMid:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 110)
    dividerMid:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 110)
    dividerMid:SetColor(0.85, 0.68, 0.22, 0.25)

    filterBar = WM:CreateControl("$(parent)FilterBar", win, CT_CONTROL)
    filterBar:SetHeight(24)
    filterBar:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 116)
    filterBar:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 116)

    filterAllBtn = CreateSimpleButton("$(parent)All", filterBar, 64, 24, GetString(ZONESETS_FILTER_ALL), function()
        ZS.SavedVars.setFilter = "all"
        UpdateFilterVisuals()
        RebuildContent(true)
    end)
    filterAllBtn:SetAnchor(LEFT, filterBar, LEFT, 0, 0)

    filterMissingBtn = CreateSimpleButton("$(parent)Missing", filterBar, 104, 24, GetString(ZONESETS_FILTER_MISSING), function()
        ZS.SavedVars.setFilter = "missing"
        UpdateFilterVisuals()
        RebuildContent(true)
    end)
    filterMissingBtn:SetAnchor(LEFT, filterAllBtn, RIGHT, 6, 0)

    filterCollectedBtn = CreateSimpleButton("$(parent)Collected", filterBar, 94, 24, GetString(ZONESETS_FILTER_COLLECTED), function()
        ZS.SavedVars.setFilter = "collected"
        UpdateFilterVisuals()
        RebuildContent(true)
    end)
    filterCollectedBtn:SetAnchor(LEFT, filterMissingBtn, RIGHT, 6, 0)

    filterCountLabel = WM:CreateControl("$(parent)Count", filterBar, CT_LABEL)
    filterCountLabel:SetFont("ZoFontWinH4")
    filterCountLabel:SetColor(0.75, 0.75, 0.80, 1)
    filterCountLabel:SetAnchor(RIGHT, filterBar, RIGHT, -2, 0)

    scroll = WM:CreateControlFromVirtual("$(parent)Scroll", win, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 148)
    scroll:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -54)
    scrollChild = scroll:GetNamedChild("ScrollChild")
    scrollChild:SetAnchor(TOPLEFT, scrollChild:GetParent(), TOPLEFT, 0, 0)

    groupSectionHeader = WM:CreateControl("$(parent)GroupSecHdr", scrollChild, CT_LABEL)
    groupSectionHeader:SetHeight(24)
    groupSectionHeader:SetFont("ZoFontWinH3")
    groupSectionHeader:SetColor(0.95, 0.78, 0.28, 1)
    groupSectionHeader:SetText(GetString(ZONESETS_GROUP_LOOT_HEADER))
    groupSectionHeader:SetHidden(true)
    groupSectionHeader.gapBefore = 4

    emptyLabel = WM:CreateControl("$(parent)Empty", scroll, CT_LABEL)
    emptyLabel:SetAnchor(CENTER, scroll, CENTER, 0, 0)
    emptyLabel:SetFont("ZoFontWinH4")
    emptyLabel:SetColor(0.60, 0.60, 0.66, 1)
    emptyLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    emptyLabel:SetHidden(true)

    shareBtn = CreateSimpleButton("$(parent)ShareLoot", win, 200, 30, GetString(ZONESETS_SHARE_EXTRA_BTN), function()
        ZS:ShareExtraLootInChat()
    end)
    shareBtn:ClearAnchors()
    shareBtn:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -12)
    shareBtn:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -12)
    SetButtonColors(shareBtn, { 0.14, 0.11, 0.04, 0.95 }, { 0.85, 0.68, 0.22, 0.9 }, { 1, 0.86, 0.35, 1 })

    shareBtn:SetHandler("OnMouseEnter", function(self)
        self.bg:SetCenterColor(0.22, 0.17, 0.06, 1)
        self.bg:SetEdgeColor(1, 0.84, 0.32, 1)
        InitializeTooltip(InformationTooltip, self, TOP, 0, -5)
        SetTooltipText(InformationTooltip, GetString(ZONESETS_SHARE_BTN_TOOLTIP))
    end)
    shareBtn:SetHandler("OnMouseExit", function(self)
        self.bg:SetCenterColor(unpack(self.defaultCenter))
        self.bg:SetEdgeColor(unpack(self.defaultEdge))
        ClearTooltip(InformationTooltip)
    end)

    UpdateTabVisuals()
    ZS.RefreshMainControls()
end

function ZS.InitUI()
    ZS.CurrentTab = "zone"
end

function ZS.RefreshUI()
    if win and not win:IsHidden() then
        RebuildContent(false)
    end
end

function ZS.OpenUI()
    if not win then
        CreateMainWindow()
    end
    UpdateTabVisuals()
    ZS.RefreshMainControls()
    RebuildContent(true)
    win:SetHidden(false)
    SCENE_MANAGER:SetInUIMode(true)
end

function ZS.CloseUI()
    if optionsWin and not optionsWin:IsHidden() then
        optionsWin:SetHidden(true)
    end
    if win and not win:IsHidden() then
        win:SetHidden(true)
        if SCENE_MANAGER:IsShowing("hud") then
            SCENE_MANAGER:SetInUIMode(false)
        end
    end
end

function ZS.ToggleUI()
    if not win or win:IsHidden() then
        ZS.OpenUI()
    else
        ZS.CloseUI()
    end
end

-- Закрытие окон аддона по клавише ESC
ZO_PreHook("ZO_GameMenu_OnShow", function()
    if optionsWin and not optionsWin:IsHidden() then
        optionsWin:SetHidden(true)
        return true
    end
    if win and not win:IsHidden() then
        ZS.CloseUI()
        return true
    end
end)