-- The fight you are in, counted once for every box of every role toolset.
-- A box says which parts it needs (Now.User). A part nobody needs costs nothing: its game events and
-- samples are off. After a fight the numbers stay until the next one starts.

local L = LibFury
local Roles = L.Roles
local FR, S, Clean = L.Fight, Roles.Skills, L.Text.Clean
local N = {}
Roles.Now = N

local NAME = "LibFury_Now"
local TICK = 500                -- ms between two samples of block, resources and debuffs
local UPTIME = 600              -- ms between two looks at what you keep up
local LOW = 0.25                -- a resource under this share of its max counts as low
local WINDOW_MS, SLOT_MS = 5000, 100   -- "per second" is over the last 5 seconds, in slots of 100 ms
local SLOTS = WINDOW_MS / SLOT_MS + 1
local MISSES = 5                -- how many missed blocks are listed by name
local RESOURCES = { health = POWERTYPE_HEALTH, stamina = POWERTYPE_STAMINA, magicka = POWERTYPE_MAGICKA }
local DEBUFFS = { "Major Breach", "Minor Breach", "Minor Vulnerability", "Off Balance" }
N.TICK = TICK

-- Overheal effects: what they need and how long they last
local VERVE_TOTAL = 100000      -- Ink-Scribe's Verve: heal or overheal this much for a Crux
local CURE_MS = 5000            -- Spell Power Cure: Major Courage for 5 seconds
local OVERFLOW_MS = 6000        -- Enlivening Overflow: recovery for 6 seconds
N.MAELSTROM_CD = 10000          -- Maligalig's Maelstrom: once every 10 seconds

-- Synergies: the same one can be taken once every 20 seconds
N.SYN_WAIT = 20000
local SYN_AGAIN = 19000         -- hits of one synergy inside this time are one use
local SYN_AFTER = 3000          -- a synergy's hit can come this long after its prompt went away

-- Which events each part needs.
local PARTS = {
    damage = { "playerDamage", "petDamage" }, healing = { "playerHeal" }, taken = { "hitOnPlayer" },
    casts = { "slotUsed", "heavy", "cast" }, keep = { "cast", "bars" }, levels = {}, debuffs = {}, took = {}, taunts = {},
    time = {}, deaths = {},
}

-- The sum of the last 5 seconds, without keeping a record of every hit.
local function NewRecent()
    local recent = { stamp = {}, sum = {} }
    for index = 1, SLOTS do recent.stamp[index], recent.sum[index] = -SLOTS, 0 end
    return recent
end

local function AddRecent(recent, now, value)
    local slot = math.floor(now / SLOT_MS)
    local index = slot % SLOTS + 1
    if recent.stamp[index] ~= slot then recent.stamp[index], recent.sum[index] = slot, 0 end
    recent.sum[index] = recent.sum[index] + value
end

local function PerSecond(recent, now)
    local slot, sum = math.floor(now / SLOT_MS), 0
    for index = 1, SLOTS do
        local age = slot - recent.stamp[index]
        if age >= 0 and age < SLOTS then sum = sum + recent.sum[index] end
    end
    return sum / (WINDOW_MS / 1000)
end

function N.NewOverheal()
    return { verve = 0, crux = 0, cure = 0, cureAt = {}, flow = 0, flowAt = {}, mael = 0, maelAt = -N.MAELSTROM_CD }
end

-- The fight: startMs 0 = none yet; endMs is set while you are out of combat; over = it no longer goes on.
local function NewFight(startMs)
    return {
        startMs = startMs, endMs = nil, over = false, zone = zo_strformat("<<1>>", GetUnitZone("player")), boss = nil,
        all = { dmg = 0 }, onBoss = { dmg = 0 }, hitsOut = 0, critsOut = 0, best = 0, deaths = 0,
        healing = 0, overheal = 0, shielded = 0, oh = N.NewOverheal(),
        taken = 0, healed = 0, shield = 0, base = 0, hits = 0, biggest = 0,
        blocks = 0, canBlock = 0, unblocked = {},    -- unblocked: [attack] = hits, of attacks you have not blocked yet
        recentTaken = NewRecent(), recentHealed = NewRecent(),
        miss = { count = 0, biggest = 0, last = 0, lastMs = 0, recent = {} }, missOver = 0,
        samples = 0, blockSamples = 0, level = { health = 0, stamina = 0, magicka = 0 }, low = { health = 0, stamina = 0, magicka = 0 },
        casts = 0, misses = 0, lostMs = 0,
        looks = 0, up = {}, targetLooks = 0, debuffs = {}, took = {},
    }
