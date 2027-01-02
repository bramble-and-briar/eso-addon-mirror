-- Fury's DPS Toolset - reading a fight's record. The 6 play lines, the level, and "What to fix". It
-- says what happened in plain words, never which skill or gear to change.

local DT = FurysDPSToolset
local R = {}
DT.Report = R

R.AIM = {
    light = 0.9, casting = 0.9, castingBasic = 0.85, keep = 0.9, finMs = 3000, ultMs = 10000, dry = 0.02,
    weaveMs = 200, dps = { 80000, 110000, 150000 }, lines = 4,
}
local AIM = R.AIM
DT.about.aims = AIM         -- the Rhythm box colors its lines by them
local CRIT_CAP = LibFury.Roles.CRIT_CAP

local function Pct(share) return DT.Pct(share) end
local function Sec(ms) return DT.Sec(ms) end
local function S1(ms) return DT.Theme.Fmt("%.1f", (ms or 0) / 1000) end
-- A share meets its aim when the percent shown does: 89.6% reads "90%", and 90% of 90% is no fault.
local function Meets(share, aim) return zo_round(share * 100) >= zo_round(aim * 100) end

-- What you wore and ran, kept with the record for Sheet 1.
function R.Snapshot()
    local snap = { gear = {}, cp = {}, mundus = LibFury.Loadout.Mundus(), food = select(2, LibFury.Ready.Food()) }
    for _, slot in ipairs(LibFury.Loadout.WORN) do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then snap.gear[#snap.gear + 1] = link end
    end
    for _, star in ipairs(LibFury.Loadout.Stars()) do snap.cp[#snap.cp + 1] = star.name end
    return snap
end

-- The lines. Each: { key, ok = true, false or nil (does not apply), text = the whole sentence, name, you, aim = the
-- same as a row of the Fights tab }
function R.Lines(rec)
    local lines = {}
    local function Say(id, ...) return string.format(GetString(id), ...) end
    local function Secs(text) return Say(SI_LIBFURY_SECONDS_SHORT, text) end
    local function Add(key, ok, text, name, you, aim)
        lines[#lines + 1] = { key = key, ok = ok, text = text, name = GetString(name), you = you, aim = aim }
    end
    if not rec.heavyBuild then
        Add("light", rec.casts > 0 and rec.misses <= rec.casts * (1 - AIM.light),
            Say(SI_FURYSDPSTOOLSET_LINE_LIGHT, rec.misses, rec.casts, Sec(rec.weave)),
            SI_LIBFURY_LIGHT_ATTACKS, Pct(rec.casts > 0 and 1 - rec.misses / rec.casts or 0), Pct(AIM.light))
    end
    Add("casting", Meets(rec.casting, AIM.casting), Say(SI_FURYSDPSTOOLSET_LINE_CASTING, Pct(rec.casting), Sec(rec.longGap)),
        SI_LIBFURY_TIME_CASTING, Pct(rec.casting), Pct(AIM.casting))
    if #rec.keep > 0 then
        local good = 0
        for _, k in ipairs(rec.keep) do
            if k.pct >= AIM.keep then good = good + 1 end
        end
        Add("keep", good == #rec.keep, Say(SI_FURYSDPSTOOLSET_LINE_KEEP, good, #rec.keep, Pct(AIM.keep)),
            SI_FURYSDPSTOOLSET_R_KEPT, Say(SI_LIBFURY_N_OF_N, good, #rec.keep), Pct(AIM.keep))
    end
    local fin = rec.fin
    local finAim = Say(SI_FURYSDPSTOOLSET_AT_MOST, Secs(S1(AIM.finMs)))
    if fin and fin.reached and fin.delay then
        Add("finisher", fin.delay <= AIM.finMs, Say(SI_FURYSDPSTOOLSET_LINE_FINISHER, S1(fin.delay), fin.line),
            SI_LIBFURY_ALERT_FINISHER, Secs(S1(fin.delay)), finAim)
    elseif fin and fin.reached then
        Add("finisher", false, Say(SI_FURYSDPSTOOLSET_LINE_FINISHER_NEVER, fin.line),
            SI_LIBFURY_ALERT_FINISHER, GetString(SI_FURYSDPSTOOLSET_R_NEVER), finAim)
    end
    if rec.ult then
        Add("ultimate", rec.ult.long <= AIM.ultMs, Say(SI_FURYSDPSTOOLSET_LINE_ULTIMATE, S1(rec.ult.long), rec.ult.casts),
            SI_FURYSDPSTOOLSET_R_ULT_WAIT, Secs(S1(rec.ult.long)), Say(SI_FURYSDPSTOOLSET_AT_MOST, Secs(S1(AIM.ultMs))))
    end
    Add("resources", rec.low > AIM.dry, Say(SI_FURYSDPSTOOLSET_LINE_RESOURCES, Pct(rec.low)),
        SI_FURYSDPSTOOLSET_R_LOWEST, Pct(rec.low), Say(SI_FURYSDPSTOOLSET_OVER, Pct(AIM.dry)))
    return lines
end

-- The lines as rows: a mark, your number and the aim. The sentence is the row's hover text.
function R.Rows(L, rec)
    local Mark = LibFury.RoleTest.Mark
    L.Heads("", GetString(SI_LIBFURY_PAGE_YOU), GetString(SI_LIBFURY_H_AIM))
    for _, line in ipairs(R.Lines(rec)) do
        L.Row(Mark(line.ok) .. line.name, { false, { line.you, line.ok and "good" or "warn" }, { line.aim, "sub" } }, line.text)
    end
end

-- The level of a test run: 0 (none), 1 Basic, 2 Advanced, 3 Expert; with how many lines were at
-- their aim, how many apply, and how many Advanced needs.
function R.Level(rec, killed)
    local lines = R.Lines(rec)
    local ok = 0
    for _, line in ipairs(lines) do
        if line.ok then ok = ok + 1 end
    end
    local need = math.max(1, math.min(AIM.lines, #lines - 2))
    local tier = 0
    if killed and rec.dps >= AIM.dps[1] and Meets(rec.casting, AIM.castingBasic) then
        tier = 1
        if rec.dps >= AIM.dps[2] and ok >= need then
            tier = 2
            if rec.dps >= AIM.dps[3] and ok == #lines then tier = 3 end
        end
    end
    return tier, ok, #lines, need, lines
end

-- What to fix, one job each: Add(level, title, detail) puts a line on the list.
local function FixLight(Add, rec)
    if not rec.heavyBuild and rec.casts > 0 then
        local detail = string.format(GetString(SI_FURYSDPSTOOLSET_FIX_LIGHT_DETAIL), rec.swapMisses, rec.misses, Sec(rec.weave))
        if rec.misses > rec.casts * (1 - AIM.light) then
            Add("bad", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_LIGHT), rec.misses, rec.casts), detail)
        elseif rec.misses > 0 then
            Add("warn", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_LIGHT), rec.misses, rec.casts), detail)
        else
            Add("good", GetString(SI_FURYSDPSTOOLSET_FIX_LIGHT_GOOD), GetString(SI_LIBFURY_NOTHING_TO_FIX))
        end
    end
end

-- Time casting
local function FixCasting(Add, rec)
    local castDetail = string.format(GetString(SI_FURYSDPSTOOLSET_FIX_CASTING_DETAIL), S1(rec.lostMs), rec.breaks, Sec(rec.longGap))
    if not Meets(rec.casting, AIM.castingBasic) then
        Add("bad", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_CASTING), Pct(rec.casting), Pct(AIM.casting)), castDetail)
    elseif not Meets(rec.casting, AIM.casting) then
        Add("warn", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_CASTING), Pct(rec.casting), Pct(AIM.casting)), castDetail)
    else
        Add("good", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_CASTING_GOOD), Pct(rec.casting)),
            GetString(SI_LIBFURY_NOTHING_TO_FIX))
    end
