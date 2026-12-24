-- Fury's Healer Toolset - Fights (/fheal fights): the Fights tab of the Healer Toolset window
-- Your last fights (up to 10, boss fights only unless you pick all), one at a time:
--   your casting   casts per minute, early recasts, healing done and per second, overheal
--   deaths         for each death the last 5 seconds: the player's health and your heals on
--                  them, when your last heal landed, and whether they were in your heal range.
--                  The game tells addons only the hits on you, so other players' hits aren't in it.
--   kept up        what you kept up, as a share of the fight
--   synergies      the synergies you cast (the game doesn't tell addons who took them)
--   overheal       the overheal trackers you turned on
--   resources      your lowest magicka and stamina, and time spent dry
--   healing graph  (2026.12.22.03, at the top) one bar per 5 seconds of raw healing; dips under
--                  half your average in gold, deaths as red lines; a bar's tip names its time and
--                  the skill that healed most in it
--   your trackers  each tracker's time up (Trackers.lua). Shown, never judged.

local HT = FurysHealerToolset

local NAME = "FurysHealerToolset_Summary"
local shown = 1

local Clock = LibFury.Clock

local function Seconds(ms)
    return string.format(GetString(SI_FURYSHEALERTOOLSET_SECONDS_SHORT), tostring(zo_round(ms / 100) / 10))
end

local WINDOW_SECONDS = 5   -- the graph's windows (Fight.lua WINDOW_MS)

local function Pct(share) return zo_round((share or 0) * 100) .. "%" end

local KIND = {
    hot = SI_FURYSHEALERTOOLSET_KIND_HOT, buff = SI_FURYSHEALERTOOLSET_KIND_BUFF, debuff = SI_FURYSHEALERTOOLSET_KIND_DEBUFF,
    synergy = SI_FURYSHEALERTOOLSET_KIND_SYNERGY, set = SI_FURYSHEALERTOOLSET_KIND_SET,
}

-- The healing graph, one canvas per window (the Fights tab, and a card's page 2).
local charts = {}
local GRAPH_H = 210
local function Graph(L, f)
    local g = f.graph
    local win = L.win
    if not g or #g.v < 2 or not win or not win.child then return end
    local T = HT.Theme
    local most, sum = 0, 0
    for _, v in ipairs(g.v) do
        if v > most then most = v end
        sum = sum + v
    end
    if most <= 0 then return end
    L.Add(GetString(SI_FURYSHEALERTOOLSET_GRAPH_TITLE), "title")
    local chart = charts[win]
    if not chart then
        chart = LibFury.Chart.New(win:GetName() .. "Graph", win.child, T)
        charts[win] = chart
    end
    local W = win.lineWidth
    chart.control:SetDimensions(W, GRAPH_H)
    chart:Clear()
    local box = { x = 60, y = 14, w = W - 70, h = GRAPH_H - 50 }
    local scale = chart:Grid(box, 0, most, most / 2, LibFury.Chart.Short)
    local n = #g.v
    local avg = sum / n
    local slot = box.w / n
    local bw = slot > 4 and slot - 2 or slot
    local base = box.y + box.h
    local secs = WINDOW_SECONDS
    for w, v in ipairs(g.v) do
        local x = box.x + (w - 1) * slot
        local top = zo_round(scale(v))
        local from, to = Clock((w - 1) * secs * 1000), Clock(math.min(w * secs * 1000, f.ms))
        local tip
        if v > 0 then
            tip = string.format(GetString(SI_FURYSHEALERTOOLSET_GRAPH_TIP), from, to, HT.Theme.Short(v), g.top[w] ~= "" and g.top[w] or "-")
        else
            tip = string.format(GetString(SI_FURYSHEALERTOOLSET_GRAPH_TIP_NONE), from, to)
        end
        local dip = w < n and v < avg / 2
        -- an empty window still gets a thin bar to point at
        chart:Rect(zo_round(x), math.min(top, base - 2), math.max(1, bw), math.max(2, base - top), dip and T.WARN or T.VIOLET, 0.85, tip)
    end
    -- Your average: a dashed line.
    local ya = zo_round(scale(avg))
    local x = box.x
    while x < box.x + box.w do
        chart:Rect(x, ya, math.min(8, box.x + box.w - x), 1, T.TEXT, 0.8)
        x = x + 14
    end
    chart:Text(box.x + box.w, ya - 20, GetString(SI_FURYSHEALERTOOLSET_GRAPH_AVG), { color = T.SUB, align = "right", font = LibFury.FONT_14 })
    -- Deaths: a red line where each one fell.
    for _, d in ipairs(f.deaths or {}) do
        local dx = zo_round(box.x + math.min(1, d.at / math.max(f.ms, 1)) * box.w)
        chart:Rect(dx - 1, box.y, 2, box.h, T.BAD, 1, string.format(GetString(SI_FURYSHEALERTOOLSET_DIED_AT), d.who, Clock(d.at)))
        chart:Text(dx + 4, box.y, d.who, { color = T.BAD, font = LibFury.FONT_14, width = 160 })
    end
    -- Time along the bottom.
    for k = 0, 4 do
        chart:Text(zo_round(box.x + box.w * k / 4), base + 6, Clock(f.ms * k / 4), { color = T.SUB, align = "center", font = LibFury.FONT_14 })
    end
    L.Control(chart.control, 8)
    L.Add(GetString(SI_FURYSHEALERTOOLSET_GRAPH_NOTE), "sub")
end

-- The Fights tab of the Healer Toolset window (Page.lua) draws these lines. Page.lua owns the
-- Older and Newer buttons and asks HT.Fights for the place in the list.
HT.Fights = {}

function HT.Fights.Shown() return shown end
function HT.Fights.Count() return #HT.SV().fights end
function HT.Fights.Step(delta) shown = shown + delta end

-- given: a fight record to draw instead of the saved fight the tab is on (a card's page 2).
function HT.Fights.Fill(L, given)
    local fights = HT.SV().fights
    shown = zo_clamp(shown, 1, math.max(#fights, 1))
    local f = given or fights[shown]
    if not f then
        L.Add(HT.SV().summaryOn and GetString(SI_FURYSHEALERTOOLSET_NO_FIGHTS_YET) or GetString(SI_FURYSHEALERTOOLSET_SUMMARY_OFF), "sub")
        return
    end
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_FIGHT_HEAD), f.boss or f.zone, Clock(f.ms), HT.Theme.DateTime(f.time)), "sub")
    if f.build then L.Add(string.format(GetString(SI_LIBFURY_ARMORY_BUILD), f.build), "sub") end
    Graph(L, f)

    L.Add(GetString(SI_FURYSHEALERTOOLSET_YOUR_CASTING), "title")
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_CPM_LINE), zo_round(f.cpm)))
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_EARLY_LINE), f.early))
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_HEALING_LINE), HT.Theme.Short(f.healing), HT.Theme.Short(f.hps)))
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_OVERHEAL_LINE), Pct(f.overPct)))
    if f.skills then
        -- Report (2026.12.20.13): raw healing, activity, weaving, back bar.
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REP_RAW), HT.Theme.Short(f.rawHps)))
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REP_ACTIVE), Pct(f.active)))
        if f.dips > 0 then L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REP_DIPS), f.dips, Seconds(f.dipMs)), "warn") end
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REP_WOVEN), Pct(f.casts > 0 and f.woven / f.casts or 0)))
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REP_BACK), Pct(f.back)))
        L.Add(GetString(SI_FURYSHEALERTOOLSET_REP_DEPENDS), "sub")
    end

    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_DEATHS_N), #f.deaths), "title")
    for _, d in ipairs(f.deaths) do
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_DIED_AT), d.who, Clock(d.at)), "bad", 10)
        if not d.inRange then L.Add(GetString(SI_FURYSHEALERTOOLSET_WAS_OUT_OF_RANGE), "warn") end
        for _, line in ipairs(d.lines) do
            if line.heal then
                L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REVIEW_HEAL), Seconds(line.t), HT.Theme.Num(line.heal)), "good")
            else
                L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REVIEW_HEALTH), Seconds(line.t), Pct(line.hp)), "sub")
            end
        end
        if d.healAgo then
            L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_LAST_HEAL_AGO), Seconds(d.healAgo)))
        else
            L.Add(GetString(SI_FURYSHEALERTOOLSET_NO_HEAL_ON_THEM))
        end
    end

    L.Add(GetString(SI_FURYSHEALERTOOLSET_WHAT_YOU_KEPT_UP), "title")
    if #f.rows == 0 then L.Add(GetString(SI_FURYSHEALERTOOLSET_NOTHING_FOUND_ON_BARS), "sub") end
    for _, r in ipairs(f.rows) do
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_ROW_LINE), r.name, GetString(KIND[r.kind]), Pct(r.pct)),
            r.pct >= 0.8 and "good" or (r.pct < 0.5 and "warn" or nil))
    end

    if f.skills and #f.skills > 0 then
        L.Add(GetString(SI_FURYSHEALERTOOLSET_REP_BY_SKILL), "title")
        for _, k in ipairs(f.skills) do
            L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REP_SKILL_LINE), k.name, k.casts, Pct(k.share),
                k.casts > 1 and Seconds(k.gap) or "-"))
        end
    end

    if f.members and #f.members > 0 then
        L.Add(GetString(SI_FURYSHEALERTOOLSET_REP_MEMBERS), "title")
        for _, m in ipairs(f.members) do
            local parts = {}
            for _, b in ipairs(m.buffs) do
                parts[#parts + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_REP_MEMBER_BUFF), b.name, Pct(b.pct), Pct(b.mine))
            end
            L.Add(m.who .. ": " .. table.concat(parts, "; "), nil)
            if m.far >= 0.2 then L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REP_FAR), m.who, Pct(m.far)), "warn") end
        end
    end

    L.Add(GetString(SI_FURYSHEALERTOOLSET_SYNERGIES_YOU_GAVE), "title")
    if #f.syn == 0 then L.Add(GetString(SI_FURYSHEALERTOOLSET_NO_SYNERGIES), "sub") end
    for _, s in ipairs(f.syn) do
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_SYN_LINE), s.name, s.casts))
    end
    if #f.syn > 0 then L.Add(GetString(SI_FURYSHEALERTOOLSET_SYN_WHO_NOTE), "sub") end
    if f.took then
        L.Add(GetString(SI_FURYSHEALERTOOLSET_KEEP_TOOK_TITLE), "title")
        if #f.took == 0 then L.Add(GetString(SI_FURYSHEALERTOOLSET_TOOK_NONE), "sub") end
        for _, t in ipairs(f.took) do L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_TOOK_LINE), t.name, t.n)) end
    end

    if f.trk then
        L.Add(GetString(SI_FURYSHEALERTOOLSET_TRK_TITLE), "title")
        for _, t in ipairs(f.trk) do
            L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_TRK_REPORT_LINE), t.name, HT.Trk.SideName(t.side),
                t.read and Pct(t.pct) or "-"))
        end
        L.Add(GetString(SI_FURYSHEALERTOOLSET_TRK_REPORT_NOTE), "sub")
    end

    local sv = HT.SV()
    if sv.ohVerve or sv.ohCure or sv.ohMaelstrom or sv.ohOverflow then
        L.Add(GetString(SI_FURYSHEALERTOOLSET_KEEP_OVERHEAL), "title")
        if sv.ohVerve then L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_OH_VERVE_LINE), f.crux)) end
        if sv.ohCure then L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_OH_CURE_LINE), f.cure)) end
        if sv.ohMaelstrom then L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_OH_MAEL_LINE), f.mael)) end
        if sv.ohOverflow then L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_OH_FLOW_LINE), f.flow)) end
    end

    local x = f.extra
    if x then
        -- More facts (information only): each line only when its own switch was on for that fight.
        local on = x.on or {}
        local function On(key) return x.on == nil or on[key] end
        L.Add(GetString(SI_FURYSHEALERTOOLSET_X_TITLE), "title")
        L.Add(GetString(SI_FURYSHEALERTOOLSET_X_NOTE), "sub")
        if On("xBurst") then L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_BURST), Pct(x.burst))) end
        if On("xFirst") and #x.first > 0 then
            L.Add(GetString(SI_FURYSHEALERTOOLSET_X_FIRST))
            for _, r in ipairs(x.first) do
                L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_PAGE_LINE), r.name,
                    r.at and Seconds(r.at) or GetString(SI_FURYSHEALERTOOLSET_X_NOT_UP)), "sub", 2)
            end
        end
        local onEnemy = On("xOffBalance") or On("xEnchant") or On("xStacks") or On("xArmor")
        if onEnemy and not x.target then
            L.Add(GetString(SI_FURYSHEALERTOOLSET_X_NO_TARGET), "sub")
        elseif onEnemy then
            if On("xOffBalance") then
                if x.obFirst then
                    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_OB), Pct(x.ob), Pct(x.obMine), Seconds(x.obFirst)))
                else
                    L.Add(GetString(SI_FURYSHEALERTOOLSET_X_OB_NONE))
                end
            end
            if On("xEnchant") then
                for _, e in ipairs(x.ench) do L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_ENCH), e.name, Pct(e.pct))) end
                if #x.ench == 0 and x.hadEnchants then L.Add(GetString(SI_FURYSHEALERTOOLSET_X_ENCH_NONE)) end
            end
            if On("xStacks") and x.stacks then
                if #x.stacks == 0 then L.Add(GetString(SI_FURYSHEALERTOOLSET_X_STACKS_NONE)) end
                for _, st in ipairs(x.stacks) do
                    local parts = {}
                    for _, part in ipairs(st.parts) do
                        parts[#parts + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_X_STACK_PART), part.n, Pct(part.pct))
                    end
                    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_STACKS), st.name, table.concat(parts, ", ")))
                end
            end
            if On("xArmor") and x.armorOf then
                L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_ARMOR), HT.Theme.Num(zo_round(x.armorAvg)),
                    HT.Theme.Num(x.armorMax), HT.Theme.Num(x.armorOf)))
            end
        end
        if On("xReach") then
            if #x.reach == 0 then L.Add(GetString(SI_FURYSHEALERTOOLSET_X_REACH_NONE)) end
            for _, r in ipairs(x.reach) do
                L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_REACH), r.name, tostring(zo_round(r.avg * 10) / 10), r.casts))
            end
        end
        if On("xSpike") then
            if x.spikes > 0 then
                L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_SPIKE), x.spikes, Pct(x.spikeAvg), Pct(x.spikeLow)))
            else
                L.Add(GetString(SI_FURYSHEALERTOOLSET_X_SPIKE_NONE))
            end
        end
        if On("xUlt") then L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_ULT), tostring(zo_round(x.ultPm)), x.ults)) end
        if On("xBig") and x.bigN > 0 then
            for _, b in ipairs(x.big) do
                L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_BIG), x.bigN, b.name, b.n))
            end
        end
    end

    L.Add(GetString(SI_LIBFURY_W_RESOURCES), "title")
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_LOWEST_LINE), Pct(f.lowMag), Pct(f.lowStam)))
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_DRY_LINE), Seconds(f.dryMs)))
    if f.fullMs then L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REP_FULL), Seconds(f.fullMs))) end
    -- What the other role toolsets you have saved about the same fight.
    for _, side in ipairs(given and {} or LibFury.Roles.Sides("healer", f.ended or (f.time + zo_round(f.ms / 1000)))) do
        L.Add(side.title, "title")
        for _, text in ipairs(side.lines) do L.Add(text) end
    end
