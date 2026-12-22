NecroCat = NecroCat or {}
local NC = NecroCat

-- =========================================================
-- ИНТЕРФЕЙС ЗАКРЕПЛЕНИЯ ДРУЗЕЙ (NECROCAT PINNED UI)
-- =========================================================

local PIN_WIN_WIDTH = 700
local PIN_ROW_HEIGHT = 44
local PIN_ROW_STEP = 48
local PIN_SCROLL_WIDTH = 636
local PIN_STAR_TEXTURE = "EsoUI/Art/Campaign/overview_indexIcon_bonus_up.dds"

local pinWin
local pinTabPinnedBtn
local pinTabFriendsBtn
local pinScroll
local pinScrollChild
local pinSearchBox
local pinSearchPlaceholder
local pinTargetBox
local pinTargetPlaceholder
local pinPosBox
local pinPosPlaceholder
local pinEmptyLabel
local pinCountLabel

local posOverlay
local posEditBox
local posTargetName

local pinRowPool = {}
local activePinTab = "pinned" -- "pinned" или "friends"

-- Вспомогательная: получить отсортированный список закрепленных
function NC.GetSortedPinnedList()
    local list = {}
    if NC.savedVars and NC.savedVars.pinned then
        for name, priority in pairs(NC.savedVars.pinned) do
            table.insert(list, { name = name, priority = priority })
        end
        table.sort(list, function(a, b)
            return a.priority < b.priority
        end)
    end
    return list
end

-- Вспомогательная: закрепить человека в конец списка
function NC.PinToEnd(displayName)
    if not displayName or displayName == "" then return end
    if not string.find(displayName, "^@") then displayName = "@" .. displayName end

    local currentList = NC.GetSortedPinnedList()
    local nextPos = #currentList + 1
    NC.PinAndShift(displayName, nextPos)

    FRIENDS_LIST:RefreshData()
    GUILD_ROSTER_KEYBOARD:RefreshData()
    NC.RefreshPinnedUI()
end

-- Вспомогательная: сдвинуть закрепленного вверх (-1) или вниз (+1)
function NC.MovePinned(displayName, direction)
    local list = NC.GetSortedPinnedList()
    local currentIndex = nil

    for i, item in ipairs(list) do
        if item.name == displayName then
            currentIndex = i
            break
        end
    end

    if not currentIndex then return end
    local targetIndex = currentIndex + direction
    if targetIndex < 1 or targetIndex > #list then return end

    list[currentIndex].priority, list[targetIndex].priority = list[targetIndex].priority, list[currentIndex].priority

    table.sort(list, function(a, b) return a.priority < b.priority end)
    NC.savedVars.pinned = {}
    for index, item in ipairs(list) do
        NC.savedVars.pinned[item.name] = index
    end

    FRIENDS_LIST:RefreshData()
    GUILD_ROSTER_KEYBOARD:RefreshData()
    NC.RefreshPinnedUI()
end

-- Создание кнопки стандартного вида
local function CreatePinSimpleButton(name, parent, width, height, text, onClick, customColors)
    local btn = WINDOW_MANAGER:CreateControl(name, parent, CT_BUTTON)
    btn:SetDimensions(width, height)
    btn:SetMouseEnabled(true)

    local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg", btn, CT_BACKDROP)
    bg:SetAnchorFill(btn)

    local defCenter = (customColors and customColors.bg) or { 0.14, 0.16, 0.22, 0.98 }
    local defEdge   = (customColors and customColors.edge) or { 0.42, 0.48, 0.58, 1 }

    bg:SetCenterTexture("/esoui/art/tooltips/ui-tooltipcenter.dds")
    bg:SetEdgeTexture("", 2, 2, 2, 0)
    bg:SetPixelRoundingEnabled(true)
    bg:SetCenterColor(unpack(defCenter))
    bg:SetEdgeColor(unpack(defEdge))

    local label = WINDOW_MANAGER:CreateControl("$(parent)Label", btn, CT_LABEL)
    label:SetAnchorFill(btn)
    label:SetFont("ZoFontWinH4")
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetText(text or "")

    btn.bg = bg
    btn.label = label
    btn.defaultCenter = defCenter
    btn.defaultEdge = defEdge

    btn:SetHandler("OnMouseEnter", function(self)
        if not self.isDisabled then
            self.bg:SetCenterColor(self.defaultCenter[1] + 0.08, self.defaultCenter[2] + 0.09, self.defaultCenter[3] + 0.1, 1)
            self.bg:SetEdgeColor(0.45, 0.95, 1, 1)
        end
    end)
    btn:SetHandler("OnMouseExit", function(self)
        self.bg:SetCenterColor(unpack(self.defaultCenter))
        self.bg:SetEdgeColor(unpack(self.defaultEdge))
    end)
    btn:SetHandler("OnClicked", function(self)
        if not self.isDisabled and onClick then onClick(self) end
    end)

    return btn
