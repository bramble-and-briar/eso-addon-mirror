-- Fury's Quality of Life - Run Scorecard. Our own code. A run is your time in one instance (dungeon,
-- trial, arena, Infinite Archive, any instance but a house or a battleground). It ends when you leave,
-- when a trial is complete, or when a Group Finder activity is complete.

local QOL = FurysQualityOfLife
QOL.runInner = {}   -- what the two Run Scorecard files share
local I = QOL.runInner
local NAME = QOL.name .. "RunSum"
local SETTLE_MS = 3000   -- the last shared numbers of a fight arrive up to about 2 s after it
local RESUME_S = 600     -- back in the same instance within 10 minutes: the same run
local MIN_FIGHT_MS = 1000
local BOSS_TAGS = 12

local DAMAGE = {
    [ACTION_RESULT_DAMAGE] = true,
    [ACTION_RESULT_CRITICAL_DAMAGE] = true,
    [ACTION_RESULT_DOT_TICK] = true,
    [ACTION_RESULT_DOT_TICK_CRITICAL] = true,
    [ACTION_RESULT_BLOCKED_DAMAGE] = true,
    [ACTION_RESULT_DAMAGE_SHIELDED] = true,
}
local CRIT = {
    [ACTION_RESULT_CRITICAL_DAMAGE] = true,
    [ACTION_RESULT_DOT_TICK_CRITICAL] = true,
}
local FRIENDLY = {
    [COMBAT_UNIT_TYPE_PLAYER] = true,
    [COMBAT_UNIT_TYPE_PLAYER_PET] = true,
    [COMBAT_UNIT_TYPE_GROUP] = true,
}

-- I.S: QOL.SV(). I.run: the run in progress (the same table as S.runNow)
-- I.fight: the fight in progress (memory only)
-- I.lgcs: our LibGroupCombatStats handle, made at the first run
local runListening, fightListening = false, false

local function Now() return GetGameTimeMilliseconds() end

local function MyKey() return GetDisplayName() end

-- A group member's key: their @account, else their character name.
local function KeyOf(unitTag)
    if unitTag == "player" or AreUnitsEqual(unitTag, "player") then return MyKey() end
    local display = GetUnitDisplayName(unitTag)
    if display ~= "" then return display end
    return zo_strformat(SI_UNIT_NAME, GetUnitName(unitTag))
end

local function InInstance()
    if GetCurrentZoneHouseId() ~= 0 or IsActiveWorldBattleground() then return false end
    return IsUnitInDungeon("player") or IsPlayerInRaid() or IsInstanceEndlessDungeon()
end

local function ZoneId()
    return GetZoneId(GetUnitZoneIndex("player"))
end

local function Person(key)
    local p = I.run.people[key]
    if not p then
        p = { dpsW = 0, ms = 0, hpsW = 0, hpsMs = 0 }
        I.run.people[key] = p
    end
    return p
end