end
local C = NewFight(0)
C.over = true
local wants = {}               -- part -> true
local missPercent              -- a hit over this share of your max health is a big one

function N.Fight() return C end
function N.Wants(part) return wants[part] == true end

-- Damage and healing you do
local bossNames = {}           -- the bosses seen in this fight, by name (a dead one stays on the list)
local function Add(sum, now, value)
    sum.first, sum.last = sum.first or now, now
    sum.dmg = sum.dmg + value
end

local CRIT = { [ACTION_RESULT_CRITICAL_DAMAGE] = true, [ACTION_RESULT_DOT_TICK_CRITICAL] = true }
local function OnDamage(result, isError, _, _, _, _, _, targetName, targetType, hitValue)
    if isError or C.bossDown or hitValue <= 0 or targetType == COMBAT_UNIT_TYPE_PLAYER then return end
    local now = GetFrameTimeMilliseconds()
    Add(C.all, now, hitValue)
    if bossNames[Clean(targetName)] then Add(C.onBoss, now, hitValue) end
    -- What a shield took comes as a hit of its own, next to the one it was part of.
    if result == ACTION_RESULT_DAMAGE_SHIELDED then return end
    C.hitsOut, C.best = C.hitsOut + 1, math.max(C.best, hitValue)
    if CRIT[result] then C.critsOut = C.critsOut + 1 end
end

-- One heal, for the effects that overheal triggers.
function N.Overheal(o, now, target, overflow, direct, amount)
    o.verve = o.verve + amount
    while o.verve >= VERVE_TOTAL do o.verve, o.crux = o.verve - VERVE_TOTAL, o.crux + 1 end
    if overflow <= 0 then return end
    if now - (o.cureAt[target] or -CURE_MS) >= CURE_MS then o.cure = o.cure + 1 end
    if now - (o.flowAt[target] or -OVERFLOW_MS) >= OVERFLOW_MS then o.flow = o.flow + 1 end
    o.cureAt[target], o.flowAt[target] = now, now
    if direct and now - o.maelAt >= N.MAELSTROM_CD then o.maelAt, o.mael = now, o.mael + 1 end
end

local DIRECT = { [ACTION_RESULT_HEAL] = true, [ACTION_RESULT_CRITICAL_HEAL] = true }
local function OnHeal(result, isError, _, _, _, _, _, targetName, _, hitValue, _, _, _, _, _, _, overflow)
    if isError or C.bossDown then return end
    overflow = overflow or 0
    C.healing, C.overheal = C.healing + hitValue, C.overheal + overflow
    N.Overheal(C.oh, GetFrameTimeMilliseconds(), Clean(targetName), overflow, DIRECT[result] == true, hitValue + overflow)
end

local function OnShield(amount)
    if not C.over and not C.endMs then C.shielded = C.shielded + amount end
end

-- Hits and heals on you
local PHYSICAL = {
    [DAMAGE_TYPE_PHYSICAL] = true, [DAMAGE_TYPE_BLEED] = true, [DAMAGE_TYPE_POISON] = true, [DAMAGE_TYPE_DISEASE] = true,
}
local DAMAGE = {
    [ACTION_RESULT_DAMAGE] = "hit", [ACTION_RESULT_CRITICAL_DAMAGE] = "hit", [ACTION_RESULT_BLOCKED_DAMAGE] = "blocked",
    [ACTION_RESULT_DOT_TICK] = "dot", [ACTION_RESULT_DOT_TICK_CRITICAL] = "dot",
}
local HEAL = {
    [ACTION_RESULT_HEAL] = true, [ACTION_RESULT_CRITICAL_HEAL] = true,
    [ACTION_RESULT_HOT_TICK] = true, [ACTION_RESULT_HOT_TICK_CRITICAL] = true,
}
local active = { physical = 1, spell = 1, block = 1 }   -- Defense.ActiveLeft(), read with every sample

-- Attacks you have blocked at least once. One of these that hits you for full damage while you hold
-- block was blocked too late: a missed block, not an unblockable attack.
local blockable = {}

local function BigHit() return select(2, GetUnitPower("player", POWERTYPE_HEALTH)) * (missPercent or 100) / 100 end
function N.MissOver() return C.missOver > 0 and C.missOver or BigHit() end