end

-- Диалог быстрого назначения позиции
local function ClosePosDialog()
    if not posOverlay then return end
    posEditBox:LoseFocus()
    posOverlay:SetHidden(true)
    posTargetName = nil
end

local function SavePosDialog()
    if not posTargetName then
        ClosePosDialog()
        return
    end
    local num = tonumber(posEditBox:GetText() or "")
    if num and num > 0 then
        NC.PinAndShift(posTargetName, num)
        FRIENDS_LIST:RefreshData()
        GUILD_ROSTER_KEYBOARD:RefreshData()
        NC.RefreshPinnedUI()
    end
    ClosePosDialog()
end

local function OpenPosDialog(displayName, currentPriority)
    if not posOverlay then return end
    posTargetName = displayName
    posEditBox:SetText(tostring(currentPriority or 1))
    posOverlay:SetHidden(false)
    posEditBox:TakeFocus()
    posEditBox:SelectAll()
end

local function CreatePosOverlay(parent)
    posOverlay = WINDOW_MANAGER:CreateControl("$(parent)PosOverlay", parent, CT_BACKDROP)
    posOverlay:SetAnchorFill(parent)
    posOverlay:SetCenterColor(0, 0, 0, 0.78)
    posOverlay:SetEdgeColor(0, 0, 0, 0)
    posOverlay:SetMouseEnabled(true)
    posOverlay:SetDrawTier(DT_HIGH)
    posOverlay:SetHidden(true)

    local panel = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Panel", posOverlay, "ZO_DefaultBackdrop")
    panel:ClearAnchors()
    panel:SetDimensions(360, 138)
    panel:SetAnchor(CENTER, posOverlay, CENTER, 0, 0)
    panel:SetCenterColor(0.05, 0.06, 0.09, 0.99)
    panel:SetEdgeColor(0.4, 0.9, 1, 1)
    panel:SetMouseEnabled(true)

    local title = WINDOW_MANAGER:CreateControl("$(parent)Title", panel, CT_LABEL)
    title:SetAnchor(TOPLEFT, panel, TOPLEFT, 16, 12)
    title:SetFont("ZoFontWinH3")
    title:SetColor(0.45, 0.95, 1, 1)
    title:SetText(GetString(SI_NC_PIN_POS_TITLE))

    local editBg = WINDOW_MANAGER:CreateControl("$(parent)EditBg", panel, CT_BACKDROP)
    editBg:SetDimensions(328, 34)
    editBg:SetAnchor(TOPLEFT, panel, TOPLEFT, 16, 44)
    editBg:SetCenterTexture("/esoui/art/tooltips/ui-tooltipcenter.dds")
    editBg:SetEdgeTexture("", 2, 2, 2, 0)
    editBg:SetCenterColor(0.03, 0.04, 0.06, 0.99)
    editBg:SetEdgeColor(0.4, 0.45, 0.55, 1)

    posEditBox = WINDOW_MANAGER:CreateControl("$(parent)EditBox", editBg, CT_EDITBOX)
    posEditBox:SetAnchor(TOPLEFT, editBg, TOPLEFT, 8, 4)
    posEditBox:SetAnchor(BOTTOMRIGHT, editBg, BOTTOMRIGHT, -8, -4)
    posEditBox:SetFont("ZoFontWinH3")
    posEditBox:SetColor(1, 0.85, 0.25, 1)
    posEditBox:SetMaxInputChars(5)
    posEditBox:SetMouseEnabled(true)
    posEditBox:SetHandler("OnEnter", SavePosDialog)
    posEditBox:SetHandler("OnEscape", ClosePosDialog)

    local saveBtn = CreatePinSimpleButton("$(parent)Save", panel, 100, 30, GetString(SI_NC_HOUSES_BTN_SAVE), SavePosDialog, {
        bg = { 0.12, 0.28, 0.22, 0.98 }, edge = { 0.35, 0.8, 0.55, 1 }
    })
    saveBtn:SetAnchor(BOTTOMLEFT, panel, BOTTOMLEFT, 16, -12)

    local cancelBtn = CreatePinSimpleButton("$(parent)Cancel", panel, 100, 30, GetString(SI_NC_HOUSES_BTN_CANCEL), ClosePosDialog)
    cancelBtn:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, -16, -12)
