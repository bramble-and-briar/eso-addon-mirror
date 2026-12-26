-- Fury's Addon Checker: the Freezes and crashes view. Show Freezes: every freeze the freeze catcher noted. Show
-- Sessions: the sessions Session record kept and how each one ended; the pane under the list shows the chosen one's
-- minute lines and the last things that happened, newest first. Session.lua keeps them.

local C = FurysQualityOfLifeChecker
local S = C.S

local NAME = "FurysQualityOfLifeChecker_WindowSession"
local PAD = C.PAD
local ROW_H = 26
local HEAD_Y = 136
local DETAIL_H = 250
local MAX_COLS = 8

-- What each Show lists. The columns: the one without a width takes the room that is left; num = numbers, on the
-- right, sorted high first.
local SHOWS = {
    freezes = { label = "M_FREEZES", measure = "freezes", sort = { col = "t", desc = true }, cols = {
        { id = "t", w = 150, title = "COL_WHEN" },
        { id = "ms", w = 90, num = true, title = "COL_HOW_LONG" },
        { id = "kind", w = 190, title = "COL_WHAT_STOPPED", tip = "COL_WHAT_STOPPED_TIP" },
        { id = "zone", title = "COL_ZONE" },
        { id = "combat", w = 70, title = "COL_FIGHT" },
        { id = "ping", w = 80, num = true, title = "COL_PING" },
        { id = "mb", w = 130, num = true, title = "COL_LUA_MEMORY", tip = "COL_LUA_MEMORY_TIP" },
        { id = "caught", w = 80, num = true, title = "COL_AFTER", tip = "COL_AFTER_TIP" },
    } },
    sessions = { label = "SHOW_SESSIONS", measure = "session", sort = { col = "start", desc = true }, cols = {
        { id = "start", w = 150, title = "COL_STARTED" },
        { id = "length", w = 100, num = true, title = "COL_LENGTH" },
        { id = "how", title = "COL_HOW_ENDED" },
        { id = "lines", w = 90, num = true, title = "COL_LINES", tip = "COL_LINES_TIP" },
        { id = "freezes", w = 80, num = true, title = "M_FREEZES" },
        { id = "errors", w = 80, num = true, title = "M_ERRORS" },
        { id = "zone", w = 200, title = "COL_LAST_ZONE" },
    } },
}
local SHOW_ORDER = { "freezes", "sessions" }
local KIND = { game = "FREEZE_GAME", connection = "FREEZE_CONNECTION" }
local HOW = { running = "HOW_RUNNING", logout = "HOW_LOGOUT", quit = "HOW_QUIT", reload = "HOW_RELOAD", off = "HOW_OFF",
              crash = "HOW_CRASH", afk = "HOW_AFK", closed = "HOW_CLOSED", unknown = "HOW_UNKNOWN" }
local TRAIL = { bank = "TR_BANK", bankClosed = "TR_BANK_CLOSED", guildBank = "TR_GUILD_BANK",
    guildBankClosed = "TR_GUILD_BANK_CLOSED", guildBankReady = "TR_GUILD_BANK_READY",
    guildBankAdded = "TR_GUILD_BANK_ADDED", guildBankRemoved = "TR_GUILD_BANK_REMOVED", store = "TR_STORE",
    craft = "TR_CRAFT", craftClosed = "TR_CRAFT_CLOSED", crafted = "TR_CRAFTED", quest = "TR_QUEST",
    destroyed = "TR_DESTROYED", died = "TR_DIED", loot = "TR_LOOT", bag = "TR_BAG", error = "TR_ERROR",
    window = "TR_WINDOW", world = "TR_WORLD", loading = "TR_LOADING", fightStart = "TR_FIGHT_START",
    fightEnd = "TR_FIGHT_END", freeze = "TR_FREEZE", logout = "TR_LOGOUT", quit = "TR_QUIT",
    logoutCancelled = "TR_LOGOUT_CANCELLED", reload = "TR_RELOAD", off = "TR_OFF" }

