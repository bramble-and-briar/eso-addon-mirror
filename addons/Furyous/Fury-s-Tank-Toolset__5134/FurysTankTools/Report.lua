-- Fury's Tank Toolset - what a fight looks like on the Fights tab. The tab itself is LibFury's (Fights.lua there),
-- the same for every role; the parts here can show in the other role toolsets too. Reads fights of older versions.

local TT = FurysTankTools
local Roles, Clock = LibFury.Roles, LibFury.Clock

local GOOD_UP, FAIR_UP = 0.9, 0.7                 -- uptimes: green from, yellow from
local GOOD_BLOCK, FAIR_BLOCK = 0.7, 0.4           -- hits blocked: green from, yellow from
local DRY = 0.02                                  -- of the pool: nothing left
local LONG_DROP = 2                               -- seconds without your taunt that show red
local NOTHING = {}

local function Pct(share) return zo_round(share * 100) .. "%" end
local function At(seconds) return Clock(seconds * 1000) end
local function Tier(share, good, fair) return share >= good and "good" or share >= fair and "warn" or "bad" end
local function Up(share) return Tier(share, GOOD_UP, FAIR_UP) end

local function Title(L, text, tip) L.Add(GetString(text), "title", nil, nil, tip and GetString(tip)) end
local function Head(L, text, tip) L.Add(GetString(text), "head", nil, nil, tip and GetString(tip)) end
local function Heads(L, ...)
    local names = { ... }
    for i, id in ipairs(names) do names[i] = GetString(id) end
    L.Heads(unpack(names))
end

local function Details(f) return f.details and f.details.started and f.details end

-- A player by @account or by character, as picked in Tank Toolset settings > Fights > Show players as.
local function Who(name, account)
    if TT.SV().namesAs == "account" and account and account ~= "" then
        return ZO_FormatUserFacingDisplayName(account)
    end
    return name or ""
end

-- The Battle Box lines
local OLD_KEY = { fight = "time" }                -- lines that had another name
local DEBUFF_LINE = { majorBreach = "Major Breach", minorBreach = "Minor Breach", minorVuln = "Minor Vulnerability",
    offBalance = "Off Balance" }
local lineOf
local function LineOf(key)
    if not lineOf then
        lineOf = {}
        for _, line in ipairs(TT.HudLines("live")) do lineOf[line.key] = line end
    end
    return lineOf[OLD_KEY[key] or key]
end

local function AddLine(L, saved)
    local line = LineOf(saved.key)
    local name = line and Roles.Pieces.Text(line.name) or saved.label
    L.Row(name or saved.key, { false, false, { saved.text, string.lower(saved.color or "") } }, line and GetString(line.tip))
end

local function Numbers(L, f)
    Title(L, SI_LIBFURY_YOUR_NUMBERS)
    for _, saved in ipairs(f.lines) do
        if not DEBUFF_LINE[saved.key] then AddLine(L, saved) end
    end
    if f.missed and #f.missed > 0 then
        L.Add(string.format(GetString(SI_FURYSTANKTOOLS_LAST_MISSED_BLOCKS_LIST), table.concat(f.missed, ", ")), "sub")
    end
    if f.biggestMissed then
        L.Add(string.format(GetString(SI_FURYSTANKTOOLS_BIGGEST_MISSED_BLOCK), TT.Theme.Num(f.biggestMissed)), "sub")
    end
end

local function DebuffRow(L, entry)
    L.Row(Roles.EffectName(entry.name), { false, false, { Pct(entry.up), Up(entry.up) } }, TT.Setup.EffectTip(entry.name))
end

local function Debuffs(L, f)
    Title(L, SI_LIBFURY_BOX_DEBUFFS)
    if f.bosses then
        for _, boss in ipairs(f.bosses) do
            L.Add(boss.name, "head")
            for _, entry in ipairs(boss.debuffs) do DebuffRow(L, entry) end
        end
        return
    end
    local shown = {}
    for _, saved in ipairs(f.lines) do
        local name = DEBUFF_LINE[saved.key]
        if name then
            shown[name] = true
            AddLine(L, saved)
        end
    end
    for _, entry in ipairs(f.debuffs or NOTHING) do
        if not shown[entry.name] then DebuffRow(L, entry) end
    end
