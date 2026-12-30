-- One window, one tab per module.

local GT = FurysGuildToolset
local List = LibFury.ListWindow
local Report = {}
Report.inner = {}   -- what the report window files share
local I = Report.inner

GT.Report = Report
zo_mixin(Report, List.Tabs)

local ROW_TYPE = 1
local COLUMN_ROW_TYPE = 2
local WARM_COLUMNS = 7   -- cells made ahead per row; most lists have 7 or 8 columns
local ROW_BUTTONS = 4
local ROW_BUTTON_WIDTH, ROW_BUTTON_HEIGHT, ROW_BUTTON_GAP = 84, 26, 2
local MAX_COLUMNS = 12   -- was 8; the Members tab shows the game roster's columns too
local MIN_WIDTH, MIN_HEIGHT = 1200, 600   -- the old fixed size is now the smallest
local ROW_HEIGHT = 32
-- A tab with wrapRows = true (Start here) gives a row as many lines as its longest cell needs, up to
-- WRAP_MAX_LINES, instead of cutting the text off with "...". Each line count has its own row type,
-- because a scroll list row type has one fixed height.
local COLUMN_ROW_HEIGHT = 28
local WRAP_LINE_HEIGHT = 24
local WRAP_MAX_LINES = 4
local WRAP_ROW_TYPE = {}   -- [lines] = row type, for 2..WRAP_MAX_LINES
for lines = 2, WRAP_MAX_LINES do WRAP_ROW_TYPE[lines] = 10 + lines end
local FOOTER_GAP = 6
local MAX_FOOTER_BUTTONS = 9   -- 7 for the Events tab; 8 (Recruit Applications)
-- 9, Events has View + 7 + Export / copy (with 8, Copy for Discord was dropped)
local EXPORT_PART_CHARS = 20000
local REFRESH_DELAY_MS = 100   -- redraw requests from events are collected and done once
local SEARCH_DELAY_MS = 250    -- the list is searched once you pause typing
local SEARCH_TIMER = "FurysGuildToolset_ReportSearchWait"

Report.tabs = {}
Report.tabButtons = {}
Report.footerButtons = {}

-- A footer button with action.glow gets a soft light that slowly fades in and out around it
-- (Anniversaries while someone on its list is online).
local function Glow(button, on)
    local T = GT.Theme
    T.Glow(button, on, T.ESO and ZO_HIGHLIGHT_TEXT or ZO_ColorDef:New(0.87, 0.84, 1, 1))
end

local function Resolve(value)
    if type(value) == "function" then return value() end
    return value
end

-- One redraw asks for the same list several times (a tab's button, its top line and its rows).
-- Report:Cached(key, build) builds it once per redraw. Outside a redraw, or in a later frame, it just
-- calls build, so nothing can go stale.
function Report:Cached(key, build)
    if not self.frame or self.frameTime ~= GetFrameTimeMilliseconds() then return build() end
    local value = self.frame[key]
    if value == nil then
        value = build()
        self.frame[key] = value
    end
    return value
end

-- Hover text

-- The Fury Night tip box (LibFury) in place of the game's tooltip.
function Report.ShowTip(control, text)
    GT.Theme.ShowTip(control, text)
end

function Report.HideTip()
    GT.Theme.HideTip()
end

-- Hover text for a right-click menu item: shown to the right of the menu so it never covers the other
-- items.
function Report.ShowMenuTip(control, text)
    if not text or text == "" then return end
    GT.Theme.ShowTipAt(nil, text, LEFT, ZO_Menu, RIGHT, 12, 0)
end

-- Gives a control hover text. tip can be a string, a function, or nil for none.
Report.SetTip = GT.Theme.Tip

local function RowButtonClicked(button)
    if button.furyAction then button.furyAction.fn(button) end
end

-- A column row's cells and buttons, each made the first time a list needs it.
local Rows = List.Rows(GT.Theme, { cell = "FurysGuildToolset_ReportCell", buttons = ROW_BUTTONS,
    width = ROW_BUTTON_WIDTH, height = ROW_BUTTON_HEIGHT, gap = ROW_BUTTON_GAP, click = RowButtonClicked })
local RowParts, RowCell, RowButton = Rows.Parts, Rows.Cell, Rows.Button

-- Addons can't write to the clipboard: the text goes in the export window, selected, and the
-- player presses Ctrl+C.
function Report:ShowCopy(text)
    self.exportParts = { text }
    self.exportIndex = 1
    self.exportTitle = GetString(SI_LIBFURY_W_COPY)
    self.exportTitles = nil
    self.exportHint = nil
    GT.Util.ShowOnTop(FurysGuildToolset_Export)
    self:ShowExportPart(0)
    FurysGuildToolset_ExportTextBox:TakeFocus()
    FurysGuildToolset_ExportTextBox:SelectAll()
    GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_IS_SELECTED_PRESS_CTRL_C_TO), text)
