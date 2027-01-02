-- Fury's DPS Toolset - what a fight looks like on the Fights tab. The tab itself is LibFury's (Fights.lua there), the
-- same for every role; the parts here can show in the other role toolsets too.

local DT = FurysDPSToolset
local Report = DT.Report

local Mark = LibFury.RoleTest.Mark

-- The graph: bars = damage per second in each stretch of the fight, line = your DPS so far. One per window.
local GRAPH_H, PAD_L, PAD_B, MAX_BARS = 190, 56, 22, 130
local charts = {}

local function NiceStep(top)
    local step = 10000
    for _, candidate in ipairs({ 10000, 20000, 25000, 50000, 100000, 200000, 250000, 500000, 1000000 }) do
        step = candidate
        if top / candidate <= 5 then break end
    end
    return step
end

-- The stretches of the fight as bars: { { dps, soFar, seconds }, ... } and the highest. More than fit on the graph:
-- neighbours are added together.
local function Bars(rec)
    local series, stretch = rec.series, rec.seriesMs / 1000
    local group = math.ceil(#series / MAX_BARS)
    local bars, total, top = {}, 0, 0
    for start = 1, #series, group do
        local sum, stop = 0, math.min(start + group - 1, #series)
        for i = start, stop do sum = sum + series[i] end
        total = total + sum
        local seconds = stop * stretch
        local bar = { dps = sum / ((stop - start + 1) * stretch), soFar = total / seconds, seconds = seconds }
        bars[#bars + 1] = bar
        top = math.max(top, bar.dps)
    end
    return bars, top
end

local function DrawChart(chart, rec, wide)
    local T = DT.Theme
    chart:Clear()
    local bars, top = Bars(rec)
    local step = NiceStep(math.max(top, 1))
    local max = math.max(math.ceil(top / step), 1) * step
    local box = { x = PAD_L, y = 8, w = wide - PAD_L - 8, h = GRAPH_H - PAD_B - 8 }
    local scale = chart:Grid(box, 0, max, step)
    local width = box.w / #bars
    local points = {}
    for index, bar in ipairs(bars) do
        local x = box.x + (index - 1) * width
        local yTop = scale(bar.dps)
        chart:Rect(x, yTop, math.max(width - 1, 1), box.y + box.h - yTop, T.BLUE, 0.7)
        points[index] = { x + width / 2, scale(bar.soFar) }
    end
    chart:Path(points, T.WARN, 2)
    -- time marks under the graph: start, middle, end
    local seconds = bars[#bars].seconds
    chart:Text(box.x, box.y + box.h + 4, "0:00", { color = T.MUTED })
    chart:Text(box.x + box.w / 2, box.y + box.h + 4, DT.Clock(seconds * 500), { color = T.MUTED, align = "center" })
    chart:Text(box.x + box.w, box.y + box.h + 4, DT.Clock(seconds * 1000), { color = T.MUTED, align = "right" })
end

local function Graph(lines, rec)
    if not rec.series or #rec.series < 2 then return end
    lines.Add(GetString(SI_LIBFURY_FIGHT_GRAPH), "title")
    lines.Add(GetString(SI_FURYSDPSTOOLSET_GRAPH_NOTE), "sub")
    local win = lines.win
    local chart = charts[win]
    if not chart then
        chart = LibFury.Chart.New(win:GetName() .. "DpsGraph", win.child, DT.Theme)
        chart.control:SetDimensions(win.lineWidth, GRAPH_H)
        charts[win] = chart
    end
    if chart.rec ~= rec then DrawChart(chart, rec, win.lineWidth) end
    chart.rec = rec
    lines.Control(chart.control, 8)
end

-- The short version of a fight: the lines as sentences.
local function Brief(lines, rec)
    for _, line in ipairs(Report.Lines(rec)) do lines.Add(Mark(line.ok) .. line.text) end
end

-- Your numbers: the damage, then the lines with your number and the aim.
local function Numbers(lines, rec)
    local T = DT.Theme
    lines.Add(GetString(SI_LIBFURY_YOUR_NUMBERS), "title")
    if rec.bossDmg then lines.Add(GetString(SI_FURYSDPSTOOLSET_BOSS_DMG_NOTE), "sub") end
    lines.Heads("", GetString(SI_LIBFURY_H_TOTAL), GetString(SI_LIBFURY_H_PER_SECOND))
    lines.Row(GetString(SI_LIBFURY_DAMAGE), { false, T.Short(rec.dmg), T.Num(zo_round(rec.dps)) },
        string.format(GetString(SI_FURYSDPSTOOLSET_N_DPS), T.Num(zo_round(rec.dps))))
    Report.Rows(lines, rec)
end

-- What you kept up: a row for each effect on your bars that lasts.
local function KeptUp(lines, rec)
    local AIM = Report.AIM
    lines.Add(GetString(SI_LIBFURY_KEPT_UP), "title")
    if #rec.keep == 0 then return lines.Add(GetString(SI_FURYSDPSTOOLSET_NOTHING_TO_KEEP), "sub") end
    lines.Heads(GetString(SI_LIBFURY_H_CASTS), GetString(SI_FURYSDPSTOOLSET_COL_LASTS), GetString(SI_LIBFURY_TRK_H_UP))
    for _, k in ipairs(rec.keep) do
        local lasts = string.format(GetString(SI_LIBFURY_SECONDS_SHORT), zo_round(k.dur / 1000))
        lines.Row(k.name, { tostring(k.n), { lasts, "sub" }, { DT.Pct(k.pct), LibFury.Roles.UpKind(k.pct) } }, k.n > 0 and k.drops
            and string.format(GetString(SI_FURYSDPSTOOLSET_FIX_DOWN_DETAIL), k.drops, DT.Theme.Fmt("%.1f", (k.longDrop or 0) / 1000),
                zo_round(k.dur / 1000)) or nil)
    end
end

local function Fix(lines, rec)
    lines.Add(GetString(SI_LIBFURY_WHAT_TO_FIX), "title")
    DT.Sheets.FixLines(lines, rec)
end

-- Two buttons that open the sheets of the fight.
local SHEETS = {
    { SI_FURYSDPSTOOLSET_SHEET_1_SHORT, SI_FURYSDPSTOOLSET_SHEET_1_TIP },
    { SI_FURYSDPSTOOLSET_SHEET_2_SHORT, SI_FURYSDPSTOOLSET_SHEET_2_TIP },
}
local sheetRows = {}
local function Sheets(lines, rec)
    local win = lines.win
    local row = sheetRows[win]
    if not row then
        local name = win:GetName() .. "DpsSheets"
        row = WINDOW_MANAGER:CreateControl(name, win.child, CT_CONTROL)
        row:SetDimensions(win.lineWidth, 30)
        for number, sheet in ipairs(SHEETS) do
            local button = DT.Theme.Button(name .. number, row, GetString(sheet[1]), function() DT.Sheets.Show(row.rec, number) end,
                GetString(sheet[2]))
            button:SetDimensions(110, 28)
            button:SetAnchor(LEFT, row, LEFT, (number - 1) * 120, 0)
        end
        sheetRows[win] = row
    end
    row.rec = rec
    lines.Add(GetString(SI_FURYSDPSTOOLSET_SHEETS), "title")
    lines.Control(row, 6)
end

LibFury.Roles.Fights(DT, {
    head = Report.Head,
    brief = Brief,
    post = function(rec) return string.format(GetString(SI_FURYSDPSTOOLSET_N_DPS), DT.Theme.Num(zo_round(rec.dps))) end,
    parts = {
        { key = "fix", name = SI_LIBFURY_WHAT_TO_FIX, draw = Fix },
        { key = "lines", name = SI_LIBFURY_YOUR_NUMBERS, draw = Numbers },
        { key = "replay", name = SI_FURYSDPSTOOLSET_REPLAY, draw = DT.Replay.Draw },
        { key = "kept", name = SI_LIBFURY_KEPT_UP, draw = KeptUp },
        { key = "graph", name = SI_LIBFURY_FIGHT_GRAPH, draw = Graph },
        { key = "skills", name = SI_LIBFURY_YOUR_SKILLS, draw = DT.Did.Draw },
        { key = "sheets", name = SI_FURYSDPSTOOLSET_SHEETS, draw = Sheets },
    },
})
DT.Fight.OnEnd(DT.Fights.Ended)
