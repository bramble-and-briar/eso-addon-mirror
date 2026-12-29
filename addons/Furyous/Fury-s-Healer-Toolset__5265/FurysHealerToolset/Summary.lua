-- Fury's Healer Toolset - what a fight looks like on the Fights tab. The tab itself is LibFury's (Fights.lua there),
-- the same for every role; the parts here can show in the other role toolsets too, and make page 2 of a card.

local HT = FurysHealerToolset

local Clock = LibFury.Clock

local function Seconds(ms)
    return string.format(GetString(SI_LIBFURY_SECONDS_SHORT), tostring(zo_round(ms / 100) / 10))
end

local WINDOW_SECONDS = 5   -- the graph's windows (Fight.lua WINDOW_MS)
local EARLY_SHARE, KEPT_LOW, FAR = 0.1, 0.5, 0.2      -- What to fix: early recasts, uptime, out of your range

local function Pct(share) return zo_round((share or 0) * 100) .. "%" end

local KIND = {
    hot = SI_FURYSHEALERTOOLSET_KIND_HOT, buff = SI_FURYSHEALERTOOLSET_KIND_BUFF, debuff = SI_FURYSHEALERTOOLSET_KIND_DEBUFF,
    synergy = SI_LIBFURY_KIND_SYNERGY, set = SI_FURYSHEALERTOOLSET_KIND_SET,
}

-- The healing graph, one canvas per window (the Fights tab, and a card's page 2).
local charts = {}
local GRAPH_H = 210
local function Graph(L, f)
    local g, win = f.graph, L.win
    if not g or #g.v < 2 then return end
    local T = HT.Theme
    local most, sum = 0, 0
    for _, v in ipairs(g.v) do
        if v > most then most = v end
        sum = sum + v
    end
    if most <= 0 then return end
    L.Add(GetString(SI_LIBFURY_FIGHT_GRAPH), "title")
    local chart = charts[win]
    if not chart then
        chart = LibFury.Chart.New(win:GetName() .. "HealGraph", win.child, T)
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
    chart:Text(box.x + box.w, ya - 20, GetString(SI_FURYSHEALERTOOLSET_GRAPH_AVG),
        { color = T.SUB, align = "right", font = LibFury.FONT_14 })
    -- Deaths: a red line where each one fell.
    for _, d in ipairs(f.deaths or {}) do
        local dx = zo_round(box.x + math.min(1, d.at / math.max(f.ms, 1)) * box.w)
        chart:Rect(dx - 1, box.y, 2, box.h, T.BAD, 1, string.format(GetString(SI_FURYSHEALERTOOLSET_DIED_AT), d.who, Clock(d.at)))
        chart:Text(dx + 4, box.y, d.who, { color = T.BAD, font = LibFury.FONT_14, width = 160 })
    end
    -- Time along the bottom.
    for k = 0, 4 do
        chart:Text(zo_round(box.x + box.w * k / 4), base + 6, Clock(f.ms * k / 4),
            { color = T.SUB, align = "center", font = LibFury.FONT_14 })
    end
    L.Control(chart.control, 8)
    L.Add(GetString(SI_FURYSHEALERTOOLSET_GRAPH_NOTE), "sub")
end

-- What your shields absorbed; fights of older versions don't know it.
local function Shielded(L, f)
    if (f.shielded or 0) <= 0 then return end
    local Short = HT.Theme.Short
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_SHIELDED_LINE), Short(f.shielded), Short(f.shieldPs)))
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_WITH_SHIELDS), Short(f.hps + f.shieldPs)))
end

local function Casting(L, f)
    L.Add(GetString(SI_FURYSHEALERTOOLSET_YOUR_CASTING), "title")
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_CPM_LINE), zo_round(f.cpm)))
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_EARLY_LINE), f.early))
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_HEALING_LINE), HT.Theme.Short(f.healing), HT.Theme.Short(f.hps)))
    Shielded(L, f)
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_OVERHEAL_LINE), Pct(f.overPct)))
    if not f.skills then return end        -- fights of older versions have no more than that
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REP_RAW), HT.Theme.Short(f.rawHps)))
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REP_ACTIVE), Pct(f.active)))
    if f.dips > 0 then
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REP_DIPS), f.dips, Seconds(f.dipMs)), "warn")
    end
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REP_WOVEN), Pct(f.casts > 0 and f.woven / f.casts or 0)))
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REP_BACK), Pct(f.back)))
    L.Add(GetString(SI_FURYSHEALERTOOLSET_REP_DEPENDS), "sub")
