-- Fury's Addon Checker: the Errors view. What the error catcher (Errors.lua) kept: one row per different error, with
-- the addon, file and line it came from and how often it came. The detail pane shows the error and its stack.

local C = FurysQualityOfLifeChecker
local S = C.S

local NAME = "FurysQualityOfLifeChecker_WindowErrors"
local PAD = C.PAD
local ROW_H = 26
local HEAD_Y = 136
local DETAIL_H = 210
local MAX_ROWS = 100

local win, list, header, emptyOff, emptyOn
local drops, buttons, detail, heads = {}, {}, {}, {}
local search, counts, state, switch
local shownRows, chosen = {}, nil

-- The columns; the last one takes the room that is left.
local COLS = {
    { id = "addon", w = 170 },
    { id = "file", w = 190 },
    { id = "line", w = 56, num = true },
    { id = "n", w = 64, num = true },
    { id = "last", w = 140 },
    { id = "message" },
}
local COL_TITLES = { addon = "COL_ADDON", file = "COL_FILE", line = "COL_LINE", n = "COL_TIMES", last = "COL_LAST",
                     message = "COL_ERROR" }

-- Text from an error is shown as written: a single | would start a color or a picture in a label.
local function Shown(text) return (string.gsub(text, "|", "||")) end

-- One row per kept error. The Error column leaves out the place at the start: the columns before it show that.
local function MakeRows()
    local rows = {}
    for _, e in ipairs(C.Errors()) do
        rows[#rows + 1] = { e = e, addon = e.addon ~= "" and e.addon or S.ERR_NO_ADDON, file = e.file, line = e.line,
            n = e.n, last = e.last, message = Shown((string.gsub(e.text, "^user:/AddOns/[^\n]-:%d+: ", ""))) }
    end
    return rows
end

local function Cell(row, id)
    if id == "line" then return row.line > 0 and tostring(row.line) or "-" end
    if id == "n" then return C.Theme.Num(row.n) end
    if id == "last" then return C.Theme.DateTime(row.last) end
    return row[id] or ""
end

-- How a column sorts: numbers and times as numbers, the rest as text.
local function SortValue(row, id)
    if id == "line" or id == "n" or id == "last" then return row[id] end
    return Cell(row, id)
end