-- Bosses
local function CheckBosses()
    if not I.fight then return end
    for i = 1, BOSS_TAGS do
        local tag = "boss" .. i
        -- a boss already killed (its bar can stay up) is not part of the next fight
        if DoesUnitExist(tag) and not IsUnitDead(tag) and GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH) > 0 then
            local raw = GetUnitName(tag)
            if raw ~= "" and not I.fight.bossRaw[raw] then
                local name = zo_strformat(SI_UNIT_NAME, raw)
                I.fight.bossRaw[raw] = true
                I.fight.bossName[name] = true
                I.fight.bossNames[#I.fight.bossNames + 1] = name
                local _, max = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
                I.fight.bossMax = I.fight.bossMax + max
                I.fight.isBoss = {}   -- names seen before may be this boss's
            end
        end
    end
end

-- Is a combat event's target one of this fight's bosses? Each name is looked up once a fight.
local function IsBoss(targetName)
    local known = I.fight.isBoss[targetName]
    if known == nil then
        known = I.fight.bossRaw[targetName] == true or I.fight.bossName[zo_strformat(SI_UNIT_NAME, targetName)] == true
        I.fight.isBoss[targetName] = known
    end
    return known
end

-- Lowest boss health this fight, in percent (a wipe shows what was left).
local function OnBossHealth(_, unitTag, _, _, value, max)
    if not I.fight or max <= 0 then return end
    local pct = zo_floor(value * 100 / max)
    if pct < I.fight.bossLow then I.fight.bossLow = pct end
end

-- A boss bar still up with its boss dead (a kill when the death message didn't reach us).
local function AnyBossDead()
    for i = 1, BOSS_TAGS do
        local tag = "boss" .. i
        if DoesUnitExist(tag) and IsUnitDead(tag) then return true end
    end
    return false
end

local function AnyBossAlive()
    for i = 1, BOSS_TAGS do
        local tag = "boss" .. i
        if DoesUnitExist(tag) and not IsUnitDead(tag) then
            local health = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
            if health > 0 then return true end
        end
    end
    return false
end

-- Your own numbers (combat events, only while a fight is on)
local function OnOutgoing(_, result, _, abilityName, _, _, _, _, targetName, targetType, hitValue)
    if not I.fight or hitValue <= 0 or FRIENDLY[targetType] then return end
    local me = I.run.me
    me.dmg = me.dmg + hitValue
    me.hits = me.hits + 1
    if CRIT[result] then me.crits = me.crits + 1 end
    if hitValue > me.big then
        me.big = hitValue
        me.bigName = abilityName
    end
    I.fight.myDmg = I.fight.myDmg + hitValue
    if I.fight.bossNames[1] and IsBoss(targetName) then I.fight.myBossDmg = I.fight.myBossDmg + hitValue end
end

local function OnIncoming(_, result, _, _, _, _, _, sourceType, _, _, hitValue)
    if not I.fight or FRIENDLY[sourceType] then return end
    local me = I.run.me
    me.taken = me.taken + hitValue
    me.takenHits = me.takenHits + 1
    if result == ACTION_RESULT_BLOCKED_DAMAGE then me.blocked = me.blocked + 1 end
end

-- Kills, deaths, experience (for the whole run)
-- The game can tell about one death twice (DIED and DIED_XP): the same monster counts once.
local SAME_DEATH_MS = 1000
local diedAt = {}   -- unit id = when it died, emptied at each fight

local function IsNewDeath(unitId)
    if unitId == 0 then return true end   -- not told which one
    local now, before = Now(), diedAt[unitId]
    diedAt[unitId] = now
    return not before or now - before >= SAME_DEATH_MS
end

local function OnKill(_, _, _, _, _, _, _, sourceType, targetName, targetType, _, _, _, _, _, targetUnitId)
    if FRIENDLY[targetType] then return end
    -- the game's own death message for a boss: the only sure sign of a kill (bosses like
    -- Varaine Pellingare vanish for a phase, which must not count as dead)
    if I.fight and I.fight.bossNames[1] and IsBoss(targetName) then I.fight.bossDied = true end
    -- Monsters have the type NONE; players, pets and companions have others.
    -- A run begun before this count existed has no died.
    if I.run.died and targetType == COMBAT_UNIT_TYPE_NONE and IsNewDeath(targetUnitId) then
        I.run.died = I.run.died + 1
    end
    -- who else made a kill is never named, so only yours are kept by name
    if sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET then
        local key = MyKey()
        I.run.kills[key] = (I.run.kills[key] or 0) + 1
    end
end

-- Everyone in the group dead at once (offline members don't count): a wipe.
local function AllDead()
    if not IsUnitGrouped("player") then return IsUnitDead("player") end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and IsUnitOnline(tag) and not IsUnitDead(tag) then return false end
    end
    return true
end

local deadSince
local function OnDeathState(_, unitTag, isDead)
    if not I.run then return end
    if IsGroupCompanionUnitTag(unitTag) then return end   -- a companion's death is no player death
    local grouped = IsUnitGrouped("player")
    -- each death once: "player" alone, "groupN" in a group
    if grouped == (unitTag == "player") then
        return
    end
    local key = KeyOf(unitTag)
    local mine = key == MyKey()
    if isDead then
        I.run.deaths[key] = (I.run.deaths[key] or 0) + 1
        local where = (I.fight and I.fight.bossNames[1]) and table.concat(I.fight.bossNames, " & ") or ""
        I.run.deathAt[key] = I.run.deathAt[key] or {}
        I.run.deathAt[key][where] = (I.run.deathAt[key][where] or 0) + 1
        if I.fight then
            I.fight.deaths[key] = (I.fight.deaths[key] or 0) + 1
            if AllDead() then I.fight.wiped = true end
        end
        if mine then deadSince = Now() end
    elseif mine and deadSince then
        I.run.me.deadMs = I.run.me.deadMs + (Now() - deadSince)
        deadSince = nil
    end
end

local function OnExperience(_, _, _, previous, current)
    if I.run and current > previous then I.run.xp = I.run.xp + (current - previous) end
end

local function OnChampionPoint(_, delta)
    if I.run and delta > 0 then I.run.cp = I.run.cp + delta end
end

-- Shared damage and healing (LibGroupCombatStats)
local function OnDps(unitTag, data)
    if not I.fight or not unitTag or not data or data.dmgType == LibGroupCombatStats.DAMAGE_UNKNOWN then
        return
    end
    local key = KeyOf(unitTag)
    local entry = { dps = data.dps * 1000 }
    if data.dmgType == LibGroupCombatStats.DAMAGE_BOSS then entry.bossDps = data.dmg * 100 end
    I.fight.dps[key] = entry
    I.run.sharing[key] = true
end

local function OnHps(unitTag, data)
    if not I.fight or not unitTag or not data or data.hps <= 0 then return end
    I.fight.hps[KeyOf(unitTag)] = data.hps * 1000
end

local function ListenShared(on)
    if not LibGroupCombatStats then return end
    if on then
        -- registered once (the library refuses a second time under the same name)
        I.lgcs = I.lgcs or LibGroupCombatStats.RegisterAddon(QOL.name .. "RunSummary", { "DPS", "HPS" })
        if not I.lgcs then return end
        I.lgcs:RegisterForEvent(LibGroupCombatStats.EVENT_GROUP_DPS_UPDATE, OnDps)
        I.lgcs:RegisterForEvent(LibGroupCombatStats.EVENT_PLAYER_DPS_UPDATE, OnDps)
        I.lgcs:RegisterForEvent(LibGroupCombatStats.EVENT_GROUP_HPS_UPDATE, OnHps)
        I.lgcs:RegisterForEvent(LibGroupCombatStats.EVENT_PLAYER_HPS_UPDATE, OnHps)
    elseif I.lgcs then
        I.lgcs:UnregisterForEvent(LibGroupCombatStats.EVENT_GROUP_DPS_UPDATE, OnDps)
        I.lgcs:UnregisterForEvent(LibGroupCombatStats.EVENT_PLAYER_DPS_UPDATE, OnDps)
        I.lgcs:UnregisterForEvent(LibGroupCombatStats.EVENT_GROUP_HPS_UPDATE, OnHps)
        I.lgcs:UnregisterForEvent(LibGroupCombatStats.EVENT_PLAYER_HPS_UPDATE, OnHps)
    end
end

-- Fights
local function ListenFight(on)
    if on == fightListening then return end
    fightListening = on
    -- One registration per damage result, so the game filters by result
    -- (REGISTER_FILTER_COMBAT_RESULT) instead of our Lua looking at every combat event.
    local boss = NAME .. "BossHp"
    for result in pairs(DAMAGE) do
        local out, pet, inc = NAME .. "Out" .. result, NAME .. "Pet" .. result, NAME .. "In" .. result
        if on then
            EVENT_MANAGER:RegisterForEvent(out, EVENT_COMBAT_EVENT, OnOutgoing)
            EVENT_MANAGER:AddFilterForEvent(out, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result,
                REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
            EVENT_MANAGER:RegisterForEvent(pet, EVENT_COMBAT_EVENT, OnOutgoing)
            EVENT_MANAGER:AddFilterForEvent(pet, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result,
                REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_PET, REGISTER_FILTER_IS_ERROR, false)
            EVENT_MANAGER:RegisterForEvent(inc, EVENT_COMBAT_EVENT, OnIncoming)
            EVENT_MANAGER:AddFilterForEvent(inc, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result,
                REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
        else
            EVENT_MANAGER:UnregisterForEvent(out, EVENT_COMBAT_EVENT)
            EVENT_MANAGER:UnregisterForEvent(pet, EVENT_COMBAT_EVENT)
            EVENT_MANAGER:UnregisterForEvent(inc, EVENT_COMBAT_EVENT)
        end
    end
    if on then
        EVENT_MANAGER:RegisterForEvent(boss, EVENT_POWER_UPDATE, OnBossHealth)
        EVENT_MANAGER:AddFilterForEvent(boss, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss", REGISTER_FILTER_POWER_TYPE,
            COMBAT_MECHANIC_FLAGS_HEALTH)
    else
        EVENT_MANAGER:UnregisterForEvent(boss, EVENT_POWER_UPDATE)
    end
end

-- Who is in the group: kept on the run so "not sharing" can name them.
-- Asked again at every fight: someone can be missing at the join.
local function NoteMembers()
    if not I.run then return end
    I.run.members = I.run.members or {}
    if IsUnitGrouped("player") then
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and DoesUnitExist(tag) then I.run.members[KeyOf(tag)] = true end
        end
    else
        I.run.members[MyKey()] = true
    end
end

local function StartFight()
    diedAt = {}
    I.fight = { start = Now(), dps = {}, hps = {}, deaths = {}, bossRaw = {}, bossName = {}, bossNames = {},
              isBoss = {}, bossMax = 0, bossLow = 100, myDmg = 0, myBossDmg = 0 }
    CheckBosses()
    NoteMembers()
    ListenFight(true)
end

-- Adds the fight to the run. Called once the last shared numbers had time to arrive.
local function CloseFight()
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Settle")
    local f = I.fight
    I.fight = nil
    ListenFight(false)
    if not f or not I.run then return end
    local ms = (f.ended or Now()) - f.start
    if ms < MIN_FIGHT_MS then return end
    I.run.fightMs = I.run.fightMs + ms
    I.run.lastSeen = GetTimeStamp()
    -- your own damage when your meter doesn't share it
    local me = MyKey()
    if not f.dps[me] and f.myDmg > 0 then f.dps[me] = { dps = f.myDmg * 1000 / ms, own = true } end
    for key, entry in pairs(f.dps) do
        local p = Person(key)
        p.dpsW = p.dpsW + entry.dps * ms
        p.ms = p.ms + ms
    end
    for key, hps in pairs(f.hps) do
        local p = Person(key)
        p.hpsW = p.hpsW + hps * ms
        p.hpsMs = p.hpsMs + ms
    end
    if not f.bossNames[1] then return end
    -- decided now, not when combat dropped: the death message can come a moment later
    local killed = f.bossDied or (AnyBossDead() and not AnyBossAlive())
    local name = table.concat(f.bossNames, " & ")
    local last = I.run.bosses[#I.run.bosses]
    if last and last.name == name and not last.killed and not last.wiped then
        -- a boss fight doesn't stop until everyone is dead. Combat dropping (a pull from range, a boss
        -- vanishing for a phase) or some deaths without a wipe: the same attempt goes on
        last.pms = last.pms or {}
        for key in pairs(last.people) do last.pms[key] = last.pms[key] or last.ms end
        for key, entry in pairs(f.dps) do
            local before, beforeMs = last.people[key] or 0, last.pms[key] or 0
            last.people[key] = zo_round((before * beforeMs + (entry.bossDps or entry.dps) * ms) / (beforeMs + ms))
            last.pms[key] = beforeMs + ms
        end
        for key, n in pairs(f.deaths) do last.deaths[key] = (last.deaths[key] or 0) + n end
        last.ms = last.ms + ms
        last.at = GetTimeStamp()
        last.killed = killed
        last.wiped = f.wiped
        last.left = zo_min(last.left or 100, f.bossLow)
        last.myBossDmg = (last.myBossDmg or 0) + f.myBossDmg
        last.bossMax = zo_max(last.bossMax or 0, f.bossMax)
        last.share = last.bossMax > 0 and zo_min(100, zo_round(last.myBossDmg * 100 / last.bossMax)) or nil
        return
    end
    local attempt = 1
    for _, b in ipairs(I.run.bosses) do
        if b.name == name then attempt = attempt + 1 end
    end
    local people, pms = {}, {}
    for key, entry in pairs(f.dps) do
        people[key] = zo_round(entry.bossDps or entry.dps)
        pms[key] = ms
    end
    I.run.bosses[#I.run.bosses + 1] = {
        name = name, attempt = attempt, ms = ms, killed = killed, wiped = f.wiped, left = f.bossLow,
        at = GetTimeStamp(),   -- when it ended, to find the role toolsets' report of it
        people = people, pms = pms, deaths = f.deaths, myBossDmg = f.myBossDmg, bossMax = f.bossMax,
        share = f.bossMax > 0 and zo_min(100, zo_round(f.myBossDmg * 100 / f.bossMax)) or nil,
    }
end

local function OnCombatState(_, inCombat)
    if not I.run then return end
    if inCombat then
        if I.fight and I.fight.ended then
            -- back in combat before the fight was put away (a short break): the same fight
            EVENT_MANAGER:UnregisterForUpdate(NAME .. "Settle")
            I.fight.ended = nil
        elseif not I.fight then
            StartFight()
        end
        return
    end
    if not I.fight then return end
    I.fight.ended = Now()
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Settle", SETTLE_MS, CloseFight)
end

local function OnBossesChanged()
    if I.fight then CheckBosses() end
end

-- Runs
-- I.ShowRun

local function ListenRun(on)
    if on == runListening then return end
    runListening = on
    local deaths, solo, kills, killsXp = NAME .. "Dead", NAME .. "DeadMe", NAME .. "Kill", NAME .. "KillXp"
    if on then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_BOSSES_CHANGED, OnBossesChanged)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_EXPERIENCE_GAIN, OnExperience)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CHAMPION_POINT_GAINED, OnChampionPoint)
        EVENT_MANAGER:RegisterForEvent(deaths, EVENT_UNIT_DEATH_STATE_CHANGED, OnDeathState)
        EVENT_MANAGER:AddFilterForEvent(deaths, EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
        EVENT_MANAGER:RegisterForEvent(solo, EVENT_UNIT_DEATH_STATE_CHANGED, OnDeathState)
        EVENT_MANAGER:AddFilterForEvent(solo, EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
        -- a monster dying shows as DIED or DIED_XP, whoever killed it
        EVENT_MANAGER:RegisterForEvent(kills, EVENT_COMBAT_EVENT, OnKill)
        EVENT_MANAGER:AddFilterForEvent(kills, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED)
        EVENT_MANAGER:RegisterForEvent(killsXp, EVENT_COMBAT_EVENT, OnKill)
        EVENT_MANAGER:AddFilterForEvent(killsXp, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED_XP)
    else
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_BOSSES_CHANGED)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_EXPERIENCE_GAIN)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_CHAMPION_POINT_GAINED)
        EVENT_MANAGER:UnregisterForEvent(deaths, EVENT_UNIT_DEATH_STATE_CHANGED)
        EVENT_MANAGER:UnregisterForEvent(solo, EVENT_UNIT_DEATH_STATE_CHANGED)
        EVENT_MANAGER:UnregisterForEvent(kills, EVENT_COMBAT_EVENT)
        EVENT_MANAGER:UnregisterForEvent(killsXp, EVENT_COMBAT_EVENT)
    end
    ListenShared(on)
