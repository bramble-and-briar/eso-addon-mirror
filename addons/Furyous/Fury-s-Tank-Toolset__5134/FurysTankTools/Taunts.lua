-- Fury's Tank Toolset - taunt list
-- One row per mob you taunted: its name, a bar with the time left on your taunt, the taunt
-- counter (how close it is to taunt immunity) and, when it is immune, how long that lasts.
-- When your taunt drops (runs out, or is lost early) the row flashes red for a few seconds,
-- then goes away. Dead mobs leave the list at once. Written from scratch.
--
-- How it knows: the game sends an event when an effect starts, refreshes or ends on any unit,
-- with that unit's ID and name. We listen only for the Taunt effect you applied, and for the
-- Taunt Counter and Taunt Immunity effects (from anyone), so the cost in a big fight stays small.
-- Numbers (how long a taunt lasts, how many stacks, how long immunity lasts) come from the game
-- each time, never from this file, so a game change needs no update here.

local TT = FurysTankTools

local TAUNT_IDS   = { 38254, 38541 }
-- 2026.12.17.02: area taunts (Update 52: Unstoppable, Goading Smash and Vault, Tormentor) may put
-- a taunt effect with an id of its own on the mobs. Any effect of yours on a mob that the game
-- marks as a taunt (ability type "set target", the same test as the crosshair warning) and whose
-- id is not known yet is learned: kept in the saved settings and listened for like the others.
local knownTaunt = { [38254] = true, [38541] = true }
local extraIds = {}          -- learned ids in use now (listened for while the list tracks)
local COUNTER_ID  = 52790
local IMMUNE_ID   = 52788
local LOST_SHOW   = 3000      -- ms a dropped taunt stays on the list, flashing red
local DEATH_WAIT  = 1000      -- ms to wait after a taunt ends before calling it lost: a dying mob
                              -- loses its taunt a moment before the game says it died
local WARN_AT     = 5000      -- ms left when a bar turns orange
local TICK        = 100
local NAME        = "FurysTankTools_Taunts"
-- 1.0.25: 290 wide (was 260) for the wider digits of the header font.
local ROW_H, WIDTH, PAD, BAR_H = 24, 290, 6, 20

local win, box, hud, title
local rowControls = {}       -- index -> controls
local mobs = {}              -- unitId -> { name, endMs, lenMs, lostAt, stacks, immuneEnd, difficulty, seen }
local running = false
local StartLoop, StopLoop    -- defined below Update
local debugOn = false     -- /ftank tauntdebug

-- Fight summary for the tank page (Page.lua) and the Battle Box, kept only while "Track fights for
-- the page" or the Battle Box is on.
-- One entry per mob you taunted in the fight: when you first taunted it, how long your taunt was
-- up, how often it dropped early and how often the mob went immune.
local fight = { startMs = 0, endMs = nil, taunts = 0, misses = 0, mobs = {} }
local fightOver = true

-- Starts a new summary when the last fight is over. Called when combat starts, and when you
-- taunt (the taunt can reach us a moment before the game says you are in combat).
local function NewFightIfOver()
    if not fightOver then return end
    fight = { startMs = GetFrameTimeMilliseconds(), endMs = nil, taunts = 0, misses = 0, mobs = {} }
    fightOver = false
end