end

-- One death: the player's health and your heals on them in the last 5 seconds.
local function Death(L, d)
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

local function Deaths(L, f)
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_DEATHS_N), #f.deaths), "title")
    for _, d in ipairs(f.deaths) do Death(L, d) end
end

local function KeptUp(L, f)
    L.Add(GetString(SI_LIBFURY_KEPT_UP), "title")
    if #f.rows == 0 then L.Add(GetString(SI_FURYSHEALERTOOLSET_NOTHING_FOUND_ON_BARS), "sub") end
    for _, r in ipairs(f.rows) do
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_ROW_LINE), r.name, GetString(KIND[r.kind]), Pct(r.pct)),
            r.pct >= 0.8 and "good" or (r.pct < KEPT_LOW and "warn" or nil))
    end
end

local function BySkill(L, f)
    if not f.skills or #f.skills == 0 then return end
    L.Add(GetString(SI_FURYSHEALERTOOLSET_REP_BY_SKILL), "title")
    for _, k in ipairs(f.skills) do
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REP_SKILL_LINE), k.name, k.casts, Pct(k.share),
            k.casts > 1 and Seconds(k.gap) or "-"))
    end
end

-- One shield: what it absorbed, how many players a cast reached, and who it missed most.
local function Shield(L, s)
    local T = HT.Theme
    if not s.casts then
        return L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_SHIELD_NO_CAST), s.name, T.Short(s.absorbed)), nil, 8)
    elseif not s.missed then
        return L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_SHIELD_OWN), s.name, s.casts, T.Short(s.absorbed)), nil, 8)
    end
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_SHIELD_GROUP), s.name, s.casts, tostring(zo_round(s.avg * 10) / 10),
        s.group, s.most, T.Short(s.absorbed)), nil, 8)
    for _, miss in ipairs(s.missed) do
        local text = string.format(GetString(SI_FURYSHEALERTOOLSET_SHIELD_MISSED), miss.who, miss.n, s.casts)
        if miss.far > 0 then
            text = text .. ", " .. string.format(GetString(SI_FURYSHEALERTOOLSET_SHIELD_FAR), miss.far)
        end
        L.Add("    " .. text, miss.n * 2 > s.casts and "warn" or "sub")
    end
end

local function Shields(L, f)
    if not f.shields or #f.shields == 0 then return end
    L.Add(GetString(SI_FURYSHEALERTOOLSET_YOUR_SHIELDS), "title")
    local missed = false
    for _, s in ipairs(f.shields) do
        Shield(L, s)
        missed = missed or s.missed ~= nil
    end
    if missed then L.Add(GetString(SI_FURYSHEALERTOOLSET_SHIELD_NOTE), "sub", 8) end
end

local function Members(L, f)
    if not f.members or #f.members == 0 then return end
    L.Add(GetString(SI_FURYSHEALERTOOLSET_REP_MEMBERS), "title")
    for _, m in ipairs(f.members) do
        local parts = {}
        for _, b in ipairs(m.buffs) do
            parts[#parts + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_REP_MEMBER_BUFF), b.name, Pct(b.pct), Pct(b.mine))
        end
        L.Add(m.who .. ": " .. table.concat(parts, "; "))
        if m.far >= FAR then
            L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REP_FAR), m.who, Pct(m.far)), "warn")
        end
    end
end

local function Synergies(L, f)
    L.Add(GetString(SI_LIBFURY_SYNERGIES_YOU_GAVE), "title")
    if #f.syn == 0 then L.Add(GetString(SI_FURYSHEALERTOOLSET_NO_SYNERGIES), "sub") end
    for _, s in ipairs(f.syn) do L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_SYN_LINE), s.name, s.casts)) end
    if #f.syn > 0 then L.Add(GetString(SI_FURYSHEALERTOOLSET_SYN_WHO_NOTE), "sub") end
    if not f.took then return end
    L.Add(GetString(SI_LIBFURY_SYNERGIES_YOU_TOOK), "title")
    if #f.took == 0 then L.Add(GetString(SI_FURYSHEALERTOOLSET_TOOK_NONE), "sub") end
    for _, t in ipairs(f.took) do L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_TOOK_LINE), t.name, t.n)) end
end