end

-- The back bar is where the time goes
local function FixBackBar(Add, rec)
    local b1, b2 = rec.bars[1], rec.bars[2]
    if b2 and b2.time > 0.05 and #b2.rows > 0 and #b1.rows > 0 then
        local function BarWeave(bar)
            local sum, n = 0, 0
            for _, row in ipairs(bar.rows) do sum, n = sum + row.weave * row.n, n + row.n end
            return n > 0 and sum / n or 0
        end
        local w1, w2 = BarWeave(b1), BarWeave(b2)
        if w2 > AIM.weaveMs and w2 > w1 * 1.5 then
            Add("warn", GetString(SI_FURYSDPSTOOLSET_FIX_BACK_BAR),
                string.format(GetString(SI_FURYSDPSTOOLSET_FIX_BACK_BAR_DETAIL), Sec(w2), Sec(w1)))
        end
    end
end

-- Effects
local function FixEffects(Add, rec)
    local kept = 0
    for _, k in ipairs(rec.keep) do
        if k.n == 0 then
            Add("warn", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_NEVER_CAST), k.name),
                string.format(GetString(SI_FURYSDPSTOOLSET_FIX_NEVER_CAST_DETAIL), zo_round(k.dur / 1000)))
        elseif k.pct < AIM.keep then
            Add(k.pct < LibFury.Roles.UP_FAIR and "bad" or "warn", string.format(GetString(SI_LIBFURY_FIX_DOWN), k.name, Pct(1 - k.pct)),
                string.format(GetString(SI_FURYSDPSTOOLSET_FIX_DOWN_DETAIL), k.drops, S1(k.longDrop), zo_round(k.dur / 1000)))
        else
            kept = kept + 1
        end
        if k.early >= 2 then
            Add("warn", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_EARLY), k.name, k.early),
                string.format(GetString(SI_FURYSDPSTOOLSET_FIX_EARLY_DETAIL), zo_round(k.dur / 1000)))
        end
    end
    if kept > 0 and kept == #rec.keep then
        Add("good", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_KEEP_GOOD), kept, Pct(AIM.keep)),
            GetString(SI_LIBFURY_NOTHING_TO_FIX))
    end
