-- Fury's DPS Toolset - reading a fight's record
-- The 6 play lines, the level, and "What to fix". It says what happened in plain words, never
-- which skill or gear to change.
--
-- The aims (Albert 2026-12-21: "let's start with those and adjust if needed"):
--   T1 light attacks   9 in 10 skills have a light attack before them (left out for a heavy attack build)
--   T2 time casting    90% (85% for Basic)
--   T3 kept up         every effect that lasts 8 seconds or longer is up 90% of the time
--   T4 finisher        started within 3 seconds of the enemy going under the finisher's line
--   T5 ultimate        never ready and unused for more than 10 seconds (ready = you have the cost
--                      of your most expensive slotted ultimate)
--   T6 resources       your main resource never at 2% or less
-- The level needs its damage AND its lines (Albert 2026-12-21: "I don't care if you carried 6
-- play lines if your DPS is crap"): Basic 80,000 DPS, the kill finished and time casting 85%;
-- Advanced 110,000 and 4 of the 6 lines; Expert 150,000 and all 6. A line that does not apply to
-- your bars (no finisher, nothing to keep up, no ultimate) is left out and never counts against you.

local DT = FurysDPSToolset
local R = {}
DT.Report = R

R.AIM = {
    light = 0.9, casting = 0.9, castingBasic = 0.85, keep = 0.9, finMs = 3000, ultMs = 10000, dry = 0.02,
    weaveMs = 200, dps = { 80000, 110000, 150000 }, lines = 4,
}
local AIM = R.AIM
local CRIT_CAP = 125
local WORN = { EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST, EQUIP_SLOT_LEGS,
    EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2, EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND,
    EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF }
R.WORN = WORN
local FOOD_MIN, FOOD_MAX = 20 * 60, 3 * 60 * 60

local function Pct(share) return DT.Pct(share) end
local function Sec(ms) return DT.Sec(ms) end
local function S1(ms) return DT.Theme.Fmt("%.1f", (ms or 0) / 1000) end

-- Your food or drink: its name and the seconds left, or nil.
function R.Food()
    -- 2026.12.23.02 (full review E6): LibFury's reader (2026.12.23.04 and later) leaves out
    -- experience scrolls and drinks, which last as long as food but are not food.
    if LibFury.Ready and LibFury.Ready.Food then
        local left, name = LibFury.Ready.Food()
        return name, left or 0
    end
    local now, best, bestLeft = GetFrameTimeSeconds(), nil, 0
    for i = 1, GetNumBuffs("player") do
        local name, started, ends, _, _, _, _, effectType = GetUnitBuffInfo("player", i)
        local length = ends - started
        if effectType == BUFF_EFFECT_TYPE_BUFF and length >= FOOD_MIN and length <= FOOD_MAX and ends - now > bestLeft then
            best, bestLeft = zo_strformat(SI_ABILITY_NAME, name), ends - now
        end
    end
    return best, bestLeft
end

function R.Mundus()
    local list = {}
    for _, index in ipairs({ GetUnitActiveMundusStoneBuffIndices("player") }) do
        list[#list + 1] = zo_strformat(SI_ABILITY_NAME, (GetUnitBuffInfo("player", index)))
    end
    return list
end

-- What you wore and ran, kept with the record for Sheet 1.
function R.Snapshot()
    local snap = { gear = {}, cp = {}, mundus = R.Mundus(), food = R.Food() }
    for _, slot in ipairs(WORN) do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then snap.gear[#snap.gear + 1] = link end
    end
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    for slot = first, last do
        local id = GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION)
        if id and id ~= 0 then snap.cp[#snap.cp + 1] = zo_strformat("<<1>>", GetChampionSkillName(id)) end
    end
    return snap
end

------------------------------------------------------------------------------
-- The 6 lines. Each: { key, ok = true, false or nil (does not apply), text }
------------------------------------------------------------------------------
function R.Lines(rec)
    local lines = {}
    local function Add(key, ok, text) lines[#lines + 1] = { key = key, ok = ok, text = text } end
    if not rec.heavyBuild then
        Add("light", rec.casts > 0 and rec.misses <= rec.casts * (1 - AIM.light),
            string.format(GetString(SI_FURYSDPSTOOLSET_LINE_LIGHT), rec.misses, rec.casts, Sec(rec.weave)))
    end
    Add("casting", rec.casting >= AIM.casting,
        string.format(GetString(SI_FURYSDPSTOOLSET_LINE_CASTING), Pct(rec.casting), Sec(rec.longGap)))
    if #rec.keep > 0 then
        local good = 0
        for _, k in ipairs(rec.keep) do
            if k.pct >= AIM.keep then good = good + 1 end
        end
        Add("keep", good == #rec.keep,
            string.format(GetString(SI_FURYSDPSTOOLSET_LINE_KEEP), good, #rec.keep, Pct(AIM.keep)))
    end
    local fin = rec.fin
    if fin and fin.reached then
        if fin.delay then
            Add("finisher", fin.delay <= AIM.finMs, string.format(GetString(SI_FURYSDPSTOOLSET_LINE_FINISHER), S1(fin.delay), fin.line))
        else
            Add("finisher", false, string.format(GetString(SI_FURYSDPSTOOLSET_LINE_FINISHER_NEVER), fin.line))
        end
    end
    if rec.ult then
        Add("ultimate", rec.ult.long <= AIM.ultMs,
            string.format(GetString(SI_FURYSDPSTOOLSET_LINE_ULTIMATE), S1(rec.ult.long), rec.ult.casts))
    end
    Add("resources", rec.low > AIM.dry, string.format(GetString(SI_FURYSDPSTOOLSET_LINE_RESOURCES), Pct(rec.low)))
    return lines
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
    if killed and rec.dps >= AIM.dps[1] and rec.casting >= AIM.castingBasic then
        tier = 1
        if rec.dps >= AIM.dps[2] and ok >= need then
            tier = 2
            if rec.dps >= AIM.dps[3] and ok == #lines then tier = 3 end
        end
    end
    return tier, ok, #lines, need, lines
end

------------------------------------------------------------------------------
-- What to fix: worst first. Each: { level = "bad", "warn" or "good", title, detail }
------------------------------------------------------------------------------
local ORDER = { bad = 1, warn = 2, good = 3 }

function R.Fixes(rec)
    local T = DT.Theme
    local fixes = {}
    local function Add(level, title, detail) fixes[#fixes + 1] = { level = level, title = title, detail = detail, at = #fixes } end
    -- light attacks
    if not rec.heavyBuild and rec.casts > 0 then
        local detail = string.format(GetString(SI_FURYSDPSTOOLSET_FIX_LIGHT_DETAIL), rec.swapMisses, rec.misses, Sec(rec.weave))
        if rec.misses > rec.casts * (1 - AIM.light) then
            Add("bad", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_LIGHT), rec.misses, rec.casts), detail)
        elseif rec.misses > 0 then
            Add("warn", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_LIGHT), rec.misses, rec.casts), detail)
        else
            Add("good", GetString(SI_FURYSDPSTOOLSET_FIX_LIGHT_GOOD), GetString(SI_FURYSDPSTOOLSET_NOTHING_TO_FIX))
        end
    end
    -- time casting
    local castDetail = string.format(GetString(SI_FURYSDPSTOOLSET_FIX_CASTING_DETAIL), S1(rec.lostMs), rec.breaks, Sec(rec.longGap))
    if rec.casting < AIM.castingBasic then
        Add("bad", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_CASTING), Pct(rec.casting), Pct(AIM.casting)), castDetail)
    elseif rec.casting < AIM.casting then
        Add("warn", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_CASTING), Pct(rec.casting), Pct(AIM.casting)), castDetail)
    else
        Add("good", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_CASTING_GOOD), Pct(rec.casting)), GetString(SI_FURYSDPSTOOLSET_NOTHING_TO_FIX))
    end
    -- the back bar is where the time goes
    local b1, b2 = rec.bars[1], rec.bars[2]
    if b2 and b2.time > 0.05 and #b2.rows > 0 and #b1.rows > 0 then
        local function BarWeave(bar)
            local sum, n = 0, 0
            for _, row in ipairs(bar.rows) do sum, n = sum + row.weave * row.n, n + row.n end
            return n > 0 and sum / n or 0
        end
        local w1, w2 = BarWeave(b1), BarWeave(b2)
        if w2 > AIM.weaveMs and w2 > w1 * 1.5 then
            Add("warn", GetString(SI_FURYSDPSTOOLSET_FIX_BACK_BAR), string.format(GetString(SI_FURYSDPSTOOLSET_FIX_BACK_BAR_DETAIL), Sec(w2), Sec(w1)))
        end
    end
    -- effects
    local kept = 0
    for _, k in ipairs(rec.keep) do
        if k.n == 0 then
            Add("warn", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_NEVER_CAST), k.name),
                string.format(GetString(SI_FURYSDPSTOOLSET_FIX_NEVER_CAST_DETAIL), zo_round(k.dur / 1000)))
        elseif k.pct < AIM.keep then
            Add(k.pct < 0.75 and "bad" or "warn", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_DOWN), k.name, Pct(1 - k.pct)),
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
        Add("good", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_KEEP_GOOD), kept, Pct(AIM.keep)), GetString(SI_FURYSDPSTOOLSET_NOTHING_TO_FIX))
    end
    -- finisher
    local fin = rec.fin
    if fin and fin.reached then
        if not fin.delay then
            Add("bad", string.format(GetString(SI_FURYSDPSTOOLSET_LINE_FINISHER_NEVER), fin.line), GetString(SI_FURYSDPSTOOLSET_FIX_FINISHER_DETAIL))
        elseif fin.delay > AIM.finMs then
            Add("warn", string.format(GetString(SI_FURYSDPSTOOLSET_LINE_FINISHER), S1(fin.delay), fin.line), GetString(SI_FURYSDPSTOOLSET_FIX_FINISHER_DETAIL))
        else
            Add("good", string.format(GetString(SI_FURYSDPSTOOLSET_LINE_FINISHER), S1(fin.delay), fin.line),
                string.format(GetString(SI_FURYSDPSTOOLSET_FIX_FINISHER_GOOD), fin.casts))
        end
    end
    -- ultimate
    if rec.ult then
        local text = string.format(GetString(SI_FURYSDPSTOOLSET_LINE_ULTIMATE), S1(rec.ult.long), rec.ult.casts)
        if rec.ult.long > AIM.ultMs then
            Add("warn", text, string.format(GetString(SI_FURYSDPSTOOLSET_FIX_ULTIMATE_DETAIL), rec.ult.cost))
        else
            Add("good", text, GetString(SI_FURYSDPSTOOLSET_NOTHING_TO_FIX))
        end
    end
    -- resources
    if rec.low <= AIM.dry then
        Add("bad", GetString(SI_FURYSDPSTOOLSET_FIX_DRY), GetString(SI_FURYSDPSTOOLSET_FIX_DRY_DETAIL))
    else
        Add("good", string.format(GetString(SI_FURYSDPSTOOLSET_LINE_RESOURCES), Pct(rec.low)), GetString(SI_FURYSDPSTOOLSET_NOTHING_TO_FIX))
    end
    -- weapon enchants
    for _, e in ipairs(rec.ench or {}) do
        if e.poison then
            Add("warn", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_POISON), e.bar), string.format(GetString(SI_FURYSDPSTOOLSET_FIX_POISON_DETAIL), e.name))
        elseif e.could >= 5 and e.n < e.could * 0.6 then
            Add("warn", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_ENCHANT), e.bar, e.n, e.could), GetString(SI_FURYSDPSTOOLSET_FIX_ENCHANT_DETAIL))
        end
    end
    -- numbers past their cap
    if rec.pen and rec.pen.avg > DT.Fight.ENEMY_ARMOR + 1500 then
        Add("warn", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_PEN), T.Num(zo_round(rec.pen.avg)), T.Num(DT.Fight.ENEMY_ARMOR)),
            GetString(SI_FURYSDPSTOOLSET_FIX_PEN_DETAIL))
    end
    if rec.critDamage and rec.critDamage.avg > CRIT_CAP + 2 then
        Add("warn", string.format(GetString(SI_FURYSDPSTOOLSET_FIX_CRIT), zo_round(rec.critDamage.avg), CRIT_CAP), GetString(SI_FURYSDPSTOOLSET_FIX_CRIT_DETAIL))
    end
    table.sort(fixes, function(a, b)
        if ORDER[a.level] ~= ORDER[b.level] then return ORDER[a.level] < ORDER[b.level] end
        return a.at < b.at
    end)
    return fixes