end

-- The title, and the line under it.
local function AddTopLine(self)
    -- The version sits in the title itself, the same way in every Fury addon (LibFury).
    GT.Theme.SetTitle(FurysGuildToolset_Report, "Fury's Guild Toolset", GT.version)
    FurysGuildToolset_ReportVersion:SetText("")
    -- A top line too long for the window ends in "..." and shows in full on hover.
    self.summary:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    self.summary:SetMouseEnabled(true)
    Report.SetTip(self.summary, function()
        if self.summary:WasTruncated() then return self.summary:GetText() end
        -- A tab whose top line can be clicked says what a click does.
        local tab = self:GetTab(self.currentTab)
        return tab and Resolve(tab.summaryClickTip) or nil
    end)
    -- Optional tab.OnSummaryClicked.
    self.summary:SetHandler("OnMouseUp", function(_, button, upInside)
        if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
        local tab = self:GetTab(self.currentTab)
        if tab and tab.OnSummaryClicked then tab.OnSummaryClicked() end
    end)
end

local function SkinWindows(self)
    -- Fury Night look for every window (colors and fonts are set here, not in the XML).
    local T = GT.Theme
    T.Window(FurysGuildToolset_Report, { bg = "BG" })
    T.Window(FurysGuildToolset_Export, { bg = "BG" })
    T.KeepSize(FurysGuildToolset_Export)
    T.Window(FurysGuildToolset_EventsInput, { bg = "BG" })
    T.Window(FurysGuildToolset_AutoAlert, { bg = "BG", plain = true, font = GT.Theme.Font("$(ANTIQUE_FONT)|34|soft-shadow-thick") })
    T.Window(FurysGuildToolset_RemoveDialog, { bg = "BG", plain = true, font = T.FONT_SECTION })
    -- The small windows get the same title bar, in a smaller size.
    T.Window(FurysGuildToolset_DatePicker, { bg = "BG", small = true })
    T.Window(FurysGuildToolset_EventsMailTemplate, { bg = "BG", small = true })
    T.Window(FurysGuildToolset_EventsMailRemind, { bg = "BG", small = true })
    -- Fury Night buttons and text boxes in the windows made in XML.
    for _, name in ipairs({ "ExportPrev", "ExportNext", "ExportSelectAll", "AutoAlertOpen", "AutoAlertDismiss",
                            "EventsInputCancel", "EventsInputTemplate", "EventsInputTime",
                            "RemoveDialogMail", "RemoveDialogCancel" }) do
        T.SkinButton(_G["FurysGuildToolset_" .. name])
    end
    -- The raffle draw show makes and skins its own buttons (Raffle:ShowSetup).
    T.SkinButton(FurysGuildToolset_EventsInputOK, "main")
    T.SkinButton(FurysGuildToolset_RemoveDialogConfirm, "danger")
    T.SkinEdit(FurysGuildToolset_ExportText, FurysGuildToolset_ExportTextBox)
    T.SkinEdit(FurysGuildToolset_EventsInputText, FurysGuildToolset_EventsInputTextBox)
    T.SkinEdit(FurysGuildToolset_EventsInputLine, FurysGuildToolset_EventsInputLineBox)
    T.SkinEdit(FurysGuildToolset_RemoveDialogReason, FurysGuildToolset_RemoveDialogReasonBox)
    -- The Recruiting bar draws its own floating-panel look (Recruit:UpdateBar, T.Hud), so it is no
    -- longer skinned as a window here (removed its BG and this line then failed). Search box: lighter
    -- than the window, violet edge, bright text, so it's easy to find.
    self.search:SetDrawLayer(DL_CONTROLS)
    self.search:SetDrawLevel(1)
    self.searchBox:SetDrawLayer(DL_CONTROLS)
    self.searchBox:SetDrawLevel(2)
    FurysGuildToolset_ReportSearchClear:SetDrawLayer(DL_CONTROLS)
    FurysGuildToolset_ReportSearchClear:SetDrawLevel(3)
    FurysGuildToolset_ReportSearchClear:SetDrawLevel(6)   -- above the flat field drawn by SkinEdit
    T.SkinEdit(self.search, self.searchBox, T.VIOLET)   -- always violet, so it's easy to find
