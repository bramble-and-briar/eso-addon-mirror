-- Fury's DPS Toolset - one recorder for the fight
-- Everything else asks here. It listens (through LibFury's shared fight reader) only while a part
-- that needs it is on, or a test runs. A fight starts when you enter combat and ends 3 seconds
-- after you leave it. Then it becomes a record (FI.Record) for the sheets, the saved fights and
-- the test. What the words mean, everywhere in this addon:
--   skill        a press of one of your 5 skills or your ultimate
--   weave        the dead time after a skill before your next skill started: the time between the
--                moment the skill let you act again (1 second after the press, or the end of a
--                longer cast or channel) and the next press. A pause of over 3 seconds is a break,
--                not a weave: it counts as lost time but not in the weaving average.
--   miss         a skill pressed with no light or heavy attack since the skill before it
--   Time         the average time between two presses of the same skill
--   kept up      an effect counts as up for its own length after each cast, from its first cast
--   early        a recast with more than 3 seconds of the effect left
--   active time  from your first hit to your last

local DT = FurysDPSToolset
local FI = {}
DT.Fight = FI

local NAME = "FurysDPSToolset_Fight"
local TICK = 200            -- ms between samples
local SLOW_EVERY = 3        -- stats, buffs and debuffs are read every 3rd sample (600 ms)
local BREAK_MS = 3000       -- a pause this long is a break, not a weave
local EARLY_MS = 3000       -- a recast with more than this left is early
local ENEMY_ARMOR = 18200   -- an instanced (dungeon and trial) enemy's resistance
local BREACH = { { 53881, 5948 }, { 61742, 2974 } }   -- Major and Minor Breach: an id that names it, armor taken off
local MAX_ROWS = 8          -- skills listed per bar
local MAX_ABILITIES = 11    -- damage by skill: this many, the rest as one line
local MAX_BUFFS = 7
local LONG_BUFF_S = 300     -- a buff longer than this (food, a long passive) is left out of the lists
FI.ENEMY_ARMOR = ENEMY_ARMOR

local CRIT = { [ACTION_RESULT_CRITICAL_DAMAGE] = true, [ACTION_RESULT_DOT_TICK_CRITICAL] = true }
local DIRECT = { [ACTION_RESULT_DAMAGE] = true, [ACTION_RESULT_CRITICAL_DAMAGE] = true }
local STATS = { STAT_POWER, STAT_SPELL_POWER, STAT_CRITICAL_STRIKE, STAT_SPELL_CRITICAL }
local IS_CRIT_STAT = { [STAT_CRITICAL_STRIKE] = true, [STAT_SPELL_CRITICAL] = true }
local POWERS = {
    magicka = COMBAT_MECHANIC_FLAGS_MAGICKA, stamina = COMBAT_MECHANIC_FLAGS_STAMINA, ultimate = COMBAT_MECHANIC_FLAGS_ULTIMATE,
}

local listening = false
local F             -- the fight now (nil out of a fight)
local last          -- the last finished fight's record (not saved)
local endListeners = {}
local breachNames

function FI.Current() return F end
function FI.Last() return last end
function FI.OnEnd(fn) endListeners[#endListeners + 1] = fn end

-- The enemy to read: the first living boss, or a hostile enemy under the crosshair.
local BOSS_TAGS = {}
for i = 1, BOSS_RANK_ITERATION_END do BOSS_TAGS[i] = "boss" .. i end
function DT.TargetUnit()
    for _, tag in ipairs(BOSS_TAGS) do
        if DoesUnitExist(tag) and not IsUnitDead(tag) then return tag end
    end
    if DoesUnitExist("reticleover") and not IsUnitPlayer("reticleover") and IsUnitAttackable("reticleover") then
        return "reticleover"
    end
    return nil
end

local function Share(tag, power)
    local current, max = GetUnitPower(tag, power)
    if not max or max <= 0 then return 1, 0 end
    return current / max, max
end

------------------------------------------------------------------------------
-- A new fight
------------------------------------------------------------------------------
local function NewFight(startMs)
    -- 2026.12.23.02 (full review C6: both bars and the enchants were read again in the frame of
    -- every pull). The kept copy is read again only when bars or gear changed. A fight adds to
    -- byAbility (a morph that swaps while it runs), so it gets its own copy of that list.
    local base = DT.Skills.Cached()
    local sk = {}
    for key, value in pairs(base) do sk[key] = value end
    sk.byAbility = {}
    for id, info in pairs(base.byAbility) do sk.byAbility[id] = info end
    local _, magMax = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_MAGICKA)
    local _, stamMax = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_STAMINA)
    F = {
        startMs = startMs, sk = sk, bar = GetActiveHotbarCategory(),
        casts = 0, lights = 0, heavies = 0, misses = 0, swapMisses = 0,
        lostMs = 0, weaveMs = 0, weaveN = 0, longGap = 0, breaks = 0,
        weaponSince = false, by = {}, la = {},
        ticks = 0, barTicks = {}, barDmg = {},
        dmg = 0, normal = 0, crit = 0, blocked = 0, shielded = 0, hitsN = 0, hitsC = 0,
        series = {}, seriesN = 0,   -- damage per 2 seconds from your first hit, for the graph on Fights
        abil = {}, targets = {}, enchN = {},
        keep = {}, early = 0,
        finCasts = 0, ultCasts = 0, ultLong = 0,
        main = magMax >= stamMax and COMBAT_MECHANIC_FLAGS_MAGICKA or COMBAT_MECHANIC_FLAGS_STAMINA,
        low = 1, res = { magicka = { g = 0, s = 0 }, stamina = { g = 0, s = 0 }, ultimate = { g = 0, s = 0 } },
        stat = {}, statDmg = 0, pen = { sum = 0, w = 0, max = 0, overW = 0, base = 0 },
        buffs = {}, debuffs = {}, slow = 0, tgtMax = 0,
    }
    for _, info in ipairs(sk.rows) do
        F.keep[info.name] = { name = info.name, dur = info.dur, icon = info.icon, up = 0, untilMs = 0, drops = 0, longDrop = 0, early = 0, n = 0 }
    end