end

local function NewRun()
    local zoneName = zo_strformat(SI_ZONE_NAME, GetPlayerActiveZoneName())
    I.run = {
        zone = zoneName, zoneId = ZoneId(), diff = GetCurrentZoneDungeonDifficulty(),
        started = GetTimeStamp(), lastSeen = GetTimeStamp(), fightMs = 0,
        people = {}, sharing = {}, died = 0, kills = {}, deaths = {}, deathAt = {}, bosses = {},
        me = { dmg = 0, hits = 0, crits = 0, big = 0, bigName = "", taken = 0, takenHits = 0, blocked = 0, deadMs = 0 },
        xp = 0, cp = 0,
    }
    I.S.runNow = I.run
end

-- Puts the run in the kept list (if it had a fight) and shows it when that is the setting.
local function EndRun(totalMs)
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "End")
    if I.fight then
        I.fight.ended = I.fight.ended or Now()
        CloseFight()
    end
    local r = I.run
    I.run = nil
    I.S.runNow = nil
    ListenRun(false)
    deadSince = nil
    if not r or r.fightMs <= 0 then return end
    r.durMs = totalMs or zo_max(0, GetTimeStamp() - r.started) * 1000
    table.insert(I.S.runs, 1, r)
    while #I.S.runs > I.S.runKeep do table.remove(I.S.runs) end
    if I.S.runShow == "end" then I.ShowRun(1) end
