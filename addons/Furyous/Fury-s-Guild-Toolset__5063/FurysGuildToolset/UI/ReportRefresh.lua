-- The report window: a redraw of the tab you are on, its bottom buttons and picked rows. See ReportWindow.lua.

local GT = FurysGuildToolset
local Report = GT.Report
local I = Report.inner
local ROW_TYPE, COLUMN_ROW_TYPE, WRAP_ROW_TYPE, FOOTER_GAP = I.ROW_TYPE, I.COLUMN_ROW_TYPE, I.WRAP_ROW_TYPE, I.FOOTER_GAP
local MAX_FOOTER_BUTTONS, Glow, Resolve, SortRows = I.MAX_FOOTER_BUTTONS, I.Glow, I.Resolve, I.SortRows

local TITLES_EVERY_MS = 2000   -- the other tabs' titles are worked out this often at most

-- True for a cell that is a number: "12", "1,234", "12,345g", "45%", "1.2M", "-3".
local function IsNumberCell(text)
    local plain = LibFury.English(tostring(text)):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    return plain:find("^%s*[%-%+]?%d[%d,%.]*[gkM%%]?%s*$") ~= nil
end

-- Which columns hold only numbers: those are drawn right-aligned, so the digits line up.
-- Whether a column holds numbers only, and at least one.
local function NumbersOnly(rows, i)
    local seen = false
    for _, row in ipairs(rows) do
        local cell = row.cells and row.cells[i]
        local filled = cell and cell ~= "" and cell ~= "-"
        if filled and not IsNumberCell(cell) then return false end
        if filled then seen = true end
    end
    return seen
end

local function NumberColumns(rows, columns)
    local right = {}
    for i = 1, #columns do right[i] = NumbersOnly(rows, i) end
    return right
end

local function CanSortRows(tab, rows, columns)
    if not columns or tab.wrapRows or tab.noSort or #rows < 2 then return false end
    for _, row in ipairs(rows) do
        if not row.cells or row.noLine then return false end
    end
    return true
end

-- A tab can have OnLeave: called when you switch to another tab or close the window while it is shown.
function Report:LeaveTab()
    local tab = self:GetTab(self.currentTab)
    if tab and tab.OnLeave then tab.OnLeave() end
end

function Report:SelectTab(id)
    if id ~= self.currentTab and not self.control:IsHidden() then self:LeaveTab() end
    self.currentTab = id
    GT.sv.lastTab = id
    self.selectedData = nil
    self:Refresh()
end

-- Footer button shown on a tab whose feature is turned off. It opens that feature's settings page (the
-- game's settings menu can open a page, not one box on it).
local function SetUpButton(tabId)
    local setup = GT:GetModule("setup")
    return { label = GetString(SI_FURYSGUILDTOOLSET_SET_UP), width = 110,
        tip = function() return string.format(GetString(SI_FURYSGUILDTOOLSET_OPENS_SETTINGS_PAGE_WHERE_YOU_TURN),
            setup:SettingsPageForTab(tabId)) end,
        fn = function() setup:OpenSettingsForTab(tabId) end }
end

local function RefreshTitles(self)
    -- The tab you are on always gets its title; the others at most every 2 seconds, and once more 2
    -- seconds after the last redraw so no count stays old.
    local allTitles = self.titlesTab ~= self.currentTab or not self.titlesAt
        or self.frameTime - self.titlesAt >= TITLES_EVERY_MS
    if allTitles then
        self.titlesTab, self.titlesAt = self.currentTab, self.frameTime
    elseif not self.titlesLater then
        self.titlesLater = true
        zo_callLater(function()
            self.titlesLater = false
            if not self.control or self.control:IsHidden() then return end
            self.frame = {}
            self.frameTime = GetFrameTimeMilliseconds()
            self.titlesTab, self.titlesAt = self.currentTab, self.frameTime
            self:SetTabTitles(true)
        end, TITLES_EVERY_MS)
    end
    self:SetTabTitles(allTitles)
end

local function SwitchPanel(self, tab, page)
    -- A tab can show its own panel (the Crier menu) instead of the row list.
    if self.panelTab and self.panelTab ~= tab then
        self.panelTab.SetPanelShown(false)
        self.panelTab = nil
    end
    local usesPanel = tab.SetPanelShown and tab.SetPanelShown(true, self.list) or false
    if usesPanel then self.panelTab = tab end
    self.list:SetHidden(usesPanel)

    page.usesPanel = usesPanel