-- The list
local function PlaceCells(control, width)
    local x = 0
    for i, col in ipairs(COLS) do
        local label = control:GetNamedChild("C" .. i)
        local w = col.w or math.max(120, width - x)
        label:ClearAnchors()
        label:SetAnchor(LEFT, control, LEFT, x + 6, 0)
        label:SetDimensions(w - 12, ROW_H)
        label:SetHorizontalAlignment(col.num and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
        x = x + w
    end
end

local function SetupRow(control, data)
    local T = C.Theme
    local row = data.row
    control.furyRow = row
    if not control.furyReady then
        control.furyReady = true
        T.Paint(control:GetNamedChild("Back"), T.STRIPE)
        T.Paint(control:GetNamedChild("Chosen"), T.SELECT)
        T.Paint(control:GetNamedChild("Highlight"), T.HOVER)
        for i = 1, #COLS do control:GetNamedChild("C" .. i):SetFont(T.Font(LibFury.FONT_16)) end
    end
    local width = list:GetWidth() - 16
    control:SetWidth(width)
    PlaceCells(control, width)
    control:GetNamedChild("Back"):SetHidden(data.index % 2 == 0)
    control:GetNamedChild("Chosen"):SetHidden(row ~= chosen)
    control:GetNamedChild("Highlight"):SetHidden(true)
    for i, col in ipairs(COLS) do
        local label = control:GetNamedChild("C" .. i)
        label:SetText(Cell(row, col.id))
        T.Paint(label, col.id == "message" and T.TEXT or (col.id == "addon" and T.BLUE or T.SUB))
    end
end

-- The detail pane: where, how often and when, the error, and its stack.
local function ShowDetail(row)
    local T = C.Theme
    for _, control in pairs(detail) do control:SetHidden(row == nil) end
    if not row then return end
    local e = row.e
    local place = row.addon
    if e.file ~= "" then
        place = place .. " / " .. (e.line > 0 and string.format(S.FILE_LINE, e.file, e.line) or e.file)
    end
    detail.title:SetText(place)
    detail.when:SetText(string.format(S.ERR_WHEN, T.Num(e.n), T.DateTime(e.first), T.DateTime(e.last)))
    detail.text:SetText(Shown(e.text))
    detail.stackText:SetText(Shown(table.concat(e.stack or {}, "\n")))
    ZO_Scroll_ResetToTop(detail.stack)
end

function C.ErrRowEnter(control)
    control:GetNamedChild("Highlight"):SetHidden(false)
    local row = control.furyRow
    if row then C.Theme.ShowTip(control, row.message) end
end

function C.ErrRowExit(control)
    control:GetNamedChild("Highlight"):SetHidden(true)
    C.Theme.HideTip()
end

function C.ErrRowClick(control, button, upInside)
    if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT or not control.furyRow then return end
    chosen = control.furyRow
    ZO_ScrollList_RefreshVisible(list)
    ShowDetail(chosen)
end

function C.ErrHeadClick(label, button, upInside)
    if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    local col = COLS[label.furyIndex]
    local s = C.SV().errSort
    -- A first click on a number or a time puts the biggest or newest first.
    if s.col == col.id then
        s.desc = not s.desc
    else
        s.col, s.desc = col.id, (col.num or col.id == "last") == true
    end
    C.Refresh()
end

local function LayoutHeads()
    local width = list:GetWidth() - 16
    local s = C.SV().errSort
    local x = 0
    for i, col in ipairs(COLS) do
        local head = heads[i]
        local w = col.w or math.max(120, width - x)
        head:ClearAnchors()
        head:SetAnchor(LEFT, header, LEFT, x + 6, 0)
        head:SetDimensions(w - 12, ROW_H)
        head:SetHorizontalAlignment(col.num and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
        head:SetText(C.Theme.HeadText(S[COL_TITLES[col.id]], col.id == s.col, s.desc))
        x = x + w
    end
end

-- Building
local function AskClear()
    C.Theme.Confirm(S.CLEAR_TITLE, string.format(S.CLEAR_TEXT, C.Theme.Num(#C.Errors())), S.CLEAR, function()
        C.ClearErrors()
        chosen = nil
        C.Refresh()
    end, nil, "danger")
end

local function Switch()
    C.SetOn("errors", not C.IsOn("errors"))
end

local function BuildBars(view)
    local T = C.Theme
    drops.addon = T.DropDown(NAME .. "Addon", view.bar)
    buttons.clear = T.Button(NAME .. "Clear", view.bar, S.CLEAR, AskClear, S.CLEAR_TIP)
    buttons.copy = T.Button(NAME .. "Copy", view.bar, S.COPY_ERRORS, function() C.CopyErrors(shownRows) end,
        S.COPY_ERRORS_TIP, "main")
    T.FitButton(buttons.clear)
    T.FitButton(buttons.copy)

    local bar2 = WINDOW_MANAGER:CreateControl(NAME .. "Bar2", view.page, CT_CONTROL)
    bar2:SetAnchor(TOPLEFT, view.bar, BOTTOMLEFT, 0, 8)
    bar2:SetAnchor(TOPRIGHT, view.bar, BOTTOMRIGHT, 0, 8)
    bar2:SetHeight(30)
    search = T.SearchBox(NAME .. "Search", bar2, 220, GetString(SI_LIBFURY_W_SEARCH), function() C.Refresh() end,
        S.ERR_SEARCH_TIP)
    search:SetAnchor(LEFT, bar2, LEFT, 0, 0)
    counts = C.Label(NAME .. "Counts", bar2, T.FONT_BODY, T.TEXT)
    counts:SetAnchor(LEFT, search, RIGHT, 16, 0)
    switch = T.Button(NAME .. "Switch", bar2, S.TURN_OFF, Switch)
    switch:SetAnchor(RIGHT, bar2, RIGHT, 0, 0)
    state = C.Label(NAME .. "State", bar2, T.FONT_SMALL, T.MUTED)
    state:SetAnchor(RIGHT, switch, LEFT, -10, 0)
end

local function BuildList(view)
    local T = C.Theme
    header = WINDOW_MANAGER:CreateControl(NAME .. "Header", view.page, CT_CONTROL)
    header:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, HEAD_Y)
    header:SetAnchor(TOPRIGHT, win, TOPRIGHT, -PAD, HEAD_Y)
    header:SetHeight(ROW_H)
    local line = T.Rect(NAME .. "HeaderLine", header, T.EDGE, DL_CONTROLS, 0)
    line:SetAnchor(BOTTOMLEFT, header, BOTTOMLEFT, 0, 0)
    line:SetAnchor(BOTTOMRIGHT, header, BOTTOMRIGHT, 0, 0)
    line:SetHeight(1)
    for i = 1, #COLS do
        local head = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Head" .. i, header, "FurysQualityOfLifeChecker_ErrHead")
        head:SetFont(T.Font(T.FONT_HEADER))
        T.Paint(head, T.BLUE)
        head.furyIndex = i
        heads[i] = head
    end
    list = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "List", view.page, "ZO_ScrollList")
    list:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 2)
    list:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -(DETAIL_H + 16))
    ZO_ScrollList_AddDataType(list, 1, "FurysQualityOfLifeChecker_ErrRow", ROW_H, SetupRow)