local playerDead = false   -- 1.0.36: you are dead (your taunt can't be up)
-- 1.0.37, "taunt didn't land" (see OnMyHit):
local LEARN_MS  = 50        -- a skill hit and your taunt this close together belong together
local LAND_WAIT = 500       -- ms after a taunt skill hits before saying its taunt did not land
local pressed = {}          -- names of the skills you pressed this session
local tauntSkill = {}       -- skill name -> how often its hit came with your taunt (2 = taunt skill)
local pressedId = {}        -- 2026.12.22.01: skill name -> ability id on the bar when you pressed it
local hitSkill, hitAt = {}, {}   -- unitId -> the last pressed skill that hit it, and when
local OnBossBar   -- set below, once CleanName exists: is a mob with this name on the boss bar?
local StartAway   -- set below: starts the once-a-second check of a taunted boss's health

local function FightMob(unitId, name)
    local entry = fight.mobs[unitId]
    if not entry then
        -- 1.0.34: awayMs/awayAt: time a boss was away (its health stood still while your taunt was
        -- down), which does not count as taunt time missed. boss: this entry is tied to the boss
        -- bar. Only the first mob of a name is (a boss that splits into pieces with its own name
        -- keeps the tie; the pieces are counted as ordinary mobs).
        local now = GetFrameTimeMilliseconds()
        local boss = OnBossBar(name)
        if boss then
            for _, other in pairs(fight.mobs) do
                if other.boss and other.name == name then boss = false break end
            end
        end
        entry = { name = name, firstMs = now, upMs = 0, since = nil, losses = 0, immunes = 0,
                  drops = {}, downAt = nil, boss = boss, awayMs = 0, awayAt = nil, hp = nil, hpAt = now, why = {},
                  misses = 0 }
        if playerDead then entry.why.dead = true end
        fight.mobs[unitId] = entry
        if boss then StartAway() end
    end
    return entry
end

local DROP_MIN_MS = 250       -- shorter gaps are a taunt being refreshed, not a drop
local DROP_END_MS = 3000      -- a drop this close to the end of the fight is the wipe or reset

-- 1.0.36: the clock of a mob is paused while your taunt is down on it and there is a reason it
-- is not yours to hold (entry.why): the boss is away, another tank holds it, you are dead, or
-- (1.0.37) it is taunt immune.
-- Paused time is not counted as taunt time missed (awayMs/awayAt) and is not a drop. Call this
-- after anything changes: a reason, or your taunt going up or down.
-- from: when the pause really began (may be earlier than now). minDrop: the time your taunt was
-- down before the pause is listed as a drop only when it is at least this long.
local function Recalc(entry, now, from, minDrop)
    local want = next(entry.why) ~= nil and not entry.since and not entry.dead
    if want and not entry.awayAt then
        local start = from or now
        if entry.downAt then
            start = math.max(start, entry.downAt)
            if start - entry.downAt >= (minDrop or DROP_MIN_MS) then
                entry.drops[#entry.drops + 1] = { fromMs = entry.downAt, toMs = start }
            end
            entry.downAt = nil
        end
        entry.awayAt = start
    elseif not want and entry.awayAt then
        entry.awayMs = entry.awayMs + math.max(now - entry.awayAt, 0)
        entry.awayAt = nil
        if not entry.since and not entry.dead then entry.downAt = now end
    end
end

local function FightUp(unitId, name)
    if not TT.FightTracking() then return end
    local entry = FightMob(unitId, name)
    local now = GetFrameTimeMilliseconds()
    -- 1.0.32: taunted again, so it is alive (a mob can look dead when it only left for a while).
    if entry.dead then
        entry.dead = nil
        entry.deadMs = nil
    end
    if entry.downAt then
        if now - entry.downAt >= DROP_MIN_MS then
            entry.drops[#entry.drops + 1] = { fromMs = entry.downAt, toMs = now }
        end
        entry.downAt = nil
    end
    if not entry.since then entry.since = now end
    entry.why.held = nil      -- you taunted it: it is yours again
    Recalc(entry, now)        -- your taunt is up, so any pause ends
end

local function FightDown(unitId, now)
    local entry = fight.mobs[unitId]
    if entry and entry.since then
        entry.upMs = entry.upMs + now - entry.since
        entry.since = nil
        entry.downAt = now
        Recalc(entry, now)    -- a reason may already stand (you are dead, the boss is away)
    end
end

-- 1.0.36: another tank took this mob (the taunt list's "Taken"): the clock pauses from the
-- moment their taunt landed. The gap before that still counts. Read by Sorted below.
local function FightTaken(unitId, now, takenAt)
    local entry = fight.mobs[unitId]
    if not entry then return false end
    entry.why.held = true
    Recalc(entry, now, takenAt)
    return true
end

-- The time from your first taunt on a mob until it died (or the fight ended), less the paused
-- time (boss away, another tank holding it, you dead). Taunt up is your taunt time out of this.
local function UpSpan(entry, stop)
    local finish = entry.deadMs or stop
    local away = entry.awayMs + (entry.awayAt and math.max(finish - entry.awayAt, 0) or 0)
    return math.max(finish - entry.firstMs - away, 0)
end
TT.TauntSpan = UpSpan

-- 1.0.34: some bosses leave the fight for a while (a phase) and come back, and some stay on the
-- boss bar while they are gone. The sign that works for all of them: nobody can hurt a boss that
-- is away, so its health stands still.
-- 1.0.35: once a second, for each boss you taunted: when its health has not changed for
-- AWAY_AFTER_MS, it has not hit you since its health last changed, and your taunt is down, it is
-- away from the moment its health stopped (or your taunt ended, if that was later). That time is
-- not counted as taunt time missed and is not a drop. A shorter stop is a lull in the fight and
-- counts as usual. When its health moves again or it hits you, it is back, and its taunt is down
-- until you taunt it.
local AWAY_AFTER_MS = 15000
local AWAY_GRACE_MS = 2000    -- a taunt that ended this close to the boss leaving is not a drop
local AWAY_NAME = NAME .. "Away"
-- 2026.12.17.03 (ESOUI review): the hits that count, one listener each, filtered by the game.
local BOSS_HIT_RESULTS = {
    ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE, ACTION_RESULT_BLOCKED_DAMAGE,
    ACTION_RESULT_DAMAGE_SHIELDED, ACTION_RESULT_DOT_TICK, ACTION_RESULT_DOT_TICK_CRITICAL,
}
local awayRunning = false

local function BossTag(name)
    for index = 1, #TT.BOSS_TAGS do
        local tag = TT.BOSS_TAGS[index]
        if DoesUnitExist(tag) and TT.PlainName(GetUnitName(tag)) == name then return tag end
    end
    return nil
end

-- A boss that hits you is in the fight. Heard only while the health check runs.
local function OnBossHit(_, _, isError, _, _, _, _, _, _, _, _, _, _, _, sourceUnitId)
    if isError then return end
    local entry = fight.mobs[sourceUnitId]
    if not entry or not entry.boss then return end
    local now = GetFrameTimeMilliseconds()
    entry.hitAt = now
    if entry.why.away then
        entry.why.away = nil
        Recalc(entry, now)
    end
end

local function StopAway()
    if not awayRunning then return end
    awayRunning = false
    EVENT_MANAGER:UnregisterForUpdate(AWAY_NAME)
    TT.FeedOff(AWAY_NAME, "hitOnPlayer")
end

-- 1.0.36: is anyone's taunt on this boss? Read from the boss bar while your own taunt is down,
-- so a taunt found there is another tank's.
local function BossTaunted(tag)
    for index = 1, GetNumBuffs(tag) do
        local _, _, _, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo(tag, index)
        if knownTaunt[abilityId] then return true end
    end
    return false
end

local function AwayTick()
    if fightOver then StopAway() return end
    local now = GetFrameTimeMilliseconds()
    for _, entry in pairs(fight.mobs) do
        if entry.boss and not entry.dead then
            local tag = BossTag(entry.name)
            local hp = -1   -- off the bar: stands still
            if tag then hp = GetUnitPower(tag, POWERTYPE_HEALTH) end
            if hp ~= entry.hp then
                entry.hp, entry.hpAt = hp, now
                if entry.why.away then
                    entry.why.away = nil
                    Recalc(entry, now)
                end
            elseif not entry.why.away and not entry.since and now - entry.hpAt >= AWAY_AFTER_MS
                and not (entry.hitAt and entry.hitAt > entry.hpAt) then
                entry.why.away = true
                Recalc(entry, now, entry.hpAt, AWAY_GRACE_MS)
            end
            -- Another tank holds it while their taunt is on it; when theirs ends it is down again.
            if tag and not entry.since then
                local taunted = BossTaunted(tag)
                if taunted and not entry.why.held then
                    entry.why.held = true
                    Recalc(entry, now)
                elseif not taunted and entry.why.held then
                    entry.why.held = nil
                    Recalc(entry, now)
                end
            end
        end
    end
end

-- 1.0.36: time you are dead comes off too. Your taunt may still run for a moment after you die;
-- the pause starts when it ends.
local function OnPlayerDeath(_, _, isDead)
    playerDead = isDead
    if fightOver then return end
    local now = GetFrameTimeMilliseconds()
    for _, entry in pairs(fight.mobs) do
        entry.why.dead = isDead or nil
        Recalc(entry, now)
    end
end

StartAway = function()
    if awayRunning then return end
    awayRunning = true
    EVENT_MANAGER:RegisterForUpdate(AWAY_NAME, 1000, AwayTick)
    TT.Feed(AWAY_NAME, "hitOnPlayer", OnBossHit, BOSS_HIT_RESULTS)
end

-- Every time your taunt dropped this fight, on any mob: { name, fromMs, toMs, open }, oldest first.
-- `open` means it never came back (the mob died or the fight ended first). A drop that starts as
-- the mob dies, or in the last seconds of the fight (the wipe or reset), is left out.
function TT.TauntDrops(now)
    local list = {}
    local stop = fight.endMs or now
    for _, entry in pairs(fight.mobs) do
        for _, drop in ipairs(entry.drops or {}) do
            list[#list + 1] = { name = entry.name, fromMs = drop.fromMs, toMs = drop.toMs }
        end
        if entry.downAt and not entry.since then
            local finish = entry.deadMs or stop
            if finish - entry.downAt >= DROP_END_MS then
                list[#list + 1] = { name = entry.name, fromMs = entry.downAt, toMs = finish, open = true }
            end
        end
    end
    table.sort(list, function(a, b) return a.fromMs < b.fromMs end)
    return list
end

-- When your first taunt of the fight landed (ms), or nil.
function TT.FirstTauntMs()
    local first
    for _, entry in pairs(fight.mobs) do
        if not first or entry.firstMs < first then first = entry.firstMs end
    end
    return first
end

-- The last (or current) fight: the table and whether it is still going. Read by Page.lua.
function TT.FightSummary()
    return fight, not fightOver
end

-- All the mobs you taunted this fight together: how much of the time from your first taunt on
-- each until it died (or the fight ended) it was taunted by you. nil before the first taunt.
-- Read by the Battle Box.
function TT.TauntUptime(now)
    local up, span = 0, 0
    local stop = fight.endMs or now
    for _, entry in pairs(fight.mobs) do
        up = up + entry.upMs + (entry.since and (now - entry.since) or 0)
        span = span + UpSpan(entry, stop)
    end
    if span <= 0 then return nil end
    return zo_clamp(up / span, 0, 1)
end

local function Now()
    return GetFrameTimeMilliseconds()
end

local function CleanName(name)
    return TT.PlainName(name)   -- 1.0.17: cleaned once and remembered (Effects.lua)
end

OnBossBar = function(name)
    for index = 1, #TT.BOSS_TAGS do
        local tag = TT.BOSS_TAGS[index]
        if DoesUnitExist(tag) and CleanName(GetUnitName(tag)) == name then return true end
    end
    return false
end

-- How big a mob is, read while it is under the crosshair or in the boss bar. Unknown is 0.
local function Difficulty(name)
    for index = 1, #TT.BOSS_TAGS do
        local tag = TT.BOSS_TAGS[index]
        if DoesUnitExist(tag) and CleanName(GetUnitName(tag)) == name then
            return MONSTER_DIFFICULTY_DEADLY
        end
    end
    if DoesUnitExist("reticleover") and CleanName(GetUnitName("reticleover")) == name then
        return GetUnitDifficulty("reticleover")
    end
    return 0
end

local function Mob(unitId, unitName)
    local mob = mobs[unitId]
    if not mob then
        mob = { name = CleanName(unitName), stacks = 0, immuneEnd = 0, difficulty = 0, endMs = 0, lenMs = 0 }
        mobs[unitId] = mob
        StartLoop()   -- 1.0.17: the list's clock runs only while there is a mob on it
    end
    if mob.difficulty == 0 then mob.difficulty = Difficulty(mob.name) end
    return mob
end

------------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------------
local function OnTaunt(_, changeType, _, _, _, beginTime, endTime, _, _, _, _, _, _, unitName, unitId)
    local now = Now()
    if changeType == EFFECT_RESULT_FADED then
        local mob = mobs[unitId]
        if mob and not mob.lostAt and not mob.fadedAt then
            if IsUnitInCombat("player") then
                mob.fadedAt = now
            else
                -- Out of combat the fight is over (a trial dummy resets and loses its effects):
                -- nothing was lost, the row just goes.
                if debugOn then TT.Msg("Taunt ended on " .. mob.name .. " after the fight -> removed") end
                mobs[unitId] = nil
            end
        end
        FightDown(unitId, now)
        return
    end
    local mob = Mob(unitId, unitName)
    mob.endMs = endTime * 1000
    mob.lenMs = (endTime - beginTime) * 1000
    mob.lostAt = nil
    mob.fadedAt = nil
    mob.warned = nil       -- a fresh taunt: the low-time sound may play again
    mob.mine = true
    mob.notice = nil
    -- 1.0.37: your taunt landed. A skill of yours that hit this mob just before is a taunt skill.
    mob.tauntAt = now
    mob.tryAt = nil
    local skill = hitSkill[unitId]
    if skill and now - hitAt[unitId] <= LEARN_MS then
        tauntSkill[skill] = (tauntSkill[skill] or 0) + 1
        hitSkill[unitId] = nil
        -- 2026.12.22.01: a proven taunt skill is saved by its ability id (the same in every
        -- language), so "Before the pull" can tell when none is on your bars.
        local id = pressedId[skill]
        if tauntSkill[skill] >= 2 and id and id ~= 0 then TT.SV().tauntSkillIds[id] = true end
    end
    if TT.FightTracking() then NewFightIfOver() end
    -- One taunt shows up as two effects (both ids), so count it once per mob within a second.
    if changeType == EFFECT_RESULT_GAINED and TT.FightTracking()
        and not (mob.countedAt and now - mob.countedAt < 1000) then
        fight.taunts = fight.taunts + 1
        mob.countedAt = now
    end
    FightUp(unitId, mob.name)
end

-- The taunt counter stays on a living mob for a while after a taunt ends, and when another tank
-- taunts it, it goes up. When a mob dies, all its effects end at once: the counter ends together
-- with the taunt. That is the death signal that works for any mob, also one that is not under
-- your crosshair and not a boss.
local function OnCounter(_, changeType, _, _, _, _, _, stackCount, _, _, _, _, _, unitName, unitId)
    local mob = mobs[unitId]
    if not mob then return end
    if changeType == EFFECT_RESULT_FADED then
        mob.stacks = 0
        mob.counterFadedAt = Now()
    else
        -- 1.0.15: the counter going up while your taunt is still on means someone else taunted
        -- it (one tank adds only one). Kept to tell a stolen taunt from one that just ran out.
        if stackCount > mob.stacks then mob.counterUpAt = Now() end
        mob.stacks = stackCount
        mob.counterFadedAt = nil
    end
end

-- /ftank tauntdebug: one chat line each time a taunt of yours ends, with what the list decided.
local MobLooksDeadCheck   -- set below, once MobLooksDead exists
function TT.TauntDebug()
    debugOn = not debugOn
    TT.Msg(debugOn and (GetString(SI_FURYSTANKTOOLS_TAUNT_DEBUG_ON_A_LINE_SHOWS)) or GetString(SI_FURYSTANKTOOLS_TAUNT_DEBUG_OFF))
end

local function Debug(mob, now, verdict)
    if not debugOn then return end
    TT.Msg(string.format("Taunt ended on %s: %.1f s before it would run out, counter ended %s, looks dead %s -> %s",
        mob.name, math.max(mob.endMs - (mob.fadedAt or now), 0) / 1000,
        mob.counterFadedAt and string.format("%.1f s apart", math.abs(mob.counterFadedAt - (mob.fadedAt or now)) / 1000) or "no",
        tostring(MobLooksDeadCheck(mob)), verdict))
end

-- 1.0.37: a mob you taunted in this fight that goes taunt immune gets its row back when it had
-- left the list, the immunity is counted also then, and its clock pauses while it is immune (no
-- tank can hold it). When the immunity ends it counts as down until you taunt it.
local function OnImmune(_, changeType, _, _, _, _, endTime, _, _, _, _, _, _, unitName, unitId)
    local mob = mobs[unitId]
    local entry = not fightOver and fight.mobs[unitId] or nil
    local now = Now()
    if changeType == EFFECT_RESULT_FADED then
        if mob then mob.immuneEnd = 0 end
        if entry and entry.why.immune then
            entry.why.immune = nil
            Recalc(entry, now)
        end
        return
    end
    if not mob and entry and not entry.dead then
        mob = Mob(unitId, unitName)
        mob.mine = true
        mob.notice = true
    end
    if mob then mob.immuneEnd = endTime * 1000 end
    if entry then
        -- 1.0.38: counted when it becomes immune, not per event (the game can send the same
        -- start twice, which counted one immunity as two).
        if not entry.why.immune then
            entry.immunes = entry.immunes + 1
            entry.why.immune = true
            Recalc(entry, now)
        end
    end
end

-- 1.0.37: another player's taunt on a mob you taunted in this fight. The game sends it the moment
-- it lands, so the mob's clock pauses with no gap, and it runs again when their taunt ends. Also
-- tells the list that a taunt of yours that just ended was taken.
local function OnOtherTaunt(_, changeType, _, _, _, beginTime, endTime, _, _, _, _, _, _, unitName, unitId, _, sourceType)
    if sourceType == COMBAT_UNIT_TYPE_PLAYER then return end
    local entry = not fightOver and fight.mobs[unitId] or nil
    local now = Now()
    -- 2026.12.21.05 "Show taunts held by other tanks": the mob gets a row with the time left on
    -- their taunt. The game doesn't say who cast it, so it works the same with two tanks or more.
    if TT.SV().listOthers then
        if changeType == EFFECT_RESULT_FADED then
            local held = mobs[unitId]
            -- A renewed taunt ends and starts in the same moment: that is not an end.
            if held and held.otherAt ~= now then held.otherEnd = nil end
        elseif IsUnitInCombat("player") then
            local held = Mob(unitId, unitName)
            held.otherEnd = endTime * 1000
            held.otherLen = (endTime - beginTime) * 1000
        end
    end
    if changeType == EFFECT_RESULT_FADED then
        -- A taunt that is renewed ends and starts in the same moment: that is not an end.
        if entry and entry.why.held and entry.otherAt ~= now then
            entry.why.held = nil
            Recalc(entry, now)
        end
        return
    end
    local mob = mobs[unitId]
    if mob then mob.otherAt = now end
    if entry then
        entry.otherAt = now
        if not entry.why.held then
            entry.why.held = true
            Recalc(entry, now)
        end
    end
end

-- 2026.12.22.01 (Before the pull): true when a taunt skill you used before is on either bar,
-- false when none is, nil while no taunt skill has been learned yet (then nothing is said).
function TT.TauntSlotted()
    local known = TT.SV().tauntSkillIds
    if next(known) == nil then return nil end
    for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for slot = 3, 7 do
            if known[GetSlotBoundId(slot, bar)] then return true end
        end
    end
    return false
end

-- 1.0.37: "taunt didn't land". The game does not tell addons that a taunt failed, so it is
-- worked out: a skill you pressed (bar slots 3 to 8) that hit a mob in the same moment your taunt
-- landed on it, two times, is a taunt skill of yours (learned again each session, no list in this
-- file). When that skill later hits a mob you taunted in this fight and no taunt of yours
-- follows, the taunt did not land (the mob is immune, or the game refused it).
local function OnSlotUsed(_, slotNum)
    if slotNum < 3 then return end   -- 3 to 8: the five skills and the ultimate
    local name = TT.PlainName(GetSlotName(slotNum))
    if name ~= "" then
        pressed[name] = true
        pressedId[name] = GetSlotBoundId(slotNum)   -- 2026.12.22.01: kept once it proves to be a taunt
    end
end

local function OnMyHit(_, _, isError, abilityName, _, _, _, _, _, _, _, _, _, _, _, targetUnitId)
    if isError then return end
    local name = TT.PlainName(abilityName)
    if not pressed[name] then return end
    local now = Now()
    if (tauntSkill[name] or 0) >= 2 then
        local mob = mobs[targetUnitId]
        if not mob then
            local entry = not fightOver and fight.mobs[targetUnitId] or nil
            if not entry or entry.dead then return end
            mob = Mob(targetUnitId, entry.name)
            mob.mine = true
            mob.notice = true
        end
        -- The taunt can reach us just before the hit.
        if not (mob.tauntAt and now - mob.tauntAt <= LEARN_MS) then mob.tryAt = now end
    end
    hitSkill[targetUnitId], hitAt[targetUnitId] = name, now
end

local function OnDied(_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, targetUnitId)
    mobs[targetUnitId] = nil
    FightDown(targetUnitId, Now())
    local entry = fight.mobs[targetUnitId]
    if entry then entry.dead = true; entry.deadMs = entry.deadMs or Now() end
end

local function OnCombat(_, inCombat)
    if inCombat then
        -- A new fight starts a new summary; a short break inside one fight keeps it.
        if TT.FightTracking() then NewFightIfOver() end
        return
    end
    -- Out of combat for two seconds: the fight is over, empty the list. The fight ends when
    -- combat ended, not two seconds later (those seconds would count as taunt down).
    local leftAt = Now()
    zo_callLater(function()
        if IsUnitInCombat("player") then return end
        mobs = {}
        hitSkill, hitAt = {}, {}
        if not fightOver then
            for unitId in pairs(fight.mobs) do FightDown(unitId, leftAt) end
            fight.endMs = leftAt
            fightOver = true
            StopAway()
        end
    end, 3000)   -- the same gap the Battle Box and fight details use
end

------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------
local function RowControls(index)
    local row = rowControls[index]
    if row then return row end
    local T = TT.Theme
    local prefix = NAME .. "Row" .. index
    row = {}
    row.back = T.Rect(prefix .. "Back", box, T.STRIPE, DL_BACKGROUND, 2)
    row.back:SetDimensions(WIDTH - 2 * PAD, BAR_H)
    row.fill = T.Rect(prefix .. "Fill", box, T.SELECT, DL_BACKGROUND, 3)
    row.fill:SetHeight(BAR_H)
    row.name = WINDOW_MANAGER:CreateControl(prefix .. "Name", box, CT_LABEL)
    row.name:SetFont(TT.Theme.Font(LibFury.FONT_16))
    row.name:SetDrawLayer(DL_TEXT)
    row.info = WINDOW_MANAGER:CreateControl(prefix .. "Info", box, CT_LABEL)
    row.info:SetFont(TT.Theme.Font(LibFury.FONT_18_THICK))
    row.info:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    row.info:SetDrawLayer(DL_TEXT)
    local y = PAD + 22 + (index - 1) * ROW_H
    row.back:SetAnchor(TOPLEFT, box, TOPLEFT, PAD, y)
    row.fill:SetAnchor(TOPLEFT, row.back, TOPLEFT, 0, 0)
    row.name:SetAnchor(LEFT, row.back, LEFT, 6, 0)
    row.info:SetAnchor(RIGHT, row.back, RIGHT, -6, 0)
    rowControls[index] = row
    return row
end

local function HideRows(from)
    for index = from, #rowControls do
        local row = rowControls[index]
        row.back:SetHidden(true)
        row.fill:SetHidden(true)
        row.name:SetHidden(true)
        row.info:SetHidden(true)
    end
end

local function ShowRow(index, text, info, fraction, color, textColor)
    local T = TT.Theme
    local row = RowControls(index)
    row.back:SetHidden(false)
    row.name:SetHidden(false)
    row.info:SetHidden(false)
    row.name:SetText(text)
    row.info:SetText(info)
    T.Paint(row.name, textColor or T.TEXT)
    T.Paint(row.info, textColor or T.TEXT)
    local width = (WIDTH - 2 * PAD) * zo_clamp(fraction, 0, 1)
    row.fill:SetHidden(width < 1)
    row.fill:SetWidth(math.max(width, 1))
    T.Paint(row.fill, color)
end

-- The rows to show, most urgent first: dropped taunts, then least time left.
-- Last check before calling a taunt lost: if the mob is under the crosshair or in the boss
-- bar, ask the game whether it is dead.
local function MobLooksDead(mob)
    for index = 1, MAX_BOSSES do
        local tag = "boss" .. index
        if DoesUnitExist(tag) and CleanName(GetUnitName(tag)) == mob.name then
            return IsUnitDead(tag) or GetUnitPower(tag, POWERTYPE_HEALTH) <= 0
        end
    end
    if DoesUnitExist("reticleover") and CleanName(GetUnitName("reticleover")) == mob.name then
        return IsUnitDead("reticleover")
    end
    return false
end

MobLooksDeadCheck = MobLooksDead

-- 1.0.17: one list and one sorting rule, used again each time (before, a new list and a new
-- rule were made ten times a second).
local sortedList, sortedCount = {}, 0
local function ByLostThenEnd(a, b)
    -- 2026.12.21.05: rows of mobs another tank holds come after your own.
    if (a.mine == true) ~= (b.mine == true) then return a.mine == true end
    if (a.lostAt ~= nil) ~= (b.lostAt ~= nil) then return a.lostAt ~= nil end
    return a.endMs < b.endMs
end

local function Sorted(now)
    local sv = TT.SV()
    local list = sortedList
    for index = sortedCount, 1, -1 do list[index] = nil end
    for unitId, mob in pairs(mobs) do
        -- A taunt that ended counts as lost only when the mob did not die right after.
        if mob.fadedAt and now - mob.fadedAt > DEATH_WAIT then
            -- Dead: the game says so (boss bar or crosshair), or its taunt counter ended together
            -- with the taunt.
            local counterGone = mob.counterFadedAt and math.abs(mob.counterFadedAt - mob.fadedAt) <= DEATH_WAIT
            local looksDead = MobLooksDead(mob)
            -- 1.0.36: a taunt on an ordinary mob (not a boss) that ended well before it would run
            -- out, and was not taken by another tank: the mob is gone. Some mobs vanish with no
            -- death event, and their counter may have run out earlier.
            local entryNow = fight.mobs[unitId]
            -- 1.0.37: taken is also known from the other tank's taunt itself, and a mob that went
            -- taunt immune lost its taunt for that reason: it is neither dead nor a drop.
            local byEvent = mob.otherAt ~= nil and math.abs(mob.otherAt - mob.fadedAt) <= DEATH_WAIT
            local byCounter = mob.counterUpAt ~= nil and math.abs(mob.counterUpAt - mob.fadedAt) <= DEATH_WAIT
            local taken = byEvent or byCounter
            local immune = mob.immuneEnd > now
            local gone = entryNow ~= nil and not entryNow.boss and not taken and mob.endMs - mob.fadedAt > DEATH_WAIT
            local dead = looksDead or (not immune and (counterGone or gone))
            Debug(mob, now, dead and "died, removed" or "Lost")
            local fadedAt = mob.fadedAt
            mob.fadedAt = nil
            if dead then
                mobs[unitId] = nil
                -- 1.0.32: for a boss, the fight summary marks it died only when the game says so
                -- (boss bar or crosshair here, or the death event). The counter guess alone also
                -- fires when a boss leaves for a phase or the group wipes.
                -- 1.0.34: other mobs keep the guess, since some vanish with no death event.
                local entry = fight.mobs[unitId]
                if entry and (looksDead or not entry.boss) then entry.dead = true; entry.deadMs = entry.deadMs or fadedAt or now end
            else
                mob.lostAt = now
                -- 1.0.15: taken by another taunt: the counter went up close to when yours ended.
                mob.stolen = taken
                -- 1.0.36: a taken mob is not a drop of yours: its clock pauses instead.
                -- 1.0.37: seen from their taunt, the pause is already running (OnOtherTaunt); the
                -- counter rule stays for a taunt the game did not send us.
                if byEvent or immune then
                    -- not a drop
                elseif not (byCounter and FightTaken(unitId, now, math.max(mob.counterUpAt, fadedAt))) then
                    local entry = fight.mobs[unitId]
                    if entry then entry.losses = entry.losses + 1 end
                end
            end
        end
        -- 1.0.37: a taunt skill of yours hit it a moment ago: did your taunt follow?
        if mobs[unitId] and mob.tryAt and now - mob.tryAt > LAND_WAIT then
            if not (mob.tauntAt and mob.tauntAt >= mob.tryAt - LEARN_MS) then
                mob.noTauntAt = now
                if not fightOver and fight.mobs[unitId] then
                    fight.mobs[unitId].misses = fight.mobs[unitId].misses + 1
                    fight.misses = fight.misses + 1
                end
            end
            mob.tryAt = nil
        end
        local noTaunt = mob.noTauntAt ~= nil and now - mob.noTauntAt <= LOST_SHOW
        if not mobs[unitId] then
            -- removed just above
        elseif mob.lostAt and now - mob.lostAt > LOST_SHOW and mob.immuneEnd <= now and not noTaunt then
            if sv.listOthers and mob.otherEnd and mob.otherEnd > now then
                -- 2026.12.21.05: another tank holds it now: the row stays as theirs.
                mob.mine, mob.lostAt, mob.stolen, mob.notice = nil, nil, nil, nil
                list[#list + 1] = mob
            else
                mobs[unitId] = nil
            end
        elseif not mob.mine then
            -- 2026.12.21.05: a mob only another tank taunted: its row lasts as long as their taunt.
            if sv.listOthers and mob.otherEnd and mob.otherEnd > now then
                local big = mob.difficulty >= MONSTER_DIFFICULTY_HARD
                if not sv.listPriority or big then list[#list + 1] = mob end
            elseif mob.immuneEnd <= now and not noTaunt and not mob.tryAt then
                mobs[unitId] = nil
            end
        elseif mob.notice and mob.immuneEnd <= now and not noTaunt and not mob.tryAt then
            -- a row that was only here for "Immune" or "No taunt"
            mobs[unitId] = nil
        elseif mob.mine then
            local big = mob.difficulty >= MONSTER_DIFFICULTY_HARD
            if not sv.listPriority or big then list[#list + 1] = mob end
        end
    end
    sortedCount = #list
    if sortedCount > 1 then table.sort(list, ByLostThenEnd) end
    return list
end

------------------------------------------------------------------------------
-- Sound when a taunt runs low: once per taunt, when one of your taunts on a living mob reaches
-- 5 seconds left (the moment its bar turns orange). Taunting it again re-arms it. The sounds are
-- the game's own; the list keeps only the ones this game version has.
------------------------------------------------------------------------------
local SOUND_CHOICES = {
    { "DUEL_BOUNDARY_WARNING",      GetString(SI_LIBFURY_W_DUEL_BOUNDARY_WARNING) },
    { "GENERAL_ALERT_ERROR",        GetString(SI_LIBFURY_W_ERROR_ALERT) },
    { "ABILITY_ULTIMATE_READY",     GetString(SI_LIBFURY_W_ULTIMATE_READY) },
    { "DUEL_START",                 GetString(SI_LIBFURY_W_DUEL_START) },
    { "NEW_NOTIFICATION",           GetString(SI_LIBFURY_W_NEW_NOTIFICATION) },
    { "NEW_MAIL",                   GetString(SI_LIBFURY_W_NEW_MAIL) },
    { "CHAMPION_POINTS_COMMITTED",  GetString(SI_LIBFURY_W_CHAMPION_POINTS_COMMITTED) },
    { "LEVEL_UP",                   GetString(SI_LIBFURY_W_LEVEL_UP) },
    { "QUEST_COMPLETED",            GetString(SI_LIBFURY_W_QUEST_COMPLETED) },
    { "QUEST_ABANDONED",            GetString(SI_LIBFURY_W_QUEST_ABANDONED) },
    { "ACHIEVEMENT_AWARDED",        GetString(SI_LIBFURY_W_ACHIEVEMENT) },
    { "BOOK_ACQUIRED",              GetString(SI_LIBFURY_W_BOOK_FOUND) },
    { "SKILL_GAINED",               GetString(SI_LIBFURY_W_SKILL_GAINED) },
    { "LOCKPICKING_BREAK",          GetString(SI_LIBFURY_W_LOCKPICK_BREAKS) },
    { "LOCKPICKING_SUCCESS",        GetString(SI_LIBFURY_W_LOCKPICK_OPENS) },
    { "JUSTICE_STATE_CHANGED",      GetString(SI_LIBFURY_W_BOUNTY) },
    { "ENLIGHTENED_STATE_GAINED",   GetString(SI_LIBFURY_W_ENLIGHTENED) },
    { "RAID_TRIAL_COUNTER_UPDATE",  GetString(SI_LIBFURY_W_TRIAL_SCORE) },
    { "BATTLEGROUND_COUNTDOWN_FINISH", GetString(SI_LIBFURY_W_BATTLEGROUND_COUNTDOWN) },
    { "COUNTDOWN_TICK",             GetString(SI_LIBFURY_W_COUNTDOWN_TICK) },
    { "DEFAULT_CLICK",              GetString(SI_LIBFURY_W_CLICK) },
}
TT.DEFAULT_TAUNT_SOUND = "DUEL_BOUNDARY_WARNING"

-- The choices this game has: names and keys, for the settings dropdown.
function TT.TauntSoundChoices()
    local names, keys = {}, {}
    for _, choice in ipairs(SOUND_CHOICES) do
        if SOUNDS[choice[1]] then
            names[#names + 1] = choice[2]
            keys[#keys + 1] = choice[1]
        end
    end
    return names, keys
end

function TT.PlayTauntSound(key)
    local sound = SOUNDS[key or TT.SV().tauntSound] or SOUNDS[TT.DEFAULT_TAUNT_SOUND] or SOUNDS.GENERAL_ALERT_ERROR
    if sound then PlaySound(sound) end
end

local function CheckSound(sv, now)
    if not sv.tauntSoundOn then return end
    local play = false
    for _, mob in pairs(mobs) do
        local left = mob.endMs - now
        local live = mob.mine and not mob.lostAt and not mob.fadedAt and left > 0
        local big = mob.difficulty >= MONSTER_DIFFICULTY_HARD
        if live and not mob.warned and left <= WARN_AT and mob.immuneEnd <= now
            and (not sv.listPriority or big) then
            mob.warned = true
            play = true
        end
    end
    -- One sound even when several taunts run low together.
    if play then TT.PlayTauntSound() end
end

-- 2026.12.17.02: how many of your mobs an area taunt would take now (Update 52: a mob with no
-- taunt or 5 seconds or less left on it, and not taunt immune). 2026.12.21.05: also the seconds
-- until the next of your mobs gets there (nil when none is waiting), for the Timers box.
function TT.AreaReady(now)
    now = now or Now()
    local ready, nextMs = 0, nil
    for _, mob in pairs(mobs) do
        if mob.mine and mob.immuneEnd <= now then
            if mob.lostAt or mob.fadedAt or mob.endMs - now <= WARN_AT then
                ready = ready + 1
            else
                local wait = mob.endMs - now - WARN_AT
                if not nextMs or wait < nextMs then nextMs = wait end
            end
        end
    end
    return ready, nextMs and nextMs / 1000 or nil
end

-- 2026.12.21.05: a sound, once, when 3 or more of your mobs are ready for an area taunt. It can
-- play again after the count has been under 3.
local AREA_SOUND_AT = 3
local areaSounded = false
local function CheckAreaSound(sv, now)
    if not sv.areaSoundOn then return end
    local ready = TT.AreaReady(now)
    if ready < AREA_SOUND_AT then
        areaSounded = false
    elseif not areaSounded then
        areaSounded = true
        TT.PlayTauntSound()
    end
end

local shownTitle = GetString(SI_FURYSTANKTOOLS_TAUNTS_2)

local function Update()
    local sv = TT.SV()
    local T = TT.Theme
    local now = Now()

    if sv.moving then
        title:SetHidden(false)
        ShowRow(1, GetString(SI_FURYSTANKTOOLS_EXAMPLE_MOB), GetString(SI_FURYSTANKTOOLS_X3_9S), 0.6, T.SELECT)
        ShowRow(2, GetString(SI_FURYSTANKTOOLS_TAUNT_DROPPED), GetString(SI_FURYSTANKTOOLS_LOST), 1, T.BAD)
        HideRows(3)
        win:SetHeight(PAD * 2 + 22 + 2 * ROW_H)
        box:SetHidden(false)
        return
    end

    local list = Sorted(now)
    CheckSound(sv, now)
    CheckAreaSound(sv, now)
    -- 1.0.17: nothing on the list: draw it empty once (below), then stop the clock until your
    -- next taunt starts it again. Before, it ran ten times a second all the time, in town too.
    if next(mobs) == nil then StopLoop() end
    -- 2026.12.21.09: with "Follow my group role" on, the list only shows while you are the tank.
    if not sv.listOn or (LibFury.Roles.Follow() and not TT.IsTankRole() and not sv.moving) then
        -- Only the fight summary is on: keep the bookkeeping, draw nothing (1.0.27: the list may
        -- not even be made yet).
        if box then box:SetHidden(true) end
        return
    end
    local count = math.min(#list, sv.listMax)
    for index = 1, count do
        local mob = list[index]
        local stacks = mob.stacks > 0 and string.format("x%d  ", mob.stacks) or ""
        if not mob.mine and mob.otherEnd and mob.immuneEnd <= now then
            -- 2026.12.21.05: another tank's taunt, in blue, with its time left.
            local left = math.max(mob.otherEnd - now, 0)
            local fraction = mob.otherLen and mob.otherLen > 0 and left / mob.otherLen or 0
            ShowRow(index, mob.name, string.format(GetString(SI_FURYSTANKTOOLS_OTHER_TANK_S), zo_ceil(left / 1000)), fraction, T.EDGE, T.BLUE)
        elseif mob.immuneEnd > now then
            local left = (mob.immuneEnd - now) / 1000
            ShowRow(index, mob.name, string.format(GetString(SI_FURYSTANKTOOLS_IMMUNE_S), zo_ceil(left)), 1, T.EDGE, T.BLUE)
        elseif mob.noTauntAt and now - mob.noTauntAt <= LOST_SHOW then
            -- 1.0.37: your taunt skill hit it and no taunt followed.
            local on = math.floor((now - mob.noTauntAt) / 250) % 2 == 0
            ShowRow(index, mob.name, stacks .. GetString(SI_FURYSTANKTOOLS_NO_TAUNT), 1, on and T.ORANGE or T.STRIPE, on and T.TEXT or T.ORANGE)
        elseif mob.lostAt then
            -- Flash: the red bar pulses on and off. 1.0.15: blue and "Taken" when another taunt
            -- took it (with "Flash blue when my taunt is taken" on).
            local on = math.floor((now - mob.lostAt) / 250) % 2 == 0
            local color, word = T.BAD, GetString(SI_FURYSTANKTOOLS_LOST)
            if mob.stolen and sv.tauntStolenBlue then color, word = T.BLUE, GetString(SI_FURYSTANKTOOLS_TAKEN) end
            ShowRow(index, mob.name, stacks .. word, 1, on and color or T.STRIPE, on and T.TEXT or color)
        else
            local left = math.max(mob.endMs - now, 0)
            local fraction = mob.lenMs > 0 and left / mob.lenMs or 0
            local color = left <= WARN_AT and T.ORANGE or T.SELECT
            ShowRow(index, mob.name, string.format("%s%ds", stacks, zo_ceil(left / 1000)), fraction, color)
        end
    end
    HideRows(count + 1)
    -- 2026.12.17.02: how many of your mobs an area taunt would take now (Update 52: a mob with no
    -- taunt or 5 seconds or less left on it, and not taunt immune). Their rows are the orange,
    -- red and blue ones.
    local titleText = GetString(SI_FURYSTANKTOOLS_TAUNTS_2)
    if sv.listAreaReady then
        local ready = TT.AreaReady(now)
        if ready > 0 then titleText = string.format(GetString(SI_FURYSTANKTOOLS_TAUNTS_READY_FOR_AREA_TAUNT), ready) end
    end
    if titleText ~= shownTitle then
        shownTitle = titleText
        title:SetText(titleText)
    end
    title:SetHidden(count == 0)
    win:SetHeight(PAD * 2 + 22 + math.max(count, 1) * ROW_H)
    box:SetHidden(count == 0)
end

StartLoop = function()
    if running then return end
    running = true
    EVENT_MANAGER:RegisterForUpdate(NAME, TICK, Update)
end

StopLoop = function()
    if not running then return end
    running = false
    EVENT_MANAGER:UnregisterForUpdate(NAME)
end

------------------------------------------------------------------------------
-- Switching on and off
------------------------------------------------------------------------------
local registered = false

local function ListenTaunt(id)
    local name = NAME .. "Taunt" .. id
    EVENT_MANAGER:RegisterForEvent(name, EVENT_EFFECT_CHANGED, OnTaunt)
    EVENT_MANAGER:AddFilterForEvent(name, EVENT_EFFECT_CHANGED,
        REGISTER_FILTER_ABILITY_ID, id,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    -- Another player's taunt with this id (the first id has its own listener below).
    if id ~= TAUNT_IDS[1] and id ~= TAUNT_IDS[2] then
        EVENT_MANAGER:RegisterForEvent(NAME .. "Other" .. id, EVENT_EFFECT_CHANGED, OnOtherTaunt)
        EVENT_MANAGER:AddFilterForEvent(NAME .. "Other" .. id, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, id)
    end
end

local PLAYER_TAGS = { player = true, group = true, companion = true }

-- An effect of yours that the game marks as a taunt, with an id not known yet: learn it.
local function OnFindTaunt(_, changeType, slot, effectName, unitTag, beginTime, endTime, stackCount, iconName,
        buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)
    if abilityType ~= ABILITY_TYPE_SETTARGET or knownTaunt[abilityId] then return end
    if abilityId == COUNTER_ID or abilityId == IMMUNE_ID then return end
    -- Not a filter: most mobs have no unit tag (unitTag is ""), and a tag-prefix filter can only
    -- let tags in, so it would drop them. This line only runs for taunt-type effects you cast.
    local prefix = string.match(unitTag, "^%a+")
    if prefix and PLAYER_TAGS[prefix] then return end
    knownTaunt[abilityId] = true
    extraIds[#extraIds + 1] = abilityId
    TT.SV().tauntIdsLearned[abilityId] = true
    if registered then ListenTaunt(abilityId) end
    if debugOn then
        TT.Msg(string.format("New taunt effect learned: %s (id %d) on %s", TT.PlainName(effectName), abilityId, TT.PlainName(unitName)))
    end
    OnTaunt(nil, changeType, slot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType,
        effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)
end

local function Unregister()
    registered = false
    for _, id in ipairs(TAUNT_IDS) do
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Taunt" .. id, EVENT_EFFECT_CHANGED)
    end
    for _, id in ipairs(extraIds) do
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Taunt" .. id, EVENT_EFFECT_CHANGED)
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Other" .. id, EVENT_EFFECT_CHANGED)
    end
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Find", EVENT_EFFECT_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Other", EVENT_EFFECT_CHANGED)
    TT.FeedOff(NAME .. "Slot", "slotUsed")
    TT.FeedOff(NAME .. "Hit", "playerDamage")
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Counter", EVENT_EFFECT_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Immune", EVENT_EFFECT_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Died", EVENT_COMBAT_EVENT)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "DiedXP", EVENT_COMBAT_EVENT)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Killed", EVENT_COMBAT_EVENT)
    TT.FeedOff(NAME .. "Combat", "combat")
    StopAway()
    TT.FeedOff(NAME .. "PlayerDeath", "death")
end

local function Register()
    registered = true
    for _, id in ipairs(TAUNT_IDS) do ListenTaunt(id) end
    -- Learned taunt ids, saved from earlier sessions.
    for id in pairs(TT.SV().tauntIdsLearned) do
        if not knownTaunt[id] then
            knownTaunt[id] = true
            extraIds[#extraIds + 1] = id
        end
    end
    for _, id in ipairs(extraIds) do ListenTaunt(id) end
    EVENT_MANAGER:RegisterForEvent(NAME .. "Find", EVENT_EFFECT_CHANGED, OnFindTaunt)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "Find", EVENT_EFFECT_CHANGED,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    -- 1.0.37: the Taunt effect from anyone (OnOtherTaunt skips your own), and your own skill
    -- presses and direct hits for "taunt didn't land".
    -- Only the first Taunt id: it is the one on the mob (the second sits on the tank).
    EVENT_MANAGER:RegisterForEvent(NAME .. "Other", EVENT_EFFECT_CHANGED, OnOtherTaunt)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "Other", EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, TAUNT_IDS[1])
    TT.Feed(NAME .. "Slot", "slotUsed", OnSlotUsed)
    TT.Feed(NAME .. "Hit", "playerDamage", OnMyHit, { ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE })
    EVENT_MANAGER:RegisterForEvent(NAME .. "Counter", EVENT_EFFECT_CHANGED, OnCounter)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "Counter", EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, COUNTER_ID)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Immune", EVENT_EFFECT_CHANGED, OnImmune)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "Immune", EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, IMMUNE_ID)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Died", EVENT_COMBAT_EVENT, OnDied)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "Died", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED)
    EVENT_MANAGER:RegisterForEvent(NAME .. "DiedXP", EVENT_COMBAT_EVENT, OnDied)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "DiedXP", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED_XP)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Killed", EVENT_COMBAT_EVENT, OnDied)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "Killed", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_KILLING_BLOW)
    TT.Feed(NAME .. "Combat", "combat", OnCombat)
    TT.FeedPlayerDeath(NAME .. "PlayerDeath", OnPlayerDeath)
    playerDead = IsUnitDead("player")
end

local Build

function TT.RefreshTaunts()
    TT.FightTrackingChanged()
    local sv = TT.SV()
    -- 1.0.27: the list is made the first time it is turned on (or the boxes are unlocked). The
    -- taunt bookkeeping below also serves the sound, the tank page and the Battle Box without it.
    if not win and (sv.listOn or sv.moving) then Build() end
    if win then
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, CENTER, sv.listX, sv.listY)
        win:SetMouseEnabled(sv.moving)
        win:SetMovable(sv.moving)
        -- 1.0.20: the shared floating panel look (LibFury, T.Hud): violet line on top, thin frame,
        -- and a violet frame with "Unlocked: drag to move" above it while the boxes are unlocked.
        hud.Set(sv.meterBg, sv.moving)
    end

    Unregister()
    local tracking = sv.listOn or sv.fightOn or sv.tauntSoundOn or sv.miniOn or sv.areaSoundOn
        or (sv.timersOn and sv.timersArea)
    if tracking then Register() else mobs = {} end
    if tracking or sv.moving then StartLoop() else StopLoop() end
    if not sv.listOn and not sv.moving and box then box:SetHidden(true) end
    Update()
end

local function OnMoveStop()
    local sv = TT.SV()
    local cx, cy = GuiRoot:GetCenter()
    sv.listX, sv.listY = zo_round(win:GetLeft() - cx), zo_round(win:GetTop() - cy)
end

-- Made the first time the list is turned on or the boxes are unlocked (1.0.27; before, at load).
Build = function()
    local T = TT.Theme
    win = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    win:SetClampedToScreen(true)
    win:SetWidth(WIDTH)
    win:SetHandler("OnMoveStop", OnMoveStop)
    box = WINDOW_MANAGER:CreateControl(NAME .. "Box", win, CT_CONTROL)
    box:SetAnchorFill(win)
    hud = T.Hud(NAME, box)
    title = WINDOW_MANAGER:CreateControl(NAME .. "Title", box, CT_LABEL)
    title:SetFont(T.FONT_HEADER)
    T.Paint(title, T.VIOLET)
    title:SetText(GetString(SI_FURYSTANKTOOLS_TAUNTS_2))
    title:SetAnchor(TOPLEFT, box, TOPLEFT, PAD + 2, PAD)
    box:SetHidden(true)

    -- Only on the game screen (with or without the mouse cursor), never in menus.
    local fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

function TT.InitTaunts()
    TT.RefreshTaunts()
end