end

-- Taunts
local function TauntDrops(L, d)
    Head(L, SI_FURYSTANKTOOLS_TAUNT_DROPS, SI_FURYSTANKTOOLS_EVERY_TIME_YOUR_TAUNT_FELL_OFF)
    local drops, down = d.tauntDrops or NOTHING, 0
    if #drops == 0 then
        return L.Add(GetString(SI_FURYSTANKTOOLS_YOUR_TAUNT_NEVER_DROPPED_THIS_FIGHT), "good")
    end
    Heads(L, SI_FURYSTANKTOOLS_DROPPED_AT, SI_FURYSTANKTOOLS_DOWN_FOR)
    for _, drop in ipairs(drops) do
        down = down + drop.len
        local long = TT.Theme.Fmt(GetString(drop.open and SI_FURYSTANKTOOLS_S_NEVER_BACK or SI_FURYSTANKTOOLS_S), drop.len)
        L.Row(drop.name, { At(drop.at), { long, drop.len >= LONG_DROP and "bad" or "warn" } })
    end
    local all = GetString(#drops == 1 and SI_FURYSTANKTOOLS_N1_DROP_S_DOWN_IN_ALL or SI_FURYSTANKTOOLS_N_DROPS_S_DOWN_IN_ALL)
    L.Add(TT.Theme.Fmt(all, #drops, down), "sub")
end

local function Taunts(L, f)
    Title(L, SI_FURYSTANKTOOLS_TAUNTS_2)
    if #f.taunts == 0 then return L.Add(GetString(SI_FURYSTANKTOOLS_NO_TAUNTS_IN_THIS_FIGHT), "sub") end
    if f.tauntNote then L.Add(f.tauntNote, "sub") end
    Heads(L, SI_LIBFURY_LINE_TAUNT, SI_FURYSTANKTOOLS_DROPPED, SI_FURYSTANKTOOLS_IMMUNE)
    local tip = GetString(SI_FURYSTANKTOOLS_TAUNT_UP_HOW_MUCH_OF_THE)
    for _, mob in ipairs(f.taunts) do
        L.Row(mob.dead and string.format(GetString(SI_FURYSTANKTOOLS_NAME_DIED), mob.name) or mob.name,
            { { Pct(mob.up), Up(mob.up) }, { tostring(mob.losses), mob.losses > 0 and "bad" }, { tostring(mob.immunes),
                mob.immunes > 0 and "blue" } }, tip)
    end
    if f.moreMobs > 0 then L.Add(string.format(GetString(SI_FURYSTANKTOOLS_AND_MORE), f.moreMobs), "sub") end
    local d = Details(f)
    if d and d.tauntFirst then TauntDrops(L, d) end
end

-- The graph, one canvas per window: health, stamina, magicka and boss health as lines, the damage you took as bars,
-- and your taunt as a strip under it.
local GRAPH_H, STRIP_H, STRIP_GAP, TIMES = 220, 8, 4, 4
local charts = {}

local function Series(chart, box, values, color)
    local step = box.w / (#values - 1)
    local function Y(value) return zo_round(box.y + box.h - value / 100 * box.h) end
    for i = 1, #values - 1 do
        local a, b = values[i], values[i + 1]
        if a >= 0 and b >= 0 then chart:Line(box.x + (i - 1) * step, Y(a), box.x + i * step, Y(b), color) end
    end
end

local function Strip(chart, box, d)
    local T, y = TT.Theme, box.y + box.h + STRIP_GAP
    local function X(seconds) return zo_round(box.x + zo_clamp(seconds / d.seconds, 0, 1) * box.w) end
    local first = X(d.tauntFirst)
    if first > box.x then chart:Rect(box.x, y, first - box.x, STRIP_H, T.MUTED, 0.9) end
    chart:Rect(first, y, box.x + box.w - first, STRIP_H, T.GOOD, 0.9)
    for _, drop in ipairs(d.tauntDrops or NOTHING) do
        local x = X(drop.at)
        chart:Rect(x, y, math.max(X(drop.at + drop.len) - x, 2), STRIP_H, T.BAD, 0.9, drop.name)
        chart:Rect(x, box.y, 2, box.h, T.BAD, 1)
    end
end

local function Graph(L, f)
    local d, T, win = Details(f), TT.Theme, L.win
    if not d then return end
    Title(L, SI_LIBFURY_FIGHT_GRAPH, SI_FURYSTANKTOOLS_YOUR_HEALTH_STAMINA_AND_MAGICKA_THE)
    local g = d.graph
    if #g.h < 2 then return L.Add(GetString(SI_FURYSTANKTOOLS_NOT_ENOUGH_OF_THE_FIGHT_FOR), "sub") end
    local chart = charts[win]
    if not chart then
        chart = LibFury.Chart.New(win:GetName() .. "TankGraph", win.child, T)
        charts[win] = chart
    end
    chart.control:SetDimensions(win.lineWidth, GRAPH_H)
    chart:Clear()
    local box = { x = 60, y = 14, w = win.lineWidth - 70, h = GRAPH_H - 62 }
    chart:Grid(box, 0, 100, 50, function(value) return value .. "%" end)
    local most, slot = 1, box.w / #g.dmg
    for _, value in ipairs(g.dmg) do most = math.max(most, value) end
    for i, value in ipairs(g.dmg) do
        local height = value / most * box.h
        chart:Rect(box.x + (i - 1) * slot + 1, box.y + box.h - height, slot - 2, height, T.ORANGE, 0.45)
    end
    for _, line in ipairs({ { g.boss, T.TEXT }, { g.m, T.BLUE }, { g.s, T.GOOD }, { g.h, T.BAD } }) do
        Series(chart, box, line[1], line[2])
    end
    if d.tauntFirst then Strip(chart, box, d) end
    for i = 0, TIMES do
        chart:Text(zo_round(box.x + box.w * i / TIMES), box.y + box.h + STRIP_GAP + STRIP_H + 4, At(d.seconds * i / TIMES),
            { color = T.SUB, align = "center", font = LibFury.FONT_14 })
    end
    L.Control(chart.control, 8)
    local strip = ""
    if d.tauntFirst then strip = GetString(SI_FURYSTANKTOOLS_STRIP_BELOW_YOUR_TAUNT_GREEN_WHILE) end
    L.Add(string.format(GetString(SI_FURYSTANKTOOLS_RED_YOUR_HEALTH_GREEN_STAMINA_BLUE), T.Short(most), strip, At(d.seconds)), "sub")
end

-- Damage on you
local KINDS = {
    { "normal", SI_FURYSTANKTOOLS_NORMAL_HITS, SI_FURYSTANKTOOLS_HITS_YOU_DIDN_T_BLOCK },
    { "crit", SI_FURYSTANKTOOLS_CRITICAL_HITS, SI_FURYSTANKTOOLS_CRITICAL_HITS_YOU_DIDN_T_BLOCK },
    { "blocked", SI_FURYSTANKTOOLS_BLOCKED_HITS, SI_FURYSTANKTOOLS_HITS_YOU_BLOCKED_THE_DAMAGE_THAT },
    { "dot", SI_FURYSTANKTOOLS_DAMAGE_OVER_TIME, SI_FURYSTANKTOOLS_TICKS_OF_DAMAGE_OVER_TIME_CAN },
    { "shielded", SI_LIBFURY_SHIELDED, SI_FURYSTANKTOOLS_DAMAGE_YOUR_DAMAGE_SHIELDS_SOAKED_UP },
}

local function ShareOf(value, total) return { total > 0 and Pct(value / total) or "-", "sub" } end

local function ByAttack(L, d)
    if #d.abilities == 0 then return end
    local T = TT.Theme
    Head(L, SI_FURYSTANKTOOLS_DAMAGE_BY_ATTACK, SI_FURYSTANKTOOLS_EACH_ENEMY_ATTACK_THAT_HIT_YOU)
    Heads(L, SI_LIBFURY_BLOCKED, SI_LIBFURY_DAMAGE, SI_FURYSTANKTOOLS_BIGGEST)
    for _, attack in ipairs(d.abilities) do
        local hits, blocked = attack.hits or 0, attack.blocked or 0
        local value = { GetString(SI_FURYSTANKTOOLS_OVER_TIME), "muted" }
        if hits > 0 then
            value = { string.format(GetString(SI_FURYSTANKTOOLS_OF), blocked, hits), Tier(blocked / hits, GOOD_BLOCK, FAIR_BLOCK) }
        end
        L.Row(attack.name, { value, T.Short(attack.total), T.Short(attack.max) })
    end
    if d.moreAbilities > #d.abilities then
        L.Add(string.format(GetString(SI_FURYSTANKTOOLS_AND_MORE), d.moreAbilities - #d.abilities), "sub")
    end
end

local function BigHits(L, d)
    Head(L, SI_FURYSTANKTOOLS_BIG_HITS, SI_FURYSTANKTOOLS_HITS_OF_10_OF_YOUR_MAX)
    if #d.big == 0 then return L.Add(GetString(SI_FURYSTANKTOOLS_NONE_2), "sub") end
    Heads(L, SI_LIBFURY_TIME, SI_LIBFURY_DAMAGE, SI_LIBFURY_BLOCKED)
    for _, hit in ipairs(d.big) do
        L.Row(hit.name, { { At(hit.t), "sub" }, TT.Theme.Num(hit.value),
            { GetString(hit.blocked and SI_FURYSTANKTOOLS_YES_2 or SI_FURYSTANKTOOLS_NO), hit.blocked and "good" or "bad" } })
    end
end

local function Damage(L, f)
    local d, T = Details(f), TT.Theme
    if not d then return end
    Title(L, SI_FURYSTANKTOOLS_HITS_ON_YOU, SI_FURYSTANKTOOLS_ALL_THE_DAMAGE_ON_YOU_SPLIT)
    Heads(L, SI_LIBFURY_DAMAGE, SI_LIBFURY_HITS, SI_LIBFURY_SHARE)
    local h, total = d.hit, 0
    for _, kind in ipairs(KINDS) do total = total + h[kind[1]] end
    for _, kind in ipairs(KINDS) do
        local value, hits = h[kind[1]], h[kind[1] .. "N"]
        L.Row(GetString(kind[2]), { T.Short(value), hits and tostring(hits) or false, ShareOf(value, total) }, GetString(kind[3]))
    end
    ByAttack(L, d)
    if #d.enemies > 0 then
        Head(L, SI_FURYSTANKTOOLS_DAMAGE_BY_ENEMY, SI_FURYSTANKTOOLS_WHICH_ENEMIES_HURT_YOU_MOST)
        Heads(L, SI_LIBFURY_HITS, SI_LIBFURY_DAMAGE, SI_LIBFURY_SHARE)
        for _, enemy in ipairs(d.enemies) do
            L.Row(enemy.name, { tostring(enemy.hits or 0), T.Short(enemy.total), ShareOf(enemy.total, total - h.shielded) })
        end
    end
    BigHits(L, d)
end

local function Deaths(L, f)
    local d = Details(f)
    if not d then return end
    Title(L, SI_FURYSTANKTOOLS_YOUR_DEATHS, SI_FURYSTANKTOOLS_WHEN_YOU_DIED_AND_THE_LAST)
    if #d.deaths == 0 then return L.Add(GetString(SI_FURYSTANKTOOLS_YOU_DIDN_T_DIE), "good") end
    Heads(L, SI_LIBFURY_TIME, SI_FURYSTANKTOOLS_LAST_HIT, SI_LIBFURY_TRK_H_FROM)
    for _, death in ipairs(d.deaths) do
        L.Row(death.name, { { At(death.t), "bad" }, TT.Theme.Num(death.value), { death.from, "sub" } })
    end
end

local function Healers(L, f)
    local d, T = Details(f), TT.Theme
    if not d or #d.healers == 0 then return end
    Title(L, SI_FURYSTANKTOOLS_WHO_HEALED_YOU, SI_FURYSTANKTOOLS_HEALING_YOU_GOT_BY_WHO_CAST)
    Heads(L, SI_LIBFURY_HEALING, SI_FURYSTANKTOOLS_PER_SECOND)
    for _, healer in ipairs(d.healers) do
        L.Row(Who(healer.name, healer.account), { { T.Short(healer.total), "good" }, T.Short(healer.total / d.seconds) .. "/s" })
    end
end

local function Resources(L, f)
    local d, T = Details(f), TT.Theme
    if not d then return end
    Title(L, SI_LIBFURY_W_RESOURCES, SI_FURYSTANKTOOLS_STAMINA_AND_MAGICKA_YOU_SPENT_BLOCKS)
    Heads(L, SI_LIBFURY_SPENT, SI_FURYSTANKTOOLS_GOT_BACK, SI_FURYSTANKTOOLS_PER_SECOND)
    for _, pool in ipairs({ { SI_ATTRIBUTES3, d.stamina }, { SI_ATTRIBUTES2, d.magicka } }) do
        local spent, gained = pool[2].spent, pool[2].gained
        local net = (gained - spent) / d.seconds
        L.Row(GetString(pool[1]), { T.Short(spent), T.Short(gained),
            { string.format("%s%s/s", net >= 0 and "+" or "-", T.Short(math.abs(net))), net >= 0 and "good" or "bad" } })
    end
end

-- Taunts and skills cast, stuns and synergies
local function PerMinute(n, d) return { TT.Theme.Fmt("%.1f", n / (d.seconds / 60)), "sub" } end

local function CountRows(L, d, name, tip, list)
    local all = 0
    for _, entry in ipairs(list) do all = all + entry.n end
    L.Row(GetString(name), { tostring(all), PerMinute(all, d) }, GetString(tip))
    for _, entry in ipairs(list) do L.Row("    " .. entry.name, { tostring(entry.n), PerMinute(entry.n, d) }) end
end

local function Skills(L, f)
    local d, T = Details(f), TT.Theme
    if not d then return end
    Title(L, SI_FURYSTANKTOOLS_TAUNTS_AND_SKILLS, SI_FURYSTANKTOOLS_HOW_OFTEN_YOU_TAUNTED_THE_SKILLS)
    L.Row(GetString(SI_FURYSTANKTOOLS_TAUNTS_2), { tostring(d.taunts),
        T.Fmt(GetString(SI_FURYSTANKTOOLS_A_MINUTE), d.taunts / (d.seconds / 60)),
        { d.taunts > 1 and T.Fmt(GetString(SI_FURYSTANKTOOLS_EVERY_S), d.seconds / d.taunts) or "-", "sub" } },
        GetString(SI_FURYSTANKTOOLS_ALL_YOUR_TAUNTS_THIS_FIGHT_HOW))
    if #d.casts > 0 then Heads(L, SI_FURYSTANKTOOLS_CASTS, SI_FURYSTANKTOOLS_A_MINUTE_2) end
    for _, skill in ipairs(d.casts) do L.Row(skill.name, { tostring(skill.n), PerMinute(skill.n, d) }) end
end

local function Stuns(L, f)
    local d = Details(f)
    if not d or not d.cc then return end          -- fights of older versions may have none
    Title(L, SI_FURYSTANKTOOLS_STUNS_AND_SYNERGIES, SI_FURYSTANKTOOLS_HOW_OFTEN_YOU_WERE_STUNNED_OR)
    Heads(L, SI_LIBFURY_W_COUNT, SI_FURYSTANKTOOLS_A_MINUTE_2)
    L.Row(GetString(SI_FURYSTANKTOOLS_STUNNED_OR_KNOCKED_DOWN), { tostring(d.cc), PerMinute(d.cc, d) },
        GetString(SI_FURYSTANKTOOLS_STUNS_KNOCKBACKS_AND_KNOCKDOWNS_FEARS_LEVITATES))
    L.Row(GetString(SI_FURYSTANKTOOLS_BROKE_FREE), { tostring(d.breaks), PerMinute(d.breaks, d) },
        GetString(SI_FURYSTANKTOOLS_YOUR_BREAK_FREE_PRESSES_ALSO_THE))
    if d.cc > d.breaks then
        L.Add(string.format(GetString(SI_FURYSTANKTOOLS_YOU_DIDN_T_BREAK_WAITED_IT), d.cc - d.breaks), "sub")
    end
    CountRows(L, d, SI_LIBFURY_SYNERGIES_YOU_TOOK, SI_FURYSTANKTOOLS_SYNERGIES_YOU_TOOK_BY_THE_GAME, d.synergies)
    if d.given then
        CountRows(L, d, SI_LIBFURY_SYNERGIES_YOU_GAVE, SI_FURYSTANKTOOLS_SYNERGIES_YOU_GAVE_TIP, d.given)
    end
end

local function Sets(L, f)
    local d = Details(f)
    if not d or #d.sets == 0 then return end
    Title(L, SI_FURYSTANKTOOLS_YOUR_SETS, SI_FURYSTANKTOOLS_THE_SETS_YOU_WORE_READ_FROM)
    Heads(L, SI_FURYSTANKTOOLS_ON_TARGET, SI_LIBFURY_TRK_SIDE_SELF, SI_FURYSTANKTOOLS_ON_GROUP)
    local function Value(share)
        if not share or share == 0 then return { "-", "muted" } end
        return { Pct(share), Up(share) }
    end
    for _, set in ipairs(d.sets) do
        L.Row(string.format("%s (%d/%d)", set.name, set.worn or 0, set.max or 0),
            { Value(set.onTarget), Value(set.onYou), Value(set.onGroup) }, GetString(SI_FURYSTANKTOOLS_HOW_MUCH_OF_THE_FIGHT_THIS))
    end
end

local function Group(L, f)
    local d = Details(f)
    if not d or #d.group == 0 then return end
    L.Add(string.format(GetString(SI_FURYSTANKTOOLS_MAJOR_AND_MINOR_ON_YOUR_GROUP), d.groupSize or 0), "title", nil, nil,
        GetString(SI_FURYSTANKTOOLS_EACH_MAJOR_AND_MINOR_BUFF_YOUR))
    Heads(L, SI_FURYSTANKTOOLS_AVERAGE, SI_FURYSTANKTOOLS_LOWEST, SI_FURYSTANKTOOLS_WHO)
    for _, buff in ipairs(d.group) do
        local color = buff.avg >= FAIR_UP and Up(buff.avg) or nil
        L.Row(buff.name, { { Pct(buff.avg), color }, { Pct(buff.low), "sub" }, { Who(buff.lowName, buff.lowAccount), "sub" } })
    end
end

-- What to fix: what happened, never which skill or set to use.
local function TauntFixes(Add, f)
    for _, mob in ipairs(f.taunts) do
        if mob.up < GOOD_UP then
            Add(mob.up < FAIR_UP and "bad" or "warn", string.format(GetString(SI_FURYSTANKTOOLS_FIX_TAUNT), mob.name, Pct(1 - mob.up)))
        end
    end
end

-- Off Balance is left out: the game lets it be up for a third of a fight at most.
local function DebuffsDown(Add, debuffs, boss)
    for _, entry in ipairs(debuffs) do
        if entry.mine and entry.up < FAIR_UP and entry.name ~= "Off Balance" then
            local name = Roles.EffectName(entry.name)
            if boss then name = string.format("%s (%s)", name, boss) end
            Add("warn", string.format(GetString(SI_LIBFURY_FIX_DOWN), name, Pct(1 - entry.up)))
        end
    end
end

local function DebuffFixes(Add, f)
    if not f.bosses then return DebuffsDown(Add, f.debuffs or NOTHING) end
    for _, boss in ipairs(f.bosses) do DebuffsDown(Add, boss.debuffs, boss.name) end
end

local function DeathFixes(Add, d)
    for _, death in ipairs(d.deaths) do
        Add("bad", string.format(GetString(SI_LIBFURY_TEST_DIED_AT), At(death.t)),
            string.format(GetString(SI_FURYSTANKTOOLS_FIX_LAST_HIT), death.name, death.from, TT.Theme.Num(death.value)))
    end
end

local function Fix(L, f)
    Title(L, SI_LIBFURY_WHAT_TO_FIX)
    local fixes, d = {}, Details(f)
    local function Add(level, title, detail) fixes[#fixes + 1] = { level = level, title = title, detail = detail } end
    if d then DeathFixes(Add, d) end
    if d and d.lowest and d.lowest <= DRY then
        Add("bad", GetString(SI_LIBFURY_FIX_DRY), GetString(SI_LIBFURY_FIX_DRY_DETAIL))
    end
    TauntFixes(Add, f)
    if f.biggestMissed then
        Add("warn", string.format(GetString(SI_FURYSTANKTOOLS_FIX_MISSED), f.misses or #f.missed, TT.Theme.Num(f.biggestMissed)),
            string.format(GetString(SI_FURYSTANKTOOLS_LAST_MISSED_BLOCKS_LIST), table.concat(f.missed, ", ")))
    end
    DebuffFixes(Add, f)
    Roles.Charges.Fixes(Add, TT.Theme, f.charges, "tank")
    if d and d.cc and d.cc > d.breaks then
        Add("warn", string.format(GetString(SI_FURYSTANKTOOLS_YOU_DIDN_T_BREAK_WAITED_IT), d.cc - d.breaks))
    end
    Roles.FixLines(L, Roles.SortFixes(fixes))
end

-- The short version of a fight, and the line for chat
local function Brief(L, f)
    for _, saved in ipairs(f.lines) do
        local line = LineOf(saved.key)
        if line and not DEBUFF_LINE[saved.key] then
            L.Add(string.format(GetString(SI_LIBFURY_PAGE_LINE), Roles.Pieces.Text(line.name), saved.text))
        end
    end
    if f.tauntNote then L.Add(f.tauntNote) end
end

local POST = { { "taunt", SI_FURYSTANKTOOLS_TAUNT_UP_2 }, { "block", SI_FURYSTANKTOOLS_BLOCK_UP_2 },
    { "blocked", SI_FURYSTANKTOOLS_HITS_BLOCKED_2 }, { "missed", SI_FURYSTANKTOOLS_MISSED_BLOCKS_2 } }
local function Post(f)
    local values, parts, d = {}, {}, Details(f)
    for _, saved in ipairs(f.lines) do values[saved.key] = saved.text end
    if d and d.result then parts[1] = d.result end
    for _, part in ipairs(POST) do
        local value = values[part[1]]
        if value and value ~= "-" then parts[#parts + 1] = GetString(part[2]) .. " " .. value end
    end
    if d then parts[#parts + 1] = string.format(GetString(SI_FURYSTANKTOOLS_DEATHS_N), #d.deaths) end
    return table.concat(parts, ", ")
end

Roles.Fights(TT, {
    head = function(f)
        local when = f.ended and TT.Theme.DateTime(f.ended) or GetString(SI_LIBFURY_FIGHT_NOW)
        local text, d = string.format(GetString(SI_LIBFURY_TRK_FIGHT_HEAD), f.boss or f.zone or "", Clock(f.ms), when), Details(f)
        return d and d.result and text .. ". " .. string.format(GetString(SI_FURYSTANKTOOLS_BOSS_RESULT), d.result) or text
    end,
    brief = Brief, post = Post, live = TT.Fight.Live,
    parts = {
        { key = "fix", name = SI_LIBFURY_WHAT_TO_FIX, draw = Fix },
        { key = "numbers", name = SI_LIBFURY_YOUR_NUMBERS, draw = Numbers },
        { key = "debuffs", name = SI_LIBFURY_BOX_DEBUFFS, draw = Debuffs },
        { key = "taunts", name = SI_FURYSTANKTOOLS_TAUNTS_2, draw = Taunts },
        { key = "graph", name = SI_LIBFURY_FIGHT_GRAPH, draw = Graph },
        { key = "damage", name = SI_FURYSTANKTOOLS_HITS_ON_YOU, draw = Damage },
        { key = "deaths", name = SI_FURYSTANKTOOLS_YOUR_DEATHS, draw = Deaths },
        { key = "healers", name = SI_FURYSTANKTOOLS_WHO_HEALED_YOU, draw = Healers },
        { key = "resources", name = SI_LIBFURY_W_RESOURCES, draw = Resources },
        { key = "skills", name = SI_FURYSTANKTOOLS_TAUNTS_AND_SKILLS, draw = Skills },
        { key = "stuns", name = SI_FURYSTANKTOOLS_STUNS_AND_SYNERGIES, draw = Stuns },
        { key = "sets", name = SI_FURYSTANKTOOLS_YOUR_SETS, draw = Sets },
        { key = "group", name = SI_LIBFURY_GRID_TITLE, draw = Group },
    },
})