end

-- Переключение вкладок
local function UpdatePinTabAppearance()
    if not pinTabPinnedBtn or not pinTabFriendsBtn then return end
    local activeCenter = { 0.14, 0.25, 0.35, 1 }
    local activeEdge   = { 0.45, 0.95, 1, 1 }
    local idleCenter   = { 0.1, 0.11, 0.15, 0.96 }
    local idleEdge     = { 0.32, 0.34, 0.42, 1 }

    if activePinTab == "pinned" then
        pinTabPinnedBtn.defaultCenter, pinTabPinnedBtn.defaultEdge = activeCenter, activeEdge
        pinTabFriendsBtn.defaultCenter, pinTabFriendsBtn.defaultEdge = idleCenter, idleEdge
        pinTabPinnedBtn.label:SetColor(0.45, 0.95, 1, 1)
        pinTabFriendsBtn.label:SetColor(0.78, 0.82, 0.88, 1)
    else
        pinTabPinnedBtn.defaultCenter, pinTabPinnedBtn.defaultEdge = idleCenter, idleEdge
        pinTabFriendsBtn.defaultCenter, pinTabFriendsBtn.defaultEdge = activeCenter, activeEdge
        pinTabPinnedBtn.label:SetColor(0.78, 0.82, 0.88, 1)
        pinTabFriendsBtn.label:SetColor(1, 0.85, 0.25, 1)
    end

    pinTabPinnedBtn.bg:SetCenterColor(unpack(pinTabPinnedBtn.defaultCenter))
    pinTabPinnedBtn.bg:SetEdgeColor(unpack(pinTabPinnedBtn.defaultEdge))
    pinTabFriendsBtn.bg:SetCenterColor(unpack(pinTabFriendsBtn.defaultCenter))
    pinTabFriendsBtn.bg:SetEdgeColor(unpack(pinTabFriendsBtn.defaultEdge))
end