end

-- Finisher
local function FixFinisher(Add, rec)
    local fin = rec.fin
    if fin and fin.reached then
        if not fin.delay then
            Add("bad", string.format(GetString(SI_FURYSDPSTOOLSET_LINE_FINISHER_NEVER), fin.line),
                GetString(SI_FURYSDPSTOOLSET_FIX_FINISHER_DETAIL))
        elseif fin.delay > AIM.finMs then
            Add("warn", string.format(GetString(SI_FURYSDPSTOOLSET_LINE_FINISHER), S1(fin.delay), fin.line),
                GetString(SI_FURYSDPSTOOLSET_FIX_FINISHER_DETAIL))
        else
            Add("good", string.format(GetString(SI_FURYSDPSTOOLSET_LINE_FINISHER), S1(fin.delay), fin.line),
                string.format(GetString(SI_FURYSDPSTOOLSET_FIX_FINISHER_GOOD), fin.casts))
        end
    end
end

-- Ultimate
local function FixUltimate(Add, rec)
    if rec.ult then
        local text = string.format(GetString(SI_FURYSDPSTOOLSET_LINE_ULTIMATE), S1(rec.ult.long), rec.ult.casts)
        if rec.ult.long > AIM.ultMs then
            Add("warn", text, string.format(GetString(SI_FURYSDPSTOOLSET_FIX_ULTIMATE_DETAIL), rec.ult.cost))
        else
            Add("good", text, GetString(SI_LIBFURY_NOTHING_TO_FIX))
        end
    end
end

-- Resources
local function FixResources(Add, rec)
    if rec.low <= AIM.dry then
        Add("bad", GetString(SI_LIBFURY_FIX_DRY), GetString(SI_LIBFURY_FIX_DRY_DETAIL))
    else
        Add("good", string.format(GetString(SI_FURYSDPSTOOLSET_LINE_RESOURCES), Pct(rec.low)), GetString(SI_LIBFURY_NOTHING_TO_FIX))
    end
end

-- Weapon enchants. Two weapons on one bar (dual wield): each line names its enchant, so the two can be told apart
local function FixEnchants(Add, rec)
    local onBar = {}
    for _, e in ipairs(rec.ench or {}) do onBar[e.bar] = (onBar[e.bar] or 0) + 1 end
    for _, e in ipairs(rec.ench or {}) do
        local which = onBar[e.bar] > 1 and (" (" .. e.name .. ")") or ""
        if e.poison then
            Add("warn", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_POISON), e.bar) .. which,
                string.format(GetString(SI_FURYSDPSTOOLSET_FIX_POISON_DETAIL), e.name))
        elseif e.could >= 5 and e.n < e.could * 0.6 then
            Add("warn", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_ENCHANT), e.bar, e.n, e.could) .. which,
                GetString(SI_FURYSDPSTOOLSET_FIX_ENCHANT_DETAIL))
        end
    end
end

-- Numbers past their cap
local function FixCaps(Add, rec)
    local T = DT.Theme
    if rec.pen and rec.pen.avg > DT.Fight.ENEMY_ARMOR + 1500 then
        Add("warn", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_PEN), T.Num(zo_round(rec.pen.avg)), T.Num(DT.Fight.ENEMY_ARMOR)),
            GetString(SI_FURYSDPSTOOLSET_FIX_PEN_DETAIL))
    end
    local crit = rec.critDamage and LibFury.Roles.CritWithBase(rec.critDamage.avg)
    if crit and crit > CRIT_CAP + 2 then
        Add("warn", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_CRIT), zo_round(crit), CRIT_CAP),
            GetString(SI_FURYSDPSTOOLSET_FIX_CRIT_DETAIL))
    end
end