end

local function PlaceSubBar(self, tab, page)
    -- A tab can have a bar of its own. It sits just above the footer buttons, and the list ends above
    -- it.
    local subBar
    for _, other in ipairs(self.tabs) do
        if other.subBar then
            local bar = Resolve(other.subBar)
            if other == tab then subBar = bar else bar:SetHidden(true) end
        end
    end
    page.listBottom = -56
    if subBar then
        subBar:ClearAnchors()
        subBar:SetAnchor(BOTTOMLEFT, self.footer, TOPLEFT, 0, -4)
        subBar:SetWidth(self:ContentWidth())   -- follows the window
        subBar:SetHidden(false)
        if tab.UpdateSubBar then tab.UpdateSubBar() end
        page.listBottom = page.listBottom - subBar:GetHeight() - 4
    end
end

-- The line over the list.
local function SetTopLine(self, tab, offText, isEmpty, page)
    local summary, hints = tab.GetSummary and tab.GetSummary() or "", ""
    for _, row in ipairs(page.rows) do
        if row.OnRightClick and not tab.noMenuHint then
            hints = Report.MENU_HINT
            break
        end
    end
    if tab.selectable and #page.rows > 0 then
        hints = (hints ~= "" and (hints .. "  ") or "") .. GetString(SI_FURYSGUILDTOOLSET_CTRL_CLICK_OR_SHIFT_CLICK_PICKS)
    end
    if hints ~= "" then
        -- The hints go on a line of their own when the line would be cut short (pixels to UI units).
        local one = summary ~= "" and (summary .. "  " .. hints) or hints
        local wide = self.summary:GetStringWidth(GT.Theme.Scrub(one)) / GetUIGlobalScale() > self.summary:GetWidth()
        summary = (wide and summary ~= "" and not summary:find("\n")) and (summary .. "\n" .. hints) or one
    end
    if offText then
        summary = "|c" .. GT.Theme.HEX.ORANGE .. offText .. "|r" .. (summary ~= "" and ("  " .. summary) or "")
    elseif isEmpty then
        summary = (summary ~= "" and (summary .. "  ") or "")
            .. (Resolve(tab.emptyText) or GetString(SI_FURYSGUILDTOOLSET_NOTHING_TO_REVIEW))
    end
    self.summary:SetText(GT.Theme.Scrub(summary))
    -- The top line can be several lines (Bank tab: one per guild, then limits).
    local _, breaks = summary:gsub("\n", "")
    self.summary:SetHeight(20 * (breaks + 1))
end