end

local function BuildDetail(view)
    local T = C.Theme
    local pane = WINDOW_MANAGER:CreateControl(NAME .. "Detail", view.page, CT_CONTROL)
    pane:SetAnchor(TOPLEFT, list, BOTTOMLEFT, 0, 8)
    pane:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -16)
    local edge = T.Rect(NAME .. "DetailLine", pane, T.EDGE, DL_CONTROLS, 0)
    edge:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 0)
    edge:SetAnchor(TOPRIGHT, pane, TOPRIGHT, 0, 0)
    edge:SetHeight(1)
    local spec = { { "title", T.FONT_BOLD, T.BLUE, 8, 1 }, { "when", T.FONT_SMALL, T.MUTED, 2, 1 },
                   { "text", T.FONT_BODY, T.TEXT, 4, 2 } }
    local previous
    for _, s in ipairs(spec) do
        local label = C.Label(NAME .. "Detail" .. s[1], pane, s[2], s[3])
        label:SetAnchor(TOPLEFT, previous or pane, previous and BOTTOMLEFT or TOPLEFT, 0, s[4])
        label:SetAnchor(TOPRIGHT, previous or pane, previous and BOTTOMRIGHT or TOPRIGHT, 0, s[4])
        label:SetMaxLineCount(s[5])
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        detail[s[1]] = label
        previous = label
    end
    -- The stack scrolls: it can be long.
    local stack = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Stack", pane, "ZO_ScrollContainer")
    stack:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, 6)
    stack:SetAnchor(BOTTOMRIGHT, pane, BOTTOMRIGHT, 0, 0)
    local text = C.Label(NAME .. "StackText", stack:GetNamedChild("ScrollChild"), T.FONT_SMALL, T.SUB)
    text:SetAnchor(TOPLEFT, stack:GetNamedChild("ScrollChild"), TOPLEFT, 0, 0)
    detail.stack, detail.stackText = stack, text
end

local function Layout()
    LayoutHeads()
    detail.stackText:SetWidth(math.max(200, list:GetWidth() - 30))
    ZO_ScrollList_RefreshVisible(list)
end

local function Build(view)
    local T = C.Theme
    win = view.win
    BuildBars(view)
    BuildList(view)
    BuildDetail(view)
    emptyOff = T.EmptyState(NAME .. "EmptyOff", view.page, S.CATCH_ERRORS, Switch, S.CATCH_ERRORS_TIP)
    emptyOff.label:SetWidth(560)
    emptyOn = T.EmptyState(NAME .. "EmptyOn", view.page)
    emptyOn.label:SetWidth(560)
end