end

------------------------------------------------------------------------------
-- Your presses
------------------------------------------------------------------------------
local function OnSlotUsed(slot)
    if not F then return end
    local now = GetFrameTimeMilliseconds()
    local bar = GetActiveHotbarCategory()
    F.bar = bar
    if slot == 1 or slot == 2 then
        if slot == 1 then
            F.lights = F.lights + 1
            local la = F.la[bar]
            if not la then
                la = { n = 0, waitMs = 0, waitN = 0 }
                F.la[bar] = la
            end
            la.n = la.n + 1
            F.lightAt, F.lightBar = now, bar
        else
            F.heavies = F.heavies + 1
        end
        F.weaponSince = true
        return
    end
    if slot < LibFury.FIRST_SKILL_SLOT or slot > LibFury.ULT_SLOT then return end
    local id = DT.Skills.SlotAbility(slot, bar)
    if not id or id == 0 then return end
    local sk = F.sk
    local info = sk.byAbility[id]
    if not info then
        -- a skill that changed on the bar since the fight began (a morph that swaps while it runs)
        info = { id = id, bar = bar, name = zo_strformat(SI_ABILITY_NAME, GetAbilityName(id)), dur = 0, busyMs = 1000,
                 ult = slot == LibFury.ULT_SLOT }
        local known = sk.byName[info.name]
        if known then info = known end
        sk.byAbility[id] = info
    end
    -- the dead time since the skill before this one
    if F.readyAt then
        local gap = math.max(0, now - F.readyAt)
        F.lostMs = F.lostMs + gap
        if gap >= BREAK_MS then
            F.breaks = F.breaks + 1
        else
            F.weaveMs, F.weaveN = F.weaveMs + gap, F.weaveN + 1
            F.prev.weaveMs, F.prev.weaveN = F.prev.weaveMs + gap, F.prev.weaveN + 1
            if gap > F.longGap then F.longGap = gap end
        end
    end
    local key = bar .. ":" .. info.name
    local e = F.by[key]
    if not e then
        e = { name = info.name, bar = bar, n = 0, weaveMs = 0, weaveN = 0, miss = 0, first = now, dur = info.keep and info.dur or 0,
              ult = info.ult, line = info.line }
        F.by[key] = e
    end
    e.n, e.last = e.n + 1, now
    if F.weaponSince then
        if F.lightAt and F.lightAt >= (F.castAt or 0) then
            local la = F.la[F.lightBar]
            la.waitMs, la.waitN = la.waitMs + (now - F.lightAt), la.waitN + 1
        end
    else
        e.miss = e.miss + 1
        F.misses = F.misses + 1
        if F.castBar and F.castBar ~= bar then F.swapMisses = F.swapMisses + 1 end
    end
    F.weaponSince = false
    F.firstCast = F.firstCast or now
    F.casts, F.castAt, F.castBar, F.prev = F.casts + 1, now, bar, e
    F.readyAt = now + (info.busyMs or 1000)
    -- what you keep up
    local k = F.keep[info.name]
    if k then
        if k.n > 0 then
            if k.untilMs - now > EARLY_MS then
                k.early = k.early + 1
                F.early = F.early + 1
            elseif now > k.untilMs then
                k.drops = k.drops + 1
                if now - k.untilMs > k.longDrop then k.longDrop = now - k.untilMs end
            end
        else
            k.first = now
        end
        k.up = k.up + (now + k.dur) - math.max(now, k.untilMs)
        k.untilMs = now + k.dur
        k.n = k.n + 1
    end
    if info.line then
        F.finCasts = F.finCasts + 1
        if F.underAt and not F.finAt then F.finAt = now end
    end
    if info.ult then
        F.ultCasts = F.ultCasts + 1
        F.readySince = nil
    end