-- What the sets that work with overheal gave: only the ones that did.
local OVERHEAL = { crux = SI_FURYSHEALERTOOLSET_OH_VERVE_LINE, cure = SI_FURYSHEALERTOOLSET_OH_CURE_LINE,
    mael = SI_FURYSHEALERTOOLSET_OH_MAEL_LINE, flow = SI_FURYSHEALERTOOLSET_OH_FLOW_LINE }
local function Overheal(L, f)
    local head = false
    for _, field in ipairs({ "crux", "cure", "mael", "flow" }) do
        if (f[field] or 0) > 0 then
            if not head then L.Add(GetString(SI_LIBFURY_OVERHEAL), "title") end
            head = true
            L.Add(string.format(GetString(OVERHEAL[field]), f[field]))
        end
    end
end

-- More facts about the enemy you fought: off balance, enchants, stacks and armor taken off.
local function EnemyFacts(L, x, On)
    if On("xOffBalance") and x.obFirst then
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_OB), Pct(x.ob), Pct(x.obMine), Seconds(x.obFirst)))
    elseif On("xOffBalance") then
        L.Add(GetString(SI_FURYSHEALERTOOLSET_X_OB_NONE))
    end
    if On("xEnchant") then
        for _, e in ipairs(x.ench) do L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_ENCH), e.name, Pct(e.pct))) end
        if #x.ench == 0 and x.hadEnchants then L.Add(GetString(SI_FURYSHEALERTOOLSET_X_ENCH_NONE)) end
    end
    local stacks = On("xStacks") and x.stacks
    if stacks and #stacks == 0 then L.Add(GetString(SI_FURYSHEALERTOOLSET_X_STACKS_NONE)) end
    for _, st in ipairs(stacks or {}) do
        local parts = {}
        for _, part in ipairs(st.parts) do
            parts[#parts + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_X_STACK_PART), part.n, Pct(part.pct))
        end
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_STACKS), st.name, table.concat(parts, ", ")))
    end
    if On("xArmor") and x.armorOf then
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_ARMOR), HT.Theme.Num(zo_round(x.armorAvg)),
            HT.Theme.Num(x.armorMax), HT.Theme.Num(x.armorOf)))
    end
end

-- More facts (information only): each line only when its own switch was on for that fight.
local function MoreFacts(L, f)
    local x = f.extra
    if not x then return end
    local on = x.on or {}
    local function On(key) return x.on == nil or on[key] end
    L.Add(GetString(SI_FURYSHEALERTOOLSET_X_TITLE), "title")
    L.Add(GetString(SI_FURYSHEALERTOOLSET_X_NOTE), "sub")
    if On("xBurst") then L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_BURST), Pct(x.burst))) end
    if On("xFirst") and #x.first > 0 then
        L.Add(GetString(SI_FURYSHEALERTOOLSET_X_FIRST))
        for _, r in ipairs(x.first) do
            L.Add(string.format(GetString(SI_LIBFURY_PAGE_LINE), r.name,
                r.at and Seconds(r.at) or GetString(SI_FURYSHEALERTOOLSET_X_NOT_UP)), "sub", 2)
        end
    end
    local onEnemy = On("xOffBalance") or On("xEnchant") or On("xStacks") or On("xArmor")
    if onEnemy and not x.target then
        L.Add(GetString(SI_FURYSHEALERTOOLSET_X_NO_TARGET), "sub")
    elseif onEnemy then
        EnemyFacts(L, x, On)
    end
    if On("xReach") and #x.reach == 0 then L.Add(GetString(SI_FURYSHEALERTOOLSET_X_REACH_NONE)) end
    for _, r in ipairs(On("xReach") and x.reach or {}) do
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_REACH), r.name, tostring(zo_round(r.avg * 10) / 10), r.casts))
    end
    if On("xSpike") and x.spikes > 0 then
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_SPIKE), x.spikes, Pct(x.spikeAvg), Pct(x.spikeLow)))
    elseif On("xSpike") then
        L.Add(GetString(SI_FURYSHEALERTOOLSET_X_SPIKE_NONE))
    end
    if On("xUlt") then
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_ULT), tostring(zo_round(x.ultPm)), x.ults))
    end
    for _, b in ipairs(On("xBig") and x.bigN > 0 and x.big or {}) do
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_BIG), x.bigN, b.name, b.n))
    end
end

