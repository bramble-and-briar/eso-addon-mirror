local NCI = NecroCatIcons
local WM = WINDOW_MANAGER

local string_lower = string.lower
local string_find = string.find
local string_format = string.format
local table_sort = table.sort
local table_insert = table.insert

local ROW_HEIGHT = 36
local ROW_STEP = 40

local win
local scroll
local scrollChild
local searchBox
local searchPlaceholder
local hiddenOnlyCheck
local emptyLabel
local countLabel

local rowPool = {}
local sortedAccounts = {}
local hiddenOnly = false

local function CreateSimpleButton(name, parent, width, height, text, onClick)
    local btn = WM:CreateControl(name, parent, CT_BUTTON)
    btn:SetDimensions(width, height)
    btn:SetMouseEnabled(true)

    local bg = WM:CreateControl("$(parent)Bg", btn, CT_BACKDROP)
    bg:SetAnchorFill(btn)
    bg:SetCenterColor(0.14, 0.14, 0.18, 0.95)
    bg:SetEdgeColor(0.38, 0.38, 0.45, 0.95)
    bg:SetEdgeTexture("", 1, 1, 1, 0)

    local label = WM:CreateControl("$(parent)Label", btn, CT_LABEL)
    label:SetAnchorFill(btn)
    label:SetFont("ZoFontWinH4")
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetText(text)

    btn.bg = bg
    btn.label = label
    btn.defaultCenter = { 0.14, 0.14, 0.18, 0.95 }
    btn.defaultEdge = { 0.38, 0.38, 0.45, 0.95 }

    btn:SetHandler("OnMouseEnter", function(self)
        self.bg:SetCenterColor(0.24, 0.24, 0.32, 1)
        self.bg:SetEdgeColor(0.4, 0.95, 1, 0.95)
    end)

    btn:SetHandler("OnMouseExit", function(self)
        self.bg:SetCenterColor(unpack(self.defaultCenter))
        self.bg:SetEdgeColor(unpack(self.defaultEdge))
    end)

    btn:SetHandler("OnClicked", onClick)

    return btn
end

local function UpdateRowAppearance(row, account, isHidden)
    row.account = account
    row.icon:SetTexture(NCI.defaults[account])
    row.nameLabel:SetText(account)

    if isHidden then
        row.nameLabel:SetColor(0.55, 0.55, 0.6, 1)
        row.icon:SetAlpha(0.35)
        row.actionBtn.label:SetText(GetString(SI_NCI_BTN_SHOW))
        row.actionBtn.defaultCenter = { 0.14, 0.32, 0.22, 0.95 }
        row.actionBtn.defaultEdge = { 0.3, 0.75, 0.45, 0.95 }
    else
        row.nameLabel:SetColor(0.92, 0.96, 1, 1)
        row.icon:SetAlpha(1)
        row.actionBtn.label:SetText(GetString(SI_NCI_BTN_HIDE))
        row.actionBtn.defaultCenter = { 0.26, 0.14, 0.16, 0.95 }
        row.actionBtn.defaultEdge = { 0.65, 0.3, 0.35, 0.95 }
    end

    row.actionBtn.bg:SetCenterColor(unpack(row.actionBtn.defaultCenter))
    row.actionBtn.bg:SetEdgeColor(unpack(row.actionBtn.defaultEdge))
end