-- A big hit you took. You can't block while dead, so the killing hit is a plain missed block.
local function Missed(now, abilityName, value)
    local name = Clean(abilityName)
    local blocking = IsBlockActive() and not IsUnitDead("player")
    if blocking and not blockable[name] then return end
    local miss = C.miss
    miss.count, miss.last, miss.lastMs, miss.biggest = miss.count + 1, value, now, math.max(miss.biggest, value)
    name = blocking and string.format(GetString(SI_LIBFURY_NAME_LATE_BLOCK), name) or name
    table.insert(miss.recent, 1, { name = name, value = value })
    miss.recent[MISSES + 1] = nil
end

-- Hits blocked: also those that a shield soaked up whole. An attack counts once you have blocked it, with the hits before.
local function CountBlock(name, blocked)
    if not blockable[name] then
        local before = C.unblocked[name] or 0
        if not blocked then
            C.unblocked[name] = before + 1
            return
        end
        blockable[name], C.canBlock = true, C.canBlock + before
    end
    C.canBlock = C.canBlock + 1
    if blocked then C.blocks = C.blocks + 1 end
end

local function OnHitOnYou(result, isError, abilityName, _, _, _, sourceType, _, _, hitValue, _, damageType)
    -- The killing blow, which can land just after you died, still counts.
    if isError or C.bossDown or (C.endMs and not IsUnitDead("player")) then return end
    local kind = DAMAGE[result]
    local isAttack = kind and kind ~= "dot" and sourceType ~= COMBAT_UNIT_TYPE_PLAYER and sourceType ~= COMBAT_UNIT_TYPE_PLAYER_PET
    if isAttack then CountBlock(Clean(abilityName), kind == "blocked") end
    if hitValue <= 0 then return end
    local now = GetFrameTimeMilliseconds()
    if HEAL[result] then
        C.healed = C.healed + hitValue
        return AddRecent(C.recentHealed, now, hitValue)
    end
    local left = PHYSICAL[damageType] and active.physical or active.spell
    if result == ACTION_RESULT_DAMAGE_SHIELDED then
        C.shield, C.base = C.shield + hitValue, C.base + hitValue / left
        return
    end
    if not kind then return end
    C.taken = C.taken + hitValue
    C.base = C.base + hitValue / math.max(left * (kind == "blocked" and active.block or 1), 0.05)
    AddRecent(C.recentTaken, now, hitValue)
    if not isAttack then return end
    C.hits, C.biggest = C.hits + 1, math.max(C.biggest, hitValue)
    if kind ~= "blocked" and hitValue >= C.missOver then Missed(now, abilityName, hitValue) end
end

-- Your skills
local function OnSlot(slot)
    if slot == 1 then C.weapon = true end   -- a light attack
end

local function OnHeavy() C.weapon = true end

-- pressedAt = set for the cast that started the fight (see Fight.lua, the opener): it went off back then, and
-- nothing could be woven before it.
local function OnCast(slot, _, id, _, pressedAt)
    local now = GetFrameTimeMilliseconds()
    if wants.keep then S.Cast(C.sk, id, now) end
    if C.bossDown then return end
    if C.readyAt then C.lostMs = C.lostMs + math.max(0, now - C.readyAt) end
    if not C.weapon and not pressedAt then C.misses = C.misses + 1 end
    C.weapon, C.firstCast, C.casts = false, C.firstCast or now, C.casts + 1
    C.readyAt = (pressedAt or now) + S.Info(C.sk, id, slot).busyMs
end

-- Bars or gear changed: a new scan that keeps the timers of what is still there.
local function Rescan()
    local key = L.Loadout.Key(true)
    if key == C.skKey then return end
    local old = C.sk
    C.sk, C.skKey = S.Scan(), key
    if not old then return end
    for _, row in ipairs(C.sk.rows) do
        local before = old.byKey[row.key]
        if before then row.untilMs = before.untilMs end
    end
    for _, info in ipairs(C.sk.timed) do
        local before = old.byName[info.name]
        if before then info.untilMs = before.untilMs end
    end
end