local win, bar2, list, header, detailPane, emptyOff, emptyOn
local drops, buttons, detail, heads = {}, {}, {}, {}
local search, counts, state, switch
local shownRows, chosen = {}, nil

local function Show()
    local sv = C.SV()
    if not SHOWS[sv.sessionShow] then sv.sessionShow = "sessions" end
    return SHOWS[sv.sessionShow], sv.sessionShow
end

local function Sort(showId)
    local sorts = C.SV().sessionSort
    if not sorts[showId] then sorts[showId] = ZO_ShallowTableCopy(SHOWS[showId].sort) end
    return sorts[showId]
end

-- Text from the game is shown as written: a single | would start a color or a picture in a label.
local function Shown(text) return (string.gsub(text or "", "|", "||")) end

-- A time with its seconds, in the clock the player picked.
local function Clock(ts)
    if C.Theme.Clock24() then return os.date("%H:%M:%S", ts) end
    local hour = tonumber(os.date("%H", ts))
    local shown = hour % 12
    if shown == 0 then shown = 12 end
    return shown .. os.date(":%M:%S", ts) .. GetString(hour < 12 and SI_LIBFURY_AM or SI_LIBFURY_PM)
end

-- Rows
local function FreezeRows()
    local rows = {}
    for _, f in ipairs(C.Freezes()) do
        rows[#rows + 1] = { f = f, t = f.t, ms = f.ms or 0, kind = f.kind, zone = f.zone or "", combat = f.combat,
            ping = f.ping or 0, mb = f.luaMB or 0, caught = f.caught }
    end
    return rows
end