end

------------------------------------------------------------------------------
-- Your damage (and your pets')
------------------------------------------------------------------------------
local names = {}    -- raw ability name -> its formatted name
local targetNames = {}   -- raw target name -> its formatted name
local SERIES_MS, SERIES_MAX = 2000, 900   -- the graph: 2 second stretches, 30 minutes at most
local function OnDamage(pet, result, isError, abilityName, _, _, _, _, targetName, targetType, hitValue)
    if isError or not F or hitValue <= 0 or targetType == COMBAT_UNIT_TYPE_PLAYER then return end
    -- 2026.12.21.07 "Count only damage on bosses": in a fight with a boss, a hit on anything
    -- else is left out of every number. A fight with no boss counts everything.
    if F.bossNames then
        local target = targetNames[targetName]
        if not target then
            target = zo_strformat("<<1>>", targetName)
            targetNames[targetName] = target
        end
        if not F.bossNames[target] then return end
    end
    local now = GetFrameTimeMilliseconds()
    F.firstHit = F.firstHit or now
    F.lastHit = now
    F.dmg = F.dmg + hitValue
    local bucket = math.floor((now - F.firstHit) / SERIES_MS) + 1
    if bucket <= SERIES_MAX then
        -- stretches with no hit are 0, so the list has no holes
        for i = F.seriesN + 1, bucket do F.series[i] = 0 end
        if bucket > F.seriesN then F.seriesN = bucket end
        F.series[bucket] = F.series[bucket] + hitValue
    end
    local crit = CRIT[result] == true
    if crit then
        F.crit, F.hitsC = F.crit + hitValue, F.hitsC + 1
    else
        F.hitsN = F.hitsN + 1
        if result == ACTION_RESULT_BLOCKED_DAMAGE then
            F.blocked = F.blocked + hitValue
        elseif result == ACTION_RESULT_DAMAGE_SHIELDED then
            F.shielded = F.shielded + hitValue
        else
            F.normal = F.normal + hitValue
        end
    end
    F.barDmg[F.bar] = (F.barDmg[F.bar] or 0) + hitValue
    F.targets[targetName] = (F.targets[targetName] or 0) + hitValue
    local name = names[abilityName]
    if not name then
        name = zo_strformat(SI_ABILITY_NAME, abilityName)
        names[abilityName] = name
    end
    if name == "" then name = "?" end
    local a = F.abil[name]
    if not a then
        a = { dmg = 0, hits = 0, crits = 0, pet = pet, ench = DT.Skills.EnchantFor(F.sk, name) or false }
        F.abil[name] = a
    end
    a.dmg, a.hits = a.dmg + hitValue, a.hits + 1
    if crit then a.crits = a.crits + 1 end
    if a.ench and DIRECT[result] then F.enchN[a.ench] = (F.enchN[a.ench] or 0) + 1 end
end

local function OnPower(key, value)
    if not F then return end
    local r = F.res[key]
    if r.last then
        local d = value - r.last
        if d > 0 then r.g = r.g + d else r.s = r.s - d end
    end
    r.last = value
end

------------------------------------------------------------------------------
-- Samples
------------------------------------------------------------------------------
local function CritDamage()
    local _, _, percent = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_CRITICAL_DAMAGE)
    return percent or 0
end

local function AddStat(key, value, weight)
    local s = F.stat[key]
    if not s then
        s = { sum = 0, w = 0, max = 0 }
        F.stat[key] = s
    end
    s.sum, s.w = s.sum + value * weight, s.w + weight
    if value > s.max then s.max = value end
