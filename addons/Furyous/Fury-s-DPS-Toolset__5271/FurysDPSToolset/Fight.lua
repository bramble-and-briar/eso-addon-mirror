-- Fury's DPS Toolset - one recorder for the fight. Everything else asks here. It listens (through
-- LibFury's shared fight reader) only while a part that needs it is on, or a test runs.

local DT = FurysDPSToolset
local FI = {}
DT.Fight = FI

local NAME = "FurysDPSToolset_Fight"
local TICK = 200            -- ms between samples
local SLOW_EVERY = 3        -- stats, buffs and debuffs are read every 3rd sample (600 ms)
local BREAK_MS = 3000       -- a pause this long is a break, not a weave
local EARLY_MS = 3000       -- a recast with more than this left is early
local ENEMY_ARMOR = LibFury.Roles.ENEMY_ARMOR
local BREACH = { { 53881, 5948 }, { 61742, 2974 } }   -- Major and Minor Breach: an id that names it, armor taken off
local MAX_ROWS = 8          -- skills listed per bar
local MAX_ABILITIES = 11    -- damage by skill: this many, the rest as one line
local MAX_BUFFS = 7
local MAX_STATUS = 5        -- status effects listed under "Fired by themselves"
local SET_SLACK_MS = 300    -- a set that fires this much before its cooldown is over still fired anew
local HIT_GAP_MS, TICK_GAP_MS = 500, 2500   -- a set with no cooldown in its text fired anew after a pause this long
local MAX_LINE = 600         -- casts kept one by one with a fight
local LONG_BUFF_S = 300     -- a buff longer than this (food, a long passive) is left out of the lists
FI.ENEMY_ARMOR = ENEMY_ARMOR

local CRIT = { [ACTION_RESULT_CRITICAL_DAMAGE] = true, [ACTION_RESULT_DOT_TICK_CRITICAL] = true }
local DIRECT = { [ACTION_RESULT_DAMAGE] = true, [ACTION_RESULT_CRITICAL_DAMAGE] = true }
local STATS = { STAT_POWER, STAT_SPELL_POWER, STAT_CRITICAL_STRIKE, STAT_SPELL_CRITICAL }
local IS_CRIT_STAT = { [STAT_CRITICAL_STRIKE] = true, [STAT_SPELL_CRITICAL] = true }

local listening = false
local F             -- the fight now (nil out of a fight)
local waiting       -- the fight while its bosses are dead and adds keep you in combat
local last          -- the last finished fight's record (not saved)
local endListeners = {}
local breachNames, statusNames

function FI.Current() return F end
function FI.Last() return last end
function FI.OnEnd(fn) endListeners[#endListeners + 1] = fn end

local function Share(tag, power)
    local current, max = GetUnitPower(tag, power)
    if not max or max <= 0 then return 1, 0 end
    return current / max, max
end

-- A new fight
local function NewFight(startMs)
    -- The kept copy is read again only when bars or gear changed. A fight adds to info (a morph
    -- that swaps while it runs), so it gets its own copy of that list.
    local base = DT.Skills.Cached()
    local sk = {}
    for key, value in pairs(base) do sk[key] = value end
    sk.info = {}
    for id, info in pairs(base.info) do sk.info[id] = info end
    local _, magMax = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_MAGICKA)
    local _, stamMax = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_STAMINA)
    F = {
        startMs = startMs, sk = sk, bar = GetActiveHotbarCategory(),
        casts = 0, stopped = 0, lights = 0, heavies = 0, misses = 0, swapMisses = 0,
        lostMs = 0, weaveMs = 0, weaveN = 0, longGap = 0, breaks = 0,
        weaponSince = false, by = {}, la = {},
        ticks = 0, barTicks = {}, barDmg = {},
        dmg = 0, bossSum = 0, normal = 0, crit = 0, blocked = 0, shielded = 0, hitsN = 0, hitsC = 0,
        series = {}, seriesN = 0,   -- damage per 2 seconds from your first hit, for the graph on Fights
        abil = {}, targets = {}, enchN = {}, setN = {}, statusN = {},
        keep = {}, early = 0, line = {},
        finCasts = 0, ultCasts = 0, ultLong = 0,
        main = magMax >= stamMax and COMBAT_MECHANIC_FLAGS_MAGICKA or COMBAT_MECHANIC_FLAGS_STAMINA,
        low = 1, res = { magicka = { g = 0, s = 0 }, stamina = { g = 0, s = 0 }, ultimate = { g = 0, s = 0 } },
        stat = {}, statDmg = 0, pen = { sum = 0, w = 0, max = 0, overW = 0, base = 0 },
        buffs = {}, debuffs = {}, slow = 0, tgtMax = 0,
    }
    for _, info in ipairs(sk.timed) do
        F.keep[info.name] = { name = info.name, dur = info.dur, icon = info.icon, up = 0, untilMs = 0, drops = 0, longDrop = 0, early = 0,
            n = 0 }
    end