-- The zone of the last minute line, or of the last arrival in the world when that came later.
local function LastZone(s)
    local zone, at = "", 0
    local line = s.samples and s.samples[#s.samples]
    if line then zone, at = line.zone or "", line.t or 0 end
    local trail = s.trail or {}
    for i = #trail, 1, -1 do
        if trail[i].what == "world" then
            if (trail[i].t or 0) >= at and type(trail[i].detail) == "string" then zone = trail[i].detail end
            break
        end
    end
    return zone
end

local function SessionRows()
    local rows = {}
    for _, s in ipairs(C.Sessions()) do
        local how, still = C.HowEnded(s)
        local ends = how == "running" and GetTimeStamp() or C.RecordEnd(s)
        rows[#rows + 1] = { s = s, start = s.start or 0, length = math.max(0, ends - (s.start or 0)), how = how,
            still = still, ends = ends, lines = #(s.samples or {}), freezes = s.freezes or 0, errors = s.errors or 0,
            zone = LastZone(s) }
    end
    return rows
end

local function Cell(row, id)
    local T = C.Theme
    if id == "t" or id == "start" then return T.DateTime(row[id]) end
    if id == "ms" then return C.Sec(row.ms) end
    if id == "kind" then return S[KIND[row.kind] or "FREEZE_GAME"] end
    if id == "combat" then
        if row.combat then return GetString(SI_YES) end
        return "-"
    end
    if id == "ping" then return T.Num(row.ping) .. " ms" end
    if id == "mb" then return string.format(S.MB_FROM_TO, T.Num(row.f.luaMBBefore or 0), T.Num(row.mb)) end
    if id == "caught" then return row.caught and T.Num(row.caught) or "-" end
    if id == "length" then
        return ZO_FormatTimeLargestTwo(row.length, TIME_FORMAT_STYLE_DESCRIPTIVE_MINIMAL)
    end
    if id == "how" then return S[HOW[row.how] or "HOW_UNKNOWN"] end
    if id == "lines" or id == "freezes" or id == "errors" then return T.Num(row[id]) end
    return Shown(row[id])
end

local NUMBERS = { t = true, ms = true, ping = true, mb = true, start = true, length = true, lines = true,
                  freezes = true, errors = true }

-- How a column sorts: numbers and times as numbers, the rest as text.
local function SortValue(row, id)
    if NUMBERS[id] then return row[id] end
    if id == "caught" then return row.caught or -1 end
    return zo_strlower(Cell(row, id))
end

local function CellColor(row, id)
    local T = C.Theme
    if id == "how" then
        if row.how == "crash" then return T.BAD end
        if row.how == "afk" or row.how == "closed" or row.how == "unknown" then return T.WARN end
        if row.how == "running" then return T.GOOD end
        return T.SUB
    end
    if id == "ms" or id == "kind" then return T.TEXT end
    return T.SUB
end

-- The session pane: how it ended, then its minute lines and trail, newest first.
local function TrailText(e)
    local text = TRAIL[e.what] and S[TRAIL[e.what]] or tostring(e.what)
    local more = e.detail
    if e.what == "craft" or e.what == "crafted" then
        if type(more) == "number" then
            more = GetString("SI_TRADESKILLTYPE", more)
        else
            more = nil
        end
    elseif e.what == "freeze" then
        more = S[KIND[more] or "FREEZE_GAME"]
    elseif type(more) ~= "string" then
        more = nil
    end
    if more and more ~= "" then text = text .. ": " .. more end
    if (e.n or 1) > 1 then text = text .. " " .. string.format(S.TRAIL_TIMES, C.Theme.Num(e.n)) end
    return text
end

local function LineText(m)
    local T = C.Theme
    local text = string.format(S.SAMPLE_LINE, m.zone or "", T.Num(m.fps or 0), T.Num(m.ping or 0),
        T.Fmt("%.1f", m.luaMB or 0), T.Fmt("%.1f", m.poolMB or 0))
    if m.combat then text = text .. " " .. S.SAMPLE_FIGHT end
    if (m.still or 0) >= 60 then
        text = text .. " " .. string.format(S.SAMPLE_STILL, math.floor(m.still / 60))
    end
    if (m.bag or 0) + (m.loot or 0) > 0 then
        text = text .. " " .. string.format(S.SAMPLE_ITEMS, T.Num(m.bag or 0), T.Num(m.loot or 0))
    end
    return text
end

-- { t, text } for every minute line and trail line, newest first.
local function Timeline(s)
    local lines = {}
    for i, m in ipairs(s.samples or {}) do lines[#lines + 1] = { t = m.t or 0, i = i, text = LineText(m) } end
    for i, e in ipairs(s.trail or {}) do lines[#lines + 1] = { t = e.t or 0, i = 1000 + i, text = TrailText(e) } end
    table.sort(lines, function(a, b)
        if a.t ~= b.t then return a.t > b.t end
        return a.i > b.i
    end)
    return lines
end

local function EndText(row)
    if row.how == "crash" then return string.format(S.END_CRASH, Clock(row.ends)) end
    if row.how == "afk" then return string.format(S.END_AFK, math.floor((row.still or 0) / 60)) end
    if row.how == "unknown" then return string.format(S.END_UNKNOWN, Clock(row.ends)) end
    return S["END_" .. string.upper(row.how)]
end

local function FactsText(row)
    local T = C.Theme
    return string.format(S.SESSION_FACTS, T.Num(row.lines), T.Num(row.freezes), T.Num(row.errors),
        tostring(row.s.version or "?"))
end

local function ShowDetail(row)
    detailPane:SetHidden(row == nil)
    if not row then return end
    detail.title:SetText(string.format(S.SESSION_TITLE, C.Theme.DateTime(row.start)))
    detail.when:SetText(FactsText(row))
    detail.text:SetText(EndText(row))
    local out = {}
    for _, line in ipairs(Timeline(row.s)) do out[#out + 1] = Clock(line.t) .. "   " .. Shown(line.text) end
    detail.lines:SetText(table.concat(out, "\n"))
    ZO_Scroll_ResetToTop(detail.scroll)
end

-- The list
local function PlaceCells(control, width, cols)
    local x = 0
    for i = 1, MAX_COLS do
        local label = control:GetNamedChild("C" .. i)
        local col = cols[i]
        label:SetHidden(col == nil)
        if col then
            local fixed = 0
            for j = i + 1, #cols do fixed = fixed + (cols[j].w or 0) end
            local w = col.w or math.max(120, width - x - fixed)
            label:ClearAnchors()
            label:SetAnchor(LEFT, control, LEFT, x + 6, 0)
            label:SetDimensions(w - 12, ROW_H)
            label:SetHorizontalAlignment(col.num and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
            x = x + w
        end
    end
end

local function SetupRow(control, data)
    local T = C.Theme
    local row = data.row
    local show = Show()
    control.furyRow = row
    if not control.furyReady then
        control.furyReady = true
        T.Paint(control:GetNamedChild("Back"), T.STRIPE)
        T.Paint(control:GetNamedChild("Chosen"), T.SELECT)
        T.Paint(control:GetNamedChild("Highlight"), T.HOVER)
        for i = 1, MAX_COLS do control:GetNamedChild("C" .. i):SetFont(T.Font(LibFury.FONT_16)) end
    end
    local width = list:GetWidth() - 16
    control:SetWidth(width)
    PlaceCells(control, width, show.cols)
    control:GetNamedChild("Back"):SetHidden(data.index % 2 == 0)
    control:GetNamedChild("Chosen"):SetHidden(row ~= chosen)
    control:GetNamedChild("Highlight"):SetHidden(true)
    for i, col in ipairs(show.cols) do
        local label = control:GetNamedChild("C" .. i)
        label:SetText(Cell(row, col.id))
        T.Paint(label, CellColor(row, col.id))
    end
end

function C.SessRowEnter(control)
    control:GetNamedChild("Highlight"):SetHidden(false)
    local row = control.furyRow
    if not row then return end
    if row.f then
        C.Theme.ShowTip(control, S[row.kind == "connection" and "FREEZE_CONNECTION_TIP" or "FREEZE_GAME_TIP"])
    else
        C.Theme.ShowTip(control, EndText(row))
    end
end

function C.SessRowExit(control)
    control:GetNamedChild("Highlight"):SetHidden(true)
    C.Theme.HideTip()
end

function C.SessRowClick(control, button, upInside)
    local row = control.furyRow
    if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT or not row or row.f then return end
    chosen = row
    ZO_ScrollList_RefreshVisible(list)
    ShowDetail(chosen)
end

function C.SessHeadClick(label, button, upInside)
    if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    local show, showId = Show()
    local col = show.cols[label.furyIndex]
    if not col then return end
    local s = Sort(showId)
    -- A first click on a number or a time puts the biggest or newest first.
    if s.col == col.id then
        s.desc = not s.desc
    else
        s.col, s.desc = col.id, NUMBERS[col.id] == true or col.id == "caught"
    end
    C.Refresh()
end

function C.SessHeadEnter(label)
    local col = Show().cols[label.furyIndex]
    if col and col.tip then C.Theme.ShowTip(label, S[col.tip]) end
end

function C.SessHeadExit() C.Theme.HideTip() end

local function LayoutHeads()
    local show, showId = Show()
    local width = list:GetWidth() - 16
    local s = Sort(showId)
    local x = 0
    for i = 1, MAX_COLS do
        local head, col = heads[i], show.cols[i]
        head:SetHidden(col == nil)
        if col then
            local fixed = 0
            for j = i + 1, #show.cols do fixed = fixed + (show.cols[j].w or 0) end
            local w = col.w or math.max(120, width - x - fixed)
            head:ClearAnchors()
            head:SetAnchor(LEFT, header, LEFT, x + 6, 0)
            head:SetDimensions(w - 12, ROW_H)
            head:SetHorizontalAlignment(col.num and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
            head:SetText(C.Theme.HeadText(S[col.title], col.id == s.col, s.desc))
            x = x + w
        end
    end
end

-- Copying: the freezes shown, or the chosen session with its lines, as text with tabs between the columns. Account
-- and character names are left out.
local function FreezesText()
    local T = C.Theme
    local show = SHOWS.freezes
    local out = { table.concat({ C.title, S.VIEW_SESSION, S.M_FREEZES }, "\t") }
    local titles = {}
    for _, col in ipairs(show.cols) do titles[#titles + 1] = S[col.title] end
    out[#out + 1] = table.concat(titles, "\t")
    for _, row in ipairs(shownRows) do
        local cells = {}
        for _, col in ipairs(show.cols) do
            cells[#cells + 1] = T.PlainText((string.gsub(Cell(row, col.id), "\t", " ")))
        end
        out[#out + 1] = table.concat(cells, "\t")
    end
    return table.concat(out, "\n") .. "\n"
end

local function SessionText(row)
    local T = C.Theme
    local title = string.format(S.SESSION_TITLE, T.DateTime(row.start))
    local out = { table.concat({ C.title, S.VIEW_SESSION, title }, "\t"), EndText(row), FactsText(row), "" }
    for _, line in ipairs(Timeline(row.s)) do out[#out + 1] = Clock(line.t) .. "\t" .. line.text end
    return table.concat(out, "\n") .. "\n"
end

local function CopyShown()
    local _, showId = Show()
    if showId == "freezes" then
        if #shownRows > 0 then C.ShowCopy(S.COPY_LIST, C.NoNames(FreezesText())) end
    elseif chosen then
        C.ShowCopy(S.COPY_SESSION, C.NoNames(SessionText(chosen)))
    end
end

-- Building
local function AskClear()
    local _, showId = Show()
    if showId == "freezes" then
        C.Theme.Confirm(S.CLEAR_FREEZES_TITLE, string.format(S.CLEAR_FREEZES_TEXT, C.Theme.Num(#C.Freezes())), S.CLEAR,
            function()
                C.ClearFreezes()
                C.Refresh()
            end, nil, "danger")
    else
        C.Theme.Confirm(S.CLEAR_SESSIONS_TITLE, S.CLEAR_SESSIONS_TEXT, S.CLEAR, function()
            C.ClearSessions()
            chosen = nil
            C.Refresh()
        end, nil, "danger")
    end
end

local function Switch()
    local show = Show()
    C.SetOn(show.measure, not C.IsOn(show.measure))
end

local function ClearTip()
    local _, showId = Show()
    return showId == "freezes" and S.CLEAR_FREEZES_TIP or S.CLEAR_SESSIONS_TIP
end

local function CopyTip()
    local _, showId = Show()
    return showId == "freezes" and S.COPY_LIST_TIP or S.COPY_SESSION_TIP
end

local function BuildBars(view)
    local T = C.Theme
    drops.show = T.DropDown(NAME .. "Show", view.bar)
    buttons.clear = T.Button(NAME .. "Clear", view.bar, S.CLEAR, AskClear, ClearTip)
    buttons.copy = T.Button(NAME .. "Copy", view.bar, S.COPY_LIST, CopyShown, CopyTip, "main")
    T.FitButton(buttons.clear)

    bar2 = WINDOW_MANAGER:CreateControl(NAME .. "Bar2", view.page, CT_CONTROL)
    bar2:SetAnchor(TOPLEFT, view.bar, BOTTOMLEFT, 0, 8)
    bar2:SetAnchor(TOPRIGHT, view.bar, BOTTOMRIGHT, 0, 8)
    bar2:SetHeight(30)
    search = T.SearchBox(NAME .. "Search", bar2, 220, GetString(SI_LIBFURY_W_SEARCH), function() C.Refresh() end,
        S.ROWS_SEARCH_TIP)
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
    for i = 1, MAX_COLS do
        local head = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Head" .. i, header,
            "FurysQualityOfLifeChecker_SessHead")
        head:SetFont(T.Font(T.FONT_HEADER))
        T.Paint(head, T.BLUE)
        head.furyIndex = i
        heads[i] = head
    end
    list = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "List", view.page, "ZO_ScrollList")
    ZO_ScrollList_AddDataType(list, 1, "FurysQualityOfLifeChecker_SessRow", ROW_H, SetupRow)
end

local function BuildDetail(view)
    local T = C.Theme
    detailPane = WINDOW_MANAGER:CreateControl(NAME .. "Detail", view.page, CT_CONTROL)
    detailPane:SetAnchor(TOPLEFT, win, BOTTOMLEFT, PAD, -DETAIL_H)
    detailPane:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -16)
    local edge = T.Rect(NAME .. "DetailLine", detailPane, T.EDGE, DL_CONTROLS, 0)
    edge:SetAnchor(TOPLEFT, detailPane, TOPLEFT, 0, 0)
    edge:SetAnchor(TOPRIGHT, detailPane, TOPRIGHT, 0, 0)
    edge:SetHeight(1)
    local spec = { { "title", T.FONT_BOLD, T.BLUE, 8, 1 }, { "when", T.FONT_SMALL, T.MUTED, 2, 1 },
                   { "text", T.FONT_BODY, T.TEXT, 4, 2 } }
    local previous
    for _, s in ipairs(spec) do
        local label = C.Label(NAME .. "Detail" .. s[1], detailPane, s[2], s[3])
        label:SetAnchor(TOPLEFT, previous or detailPane, previous and BOTTOMLEFT or TOPLEFT, 0, s[4])
        label:SetAnchor(TOPRIGHT, previous or detailPane, previous and BOTTOMRIGHT or TOPRIGHT, 0, s[4])
        label:SetMaxLineCount(s[5])
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        detail[s[1]] = label
        previous = label
    end
    -- The lines scroll: there can be 150 of them.
    local scroll = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Lines", detailPane, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, 6)
    scroll:SetAnchor(BOTTOMRIGHT, detailPane, BOTTOMRIGHT, 0, 0)
    local text = C.Label(NAME .. "LinesText", scroll:GetNamedChild("ScrollChild"), T.FONT_SMALL, T.SUB)
    text:SetAnchor(TOPLEFT, scroll:GetNamedChild("ScrollChild"), TOPLEFT, 0, 0)
    detail.scroll, detail.lines = scroll, text
end

local function LayoutParts()
    LayoutHeads()
    detail.lines:SetWidth(math.max(200, list:GetWidth() - 30))
end

local function Layout()
    LayoutParts()
    ZO_ScrollList_RefreshVisible(list)
end

local function Build(view)
    local T = C.Theme
    win = view.win
    BuildBars(view)
    BuildList(view)
    BuildDetail(view)
    emptyOff = T.EmptyState(NAME .. "EmptyOff", view.page, S.TURN_ON, Switch)
    emptyOff.label:SetWidth(560)
    emptyOn = T.EmptyState(NAME .. "EmptyOn", view.page)
    emptyOn.label:SetWidth(560)
end

-- Filling
local function FillBars(show, showId, rows)
    local T = C.Theme
    local sv = C.SV()
    local choices = {}
    for _, id in ipairs(SHOW_ORDER) do choices[#choices + 1] = { id = id, label = S[SHOWS[id].label] } end
    T.SetDrop(drops.show, { prefix = S.SHOW_WHAT_PREFIX, choices = choices, value = showId, allId = false,
        tip = S.SESSION_SHOW_TIP, onPick = function(id)
            sv.sessionShow = id
            chosen = nil
            C.Refresh()
        end })
    if showId == "freezes" then
        local longest = 0
        for _, row in ipairs(rows) do longest = math.max(longest, row.ms) end
        counts:SetText(string.format(S.FREEZE_COUNTS, T.Num(#rows), C.Sec(longest)))
    else
        local crashes = 0
        for _, row in ipairs(rows) do
            if row.how == "crash" then crashes = crashes + 1 end
        end
        counts:SetText(string.format(S.SESSION_COUNTS, T.Num(#rows), T.Num(crashes)))
    end
    local on = C.IsOn(show.measure)
    local prefix = showId == "freezes" and "FREEZE_" or "SESSION_"
    if on then
        state:SetText(sv.offAt and string.format(S[prefix .. "ON_UNTIL"], T.Date(sv.offAt)) or S[prefix .. "ON"])
    else
        state:SetText(S[prefix .. "OFF"])
    end
    T.Paint(state, on and T.GOOD or T.MUTED)
    switch:SetText(on and S.TURN_OFF or S.TURN_ON)
    T.FitButton(switch)
    buttons.copy:SetText(showId == "freezes" and S.COPY_LIST or S.COPY_SESSION)
    T.FitButton(buttons.copy)
end

local function Filtered(show, showId, rows)
    local T = C.Theme
    local kept = T.SearchRows(rows, search:GetSearch(), function(row)
        local words = {}
        for _, col in ipairs(show.cols) do words[#words + 1] = Cell(row, col.id) end
        return table.concat(words, " ")
    end)
    local s = Sort(showId)
    kept = T.SortRows(kept, function(row) return row.t or row.start end, true)
    return T.SortRows(kept, function(row) return SortValue(row, s.col) end, s.desc)
end

-- The list fills the page for Freezes; for Sessions it leaves room for the pane under it.
local function PlaceList(showId)
    list:ClearAnchors()
    list:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 2)
    list:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, showId == "freezes" and -16 or -(DETAIL_H + 8))
end

local function ShowEmpty(show, showId, any, shown)
    local T = C.Theme
    local on = C.IsOn(show.measure)
    local offText = (not any and not on) and S[showId == "freezes" and "FREEZE_NONE_OFF" or "SESSION_NONE_OFF"] or nil
    T.ShowEmpty(emptyOff, offText)
    if offText then
        emptyOff.button:SetText(S[showId == "freezes" and "TURN_ON_FREEZES" or "TURN_ON_SESSION"])
        T.FitButton(emptyOff.button, 180)
    end
    local onText = (not any and on) and S[showId == "freezes" and "FREEZE_NONE_ON" or "SESSION_NONE_ON"]
        or (any and not shown and S.NOTHING_MATCHES) or nil
    T.ShowEmpty(emptyOn, onText)
end

local function Refresh(view)
    local show, showId = Show()
    local rows = showId == "freezes" and FreezeRows() or SessionRows()
    FillBars(show, showId, rows)
    shownRows = Filtered(show, showId, rows)
    local any, shown = #rows > 0, #shownRows > 0
    buttons.clear:SetHidden(not any)
    buttons.copy:SetHidden(not any)
    search:SetHidden(not any)
    counts:SetHidden(not any)
    header:SetHidden(not shown)
    list:SetHidden(not shown)
    ShowEmpty(show, showId, any, shown)
    PlaceList(showId)
    C.LayoutBar(view, { drops.show }, { buttons.clear, buttons.copy })
    -- Not Layout(): the rows still on the list may be of the other Show until they are made again below.
    LayoutParts()

    -- The rows are made again on every redraw: keep the chosen session chosen.
    local was, stillThere = chosen and chosen.s, false
    for _, row in ipairs(shownRows) do
        if was and row.s == was then chosen, stillThere = row, true end
    end
    if not stillThere then chosen = showId == "sessions" and shownRows[1] or nil end
    ZO_ScrollList_Clear(list)
    local data = ZO_ScrollList_GetDataList(list)
    for i, row in ipairs(shownRows) do
        data[#data + 1] = ZO_ScrollList_CreateDataEntry(1, { row = row, index = i })
    end
    ZO_ScrollList_Commit(list)
    ShowDetail(showId == "sessions" and chosen or nil)
end

C.AddView({ id = "session", label = "VIEW_SESSION", build = Build, refresh = Refresh, layout = Layout })