end

local function Effects(list, into, mineOnly)
    for _, e in ipairs(list) do
        if (not mineOnly or e.byMe) and e.ending > e.started and e.ending - e.started <= LONG_BUFF_S then
            local b = into[e.name]
            if not b then
                b = { n = 0, ticks = 0, at = 0 }
                into[e.name] = b
            end
            if b.at ~= F.slow then
                b.at, b.ticks = F.slow, b.ticks + 1
                if e.started ~= b.started then b.n, b.started = b.n + 1, e.started end
            end
        end
    end
end

local function Slow(target)
    F.slow = F.slow + 1
    -- stats, each sample weighted by the damage dealt since the one before
    local weight = F.dmg - F.statDmg + 1
    F.statDmg = F.dmg
    for _, stat in ipairs(STATS) do
        local value = GetPlayerStat(stat)
        if IS_CRIT_STAT[stat] then value = GetCriticalStrikeChance(value) end
        AddStat(stat, value, weight)
    end
    AddStat("critDamage", CritDamage(), weight)
    Effects(LibFury.Fight.Buffs("player"), F.buffs, false)
    local pen = math.max(GetPlayerStat(STAT_PHYSICAL_PENETRATION), GetPlayerStat(STAT_SPELL_PENETRATION))
    local p = F.pen
    if pen > p.base then p.base = pen end
    if target then
        local list = LibFury.Fight.Buffs(target)
        Effects(list, F.debuffs, true)
        if not breachNames then
            breachNames = {}
            for _, b in ipairs(BREACH) do breachNames[zo_strformat(SI_ABILITY_NAME, GetAbilityName(b[1]))] = b[2] end
        end
        for _, e in ipairs(list) do
            pen = pen + (breachNames[e.name] or 0)
        end
    end
    p.sum, p.w = p.sum + pen * weight, p.w + weight
    if pen > p.max then p.max = pen end
    if pen > ENEMY_ARMOR then p.overW = p.overW + weight end
end

local function Tick()
    if not F then return end
    local now = GetFrameTimeMilliseconds()
    F.ticks = F.ticks + 1
    local bar = GetActiveHotbarCategory()
    F.bar = bar
    F.barTicks[bar] = (F.barTicks[bar] or 0) + 1
    if not F.boss and DoesUnitExist("boss1") then F.boss = true end
    if F.boss and DT.SV().bossDmgOnly then
        -- the bosses seen in this fight, by name (a boss that died stays on the list)
        F.bossNames = F.bossNames or {}
        for _, tag in ipairs(BOSS_TAGS) do
            if DoesUnitExist(tag) then F.bossNames[zo_strformat("<<1>>", GetUnitName(tag))] = true end
        end
    end
    local target = DT.TargetUnit()
    if target then
        local share, max = Share(target, COMBAT_MECHANIC_FLAGS_HEALTH)
        F.tgtShare = share
        if max > F.tgtMax then F.tgtMax = max end
        if F.sk.line and not F.underAt and share > 0 and share * 100 < F.sk.line then F.underAt = now end
    end
    if F.sk.ults > 0 then
        local ult = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE)
        F.ultNow = ult
        if ult >= F.sk.ultCost then
            F.readySince = F.readySince or now
            if now - F.readySince > F.ultLong then F.ultLong = now - F.readySince end
        else
            F.readySince = nil
        end
    end
    -- 2026.12.23.03: while you are dead the game reports an empty pool. That is not running dry:
    -- the lowest value is not taken and the "running dry" alert stays away (mainShare = nil).
    if IsUnitDead("player") then
        F.mainShare = nil
    else
        local low = Share("player", F.main)
        F.mainShare = low
        if low < F.low then F.low = low end
    end
    if F.ticks % SLOW_EVERY == 0 then Slow(target) end
end

------------------------------------------------------------------------------
-- Live numbers for the boxes
------------------------------------------------------------------------------
-- Share of your skills with a weapon attack before them, skills a minute, share of time casting.
function FI.Rhythm()
    if not F or F.casts == 0 then return nil end
    local now = GetFrameTimeMilliseconds()
    local span = math.max(now - F.firstCast, 1000)
    local lost = F.lostMs + math.max(0, now - (F.readyAt or now))
    return 1 - F.misses / F.casts, F.casts * 60000 / span, zo_clamp(1 - lost / span, 0, 1)
end

------------------------------------------------------------------------------
-- The record of a finished fight: plain numbers only, small enough to save.
------------------------------------------------------------------------------
local function Avg(sum, n) return n > 0 and sum / n or 0 end