end

-- Your presses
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
    end
end

-- Every cast is kept as a line of its own, to see later where the time went: ms since the first cast, bar, skill, ms
-- lost before it, ms since the light attack before it, and what the rotation bar asked for ("-" = none).
local function KeepLine(now, bar, name, light)
    if #F.line >= MAX_LINE then return end
    local lost = F.readyAt and math.max(0, now - F.readyAt) or 0
    local asked = DT.Rotation and DT.Rotation.Asked()
    F.line[#F.line + 1] = table.concat({ now - (F.firstCast or now), bar, name, lost, light, asked or "-" }, "|")
end

-- A skill of yours that went off. pressedAt = set for the cast that started the fight (LibFury tells it right after
-- the fight's start): it went off back then, and no light attack could come before it.
local function OnCast(slot, bar, id, _, pressedAt)
    if not F then return end
    local now = GetFrameTimeMilliseconds()
    local sk = F.sk
    local info = DT.Skills.Info(sk, id, slot)
    KeepLine(now, bar, info.name, F.weaponSince and F.lightAt and now - F.lightAt or "-")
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
    elseif not pressedAt then
        e.miss = e.miss + 1
        F.misses = F.misses + 1
        if F.castBar and F.castBar ~= bar then F.swapMisses = F.swapMisses + 1 end
    end
    F.weaponSince = false
    F.firstCast = F.firstCast or now
    F.casts, F.castAt, F.castBar, F.prev = F.casts + 1, now, bar, e
    F.readyAt = (pressedAt or now) + (info.busyMs or 1000)
    -- what you keep up
    local k = F.keep[info.name]
    if k then
        if k.n > 0 then
            if k.untilMs - now > EARLY_MS then
                k.early = k.early + 1
                F.early = F.early + 1
            elseif now > k.untilMs then
                k.drops = k.drops + 1
                k.longDrop = math.max(k.longDrop, now - k.untilMs)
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

-- The skill just counted did not go off after all (a stagger, a stun, an interrupt): it leaves the cast counts and
-- is told apart. Its weave and what it would have kept up stay as read.
local function OnCastStopped(slot, bar, id)
    if not F then return end
    local info = DT.Skills.Info(F.sk, id, slot)
    local e = F.by[bar .. ":" .. info.name]
    if not e or e.n == 0 then return end
    e.n, e.stopped = e.n - 1, (e.stopped or 0) + 1
    if #F.line < MAX_LINE then F.line[#F.line] = F.line[#F.line] .. "|stopped" end
    F.casts, F.stopped = F.casts - 1, F.stopped + 1
    if info.line then F.finCasts = F.finCasts - 1 end
    if info.ult then F.ultCasts = F.ultCasts - 1 end
end

-- What fires by itself: worn sets, status effects, weapon enchants
local names = {}    -- raw ability name -> its formatted name
local function NameOf(abilityName)
    local name = names[abilityName]
    if not name then
        name = zo_strformat(SI_ABILITY_NAME, abilityName)
        names[abilityName] = name
    end
    return name
end

local function IsStatus(name)
    if not statusNames then
        statusNames = {}
        for id in pairs(LibFury.Fight.STATUS) do statusNames[NameOf(GetAbilityName(id))] = true end
    end
    return statusNames[name] == true
end

-- A status effect shares words with some enchants (Poisoned, Poisoned Weapon Enchantment): it is never one.
local function EnchantOf(sk, name)
    return not IsStatus(name) and DT.Skills.EnchantFor(sk, name) or nil
end

local function StatusOf(name)
    local s = F.statusN[name]
    if not s then
        s = { given = 0, hits = 0 }
        F.statusN[name] = s
    end
    return s
end

-- One firing can hit many times and many enemies: hits inside the set's cooldown belong to the same one.
local function OnSetHit(set, direct, now)
    local s = F.setN[set]
    if not s then
        s = { n = 0 }
        F.setN[set] = s
    end
    local fresh
    if set.every then
        fresh = not s.firedAt or now - s.firedAt >= set.every * 1000 - SET_SLACK_MS
    else
        fresh = not s.hitAt or now - s.hitAt >= (direct and HIT_GAP_MS or TICK_GAP_MS)
    end
    s.hitAt = now
    if fresh then s.n, s.firedAt = s.n + 1, now end
end

-- Your damage (and your pets')
local targetNames = {}   -- raw target name -> its formatted name
local SERIES_MS, SERIES_MAX = 2000, 900   -- the graph: 2 second stretches, 30 minutes at most

local function OnBoss(targetName)
    if not F.bosses then return false end
    local target = targetNames[targetName]
    if not target then
        target = zo_strformat("<<1>>", targetName)
        targetNames[targetName] = target
    end
    return F.bosses[target] == true
end

-- "Count only damage on bosses": in a boss fight, anything else is left out of every number.
local function LeftOut(onBoss) return F.bosses and not onBoss and DT.SV().bossDmgOnly end

local function OnStatus(_, isError, abilityName, _, _, _, _, targetName, targetType)
    if isError or not F or targetType == COMBAT_UNIT_TYPE_PLAYER then return end
    if LeftOut(OnBoss(targetName)) then return end
    local s = StatusOf(NameOf(abilityName))
    s.given = s.given + 1
end

local function OnDamage(pet, result, isError, abilityName, _, _, _, _, targetName, targetType, hitValue)
    if isError or not F or hitValue <= 0 or targetType == COMBAT_UNIT_TYPE_PLAYER then return end
    local onBoss = OnBoss(targetName)
    if LeftOut(onBoss) then return end
    if onBoss then F.bossSum = F.bossSum + hitValue end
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
    local name = NameOf(abilityName)
    if name == "" then name = "?" end
    local a = F.abil[name]
    if not a then
        a = { dmg = 0, hits = 0, crits = 0, pet = pet, status = IsStatus(name), ench = EnchantOf(F.sk, name) or false }
        a.set = not a.status and not a.ench and DT.Skills.SetFor(F.sk, name) or false
        F.abil[name] = a
    end
    a.dmg, a.hits = a.dmg + hitValue, a.hits + 1
    if crit then a.crits = a.crits + 1 end
    local direct = DIRECT[result] == true
    if a.set then OnSetHit(a.set, direct, now) end
    if a.ench and direct then F.enchN[a.ench] = (F.enchN[a.ench] or 0) + 1 end
    if a.status and direct then
        local s = StatusOf(name)
        s.hits = s.hits + 1
    end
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

-- Samples
-- The game's number, without the 50% everyone has: it is saved like that and shown with it (Roles.CritWithBase).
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

-- One sight of an effect: a tick per slow pass, and one more use when it started anew.
local function EffectTick(b, e)
    if b.at == F.slow then return end
    b.at, b.ticks = F.slow, b.ticks + 1
    if e.started ~= b.started then b.n, b.started = b.n + 1, e.started end
end

local function Effects(list, into, mineOnly)
    for _, e in ipairs(list) do
        if (not mineOnly or e.byMe) and e.ending > e.started and e.ending - e.started <= LONG_BUFF_S then
            local b = into[e.name]
            if not b then
                b = { n = 0, ticks = 0, at = 0 }
                into[e.name] = b
            end
            EffectTick(b, e)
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
    F.boss = F.boss or LibFury.Fight.BossName()
    if F.boss then
        -- the bosses seen in this fight, by name (a boss that died stays on the list)
        F.bosses = F.bosses or {}
        for _, tag in ipairs(LibFury.Fight.BOSSES) do
            if DoesUnitExist(tag) then F.bosses[zo_strformat("<<1>>", GetUnitName(tag))] = true end
        end
    end
    local target = LibFury.Fight.Target()
    if not target then F.tgtShare = nil end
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
    -- While you are dead the game reports an empty pool. That is not running dry: the lowest value is
    -- not taken and the "running dry" alert stays away (mainShare = nil).
    if IsUnitDead("player") then
        F.mainShare = nil
    else
        local low = Share("player", F.main)
        F.mainShare = low
        if low < F.low then F.low = low end
    end
    if F.ticks % SLOW_EVERY == 0 then Slow(target) end
end

-- Live numbers for the boxes
-- Share of your skills with a weapon attack before them, skills a minute, share of time casting.
function FI.Rhythm()
    if not F or F.casts == 0 then return nil end
    local now = GetFrameTimeMilliseconds()
    local span = math.max(now - F.firstCast, 1000)
    local lost = F.lostMs + math.max(0, now - (F.readyAt or now))
    return 1 - F.misses / F.casts, F.casts * 60000 / span, zo_clamp(1 - lost / span, 0, 1)
end

-- The record of a finished fight: plain numbers only, small enough to save.
local function Avg(sum, n) return n > 0 and sum / n or 0 end

-- The skills the game stopped, by name: { { name, n } }, nil with none.
local function Stopped()
    if F.stopped == 0 then return nil end
    local by = {}
    for _, e in pairs(F.by) do
        if e.stopped then by[e.name] = (by[e.name] or 0) + e.stopped end
    end
    local list = {}
    for name, n in pairs(by) do list[#list + 1] = { name = name, n = n } end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

local function BarRows(bar)
    local rows = {}
    for _, e in pairs(F.by) do
        if e.bar == bar and e.n > 0 then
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

-- Times a worn set went off: by its damage, or else by its effect on you or the enemy.
local function SetFired(set, could)
    local hits = F.setN[set]
    if hits then return hits.n end
    local n = 0
    for name in pairs(set.names) do
        local b = F.buffs[name] or F.debuffs[name]
        if b then n = math.max(n, b.n) end
    end
    return could and math.min(n, could) or n
end

-- "Fired by themselves": { name, n, could }, worn sets first. could is nil when there is no cooldown to count with.
local function ProcRows(sk, ms, bars)
    local rows, status = {}, {}
    for _, set in ipairs(sk.procSets) do
        local share = set.bar and bars[set.bar == "back" and 2 or 1].time or 1
        local could = set.every and math.floor(ms * share / (set.every * 1000)) or nil
        local n = SetFired(set, could)
        if n > 0 then
            rows[#rows + 1] = { name = set.name, n = n, could = could and math.max(could, n) }
        end
    end
    for name, s in pairs(F.statusN) do
        local n = math.max(s.given, s.hits)
        if n > 0 then status[#status + 1] = { name = name, n = n } end
    end
    table.sort(status, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return a.name < b.name
    end)
    for i = 1, math.min(#status, MAX_STATUS) do rows[#rows + 1] = status[i] end
    return rows
end

function FI.Record(endMs)
    local sk = F.sk
    local first, lastHit = F.firstHit or F.startMs, F.lastHit or endMs
    local active = math.max(lastHit - first, 1)
    local rec = LibFury.Fight.Record({
        time = os.time(), combatMs = math.max(endMs - F.startMs, 1),
        account = GetDisplayName(), character = zo_strformat("<<1>>", GetUnitName("player")),
        dmg = F.dmg, dps = F.dmg * 1000 / active, bossDps = F.bossSum * 1000 / active,
        normal = F.normal, crit = F.crit, blocked = F.blocked, shielded = F.shielded, hitsN = F.hitsN, hitsC = F.hitsC,
        casts = F.casts, stopped = Stopped(), lights = F.lights, heavies = F.heavies, misses = F.misses, swapMisses = F.swapMisses,
        weave = Avg(F.weaveMs, F.weaveN), longGap = F.longGap, breaks = F.breaks, lostMs = F.lostMs,
        bossDmg = F.bosses and DT.SV().bossDmgOnly or nil, heavyBuild = DT.SV().heavyBuild or nil, tgtMax = F.tgtMax,
        version = DT.version, line = F.line, ping = GetLatency(), pressEarly = DT.SV().rotOn and DT.SV().rotEarly or nil,
        setup = DT.Report.Snapshot(),
        series = F.series, seriesMs = SERIES_MS,
        trk = DT.Trk.Report(),
    }, active, LibFury.Text.Clean(GetUnitZone("player")), F.boss)
    local span = F.firstCast and math.max((F.readyAt or lastHit) - F.firstCast, 1000) or 0
    rec.casting = span > 0 and zo_clamp(1 - F.lostMs / span, 0, 1) or 0
    -- the enemy you hit the most
    local best = 0
    for name, dmg in pairs(F.targets) do
        if dmg > best then best, rec.target, rec.tgtDmg = dmg, zo_strformat("<<1>>", name), dmg end
    end
    -- bars
    rec.bars = {}
    for i, bar in ipairs(LibFury.Loadout.BARS) do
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
    for _, info in ipairs(sk.timed) do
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
        for _, b in ipairs(rec.buffs) do   -- lean-ok: takes the highest count of several effects, searches for nothing
            if EnchantOf(sk, b.name) == e then n = math.max(n, b.n) end
        end
        for _, b in ipairs(rec.debuffs) do   -- lean-ok: as above
            if EnchantOf(sk, b.name) == e then n = math.max(n, b.n) end
        end
        local could = math.floor(rec.ms * rec.bars[barIndex].time / e.cd)
        rec.ench[#rec.ench + 1] = { name = e.name, bar = barIndex, n = n, could = math.max(could, n), poison = e.poison or nil }
    end
    DT.Did.Collect(F, rec, lastHit)
    rec.procs = ProcRows(sk, rec.ms, rec.bars)
    return rec
end

local Loop = LibFury.Fight.Every(TICK, Tick)

-- Listening: only while a part needs the fight.
local function OnFight(what, startMs, endMs)
    F, waiting = F or waiting, nil
    if what == "start" then
        NewFight(startMs)
        Loop(true)
    elseif F then
        Loop(false)
        local rec = F.casts > 0 and F.dmg > 0 and FI.Record(endMs) or nil
        F = nil
        if rec then
            last = rec
            for _, fn in ipairs(endListeners) do fn(rec) end
        end
    end
end

-- The last boss died, or one came back: until then nothing is counted (every reader above needs F).
local function OnBreak(out, _, byBoss)
    if not byBoss then return end
    if out then
        F, waiting = nil, F
    else
        F, waiting = F or waiting, nil
    end
end

local FEEDS = {
    fight = OnFight,
    fightBreak = OnBreak,
    slotUsed = OnSlotUsed,
    cast = OnCast,
    castStopped = OnCastStopped,
    statusGiven = OnStatus,
    playerDamage = function(...) OnDamage(false, ...) end,
    petDamage = function(...) OnDamage(true, ...) end,
    magicka = function(_, _, _, value) OnPower("magicka", value) end,
    stamina = function(_, _, _, value) OnPower("stamina", value) end,
    ultimate = function(_, _, _, value) OnPower("ultimate", value) end,
}

function FI.Needed()
    return DT.Fights.Needed() or DT.Test.Running()
end

function FI.Refresh()
    local need = FI.Needed() and true or false
    if need == listening then return end
    listening = need
    for feed, fn in pairs(FEEDS) do
        if need then LibFury.Fight.On(NAME, feed, fn) else LibFury.Fight.Off(NAME, feed) end
    end
    if not need then
        Loop(false)
        F, waiting = nil, nil
    end
    LibFury.Roles.Now.Refresh()
end

-- A kept fight has its charges only while LibFury's fight counter runs: its clock is asked for, also with no box on.
LibFury.Roles.Now.User(function(Want)
    if listening then Want("time") end
    return listening
end)

DT.OnRefresh(FI.Refresh)