-- Создание или получение строки списка
local function GetOrCreatePinRow(index)
    local row = pinRowPool[index]
    if row then return row end

    row = WINDOW_MANAGER:CreateControl("$(parent)Row" .. index, pinScrollChild, CT_CONTROL)
    row:SetDimensions(PIN_SCROLL_WIDTH, PIN_ROW_HEIGHT)
    row:SetAnchor(TOPLEFT, pinScrollChild, TOPLEFT, 0, (index - 1) * PIN_ROW_STEP)

    local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg", row, CT_BACKDROP)
    bg:SetAnchorFill(row)
    bg:SetCenterTexture("/esoui/art/tooltips/ui-tooltipcenter.dds")
    bg:SetEdgeTexture("", 2, 2, 2, 0)
    bg:SetPixelRoundingEnabled(true)
    bg:SetCenterColor(0.11, 0.12, 0.17, 0.97)
    bg:SetEdgeColor(0.28, 0.32, 0.42, 1)

    -- Иконка (корона)
    local icon = WINDOW_MANAGER:CreateControl("$(parent)Icon", row, CT_TEXTURE)
    icon:SetDimensions(24, 24)
    icon:SetAnchor(LEFT, row, LEFT, 10, 0)
    icon:SetTexture("EsoUI/Art/Contacts/social_level_up.dds")

    -- Кликабельная кнопка с номером позиции [#1]
    local numBtn = WINDOW_MANAGER:CreateControl("$(parent)NumBtn", row, CT_BUTTON)
    numBtn:SetAnchor(LEFT, icon, RIGHT, 8, 0)
    numBtn:SetDimensions(44, 26)
    numBtn:SetMouseEnabled(true)

    local numBg = WINDOW_MANAGER:CreateControl("$(parent)Bg", numBtn, CT_BACKDROP)
    numBg:SetAnchorFill(numBtn)
    numBg:SetCenterTexture("/esoui/art/tooltips/ui-tooltipcenter.dds")
    numBg:SetEdgeTexture("", 2, 2, 2, 0)
    numBg:SetCenterColor(0.16, 0.18, 0.24, 0.95)
    numBg:SetEdgeColor(0.38, 0.42, 0.52, 1)

    local numLabel = WINDOW_MANAGER:CreateControl("$(parent)Label", numBtn, CT_LABEL)
    numLabel:SetAnchorFill(numBtn)
    numLabel:SetFont("ZoFontWinH4")
    numLabel:SetColor(1, 0.85, 0.25, 1)
    numLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    numLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)

    numBtn:SetHandler("OnMouseEnter", function()
        numBg:SetEdgeColor(0.45, 0.95, 1, 1)
        numLabel:SetColor(0.45, 0.95, 1, 1)
    end)
    numBtn:SetHandler("OnMouseExit", function()
        numBg:SetEdgeColor(0.38, 0.42, 0.52, 1)
        numLabel:SetColor(1, 0.85, 0.25, 1)
    end)
    numBtn:SetHandler("OnClicked", function()
        if row.data and row.data.name then
            OpenPosDialog(row.data.name, row.data.priority)
        end
    end)

    -- Имя игрока (@DisplayName)
    local nameLabel = WINDOW_MANAGER:CreateControl("$(parent)Name", row, CT_LABEL)
    nameLabel:SetAnchor(LEFT, numBtn, RIGHT, 8, 0)
    nameLabel:SetAnchor(RIGHT, row, RIGHT, -120, 0)
    nameLabel:SetFont("ZoFontWinH3")
    nameLabel:SetColor(0.96, 0.98, 1, 1)
    nameLabel:SetMaxLineCount(1)
    nameLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    -- Кнопка удаления [X]
    local delBtn = CreatePinSimpleButton("$(parent)DelBtn", row, 32, 26, "X", function(self)
        local parentRow = self:GetParent()
        if parentRow.data and parentRow.data.name then
            NC.UnpinAndNormalize(parentRow.data.name)
            FRIENDS_LIST:RefreshData()
            GUILD_ROSTER_KEYBOARD:RefreshData()
            NC.RefreshPinnedUI()
        end
    end, { bg = { 0.32, 0.11, 0.12, 0.98 }, edge = { 0.78, 0.25, 0.25, 1 } })
    delBtn:SetAnchor(RIGHT, row, RIGHT, -12, 0)

    -- Кнопка Вниз [v]
    local downBtn = CreatePinSimpleButton("$(parent)DownBtn", row, 28, 26, "v", function(self)
        local parentRow = self:GetParent()
        if parentRow.data and parentRow.data.name then
            NC.MovePinned(parentRow.data.name, 1)
        end
    end)
    downBtn:SetAnchor(RIGHT, delBtn, LEFT, -6, 0)

    -- Кнопка Вверх [^]
    local upBtn = CreatePinSimpleButton("$(parent)UpBtn", row, 28, 26, "^", function(self)
        local parentRow = self:GetParent()
        if parentRow.data and parentRow.data.name then
            NC.MovePinned(parentRow.data.name, -1)
        end
    end)
    upBtn:SetAnchor(RIGHT, downBtn, LEFT, -4, 0)

    -- Кнопка-звезда для вкладки «Все друзья» [★]
    local starBtn = CreatePinSimpleButton("$(parent)StarBtn", row, 36, 26, "", function(self)
        local parentRow = self:GetParent()
        if parentRow.data and parentRow.data.name then
            local isPinned = NC.savedVars.pinned and (NC.savedVars.pinned[parentRow.data.name] ~= nil)
            if isPinned then
                NC.UnpinAndNormalize(parentRow.data.name)
            else
                NC.PinToEnd(parentRow.data.name)
            end
            FRIENDS_LIST:RefreshData()
            GUILD_ROSTER_KEYBOARD:RefreshData()
            NC.RefreshPinnedUI()
        end
    end)
    starBtn:SetAnchor(RIGHT, row, RIGHT, -12, 0)

    local starTex = WINDOW_MANAGER:CreateControl("$(parent)StarTex", starBtn, CT_TEXTURE)
    starTex:SetDimensions(20, 20)
    starTex:SetAnchor(CENTER, starBtn, CENTER, 0, 0)
    starTex:SetTexture(PIN_STAR_TEXTURE)

    row.icon = icon
    row.numBtn = numBtn
    row.numLabel = numLabel
    row.nameLabel = nameLabel
    row.delBtn = delBtn
    row.upBtn = upBtn
    row.downBtn = downBtn
    row.starBtn = starBtn
    row.starTex = starTex

    pinRowPool[index] = row
    return row
end