end

-- A trial or a Group Finder activity is done: the run ends here (after the last numbers settle).
local function Finish(totalMs)
    if not I.run then return end
    EVENT_MANAGER:RegisterForUpdate(NAME .. "End", SETTLE_MS, function() EndRun(totalMs) end)
end

local function OnTrialComplete(_, _, score, totalTime)
    if not I.run then return end
    I.run.score = score
    I.run.vitality = GetRaidReviveCountersRemaining()
    I.run.vitalityMax = GetCurrentRaidStartingReviveCounters()
    Finish(totalTime)
end

local function OnActivityComplete()
    Finish(nil)
end

local function OnActivated()
    local inside = InInstance()
    if I.run and (not inside or ZoneId() ~= I.run.zoneId) then
        EndRun(nil)
    end
    if not I.run and I.S.runNow then
        -- after a reload or a log out: carry on in the same instance, else put the old run away
        local old = I.S.runNow
        if inside and old.zoneId == ZoneId() and GetTimeStamp() - (old.lastSeen or 0) < RESUME_S then
            I.run = old
        else
            I.run = old
            EndRun(zo_max(0, (old.lastSeen or old.started) - old.started) * 1000)
        end
    end
    if inside and not I.run then NewRun() end
    if I.run then
        I.run.lastSeen = GetTimeStamp()
        ListenRun(true)
        if IsUnitInCombat("player") and not I.fight then StartFight() end
    end
end

I.NAME, I.InInstance, I.ListenFight, I.ListenRun, I.NoteMembers = NAME, InInstance, ListenFight, ListenRun, NoteMembers
I.OnTrialComplete, I.OnActivityComplete, I.OnActivated = OnTrialComplete, OnActivityComplete, OnActivated