end

-- One fight, every side (LibFury.Roles): the lines of the saved fight in a time window, for
-- another role toolset's Fights tab (the healing in short and every death with its review);
-- and opening that fight here.
function HT.Fights.Side(from, to)
    local f = LibFury.Roles.Pick(HT.SV().fights, from, to, "ended")
    if not f then return nil end
    local lines = {
        string.format(GetString(SI_FURYSHEALERTOOLSET_HEALING_LINE), HT.Theme.Short(f.healing), HT.Theme.Short(f.hps)),
        string.format(GetString(SI_FURYSHEALERTOOLSET_OVERHEAL_LINE), Pct(f.overPct)),
        string.format(GetString(SI_FURYSHEALERTOOLSET_DEATHS_N), #f.deaths),
    }
    for _, d in ipairs(f.deaths) do
        lines[#lines + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_DIED_AT), d.who, Clock(d.at))
        if not d.inRange then lines[#lines + 1] = GetString(SI_FURYSHEALERTOOLSET_WAS_OUT_OF_RANGE) end
        for _, line in ipairs(d.lines) do
            if line.heal then
                lines[#lines + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_REVIEW_HEAL), Seconds(line.t), HT.Theme.Num(line.heal))
            else
                lines[#lines + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_REVIEW_HEALTH), Seconds(line.t), Pct(line.hp))
            end
        end
        if d.healAgo then
            lines[#lines + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_LAST_HEAL_AGO), Seconds(d.healAgo))
        else
            lines[#lines + 1] = GetString(SI_FURYSHEALERTOOLSET_NO_HEAL_ON_THEM)
        end
    end
    return lines
end

function HT.Fights.Open(from, to)
    local fights = HT.SV().fights
    local f = LibFury.Roles.Pick(fights, from, to, "ended")
    if not f then return false end
    for index, other in ipairs(fights) do
        if other == f then shown = index end
    end
    HT.ShowPage("fights")
    return true
end

-- Opens the Healer Toolset window on its Fights tab, on the newest fight or the one you name.
function HT.ShowSummary(index)
    shown = index or 1
    HT.ShowPage("fights")
end

HT.Fight.OnEnd(function(record)
    local sv = HT.SV()
    HT.NoteFightEnded()
    -- 2026.12.23.02 (full review C9): the report does not open by itself (and take the mouse)
    -- while you are fighting again or dead. It is saved either way: /fheal, Fights tab.
    if record.kept and sv.summaryOpen and not HT.Test.Running()
       and not IsUnitInCombat("player") and not IsUnitDead("player") then
        HT.ShowSummary(1)
    else
        HT.RefreshPage("fights")
    end
end)