-- Перерисовка списка
local function RebuildPinList(resetScroll)
    if not pinWin or pinWin:IsHidden() then return end

    local query = zo_strlower(string.match(pinSearchBox:GetText() or "", "^%s*(.-)%s*$"))
    local items = {}

    if activePinTab == "pinned" then
        local sorted = NC.GetSortedPinnedList()
        for _, entry in ipairs(sorted) do
            local matchesQuery = (query == "") or (string.find(zo_strlower(entry.name), query, 1, true) ~= nil)
            if matchesQuery then
                table.insert(items, { name = entry.name, priority = entry.priority, isPinned = true })
            end
        end
    else
        local myAcc = GetDisplayName()
        local allList = {}

        table.insert(allList, { name = myAcc, isSelf = true })

        local numFriends = GetNumFriends()
        for i = 1, numFriends do
            local displayName = GetFriendInfo(i)
            if displayName and displayName ~= "" and displayName ~= myAcc then
                table.insert(allList, { name = displayName, isSelf = false })
            end
        end

        for _, entry in ipairs(allList) do
            local matchesQuery = (query == "") or (string.find(zo_strlower(entry.name), query, 1, true) ~= nil)
            if matchesQuery then
                local p = NC.savedVars.pinned and NC.savedVars.pinned[entry.name]
                table.insert(items, { name = entry.name, priority = p, isPinned = (p ~= nil), isSelf = entry.isSelf })
            end
        end
    end

    local shownCount = #items
    for i = 1, shownCount do
        local data = items[i]
        local row = GetOrCreatePinRow(i)
        row.data = data

        if activePinTab == "pinned" then
            row.numBtn:SetHidden(false)
            row.numLabel:SetText(string.format("#%d", data.priority or i))
            row.nameLabel:SetText(data.name)
            row.nameLabel:ClearAnchors()
            row.nameLabel:SetAnchor(LEFT, row.numBtn, RIGHT, 8, 0)
            row.nameLabel:SetAnchor(RIGHT, row, RIGHT, -120, 0)

            row.delBtn:SetHidden(false)
            row.upBtn:SetHidden(false)
            row.downBtn:SetHidden(false)
            row.starBtn:SetHidden(true)

            row.upBtn.isDisabled = (i <= 1)
            row.upBtn:SetAlpha(i <= 1 and 0.35 or 1)
            row.downBtn.isDisabled = (i >= shownCount)
            row.downBtn:SetAlpha(i >= shownCount and 0.35 or 1)
        else
            row.numBtn:SetHidden(true)
            local prefix = data.isSelf and GetString(SI_NC_PIN_SELF_PREFIX) or ""
            row.nameLabel:SetText(prefix .. data.name)
            row.nameLabel:ClearAnchors()
            row.nameLabel:SetAnchor(LEFT, row.icon, RIGHT, 10, 0)
            row.nameLabel:SetAnchor(RIGHT, row, RIGHT, -60, 0)

            row.delBtn:SetHidden(true)
            row.upBtn:SetHidden(true)
            row.downBtn:SetHidden(true)
            row.starBtn:SetHidden(false)

            if data.isPinned then
                row.starTex:SetColor(1, 0.85, 0.15, 1)
                row.starBtn.bg:SetCenterColor(0.26, 0.21, 0.08, 0.98)
                row.starBtn.bg:SetEdgeColor(0.95, 0.78, 0.2, 1)
            else
                row.starTex:SetColor(0.5, 0.52, 0.58, 0.6)
                row.starBtn.bg:SetCenterColor(0.14, 0.16, 0.22, 0.98)
                row.starBtn.bg:SetEdgeColor(0.4, 0.44, 0.52, 1)
            end
        end

        row:SetHidden(false)
    end

    for i = shownCount + 1, #pinRowPool do
        pinRowPool[i]:SetHidden(true)
    end

    pinScrollChild:SetHeight(shownCount > 0 and (shownCount * PIN_ROW_STEP) or 1)
    pinEmptyLabel:SetHidden(shownCount > 0)
    pinCountLabel:SetText(string.format(GetString(SI_NC_PIN_COUNT_FMT), shownCount))

    if resetScroll then
        ZO_Scroll_ResetToTop(pinScroll)
    end
end

-- Обработка добавления из нижней панели
local function SubmitBottomPin()
    local name = string.match(pinTargetBox:GetText() or "", "^%s*(.-)%s*$")
    if name == "" then return end

    local pos = tonumber(pinPosBox:GetText() or "")
    if pos and pos > 0 then
        NC.PinAndShift(name, pos)
        FRIENDS_LIST:RefreshData()
        GUILD_ROSTER_KEYBOARD:RefreshData()
        NC.RefreshPinnedUI()
    else
        NC.PinToEnd(name)
    end

    pinTargetBox:SetText("")
    pinPosBox:SetText("")
    pinTargetBox:LoseFocus()
    pinPosBox:LoseFocus()
end