-- Synergies you take: a hit or heal of yours with the name of the synergy you are offered, or were a
-- moment ago, means that you took it.
local offered, offeredIcon
local watching = false
local tookFns = {}
-- fn(name, icon) runs then.
function N.OnSynergy(fn) tookFns[#tookFns + 1] = fn end

local function OnMyHit(_, isError, abilityName)
    if isError or C.bossDown or not offered or Clean(abilityName) ~= offered then return end
    local now = GetFrameTimeMilliseconds()
    local took = C.took[offered]
    if took and now - took.at < SYN_AGAIN then return end
    if not took then
        took = { n = 0 }
        C.took[offered] = took
    end
    took.n, took.at = took.n + 1, now
    for _, fn in ipairs(tookFns) do fn(offered, offeredIcon) end
end

local Forget
Forget = FR.Every(SYN_AFTER, function()
    Forget(false)
    FR.Off(NAME, "playerHit")
    offered = nil
end)

local function OnOffer()
    local has, name, icon = GetCurrentSynergyInfo()
    if not has then return Forget(offered ~= nil) end
    Forget(false)
    offered, offeredIcon = Clean(name), icon
    FR.On(NAME, "playerHit", OnMyHit)
end

local function WatchSynergies(on)
    if on == watching then return end
    watching = on
    if on then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SYNERGY_ABILITY_CHANGED, OnOffer)
        return OnOffer()
    end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_SYNERGY_ABILITY_CHANGED)
    if offered then Forget(true) end
end

-- Samples
local function SeeBosses()
    C.boss = C.boss or FR.BossName()
    for _, tag in ipairs(FR.BOSSES) do
        if DoesUnitExist(tag) then bossNames[Clean(GetUnitName(tag))] = true end
    end
end

local function SampleLevels()
    C.samples = C.samples + 1
    if IsBlockActive() then C.blockSamples = C.blockSamples + 1 end
    for key, power in pairs(RESOURCES) do
        local current, max = GetUnitPower("player", power)
        local share = max > 0 and current / max or 0
        C.level[key] = C.level[key] + share
        if share < LOW then C.low[key] = C.low[key] + 1 end
    end
end

local function SampleDebuffs()
    local target = FR.Target()
    if not target then return end
    local has = FR.Names(target)
    C.targetLooks = C.targetLooks + 1
    for _, name in ipairs(DEBUFFS) do
        if has[Roles.EffectName(name)] then C.debuffs[name] = (C.debuffs[name] or 0) + 1 end
    end
end

-- Who died since the last look, you too. Who was dead when the fight began does not count.
local function SampleDeaths()
    local before, dead = C.dead, {}
    for _, tag in ipairs(FR.GroupTags()) do
        if DoesUnitExist(tag) and IsUnitDead(tag) then
            local who = GetUnitName(tag)
            dead[who] = true
            if before and not before[who] then C.deaths = C.deaths + 1 end
        end
    end
    C.dead = dead
end

local function Sample()
    SeeBosses()
    if wants.taken then active = Roles.Defense.ActiveLeft() end
    if wants.levels and not IsUnitDead("player") then SampleLevels() end
    if wants.debuffs then SampleDebuffs() end
    if wants.deaths then SampleDeaths() end
end

local function SampleKeep()
    if not wants.keep then return end
    local now = GetFrameTimeMilliseconds()
    C.nowUp = S.Up(C.sk, now, FR.Target())
    if C.bossDown then return end
    C.looks = C.looks + 1
    for key in pairs(C.nowUp) do C.up[key] = (C.up[key] or 0) + 1 end
end

local Loop, KeepLoop = FR.Every(TICK, Sample), FR.Every(UPTIME, SampleKeep)
local function Run(on)
    Loop(on)
    KeepLoop(on or (C.bossDown and not C.over))
end

-- Who needs what
local users, listeners, wantFns = {}, {}, {}
local on = {}                  -- feed -> true
local HANDLERS = { playerDamage = OnDamage, petDamage = OnDamage, playerHeal = OnHeal, hitOnPlayer = OnHitOnYou,
    slotUsed = OnSlot, heavy = OnHeavy, cast = OnCast, bars = Rescan }