local function Resources(L, f)
    L.Add(GetString(SI_LIBFURY_W_RESOURCES), "title")
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_LOWEST_LINE), Pct(f.lowMag), Pct(f.lowStam)))
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_DRY_LINE), Seconds(f.dryMs)))
    if f.fullMs then L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_REP_FULL), Seconds(f.fullMs))) end
end

-- What to fix: what happened, never which skill or set to use.
local function Fix(L, f)
    L.Add(GetString(SI_LIBFURY_WHAT_TO_FIX), "title")
    local fixes = {}
    local function Add(level, title, detail) fixes[#fixes + 1] = { level = level, title = title, detail = detail } end
    for _, d in ipairs(f.deaths) do
        if not d.healAgo then
            Add("bad", string.format(GetString(SI_FURYSHEALERTOOLSET_DIED_AT), d.who, Clock(d.at)),
                GetString(d.inRange and SI_FURYSHEALERTOOLSET_NO_HEAL_ON_THEM or SI_FURYSHEALERTOOLSET_WAS_OUT_OF_RANGE))
        end
    end
    if f.dryMs > 0 then
        Add("bad", GetString(SI_LIBFURY_FIX_DRY), string.format(GetString(SI_FURYSHEALERTOOLSET_DRY_LINE), Seconds(f.dryMs)))
    end
    if (f.dips or 0) > 0 then
        Add("warn", string.format(GetString(SI_FURYSHEALERTOOLSET_REP_DIPS), f.dips, Seconds(f.dipMs)))
    end
    if f.early > f.casts * EARLY_SHARE then
        Add("warn", string.format(GetString(SI_FURYSHEALERTOOLSET_WORK_EARLY), f.early))
    end
    for _, r in ipairs(f.rows) do
        if r.pct < KEPT_LOW then
            Add("warn", string.format(GetString(SI_LIBFURY_FIX_DOWN), r.name, Pct(1 - r.pct)))
        end
    end
    LibFury.Roles.Charges.Fixes(Add, HT.Theme, f.charges, "healer")
    LibFury.Roles.FixLines(L, LibFury.Roles.SortFixes(fixes))
end

-- The short version of a fight.
local function Brief(L, f)
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_CPM_LINE), zo_round(f.cpm)))
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_HEALING_LINE), HT.Theme.Short(f.healing), HT.Theme.Short(f.hps)))
    Shielded(L, f)
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_OVERHEAL_LINE), Pct(f.overPct)))
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_DEATHS_N), #f.deaths), #f.deaths > 0 and "bad" or nil)
end

LibFury.Roles.Fights(HT, {
    head = function(f)
        return string.format(GetString(SI_LIBFURY_TRK_FIGHT_HEAD), f.boss or f.zone, Clock(f.ms), HT.Theme.DateTime(f.ended or f.time))
    end,
    brief = Brief,
    post = function(f)
        return string.format(GetString(SI_FURYSHEALERTOOLSET_HEALING_LINE), HT.Theme.Short(f.healing), HT.Theme.Short(f.hps)) .. ", "
            .. string.format(GetString(SI_FURYSHEALERTOOLSET_DEATHS_N), #f.deaths)
    end,
    parts = {
        { key = "fix", name = SI_LIBFURY_WHAT_TO_FIX, draw = Fix },
        { key = "graph", name = SI_LIBFURY_FIGHT_GRAPH, draw = Graph },
        { key = "casting", name = SI_FURYSHEALERTOOLSET_YOUR_CASTING, draw = Casting },
        { key = "deaths", name = SI_LIBFURY_DEATHS, draw = Deaths },
        { key = "kept", name = SI_LIBFURY_KEPT_UP, draw = KeptUp },
        { key = "skills", name = SI_FURYSHEALERTOOLSET_REP_BY_SKILL, draw = BySkill },
        { key = "shields", name = SI_FURYSHEALERTOOLSET_YOUR_SHIELDS, draw = Shields },
        { key = "members", name = SI_FURYSHEALERTOOLSET_REP_MEMBERS, draw = Members },
        { key = "synergies", name = SI_LIBFURY_SYNERGIES, draw = Synergies },
        { key = "overheal", name = SI_LIBFURY_OVERHEAL, draw = Overheal },
        { key = "facts", name = SI_FURYSHEALERTOOLSET_X_HEADING, draw = MoreFacts },
        { key = "resources", name = SI_LIBFURY_W_RESOURCES, draw = Resources },
    },
})
HT.Fight.OnEnd(HT.Fights.Ended)
