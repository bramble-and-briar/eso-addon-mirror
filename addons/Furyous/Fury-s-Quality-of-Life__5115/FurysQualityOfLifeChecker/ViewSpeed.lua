-- Fury's Addon Checker: the Speed view, moved here from the window of Fury's Performance Toolset. Show picks Addons
-- (time per addon), Functions (the slowest functions) or Seconds (how smooth each second was, with a chart). The
-- chosen addon's slowest functions are in the pane under the list, each with the Code check finding on its lines.

local C = FurysQualityOfLifeChecker
local S = C.S
local R = C.Rec

local NAME = "FurysQualityOfLifeChecker_WindowSpeed"
local PAD = C.PAD
local ROW_H = 26
local SUM_Y = 136
local LIST_Y = 164
local CHART_H = 110
local CHART_Y = 170
local DETAIL_H = 196
local FOOT_H = 44
local FN_ROWS = 5
local MAX_BARS = R.MAX_SECONDS + 5
local STATUS_MS = 500
local LENGTHS = { 10, 30, 60, 120, 180, 300 }
local SHOWS = { "addons", "functions", "seconds" }
local SHOW_NAMES = { addons = "SHOW_ADDONS", functions = "SHOW_FUNCTIONS", seconds = "SHOW_SECONDS" }
local DEFAULT_SORT = { addons = { col = "incl", desc = true }, functions = { col = "own", desc = true },
                       seconds = { col = "s", desc = false } }
-- The pane's columns: the function, where it is, its own time, its calls and the Code check finding on its lines.
local FN_COLS = {
    { id = "name", flex = true },
    { id = "where", w = 220 },
    { id = "own", w = 100, num = true },
    { id = "calls", w = 80, num = true },
    { id = "link", w = 280 },
}

local win, list, header, empty, summary, footLabel, statusLabel, chart, bar2, pane
local drops, buttons, heads, bars, chartParts, detail, fnRows = {}, {}, {}, {}, {}, {}, {}
local search
local cols = {}
local shownRows = {}
local chosenKey             -- the addon whose functions the pane shows
local ticking = false

-- Text from addon code is shown as written: a single | would start a color or a picture in a label.
local function Shown(text) return (string.gsub(text or "", "|", "||")) end