local function ShowAbout(tab, offText, isEmpty, page)
    -- A tab with nothing to list says what it is for instead of staying blank.
    if isEmpty and tab.about then
        page.columns = nil
        -- A tab can put its own title and lines here (the Raffle tab shows the raffle).
        page.rows = { { text = "|c" .. GT.Theme.HEX.BLUE
            .. (Resolve(tab.aboutTitle) or GetString(SI_FURYSGUILDTOOLSET_WHAT_THIS_TAB_IS_FOR)) .. "|r" } }
        for _, line in ipairs(Resolve(tab.about)) do page.rows[#page.rows + 1] = { text = "|c" .. GT.Theme.HEX.SUB .. line .. "|r" } end
        if offText then
            page.rows[#page.rows + 1] = { text = GetString(SI_FURYSGUILDTOOLSET_IT_ISN_T_RUNNING_YET_CLICK) }
        end
    end
end

-- Where the list sits, its order and its columns.
local function PlaceList(self, tab, page)
    self.header:SetHidden(page.columns == nil)
    self.list:ClearAnchors()
    self.list:SetAnchor(TOPLEFT, page.columns and self.header or self.summary, BOTTOMLEFT, 0, page.columns and 2 or 6)
    self.list:SetAnchor(BOTTOMRIGHT, self.control, BOTTOMRIGHT, -16, page.listBottom)
    local canSort = CanSortRows(tab, page.rows, page.columns)
    if canSort and tab.furySort and page.columns[tab.furySort.index] then
        page.rows = SortRows(page.rows, tab.furySort.index, tab.furySort.desc)
    end
    local right = page.columns and NumberColumns(page.rows, page.columns) or nil
    if page.columns then page.columns = self:SpreadColumns(page.columns) end
    if page.columns and not tab.wrapRows then
        page.columns = self:FitColumns(page.rows, page.columns, right)
    end
    if page.columns then self:LayoutHeader(tab, page.columns, right, canSort) end

    page.right = right
end

local function MarkPicked(self, tab, page)
    -- Rows picked with Ctrl-click / Shift-click (tab.selectable, row.key, row.sel).
    self.selOrder = {}
    page.picked = 0
    if tab.selectable and page.columns then
        tab.selection = tab.selection or GT.Theme.Selection()
        tab.selInfo = tab.selInfo or {}
        local tick = 1
        for i, column in ipairs(page.columns) do
            if column.width >= 100 then tick = i break end
        end
        for _, row in ipairs(page.rows) do
            if row.key then
                self.selOrder[#self.selOrder + 1] = row.key
                row.furySelected = tab.selection:Has(row.key)
                row.furyTickColumn = tick
            end
            if row.key and row.furySelected then tab.selInfo[row.key] = row.sel or true end
        end
        for key in pairs(tab.selInfo) do
            if not tab.selection:Has(key) then tab.selInfo[key] = nil end
        end
        page.picked = tab.selection:Count()
    end
end

-- The rows, handed to the game's list.
local function FillList(self, tab, dataList, page)
    local right = page.right

    for i, row in ipairs(page.rows) do
        row.furyStripe = (i % 2 == 0)
        if page.columns then
            row.columns = page.columns
            row.furyRight = right
            row.furyLines = tab.wrapRows and self:CountLines(row, page.columns) or 1
            local rowType = row.furyLines > 1 and WRAP_ROW_TYPE[row.furyLines] or COLUMN_ROW_TYPE
            dataList[#dataList + 1] = ZO_ScrollList_CreateDataEntry(rowType, row)
        else
            dataList[#dataList + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, row)
        end
    end
    ZO_ScrollList_Commit(self.list)
end

-- The search box, the section buttons and the top bar.
local function PlaceTop(self, tab)
    self.search:SetHidden(not tab.searchable)
    if tab.searchable and self.searchBox:GetText() ~= (tab.searchText or "") then
        self.searchBox:SetText(tab.searchText or "")
    end
    -- A tab can have section buttons under the tabs (Communications: Saved messages / Guild mail); the
    -- summary line moves down under them.
    local section
    for _, other in ipairs(self.tabs) do
        local bar = other.sectionBar and Resolve(other.sectionBar)
        if bar then
            if other == tab then section = bar else bar:SetHidden(true) end
        end
    end
    self.summary:ClearAnchors()
    if section then
        section:ClearAnchors()
        section:SetAnchor(TOPLEFT, FurysGuildToolset_ReportTabs, BOTTOMLEFT, 0, 8)
        section:SetHidden(false)
        self.summary:SetAnchor(TOPLEFT, section, BOTTOMLEFT, 0, 8)
        if tab.UpdateSectionBar then tab.UpdateSectionBar() end
    else
        self.summary:SetAnchor(TOPLEFT, FurysGuildToolset_ReportTabs, BOTTOMLEFT, 0, 6)
    end
    for _, other in ipairs(self.tabs) do
        local bar = Resolve(other.topBar)
        if bar then bar:SetHidden(other ~= tab) end
    end
    if tab.UpdateTopBar then tab.UpdateTopBar() end
end

-- Which buttons the bottom row gets, and how many of them are drop-downs.
local function FooterActions(self, tab, offText, page)
    local footer = {}
    -- While the feature is off, Set up comes first. Export / copy always keeps its place, so a tab
    -- with a full row of its own buttons loses its last one instead.
    local own = Resolve(tab.footer) or {}
    for _, action in ipairs(own) do
        if action.filter and #footer < MAX_FOOTER_BUTTONS - 1 then footer[#footer + 1] = action end
    end
    local filters = #footer
    if offText then footer[#footer + 1] = SetUpButton(tab.id) end
    if page.picked > 0 then footer[#footer + 1] = Report.SelectionButton(tab, page.picked) end
    for _, action in ipairs(own) do
        if not action.filter and #footer < MAX_FOOTER_BUTTONS - 1 then footer[#footer + 1] = action end
    end
    if not tab.noExport then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_EXPORT_COPY),
            tip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_THIS_TAB_AS_COMMA_SEPARATED),
            fn = function() self:ShowExport(self:GetExportLines(tab)) end }
    end

    page.footer, page.filters = footer, filters
end

-- The width of a button's text at its normal size. The button may still have the width of the tab before, which
-- shrinks or cuts the text it shows.
local function FullTextWidth(button)
    local label = button:GetLabelControl()
    if not label then return 0 end
    local skin = button.furySkin
    if skin then button:SetFont(skin.style.font or GT.Theme.FONT_BODY) end
    return GT.Theme.TextWidth(label, label:GetText())
end

local function FitFooter(self, page)
    local footer = page.footer

    -- The row always fits the window. When the buttons' widths add up to more than the window has room
    -- for, each button shrinks to its label (plus padding), and if that's still too wide, all of them
    -- shrink evenly.
    local widths, snugs, total = {}, {}, 0
    for i, action in ipairs(footer) do
        local button = self.footerButtons[i]
        -- Action.main draws it as a main (light violet) button, e.g. Anniversaries.
        GT.Theme.SkinButton(button, action.main and "main" or nil)
        button:SetText(Report.FooterText(action))
        snugs[i] = math.max(80, FullTextWidth(button) + 28)
        widths[i] = math.max(action.width or 180, snugs[i])
        total = total + widths[i]
    end
    local room = self.control:GetWidth() - 32 - FOOTER_GAP * math.max(0, #footer - 1)
    if room > 0 and total > room then
        total = 0
        for i in ipairs(footer) do
            widths[i] = snugs[i]
            total = total + widths[i]
        end
        if total > room then
            for i in ipairs(widths) do widths[i] = math.floor(widths[i] * room / total) end
        end
    end

    page.widths = widths
end

local function PlaceFooter(self, page)
    local footer, filters, widths = page.footer, page.filters, page.widths

    for i, button in ipairs(self.footerButtons) do
        local action = footer[i]
        -- A tab with drop-downs puts its actions on the right; one without keeps them in a row
        -- from the left, as before.
        button:ClearAnchors()
        if i == 1 then
            button:SetAnchor(LEFT, self.footer, LEFT, 0, 0)
        elseif filters == 0 or i <= filters or not action then
            button:SetAnchor(LEFT, self.footerButtons[i - 1], RIGHT, FOOTER_GAP, 0)
        elseif i == #footer then
            button:SetAnchor(RIGHT, self.footer, RIGHT, 0, 0)
        end
        if action then
            button:SetText(Report.FooterText(action))
            button:SetWidth(widths[i])
            button.furyOn.OnClicked = function(control) action.fn(control) end
            Report.SetTip(button, action.tip)
            button:SetHidden(false)
        else
            button:SetHidden(true)
        end
        Glow(button, action and action.glow)
    end
    if filters > 0 then
        for i = #footer - 1, filters + 1, -1 do
            self.footerButtons[i]:SetAnchor(RIGHT, self.footerButtons[i + 1], LEFT, -FOOTER_GAP, 0)
        end
    end
end

function Report:Refresh()
    local page = {}   -- what this redraw works out
    if not self.control or self.control:IsHidden() then return end
    -- See the row warm-up above. Only once the window shows, so a refresh while it is closed no longer
    -- builds every warm-up row in one frame.
    if self.finishWarm then self.finishWarm() end
    self.refreshPending = false
    -- Lists built during this redraw are shared through Report:Cached.
    self.frame = {}
    self.frameTime = GetFrameTimeMilliseconds()
    RefreshTitles(self)

    local tab = self:GetTab(self.currentTab)
    if not tab then return end
    SwitchPanel(self, tab, page)
    PlaceSubBar(self, tab, page)

    page.rows = page.usesPanel and {} or (tab.GetRows() or {})
    if tab.searchable == "rows" then page.rows = Report.SearchRows(page.rows, tab.searchText) end
    page.columns = (not page.usesPanel) and Resolve(tab.columns) or nil
    local offText = tab.GetOffText and tab.GetOffText()
    local isEmpty = #page.rows == 0 and not page.usesPanel
    SetTopLine(self, tab, offText, isEmpty, page)
    ShowAbout(tab, offText, isEmpty, page)
    PlaceList(self, tab, page)
    -- An empty tab with nothing to explain shows the glyph and a line, not a blank page.
    if not self.empty then self.empty = GT.Theme.EmptyState("FurysGuildToolset_ReportEmpty", self.list) end
    GT.Theme.ShowEmpty(self.empty, (isEmpty and not tab.about)
        and (offText or Resolve(tab.emptyText) or GetString(SI_FURYSGUILDTOOLSET_NOTHING_TO_REVIEW)) or nil)
    ZO_ScrollList_Clear(self.list)
    local dataList = ZO_ScrollList_GetDataList(self.list)
    MarkPicked(self, tab, page)
    FillList(self, tab, dataList, page)
    PlaceTop(self, tab)
    FooterActions(self, tab, offText, page)
    FitFooter(self, page)
    PlaceFooter(self, page)
end

-- The "3 selected" button, shown while rows are picked. Its menu holds what the tab can do to all of
-- them at once (tab.GetBulkItems(list), list = each picked row's sel) and Clear selection. Every bulk
-- action asks first.
function Report.SelectionButton(tab, count)
    return { label = string.format(GetString(SI_FURYSGUILDTOOLSET_SELECTED), count), menu = true, main = true,
        tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_YOU_CAN_DO_TO_EVERY),
        fn = function(button)
            local list = {}
            for _, key in ipairs(tab.selection:List()) do
                if tab.selInfo[key] ~= nil then list[#list + 1] = tab.selInfo[key] end
            end
            ClearMenu()
            for _, item in ipairs(tab.GetBulkItems and tab.GetBulkItems(list) or {}) do
                if item.divider then AddCustomMenuItem("-") end
                if item.submenu then
                    AddCustomSubMenuItem(item.label, item.submenu)
                else
                    AddCustomMenuItem(item.label, function() item.fn(list) end)
                end
            end
            AddCustomMenuItem("-")
            AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_CLEAR_SELECTION), function() Report:ClearSelection(tab) end)
            ShowMenu(button)
        end }
end

function Report:ClearSelection(tab)
    tab = tab or self:GetTab(self.currentTab)
    if tab and tab.selection then
        tab.selection:Clear()
        tab.selInfo = {}
    end
    self:RefreshIfShown()
end

-- Runs a roster action on several people, one at a time. each(entry) does one and returns true when it
-- was done; the tab is told how many at the end. 1.5 s apart, so the game's limit on roster changes is
-- respected.
Report.BULK_GAP_MS = 1500
function Report:RunBulk(tab, what, list, each)
    if self.bulkJob and not self.bulkJob.finished then
        GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_STILL_WORKING_ON_THE_LAST_BATCH))
        return
    end
    if #list == 0 then return end
    local done = 0
    local job
    job = GT.Theme.Paced(list, function(entry, index, count)
        if each(entry) then done = done + 1 end
        if count > 3 and index < count and index % 5 == 0 then
            GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_OF), what, index, count)
        end
    end, Report.BULK_GAP_MS, function(count)
        job.finished = true
        GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_OF_DONE_2), what, done, count)
        Report:ClearSelection(tab)
    end)
    self.bulkJob = job
end

-- "@a, @b, @c and 4 more" for a confirm window.
function Report.NameList(list, most)
    most = most or 12
    local names = {}
    for i, entry in ipairs(list) do
        if i > most then break end
        names[#names + 1] = entry.name
    end
    local text = table.concat(names, ", ")
    if #list > most then
        text = string.format(GetString(SI_FURYSGUILDTOOLSET_NAMES_AND_N_MORE), text, #list - most)
    end
    return text
end

-- Copy names: one per line, for every tab with picked rows.
function Report.CopyNamesItem(list)
    return { label = string.format(GetString(SI_FURYSGUILDTOOLSET_COPY_NAMES), #list), fn = function()
        local names = {}
        for _, entry in ipairs(list) do names[#names + 1] = entry.name end
        Report:ShowTextParts({ table.concat(names, "\n") }, GetString(SI_FURYSGUILDTOOLSET_NAMES),
            GetString(SI_FURYSGUILDTOOLSET_ONE_NAME_PER_LINE_PRESS_SELECT))
    end }
end

-- A footer button's text: drop-downs and menu buttons end in the arrow.
function Report.FooterText(action)
    if action.filter or action.menu then return action.label .. Report.ARROW end
    return action.label
end