end

-- The fight's head line: who, where, how long, how much.
function R.Head(rec)
    local T = DT.Theme
    return string.format("%s · %s · %s · %s · %s", rec.account or "", rec.target or rec.zone or "", DT.Clock(rec.ms),
        string.format(GetString(SI_FURYSDPSTOOLSET_N_DPS), T.Num(zo_round(rec.dps))), T.DateTime(rec.time))
end

------------------------------------------------------------------------------
-- Copy as text: tabs between columns, one line per row.
------------------------------------------------------------------------------
local function Row(...) return table.concat({ ... }, "\t") end

function R.Text(rec)
    local T = DT.Theme
    local out = { R.Head(rec), "" }
    local function Put(...) out[#out + 1] = Row(...) end
    Put(GetString(SI_FURYSDPSTOOLSET_COL_SKILL), "#", GetString(SI_FURYSDPSTOOLSET_COL_WEAVE), GetString(SI_FURYSDPSTOOLSET_COL_MISS),
        GetString(SI_FURYSDPSTOOLSET_COL_TIME), GetString(SI_FURYSDPSTOOLSET_COL_LASTS))
    for i, bar in ipairs(rec.bars) do
        Put(string.format(GetString(SI_FURYSDPSTOOLSET_BAR_HEAD), i, Pct(bar.time), Pct(bar.dmg)))
        if bar.la > 0 then Put(GetString(SI_FURYSDPSTOOLSET_LIGHT_ATTACK), bar.la, Sec(bar.wait), "", "", "") end
        for _, row in ipairs(bar.rows) do
            Put(row.name, row.n, Sec(row.weave), row.miss, row.time > 0 and S1(row.time) or "", row.dur > 0 and zo_round(row.dur / 1000) or "")
        end
    end
    out[#out + 1] = ""
    Put(GetString(SI_FURYSDPSTOOLSET_WEAVING_AVERAGE), Sec(rec.weave))
    Put(GetString(SI_FURYSDPSTOOLSET_TIME_LOST), S1(rec.lostMs))
    Put(GetString(SI_FURYSDPSTOOLSET_WEAPON_ATTACKS), rec.lights + rec.heavies)
    Put(GetString(SI_FURYSDPSTOOLSET_SKILLS), rec.casts)
    Put(GetString(SI_FURYSDPSTOOLSET_MISSES), rec.misses)
    for _, e in ipairs(rec.ench or {}) do
        Put(string.format(GetString(SI_FURYSDPSTOOLSET_ENCHANT_ROW), e.bar, e.name), e.n .. " / " .. e.could)
    end
    out[#out + 1] = ""
    Put(GetString(SI_FURYSDPSTOOLSET_ACTIVE_TIME), DT.Clock(rec.ms))
    Put(GetString(SI_FURYSDPSTOOLSET_DAMAGE), T.Num(rec.dmg))
    Put("DPS", T.Num(zo_round(rec.dps)))
    out[#out + 1] = ""
    Put(GetString(SI_FURYSDPSTOOLSET_COL_SKILL), GetString(SI_FURYSDPSTOOLSET_COL_SHARE), "DPS", GetString(SI_FURYSDPSTOOLSET_DAMAGE),
        GetString(SI_FURYSDPSTOOLSET_COL_HITS), GetString(SI_FURYSDPSTOOLSET_COL_CRITICAL))
    for _, a in ipairs(rec.abil) do
        local name = a.name
        if a.rest then name = GetString(SI_FURYSDPSTOOLSET_EVERYTHING_ELSE) end
        Put(name, Pct(rec.dmg > 0 and a.dmg / rec.dmg or 0),
            T.Num(zo_round(a.dmg * 1000 / rec.ms)), T.Num(a.dmg), a.hits, Pct(a.hits > 0 and a.crits / a.hits or 0))
    end
    out[#out + 1] = ""
    out[#out + 1] = GetString(SI_FURYSDPSTOOLSET_WHAT_TO_FIX)
    for _, fix in ipairs(R.Fixes(rec)) do
        if fix.level ~= "good" then out[#out + 1] = "- " .. fix.title .. " " .. fix.detail end
    end
    return table.concat(out, "\n")
end
