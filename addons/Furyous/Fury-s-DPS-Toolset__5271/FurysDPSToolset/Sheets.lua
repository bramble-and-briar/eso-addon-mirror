-- Fury's DPS Toolset - the two sheets of a fight
-- The two pages guilds ask for as proof of a parse, laid out the way players already read them:
--   Sheet 1  Skill timings: per bar, each skill's casts, weave, misses, time between casts and
--            how long its effect lasts; the totals; what you wore and ran
--   Sheet 2  Damage and stats: DPS, where the damage went, resources each second, your stats in
--            the fight and at their highest, what fired by itself, buffs and debuffs, damage by skill
-- Every heading has a ? that says in plain words what the number is and what good looks like,
-- and "Explain this sheet" lists the same notes with what this run says. Numbers that need work
-- are colored. One window; the two sheets are its two pages.

local DT = FurysDPSToolset
local SH = {}
DT.Sheets = SH

local NAME = "FurysDPSToolset_Sheet"
local W, H = 1040, 820
local ROW = 20
local HELP = " |t16:16:/esoui/art/miscellaneous/help_icon.dds|t"
local WEAVE_WARN, WEAVE_BAD = 200, 300
local MISS_WARN, MISS_BAD = 3, 8

local win, explainWin
local panels = {}
local rec, page = nil, 1

local function Pct(share) return DT.Pct(share) end
local function Pct1(share) return DT.Theme.Fmt("%.1f%%", (share or 0) * 100) end
local function Sec(ms) return DT.Sec(ms) end
local function S1(ms) return DT.Theme.Fmt("%.1f", (ms or 0) / 1000) end

