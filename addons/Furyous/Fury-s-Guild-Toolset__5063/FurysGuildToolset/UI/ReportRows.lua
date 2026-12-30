-- The report window: one row, how wide the columns are, and sorting by a column header. See ReportWindow.lua.

local GT = FurysGuildToolset
local List = LibFury.ListWindow
local Report = GT.Report
local I = Report.inner
local ROW_BUTTONS, MAX_COLUMNS, COLUMN_ROW_HEIGHT = I.ROW_BUTTONS, I.MAX_COLUMNS, I.COLUMN_ROW_HEIGHT
local WRAP_LINE_HEIGHT, WRAP_MAX_LINES, Resolve = I.WRAP_LINE_HEIGHT, I.WRAP_MAX_LINES, I.Resolve
local RowButtonClicked, RowParts, RowCell, RowButton = I.RowButtonClicked, I.RowParts, I.RowCell, I.RowButton

local COLUMN_GAP = 8
local FADED_ALPHA = 0.6   -- rows marked faded (offline members) draw their text a bit dimmer

-- A row's buttons get the Fury Night look.
local function ShowRowAction(button, action)
    if not button.furySkin then GT.Theme.SkinButton(button) end
    if not button.furyClickHooked then
        button.furyClickHooked = true
        button:SetHandler("OnClicked", RowButtonClicked)
    end
    button.furyAction = action
    button:SetText(action.label)
    Report.SetTip(button, action.tip)
    button:SetHidden(false)
end

local function HideRowAction(button)
    button.furyAction = nil
    button.libFuryTip = nil
    button:SetHidden(true)
end

-- How dates, times and gold are shown on screen, the same in every Fury addon (LibFury): "2026-12-02
-- 15:05" becomes "Dec 2 3:05 PM" (or 15:05 with a 24-hour clock) and "12,345g" becomes the amount in
-- gold with the coin.
local MONTH_NAMES = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

local function ClockText(hour, minute)
    hour = tonumber(hour)
    if GT.Theme.Clock24() then return string.format("%02d:%s", hour, minute) end
    local shown = hour % 12
    if shown == 0 then shown = 12 end
    return shown .. ":" .. minute .. (hour < 12 and " AM" or " PM")
end

local function LongDate(year, month, day, hour, minute)
    local text = (MONTH_NAMES[tonumber(month)] or month) .. " " .. tonumber(day)
    if year ~= os.date("%Y") then text = text .. ", " .. year end
    return text .. " " .. ClockText(hour, minute)
end

local function ShortDate(before, month, day, hour, minute)
    local name = MONTH_NAMES[tonumber(month)]
    if not name then return nil end
    return before .. name .. " " .. tonumber(day) .. " " .. ClockText(hour, minute)
end

function Report.Pretty(text)
    if type(text) ~= "string" or text == "" then return text end
    text = GT.Theme.Scrub(text)   -- hidden accounts read "Hidden" in Stealth mode (LibFury)
    if text:find("%d%d%-%d%d %d%d:%d%d") then
        text = text:gsub("(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d)", LongDate)
        text = text:gsub("^(%d%d)%-(%d%d) (%d%d):(%d%d)", function(m, d, h, mi) return ShortDate("", m, d, h, mi) end)
        text = text:gsub("(|c%x%x%x%x%x%x)(%d%d)%-(%d%d) (%d%d):(%d%d)", ShortDate)
        text = text:gsub("([^%d%-])(%d%d)%-(%d%d) (%d%d):(%d%d)", ShortDate)
    end
    return text
end

-- A cell that is only a gold amount ("12,345g", colored or not) is drawn in gold with the coin.
local function PrettyCell(text)
    if type(text) ~= "string" or text == "" then return text end
    -- The amount may carry the marks of the game's language (LibFury.English reads it)
    local english = LibFury.English(text)
    if english:find("^%-?[%d,]+g$") then
        return "|c" .. GT.Theme.HEX.GOLD .. text:sub(1, -2) .. "|r " .. GT.Theme.COIN
    end
    if english:find("^|c%x%x%x%x%x%x%-?[%d,]+g|r$") then return text:sub(1, -4) .. "|r " .. GT.Theme.COIN end
    return Report.Pretty(text)
