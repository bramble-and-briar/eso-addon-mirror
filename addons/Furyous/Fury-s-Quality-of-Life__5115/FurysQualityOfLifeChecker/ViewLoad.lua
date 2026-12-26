-- Fury's Addon Checker: the Load times view, the Load view of Fury's Performance Toolset moved here. One row per addon
-- the load stopwatch timed (LoadTimes.lua), and one for the rest of the load until you were in the world.

local C = FurysQualityOfLifeChecker
local S = C.S

local NAME = "FurysQualityOfLifeChecker_WindowLoad"
local PAD = C.PAD
local ROW_H = 26
local SUM_Y = 136
local LIST_Y = 164
local FOOT_H = 44
-- The columns: the addon takes the room that is left; num = numbers, on the right, sorted high first; bar = a
-- share bar under the text.
local COLS = {
    { id = "t", title = "COL_ADDON", flex = true },
    { id = "ms", title = "COL_LOAD", w = 180, num = true, tip = "COL_LOAD_TIP" },
    { id = "share", title = "COL_SHARE", w = 280, num = true, bar = true, tip = "COL_LOAD_SHARE_TIP" },
}

local win, bar2, list, header, empty, summary, footLabel, search, loadDrop
local buttons, heads = {}, {}
local shownRows = {}

-- Text from addon files is shown as written: a single | would start a color or a picture in a label.
local function Shown(text) return (string.gsub(text or "", "|", "||")) end

-- Where each column starts and how wide it is, for a list of this width.
local function Place(width)
    local fixed = 0
    for _, col in ipairs(COLS) do fixed = fixed + (col.w or 0) end
    local out, x = {}, 0
    for i, col in ipairs(COLS) do
        local w = col.w or math.max(160, width - fixed)
        out[i] = { x = x, w = w }
        x = x + w
    end
    return out
end

local function Rows(load)
    local T = C.Theme
    local rows = {}
    local total = math.max(load.total or 0, 1)
    local function Add(key, title, ms)
        local share = ms / total
        rows[#rows + 1] = { key = key, share = share, t = title, ms = ms,
                            cells = { t = title, ms = C.Ms(ms), share = T.Fmt("%.1f%%", share * 100) } }
    end
    for _, a in ipairs(load.addons) do Add(a.k, (load.titles and load.titles[a.k]) or a.k, a.ms) end
    Add(nil, S.LOAD_REST, load.rest or 0)
    return rows
end