-- Columns of each show. id = the row's value; w = width, or flex = the room that is left; num = numbers, on the
-- right, sorted high first; bar = a share bar under the text.
local function Columns(show, comparing)
    if show == "functions" then
        return {
            { id = "n", title = S.COL_FUNCTION, flex = true },
            { id = "t", title = S.COL_ADDON, w = 200 },
            { id = "calls", title = S.COL_CALLS, w = 90, num = true },
            { id = "own", title = S.COL_OWN, w = 120, num = true, tip = S.COL_OWN_TIP },
            { id = "link", title = S.COL_CODE_CHECK, w = 250, tip = S.LINK_TIP },
        }
    elseif show == "seconds" then
        return {
            { id = "s", title = S.COL_SECOND, w = 90, num = true },
            { id = "fps", title = "FPS", w = 70, num = true, tip = S.COL_FPS_TIP },
            { id = "long", title = S.COL_LONGEST, w = 130, num = true, tip = S.COL_LONGEST_TIP },
            { id = "lua", title = S.COL_LUA, w = 110, num = true, tip = S.COL_LUA_TIP },
            { id = "a", title = S.COL_BUSIEST_ADDON, w = 240 },
            { id = "fn", title = S.COL_BUSIEST_FUNCTION, flex = true },
        }
    end
    local c = {
        { id = "t", title = S.COL_ADDON, flex = true },
        { id = "own", title = S.COL_OWN, w = 120, num = true, tip = S.COL_OWN_TIP },
        { id = "incl", title = S.COL_INCL, w = 150, num = true, tip = S.COL_INCL_TIP },
    }
    if comparing then
        c[#c + 1] = { id = "before", title = S.COL_BEFORE, w = 130, num = true, tip = S.COL_BEFORE_TIP }
        c[#c + 1] = { id = "change", title = S.COL_CHANGE, w = 130, num = true }
    else
        c[#c + 1] = { id = "share", title = S.COL_SHARE, w = 150, num = true, bar = true, tip = S.COL_SHARE_TIP }
        c[#c + 1] = { id = "calls", title = S.COL_CALLS, w = 100, num = true, tip = S.COL_CALLS_TIP }
        c[#c + 1] = { id = "bs", title = S.COL_BUSIEST_SECOND, w = 130, num = true, tip = S.COL_BUSIEST_SECOND_TIP }
    end
    return c
end

-- Where each column starts and how wide it is, for a list of this width.
local function Place(columns, width)
    local fixed = 0
    for _, col in ipairs(columns) do fixed = fixed + (col.w or 0) end
    local out, x = {}, 0
    for i, col in ipairs(columns) do
        local w = col.w or math.max(120, width - fixed)
        out[i] = { x = x, w = w }
        x = x + w
    end
    return out
end

local function ShowOf()
    local show = C.SV().speedShow
    if not SHOW_NAMES[show] then return "addons" end
    return show
end

local function SortOf(show)
    local sort = C.SV().speedSort
    if not sort[show] then sort[show] = { col = DEFAULT_SORT[show].col, desc = DEFAULT_SORT[show].desc } end
    return sort[show]
end

local function Title(run, key) return (run.titles and run.titles[key]) or key end

-- The Code check finding on a function's lines: the same addon and file, a line from where the function starts to
-- where the next recorded function of that file starts, the most serious first. nil when there is none.
local index, indexFor          -- the helper's findings: addon -> file -> { rule, level, file, line }
local starts, startsFor        -- the run's functions: "addon|file" -> their start lines, low to high

local function Index(results)
    if indexFor == results then return index end
    index, indexFor = {}, results
    for _, addon in ipairs(results.addons) do
        local byFile = {}
        index[zo_strlower(tostring(addon.name or ""))] = byFile
        for _, f in ipairs(type(addon.findings) == "table" and addon.findings or {}) do
            local file = tostring(f[3] or "")
            local key = zo_strlower(file)
            byFile[key] = byFile[key] or {}
            table.insert(byFile[key], { rule = tostring(f[1] or ""), level = tonumber(f[2]) or 3, file = file,
                                        line = tonumber(f[4]) or 0 })
        end
    end
    return index
end

-- "Name (folder/File.lua:70)" gives "folder/File.lua", 70. Game functions have no place.
local function Where(f)
    local file, line = string.match(f.n or "", "%(([^()]+):(%d+)%)$")
    return file, tonumber(line)
end

local function Starts(run)
    if startsFor == run then return starts end
    starts, startsFor = {}, run
    for _, f in ipairs(run.funcs) do
        local file, line = Where(f)
        if file then
            local key = zo_strlower(f.k .. "|" .. file)
            starts[key] = starts[key] or {}
            table.insert(starts[key], line)
        end
    end
    for _, lines in pairs(starts) do table.sort(lines) end
    return starts
end

local function NextStart(run, f, file, line)
    for _, start in ipairs(Starts(run)[zo_strlower(f.k .. "|" .. file)] or {}) do
        if start > line then return start end
    end
    return math.huge
end

local function Better(x, best)
    if not best then return true end
    if x.level ~= best.level then return x.level < best.level end
    return x.line < best.line
end

function C.FindingFor(run, f)
    local results = C.Results()
    local file, line = Where(f)
    if not results or not file then return nil end
    local byFile = Index(results)[zo_strlower(f.k or "")]
    local found = byFile and byFile[zo_strlower(file)]
    if not found then return nil end
    local stop, best = NextStart(run, f, file, line), nil
    for _, x in ipairs(found) do
        if x.line >= line and x.line < stop and Better(x, best) then best = x end
    end
    if not best then return nil end
    return { addon = f.k, rule = best.rule, file = best.file, line = best.line,
             text = C.RuleText(best.rule, "name") .. " · " .. string.format(S.FILE_LINE, best.file, best.line) }
end

-- Rows of each show: cells (the shown texts, by column id), vals (how each sorts) and what a hover or click needs.
local function AddonRows(run, before)
    local T = C.Theme
    local rows = {}
    local total = math.max(run.total or 0, 0.001)
    local beforeBy = {}
    if before then
        -- the compared run, scaled to this run's length so a longer run doesn't look worse
        local scale = (run.seconds or 1) / math.max(before.seconds or 1, 1)
        for _, a in ipairs(before.addons) do beforeBy[a.k] = a.incl * scale end
    end
    for _, a in ipairs(run.addons) do
        local share = a.incl / total
        local row = { key = a.k, share = share, cells = {}, vals = {} }
        row.cells.t, row.vals.t = a.t, a.t
        row.cells.own, row.vals.own = C.Ms(a.own), a.own
        row.cells.incl, row.vals.incl = C.Ms(a.incl), a.incl
        if before then
            local b = beforeBy[a.k]
            row.cells.before, row.vals.before = b and C.Ms(b) or "-", b or -1
            local change = a.incl - (b or 0)
            row.cells.change = (change >= 0 and "+" or "-") .. C.Ms(math.abs(change))
            row.vals.change = change
            row.changeColor = change > 0.5 and T.BAD or (change < -0.5 and T.GOOD or nil)
        else
            row.cells.share, row.vals.share = T.Fmt("%.1f%%", share * 100), share
            row.cells.calls, row.vals.calls = T.Num(a.calls or 0), a.calls or 0
            row.cells.bs, row.vals.bs = a.bs > 0 and string.format(S.SECOND_N, a.bs) or "-", a.bs
        end
        rows[#rows + 1] = row
    end
    return rows
end

local function FunctionRows(run, filter)
    local rows = {}
    for _, f in ipairs(run.funcs) do
        if filter == "all" or filter == f.k then
            local row = { key = f.k, cells = {}, vals = {}, tip = f.n }
            row.cells.n, row.vals.n = f.n, f.n
            row.cells.t, row.vals.t = Title(run, f.k), Title(run, f.k)
            row.cells.calls, row.vals.calls = C.Theme.Num(f.calls), f.calls
            row.cells.own, row.vals.own = C.Ms(f.own), f.own
            row.link = C.FindingFor(run, f)
            row.cells.link, row.vals.link = row.link and row.link.text or "-", row.link and row.link.text or ""
            rows[#rows + 1] = row
        end
    end
    return rows
end

-- What a second's hover tip says: its numbers and its busiest addons.
local function SecondTip(run, sec)
    local s = run.secs[sec]
    if not s then return nil end
    local lines = { string.format(S.SECOND_TIP, sec, s.fps, C.Ms(s.long), C.Ms(s.lua)) }
    for _, top in ipairs(s.top or {}) do
        lines[#lines + 1] = string.format("%s: %s", Title(run, top.k), C.Ms(top.ms))
    end
    if s.fn then lines[#lines + 1] = string.format(S.SECOND_TIP_FN, Shown(s.fn)) end
    if run.arrived == sec then lines[#lines + 1] = S.YOU_ARRIVED end
    return table.concat(lines, "\n")
end

local function SecondRows(run)
    local T = C.Theme
    local rows = {}
    for sec, s in ipairs(run.secs) do
        local top = s.top and s.top[1]
        local row = { key = top and top.k, sec = sec, cells = {}, vals = {} }
        row.cells.s, row.vals.s = string.format(S.SECOND_N, sec), sec
        if run.arrived == sec then row.cells.s = row.cells.s .. " *" end
        row.cells.fps, row.vals.fps = tostring(s.fps), s.fps
        row.cells.long, row.vals.long = C.Ms(s.long), s.long
        row.cells.lua, row.vals.lua = C.Ms(s.lua), s.lua
        row.cells.a = top and string.format("%s (%s)", Title(run, top.k), C.Ms(top.ms)) or "-"
        row.vals.a = top and top.ms or 0
        row.cells.fn, row.vals.fn = s.fn or "-", s.fn or ""
        row.fpsColor = s.fps < 30 and T.ORANGE or nil
        rows[#rows + 1] = row
    end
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
        T.Paint(control:GetNamedChild("Chosen"), T.SELECT)
        T.Paint(control:GetNamedChild("Highlight"), T.HOVER)
        T.Paint(control:GetNamedChild("Bar"), T.VIOLET)
        control:GetNamedChild("Bar"):SetAlpha(0.9)
        for i = 1, 6 do control:GetNamedChild("C" .. i):SetFont(T.Font(LibFury.FONT_16)) end
    end
    local width = list:GetWidth() - 16
    control:SetWidth(width)
    control:GetNamedChild("Back"):SetHidden(data.index % 2 == 0)
    control:GetNamedChild("Chosen"):SetHidden(row.key == nil or row.key ~= chosenKey or ShowOf() ~= "addons")
    control:GetNamedChild("Highlight"):SetHidden(true)
    local bar = control:GetNamedChild("Bar")
    bar:SetHidden(true)
    local places = Place(cols, width)
    for i = 1, 6 do
        local label, col = control:GetNamedChild("C" .. i), cols[i]
        label:SetHidden(col == nil)
        if col then
            label:ClearAnchors()
            label:SetAnchor(LEFT, control, LEFT, places[i].x + 6, 0)
            label:SetDimensions(places[i].w - 12, ROW_H)
            label:SetHorizontalAlignment(col.num and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
            label:SetText(Shown(row.cells[col.id]))
            local color = i == 1 and T.TEXT or T.SUB
            if col.id == "change" and row.changeColor then color = row.changeColor end
            if col.id == "fps" and row.fpsColor then color = row.fpsColor end
            if col.id == "link" and row.link then color = T.BLUE end
            T.Paint(label, color)
            if col.bar and row.share then
                bar:SetHidden(false)
                bar:ClearAnchors()
                bar:SetAnchor(LEFT, control, LEFT, places[i].x + 6, 0)
                bar:SetDimensions(math.max(1, zo_round((places[i].w - 70) * math.min(1, row.share * 2))), 10)
            end
        end
    end
end

function C.SpeedRowEnter(control)
    control:GetNamedChild("Highlight"):SetHidden(false)
    local row = control.furyRow
    if not row then return end
    local tip
    if row.sec then
        tip = SecondTip(R.Shown(), row.sec)
    elseif row.tip then
        tip = Shown(row.tip)
        if row.link then tip = tip .. "\n" .. row.link.text .. "\n" .. S.LINK_TIP end
    elseif ShowOf() == "addons" then
        tip = S.ROW_ADDON_TIP
    end
    if tip then C.Theme.ShowTip(control, tip) end
end

function C.SpeedRowExit(control)
    control:GetNamedChild("Highlight"):SetHidden(true)
    C.Theme.HideTip()
end

-- Addons: a click shows that addon's slowest functions in the pane. Functions: a click on a row with a Code check
-- finding opens that finding.
function C.SpeedRowClick(control, button, upInside)
    if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT or not control.furyRow then return end
    local row = control.furyRow
    if ShowOf() == "addons" and row.key then
        chosenKey = row.key
        C.Refresh()
    elseif row.link then
        C.ShowFinding(row.link)
    end
end

function C.SpeedHeadClick(label, button, upInside)
    if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    local col = cols[label.furyIndex]
    if not col then return end
    local s = SortOf(ShowOf())
    if s.col == col.id then s.desc = not s.desc else s.col, s.desc = col.id, col.num == true end
    C.Refresh()
end

function C.SpeedHeadEnter(label)
    local col = cols[label.furyIndex]
    if col and col.tip then C.Theme.ShowTip(label, col.tip) end
end

function C.SpeedHeadExit() C.Theme.HideTip() end

-- The pane: the chosen addon's slowest functions.
function C.SpeedFnEnter(control)
    control:GetNamedChild("Highlight"):SetHidden(false)
    local f = control.furyFn
    if not f then return end
    local tip = Shown(f.n)
    if control.furyLink then tip = tip .. "\n" .. control.furyLink.text .. "\n" .. S.LINK_TIP end
    C.Theme.ShowTip(control, tip)
end

function C.SpeedFnExit(control)
    control:GetNamedChild("Highlight"):SetHidden(true)
    C.Theme.HideTip()
end

function C.SpeedFnClick(control, button, upInside)
    if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT or not control.furyLink then return end
    C.ShowFinding(control.furyLink)
end

-- The chart of Seconds: one bar per second, its height the frame rate.
function C.SpeedBarEnter(bar)
    local run = R.Shown()
    local tip = run and SecondTip(run, bar.furyIndex)
    if tip then C.Theme.ShowTip(bar, tip) end
end

function C.SpeedBarExit() C.Theme.HideTip() end

local function DrawChart(run)
    local T = C.Theme
    local n = math.min(#run.secs, MAX_BARS)
    local top = 60
    for _, s in ipairs(run.secs) do top = math.max(top, s.fps) end
    top = math.ceil(top / 30) * 30
    local width = chart:GetWidth() - 50
    local barW = width / math.max(n, 1)
    for i = 1, MAX_BARS do
        local bar = bars[i]
        local s = run.secs[i]
        if i <= n and s then
            if not bar then
                bar = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Second" .. i, chart, "FurysQualityOfLifeChecker_SpeedBar")
                bar.furyIndex = i
                bars[i] = bar
            end
            bar:SetHidden(false)
            bar:ClearAnchors()
            bar:SetAnchor(BOTTOMLEFT, chart, BOTTOMLEFT, 50 + (i - 1) * barW, 0)
            bar:SetDimensions(math.max(1, barW - (barW > 4 and 1 or 0)), math.max(2, CHART_H * s.fps / top))
            T.Paint(bar, s.fps < 30 and T.ORANGE or T.GOOD)
        elseif bar then
            bar:SetHidden(true)
        end
    end
    chartParts.top:SetText(top .. " FPS")
    chartParts.mid:SetText(tostring(top / 2))
    chartParts.right:SetText(string.format(S.SECOND_N, n))
    local arrived = run.arrived and run.arrived <= n
    chartParts.arrive:SetHidden(not arrived)
    chartParts.arriveText:SetHidden(not arrived)
    if arrived then
        chartParts.arrive:ClearAnchors()
        chartParts.arrive:SetAnchor(BOTTOMLEFT, chart, BOTTOMLEFT, 50 + (run.arrived - 1) * barW, 0)
    end
end

-- Building
local Label = C.Label

local function RecordText()
    if R.State() == "recording" then return GetString(SI_LIBFURY_W_STOP) end
    return S.RECORD .. " " .. string.format(S.N_SECONDS, C.SV().recordSeconds)
end

local function BuildBars(view)
    local T = C.Theme
    drops.show = T.DropDown(NAME .. "Show", view.bar)
    drops.run = T.DropDown(NAME .. "Run", view.bar)
    buttons.record = T.Button(NAME .. "Record", view.bar, RecordText(), C.RecordOrStop,
        function() return string.format(S.RECORD_TIP, C.SV().recordSeconds) end, "main")
    buttons.reload = T.Button(NAME .. "Reload", view.bar, S.RECORD_RELOAD, C.RecordReload, S.RECORD_RELOAD_TIP)
    buttons.copy = T.Button(NAME .. "Copy", view.bar, S.COPY_LIST, function() C.CopySpeed() end, S.COPY_LIST_TIP)
    T.FitButton(buttons.reload)
    T.FitButton(buttons.copy)

    bar2 = WINDOW_MANAGER:CreateControl(NAME .. "Bar2", view.page, CT_CONTROL)
    bar2:SetAnchor(TOPLEFT, view.bar, BOTTOMLEFT, 0, 8)
    bar2:SetAnchor(TOPRIGHT, view.bar, BOTTOMRIGHT, 0, 8)
    bar2:SetHeight(30)
    drops.compare = T.DropDown(NAME .. "Compare", bar2)
    drops.addon = T.DropDown(NAME .. "Addon", bar2)
    drops.length = T.DropDown(NAME .. "Length", bar2)
    search = T.SearchBox(NAME .. "Search", bar2, 180, GetString(SI_LIBFURY_W_SEARCH), function() C.Refresh() end,
        S.ROWS_SEARCH_TIP)
    buttons.fixList = T.Button(NAME .. "FixList", bar2, S.COPY_FIX_LIST, C.CopySpeedFixList, S.SPEED_FIX_LIST_TIP)
    T.FitButton(buttons.fixList)
    statusLabel = Label(NAME .. "Status", bar2, T.FONT_SMALL, T.WARN)
    statusLabel:SetAnchor(RIGHT, bar2, RIGHT, 0, 0)
end

local function BuildChart(view)
    local T = C.Theme
    chart = WINDOW_MANAGER:CreateControl(NAME .. "Chart", view.page, CT_CONTROL)
    chart:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, CHART_Y)
    chart:SetAnchor(TOPRIGHT, win, TOPRIGHT, -PAD, CHART_Y)
    chart:SetHeight(CHART_H)
    local axis = T.Rect(NAME .. "ChartAxis", chart, T.EDGE, DL_CONTROLS, 0)
    axis:SetAnchor(BOTTOMLEFT, chart, BOTTOMLEFT, 50, 1)
    axis:SetAnchor(BOTTOMRIGHT, chart, BOTTOMRIGHT, 0, 1)
    axis:SetHeight(1)
    chartParts.top = Label(NAME .. "ChartTop", chart, T.FONT_SMALL, T.MUTED)
    chartParts.top:SetAnchor(TOPRIGHT, chart, TOPLEFT, 44, -4)
    chartParts.mid = Label(NAME .. "ChartMid", chart, T.FONT_SMALL, T.MUTED)
    chartParts.mid:SetAnchor(RIGHT, chart, LEFT, 44, 0)
    local zero = Label(NAME .. "ChartZero", chart, T.FONT_SMALL, T.MUTED)
    zero:SetAnchor(BOTTOMRIGHT, chart, BOTTOMLEFT, 44, 4)
    zero:SetText("0")
    local left = Label(NAME .. "ChartLeft", chart, T.FONT_SMALL, T.MUTED)
    left:SetAnchor(TOPLEFT, chart, BOTTOMLEFT, 50, 2)
    left:SetText(string.format(S.SECOND_N, 1))
    chartParts.right = Label(NAME .. "ChartRight", chart, T.FONT_SMALL, T.MUTED)
    chartParts.right:SetAnchor(TOPRIGHT, chart, BOTTOMRIGHT, 0, 2)
    local legend = Label(NAME .. "ChartLegend", chart, T.FONT_SMALL, T.MUTED)
    legend:SetAnchor(TOP, chart, BOTTOM, 0, 2)
    legend:SetText(string.format("|c%s%s|r   |c%s%s|r   %s", T.HEX.GOOD, S.LEGEND_GOOD, T.HEX.ORANGE, S.LEGEND_SLOW,
        S.LEGEND_HOVER))
    chartParts.arrive = T.Rect(NAME .. "ChartArrive", chart, T.TEXT, DL_CONTROLS, 3)
    chartParts.arrive:SetDimensions(2, CHART_H + 6)
    chartParts.arrive:SetAlpha(0.6)
    chartParts.arriveText = Label(NAME .. "ChartArriveText", chart, T.FONT_SMALL, T.TEXT)
    chartParts.arriveText:SetAnchor(BOTTOMLEFT, chartParts.arrive, TOPLEFT, 4, 0)
    chartParts.arriveText:SetText(S.YOU_ARRIVED)
end

local function BuildList(view)
    local T = C.Theme
    header = WINDOW_MANAGER:CreateControl(NAME .. "Header", view.page, CT_CONTROL)
    header:SetHeight(ROW_H)
    local line = T.Rect(NAME .. "HeaderLine", header, T.EDGE, DL_CONTROLS, 0)
    line:SetAnchor(BOTTOMLEFT, header, BOTTOMLEFT, 0, 0)
    line:SetAnchor(BOTTOMRIGHT, header, BOTTOMRIGHT, 0, 0)
    line:SetHeight(1)
    for i = 1, 6 do
        local head = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Head" .. i, header, "FurysQualityOfLifeChecker_SpeedHead")
        head:SetFont(T.Font(T.FONT_HEADER))
        T.Paint(head, T.BLUE)
        head.furyIndex = i
        heads[i] = head
    end
    list = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "List", view.page, "ZO_ScrollList")
    ZO_ScrollList_AddDataType(list, 1, "FurysQualityOfLifeChecker_SpeedRow", ROW_H, SetupRow)
end

local function BuildPane(view)
    local T = C.Theme
    pane = WINDOW_MANAGER:CreateControl(NAME .. "Pane", view.page, CT_CONTROL)
    pane:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, PAD, -FOOT_H)
    pane:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -FOOT_H)
    pane:SetHeight(DETAIL_H)
    local edge = T.Rect(NAME .. "PaneLine", pane, T.EDGE, DL_CONTROLS, 0)
    edge:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 0)
    edge:SetAnchor(TOPRIGHT, pane, TOPRIGHT, 0, 0)
    edge:SetHeight(1)
    detail.title = Label(NAME .. "PaneTitle", pane, T.FONT_BOLD, T.TEXT)
    detail.title:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 8)
    detail.all = T.Button(NAME .. "PaneAll", pane, S.ALL_FUNCTIONS, function()
        local sv = C.SV()
        sv.speedShow, sv.speedAddon = "functions", chosenKey or "all"
        search.edit:SetText("")
        C.Refresh()
    end, S.ALL_FUNCTIONS_TIP)
    T.FitButton(detail.all)
    detail.all:SetAnchor(TOPRIGHT, pane, TOPRIGHT, 0, 4)
    detail.none = Label(NAME .. "PaneNone", pane, T.FONT_BODY, T.MUTED)
    detail.none:SetAnchor(TOPLEFT, detail.title, BOTTOMLEFT, 0, 12)
    detail.none:SetText(S.NO_FUNCS)
    local titles = { name = S.COL_FN_NAME, where = S.COL_WHERE, own = S.COL_OWN, calls = S.COL_CALLS,
                     link = S.COL_CODE_CHECK }
    detail.head = WINDOW_MANAGER:CreateControl(NAME .. "PaneHead", pane, CT_CONTROL)
    detail.head:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 36)
    detail.head:SetAnchor(TOPRIGHT, pane, TOPRIGHT, 0, 36)
    detail.head:SetHeight(24)
    detail.heads = {}
    for i, col in ipairs(FN_COLS) do
        local head = Label(NAME .. "PaneHead" .. i, detail.head, T.FONT_SMALL, T.BLUE)
        head:SetText(titles[col.id])
        head:SetHorizontalAlignment(col.num and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
        detail.heads[i] = head
    end
    local previous = detail.head
    for i = 1, FN_ROWS do
        local row = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Fn" .. i, pane, "FurysQualityOfLifeChecker_SpeedFn")
        row:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, 0)
        row:SetAnchor(TOPRIGHT, previous, BOTTOMRIGHT, 0, 0)
        row:SetHeight(ROW_H)
        T.Paint(row:GetNamedChild("Back"), T.STRIPE)
        T.Paint(row:GetNamedChild("Highlight"), T.HOVER)
        row:GetNamedChild("Back"):SetHidden(i % 2 == 0)
        for j = 1, #FN_COLS do
            local label = row:GetNamedChild("C" .. j)
            label:SetFont(T.Font(LibFury.FONT_16))
            label:SetHorizontalAlignment(FN_COLS[j].num and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
        end
        fnRows[i] = row
        previous = row
    end
end

-- Where the pane's columns go, for its width now.
local function LayoutPane()
    local places = Place(FN_COLS, pane:GetWidth())
    for i = 1, #FN_COLS do
        detail.heads[i]:ClearAnchors()
        detail.heads[i]:SetAnchor(LEFT, detail.head, LEFT, places[i].x + 6, 0)
        detail.heads[i]:SetWidth(places[i].w - 12)
        for _, row in ipairs(fnRows) do
            local label = row:GetNamedChild("C" .. i)
            label:ClearAnchors()
            label:SetAnchor(LEFT, row, LEFT, places[i].x + 6, 0)
            label:SetDimensions(places[i].w - 12, ROW_H)
        end
    end
end

local function Build(view)
    local T = C.Theme
    win = view.win
    BuildBars(view)
    summary = Label(NAME .. "Summary", view.page, T.FONT_BODY, T.TEXT)
    summary:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, SUM_Y)
    summary:SetAnchor(TOPRIGHT, win, TOPRIGHT, -PAD, SUM_Y)
    summary:SetMaxLineCount(1)
    summary:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    BuildChart(view)
    BuildList(view)
    BuildPane(view)
    footLabel = Label(NAME .. "Foot", view.page, T.FONT_SMALL, T.MUTED)
    footLabel:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, PAD, -10)
    footLabel:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -10)
    footLabel:SetMaxLineCount(2)
    footLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    empty = T.EmptyState(NAME .. "Empty", view.page, S.RECORD, C.RecordOrStop, S.RECORD_TIP_PLAIN)
    empty.label:SetWidth(560)
end

-- Filling
local function FillLength()
    local choices = {}
    for _, n in ipairs(LENGTHS) do choices[#choices + 1] = { id = n, label = string.format(S.N_SECONDS, n) } end
    C.Theme.SetDrop(drops.length, { prefix = S.LENGTH_PREFIX, choices = choices, value = C.SV().recordSeconds,
        allId = false, tip = S.LENGTH_TIP, onPick = function(n) C.SV().recordSeconds = n C.Refresh() end })
end

local function FillDrops(run, show)
    local T = C.Theme
    local sv = C.SV()
    local showChoices = {}
    for _, id in ipairs(SHOWS) do showChoices[#showChoices + 1] = { id = id, label = S[SHOW_NAMES[id]] } end
    T.SetDrop(drops.show, { prefix = S.SHOW_WHAT_PREFIX, choices = showChoices, value = show, allId = false,
        tip = S.SPEED_SHOW_TIP, onPick = function(id) sv.speedShow = id C.Refresh() end })

    local runChoices, compareChoices = {}, { { id = 0, label = S.NONE } }
    for _, r in ipairs(R.Runs()) do
        runChoices[#runChoices + 1] = { id = r.time, label = R.Label(r) }
        if r ~= run then compareChoices[#compareChoices + 1] = { id = r.time, label = R.Label(r) } end
    end
    T.SetDrop(drops.run, { prefix = S.RUN_PREFIX, choices = runChoices, value = run.time, allId = false,
        tip = S.RUN_TIP, onPick = function(id)
            sv.runId = id
            if sv.compareId == id then sv.compareId = 0 end
            C.Refresh()
        end })
    T.SetDrop(drops.compare, { prefix = S.COMPARE_PREFIX, choices = compareChoices, value = sv.compareId or 0,
        allId = 0, tip = S.COMPARE_TIP, onPick = function(id) sv.compareId = id C.Refresh() end })

    local addonChoices, seen = {}, {}
    for _, f in ipairs(run.funcs) do
        if not seen[f.k] then
            seen[f.k] = true
            addonChoices[#addonChoices + 1] = { id = f.k, label = Title(run, f.k) }
        end
    end
    table.sort(addonChoices, function(a, b) return zo_strlower(a.label) < zo_strlower(b.label) end)
    table.insert(addonChoices, 1, { id = "all", label = S.ALL_ADDONS })
    if sv.speedAddon ~= "all" and not seen[sv.speedAddon] then sv.speedAddon = "all" end
    T.SetDrop(drops.addon, { prefix = S.ADDON_PREFIX, choices = addonChoices, value = sv.speedAddon, allId = "all",
        tip = S.SPEED_ADDON_TIP, onPick = function(id) sv.speedAddon = id C.Refresh() end })
    drops.compare:SetHidden(show ~= "addons" or #compareChoices < 2)
    drops.addon:SetHidden(show ~= "functions")
end

-- "Recorded: 60 s · 71 FPS on average · Worst second (s 12): 38 FPS · Addon and game UI work: 4.7 s"
local function FillSummary(run)
    local frames, seconds = 0, 0
    for sec, s in ipairs(run.secs) do
        -- the last second is cut short by the stop
        if sec < #run.secs or #run.secs == 1 then
            frames, seconds = frames + s.fps, seconds + 1
        end
    end
    local recorded = string.format(S.N_SECONDS, run.seconds or 0)
    local parts = { string.format(run.kind == "login" and S.SUM_LOGIN or S.SUM_RECORDED, recorded) }
    if seconds > 0 then parts[#parts + 1] = string.format(S.SUM_FPS, zo_round(frames / seconds)) end
    if (run.worst or 0) > 0 then parts[#parts + 1] = string.format(S.SUM_WORST, run.worst, run.worstFps) end
    parts[#parts + 1] = string.format(S.SUM_LUA, C.Sec(run.total))
    summary:SetText(table.concat(parts, "  ·  "))
end

-- The pane: up to five of the chosen addon's slowest functions, with the Code check finding on their lines.
local function FillPane(run)
    local T = C.Theme
    local key = chosenKey
    detail.title:SetText(string.format(S.DETAIL_TITLE, key and Title(run, key) or ""))
    local n = 0
    for _, f in ipairs(run.funcs) do
        if f.k == key and n < FN_ROWS then
            n = n + 1
            local row, link = fnRows[n], C.FindingFor(run, f)
            local name = string.match(f.n or "", "^(.-) %([^()]+:%d+%)$") or f.n or "?"
            local file, line = Where(f)
            row.furyFn, row.furyLink = f, link
            row:SetHidden(false)
            row:GetNamedChild("C1"):SetText(Shown(name))
            row:GetNamedChild("C2"):SetText(file and string.format(S.FILE_LINE, Shown(file), line) or "-")
            row:GetNamedChild("C3"):SetText(C.Ms(f.own))
            row:GetNamedChild("C4"):SetText(T.Num(f.calls))
            row:GetNamedChild("C5"):SetText(link and link.text or "-")
            for j = 1, 4 do T.Paint(row:GetNamedChild("C" .. j), j == 1 and T.TEXT or T.SUB) end
            T.Paint(row:GetNamedChild("C5"), link and T.BLUE or T.MUTED)
        end
    end
    for i = n + 1, FN_ROWS do
        fnRows[i].furyFn, fnRows[i].furyLink = nil, nil
        fnRows[i]:SetHidden(true)
    end
    detail.none:SetHidden(n > 0)
    detail.head:SetHidden(n == 0)
    detail.all:SetHidden(n == 0)
    LayoutPane()
end

local function LayoutHeads()
    local s = SortOf(ShowOf())
    local places = Place(cols, list:GetWidth() - 16)
    for i = 1, 6 do
        local head, col = heads[i], cols[i]
        head:SetHidden(col == nil)
        if col then
            head:ClearAnchors()
            head:SetAnchor(LEFT, header, LEFT, places[i].x + 6, 0)
            head:SetDimensions(places[i].w - 12, ROW_H)
            head:SetHorizontalAlignment(col.num and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
            head:SetText(C.Theme.HeadText(col.title, col.id == s.col, s.desc))
        end
    end
end

-- The record button and the status line follow the recorder, also while the counting runs.
function C.SpeedStatus()
    if not buttons.record or buttons.record:IsHidden() or not win or win:IsHidden() then return end
    local T = C.Theme
    local state = R.State()
    local text = ""
    if state == "recording" then
        text = S.STATUS_RECORDING
    elseif state == "counting" then
        text = string.format(S.STATUS_COUNTING, zo_round(R.Progress() * 100))
    end
    buttons.record:SetText(RecordText())
    buttons.record:SetEnabled(state ~= "counting")
    buttons.reload:SetEnabled(state == "idle")
    T.FitButton(buttons.record)
    statusLabel:SetText(text)
    statusLabel:SetHidden(text == "")
    -- while it records or counts, the status line takes the place of Copy fix list
    buttons.fixList:SetHidden(state ~= "idle" or not R.Shown())
end

local function Tick()
    if not win or win:IsHidden() or R.State() == "idle" then
        ticking = false
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Tick")
        if win and not win:IsHidden() then C.RefreshView("speed") end
        return
    end
    C.SpeedStatus()
end

local function Filtered(run, show)
    local sv = C.SV()
    local rows
    if show == "functions" then
        rows = FunctionRows(run, sv.speedAddon)
    elseif show == "seconds" then
        rows = SecondRows(run)
    else
        local before = sv.compareId ~= 0 and R.Find(sv.compareId) or nil
        rows = AddonRows(run, before)
    end
    rows = C.Theme.SearchRows(rows, search:GetSearch(), function(row)
        local words = {}
        for _, col in ipairs(cols) do words[#words + 1] = row.cells[col.id] or "" end
        return table.concat(words, " ")
    end)
    local s = SortOf(show)
    local sortCol
    for _, col in ipairs(cols) do
        if col.id == s.col then sortCol = col end
    end
    if not sortCol then
        s.col, s.desc = DEFAULT_SORT[show].col, DEFAULT_SORT[show].desc
        sortCol = cols[1]
        for _, col in ipairs(cols) do
            if col.id == s.col then sortCol = col end
        end
    end
    return C.Theme.SortRows(rows, function(row) return row.vals[sortCol.id] end, s.desc)
end

-- Where the list goes: under the chart in Seconds, over the pane in Addons.
local function PlaceList(show)
    local top = show == "seconds" and (CHART_Y + CHART_H + 40) or LIST_Y
    header:ClearAnchors()
    header:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, top)
    header:SetAnchor(TOPRIGHT, win, TOPRIGHT, -PAD, top)
    list:ClearAnchors()
    list:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 2)
    list:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -(FOOT_H + (show == "addons" and DETAIL_H + 8 or 0)))
end

local function ShowParts(hasRun, show)
    for _, d in pairs(drops) do d:SetHidden(not hasRun) end
    drops.length:SetHidden(false)
    buttons.copy:SetHidden(not hasRun)
    buttons.fixList:SetHidden(not hasRun or R.State() ~= "idle")
    search:SetHidden(not hasRun)
    summary:SetHidden(not hasRun)
    header:SetHidden(not hasRun)
    list:SetHidden(not hasRun)
    chart:SetHidden(not hasRun or show ~= "seconds")
    pane:SetHidden(not hasRun or show ~= "addons")
end

local function Refresh(view)
    local T = C.Theme
    local sv = C.SV()
    if R.State() ~= "idle" and not ticking then
        ticking = true
        EVENT_MANAGER:RegisterForUpdate(NAME .. "Tick", STATUS_MS, Tick)
    end
    FillLength()
    local run = R.Shown()
    local show = ShowOf()
    ShowParts(run ~= nil, show)
    if not run then
        footLabel:SetText(S.SPEED_FOOT)
        T.ShowEmpty(empty, S.SPEED_EMPTY)
        empty.button:SetHidden(R.State() ~= "idle")
        C.LayoutBar(view, {}, { buttons.record, buttons.reload })
        T.LayoutBar(bar2, { drops.length }, {})
        C.SpeedStatus()
        return
    end
    T.ShowEmpty(empty, nil)
    FillDrops(run, show)
    FillSummary(run)
    local before = show == "addons" and sv.compareId ~= 0 and R.Find(sv.compareId) or nil
    cols = Columns(show, before ~= nil)
    PlaceList(show)
    C.LayoutBar(view, { drops.show, drops.run }, { buttons.record, buttons.reload, buttons.copy })
    T.LayoutBar(bar2, { drops.compare, drops.addon, drops.length, search }, { buttons.fixList })
    if show == "seconds" then DrawChart(run) end
    shownRows = Filtered(run, show)

    -- the pane keeps its addon while that addon is in the list, else it takes the busiest
    local stillThere = false
    for _, row in ipairs(shownRows) do
        if row.key and row.key == chosenKey then stillThere = true end
    end
    if not stillThere then chosenKey = shownRows[1] and shownRows[1].key end
    if show == "addons" then FillPane(run) end

    LayoutHeads()
    ZO_ScrollList_Clear(list)
    local data = ZO_ScrollList_GetDataList(list)
    for i, row in ipairs(shownRows) do
        data[#data + 1] = ZO_ScrollList_CreateDataEntry(1, { row = row, index = i })
    end
    ZO_ScrollList_Commit(list)

    local note = S.NOTE_ADDONS
    if show == "functions" then
        note = S.NOTE_FUNCTIONS
    elseif show == "seconds" then
        note = S.NOTE_SECONDS
    elseif before then
        note = S.NOTE_COMPARE
    end
    footLabel:SetText(note)
    C.SpeedStatus()
end

local function Layout()
    if not R.Shown() then return end
    LayoutHeads()
    ZO_ScrollList_RefreshVisible(list)
    if ShowOf() == "seconds" then DrawChart(R.Shown()) end
    if ShowOf() == "addons" then LayoutPane() end
end

-- Copy list: what the list shows now as text, with tabs between the columns.
function C.CopySpeed()
    local run = R.Shown()
    if not run then return end
    local out = { table.concat({ C.title, R.Label(run), string.format(S.N_SECONDS, run.seconds or 0), C.Sec(run.total) },
        "\t") }
    local titles = {}
    for _, col in ipairs(cols) do titles[#titles + 1] = col.title end
    out[#out + 1] = table.concat(titles, "\t")
    for _, row in ipairs(shownRows) do
        local cells = {}
        for _, col in ipairs(cols) do cells[#cells + 1] = C.Theme.PlainText((string.gsub(row.cells[col.id] or "", "\t", " "))) end
        out[#out + 1] = table.concat(cells, "\t")
    end
    C.ShowCopy(S.COPY_LIST, table.concat(out, "\n"))
end

C.AddView({ id = "speed", label = "VIEW_SPEED", build = Build, refresh = Refresh, layout = Layout })

-- Copy fix list: for the addon picked in Addon, else for the one whose functions the pane shows.
function C.CopySpeedFixList()
    local sv = C.SV()
    local key = sv.speedAddon
    if key == "all" then key = ShowOf() == "addons" and chosenKey or nil end
    if not key or string.sub(key, 1, 1) == "@" then
        C.Theme.Note(S.FIX_LIST_PICK)
        return
    end
    local rows, results = {}, C.Results()
    for _, row in ipairs(results and C.CodeRows(results) or {}) do
        if zo_strlower(row.addon) == zo_strlower(key) then rows[#rows + 1] = row end
    end
    table.sort(rows, function(a, b)
        if a.level ~= b.level then return a.level < b.level end
        if a.file ~= b.file then return a.file < b.file end
        return a.line < b.line
    end)
    C.CopyFixList(rows, { key })
end