end

function Report:SetupRow(control, data)
    self:PaintRow(control, data)
    control:SetWidth(self:ContentWidth())
    local label = control:GetNamedChild("Text")
    label:SetText(Report.Pretty(data.text or ""))
    -- The text gets whatever width the buttons leave (86 px per button); rows without
    -- buttons (Members, History) get the full width.
    local buttons = data.actions and #data.actions or 0
    local extra = self:ContentWidth() - 1160
    label:SetWidth(buttons > 0 and (1144 + extra - buttons * 86) or (1140 + extra))
    for i = 1, 6 do
        local button = control:GetNamedChild("Action" .. i)
        local action = data.actions and data.actions[i]
        if action then ShowRowAction(button, action) else HideRowAction(button) end
    end
end

-- The columns share out their room by what they hold: a column too narrow for its text borrows room
-- another column can spare, so the window keeps its width. Only FIT_ROWS rows are measured.
local FIT_ROWS = 400
local LooksNumeric, PlainWidth = List.LooksNumeric, List.PlainWidth

-- In a window wider than the old 1200, the extra room is shared out over the columns in proportion to
-- their widths (icon columns keep theirs).
function Report:SpreadColumns(columns)
    local extra = self:ContentWidth() - 1160
    if extra <= 0 then return columns end
    local total = 0
    for _, column in ipairs(columns) do
        if column.head == nil and column.width >= 48 then total = total + column.width end
    end
    if total == 0 then return columns end
    local spread = {}
    for i, column in ipairs(columns) do
        local copy = {}
        for k, v in pairs(column) do copy[k] = v end
        if column.head == nil and column.width >= 48 then
            copy.width = column.width + zo_floor(extra * column.width / total)
        end
        spread[i] = copy
    end
    return spread
end

function Report:FitColumns(rows, columns, right)
    if not self.measure then
        self.measure = WINDOW_MANAGER:CreateControl("FurysGuildToolset_ReportMeasure", FurysGuildToolset_Report, CT_LABEL)
        self.measure:SetHidden(true)
    end
    if not self.measureHead then
        self.measureHead = WINDOW_MANAGER:CreateControl("FurysGuildToolset_ReportMeasureHead", FurysGuildToolset_Report, CT_LABEL)
        self.measureHead:SetFont(GT.Theme.FONT_HEADER)
        self.measureHead:SetHidden(true)
    end
    self.measure:SetFont(GT.Theme.Font(LibFury.FONT_18))
    -- head = what the heading needs; a column always grows to it when another can spare the room.
    -- A column marked whole grows to its longest text too, like a column of numbers.
    local need, fixed, grows, head = {}, {}, {}, {}
    for i, column in ipairs(columns) do
        fixed[i] = column.head ~= nil or column.width < 48
        grows[i] = true
        -- the heading needs room for the sort arrow too
        need[i] = column.head and 0 or (PlainWidth(self.measureHead, column.title or "") + 20)
        head[i] = need[i]
    end
    -- A text seen before in this list is not measured again
    local widthOf, numeric = {}, {}
    local function Measure(i, cell)
        local width = widthOf[cell]
        if not width then
            width = PlainWidth(self.measure, PrettyCell(cell)) + 8
            widthOf[cell], numeric[cell] = width, LooksNumeric(cell)
        end
        if not numeric[cell] then grows[i] = false end
        if width > need[i] then need[i] = width end
    end
    for r, row in ipairs(rows) do
        if r > FIT_ROWS then break end
        for i in ipairs(row.cells and columns or {}) do
            local cell = row.cells[i]
            if cell and cell ~= "" and cell ~= "-" then Measure(i, cell) end
        end
    end
    -- short = what the columns that grow are missing. spare = room columns have left over. tight = room a text
    -- column that is cut already (its cells show in full on hover) can still give so that headings fit: up to a
    -- quarter of it, never below its own heading.
    local short, spare, tight = 0, 0, 0
    local want, lend, last = {}, {}, {}
    for i, column in ipairs(columns) do
        local room = column.width - ((right and right[i]) and 10 or 0)
        want[i], lend[i], last[i] = 0, 0, 0
        if not fixed[i] then
            local goal = (grows[i] or column.whole) and need[i] or head[i]
            if goal > room then
                want[i] = goal - room
            elseif need[i] <= room then
                lend[i] = room - need[i]
            else
                last[i] = math.max(0, room - math.max(head[i], math.floor(room * 0.75)))
            end
            short, spare, tight = short + want[i], spare + lend[i], tight + last[i]
        end
    end
    if short == 0 or spare + tight == 0 then return columns end
    local give = zo_min(short, spare + tight)
    local easy = zo_min(give, spare)
    local hard = give - easy
    local fitted = {}
    for i, column in ipairs(columns) do
        local copy = {}
        for k, v in pairs(column) do copy[k] = v end
        if want[i] > 0 then
            copy.width = column.width + math.floor(want[i] * give / short)
        elseif lend[i] > 0 then
            copy.width = column.width - math.floor(lend[i] * easy / spare)
        elseif last[i] > 0 and hard > 0 then
            copy.width = column.width - math.floor(last[i] * hard / tight)
        end
        fitted[i] = copy
    end
    return fitted
