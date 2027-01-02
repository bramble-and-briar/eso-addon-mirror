-- Fury's Healer Toolset: a finished fight made into its saved record (More facts, shields, the report's numbers). See Fight.lua.

local HT = FurysHealerToolset
local I = HT.Fight.inner
local FI, WINDOW_MS, GROUP_SHIELD, MENDING, CloseReach = I.FI, I.WINDOW_MS, I.GROUP_SHIELD, I.MENDING, I.CloseReach

local Extra

local MAX_SKILLS = 12       -- report: skills listed in healing by skill
local MAX_SHIELDS, MOST_MISSED = 8, 3
local ENEMY_ARMOR = 18200   -- an instanced (dungeon and trial) enemy's physical and spell resistance

-- More facts as a record (information only).
Extra = function(fight, skills, minutes)
    local x = fight.x
    for name, open in pairs(x.open) do CloseReach(x, name, open) end
    x.open = {}
    local first = {}
    for _, row in ipairs(FI.Rows(fight, skills)) do
        first[#first + 1] = { name = row.name, at = x.first[row.key] }
    end
    local ench = {}
    for name, n in pairs(x.ench) do ench[#ench + 1] = { name = name, pct = fight.samples > 0 and n / fight.samples or 0 } end
    table.sort(ench, function(a, b) return a.name < b.name end)
    local reach = {}
    for name, r in pairs(x.reach) do reach[#reach + 1] = { name = name, casts = r.casts, avg = r.players / r.casts } end
    table.sort(reach, function(a, b) return a.name < b.name end)
    local big = {}
    for _, english in ipairs(MENDING) do
        local name = LibFury.Roles.EffectName(english)
        local n = 0
        for _, heal in ipairs(x.top) do if heal.on[name] then n = n + 1 end end
        big[#big + 1] = { name = name, n = n }
    end
    local stacks = {}
    for name, st in pairs(x.stacks) do
        local most = 0
        for n in pairs(st) do if n > most then most = n end end
        local parts = {}
        for n = 1, most >= 2 and most or 0 do
            if st[n] then
                parts[#parts + 1] = { n = n, pct = fight.samples > 0 and st[n] / fight.samples or 0 }
            end
        end
        if most >= 2 then stacks[#stacks + 1] = { name = name, parts = parts } end
    end
    table.sort(stacks, function(a, b) return a.name < b.name end)
    local sv = HT.SV()
    local on = {}
    for _, key in ipairs(HT.X_REPORT) do on[key] = sv[key] == true end
    return {
        on = on, stacks = stacks, armorAvg = x.targetSamples > 0 and x.armorSum / x.targetSamples or 0,
        armorMax = x.armorMax, armorOf = ENEMY_ARMOR,
        burst = fight.casts > 0 and x.burst / fight.casts or 0, first = first,
        target = x.targetSamples > 0, ob = fight.samples > 0 and x.ob / fight.samples or 0,
        obMine = fight.samples > 0 and x.obMine / fight.samples or 0, obFirst = x.obFirst,
        ench = ench, hadEnchants = #x.enchants > 0, reach = reach,
        spikes = x.spikes, spikeAvg = x.spikes > 0 and x.spikeMag / x.spikes or 0, spikeLow = x.spikeLow,
        ultPm = minutes > 0 and x.ultGain / minutes or 0, ults = x.ults, big = big, bigN = #x.top,
    }
end

-- The players one shield missed most: { who, n = casts, far = of them out of your heal range }.
local function MissedMost(missed)
    local list = {}
    for who, miss in pairs(missed) do list[#list + 1] = { who = who, n = miss.n, far = miss.far } end
    table.sort(list, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return a.who < b.who
    end)
    for i = #list, MOST_MISSED + 1, -1 do list[i] = nil end
    return list
end

-- Your shields that absorbed something, the biggest first.
local function Shields(fight)
    local list = {}
    for name, amount in pairs(fight.absorbed) do
        local row, by, cast = { name = name, absorbed = amount }, fight.reach[name], fight.castBy[name]
        row.casts = cast and cast.n or nil
        if by and by.most >= GROUP_SHIELD then
            row.casts, row.avg, row.most, row.group, row.missed = by.casts, by.players / by.casts, by.most, by.group, MissedMost(by.missed)
        end
        list[#list + 1] = row
    end
    table.sort(list, function(a, b)
        if a.absorbed ~= b.absorbed then return a.absorbed > b.absorbed end
        return a.name < b.name
    end)
    for i = #list, MAX_SHIELDS + 1, -1 do list[i] = nil end
    return list
end

-- The fight as a record to keep (no live tables in it).
local function Record(fight, skills, ms)
    local minutes = ms / 60000
    local syn = {}
    for name, n in pairs(fight.syn) do syn[#syn + 1] = { name = name, casts = n } end
    table.sort(syn, function(a, b) return a.name < b.name end)
    local took
    if fight.took then
        took = {}
        for name, n in pairs(fight.took) do took[#took + 1] = { name = name, n = n } end
        table.sort(took, function(a, b) return a.name < b.name end)
    end
    local deaths = {}
    for _, d in ipairs(fight.deaths) do
        deaths[#deaths + 1] = { who = d.who, at = d.at, lines = d.lines, healAgo = d.healAgo, inRange = d.inRange }
    end
    local total = fight.healing + fight.overheal
    -- Report numbers.
    local windows = math.max(1, math.ceil(ms / WINDOW_MS))
    local active, dips, dipMs = 0, 0, 0
    local perWindow = total / windows
    for w = 1, windows do
        if fight.activeWin[w] then active = active + 1 end
        -- A dip: a whole window under half your average raw healing.
        if w < windows and (fight.rawWin[w] or 0) < perWindow / 2 then
            dips = dips + 1
            dipMs = dipMs + WINDOW_MS
        end
    end
    -- The healing graph: every window's raw healing and the skill that healed most in it.
    local graph = { v = {}, top = {} }
    for w = 1, windows do
        graph.v[w] = zo_round(fight.rawWin[w] or 0)
        local best, most = "", 0
        for name, raw in pairs(fight.winBy[w] or {}) do
            if raw > most then best, most = name, raw end
        end
        graph.top[w] = best
    end
    local bySkill = {}
    for name, raw in pairs(fight.rawBy) do
        local by = fight.castBy[name]
        bySkill[#bySkill + 1] = { name = name, share = total > 0 and raw / total or 0, casts = by and by.n or 0, gap = by and by.gap or 0 }
    end
    for name, by in pairs(fight.castBy) do
        if not fight.rawBy[name] then
            bySkill[#bySkill + 1] = { name = name, share = 0, casts = by.n, gap = by.gap }
        end
    end
    table.sort(bySkill, function(a, b)
        if a.share ~= b.share then return a.share > b.share end
        return a.name < b.name
    end)
    while #bySkill > MAX_SKILLS do table.remove(bySkill) end
    local members = {}
    for who, m in pairs(fight.members) do
        local buffs = {}
        for _, col in ipairs(fight.cols or {}) do
            buffs[#buffs + 1] = { name = col, pct = m.samples > 0 and (m.has[col] or 0) / m.samples or 0,
                                  mine = m.samples > 0 and (m.mine[col] or 0) / m.samples or 0 }
        end
        members[#members + 1] = { who = who, far = m.samples > 0 and m.far / m.samples or 0, buffs = buffs }
    end
    table.sort(members, function(a, b) return a.who < b.who end)
    return LibFury.Fight.Record({
        time = fight.time, casts = fight.casts, woven = fight.woven, cpm = minutes > 0 and fight.casts / minutes or 0, early = fight.early,
        healing = fight.healing, overheal = fight.overheal, hps = ms > 0 and fight.healing * 1000 / ms or 0,
        shields = Shields(fight), shielded = fight.shielded, shieldPs = ms > 0 and fight.shielded * 1000 / ms or 0,
        overPct = total > 0 and fight.overheal / total or 0,
        rows = FI.Rows(fight, skills), syn = syn, took = took, deaths = deaths,
        lowMag = fight.low[POWERTYPE_MAGICKA], lowStam = fight.low[POWERTYPE_STAMINA], dryMs = fight.dryMs,
        crux = fight.oh.crux, cure = fight.oh.cure, mael = fight.oh.mael, flow = fight.oh.flow,
        rawHps = ms > 0 and total * 1000 / ms or 0, active = active / windows, dips = dips, dipMs = dipMs,
        fullMs = fight.fullMs, back = fight.ticks > 0 and fight.backTicks / fight.ticks or 0,
        skills = bySkill, members = members, extra = fight.x and Extra(fight, skills, minutes) or nil,
        graph = graph, trk = HT.Trk.Report(),
    }, ms, fight.zone, fight.boss)
end

I.Record = Record