local function BarRows(bar)
    local rows = {}
    for _, e in pairs(F.by) do
        if e.bar == bar then
            rows[#rows + 1] = { name = e.name, n = e.n, weave = Avg(e.weaveMs, e.weaveN), miss = e.miss,
                time = e.n > 1 and (e.last - e.first) / (e.n - 1) or 0, dur = e.dur, ult = e.ult or nil, fin = e.line }
        end
    end
    table.sort(rows, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return a.name < b.name
    end)
    for i = #rows, MAX_ROWS + 1, -1 do rows[i] = nil end
    return rows
end

local function EffectRows(from, total)
    local rows = {}
    for name, b in pairs(from) do
        rows[#rows + 1] = { name = name, n = b.n, pct = total > 0 and math.min(1, b.ticks / total) or 0 }
    end
    table.sort(rows, function(a, b)
        if a.pct ~= b.pct then return a.pct > b.pct end
        return a.name < b.name
    end)
    for i = #rows, MAX_BUFFS + 1, -1 do rows[i] = nil end
    return rows
end

function FI.Record(endMs)
    local sk = F.sk
    local first, lastHit = F.firstHit or F.startMs, F.lastHit or endMs
    local active = math.max(lastHit - first, 1)
    local rec = {
        time = os.time(), ms = active, combatMs = math.max(endMs - F.startMs, 1),
        zone = zo_strformat("<<1>>", GetUnitZone("player")),
        account = GetDisplayName(), character = zo_strformat("<<1>>", GetUnitName("player")),
        dmg = F.dmg, dps = F.dmg * 1000 / active,
        normal = F.normal, crit = F.crit, blocked = F.blocked, shielded = F.shielded, hitsN = F.hitsN, hitsC = F.hitsC,
        casts = F.casts, lights = F.lights, heavies = F.heavies, misses = F.misses, swapMisses = F.swapMisses,
        weave = Avg(F.weaveMs, F.weaveN), longGap = F.longGap, breaks = F.breaks, lostMs = F.lostMs,
        boss = F.boss or nil, bossDmg = F.bossNames and true or nil, heavyBuild = DT.SV().heavyBuild or nil, tgtMax = F.tgtMax, version = DT.version,
        setup = DT.Report.Snapshot(),
        series = F.series, seriesMs = SERIES_MS,
        build = LibFury.Roles.Build(),
    }
    local span = F.firstCast and math.max((F.readyAt or lastHit) - F.firstCast, 1000) or 0
    rec.casting = span > 0 and zo_clamp(1 - F.lostMs / span, 0, 1) or 0
    -- the enemy you hit the most
    local best = 0
    for name, dmg in pairs(F.targets) do
        if dmg > best then best, rec.target, rec.tgtDmg = dmg, zo_strformat("<<1>>", name), dmg end
    end
    -- bars
    rec.bars = {}
    for i, bar in ipairs(DT.Skills.BARS) do
        local la = F.la[bar]
        rec.bars[i] = {
            time = F.ticks > 0 and (F.barTicks[bar] or 0) / F.ticks or 0,
            dmg = F.dmg > 0 and (F.barDmg[bar] or 0) / F.dmg or 0,
            la = la and la.n or 0, wait = la and Avg(la.waitMs, la.waitN) or 0,
            rows = BarRows(bar),
        }
    end
    -- what you kept up
    rec.keep = {}
    for _, info in ipairs(sk.rows) do
        local k = F.keep[info.name]
        local row = { name = k.name, dur = k.dur, n = k.n, drops = k.drops, longDrop = k.longDrop, early = k.early, pct = 0 }
        if k.n > 0 then
            local up = k.up - math.max(0, k.untilMs - lastHit)
            row.pct = zo_clamp(up / math.max(lastHit - k.first, 1), 0, 1)
        end
        rec.keep[#rec.keep + 1] = row
    end
    table.sort(rec.keep, function(a, b)
        if a.pct ~= b.pct then return a.pct < b.pct end
        return a.name < b.name
    end)
    if sk.line then
        rec.fin = { line = sk.line, casts = F.finCasts, reached = F.underAt ~= nil,
            delay = F.underAt and F.finAt and (F.finAt - F.underAt) or nil }
    end
    if sk.ults > 0 then rec.ult = { cost = sk.ultCost, casts = F.ultCasts, long = F.ultLong } end
    rec.low = F.low
    rec.mainMagicka = F.main == COMBAT_MECHANIC_FLAGS_MAGICKA or nil
    local seconds = rec.combatMs / 1000
    rec.res = {}
    for key, r in pairs(F.res) do rec.res[key] = { g = r.g / seconds, s = r.s / seconds } end
    rec.stats = {}
    for _, stat in ipairs(STATS) do
        local s = F.stat[stat]
        if s then rec.stats[#rec.stats + 1] = { stat = stat, avg = Avg(s.sum, s.w), max = s.max } end
    end
    local cd = F.stat.critDamage
    if cd and cd.max > 0 then rec.critDamage = { avg = Avg(cd.sum, cd.w), max = cd.max } end
    local p = F.pen
    if p.w > 0 then
        rec.pen = { avg = Avg(p.sum, p.w), max = p.max, base = p.base, overShare = p.overW / p.w }
    end
    rec.buffs = EffectRows(F.buffs, F.slow)
    rec.debuffs = EffectRows(F.debuffs, F.slow)
    -- damage by skill
    local abil = {}
    for name, a in pairs(F.abil) do
        abil[#abil + 1] = { name = name, dmg = a.dmg, hits = a.hits, crits = a.crits, pet = a.pet or nil, ench = a.ench and true or nil }
    end
    table.sort(abil, function(a, b)
        if a.dmg ~= b.dmg then return a.dmg > b.dmg end
        return a.name < b.name
    end)
    if #abil > MAX_ABILITIES then
        local rest = { rest = true, dmg = 0, hits = 0, crits = 0 }
        for i = #abil, MAX_ABILITIES, -1 do
            local a = abil[i]
            rest.dmg, rest.hits, rest.crits = rest.dmg + a.dmg, rest.hits + a.hits, rest.crits + a.crits
            abil[i] = nil
        end
        abil[#abil + 1] = rest
    end
    rec.abil = abil
    -- weapon enchants: fired, and how often the cooldown allowed while you stood on that bar
    rec.ench = {}
    for _, e in ipairs(sk.enchants) do
        local barIndex = e.bar == HOTBAR_CATEGORY_BACKUP and 2 or 1
        local n = F.enchN[e] or 0
        for _, b in ipairs(rec.buffs) do
            if DT.Skills.EnchantFor(sk, b.name) == e then n = math.max(n, b.n) end
        end
        for _, b in ipairs(rec.debuffs) do
            if DT.Skills.EnchantFor(sk, b.name) == e then n = math.max(n, b.n) end
        end
        local could = math.floor(rec.ms * rec.bars[barIndex].time / e.cd)
        rec.ench[#rec.ench + 1] = { name = e.name, bar = barIndex, n = n, could = math.max(could, n), poison = e.poison or nil }
    end
    return rec
end

------------------------------------------------------------------------------
-- Listening: only while a part needs the fight.
------------------------------------------------------------------------------
local function OnFight(what, startMs, endMs)
    if what == "start" then
        NewFight(startMs)
        EVENT_MANAGER:RegisterForUpdate(NAME, TICK, Tick)
        DT.RefreshBoxes()
    elseif F then
        EVENT_MANAGER:UnregisterForUpdate(NAME)
        local rec = F.casts > 0 and F.dmg > 0 and FI.Record(endMs) or nil
        F = nil
        if rec then
            last = rec
            for _, fn in ipairs(endListeners) do fn(rec) end
        end
        DT.RefreshBoxes()
    end
end

local FEEDS = {
    fight = OnFight,
    slotUsed = OnSlotUsed,
    playerDamage = function(...) OnDamage(false, ...) end,
    petDamage = function(...) OnDamage(true, ...) end,
    magicka = function(_, _, _, value) OnPower("magicka", value) end,
    stamina = function(_, _, _, value) OnPower("stamina", value) end,
    ultimate = function(_, _, _, value) OnPower("ultimate", value) end,
}

function FI.Needed()
    local sv = DT.SV()
    return sv.rhythmOn or sv.keepOn or sv.alertsOn or sv.fightsOn or DT.Test.Running()
end

function FI.Refresh()
    local need = FI.Needed() and true or false
    if need == listening then return end
    listening = need
    for feed, fn in pairs(FEEDS) do
        if need then LibFury.Fight.On(NAME, feed, fn) else LibFury.Fight.Off(NAME, feed) end
    end
    if not need then
        EVENT_MANAGER:UnregisterForUpdate(NAME)
        F = nil
    end
end

DT.OnRefresh(FI.Refresh)
