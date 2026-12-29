-- The mobs you taunt, for the taunt list, the taunt alerts and the Battle Box of every role toolset.
-- Runs only while Now.Wants("taunts"). A mob's row and the fight's summary are both kept here.

local L = LibFury
local Roles = L.Roles
local FR, N, Clean = L.Fight, Roles.Now, L.Text.Clean
local Ta = {}
Roles.Taunts = Ta

local NAME = "LibFury_Taunts"
local ON_MOB, ON_TANK = 38254, 38541   -- the Taunt effect on the mob, and the one on you
local COUNTER_ID, IMMUNE_ID = 52790, 52788
local LOST_SHOW = 3000        -- ms a dropped taunt stays on the list, flashing
local DEATH_WAIT = 1000       -- a dying mob loses its taunt a moment before the game says it died
local WARN_AT = 5000          -- ms left when a taunt runs low, and when an area taunt takes the mob
local TICK = 200
local LEARN_MS = 50           -- a skill hit and your taunt this close together belong together
local LAND_WAIT = 500         -- ms after a taunt skill hits before saying its taunt did not land
local DROP_MIN_MS = 250       -- shorter gaps are a taunt being refreshed, not a drop
local DROP_END_MS = 3000      -- a drop this close to the end of the fight is the wipe or reset
local AWAY_AFTER_MS = 15000   -- a boss whose health stands still this long has left the fight
local AWAY_GRACE_MS = 2000    -- a taunt that ended this close to the boss leaving is not a drop
Ta.WARN_AT, Ta.LOST_SHOW = WARN_AT, LOST_SHOW

local known = { [ON_MOB] = true, [ON_TANK] = true }   -- taunt effect ids
local learned = {}            -- ids found on the way (area taunts can have their own)
local running = false
local mobs = {}               -- unitId -> { name, endMs, lenMs, lostAt, stacks, immuneEnd, difficulty, mine }
local fight = { startMs = 0, endMs = nil, taunts = 0, misses = 0, mobs = {} }
local fightOver = true
local bossDown = false        -- the last boss died: the summary waits, the rows go on
local playerDead = false
local debug                   -- /ftank tauntdebug: the function that prints a line
local Loop, StartAway         -- set below

local function Now() return GetFrameTimeMilliseconds() end
-- Learned taunt effects and taunt skills, by ability id (the same in every language). Once per PC.
function Ta.Saved()
    L.sv = L.sv or LibFury_Saved
    L.sv.taunts = L.sv.taunts or { ids = {}, skills = {} }
    return L.sv.taunts
end
local Saved = Ta.Saved

local NewFightIfOver          -- set below

-- The summary: per mob how long your taunt was up
local function BossListed(name)
    for _, other in pairs(fight.mobs) do
        if other.boss and other.name == name then return true end
    end
    return false
end

local function FightMob(unitId, name)
    local entry = fight.mobs[unitId]
    if entry then return entry end
    local now = Now()
    -- awayMs: time the mob was not yours to hold, which does not count as taunt time missed.
    entry = { name = name, firstMs = now, upMs = 0, since = nil, losses = 0, immunes = 0, drops = {}, downAt = nil,
        boss = FR.BossNamed(name) ~= nil and not BossListed(name), awayMs = 0, awayAt = nil, hp = nil, hpAt = now, why = {}, misses = 0 }
    if playerDead then entry.why.dead = true end
    fight.mobs[unitId] = entry
    if entry.boss then StartAway() end
    return entry
end