-- The list
local function SetupRow(control, data)
    local T = C.Theme
    local row = data.row
    control.furyRow = row
    if not control.furyReady then
        control.furyReady = true
        T.Paint(control:GetNamedChild("Back"), T.STRIPE)
        T.Paint(control:GetNamedChild("Highlight"), T.HOVER)
        T.Paint(control:GetNamedChild("Bar"), T.VIOLET)
        control:GetNamedChild("Bar"):SetAlpha(0.9)
        for i = 1, #COLS do control:GetNamedChild("C" .. i):SetFont(T.Font(LibFury.FONT_16)) end
    end
    local width = list:GetWidth() - 16
    control:SetWidth(width)
    control:GetNamedChild("Back"):SetHidden(data.index % 2 == 0)
    control:GetNamedChild("Highlight"):SetHidden(true)
    local places = Place(width)
    for i, col in ipairs(COLS) do
        local label = control:GetNamedChild("C" .. i)
        label:ClearAnchors()
        label:SetAnchor(LEFT, control, LEFT, places[i].x + 6, 0)
        label:SetDimensions(places[i].w - 12, ROW_H)
        label:SetHorizontalAlignment(col.num and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
        label:SetText(Shown(row.cells[col.id]))
        T.Paint(label, i == 1 and (row.key and T.TEXT or T.MUTED) or T.SUB)
        if col.bar then
            local bar = control:GetNamedChild("Bar")
            bar:ClearAnchors()
            bar:SetAnchor(LEFT, control, LEFT, places[i].x + 6, 0)
            bar:SetDimensions(math.max(1, zo_round((places[i].w - 70) * math.min(1, row.share * 2))), 10)
        end
    end
end

function C.LoadRowEnter(control)
    control:GetNamedChild("Highlight"):SetHidden(false)
    local row = control.furyRow
    -- the folder, when the addon's title is not the same
    if row and row.key and row.key ~= row.t then C.Theme.ShowTip(control, row.key) end
end

function C.LoadRowExit(control)
    control:GetNamedChild("Highlight"):SetHidden(true)
    C.Theme.HideTip()
end

function C.LoadHeadClick(label, button, upInside)
    if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    local col = COLS[label.furyIndex]
    local s = C.SV().loadSort
    if s.col == col.id then s.desc = not s.desc else s.col, s.desc = col.id, col.num == true end
    C.Refresh()
end

function C.LoadHeadEnter(label)
    local col = COLS[label.furyIndex]
    if col and col.tip then C.Theme.ShowTip(label, S[col.tip]) end
end

function C.LoadHeadExit() C.Theme.HideTip() end

local function LayoutHeads()
    local s = C.SV().loadSort
    local places = Place(list:GetWidth() - 16)
    for i, col in ipairs(COLS) do
        local head = heads[i]
        head:ClearAnchors()
        head:SetAnchor(LEFT, header, LEFT, places[i].x + 6, 0)
        head:SetDimensions(places[i].w - 12, ROW_H)
        head:SetHorizontalAlignment(col.num and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
        head:SetText(C.Theme.HeadText(S[col.title], col.id == s.col, s.desc))
    end
end

-- Building
local Label = C.Label

local function Build(view)
    local T = C.Theme
    win = view.win
    loadDrop = T.DropDown(NAME .. "Pick", view.bar)
    buttons.time = T.Button(NAME .. "Time", view.bar, S.TIME_RELOAD, C.TimeReload, S.TIME_RELOAD_TIP, "main")
    buttons.copy = T.Button(NAME .. "Copy", view.bar, S.COPY_LIST, function() C.CopyLoad() end, S.COPY_LIST_TIP)
    T.FitButton(buttons.time)
    T.FitButton(buttons.copy)

    bar2 = WINDOW_MANAGER:CreateControl(NAME .. "Bar2", view.page, CT_CONTROL)
    bar2:SetAnchor(TOPLEFT, view.bar, BOTTOMLEFT, 0, 8)
    bar2:SetAnchor(TOPRIGHT, view.bar, BOTTOMRIGHT, 0, 8)
    bar2:SetHeight(30)
    search = T.SearchBox(NAME .. "Search", bar2, 220, GetString(SI_LIBFURY_W_SEARCH), function() C.Refresh() end,
        S.ROWS_SEARCH_TIP)
    search:SetAnchor(LEFT, bar2, LEFT, 0, 0)

    summary = Label(NAME .. "Summary", view.page, T.FONT_BODY, T.TEXT)
    summary:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, SUM_Y)
    summary:SetAnchor(TOPRIGHT, win, TOPRIGHT, -PAD, SUM_Y)
    summary:SetMaxLineCount(1)
    summary:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    header = WINDOW_MANAGER:CreateControl(NAME .. "Header", view.page, CT_CONTROL)
    header:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, LIST_Y)
    header:SetAnchor(TOPRIGHT, win, TOPRIGHT, -PAD, LIST_Y)
    header:SetHeight(ROW_H)
    local line = T.Rect(NAME .. "HeaderLine", header, T.EDGE, DL_CONTROLS, 0)
    line:SetAnchor(BOTTOMLEFT, header, BOTTOMLEFT, 0, 0)
    line:SetAnchor(BOTTOMRIGHT, header, BOTTOMRIGHT, 0, 0)
    line:SetHeight(1)
    for i = 1, #COLS do
        local head = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Head" .. i, header, "FurysQualityOfLifeChecker_LoadHead")
        head:SetFont(T.Font(T.FONT_HEADER))
        T.Paint(head, T.BLUE)
        head.furyIndex = i
        heads[i] = head
    end
    list = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "List", view.page, "ZO_ScrollList")
    list:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 2)
    list:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -FOOT_H)
    ZO_ScrollList_AddDataType(list, 1, "FurysQualityOfLifeChecker_LoadRow", ROW_H, SetupRow)

    footLabel = Label(NAME .. "Foot", view.page, T.FONT_SMALL, T.MUTED)
    footLabel:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, PAD, -10)
    footLabel:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -10)
    footLabel:SetMaxLineCount(2)
    footLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    footLabel:SetText(S.NOTE_LOAD)
    empty = T.EmptyState(NAME .. "Empty", view.page, S.TIME_RELOAD, C.TimeReload, S.TIME_RELOAD_TIP)
    empty.label:SetWidth(560)