local function GetOrCreateRow(index)
    local row = rowPool[index]
    if row then return row end

    row = WM:CreateControl("$(parent)Row" .. index, scrollChild, CT_CONTROL)
    row:SetDimensions(400, ROW_HEIGHT)
    row:SetAnchor(TOPLEFT, scrollChild, TOPLEFT, 0, (index - 1) * ROW_STEP)

    local bg = WM:CreateControl("$(parent)Bg", row, CT_BACKDROP)
    bg:SetAnchorFill(row)
    bg:SetCenterColor(0.11, 0.11, 0.15, 0.85)
    bg:SetEdgeColor(0.24, 0.24, 0.3, 0.8)
    bg:SetEdgeTexture("", 1, 1, 1, 0)

    local icon = WM:CreateControl("$(parent)Icon", row, CT_TEXTURE)
    icon:SetDimensions(28, 28)
    icon:SetAnchor(LEFT, row, LEFT, 6, 0)

    local actionBtn = CreateSimpleButton("$(parent)Btn", row, 92, 26, "", function(self)
        local parentRow = self:GetParent()
        if parentRow.account then
            NCI.ToggleHidden(parentRow.account)
        end
    end)
    actionBtn:SetAnchor(RIGHT, row, RIGHT, -6, 0)

    local nameLabel = WM:CreateControl("$(parent)Name", row, CT_LABEL)
    nameLabel:SetFont("ZoFontWinH4")
    nameLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    nameLabel:SetAnchor(LEFT, icon, RIGHT, 10, 0)
    nameLabel:SetAnchor(RIGHT, actionBtn, LEFT, -8, 0)

    row.icon = icon
    row.nameLabel = nameLabel
    row.actionBtn = actionBtn

    rowPool[index] = row
    return row
end

local function RebuildList(resetScroll)
    if not win or win:IsHidden() then return end

    local query = string_lower(searchBox:GetText() or "")
    local totalCount = #sortedAccounts
    local hiddenCount = 0
    local shownCount = 0

    for i = 1, totalCount do
        local account = sortedAccounts[i]
        local isHidden = NCI.IsHidden(account)
        if isHidden then
            hiddenCount = hiddenCount + 1
        end

        local matchesQuery = (query == "") or (string_find(string_lower(account), query, 1, true) ~= nil)
        local matchesFilter = (not hiddenOnly) or isHidden

        if matchesQuery and matchesFilter then
            shownCount = shownCount + 1
            local row = GetOrCreateRow(shownCount)
            UpdateRowAppearance(row, account, isHidden)
            row:SetHidden(false)
        end
    end

    for i = shownCount + 1, #rowPool do
        rowPool[i]:SetHidden(true)
    end

    scrollChild:SetHeight(shownCount > 0 and (shownCount * ROW_STEP) or 1)
    emptyLabel:SetHidden(shownCount > 0)
    countLabel:SetText(string_format(GetString(SI_NCI_COUNT_FMT), shownCount, totalCount, hiddenCount))

    if resetScroll then
        ZO_Scroll_ResetToTop(scroll)
    end
end