end

local function SetUpTextBoxes()
    -- The hint lines of the text windows hung under the title, which the title bar moves to the right,
    -- so long hints ran past the window's right edge. They now start at the left margin and wrap
    -- inside the window.
    for _, hint in ipairs({ FurysGuildToolset_EventsInputHint, FurysGuildToolset_ExportHint }) do
        local win = hint:GetParent()
        hint:ClearAnchors()
        hint:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 58)
        hint:SetWidth(win:GetWidth() - 32)
    end
    FurysGuildToolset_ExportTextBox:SetMaxInputChars(EXPORT_PART_CHARS + 2000)
    -- Without these the edit box drops line breaks and everything runs together.
    FurysGuildToolset_ExportTextBox:SetMultiLine(true)
    FurysGuildToolset_ExportTextBox:SetNewLineEnabled(true)
end

local function SetUpClosing(self)
    -- Registering with the scene manager makes Esc close these windows
    -- and handles the mouse cursor for us.
    SCENE_MANAGER:RegisterTopLevel(FurysGuildToolset_Report, false)
    SCENE_MANAGER:RegisterTopLevel(FurysGuildToolset_Export, false)
    FurysGuildToolset_Report:SetHandler("OnHide", function()
        GT.Theme.HideTip()
        -- No footer glow runs while the window is closed (the next draw starts it again)
        for _, button in ipairs(self.footerButtons or {}) do Glow(button, false) end
        self:LeaveTab()
        if self.panelTab then self.panelTab.SetPanelShown(false); self.panelTab = nil end
    end)
end

-- The kinds of rows in the list.
local function AddRowTypes(self)
    ZO_ScrollList_AddDataType(self.list, ROW_TYPE, "FurysGuildToolset_ReportRow", ROW_HEIGHT, function(control, data)
        GT.ThemeRow(control, "FurysGuildToolset_ReportRow")
        self:SetupRow(control, data)
    end)
    ZO_ScrollList_AddDataType(self.list, COLUMN_ROW_TYPE, "FurysGuildToolset_ReportColumnRow", COLUMN_ROW_HEIGHT, function(control, data)
        GT.ThemeRow(control, "FurysGuildToolset_ReportColumnRow")
        self:SetupColumnRow(control, data)
    end)
    for lines = 2, WRAP_MAX_LINES do
        ZO_ScrollList_AddDataType(self.list, WRAP_ROW_TYPE[lines], "FurysGuildToolset_ReportColumnRow",
            COLUMN_ROW_HEIGHT + (lines - 1) * WRAP_LINE_HEIGHT, function(control, data)
            GT.ThemeRow(control, "FurysGuildToolset_ReportColumnRow")
            self:SetupColumnRow(control, data)
        end)
    end