end

-- How many lines a row of a wrapRows tab needs: its widest cell against its column width, measured
-- with a hidden label in the rows' font (colour codes left out).
function Report:CountLines(row, columns)
    if not self.measure then
        self.measure = WINDOW_MANAGER:CreateControl("FurysGuildToolset_ReportMeasure", FurysGuildToolset_Report, CT_LABEL)
        self.measure:SetFont(GT.Theme.Font(LibFury.FONT_18))
        self.measure:SetHidden(true)
    end
    local lines = 1
    for i, column in ipairs(columns) do
        local text = row.cells and row.cells[i]
        if text and text ~= "" then
            local plain = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
            -- Words wrap whole, so a line holds a bit less than the full column width.
            local needed = math.ceil(self.measure:GetStringWidth(plain) / GetUIGlobalScale() / (column.width * 0.9))
            if needed > lines then lines = needed end
        end
    end
    return zo_min(lines, WRAP_MAX_LINES)
end

-- Lays the column labels out left to right using the widths in data.columns.
function Report:SetupColumnRow(control, data)
    self:PaintRow(control, data)
    control:SetWidth(self:ContentWidth())
    -- Rows of a wrapRows tab can be several lines high (data.furyLines).
    local height = COLUMN_ROW_HEIGHT + ((data.furyLines or 1) - 1) * WRAP_LINE_HEIGHT
    control:SetHeight(height)
    local cells, buttons = RowParts(control)
    local x = 6
    for i = 1, MAX_COLUMNS do
        local column = data.columns[i]
        local label = column and RowCell(control, i) or cells[i]
        if column then
            label:ClearAnchors()
            label:SetAnchor(LEFT, control, LEFT, x, 0)
            local right = data.furyRight and data.furyRight[i]
            label:SetDimensions(right and (column.width - 10) or column.width, height)
            label:SetHorizontalAlignment(right and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
            local cell = PrettyCell(data.cells[i] or "")
            -- A picked row has a ticked box in front of its first wide column (not color alone).
            if data.furySelected and i == data.furyTickColumn then cell = GT.Theme.SELECT_ON .. cell end
            label:SetText(cell)
            label:SetAlpha(data.faded and FADED_ALPHA or 1)
            label:SetHidden(false)
            x = x + column.width + COLUMN_GAP
        elseif label then
            label:SetHidden(true)
        end
    end
    -- Buttons fill from the right: with three actions, Action2..Action4 are used.
    local actions = data.actions or {}
    local offset = ROW_BUTTONS - #actions
    for i = 1, ROW_BUTTONS do
        local action = actions[i - offset]
        if action then
            ShowRowAction(RowButton(control, i), action)
        elseif buttons[i] then
            HideRowAction(buttons[i])
        end
    end
end

-- The game's own sort arrows, in the header's color.
local SORT_DOWN = " |t14:14:EsoUI/Art/Miscellaneous/list_sortDown.dds:inheritcolor|t"
local SORT_UP = " |t14:14:EsoUI/Art/Miscellaneous/list_sortUp.dds:inheritcolor|t"

-- Every list with column headers can be sorted by any column.
local function CellKey(text)
    text = tostring(text or "")
    text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|t[^|]*|t", "")
    text = zo_strtrim(text)
    if text == "" then return 2, "" end
    if text:find("^%d%d%d%d%-%d%d%-%d%d") then return 1, text end
    local month = text:match("^(%d%d)%-%d%d %d")
    if month then
        -- "12-02 15:16" has no year: a month later than next month was last year.
        local nowMonth = tonumber(os.date("%m"))
        return 1, ((tonumber(month) > nowMonth + 1) and "0" or "1") .. text
    end
    local number, suffix = LibFury.English(text):gsub(",", ""):match("^[#]?(%-?%d+%.?%d*)([kM]?)")
    if number then return 0, tonumber(number) * (suffix == "M" and 1000000 or suffix == "k" and 1000 or 1) end
    return 1, zo_strlower(text)
end

local function SortRows(rows, index, descending)
    local keyed = {}
    for i, row in ipairs(rows) do
        local kind, key = CellKey(row.cells[index])
        -- A row can give a column its own sort value (a time for "3.5h ago", a level for WARN / DEMOTE
        -- / KICK) in row.sortKeys[column].
        local own = row.sortKeys and row.sortKeys[index]
        if own ~= nil and kind ~= 2 then kind, key = (type(own) == "number") and 0 or 1, own end
        keyed[i] = { row = row, kind = kind, key = key, at = i }
    end
    table.sort(keyed, function(a, b)
        -- Rows marked onTop stay above the rest, sorted among themselves.
        local topA, topB = a.row.onTop == true, b.row.onTop == true
        if topA ~= topB then return topA end
        -- Empty cells always go last, whichever way the column is sorted.
        if (a.kind == 2) ~= (b.kind == 2) then return b.kind == 2 end
        if a.kind ~= b.kind then
            if descending then return a.kind > b.kind end
            return a.kind < b.kind
        end
        if a.key == b.key then return a.at < b.at end
        if descending then return a.key > b.key end
        return a.key < b.key
    end)
    -- A list of its own: the tab's rows stay in the tab's order.
    local sorted = {}
    for i, entry in ipairs(keyed) do sorted[i] = entry.row end
    return sorted
end

function Report:LayoutHeader(tab, columns, right, canSort)
    local function Refresh() self:Refresh() end
    local x = 6
    for i, label in ipairs(self.headerLabels) do
        local column = columns and columns[i]
        if column then
            -- The column the list is sorted by is violet with an arrow; the others stay blue.
            local sorted, down, clickable, Click = List.HeaderSort(tab, column, i, canSort, Refresh)
            local arrow = sorted and (down and SORT_DOWN or SORT_UP) or ""
            local alignRight = right and right[i]
            label.furyColor = sorted and GT.Theme.VIOLET or GT.Theme.BLUE
            label.furySortable = clickable
            GT.Theme.Paint(label, label.furyColor)
            label:ClearAnchors()
            label:SetAnchor(LEFT, self.header, LEFT, x, 0)
            label:SetDimensions(alignRight and (column.width - 10) or column.width, 24)
            label:SetHorizontalAlignment(alignRight and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
            -- A narrow icon column has an icon for a heading; sorted, the arrow takes its place.
            if column.head then
                label:SetText(sorted and zo_strtrim(arrow) or column.head)
            else
                label:SetText(column.title .. arrow)
            end
            label.furySortClick = Click
            local sortTip = clickable
                and string.format(GetString(SI_FURYSGUILDTOOLSET_CLICK_TO_SORT_BY_COLUMN), GT.Util.Lower(column.title)) or nil
            label.furyTip = column.tip and (sortTip and (column.tip .. "\n" .. sortTip) or column.tip) or sortTip
            label:SetHidden(false)
            x = x + column.width + COLUMN_GAP
        else
            label:SetHidden(true)
        end
    end
end

function Report.OnRowMouseEnter(control)
    control:GetNamedChild("Highlight"):SetHidden(false)
    Report.hoverRow = control
    GT.Theme.HideTip()
    local data = ZO_ScrollList_GetData(control)
    local tip = data and Resolve(data.tooltip)
    if tip then
        -- Anchored to the list (which never moves) at the row's current height, not to the
        -- row itself: rows move and get reused while the list scrolls, and a tooltip tied
        -- to one could trip the game's "Too many anchors processed" error.
        local list = Report.list
        GT.Theme.ShowTipAt(nil, Report.Pretty(tip), BOTTOM, list, TOP, 0, control:GetTop() - list:GetTop() - 4)
    elseif data and data.cells then
        -- A row with no tip of its own shows, in full, the cells that end in "...".
        local cut = {}
        for i = 1, MAX_COLUMNS do
            local label = control.furyCells and control.furyCells[i]
            if label and not label:IsHidden() and label:WasTruncated() then
                cut[#cut + 1] = "|c" .. GT.Theme.HEX.BLUE .. data.columns[i].title .. ":|r " .. label:GetText()
            end
        end
        if #cut > 0 then
            GT.Theme.ShowTipAt(nil, table.concat(cut, "\n"), BOTTOM, Report.list, TOP, 0, control:GetTop() - Report.list:GetTop() - 4)
        end
    elseif data and data.text then
        -- A line of text too long for the window shows in full.
        local label = control:GetNamedChild("Text")
        if label and label:WasTruncated() then
            GT.Theme.ShowTipAt(nil, label:GetText(), BOTTOM, Report.list, TOP, 0, control:GetTop() - Report.list:GetTop() - 4)
        end
    end
end

-- Rows can offer a right-click menu with data.OnRightClick(control). A row can also set
-- OnClick = function(control) end for a left click (the switches on the Start here page); whatever it does is in that row's right-click
-- menu too.
function Report.OnRowMouseUp(control, button, upInside)
    if not upInside then return end
    if button == MOUSE_BUTTON_INDEX_LEFT then
        local data = ZO_ScrollList_GetData(control)
        -- Ctrl-click and Shift-click pick rows on a tab with selectable = true.
        local tab = List.Tabs.GetTab(Report, Report.currentTab)
        if data and data.key and tab and tab.selectable and tab.selection
            and tab.selection:Click(data.key, Report.selOrder) then
            GT.Theme.HideTip()
            Report:Refresh()
            return
        end
        if data and data.OnClick then
            GT.Theme.HideTip()
            data.OnClick(control)
        end
        return
    end
    if button ~= MOUSE_BUTTON_INDEX_RIGHT then return end
    local data = ZO_ScrollList_GetData(control)
    if data and data.OnRightClick then
        GT.Theme.HideTip()
        Report.selectedData = data
        ZO_ScrollList_RefreshVisible(Report.list)
        data.OnRightClick(control)
    end
end

function Report.OnRowMouseExit(control)
    control:GetNamedChild("Highlight"):SetHidden(true)
    if Report.hoverRow == control then Report.hoverRow = nil end
    GT.Theme.HideTip()
end

I.SortRows = SortRows