-- Создание главного окна
local function CreatePinnedWindow()
    NC.savedVars = NC.savedVars or {}
    NC.savedVars.ui = NC.savedVars.ui or {}

    local height = NC.savedVars.ui.pinWinHeight or 580
    if height < 400 then height = 580 end

    pinWin = WINDOW_MANAGER:CreateTopLevelWindow("NecroCatPinnedWindow")
    pinWin:SetDimensions(PIN_WIN_WIDTH, height)

    if NC.savedVars.ui.pinWinLeft and NC.savedVars.ui.pinWinTop then
        pinWin:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, NC.savedVars.ui.pinWinLeft, NC.savedVars.ui.pinWinTop)
    else
        pinWin:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end

    pinWin:SetMovable(true)
    pinWin:SetMouseEnabled(true)
    pinWin:SetClampedToScreen(true)
    pinWin:SetResizeHandleSize(8)
    pinWin:SetDimensionConstraints(PIN_WIN_WIDTH, 380, PIN_WIN_WIDTH, 950)
    pinWin:SetHidden(true)

    pinWin:SetHandler("OnMoveStop", function(self)
        NC.savedVars.ui.pinWinLeft = self:GetLeft()
        NC.savedVars.ui.pinWinTop = self:GetTop()
    end)
    pinWin:SetHandler("OnResizeStop", function(self)
        NC.savedVars.ui.pinWinHeight = self:GetHeight()
    end)

    local bg = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Bg", pinWin, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(pinWin)
    bg:SetCenterColor(0.05, 0.06, 0.09, 0.99)
    bg:SetEdgeColor(0.35, 0.85, 1, 0.95)

    local title = WINDOW_MANAGER:CreateControl("$(parent)Title", pinWin, CT_LABEL)
    title:SetAnchor(TOPLEFT, pinWin, TOPLEFT, 18, 14)
    title:SetFont("ZoFontWinH2")
    title:SetColor(0.45, 0.95, 1, 1)
    title:SetText(GetString(SI_NC_PIN_TITLE))

    local closeBtn = CreatePinSimpleButton("$(parent)Close", pinWin, 30, 30, "X", function()
        ClosePosDialog()
        pinWin:SetHidden(true)
    end)
    closeBtn:SetAnchor(TOPRIGHT, pinWin, TOPRIGHT, -14, 14)

    -- Вкладки
    pinTabPinnedBtn = CreatePinSimpleButton("$(parent)TabPinned", pinWin, 150, 30, GetString(SI_NC_PIN_TAB_PINNED), function()
        activePinTab = "pinned"
        UpdatePinTabAppearance()
        RebuildPinList(true)
    end)
    pinTabPinnedBtn:SetAnchor(TOPLEFT, pinWin, TOPLEFT, 18, 50)

    pinTabFriendsBtn = CreatePinSimpleButton("$(parent)TabFriends", pinWin, 150, 30, GetString(SI_NC_PIN_TAB_ALL), function()
        activePinTab = "friends"
        UpdatePinTabAppearance()
        RebuildPinList(true)
    end)
    pinTabFriendsBtn:SetAnchor(LEFT, pinTabPinnedBtn, RIGHT, 8, 0)
    UpdatePinTabAppearance()

    -- Поиск
    local searchBg = WINDOW_MANAGER:CreateControl("$(parent)SearchBg", pinWin, CT_BACKDROP)
    searchBg:SetDimensions(400, 30)
    searchBg:SetAnchor(TOPLEFT, pinWin, TOPLEFT, 18, 88)
    searchBg:SetCenterTexture("/esoui/art/tooltips/ui-tooltipcenter.dds")
    searchBg:SetEdgeTexture("", 2, 2, 2, 0)
    searchBg:SetCenterColor(0.03, 0.04, 0.06, 0.99)
    searchBg:SetEdgeColor(0.38, 0.42, 0.52, 1)

    pinSearchBox = WINDOW_MANAGER:CreateControl("$(parent)SearchBox", searchBg, CT_EDITBOX)
    pinSearchBox:SetAnchor(TOPLEFT, searchBg, TOPLEFT, 8, 4)
    pinSearchBox:SetAnchor(BOTTOMRIGHT, searchBg, BOTTOMRIGHT, -8, -4)
    pinSearchBox:SetFont("ZoFontWinH4")
    pinSearchBox:SetColor(1, 1, 1, 1)
    pinSearchBox:SetMaxInputChars(64)
    pinSearchBox:SetMouseEnabled(true)
    pinSearchBox:SetHandler("OnMouseUp", function(self, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then self:TakeFocus() end
    end)

    pinSearchPlaceholder = WINDOW_MANAGER:CreateControl("$(parent)Placeholder", searchBg, CT_LABEL)
    pinSearchPlaceholder:SetAnchor(LEFT, searchBg, LEFT, 8, 0)
    pinSearchPlaceholder:SetFont("ZoFontWinH4")
    pinSearchPlaceholder:SetColor(0.6, 0.62, 0.7, 1)
    pinSearchPlaceholder:SetText(GetString(SI_NC_PIN_SEARCH_PH))

    pinSearchBox:SetHandler("OnTextChanged", function(self)
        local text = self:GetText() or ""
        pinSearchPlaceholder:SetHidden(text ~= "")
        RebuildPinList(true)
    end)
    pinSearchBox:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    pinSearchBox:SetHandler("OnEnter", function(self) self:LoseFocus() end)

    local clearSearchBtn = CreatePinSimpleButton("$(parent)ClearSearch", pinWin, 30, 30, "X", function()
        pinSearchBox:SetText("")
        pinSearchBox:LoseFocus()
    end)
    clearSearchBtn:SetAnchor(LEFT, searchBg, RIGHT, 6, 0)

    pinCountLabel = WINDOW_MANAGER:CreateControl("$(parent)Count", pinWin, CT_LABEL)
    pinCountLabel:SetAnchor(TOPLEFT, pinWin, TOPLEFT, 18, 124)
    pinCountLabel:SetFont("ZoFontWinH4")
    pinCountLabel:SetColor(0.8, 0.85, 0.9, 1)

    -- Скролл
    pinScroll = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Scroll", pinWin, "ZO_ScrollContainer")
    pinScroll:SetAnchor(TOPLEFT, pinWin, TOPLEFT, 18, 148)
    pinScroll:SetAnchor(BOTTOMRIGHT, pinWin, BOTTOMRIGHT, -18, -56)
    pinScrollChild = pinScroll:GetNamedChild("ScrollChild")
    pinScrollChild:SetWidth(PIN_SCROLL_WIDTH)

    pinEmptyLabel = WINDOW_MANAGER:CreateControl("$(parent)Empty", pinWin, CT_LABEL)
    pinEmptyLabel:SetAnchor(CENTER, pinScroll, CENTER, 0, 0)
    pinEmptyLabel:SetFont("ZoFontWinH3")
    pinEmptyLabel:SetColor(0.7, 0.72, 0.78, 1)
    pinEmptyLabel:SetText(GetString(SI_NC_PIN_EMPTY))
    pinEmptyLabel:SetHidden(true)

    -- Нижняя панель: [@НикИгрока] [№] [+ Закрепить] [Очистить всё] [Обновить]
    local targetBg = WINDOW_MANAGER:CreateControl("$(parent)TargetBg", pinWin, CT_BACKDROP)
    targetBg:SetDimensions(180, 32)
    targetBg:SetAnchor(BOTTOMLEFT, pinWin, BOTTOMLEFT, 18, -14)
    targetBg:SetCenterTexture("/esoui/art/tooltips/ui-tooltipcenter.dds")
    targetBg:SetEdgeTexture("", 2, 2, 2, 0)
    targetBg:SetCenterColor(0.03, 0.04, 0.06, 0.99)
    targetBg:SetEdgeColor(0.38, 0.42, 0.52, 1)

    pinTargetBox = WINDOW_MANAGER:CreateControl("$(parent)TargetBox", targetBg, CT_EDITBOX)
    pinTargetBox:SetAnchor(TOPLEFT, targetBg, TOPLEFT, 8, 4)
    pinTargetBox:SetAnchor(BOTTOMRIGHT, targetBg, BOTTOMRIGHT, -8, -4)
    pinTargetBox:SetFont("ZoFontWinH4")
    pinTargetBox:SetColor(1, 1, 1, 1)
    pinTargetBox:SetMaxInputChars(48)
    pinTargetBox:SetMouseEnabled(true)
    pinTargetBox:SetHandler("OnMouseUp", function(self, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then self:TakeFocus() end
    end)

    pinTargetPlaceholder = WINDOW_MANAGER:CreateControl("$(parent)Placeholder", targetBg, CT_LABEL)
    pinTargetPlaceholder:SetAnchor(LEFT, targetBg, LEFT, 8, 0)
    pinTargetPlaceholder:SetFont("ZoFontWinH4")
    pinTargetPlaceholder:SetColor(0.6, 0.62, 0.7, 1)
    pinTargetPlaceholder:SetText(GetString(SI_NC_PIN_TARGET_PH))

    pinTargetBox:SetHandler("OnTextChanged", function(self)
        local text = self:GetText() or ""
        pinTargetPlaceholder:SetHidden(text ~= "")
    end)
    pinTargetBox:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    pinTargetBox:SetHandler("OnEnter", SubmitBottomPin)

    -- Поле ввода позиции [№]
    local posBg = WINDOW_MANAGER:CreateControl("$(parent)PosBg", pinWin, CT_BACKDROP)
    posBg:SetDimensions(52, 32)
    posBg:SetAnchor(LEFT, targetBg, RIGHT, 6, 0)
    posBg:SetCenterTexture("/esoui/art/tooltips/ui-tooltipcenter.dds")
    posBg:SetEdgeTexture("", 2, 2, 2, 0)
    posBg:SetCenterColor(0.03, 0.04, 0.06, 0.99)
    posBg:SetEdgeColor(0.38, 0.42, 0.52, 1)

    pinPosBox = WINDOW_MANAGER:CreateControl("$(parent)PosBox", posBg, CT_EDITBOX)
    pinPosBox:SetAnchor(TOPLEFT, posBg, TOPLEFT, 6, 4)
    pinPosBox:SetAnchor(BOTTOMRIGHT, posBg, BOTTOMRIGHT, -6, -4)
    pinPosBox:SetFont("ZoFontWinH4")
    pinPosBox:SetColor(1, 0.85, 0.25, 1)
    pinPosBox:SetMaxInputChars(4)
    pinPosBox:SetMouseEnabled(true)
    pinPosBox:SetHandler("OnMouseUp", function(self, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then self:TakeFocus() end
    end)

    pinPosPlaceholder = WINDOW_MANAGER:CreateControl("$(parent)Placeholder", posBg, CT_LABEL)
    pinPosPlaceholder:SetAnchor(CENTER, posBg, CENTER, 0, 0)
    pinPosPlaceholder:SetFont("ZoFontWinH4")
    pinPosPlaceholder:SetColor(0.6, 0.62, 0.7, 1)
    pinPosPlaceholder:SetText("#")

    pinPosBox:SetHandler("OnTextChanged", function(self)
        local text = self:GetText() or ""
        pinPosPlaceholder:SetHidden(text ~= "")
    end)
    pinPosBox:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    pinPosBox:SetHandler("OnEnter", SubmitBottomPin)

    local addPinBtn = CreatePinSimpleButton("$(parent)AddPin", pinWin, 110, 32, GetString(SI_NC_PIN_BTN_ADD), SubmitBottomPin, {
        bg = { 0.12, 0.28, 0.22, 0.98 }, edge = { 0.35, 0.8, 0.55, 1 }
    })
    addPinBtn:SetAnchor(LEFT, posBg, RIGHT, 8, 0)

    local clearAllBtn = CreatePinSimpleButton("$(parent)ClearAll", pinWin, 110, 32, GetString(SI_NC_PIN_BTN_CLEAR), function()
        NC.savedVars.pinned = {}
        FRIENDS_LIST:RefreshData()
        GUILD_ROSTER_KEYBOARD:RefreshData()
        NC.RefreshPinnedUI()
        d(GetString(SI_NC_PIN_CLEARED))
    end, { bg = { 0.32, 0.11, 0.12, 0.98 }, edge = { 0.78, 0.25, 0.25, 1 } })
    clearAllBtn:SetAnchor(LEFT, addPinBtn, RIGHT, 8, 0)

    local refreshBtn = CreatePinSimpleButton("$(parent)Refresh", pinWin, 100, 32, GetString(SI_NC_PIN_BTN_REFRESH), function()
        NC.RefreshPinnedUI()
    end)
    refreshBtn:SetAnchor(BOTTOMRIGHT, pinWin, BOTTOMRIGHT, -18, -14)

    CreatePosOverlay(pinWin)
end

function NC.RefreshPinnedUI()
    if pinWin and not pinWin:IsHidden() then
        RebuildPinList(false)
    end
end

function NC.OpenPinnedUI()
    if not pinWin then
        CreatePinnedWindow()
    end
    pinWin:SetHidden(false)
    RebuildPinList(true)
end

function NC.TogglePinnedUI()
    if not pinWin or pinWin:IsHidden() then
        NC.OpenPinnedUI()
    else
        ClosePosDialog()
        pinWin:SetHidden(true)
    end
end

function NC.InitPinnedUI()
    SLASH_COMMANDS["/listpinned"] = function()
        NC.TogglePinnedUI()
    end
    SLASH_COMMANDS["/ncpin"] = function()
        NC.TogglePinnedUI()
    end
end