end

local function WarmRows(self)
    -- The rows, with the cells most lists use, are made ahead of time once you stand idle after login
    -- (LibFury.Prebuild), then handed back to the list. Report:Show finishes it first.
    local pool = ZO_ScrollList_GetDataTypeTable(self.list, COLUMN_ROW_TYPE).pool
    local warmKeys, steps = {}, {}
    for _ = 1, 24 do
        steps[#steps + 1] = function()
            local row, key = pool:AcquireObject()
            row:SetHidden(true)
            for i = 1, WARM_COLUMNS do RowCell(row, i) end
            warmKeys[#warmKeys + 1] = key
        end
    end
    steps[#steps + 1] = function()
        for _, key in ipairs(warmKeys) do pool:ReleaseObject(key) end
        warmKeys = {}
    end
    -- Made ahead only when this character opened the report in the last 7 days.
    self.finishWarm = LibFury.Prebuild(steps, "FurysGuildToolset.report")
end

local function AddHeaders(self)
    -- Column headers: clickable labels, created once and reused by every column tab.
    self.header = FurysGuildToolset_ReportHeader
    -- A header you can sort by turns white under the mouse.
    local function HeaderEnter(control)
        if control.furySortable then GT.Theme.Paint(control, GT.Theme.TEXT) end
        Report.ShowTip(control, Resolve(control.furyTip))
    end
    local function HeaderExit(control)
        if control.furyColor then GT.Theme.Paint(control, control.furyColor) end
        Report.HideTip()
    end
    local function HeaderUp(control, _, upInside)
        if upInside and control.furySortClick then control.furySortClick() end
    end
    self.headerLabels = {}
    for i = 1, MAX_COLUMNS do
        local label = LibFury.Make("FurysGuildToolset_ReportHeaderCol" .. i, self.header, "Label",
            { OnMouseEnter = HeaderEnter, OnMouseExit = HeaderExit, OnMouseUp = HeaderUp })
        label:SetFont(GT.Theme.FONT_HEADER)
        GT.Theme.Paint(label, GT.Theme.BLUE)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetMaxLineCount(1)
        label:SetMouseEnabled(true)
        label:SetHidden(true)
        self.headerLabels[i] = label
    end
end

local function SortTabs(self)
    -- Tab order: grouped by job. With seven tabs to a row, the top row is people and trade and the
    -- bottom row is the bank and the Crier. Guild first.
    local FIRST = {
        guild = 0, members = 1, inactive = 2, recruit = 3, events = 4, raffle = 5, trader = 6, sales = 7,
        bank = 8, watchlist = 11, auto = 12, log = 13, crier = 14,
    }
    for i, tab in ipairs(self.tabs) do tab.loadOrder = i end
    table.sort(self.tabs, function(a, b)
        local fa, fb = FIRST[a.id] or 100, FIRST[b.id] or 100
        if fa ~= fb then return fa < fb end
        return a.loadOrder < b.loadOrder
    end)
end

local function AddTabs(self)
    -- More than 9 tabs go on two rows, so the titles fit (the window grows by one row).
    local shownTabs = 0
    for _, tab in ipairs(self.tabs) do
        if not tab.hidden then shownTabs = shownTabs + 1 end
    end
    local rows = shownTabs > 9 and 2 or 1
    local perRow = math.ceil(shownTabs / rows)
    self.tabPerRow = perRow
    self.minHeight = MIN_HEIGHT + 32 * (rows - 1)
    local width = self:TabWidth()
    FurysGuildToolset_ReportTabs:SetHeight(32 * rows)
    GT.Theme.TabLine("FurysGuildToolset_ReportTabsLine", FurysGuildToolset_ReportTabs)
    if rows > 1 then FurysGuildToolset_Report:SetHeight(self.minHeight) end
    -- tabButtons[i] belongs to tabs[i]; a hidden tab has none.
    local previous
    local slot = 0
    for i, tab in ipairs(self.tabs) do
        if not tab.hidden then
            slot = slot + 1
            -- Fury tabs (LibFury): words with a violet line under the tab you are on.
            local button = GT.Theme.Tab("FurysGuildToolset_ReportTab" .. i, FurysGuildToolset_ReportTabs,
                { OnClicked = function() self:SelectTab(tab.id) end })
            button:SetDimensions(width, 28)
            if (slot - 1) % perRow ~= 0 then
                button:SetAnchor(TOPLEFT, previous, TOPRIGHT, 4, 0)
            else
                button:SetAnchor(TOPLEFT, FurysGuildToolset_ReportTabs, TOPLEFT, 0, 2 + 32 * math.floor((slot - 1) / perRow))
            end
            -- The tip of a tab whose feature is turned off says so.
            Report.SetTip(button, function()
                local tip = Resolve(tab.tip)
                local offText = tab.GetOffText and tab.GetOffText()
                if offText then
                    tip = (tip and (tip .. "\n") or "") .. "|c" .. GT.Theme.HEX.ORANGE .. offText .. "|r"
                end
                return tip
            end)
            self.tabButtons[i] = button
            previous = button
        end
    end
end

local function AddStartButton(self)
    -- Start here has its button in the title row, next to the version, so the tab rows keep their
    -- width. Above the title glow, like the search box. It opens the first-time walkthrough
    -- (Modules/Setup.lua) instead of a page in this window.
    do
        local start = GT.Theme.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual("FurysGuildToolset_ReportStart", FurysGuildToolset_Report,
            "ZO_DefaultButton"))
        start:SetDimensions(124, 28)
        start:SetAnchor(LEFT, FurysGuildToolset_ReportTitle, RIGHT, GT.Theme.StartOffset(FurysGuildToolset_Report), 0)
        start:SetText(GetString(SI_LIBFURY_START_HERE))
        start:SetHandler("OnClicked", function() GT:GetModule("setup"):ShowWalkthrough() end)
        Report.SetTip(start, GetString(SI_FURYSGUILDTOOLSET_A_SHORT_GUIDE_TO_GET_YOU))
        GT.Theme.KeepStart(start)
        self.startButton = start
    end
end

local function MakeResizable(self)
    -- Drag any edge or corner to resize; the size is remembered. The grips live in the shared Theme
    -- (T.Resizable), the same in every Fury addon.
    self.resize = GT.Theme.Resizable(self.control, {
        minW = MIN_WIDTH, minH = self.minHeight or MIN_HEIGHT,
        get = function() return GT.sv.windowSize end,
        save = function(w, h) GT.sv.windowSize = { w = w, h = h } end,
        moved = Report.SavePosition,
        onSize = function()
            Report:ApplyWidth()
            Report:Refresh()
        end,
    })
end

function Report:Initialize()
    -- Stealth mode turned on or off (LibFury): the open window is drawn again.
    GT.Theme.OnStealth(function() self:RefreshIfShown() end)
    self.control = FurysGuildToolset_Report
    self.footer = self.control:GetNamedChild("Footer")
    self.list = FurysGuildToolset_ReportList
    self.summary = FurysGuildToolset_ReportSummary
    self.search = FurysGuildToolset_ReportSearch
    self.searchBox = FurysGuildToolset_ReportSearchBox
    AddTopLine(self)
    SkinWindows(self)
    SetUpTextBoxes()
    SetUpClosing(self)
    AddRowTypes(self)
    WarmRows(self)
    -- Hide a row's hover text as soon as the list scrolls. Left anchored to a row that is moving
    -- (or being reused for another line), the tooltip could trip the game's
    -- "Too many anchors processed" error. Hovering the row again shows it.
    ZO_PostHookHandler(self.list.scrollbar, "OnValueChanged", function()
        GT.Theme.HideTip()
        if self.hoverRow then
            self.hoverRow:GetNamedChild("Highlight"):SetHidden(true)
            self.hoverRow = nil
        end
    end)
    AddHeaders(self)
    SortTabs(self)
    AddTabs(self)
    AddStartButton(self)
    -- The other Fury addons, one click each, in the title bar (LibFury).
    -- 352: room for the widest thing a tab puts left of the gear (the Events tab's Invite by code bar).
    GT.Theme.TitleIcons(FurysGuildToolset_Report, FurysGuildToolset_ReportSettings, self.startButton, 352)

    -- 180: room for labels like "Winners for Discord"
    self.footerButtons = List.FooterButtons(GT.Theme, { name = "FurysGuildToolset_ReportFooter",
        parent = self.footer, count = MAX_FOOTER_BUTTONS, width = 180, gap = FOOTER_GAP })

    local pos = GT.sv.window
    if pos then
        self.control:ClearAnchors()
        self.control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos.x, pos.y)
    end
    MakeResizable(self)
    self.resize:Fit()

    -- Reopen on the tab you last used.
    local first
    for _, tab in ipairs(self.tabs) do
        if not tab.hidden then first = tab.id; break end
    end
    self.currentTab = (GT.sv.lastTab and self:GetTab(GT.sv.lastTab)) and GT.sv.lastTab or first   -- an old "hoppers" falls back to first
end

function Report.SavePosition()
    local control = FurysGuildToolset_Report
    GT.sv.window = { x = control:GetLeft(), y = control:GetTop() }
end

-- The window can be resized by dragging any edge or corner. It is never smaller than it used to be
-- (1200 x 600, taller with two tab rows) and never bigger than the screen.
function Report:TabWidth()
    local perRow = self.tabPerRow or 1
    return math.min(180, math.floor((self:ContentWidth() - 4 * (perRow - 1)) / perRow))
end

-- Everything that was 1160 wide follows the window.
function Report:ApplyWidth()
    local width = self:ContentWidth()
    FurysGuildToolset_ReportTabs:SetWidth(width)
    FurysGuildToolset_ReportSummary:SetWidth(width)
    FurysGuildToolset_ReportHeader:SetWidth(width)
    self.footer:SetWidth(width)
    local tabWidth = self:TabWidth()
    for _, button in pairs(self.tabButtons) do button:SetWidth(tabWidth) end
end

-- The Bank hoppers tab is part of the Bad Guys tab (id "watchlist") now. Auto is a History category
-- and Member sales a Trader view now.
local TAB_ALIAS = { hoppers = "watchlist", auto = "log", sales = "trader" }

function Report:Show(tabId)
    if self.finishWarm then self.finishWarm() end   -- rows made ahead are handed back first
    if tabId == "auto" then
        GT.HistoryTab:ShowAuto()
    elseif tabId == "sales" then
        GT:GetModule("trader").sv.filter.view = "members"
    end
    tabId = TAB_ALIAS[tabId] or tabId
    if tabId and self:GetTab(tabId) then
        if tabId ~= self.currentTab and not self.control:IsHidden() then self:LeaveTab() end
        self.currentTab = tabId
        GT.sv.lastTab = tabId
    end
    if self.control:IsHidden() then
        self.resize:Fit()   -- the UI scale may have changed the screen size
        SCENE_MANAGER:ShowTopLevel(self.control)
    end
    self:Refresh()
    -- A new install's first open shows the Start here walkthrough on top, once.
    if GT.sv.walkthroughPending then GT:GetModule("setup"):ShowWalkthrough() end
end

function Report:Hide()
    SCENE_MANAGER:HideTopLevel(self.control)
    GT.Theme.HideTip()
end

-- Asked for by events (history, roster, bank, mail...). A catch-up or a rescan can ask hundreds of
-- times in a row, so the requests are collected and the window is redrawn once, a moment later. Your
-- own clicks call Report:Refresh, which redraws at once.
local MENU_WAIT_MS = 250

function Report:RedrawWhenMenuCloses()
    -- Nothing to do if a click redrew the window in the meantime.
    if not self.refreshPending then return end
    if not ZO_Menu:IsHidden() then
        zo_callLater(function() self:RedrawWhenMenuCloses() end, MENU_WAIT_MS)
        return
    end
    self.refreshPending = false
    self:Refresh()
end

local function TabTitle(tab)
    -- A tab whose feature is turned off has a dimmed title.
    local title = Resolve(tab.title)
    if tab.GetOffText and tab.GetOffText() then title = "|c" .. GT.Theme.HEX.MUTED .. title .. "|r" end
    return title
end

-- Writes the tab buttons: every title (all), or only the title of the tab that is open.
function Report:SetTabTitles(all)
    for i, tab in ipairs(self.tabs) do
        local button = self.tabButtons[i]
        if button then
            if all or tab.id == self.currentTab then button:SetText(TabTitle(tab)) end
            GT.Theme.TabActive(button, tab.id == self.currentTab)
        end
    end
end

function Report:RefreshIfShown()
    if not self.control or self.control:IsHidden() then return end
    if self.refreshPending then return end
    self.refreshPending = true
    zo_callLater(function() self:RedrawWhenMenuCloses() end, REFRESH_DELAY_MS)
end

-- The settings gear opens the settings of the tab you're on; tabs without settings of their own open
-- the main page.
function Report.OpenSettings()
    GT:GetModule("setup"):OpenSettingsForTab(Report.currentTab)
end

function Report.SettingsTip(control)
    Report.ShowTip(control,
        string.format(GetString(SI_FURYSGUILDTOOLSET_OPENS_SETTINGS_PAGE_FOR_THIS_TAB),
            GT:GetModule("setup"):SettingsPageForTab(Report.currentTab)))
end

function Report.OnSearchChanged(editBox)
    -- The X is always there; it's brighter while there's something to clear.
    FurysGuildToolset_ReportSearchClear:SetAlpha((editBox:GetText() or "") == "" and 0.5 or 1)
    local tab = List.Tabs.GetTab(Report, Report.currentTab)
    if not tab or not tab.searchable then return end
    local text = editBox:GetText() or ""
    if text == (tab.searchText or "") then return end
    tab.searchText = text
    if tab.OnSearchChanged then tab.OnSearchChanged(text) end
    -- Search once you pause typing, not on every letter (the History log can hold thousands of
    -- events). Emptying the box shows everything again at once.
    EVENT_MANAGER:UnregisterForUpdate(SEARCH_TIMER)
    if text == "" then
        Report:Refresh()
        return
    end
    EVENT_MANAGER:RegisterForUpdate(SEARCH_TIMER, SEARCH_DELAY_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(SEARCH_TIMER)
        Report:Refresh()
    end)
end

-- The X in the search box: empties it (the list updates through OnSearchChanged).
function Report.ClearSearch()
    Report.searchBox:SetText("")
    Report.searchBox:LoseFocus()
    Report.HideTip()
end

I.ROW_TYPE, I.COLUMN_ROW_TYPE, I.ROW_BUTTONS, I.MAX_COLUMNS = ROW_TYPE, COLUMN_ROW_TYPE, ROW_BUTTONS, MAX_COLUMNS
I.COLUMN_ROW_HEIGHT, I.WRAP_LINE_HEIGHT, I.WRAP_MAX_LINES = COLUMN_ROW_HEIGHT, WRAP_LINE_HEIGHT, WRAP_MAX_LINES
I.WRAP_ROW_TYPE, I.FOOTER_GAP, I.MAX_FOOTER_BUTTONS = WRAP_ROW_TYPE, FOOTER_GAP, MAX_FOOTER_BUTTONS
I.EXPORT_PART_CHARS, I.Glow, I.Resolve, I.RowButtonClicked = EXPORT_PART_CHARS, Glow, Resolve, RowButtonClicked
I.RowParts, I.RowCell, I.RowButton = RowParts, RowCell, RowButton