-- A mob's clock is paused while your taunt is down on it for a reason (entry.why): the boss is away,
-- another tank holds it, you are dead, or it is taunt immune.
local function Recalc(entry, now, from, minDrop)
    local want = next(entry.why) ~= nil and not entry.since and not entry.dead
    if want and not entry.awayAt then
        local start = math.max(from or now, entry.downAt or 0)
        if entry.downAt and start - entry.downAt >= (minDrop or DROP_MIN_MS) then
            entry.drops[#entry.drops + 1] = { fromMs = entry.downAt, toMs = start }
        end
        entry.downAt, entry.awayAt = nil, start
    elseif not want and entry.awayAt then
        entry.awayMs, entry.awayAt = entry.awayMs + math.max(now - entry.awayAt, 0), nil
        if not entry.since and not entry.dead then entry.downAt = now end
    end
end

local function Because(entry, reason, is, now, from, minDrop)
    if (entry.why[reason] == true) == is then return end
    entry.why[reason] = is or nil
    Recalc(entry, now, from, minDrop)
end

local function FightUp(unitId, name)
    local entry = FightMob(unitId, name)
    local now = Now()
    entry.dead, entry.deadMs = nil, nil   -- a mob can look dead when it only left for a while
    if entry.downAt and now - entry.downAt >= DROP_MIN_MS then
        entry.drops[#entry.drops + 1] = { fromMs = entry.downAt, toMs = now }
    end
    entry.downAt = nil
    entry.since = entry.since or now
    entry.why.held = nil
    Recalc(entry, now)
end

local function FightDown(unitId, now)
    local entry = fight.mobs[unitId]
    if not entry or not entry.since then return end
    entry.upMs, entry.since, entry.downAt = entry.upMs + now - entry.since, nil, now
    Recalc(entry, now)
end

-- fn(unitId, mob) for each of your taunts that still runs.
local function EachRunning(now, fn)
    for unitId, mob in pairs(mobs) do
        if mob.mine and mob.endMs > now and not mob.lostAt and not mob.fadedAt then fn(unitId, mob) end
    end
end

-- A taunt can reach us a moment before the game says you are in combat, so it starts the summary too. When a boss
-- joined your trash, the taunts that still run count in its fight from the start.
NewFightIfOver = function()
    if not fightOver or bossDown then return end
    local now = Now()
    fight = { startMs = FR.StartMs() or now, endMs = nil, taunts = 0, misses = 0, mobs = {} }
    fightOver = false
    EachRunning(now, function(unitId, mob)
        fight.taunts = fight.taunts + 1
        FightUp(unitId, mob.name)
    end)
end

-- From your first taunt on a mob until it died (or the fight ended), less the paused time.
function Ta.Span(entry, stop)
    local finish = entry.deadMs or stop
    local away = entry.awayMs + (entry.awayAt and math.max(finish - entry.awayAt, 0) or 0)
    return math.max(finish - entry.firstMs - away, 0)
end

-- Bosses that leave the fight for a phase: nobody can hurt a boss that is away, so its health stands still.
local awayRunning = false
local function OnBossHit(_, isError, _, _, _, _, _, _, _, _, _, _, _, sourceUnitId)
    local entry = not isError and fight.mobs[sourceUnitId]
    if not entry or not entry.boss then return end
    entry.hitAt = Now()
    Because(entry, "away", false, entry.hitAt)
end

local function BossTick(entry, now)
    local tag = FR.BossNamed(entry.name)
    local hp = -1   -- off the bar: stands still
    if tag then hp = GetUnitPower(tag, POWERTYPE_HEALTH) end
    local hitSince = entry.hitAt and entry.hitAt > entry.hpAt
    if hp ~= entry.hp then
        entry.hp, entry.hpAt = hp, now
        Because(entry, "away", false, now)
    elseif not entry.since and now - entry.hpAt >= AWAY_AFTER_MS and not hitSince then
        Because(entry, "away", true, now, entry.hpAt, AWAY_GRACE_MS)
    end
    -- Your own taunt is down here, so a taunt found on the boss is another tank's.
    if tag and not entry.since then Because(entry, "held", FR.Find(tag, known) ~= nil, now) end
end

local AwayLoop = FR.Every(1000, function()
    local now = Now()
    for _, entry in pairs(fight.mobs) do
        if entry.boss and not entry.dead then BossTick(entry, now) end
    end
end)

local function StopAway()
    if not awayRunning then return end
    awayRunning = false
    AwayLoop(false)
    FR.Off(NAME .. "Away", "hitOnPlayer")
end

StartAway = function()
    if awayRunning then return end
    awayRunning = true
    AwayLoop(true)
    FR.On(NAME .. "Away", "hitOnPlayer", OnBossHit)
end

-- Time you are dead comes off too.
local function OnDeath(tag, isDead)
    if tag ~= "player" then return end
    playerDead = isDead
    if fightOver then return end
    local now = Now()
    for _, entry in pairs(fight.mobs) do Because(entry, "dead", isDead, now) end
end

-- The rows: what is on each mob now
-- How big a mob is, read while it is under the crosshair or in the boss bar. Unknown is 0.
local function Difficulty(name)
    if FR.BossNamed(name) then return MONSTER_DIFFICULTY_DEADLY end
    if DoesUnitExist("reticleover") and Clean(GetUnitName("reticleover")) == name then
        return GetUnitDifficulty("reticleover")
    end
    return 0
end

local function Mob(unitId, unitName)
    local mob = mobs[unitId]
    if not mob then
        mob = { name = Clean(unitName), stacks = 0, immuneEnd = 0, difficulty = 0, endMs = 0, lenMs = 0 }
        mobs[unitId] = mob
        Loop(true)   -- the clock runs only while there is a mob
    end
    if mob.difficulty == 0 then mob.difficulty = Difficulty(mob.name) end
    return mob
end

-- "Taunt didn't land": the game does not say so. A skill that twice hit a mob the moment your taunt landed
-- is a taunt skill; when it later hits a mob and no taunt follows, the taunt did not land.
local pressed = {}            -- skill name -> ability id on the bar when you pressed it
local tauntSkill = {}         -- skill name -> how often its hit came with your taunt
local hitSkill, hitAt = {}, {}   -- unitId -> the last pressed skill that hit it, and when

local function LearnSkill(unitId, now)
    local skill = hitSkill[unitId]
    if not skill or now - hitAt[unitId] > LEARN_MS then return end
    tauntSkill[skill], hitSkill[unitId] = (tauntSkill[skill] or 0) + 1, nil
    local id = pressed[skill]
    if tauntSkill[skill] >= 2 and id ~= 0 then Saved().skills[id] = true end
end

local function TauntEnded(unitId, now)
    local mob = mobs[unitId]
    if mob and not mob.lostAt and not mob.fadedAt then
        if IsUnitInCombat("player") then
            mob.fadedAt = now
        else
            mobs[unitId] = nil   -- out of combat nothing was lost: the row just goes
        end
    end
    FightDown(unitId, now)
end

local function OnTaunt(_, changeType, _, _, _, beginTime, endTime, _, _, _, _, _, _, unitName, unitId)
    local now = Now()
    if changeType == EFFECT_RESULT_FADED then return TauntEnded(unitId, now) end
    NewFightIfOver()
    local mob = Mob(unitId, unitName)
    mob.endMs, mob.lenMs = endTime * 1000, (endTime - beginTime) * 1000
    mob.lostAt, mob.fadedAt, mob.warned, mob.notice, mob.tryAt = nil, nil, nil, nil, nil
    mob.mine, mob.tauntAt = true, now
    LearnSkill(unitId, now)
    if bossDown then return end
    -- One taunt shows up as two effects (both ids), so it counts once per mob within a second.
    if changeType == EFFECT_RESULT_GAINED and not (mob.countedAt and now - mob.countedAt < 1000) then
        fight.taunts, mob.countedAt = fight.taunts + 1, now
    end
    FightUp(unitId, mob.name)
end

-- The taunt counter going up while your taunt is still on means that someone else taunted the mob.
local function OnCounter(_, changeType, _, _, _, _, _, stackCount, _, _, _, _, _, _, unitId)
    local mob = mobs[unitId]
    if not mob then return end
    if changeType == EFFECT_RESULT_FADED then
        mob.stacks, mob.counterFadedAt = 0, Now()
        return
    end
    if stackCount > mob.stacks then mob.counterUpAt = Now() end
    mob.stacks, mob.counterFadedAt = stackCount, nil
end

-- A row that is only there for a word ("Immune", "No taunt") on a mob you taunted earlier in this fight.
local function NoticeRow(unitId)
    local entry = not fightOver and fight.mobs[unitId]
    if not entry or entry.dead then return nil end
    local mob = Mob(unitId, entry.name)
    mob.mine, mob.notice = true, true
    return mob
end

local function OnImmune(_, changeType, _, _, _, _, endTime, _, _, _, _, _, _, _, unitId)
    local mob = mobs[unitId]
    local entry = not fightOver and fight.mobs[unitId] or nil
    if changeType == EFFECT_RESULT_FADED then
        if mob then mob.immuneEnd = 0 end
        if entry then Because(entry, "immune", false, Now()) end
        return
    end
    mob = mob or NoticeRow(unitId)
    if mob then mob.immuneEnd = endTime * 1000 end
    if not entry then return end
    -- The game can send the same start twice: counted when it becomes immune.
    if not entry.why.immune then entry.immunes = entry.immunes + 1 end
    Because(entry, "immune", true, Now())
end

-- Another player's taunt. The game doesn't say who cast it.
local function OnOtherTaunt(_, changeType, _, _, _, beginTime, endTime, _, _, _, _, _, _, unitName, unitId, _, sourceType)
    if sourceType == COMBAT_UNIT_TYPE_PLAYER then return end
    local entry = not fightOver and fight.mobs[unitId] or nil
    local now, mob = Now(), mobs[unitId]
    if changeType == EFFECT_RESULT_FADED then
        -- A taunt that is renewed ends and starts in the same moment: that is not an end.
        if mob and mob.otherAt ~= now then mob.otherEnd = nil end
        if entry and entry.otherAt ~= now then Because(entry, "held", false, now) end
        return
    end
    if IsUnitInCombat("player") then
        mob = Mob(unitId, unitName)
        mob.otherEnd, mob.otherLen = endTime * 1000, (endTime - beginTime) * 1000
    end
    if mob then mob.otherAt = now end
    if entry then
        entry.otherAt = now
        Because(entry, "held", true, now)
    end
end

local function OnSlot(slot)
    if slot < L.FIRST_SKILL_SLOT then return end
    local name = Clean(GetSlotName(slot))
    if name ~= "" then pressed[name] = GetSlotBoundId(slot) end
end

local function OnMyHit(result, isError, abilityName, _, _, _, _, _, _, _, _, _, _, _, targetUnitId)
    if isError or (result ~= ACTION_RESULT_DAMAGE and result ~= ACTION_RESULT_CRITICAL_DAMAGE) then return end
    local name = Clean(abilityName)
    if not pressed[name] then return end
    local now = Now()
    if (tauntSkill[name] or 0) >= 2 then
        local mob = mobs[targetUnitId] or NoticeRow(targetUnitId)
        if not mob then return end
        -- The taunt can reach us just before the hit.
        if not (mob.tauntAt and now - mob.tauntAt <= LEARN_MS) then mob.tryAt = now end
    end
    hitSkill[targetUnitId], hitAt[targetUnitId] = name, now
end

local function Died(unitId, at)
    local entry = fight.mobs[unitId]
    if entry then entry.dead, entry.deadMs = true, entry.deadMs or math.min(at, fight.endMs or at) end
end

local function OnDied(_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, targetUnitId)
    mobs[targetUnitId] = nil
    FightDown(targetUnitId, Now())
    Died(targetUnitId, Now())
end

local function CloseFight(at)
    if fightOver then return end
    for unitId in pairs(fight.mobs) do FightDown(unitId, at) end
    fight.endMs, fightOver = at, true
    StopAway()
end

local function OnFight(what, _, leftAt, goesOn)
    bossDown = false
    if what == "start" then return NewFightIfOver() end
    if not goesOn then mobs, hitSkill, hitAt = {}, {}, {} end
    CloseFight(leftAt)
end

-- The last boss died, or one came back: then the same summary goes on with the taunts that run.
local function OnBreak(out, now, byBoss)
    if not byBoss then return end
    if out then
        CloseFight(now)
        bossDown = true
    elseif bossDown then
        bossDown, fightOver, fight.endMs = false, false, nil
        EachRunning(now, function(unitId, mob) FightUp(unitId, mob.name) end)
        for _, entry in pairs(fight.mobs) do
            if entry.boss then StartAway() end
        end
    end
end

-- Every step: which ended taunts were lost, and which rows have nothing left to say
local function LooksDead(mob)
    local tag = FR.BossNamed(mob.name)
    if tag then return IsUnitDead(tag) or GetUnitPower(tag, POWERTYPE_HEALTH) <= 0 end
    return DoesUnitExist("reticleover") and Clean(GetUnitName("reticleover")) == mob.name and IsUnitDead("reticleover")
end

local function Near(at, other) return at ~= nil and math.abs(at - other) <= DEATH_WAIT end

-- A taunt that ended counts as lost only when the mob did not die right after.
local function ResolveFaded(unitId, mob, now)
    if not (mob.fadedAt and now - mob.fadedAt > DEATH_WAIT) then return end
    local fadedAt, entry, looksDead = mob.fadedAt, fight.mobs[unitId], LooksDead(mob)
    local byEvent, byCounter = Near(mob.otherAt, fadedAt), Near(mob.counterUpAt, fadedAt)
    local taken, immune = byEvent or byCounter, mob.immuneEnd > now
    -- An ordinary mob whose taunt ended well before it would run out, not taken by another tank, is gone:
    -- some mobs vanish with no death event.
    local gone = entry ~= nil and not entry.boss and not taken and mob.endMs - fadedAt > DEATH_WAIT
    local dead = looksDead or (not immune and (Near(mob.counterFadedAt, fadedAt) or gone))
    if debug then
        -- check-ok decimal-marks: a line for the test log
        debug(string.format("Taunt ended on %s: %.1f s before it would run out, looks dead %s -> %s", mob.name,
            math.max(mob.endMs - fadedAt, 0) / 1000, tostring(looksDead), dead and "died, removed" or "Lost"))
    end
    mob.fadedAt = nil
    if dead then
        mobs[unitId] = nil
        -- A boss died only when the game says so: the guess also fires when it leaves for a phase.
        if entry and (looksDead or not entry.boss) then Died(unitId, fadedAt) end
        return
    end
    mob.lostAt, mob.stolen = now, taken
    if not entry or bossDown or byEvent or immune then return end
    if byCounter then return Because(entry, "held", true, now, math.max(mob.counterUpAt, fadedAt)) end
    entry.losses = entry.losses + 1
end

-- A taunt skill of yours hit it a moment ago: did your taunt follow?
local function CheckLanded(unitId, mob, now)
    if not (mob.tryAt and now - mob.tryAt > LAND_WAIT) then return end
    if not (mob.tauntAt and mob.tauntAt >= mob.tryAt - LEARN_MS) then
        mob.noTauntAt = now
        local entry = not fightOver and fight.mobs[unitId]
        if entry then entry.misses, fight.misses = entry.misses + 1, fight.misses + 1 end
    end
    mob.tryAt = nil
end

local function Expire(unitId, mob, now)
    local theirs = mob.otherEnd ~= nil and mob.otherEnd > now
    local says = mob.immuneEnd > now or mob.tryAt ~= nil or (mob.noTauntAt ~= nil and now - mob.noTauntAt <= LOST_SHOW)
    if mob.mine and mob.lostAt and now - mob.lostAt > LOST_SHOW and not says then
        -- Another tank holds it now: the row stays as theirs.
        mob.mine, mob.lostAt, mob.stolen, mob.notice = nil, nil, nil, nil
        if not theirs then mobs[unitId] = nil end
    elseif not says and ((not mob.mine and not theirs) or mob.notice) then
        mobs[unitId] = nil
    end
end

local steps = {}
-- fn(mobs, now) runs with every step while a mob is there (sounds).
function Ta.OnStep(fn) steps[#steps + 1] = fn end

local function Step()
    local now = Now()
    for unitId, mob in pairs(mobs) do
        ResolveFaded(unitId, mob, now)
        CheckLanded(unitId, mob, now)
        if mobs[unitId] then Expire(unitId, mob, now) end
    end
    for _, fn in ipairs(steps) do fn(mobs, now) end
    if next(mobs) == nil then Loop(false) end
end
Loop = FR.Every(TICK, Step)

-- What the boxes and the tank page read
local function Urgent(a, b)
    if (a.mine == true) ~= (b.mine == true) then return a.mine == true end
    if (a.lostAt ~= nil) ~= (b.lostAt ~= nil) then return a.lostAt ~= nil end
    return a.endMs < b.endMs
end

function Ta.Big(mob) return mob.difficulty >= MONSTER_DIFFICULTY_HARD end

-- The rows, most urgent first: dropped taunts, least time left, then the mobs other tanks hold.
function Ta.Mobs(onlyBig, others)
    local list = {}
    for _, mob in pairs(mobs) do
        if (mob.mine or others) and (not onlyBig or Ta.Big(mob)) then list[#list + 1] = mob end
    end
    table.sort(list, Urgent)
    return list
end

-- How many of your mobs an area taunt would take now, and the seconds until the next one is ready.
function Ta.AreaReady(now)
    local ready, nextMs = 0, nil
    for _, mob in pairs(mobs) do
        if mob.mine and mob.immuneEnd <= now then
            local wait = mob.endMs - now - WARN_AT
            if mob.lostAt or mob.fadedAt or wait <= 0 then
                ready = ready + 1
            else
                nextMs = math.min(nextMs or wait, wait)
            end
        end
    end
    return ready, nextMs and nextMs / 1000 or nil
end

-- The current (or last) fight's summary, and whether it still goes on.
function Ta.Fight() return fight, not fightOver end

-- Share of the time you held the mobs you taunted; nil before the first taunt.
function Ta.Uptime(f, now)
    local up, span = 0, 0
    for _, entry in pairs(f.mobs) do
        up = up + entry.upMs + (entry.since and (now - entry.since) or 0)
        span = span + Ta.Span(entry, f.endMs or now)
    end
    return span > 0 and zo_clamp(up / span, 0, 1) or nil
end

-- When your first taunt of the fight landed (ms), or nil.
function Ta.First(f)
    local first
    for _, entry in pairs(f.mobs) do first = math.min(first or entry.firstMs, entry.firstMs) end
    return first
end

-- Every time your taunt dropped, oldest first: { name, fromMs, toMs, open }. open = it never came back. A
-- drop as the mob dies or in the last seconds of the fight is left out.
function Ta.Drops(f, now)
    local list = {}
    for _, entry in pairs(f.mobs) do
        for _, drop in ipairs(entry.drops) do list[#list + 1] = { name = entry.name, fromMs = drop.fromMs, toMs = drop.toMs } end
        local finish = entry.deadMs or f.endMs or now
        if entry.downAt and not entry.since and finish - entry.downAt >= DROP_END_MS then
            list[#list + 1] = { name = entry.name, fromMs = entry.downAt, toMs = finish, open = true }
        end
    end
    table.sort(list, function(a, b) return a.fromMs < b.fromMs end)
    return list
end

-- Is a taunt skill you used before on either bar? nil while no taunt skill has been learned yet.
function Ta.Slotted()
    local skills = Saved().skills
    if next(skills) == nil then return nil end
    for _, bar in ipairs(L.Loadout.BARS) do
        for slot = L.FIRST_SKILL_SLOT, L.ULT_SLOT - 1 do
            if skills[GetSlotBoundId(slot, bar)] then return true end
        end
    end
    return false
end

-- Is the enemy under the crosshair in a fight with anyone, and taunted by nobody?
local TAUNT_NAME
function Ta.TargetFree()
    local unit = "reticleover"
    if not DoesUnitExist(unit) or IsUnitDead(unit) or IsUnitPlayer(unit) or GetUnitReaction(unit) ~= UNIT_REACTION_HOSTILE then
        return false
    end
    local health, max = GetUnitPower(unit, POWERTYPE_HEALTH)
    if not IsUnitInCombat(unit) and not (max > 0 and health < max) then return false end
    TAUNT_NAME = TAUNT_NAME or zo_strformat(SI_ABILITY_NAME, GetAbilityName(ON_MOB))
    for _, e in ipairs(FR.Buffs(unit)) do
        local taunted = e.abilityType == ABILITY_TYPE_SETTARGET or known[e.id] or e.name == TAUNT_NAME
        if taunted or e.id == IMMUNE_ID then return false end
    end
    return true
end

-- /ftank tauntdebug: a line each time one of your taunts ends. Returns whether it is on.
function Ta.Debug(Print)
    debug = not debug and Print or nil
    return debug ~= nil
end

-- Listening
local function On(name, fn, ...)
    EVENT_MANAGER:RegisterForEvent(NAME .. name, EVENT_EFFECT_CHANGED, fn)
    EVENT_MANAGER:AddFilterForEvent(NAME .. name, EVENT_EFFECT_CHANGED, ...)
end

local function ListenTaunt(id)
    On("Taunt" .. id, OnTaunt, REGISTER_FILTER_ABILITY_ID, id, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    if id ~= ON_TANK then On("Other" .. id, OnOtherTaunt, REGISTER_FILTER_ABILITY_ID, id) end
end

-- An effect of yours that the game marks as a taunt, with an id not known yet: learn it.
local PLAYER_TAGS = { player = true, group = true, companion = true }
local function OnFind(event, changeType, slot, effectName, unitTag, beginTime, endTime, stacks, icon, buffType,
        effectType, abilityType, statusType, unitName, unitId, abilityId, sourceType)
    if abilityType ~= ABILITY_TYPE_SETTARGET or known[abilityId] or abilityId == COUNTER_ID or abilityId == IMMUNE_ID then
        return
    end
    if PLAYER_TAGS[string.match(unitTag, "^%a+") or ""] then return end
    known[abilityId], learned[#learned + 1], Saved().ids[abilityId] = true, abilityId, true
    ListenTaunt(abilityId)
    if debug then
        debug(string.format("New taunt effect learned: %s (id %d) on %s", Clean(effectName), abilityId, Clean(unitName)))
    end
    OnTaunt(event, changeType, slot, effectName, unitTag, beginTime, endTime, stacks, icon, buffType, effectType, abilityType,
        statusType, unitName, unitId, abilityId, sourceType)
end

local FEEDS = { slotUsed = OnSlot, playerDamage = OnMyHit, fight = OnFight, fightBreak = OnBreak, death = OnDeath }
local DEATHS = { Died = ACTION_RESULT_DIED, DiedXP = ACTION_RESULT_DIED_XP, Killed = ACTION_RESULT_KILLING_BLOW }

local function Stop()
    for _, id in ipairs({ ON_MOB, ON_TANK, unpack(learned) }) do
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Taunt" .. id, EVENT_EFFECT_CHANGED)
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Other" .. id, EVENT_EFFECT_CHANGED)
    end
    for _, name in ipairs({ "Find", "Counter", "Immune" }) do EVENT_MANAGER:UnregisterForEvent(NAME .. name, EVENT_EFFECT_CHANGED) end
    for name in pairs(DEATHS) do EVENT_MANAGER:UnregisterForEvent(NAME .. name, EVENT_COMBAT_EVENT) end
    for feed in pairs(FEEDS) do FR.Off(NAME, feed) end
    StopAway()
    mobs = {}
    Loop(false)
end

local function Start()
    for id in pairs(Saved().ids) do
        if not known[id] then known[id], learned[#learned + 1] = true, id end
    end
    for _, id in ipairs({ ON_MOB, ON_TANK, unpack(learned) }) do ListenTaunt(id) end
    On("Find", OnFind, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    On("Counter", OnCounter, REGISTER_FILTER_ABILITY_ID, COUNTER_ID)
    On("Immune", OnImmune, REGISTER_FILTER_ABILITY_ID, IMMUNE_ID)
    for name, result in pairs(DEATHS) do
        EVENT_MANAGER:RegisterForEvent(NAME .. name, EVENT_COMBAT_EVENT, OnDied)
        EVENT_MANAGER:AddFilterForEvent(NAME .. name, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result)
    end
    playerDead = IsUnitDead("player")
    for feed, fn in pairs(FEEDS) do FR.On(NAME, feed, fn) end
end

N.OnWants(function()
    local want = N.Wants("taunts")
    if want == running then return end
    running = want
    if want then Start() else Stop() end
end)