------------------------------------------------------------------------------
-- A panel: rows of cells in columns, titles, and wrapped lines, flowing down.
------------------------------------------------------------------------------
local function NewPanel(key, x, w)
    local T = DT.Theme
    local p = { n = 0, t = 0, y = 0, w = w, cells = {}, texts = {} }
    local host = WINDOW_MANAGER:CreateControl(NAME .. key, win, CT_CONTROL)
    host:SetDimensions(w, 10)
    p.host, p.x = host, x

    local function Cell(text, cx, cw, right, color, font, tip)
        p.n = p.n + 1
        local label = p.cells[p.n]
        if not label then
            label = WINDOW_MANAGER:CreateControl(NAME .. key .. "C" .. p.n, host, CT_LABEL)
            label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            label:SetMaxLineCount(1)
            p.cells[p.n] = label
        end
        label:SetFont(T.Font(font or LibFury.FONT_16))
        label:SetDimensions(cw, ROW)
        label:SetHorizontalAlignment(right and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
        T.Paint(label, color or T.TEXT)
        label:SetText(text)
        label:ClearAnchors()
        label:SetAnchor(TOPLEFT, host, TOPLEFT, cx, p.y)
        label:SetHidden(false)
        label:SetMouseEnabled(tip ~= nil)
        if tip then T.Tip(label, tip) end
        return label
    end

    function p.Reset(y)
        p.n, p.t, p.y = 0, 0, 0
        host:ClearAnchors()
        host:SetAnchor(TOPLEFT, win, TOPLEFT, p.x, y)
    end
    -- cols: { { width, right-aligned }, ... }
    function p.Cols(cols) p.cols = cols end
    -- cells: one text per column (nil leaves it empty); looks: column -> "bad", "warn", "good", "sub";
    -- tips: column -> tip (the cell then shows a ?)
    function p.Row(cells, looks, tips, head)
        local cx = 0
        for i, col in ipairs(p.cols) do
            local text = cells[i]
            if text ~= nil then
                local look = looks and looks[i]
                local color = head and T.BLUE or (look == "bad" and T.BAD) or (look == "warn" and T.WARN)
                    or (look == "good" and T.GOOD) or (look == "sub" and T.SUB) or T.TEXT
                local tip = tips and tips[i]
                Cell(tostring(text) .. (tip and HELP or ""), cx, col[1], col[2], color, nil, tip)
            end
            cx = cx + col[1] + 8
        end
        p.y = p.y + ROW + 2
    end
    function p.Title(text, tip, color)
        p.y = p.y + (p.y > 0 and 8 or 0)
        Cell(text .. (tip and HELP or ""), 0, w, false, color or T.BLUE, LibFury.FONT_18, tip)
        p.y = p.y + ROW + 6
    end
    function p.Big(text, sub)
        local label = Cell(text, 0, w, false, T.GOLD, "$(ANTIQUE_FONT)|36|soft-shadow-thick")
        label:SetHeight(40)
        p.y = p.y + 42
        if sub then p.Text(sub, T.SUB) end
    end
    function p.Text(text, color)
        p.t = p.t + 1
        local label = p.texts[p.t]
        if not label then
            label = WINDOW_MANAGER:CreateControl(NAME .. key .. "T" .. p.t, host, CT_LABEL)
            label:SetFont(T.Font(LibFury.FONT_15))
            label:SetWidth(w)
            p.texts[p.t] = label
        end
        T.Paint(label, color or T.SUB)
        label:SetText(text)
        label:ClearAnchors()
        label:SetAnchor(TOPLEFT, host, TOPLEFT, 0, p.y)
        label:SetHidden(false)
        p.y = p.y + label:GetTextHeight() + 4
    end
    function p.Done()
        for i = p.n + 1, #p.cells do p.cells[i]:SetHidden(true) end
        for i = p.t + 1, #p.texts do p.texts[i]:SetHidden(true) end
    end
    function p.Hide()
        p.n, p.t = 0, 0
        p.Done()
    end
    panels[key] = p
    return p
end

------------------------------------------------------------------------------
-- Sheet 1: Skill timings
------------------------------------------------------------------------------
local function GearLine(link)
    local name = zo_strformat("<<C:1>>", GetItemLinkName(link))
    local color = GetItemQualityColor(GetItemLinkDisplayQuality(link))
    local parts = { color:Colorize(name) }
    local trait = GetItemLinkTraitInfo(link)
    if trait and trait ~= ITEM_TRAIT_TYPE_NONE then parts[#parts + 1] = GetString("SI_ITEMTRAITTYPE", trait) end
    local _, header = GetItemLinkEnchantInfo(link)
    if header and header ~= "" then parts[#parts + 1] = zo_strformat("<<1>>", header) end
    return table.concat(parts, " · ")
end

local function FillOne()
    local T = DT.Theme
    local left, right = panels.left, panels.right
    left.Reset(88)
    right.Reset(88)
    left.Cols({ { 250 }, { 40, true }, { 62, true }, { 50, true }, { 56, true }, { 56, true } })
    left.Row({ GetString(SI_FURYSDPSTOOLSET_COL_SKILL), "#", GetString(SI_FURYSDPSTOOLSET_COL_WEAVE), GetString(SI_FURYSDPSTOOLSET_COL_MISS),
        GetString(SI_FURYSDPSTOOLSET_COL_TIME), GetString(SI_FURYSDPSTOOLSET_COL_LASTS) }, nil,
        { nil, GetString(SI_FURYSDPSTOOLSET_NOTE_COUNT), GetString(SI_FURYSDPSTOOLSET_NOTE_WEAVE), GetString(SI_FURYSDPSTOOLSET_NOTE_MISS),
          GetString(SI_FURYSDPSTOOLSET_NOTE_TIME), GetString(SI_FURYSDPSTOOLSET_NOTE_LASTS) }, true)
    for i, bar in ipairs(rec.bars) do
        if #bar.rows > 0 or bar.la > 0 then
            left.Title(string.format(GetString(SI_FURYSDPSTOOLSET_BAR_HEAD), i, Pct1(bar.time), Pct1(bar.dmg)), GetString(SI_FURYSDPSTOOLSET_NOTE_BAR), T.VIOLET)
            if bar.la > 0 then
                left.Row({ GetString(SI_FURYSDPSTOOLSET_LIGHT_ATTACK), bar.la, Sec(bar.wait) }, { [3] = "sub" })
            end
            for _, row in ipairs(bar.rows) do
                local looks = {}
                if row.weave >= WEAVE_BAD then looks[3] = "bad" elseif row.weave >= WEAVE_WARN then looks[3] = "warn" end
                if not rec.heavyBuild then
                    if row.miss >= MISS_BAD then looks[4] = "bad" elseif row.miss >= MISS_WARN then looks[4] = "warn" end
                end
                if row.dur > 0 and row.time > 0 then
                    if row.time > row.dur * 1.08 then looks[5] = "bad" elseif row.time < row.dur * 0.8 then looks[5] = "warn" end
                end
                left.Row({ row.name, row.n, Sec(row.weave), row.miss, row.time > 0 and S1(row.time) or "·",
                    row.dur > 0 and zo_round(row.dur / 1000) or "·" }, looks)
            end
        end
    end
    left.Done()

    right.Cols({ { 300 }, { 104, true } })
    right.Title(GetString(SI_FURYSDPSTOOLSET_TOTALS))
    right.Row({ GetString(SI_FURYSDPSTOOLSET_WEAVING_AVERAGE), Sec(rec.weave) .. " s" },
        { [2] = rec.weave >= WEAVE_BAD and "bad" or (rec.weave >= WEAVE_WARN and "warn" or nil) }, { GetString(SI_FURYSDPSTOOLSET_NOTE_AVERAGE) })
    right.Row({ GetString(SI_FURYSDPSTOOLSET_TIME_LOST), S1(rec.lostMs) .. " s" }, nil, { GetString(SI_FURYSDPSTOOLSET_NOTE_LOST) })
    right.Row({ GetString(SI_FURYSDPSTOOLSET_WEAPON_ATTACKS), rec.lights + rec.heavies }, nil, { GetString(SI_FURYSDPSTOOLSET_NOTE_ATTACKS) })
    right.Row({ GetString(SI_FURYSDPSTOOLSET_SKILLS), rec.casts })
    if not rec.heavyBuild then
        right.Row({ GetString(SI_FURYSDPSTOOLSET_MISSES), rec.misses },
            { [2] = rec.misses > rec.casts * 0.1 and "bad" or (rec.misses > 0 and "warn" or "good") }, { GetString(SI_FURYSDPSTOOLSET_NOTE_MISS) })
    end
    for _, e in ipairs(rec.ench or {}) do
        right.Row({ string.format(GetString(SI_FURYSDPSTOOLSET_ENCHANT_ROW), e.bar, e.name), e.poison and "·" or (e.n .. " / " .. e.could) },
            { [2] = (e.poison or e.n < e.could * 0.6) and "warn" or nil }, { GetString(SI_FURYSDPSTOOLSET_NOTE_ENCHANT) })
    end
    local setup = rec.setup
    if setup then
        right.Title(GetString(SI_LIBFURY_W_GEAR))
        for _, link in ipairs(setup.gear) do right.Text(GearLine(link), T.TEXT) end
        if #setup.cp > 0 then
            right.Title(GetString(SI_LIBFURY_W_CHAMPION_STARS))
            right.Text(table.concat(setup.cp, ", "), T.TEXT)
        end
        local also = {}
        for _, name in ipairs(setup.mundus) do also[#also + 1] = name end
        if setup.food then also[#also + 1] = setup.food end
        if #also > 0 then right.Text(table.concat(also, " · "), T.TEXT) end
    end
    right.Done()
    for _, key in ipairs({ "a", "b", "c", "wide" }) do panels[key].Hide() end
end

------------------------------------------------------------------------------
-- Sheet 2: Damage and stats
------------------------------------------------------------------------------
local function FillTwo()
    local T = DT.Theme
    local a, b, c, wide = panels.a, panels.b, panels.c, panels.wide
    a.Reset(88); b.Reset(88); c.Reset(88)
    local total = math.max(rec.dmg, 1)

    a.Big(T.Num(zo_round(rec.dps)), nil)
    a.Cols({ { 150 }, { 162, true } })
    a.Row({ "DPS" }, nil, { GetString(SI_FURYSDPSTOOLSET_NOTE_DPS) }, true)
    a.Row({ GetString(SI_FURYSDPSTOOLSET_ACTIVE_TIME), DT.Clock(rec.ms) }, nil, { GetString(SI_FURYSDPSTOOLSET_NOTE_ACTIVE) })
    a.Row({ GetString(SI_FURYSDPSTOOLSET_IN_COMBAT), DT.Clock(rec.combatMs) })
    a.Row({ GetString(SI_FURYSDPSTOOLSET_DAMAGE), T.Num(rec.dmg) })
    a.Row({ GetString(SI_FURYSDPSTOOLSET_NORMAL), T.Num(rec.normal) .. " · " .. Pct1(rec.normal / total) }, nil, { GetString(SI_FURYSDPSTOOLSET_NOTE_SPLIT) })
    a.Row({ GetString(SI_FURYSDPSTOOLSET_COL_CRITICAL), T.Num(rec.crit) .. " · " .. Pct1(rec.crit / total) })
    a.Row({ GetString(SI_FURYSDPSTOOLSET_BLOCKED), T.Num(rec.blocked) })
    a.Row({ GetString(SI_FURYSDPSTOOLSET_SHIELDED), T.Num(rec.shielded) })
    a.Row({ GetString(SI_FURYSDPSTOOLSET_HITS_SPLIT), rec.hitsN .. " / " .. rec.hitsC })
    a.Title(GetString(SI_FURYSDPSTOOLSET_RESOURCES_EACH_SECOND), GetString(SI_FURYSDPSTOOLSET_NOTE_RESOURCES))
    a.Cols({ { 130 }, { 86, true }, { 86, true } })
    a.Row({ "", GetString(SI_FURYSDPSTOOLSET_GAINED), GetString(SI_FURYSDPSTOOLSET_SPENT) }, nil, nil, true)
    local RES = { { "magicka", GetString("SI_ATTRIBUTES", ATTRIBUTE_MAGICKA) }, { "stamina", GetString("SI_ATTRIBUTES", ATTRIBUTE_STAMINA) },
        { "ultimate", GetString(SI_FURYSDPSTOOLSET_ULTIMATE) } }
    for _, r in ipairs(RES) do
        local v = rec.res[r[1]]
        if v then
            local fmt = r[1] == "ultimate" and "%.1f" or "%d"
            a.Row({ r[2], DT.Theme.Fmt(fmt, v.g), DT.Theme.Fmt(fmt, v.s) },
                { [3] = (r[1] ~= "ultimate" and v.s > v.g * 1.15) and "warn" or nil })
        end
    end
    a.Done()

    b.Title(GetString(SI_FURYSDPSTOOLSET_YOUR_STATS), GetString(SI_FURYSDPSTOOLSET_NOTE_STATS))
    b.Cols({ { 150 }, { 80, true }, { 74, true } })
    b.Row({ "", GetString(SI_FURYSDPSTOOLSET_IN_THE_FIGHT), GetString(SI_FURYSDPSTOOLSET_HIGHEST) }, nil, nil, true)
    for _, s in ipairs(rec.stats) do
        local name = zo_strformat("<<1>>", GetString("SI_DERIVEDSTATS", s.stat))
        if s.stat == STAT_CRITICAL_STRIKE or s.stat == STAT_SPELL_CRITICAL then
            b.Row({ name, DT.Theme.Fmt("%.1f%%", s.avg), DT.Theme.Fmt("%.1f%%", s.max) })
        else
            b.Row({ name, T.Num(zo_round(s.avg)), T.Num(zo_round(s.max)) })
        end
    end
    if rec.critDamage then
        b.Row({ GetString(SI_FURYSDPSTOOLSET_CRITICAL_DAMAGE), zo_round(rec.critDamage.avg) .. "%", zo_round(rec.critDamage.max) .. "%" },
            { [3] = rec.critDamage.max > 125 and "warn" or nil }, { GetString(SI_FURYSDPSTOOLSET_NOTE_CRIT) })
    end
    if rec.pen then
        local armor = DT.Fight.ENEMY_ARMOR
        b.Row({ GetString(SI_FURYSDPSTOOLSET_PENETRATION), T.Num(zo_round(rec.pen.avg)), T.Num(zo_round(rec.pen.max)) },
            { [2] = rec.pen.avg > armor + 1500 and "warn" or nil }, { GetString(SI_FURYSDPSTOOLSET_NOTE_PEN) })
        b.Row({ GetString(SI_FURYSDPSTOOLSET_OVER_ARMOR), T.Num(math.max(0, zo_round(rec.pen.avg - armor))), Pct(rec.pen.overShare) },
            { [2] = rec.pen.avg > armor + 1500 and "warn" or nil })
    end
    if #(rec.ench or {}) > 0 then
        b.Title(GetString(SI_FURYSDPSTOOLSET_FIRED), GetString(SI_FURYSDPSTOOLSET_NOTE_ENCHANT))
        b.Cols({ { 170 }, { 60, true }, { 74, true } })
        b.Row({ "", GetString(SI_FURYSDPSTOOLSET_FIRED_N), GetString(SI_FURYSDPSTOOLSET_COULD_HAVE) }, nil, nil, true)
        for _, e in ipairs(rec.ench) do
            b.Row({ string.format(GetString(SI_FURYSDPSTOOLSET_ENCHANT_ROW), e.bar, e.name), e.n, e.poison and "·" or e.could },
                { [2] = (e.poison or e.n < e.could * 0.6) and "warn" or nil })
        end
    end
    b.Done()

    c.Cols({ { 200 }, { 40, true }, { 56, true } })
    local function Effects(title, list, mine)
        if #list == 0 then return end
        c.Title(title, GetString(SI_FURYSDPSTOOLSET_NOTE_BUFFS))
        c.Row({ "", "#", GetString(SI_FURYSDPSTOOLSET_UP) }, nil, nil, true)
        for _, e in ipairs(list) do
            c.Row({ e.name, e.n, Pct(e.pct) }, { [3] = mine and (e.pct < 0.75 and "bad" or (e.pct < 0.9 and "warn" or nil)) or nil })
        end
    end
    Effects(GetString(SI_FURYSDPSTOOLSET_BUFFS_ON_YOU), rec.buffs, false)
    Effects(GetString(SI_FURYSDPSTOOLSET_DEBUFFS_ON_ENEMY), rec.debuffs, false)
    c.Done()

    wide.Reset(88 + math.max(a.y, b.y, c.y) + 6)
    wide.Title(GetString(SI_FURYSDPSTOOLSET_DAMAGE_BY_SKILL), GetString(SI_FURYSDPSTOOLSET_NOTE_BY_SKILL))
    wide.Cols({ { 330 }, { 90, true }, { 120, true }, { 150, true }, { 90, true }, { 100, true } })
    wide.Row({ GetString(SI_FURYSDPSTOOLSET_COL_SKILL), GetString(SI_FURYSDPSTOOLSET_COL_SHARE), "DPS", GetString(SI_FURYSDPSTOOLSET_DAMAGE),
        GetString(SI_FURYSDPSTOOLSET_COL_HITS), GetString(SI_FURYSDPSTOOLSET_COL_CRITICAL) }, nil, nil, true)
    for _, ab in ipairs(rec.abil) do
        local name = ab.name
        if ab.rest then name = GetString(SI_FURYSDPSTOOLSET_EVERYTHING_ELSE) end
        if ab.pet then name = name .. "  " .. T.SUB:Colorize(GetString(SI_FURYSDPSTOOLSET_TAG_PET)) end
        if ab.ench then name = name .. "  " .. T.SUB:Colorize(GetString(SI_FURYSDPSTOOLSET_TAG_ENCHANT)) end
        wide.Row({ name, Pct1(ab.dmg / total), T.Num(zo_round(ab.dmg * 1000 / rec.ms)), T.Num(ab.dmg), ab.hits,
            Pct(ab.hits > 0 and ab.crits / ab.hits or 0) })
    end
    wide.Done()
    panels.left.Hide()
    panels.right.Hide()
end

------------------------------------------------------------------------------
-- Explain this sheet
------------------------------------------------------------------------------
local NOTES = {
    { { "#", SI_FURYSDPSTOOLSET_NOTE_COUNT }, { SI_FURYSDPSTOOLSET_COL_WEAVE, SI_FURYSDPSTOOLSET_NOTE_WEAVE }, { SI_FURYSDPSTOOLSET_COL_MISS, SI_FURYSDPSTOOLSET_NOTE_MISS },
      { SI_FURYSDPSTOOLSET_COL_TIME, SI_FURYSDPSTOOLSET_NOTE_TIME }, { SI_FURYSDPSTOOLSET_COL_LASTS, SI_FURYSDPSTOOLSET_NOTE_LASTS },
      { SI_FURYSDPSTOOLSET_NOTE_BAR_TITLE, SI_FURYSDPSTOOLSET_NOTE_BAR }, { SI_FURYSDPSTOOLSET_WEAVING_AVERAGE, SI_FURYSDPSTOOLSET_NOTE_AVERAGE },
      { SI_FURYSDPSTOOLSET_TIME_LOST, SI_FURYSDPSTOOLSET_NOTE_LOST }, { SI_FURYSDPSTOOLSET_WEAPON_ATTACKS, SI_FURYSDPSTOOLSET_NOTE_ATTACKS },
      { SI_FURYSDPSTOOLSET_FIRED, SI_FURYSDPSTOOLSET_NOTE_ENCHANT } },
    { { "DPS", SI_FURYSDPSTOOLSET_NOTE_DPS }, { SI_FURYSDPSTOOLSET_ACTIVE_TIME, SI_FURYSDPSTOOLSET_NOTE_ACTIVE }, { SI_FURYSDPSTOOLSET_NORMAL, SI_FURYSDPSTOOLSET_NOTE_SPLIT },
      { SI_FURYSDPSTOOLSET_RESOURCES_EACH_SECOND, SI_FURYSDPSTOOLSET_NOTE_RESOURCES }, { SI_FURYSDPSTOOLSET_YOUR_STATS, SI_FURYSDPSTOOLSET_NOTE_STATS },
      { SI_FURYSDPSTOOLSET_PENETRATION, SI_FURYSDPSTOOLSET_NOTE_PEN }, { SI_FURYSDPSTOOLSET_CRITICAL_DAMAGE, SI_FURYSDPSTOOLSET_NOTE_CRIT },
      { SI_FURYSDPSTOOLSET_FIRED, SI_FURYSDPSTOOLSET_NOTE_ENCHANT }, { SI_FURYSDPSTOOLSET_BUFFS_ON_YOU, SI_FURYSDPSTOOLSET_NOTE_BUFFS },
      { SI_FURYSDPSTOOLSET_DAMAGE_BY_SKILL, SI_FURYSDPSTOOLSET_NOTE_BY_SKILL } },
}
local FIX_LOOK = { bad = "bad", warn = "warn", good = "good" }

-- "What this run says" as lines: the fixes, worst first.
function SH.FixLines(L, record)
    for _, fix in ipairs(DT.Report.Fixes(record)) do
        L.Add(fix.title, FIX_LOOK[fix.level], 10)
        L.Add(fix.detail, "sub", 2)
    end
end

local function Explain()
    if not explainWin then
        explainWin = DT.NewWindow(NAME .. "Explain", 620, 720, GetString(SI_FURYSDPSTOOLSET_EXPLAIN), 20)
    end
    local L = DT.Lines(explainWin)
    L.Add(GetString(SI_FURYSDPSTOOLSET_EXPLAIN_INTRO), "sub")
    L.Add(GetString(SI_FURYSDPSTOOLSET_WHAT_THIS_RUN_SAYS), "title")
    SH.FixLines(L, rec)
    L.Add(GetString(page == 1 and SI_FURYSDPSTOOLSET_SHEET_1 or SI_FURYSDPSTOOLSET_SHEET_2), "title")
    for _, note in ipairs(NOTES[page]) do
        L.Add(type(note[1]) == "string" and note[1] or GetString(note[1]), "good", 10)
        L.Add(GetString(note[2]), nil, 2)
    end
    L.Done()
    DT.ShowWindow(explainWin)
end

------------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------------
local function Fill()
    local T = DT.Theme
    win.title:SetText(GetString(page == 1 and SI_FURYSDPSTOOLSET_SHEET_1 or SI_FURYSDPSTOOLSET_SHEET_2))
    win.head:SetText(DT.Report.Head(rec) .. (rec.code and (" · " .. rec.code) or ""))
    win.other:SetText(GetString(page == 1 and SI_FURYSDPSTOOLSET_SHEET_2_SHORT or SI_FURYSDPSTOOLSET_SHEET_1_SHORT))
    if page == 1 then FillOne() else FillTwo() end
end

local function Build()
    local T = DT.Theme
    win = DT.NewWindow(NAME, W, H, "")
    win.title = win:GetNamedChild("Title")
    T.Paint(win.title, T.GOLD)
    win.head = DT.Label(NAME .. "Head", win, 16, T.SUB)
    win.head:SetDimensions(W - 40, 22)
    win.head:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 56)
    NewPanel("left", 20, 560)
    NewPanel("right", 608, 412)
    NewPanel("a", 20, 320)
    NewPanel("b", 364, 320)
    NewPanel("c", 708, 312)
    NewPanel("wide", 20, W - 40)
    local explain = T.Button(NAME .. "Explain", win, GetString(SI_FURYSDPSTOOLSET_EXPLAIN), Explain, GetString(SI_FURYSDPSTOOLSET_EXPLAIN_TIP))
    explain:SetDimensions(190, 30)
    explain:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -16)
    win.other = T.Button(NAME .. "Other", win, "", function()
        page = page == 1 and 2 or 1
        Fill()
    end, GetString(SI_FURYSDPSTOOLSET_OTHER_SHEET_TIP))
    win.other:SetDimensions(120, 30)
    win.other:SetAnchor(LEFT, explain, RIGHT, 10, 0)
    local copy = T.Button(NAME .. "Copy", win, GetString(SI_FURYSDPSTOOLSET_COPY_AS_TEXT), function()
        DT.ShowText(GetString(SI_FURYSDPSTOOLSET_COPY_AS_TEXT), GetString(SI_FURYSDPSTOOLSET_COPY_HINT), DT.Report.Text(rec), true)
    end, GetString(SI_FURYSDPSTOOLSET_COPY_AS_TEXT_TIP))
    copy:SetDimensions(150, 30)
    copy:SetAnchor(LEFT, win.other, RIGHT, 10, 0)
end

local noteOpen   -- 2026.12.23.01: notes the opening for the made-ahead rule (set below)

-- Show a record's sheet (1 or 2).
function SH.Show(record, which)
    if not record then return end
    noteOpen()
    if not win then Build() end
    rec, page = record, which or 1
    Fill()
    DT.ShowWindow(win)
end

-- The window is made ahead of time, once you stand idle after login. It stays hidden until opened.
-- 2026.12.23.01 (full review B1): made ahead only when this character opened it in the last 7
-- days (LibFury 2026.12.23.03; an older LibFury makes it ahead every time). noteOpen() notes the opening.
noteOpen = LibFury.Prebuild({ function() if not win and DT.Fight.Needed() then Build() end end }, "FurysDPSToolset.sheets")