local function CreateMainWindow()
    local height = NCI.sv.windowHeight or 540
    win = WM:CreateTopLevelWindow("NecroCatIconsWindow")
    win:SetDimensions(460, height)
    if NCI.sv.windowLeft and NCI.sv.windowTop then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, NCI.sv.windowLeft, NCI.sv.windowTop)
    else
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetResizeHandleSize(8)
    win:SetDimensionConstraints(460, 360, 460, 950)
    win:SetHidden(true)

    win:SetHandler("OnMoveStop", function(self)
        NCI.sv.windowLeft = self:GetLeft()
        NCI.sv.windowTop = self:GetTop()
    end)

    win:SetHandler("OnResizeStop", function(self)
        NCI.sv.windowHeight = self:GetHeight()
    end)

    local bg = WM:CreateControl("$(parent)Bg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(0.06, 0.06, 0.09, 0.94)
    bg:SetEdgeColor(0.3, 0.75, 0.9, 0.75)
    bg:SetEdgeTexture("", 1, 1, 1, 0)

    local title = WM:CreateControl("$(parent)Title", win, CT_LABEL)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 12)
    title:SetFont("ZoFontWinH2")
    title:SetColor(0.4, 0.95, 1, 1)
    title:SetText(GetString(SI_NCI_WINDOW_TITLE))

    local closeBtn = CreateSimpleButton("$(parent)Close", win, 28, 28, "X", function()
        win:SetHidden(true)
    end)
    closeBtn:SetAnchor(TOPRIGHT, win, TOPRIGHT, -10, 10)

    local searchBg = WM:CreateControl("$(parent)SearchBg", win, CT_BACKDROP)
    searchBg:SetDimensions(240, 30)
    searchBg:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 48)
    searchBg:SetCenterColor(0.03, 0.03, 0.05, 0.95)
    searchBg:SetEdgeColor(0.32, 0.32, 0.4, 0.9)
    searchBg:SetEdgeTexture("", 1, 1, 1, 0)

    searchBox = WM:CreateControl("$(parent)SearchBox", searchBg, CT_EDITBOX)
    searchBox:SetAnchor(TOPLEFT, searchBg, TOPLEFT, 8, 4)
    searchBox:SetAnchor(BOTTOMRIGHT, searchBg, BOTTOMRIGHT, -8, -4)
    searchBox:SetFont("ZoFontWinH4")
    searchBox:SetColor(1, 1, 1, 1)
    searchBox:SetMaxInputChars(64)
    searchBox:SetMouseEnabled(true)
    searchBox:SetHandler("OnMouseUp", function(self, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
            self:TakeFocus()
        end
    end)

    searchPlaceholder = WM:CreateControl("$(parent)Placeholder", searchBg, CT_LABEL)
    searchPlaceholder:SetAnchor(LEFT, searchBg, LEFT, 8, 0)
    searchPlaceholder:SetFont("ZoFontWinH4")
    searchPlaceholder:SetColor(0.55, 0.55, 0.62, 1)
    searchPlaceholder:SetText(GetString(SI_NCI_SEARCH_PLACEHOLDER))

    searchBox:SetHandler("OnTextChanged", function(self)
        local text = self:GetText() or ""
        searchPlaceholder:SetHidden(text ~= "")
        RebuildList(true)
    end)
    searchBox:SetHandler("OnEscape", function(self)
        self:LoseFocus()
    end)
    searchBox:SetHandler("OnEnter", function(self)
        self:LoseFocus()
    end)

    hiddenOnlyCheck = WM:CreateControlFromVirtual("$(parent)HiddenOnly", win, "ZO_CheckButton")
    hiddenOnlyCheck:SetAnchor(LEFT, searchBg, RIGHT, 14, 0)
    ZO_CheckButton_SetLabelText(hiddenOnlyCheck, GetString(SI_NCI_FILTER_HIDDEN))
    ZO_CheckButton_SetCheckState(hiddenOnlyCheck, false)
    ZO_CheckButton_SetToggleFunction(hiddenOnlyCheck, function(_, isChecked)
        hiddenOnly = isChecked
        RebuildList(true)
    end)

    countLabel = WM:CreateControl("$(parent)Count", win, CT_LABEL)
    countLabel:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 84)
    countLabel:SetFont("ZoFontWinH4")
    countLabel:SetColor(0.75, 0.8, 0.85, 1)

    scroll = WM:CreateControlFromVirtual("$(parent)Scroll", win, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 108)
    scroll:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -52)
    scrollChild = scroll:GetNamedChild("ScrollChild")
    scrollChild:SetWidth(404)

    emptyLabel = WM:CreateControl("$(parent)Empty", win, CT_LABEL)
    emptyLabel:SetAnchor(CENTER, scroll, CENTER, 0, 0)
    emptyLabel:SetFont("ZoFontWinH3")
    emptyLabel:SetColor(0.65, 0.65, 0.7, 1)
    emptyLabel:SetText(GetString(SI_NCI_EMPTY_LIST))
    emptyLabel:SetHidden(true)

    local hideAllBtn = CreateSimpleButton("$(parent)HideAll", win, 136, 28, GetString(SI_NCI_BTN_HIDE_ALL), function()
        NCI.HideAll()
    end)
    hideAllBtn:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -12)

    local resetBtn = CreateSimpleButton("$(parent)ResetAll", win, 136, 28, GetString(SI_NCI_BTN_RESET_ALL), function()
        NCI.ResetAllHidden()
    end)
    resetBtn:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -12)
end

function NCI.InitUI()
    sortedAccounts = {}
    for account in pairs(NCI.defaults) do
        table_insert(sortedAccounts, account)
    end
    table_sort(sortedAccounts, function(a, b)
        return string_lower(a) < string_lower(b)
    end)
end

function NCI.RefreshUI()
    RebuildList(false)
end

function NCI.OpenUI()
    if not win then
        CreateMainWindow()
    end
    win:SetHidden(false)
    RebuildList(true)
end

function NCI.ToggleUI()
    if not win or win:IsHidden() then
        NCI.OpenUI()
    else
        win:SetHidden(true)
    end
end