-- fn(Want) says which parts this user needs in your role now: Want("damage"), Want("taken", <big hit, % of max
-- health>)... It returns true when it can need one in another role: then the start of a fight is watched.
function N.User(fn) users[#users + 1] = fn end
-- fn(what, startMs) runs after a fight started ("start"), stopped for a moment ("out"), went on ("back") or
-- ended ("end").
function N.OnFight(fn) listeners[#listeners + 1] = fn end
-- fn() runs when the parts in use can have changed: see Now.Wants(part).
function N.OnWants(fn) wantFns[#wantFns + 1] = fn end
local function Tell(what, startMs)
    for _, fn in ipairs(listeners) do fn(what, startMs) end
end

local function Want(part, percent)
    wants[part] = true
    if percent then missPercent = math.min(missPercent or 100, percent) end
end

local function ReadWants()
    for part in pairs(wants) do wants[part] = nil end
    missPercent = nil
    local any = false
    for _, fn in ipairs(users) do any = fn(Want) == true or any end
    return any or next(wants) ~= nil
end

local function Listen(feed, want, fn)
    want = want == true
    if want == (on[feed] or false) then return end
    on[feed] = want
    if want then FR.On(NAME, feed, fn) else FR.Off(NAME, feed) end
end

local function Attach()
    local need = {}
    for part in pairs(C.over and {} or wants) do
        for _, feed in ipairs(PARTS[part]) do need[feed] = true end
    end
    if need.cast and not C.over then Rescan() end
    for feed, fn in pairs(HANDLERS) do Listen(feed, need[feed], fn) end
    WatchSynergies(wants.took == true)
    -- Also between fights: a shield can be up before the first hit
    Listen("shieldGiven", wants.healing, OnShield)
    Run(not C.over and not C.endMs)
    for _, fn in ipairs(wantFns) do fn() end
end

local function Start(startMs)
    local before = C
    C, bossNames = NewFight(startMs), {}
    -- Trash that went over into a boss: what runs on you and what just hit you is still true.
    if before.goesOn then
        C.sk, C.nowUp = before.sk, before.nowUp
        C.recentTaken, C.recentHealed = before.recentTaken, before.recentHealed
    end
    C.missOver = BigHit()
    SeeBosses()
    if wants.taken then active = Roles.Defense.ActiveLeft() end
    if wants.deaths then SampleDeaths() end
end

-- Your role can have changed since the last fight, so what is needed is asked again at every start.
local function OnFight(what, startMs, leftAt, goesOn)
    if what == "start" then
        ReadWants()
        if next(wants) then Start(startMs) end
    elseif not C.over then
        if wants.deaths and C.dead then SampleDeaths() end   -- the last to fall ends the fight
        C.over, C.endMs, C.goesOn = true, leftAt or GetFrameTimeMilliseconds(), goesOn
    end
    Attach()
    Tell(what, startMs)
end

-- bossDown = the last boss died: only what you keep up goes on, without being counted.
local function OnBreak(out, now, bossDown)
    if not C.over then
        if out and wants.deaths then SampleDeaths() end
        C.endMs, C.bossDown = out and now or nil, out and bossDown
        Run(not out)
    end
    Tell(out and "out" or "back", now)
end

-- With every change of a setting or your role: a fight that goes on is counted from now on.
function N.Refresh()
    local any = ReadWants()
    if not next(wants) and not C.over then C.over, C.endMs = true, C.endMs or GetFrameTimeMilliseconds() end
    Listen("fightBreak", any, OnBreak)
    local fresh = any and not on.fight
    Listen("fight", any, OnFight)   -- in a fight, the first one gets its "start" right away
    if fresh and FR.InFight() then return end
    if next(wants) and C.over and FR.InFight() then Start(FR.StartMs()) end
    if not FR.InFight() then C.missOver = 0 end
    Attach()
end

-- What the numbers say. c = a fight from N.Fight().
function N.Ms(c, now) return (c.endMs or now) - c.startMs end

-- Damage per second since your first hit. bossOnly = only what went into bosses.
function N.Dps(c, now, bossOnly)
    local sum = bossOnly and c.onBoss or c.all
    if not sum.first then return 0 end
    return sum.dmg * 1000 / math.max((c.endMs and sum.last or now) - sum.first, 1000)
end

function N.Hps(c, now, withOverheal)
    return (c.healing + (withOverheal and c.overheal or 0)) * 1000 / math.max(N.Ms(c, now), 1000)
end

-- Damage per second that your shields absorbed, on you and your group.
function N.Shielded(c, now) return c.shielded * 1000 / math.max(N.Ms(c, now), 1000) end

-- Damage or healing you take per second: the last 5 seconds in a fight, the whole fight after it.
function N.InPerSecond(c, now, healed)
    if c.endMs then return (healed and c.healed or c.taken) * 1000 / math.max(N.Ms(c, now), 1000) end
    return PerSecond(healed and c.recentHealed or c.recentTaken, now)
end

-- Share of your skills with a weapon attack before them, skills a minute, share of time casting; nil
-- before your first skill.
function N.Rhythm(c, now)
    if c.casts == 0 then return nil end
    now = c.endMs or now
    local span = math.max(now - c.firstCast, 1000)
    local lost = c.lostMs + math.max(0, now - c.readyAt)
    return 1 - c.misses / c.casts, c.casts * 60000 / span, zo_clamp(1 - lost / span, 0, 1)
end

-- What your bars and gear give: the fight's own copy with its timers, or the shared one.
function N.Skills() return not C.over and C.sk or S.Cached() end