-- Filling
local function Addons(rows)
    local names, seen = {}, {}
    for _, row in ipairs(rows) do
        if not seen[row.addon] then
            seen[row.addon] = true
            names[#names + 1] = row.addon
        end
    end
    table.sort(names, function(a, b) return zo_strlower(a) < zo_strlower(b) end)
    return names
end

local function FillBars(rows)
    local T = C.Theme
    local sv = C.SV()
    local choices = { { id = "all", label = S.ALL_ADDONS } }
    for _, n in ipairs(Addons(rows)) do choices[#choices + 1] = { id = n, label = n } end
    T.SetDrop(drops.addon, { prefix = S.ADDON_PREFIX, choices = choices, value = sv.errAddon, allId = "all",
        tip = S.ERR_ADDON_TIP, onPick = function(id) sv.errAddon = id C.Refresh() end })
    local errors, times = 0, 0
    for _, row in ipairs(rows) do
        if sv.errAddon == "all" or row.addon == sv.errAddon then
            errors, times = errors + 1, times + row.n
        end
    end
    counts:SetText(string.format(S.ERR_COUNTS, T.Num(errors), T.Num(times)))
    local on = C.IsOn("errors")
    if on then
        state:SetText(C.SV().offAt and string.format(S.ERR_ON_UNTIL, T.Date(C.SV().offAt)) or S.ERR_ON)
    else
        state:SetText(S.ERR_OFF)
    end
    T.Paint(state, on and T.GOOD or T.MUTED)
    switch:SetText(on and S.TURN_OFF or S.TURN_ON)
    T.FitButton(switch)
end

local function Filtered(rows)
    local sv = C.SV()
    local kept = {}
    for _, row in ipairs(rows) do
        if sv.errAddon == "all" or row.addon == sv.errAddon then kept[#kept + 1] = row end
    end
    kept = C.Theme.SearchRows(kept, search:GetSearch(), function(row)
        return table.concat({ row.addon, row.file, row.e.text, table.concat(row.e.stack or {}, " ") }, " ")
    end)
    local s = sv.errSort
    kept = C.Theme.SortRows(kept, function(row) return row.last end, true)
    return C.Theme.SortRows(kept, function(row) return SortValue(row, s.col) end, s.desc)
end

local function Refresh(view)
    local T = C.Theme
    local sv = C.SV()
    local rows = MakeRows()
    if sv.errAddon ~= "all" and not ZO_IsElementInNumericallyIndexedTable(Addons(rows), sv.errAddon) then
        sv.errAddon = "all"
    end
    FillBars(rows)
    shownRows = Filtered(rows)
    local any, shown = #rows > 0, #shownRows > 0
    drops.addon:SetHidden(not any)
    buttons.clear:SetHidden(not any)
    buttons.copy:SetHidden(not any)
    search:SetHidden(not any)
    counts:SetHidden(not any)
    header:SetHidden(not shown)
    list:SetHidden(not shown)
    T.ShowEmpty(emptyOff, (not any and not C.IsOn("errors")) and S.ERR_NONE_OFF or nil)
    local onText = (not any and C.IsOn("errors")) and S.ERR_NONE_ON or (any and not shown and S.ERR_NOTHING_SHOWN) or nil
    T.ShowEmpty(emptyOn, onText)
    C.LayoutBar(view, { drops.addon }, { buttons.clear, buttons.copy })
    Layout()

    -- The rows are made again on every redraw: keep the chosen error chosen.
    local was, stillThere = chosen and chosen.e, false
    for _, row in ipairs(shownRows) do
        if row.e == was then chosen, stillThere = row, true end
    end
    if not stillThere then chosen = shownRows[1] end
    ZO_ScrollList_Clear(list)
    local data = ZO_ScrollList_GetDataList(list)
    for i, row in ipairs(shownRows) do
        if i > MAX_ROWS then break end
        data[#data + 1] = ZO_ScrollList_CreateDataEntry(1, { row = row, index = i })
    end
    ZO_ScrollList_Commit(list)
    ShowDetail(chosen)
end

C.AddView({ id = "errors", label = "VIEW_ERRORS", build = Build, refresh = Refresh, layout = Layout })