-- What to fix, worst first.
function R.Fixes(rec)
    local T = DT.Theme
    local fixes = {}
    local function Add(level, title, detail) fixes[#fixes + 1] = { level = level, title = title, detail = detail } end
    FixLight(Add, rec)
    DT.Did.LightFix(Add, rec)
    FixCasting(Add, rec)
    FixBackBar(Add, rec)
    FixEffects(Add, rec)
    FixFinisher(Add, rec)
    FixUltimate(Add, rec)
    FixResources(Add, rec)
    LibFury.Roles.Charges.Fixes(Add, T, rec.charges, "dps")
    FixEnchants(Add, rec)
    FixCaps(Add, rec)
    return LibFury.Roles.SortFixes(fixes)
end

-- The fight's head line: who, where, how long, how much.
function R.Head(rec)
    local T = DT.Theme
    return string.format("%s · %s · %s · %s · %s", rec.account or "", rec.target or rec.zone or "", DT.Clock(rec.ms),
        string.format(GetString(SI_FURYSDPSTOOLSET_N_DPS), T.Num(zo_round(rec.dps))), T.DateTime(rec.time))
end

-- Copy as text: tabs between columns, one line per row.
local function Row(...) return table.concat({ ... }, "\t") end

function R.Text(rec)
    local T = DT.Theme
    local out = { R.Head(rec), "" }
    local function Put(...) out[#out + 1] = Row(...) end
    Put(GetString(SI_FURYSDPSTOOLSET_COL_SKILL), "#", GetString(SI_FURYSDPSTOOLSET_COL_WEAVE), GetString(SI_FURYSDPSTOOLSET_COL_MISS),
        GetString(SI_LIBFURY_TIME), GetString(SI_FURYSDPSTOOLSET_COL_LASTS))
    for i, bar in ipairs(rec.bars) do
        Put(string.format(GetString(SI_FURYSDPSTOOLSET_BAR_HEAD), i, Pct(bar.time), Pct(bar.dmg)))
        if bar.la > 0 then
            Put(GetString(SI_FURYSDPSTOOLSET_LIGHT_ATTACK), bar.la, Sec(bar.wait), "", "", "")
        end
        for _, row in ipairs(bar.rows) do
            Put(row.name, row.n, Sec(row.weave), row.miss, row.time > 0 and S1(row.time) or "", row.dur > 0 and zo_round(row.dur / 1000)
                or "")
        end
    end
    out[#out + 1] = ""
    Put(GetString(SI_FURYSDPSTOOLSET_WEAVING_AVERAGE), Sec(rec.weave))
    Put(GetString(SI_FURYSDPSTOOLSET_TIME_LOST), S1(rec.lostMs))
    Put(GetString(SI_FURYSDPSTOOLSET_WEAPON_ATTACKS), rec.lights + rec.heavies)
    Put(GetString(SI_FURYSDPSTOOLSET_SKILLS), rec.casts)
    for _, e in ipairs(rec.stopped or {}) do Put(GetString(SI_FURYSDPSTOOLSET_INTERRUPTED) .. ": " .. e.name, e.n) end
    Put(GetString(SI_FURYSDPSTOOLSET_MISSES), rec.misses)
    for _, e in ipairs(rec.ench or {}) do
        Put(string.format(GetString(SI_FURYSDPSTOOLSET_ENCHANT_ROW), e.bar, e.name), e.n .. " / " .. e.could)
    end
    for _, e in ipairs(rec.procs or {}) do Put(e.name, e.could and e.n .. " / " .. e.could or e.n) end
    out[#out + 1] = ""
    Put(GetString(SI_LIBFURY_ACTIVE_TIME), DT.Clock(rec.ms))
    Put(GetString(SI_LIBFURY_DAMAGE), T.Num(rec.dmg))
    Put("DPS", T.Num(zo_round(rec.dps)))
    out[#out + 1] = ""
    Put(GetString(SI_FURYSDPSTOOLSET_COL_SKILL), GetString(SI_LIBFURY_SHARE), "DPS", GetString(SI_LIBFURY_DAMAGE),
        GetString(SI_LIBFURY_HITS), GetString(SI_FURYSDPSTOOLSET_COL_CRITICAL))
    for _, a in ipairs(rec.abil) do
        local name = a.name
        if a.rest then name = GetString(SI_FURYSDPSTOOLSET_EVERYTHING_ELSE) end
        Put(name, Pct(rec.dmg > 0 and a.dmg / rec.dmg or 0),
            T.Num(zo_round(a.dmg * 1000 / rec.ms)), T.Num(a.dmg), a.hits, Pct(a.hits > 0 and a.crits / a.hits or 0))
    end
    DT.Did.Text(out, rec)
    out[#out + 1] = ""
    out[#out + 1] = GetString(SI_LIBFURY_WHAT_TO_FIX)
    for _, fix in ipairs(R.Fixes(rec)) do
        if fix.level ~= "good" then out[#out + 1] = "- " .. fix.title .. " " .. fix.detail end
    end
    return table.concat(out, "\n")
end