end

-- Filling
local function Filtered(load)
    local T = C.Theme
    local s = C.SV().loadSort
    local rows = T.SearchRows(Rows(load), search:GetSearch(), function(row) return row.t .. " " .. (row.key or "") end)
    local col = s.col == "t" and "t" or (s.col == "share" and "share" or "ms")
    return T.SortRows(rows, function(row) return col == "t" and zo_strlower(row.t) or row[col] end, s.desc)
end

local function ShowParts(hasLoad)
    loadDrop:SetHidden(not hasLoad)
    buttons.copy:SetHidden(not hasLoad)
    bar2:SetHidden(not hasLoad)
    summary:SetHidden(not hasLoad)
    header:SetHidden(not hasLoad)
    list:SetHidden(not hasLoad)
    footLabel:SetHidden(not hasLoad)
end

local function Refresh(view)
    local T = C.Theme
    local sv = C.SV()
    local load = C.ShownLoad()
    ShowParts(load ~= nil)
    if not load then
        T.ShowEmpty(empty, S.LOAD_EMPTY)
        C.LayoutBar(view, {}, { buttons.time })
        return
    end
    T.ShowEmpty(empty, nil)
    local choices = {}
    for _, l in ipairs(C.Loads()) do choices[#choices + 1] = { id = l.time, label = T.DateTime(l.time) } end
    T.SetDrop(loadDrop, { prefix = S.LOAD_PREFIX, choices = choices, value = load.time, allId = false,
        tip = S.LOAD_PICK_TIP, onPick = function(id) sv.loadId = id C.Refresh() end })
    C.LayoutBar(view, { loadDrop }, { buttons.time, buttons.copy })
    summary:SetText(string.format(S.LOAD_SUM, C.Sec(load.total), T.Num(#load.addons)))
    shownRows = Filtered(load)
    LayoutHeads()
    ZO_ScrollList_Clear(list)
    local data = ZO_ScrollList_GetDataList(list)
    for i, row in ipairs(shownRows) do
        data[#data + 1] = ZO_ScrollList_CreateDataEntry(1, { row = row, index = i })
    end
    ZO_ScrollList_Commit(list)
end

local function Layout()
    if not C.ShownLoad() then return end
    LayoutHeads()
    ZO_ScrollList_RefreshVisible(list)
end

-- Copy list: what the list shows now as text, with tabs between the columns.
function C.CopyLoad()
    local load = C.ShownLoad()
    if not load then return end
    local out = { table.concat({ C.title, S.VIEW_LOAD, C.Theme.DateTime(load.time), C.Sec(load.total) }, "\t") }
    local titles = {}
    for _, col in ipairs(COLS) do titles[#titles + 1] = S[col.title] end
    out[#out + 1] = table.concat(titles, "\t")
    for _, row in ipairs(shownRows) do
        local cells = {}
        for _, col in ipairs(COLS) do cells[#cells + 1] = C.Theme.PlainText((string.gsub(row.cells[col.id], "\t", " "))) end
        out[#out + 1] = table.concat(cells, "\t")
    end
    C.ShowCopy(S.COPY_LIST, table.concat(out, "\n"))
end

C.AddView({ id = "load", label = "VIEW_LOAD", build = Build, refresh = Refresh, layout = Layout })
