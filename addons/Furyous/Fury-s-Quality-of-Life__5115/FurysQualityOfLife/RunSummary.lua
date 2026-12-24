-- Fury's Quality of Life - Run Scorecard (2026.12.19.11, Albert's ask 2026-12-20, like DDO's
-- end-of-dungeon Experience Report). Our own code.
--
-- A run is your time in one instance (dungeon, trial, arena, Infinite Archive, any instance but a
-- house or a battleground). It ends when you leave, when a trial is complete, or when a Group
-- Finder activity is complete. Then a score card shows (or waits for /fqol lastrun):
--   - completion time, fight time, kills, deaths for each person (and where they died)
--   - damage and healing for each person with their share of the group, averaged over fight time
--   - a section for every boss fight (each wipe its own attempt) with damage per person, your
--     share of the boss's health and the deaths in it
--   - your own numbers, counted by QoL itself: damage done, biggest hit, critical hits, damage
--     taken and hits blocked, time dead, experience
-- Groupmates' damage and healing come from LibGroupCombatStats (optional): each player's own
-- meter shares one number about every 2 seconds, per fight. Players who don't share show
-- "not sharing", and the shares count only the players who share.
-- Off means off: nothing is registered until the switch is turned on, and inside an instance only.
-- The run in progress is kept in saved settings (runNow), so a reload carries on with it.

local QOL = FurysQualityOfLife

local NAME = QOL.name .. "RunSum"
local SCENE = "FurysQualityOfLifeRunSummary"
local SETTLE_MS = 3000   -- the last shared numbers of a fight arrive up to about 2 s after it
local RESUME_S = 600     -- back in the same instance within 10 minutes: the same run
local MIN_FIGHT_MS = 1000
local BOSS_TAGS = 12
local W, H = 900, 680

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

local S                  -- QOL.SV()
local run                -- the run in progress (the same table as S.runNow)
local fight              -- the fight in progress (memory only)
local lgcs               -- our LibGroupCombatStats handle, made at the first run
local runListening, fightListening = false, false
local win
local shownIndex = 1
local copyMode = false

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
    local p = run.people[key]
    if not p then
        p = { dpsW = 0, ms = 0, hpsW = 0, hpsMs = 0 }
        run.people[key] = p
    end
    return p
end

------------------------------------------------------------------------------
-- Bosses
------------------------------------------------------------------------------
local function CheckBosses()
    if not fight then return end
    for i = 1, BOSS_TAGS do
        local tag = "boss" .. i
        -- a boss already killed (its bar can stay up) is not part of the next fight
        if DoesUnitExist(tag) and not IsUnitDead(tag) and GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH) > 0 then
            local raw = GetUnitName(tag)
            if raw ~= "" and not fight.bossRaw[raw] then
                local name = zo_strformat(SI_UNIT_NAME, raw)
                fight.bossRaw[raw] = true
                fight.bossName[name] = true
                fight.bossNames[#fight.bossNames + 1] = name
                local _, max = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
                fight.bossMax = fight.bossMax + max
                fight.isBoss = {}   -- names seen before may be this boss's
            end
        end
    end
end

-- Is a combat event's target one of this fight's bosses? Each name is looked up once a fight.
local function IsBoss(targetName)
    local known = fight.isBoss[targetName]
    if known == nil then
        known = fight.bossRaw[targetName] == true or fight.bossName[zo_strformat(SI_UNIT_NAME, targetName)] == true
        fight.isBoss[targetName] = known
    end
    return known
end

-- Lowest boss health this fight, in percent (a wipe shows what was left).
local function OnBossHealth(_, unitTag, _, _, value, max)
    if not fight or max <= 0 then return end
    local pct = zo_floor(value * 100 / max)
    if pct < fight.bossLow then fight.bossLow = pct end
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

------------------------------------------------------------------------------
-- Your own numbers (combat events, only while a fight is on)
------------------------------------------------------------------------------
local function OnOutgoing(_, result, _, abilityName, _, _, _, _, targetName, targetType, hitValue)
    if not fight or hitValue <= 0 or FRIENDLY[targetType] then return end
    local me = run.me
    me.dmg = me.dmg + hitValue
    me.hits = me.hits + 1
    if CRIT[result] then me.crits = me.crits + 1 end
    if hitValue > me.big then
        me.big = hitValue
        me.bigName = abilityName
    end
    fight.myDmg = fight.myDmg + hitValue
    if fight.bossNames[1] and IsBoss(targetName) then fight.myBossDmg = fight.myBossDmg + hitValue end
end

local function OnIncoming(_, result, _, _, _, _, _, sourceType, _, _, hitValue)
    if not fight or FRIENDLY[sourceType] then return end
    local me = run.me
    me.taken = me.taken + hitValue
    me.takenHits = me.takenHits + 1
    if result == ACTION_RESULT_BLOCKED_DAMAGE then me.blocked = me.blocked + 1 end
end

------------------------------------------------------------------------------
-- Kills, deaths, experience (for the whole run)
------------------------------------------------------------------------------
local function KeyFromCharacter(name)
    local plain = zo_strformat(SI_UNIT_NAME, name)
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and zo_strformat(SI_UNIT_NAME, GetUnitName(tag)) == plain then return KeyOf(tag) end
    end
    return plain
end

local function OnKill(_, _, _, _, _, _, sourceName, sourceType, targetName, targetType)
    if FRIENDLY[targetType] then return end
    -- the game's own death message for a boss: the only sure sign of a kill (bosses like
    -- Varaine Pellingare vanish for a phase, which must not count as dead)
    if fight and fight.bossNames[1] and IsBoss(targetName) then fight.bossDied = true end
    local key
    if sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET then
        key = MyKey()
    elseif sourceType == COMBAT_UNIT_TYPE_GROUP then
        key = KeyFromCharacter(sourceName)
    else
        return
    end
    run.kills[key] = (run.kills[key] or 0) + 1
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
    if not run then return end
    if IsGroupCompanionUnitTag(unitTag) then return end   -- a companion's death is no player death
    local grouped = IsUnitGrouped("player")
    if grouped == (unitTag == "player") then return end   -- each death once: "player" alone, "groupN" in a group
    local key = KeyOf(unitTag)
    local mine = key == MyKey()
    if isDead then
        run.deaths[key] = (run.deaths[key] or 0) + 1
        local where = (fight and fight.bossNames[1]) and table.concat(fight.bossNames, " & ") or ""
        run.deathAt[key] = run.deathAt[key] or {}
        run.deathAt[key][where] = (run.deathAt[key][where] or 0) + 1
        if fight then
            fight.deaths[key] = (fight.deaths[key] or 0) + 1
            if AllDead() then fight.wiped = true end
        end
        if mine then deadSince = Now() end
    elseif mine and deadSince then
        run.me.deadMs = run.me.deadMs + (Now() - deadSince)
        deadSince = nil
    end
end

local function OnExperience(_, _, _, previous, current)
    if run and current > previous then run.xp = run.xp + (current - previous) end
end

local function OnChampionPoint(_, delta)
    if run and delta > 0 then run.cp = run.cp + delta end
end

------------------------------------------------------------------------------
-- Shared damage and healing (LibGroupCombatStats)
------------------------------------------------------------------------------
local function OnDps(unitTag, data)
    if not fight or not unitTag or not data or data.dmgType == LibGroupCombatStats.DAMAGE_UNKNOWN then return end
    local key = KeyOf(unitTag)
    local entry = { dps = data.dps * 1000 }
    if data.dmgType == LibGroupCombatStats.DAMAGE_BOSS then entry.bossDps = data.dmg * 100 end
    fight.dps[key] = entry
    run.sharing[key] = true
end

local function OnHps(unitTag, data)
    if not fight or not unitTag or not data or data.hps <= 0 then return end
    fight.hps[KeyOf(unitTag)] = data.hps * 1000
end

local function ListenShared(on)
    if not LibGroupCombatStats then return end
    if on then
        -- registered once (the library refuses a second time under the same name)
        lgcs = lgcs or LibGroupCombatStats.RegisterAddon(QOL.name .. "RunSummary", { "DPS", "HPS" })
        if not lgcs then return end
        lgcs:RegisterForEvent(LibGroupCombatStats.EVENT_GROUP_DPS_UPDATE, OnDps)
        lgcs:RegisterForEvent(LibGroupCombatStats.EVENT_PLAYER_DPS_UPDATE, OnDps)
        lgcs:RegisterForEvent(LibGroupCombatStats.EVENT_GROUP_HPS_UPDATE, OnHps)
        lgcs:RegisterForEvent(LibGroupCombatStats.EVENT_PLAYER_HPS_UPDATE, OnHps)
    elseif lgcs then
        lgcs:UnregisterForEvent(LibGroupCombatStats.EVENT_GROUP_DPS_UPDATE, OnDps)
        lgcs:UnregisterForEvent(LibGroupCombatStats.EVENT_PLAYER_DPS_UPDATE, OnDps)
        lgcs:UnregisterForEvent(LibGroupCombatStats.EVENT_GROUP_HPS_UPDATE, OnHps)
        lgcs:UnregisterForEvent(LibGroupCombatStats.EVENT_PLAYER_HPS_UPDATE, OnHps)
    end
end

------------------------------------------------------------------------------
-- Fights
------------------------------------------------------------------------------
local function ListenFight(on)
    if on == fightListening then return end
    fightListening = on
    -- 2026.12.20.04: one registration per damage result, so the game filters by result
    -- (REGISTER_FILTER_COMBAT_RESULT) instead of our Lua looking at every combat event.
    local boss = NAME .. "BossHp"
    for result in pairs(DAMAGE) do
        local out, pet, inc = NAME .. "Out" .. result, NAME .. "Pet" .. result, NAME .. "In" .. result
        if on then
            EVENT_MANAGER:RegisterForEvent(out, EVENT_COMBAT_EVENT, OnOutgoing)
            EVENT_MANAGER:AddFilterForEvent(out, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
            EVENT_MANAGER:RegisterForEvent(pet, EVENT_COMBAT_EVENT, OnOutgoing)
            EVENT_MANAGER:AddFilterForEvent(pet, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_PET, REGISTER_FILTER_IS_ERROR, false)
            EVENT_MANAGER:RegisterForEvent(inc, EVENT_COMBAT_EVENT, OnIncoming)
            EVENT_MANAGER:AddFilterForEvent(inc, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
        else
            EVENT_MANAGER:UnregisterForEvent(out, EVENT_COMBAT_EVENT)
            EVENT_MANAGER:UnregisterForEvent(pet, EVENT_COMBAT_EVENT)
            EVENT_MANAGER:UnregisterForEvent(inc, EVENT_COMBAT_EVENT)
        end
    end
    if on then
        EVENT_MANAGER:RegisterForEvent(boss, EVENT_POWER_UPDATE, OnBossHealth)
        EVENT_MANAGER:AddFilterForEvent(boss, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss", REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    else
        EVENT_MANAGER:UnregisterForEvent(boss, EVENT_POWER_UPDATE)
    end
end

local function StartFight()
    fight = { start = Now(), dps = {}, hps = {}, deaths = {}, bossRaw = {}, bossName = {}, bossNames = {},
              isBoss = {}, bossMax = 0, bossLow = 100, myDmg = 0, myBossDmg = 0 }
    CheckBosses()
    ListenFight(true)
end

-- Adds the fight to the run. Called once the last shared numbers had time to arrive.
local function CloseFight()
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Settle")
    local f = fight
    fight = nil
    ListenFight(false)
    if not f or not run then return end
    local ms = (f.ended or Now()) - f.start
    if ms < MIN_FIGHT_MS then return end
    run.fightMs = run.fightMs + ms
    run.lastSeen = GetTimeStamp()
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
    local last = run.bosses[#run.bosses]
    if last and last.name == name and not last.killed and not last.wiped then
        -- Albert: a boss fight doesn't stop until everyone is dead. Combat dropping (a pull from range,
        -- a boss vanishing for a phase) or some deaths without a wipe: the same attempt goes on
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
    for _, b in ipairs(run.bosses) do
        if b.name == name then attempt = attempt + 1 end
    end
    local people, pms = {}, {}
    for key, entry in pairs(f.dps) do
        people[key] = zo_round(entry.bossDps or entry.dps)
        pms[key] = ms
    end
    run.bosses[#run.bosses + 1] = {
        name = name, attempt = attempt, ms = ms, killed = killed, wiped = f.wiped, left = f.bossLow,
        at = GetTimeStamp(),   -- 2026.12.21.09 (one-product review, C4): when it ended, to find the role toolsets' report of it
        people = people, pms = pms, deaths = f.deaths, myBossDmg = f.myBossDmg, bossMax = f.bossMax,
        share = f.bossMax > 0 and zo_min(100, zo_round(f.myBossDmg * 100 / f.bossMax)) or nil,
    }
end

local function OnCombatState(_, inCombat)
    if not run then return end
    if inCombat then
        if fight and fight.ended then
            -- back in combat before the fight was put away (a short break): the same fight
            EVENT_MANAGER:UnregisterForUpdate(NAME .. "Settle")
            fight.ended = nil
        elseif not fight then
            StartFight()
        end
        return
    end
    if not fight then return end
    fight.ended = Now()
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Settle", SETTLE_MS, CloseFight)
end

local function OnBossesChanged()
    if fight then CheckBosses() end
end

------------------------------------------------------------------------------
-- Runs
------------------------------------------------------------------------------
local ShowRun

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
        -- a monster dying shows as DIED or DIED_XP, with its killer as the source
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
    run = {
        zone = zoneName, zoneId = ZoneId(), diff = GetCurrentZoneDungeonDifficulty(),
        started = GetTimeStamp(), lastSeen = GetTimeStamp(), fightMs = 0,
        people = {}, sharing = {}, kills = {}, deaths = {}, deathAt = {}, bosses = {},
        me = { dmg = 0, hits = 0, crits = 0, big = 0, bigName = "", taken = 0, takenHits = 0, blocked = 0, deadMs = 0 },
        xp = 0, cp = 0,
    }
    S.runNow = run
end

-- Puts the run in the kept list (if it had a fight) and shows it when that is the setting.
local function EndRun(totalMs)
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "End")
    if fight then
        fight.ended = fight.ended or Now()
        CloseFight()
    end
    local r = run
    run = nil
    S.runNow = nil
    ListenRun(false)
    deadSince = nil
    if not r or r.fightMs <= 0 then return end
    r.durMs = totalMs or zo_max(0, GetTimeStamp() - r.started) * 1000
    table.insert(S.runs, 1, r)
    while #S.runs > S.runKeep do table.remove(S.runs) end
    if S.runShow == "end" then ShowRun(1) end
end

-- A trial or a Group Finder activity is done: the run ends here (after the last numbers settle).
local function Finish(totalMs)
    if not run then return end
    EVENT_MANAGER:RegisterForUpdate(NAME .. "End", SETTLE_MS, function() EndRun(totalMs) end)
end

local function OnTrialComplete(_, _, score, totalTime)
    if not run then return end
    run.score = score
    run.vitality = GetRaidReviveCountersRemaining()
    run.vitalityMax = GetCurrentRaidStartingReviveCounters()
    Finish(totalTime)
end

local function OnActivityComplete()
    Finish(nil)
end

local function OnActivated()
    local inside = InInstance()
    if run and (not inside or ZoneId() ~= run.zoneId) then
        EndRun(nil)
    end
    if not run and S.runNow then
        -- after a reload or a log out: carry on in the same instance, else put the old run away
        local old = S.runNow
        if inside and old.zoneId == ZoneId() and GetTimeStamp() - (old.lastSeen or 0) < RESUME_S then
            run = old
        else
            run = old
            EndRun(zo_max(0, (old.lastSeen or old.started) - old.started) * 1000)
        end
    end
    if inside and not run then NewRun() end
    if run then
        run.lastSeen = GetTimeStamp()
        ListenRun(true)
        if IsUnitInCombat("player") and not fight then StartFight() end
    end
end

------------------------------------------------------------------------------
-- The score card: rows of cells, shown with " · " between cells and copied with tabs
------------------------------------------------------------------------------
local function Hex(key) return "|c" .. QOL.Theme.HEX[key] end
local function Paint(key, text) return Hex(key) .. text .. "|r" end

local function Clock(ms) return ZO_FormatTimeMilliseconds(ms or 0, TIME_FORMAT_STYLE_COLONS, TIME_FORMAT_PRECISION_SECONDS) end
local function Pct(n) return tostring(zo_round(n)) .. "%" end
-- Shared damage and healing: other players' meters send whole thousands, so show k with one decimal
local function K(n)
    n = n or 0
    if n < 1000 then return tostring(zo_round(n)) end
    local k = zo_round(n / 100) / 10
    if k >= 1000 then return QOL.Theme.Short(n) end
    return (k == zo_floor(k) and tostring(zo_floor(k)) or tostring(k)) .. "k"
end

local function Who(key)
    local T = QOL.Theme
    if string.sub(key, 1, 1) == "@" then return T.Account(key) end
    return key
end

local function RunTitle(r)
    local parts = {}
    if r.diff and r.diff ~= DUNGEON_DIFFICULTY_NONE then parts[#parts + 1] = GetString("SI_DUNGEONDIFFICULTY", r.diff) end
    parts[#parts + 1] = r.zone or ""
    return table.concat(parts, " ") .. " · " .. QOL.Theme.DateTime(r.started)
end

-- The people with a damage average, highest first, and the total of their averages.
local function Ranked(r, field, msField)
    local list, total = {}, 0
    for key, p in pairs(r.people) do
        if p[msField] > 0 then
            local avg = p[field] / p[msField]
            list[#list + 1] = { key = key, value = avg }
            total = total + avg
        end
    end
    table.sort(list, function(a, b) return a.value > b.value end)
    return list, total
end

local function SortedKeys(t)
    local keys = {}
    for key in pairs(t) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return (t[a] or 0) > (t[b] or 0) end)
    return keys
end

-- rows: { head = true } section heading, { cells = {...}, sub = true } indented line
local function Build(r)
    local left, right = {}, {}
    local function Add(list, cells, kind) list[#list + 1] = { cells = cells, kind = kind } end
    local function Blank(list) list[#list + 1] = { cells = {}, kind = "blank" } end
    local function S_(id) return GetString(id) end

    -- kills
    local kills, killTotal = SortedKeys(r.kills), 0
    for _, key in ipairs(kills) do killTotal = killTotal + r.kills[key] end
    Add(left, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_KILLS), killTotal) })
    for _, key in ipairs(kills) do Add(left, { Who(key), tostring(r.kills[key]) }, "sub") end
    Blank(left)

    -- deaths
    local deaths, deathTotal = SortedKeys(r.deaths), 0
    for _, key in ipairs(deaths) do deathTotal = deathTotal + r.deaths[key] end
    if deathTotal == 0 then
        Add(left, { S_(SI_FURYSQUALITYOFLIFE_RUN_FLAWLESS) }, "good")
    else
        Add(left, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_DEATHS), deathTotal) })
        for _, key in ipairs(deaths) do
            local where = {}
            for place, n in pairs(r.deathAt[key] or {}) do
                where[#where + 1] = (place == "" and S_(SI_FURYSQUALITYOFLIFE_RUN_BETWEEN_BOSSES) or place) .. " " .. n
            end
            table.sort(where)
            Add(left, { Who(key), tostring(r.deaths[key]), table.concat(where, ", ") }, "sub")
        end
    end
    Blank(left)

    -- damage and healing, each person with their share of the people who share
    local dps, dpsTotal = Ranked(r, "dpsW", "ms")
    if dps[1] then
        Add(left, { S_(SI_FURYSQUALITYOFLIFE_RUN_GROUP_DAMAGE) })
        for _, e in ipairs(dps) do
            Add(left, { Who(e.key), zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_DPS), K(e.value)),
                        dpsTotal > 0 and Pct(e.value * 100 / dpsTotal) or "" }, "sub")
        end
        for key in pairs(r.members or {}) do
            if not r.people[key] or r.people[key].ms == 0 then
                Add(left, { Who(key), S_(SI_FURYSQUALITYOFLIFE_RUN_NOT_SHARING) }, "sub")
            end
        end
        if #dps > 1 then Add(left, { S_(SI_FURYSQUALITYOFLIFE_RUN_SHARE_NOTE) }, "note") end
        Blank(left)
    end
    local hps, hpsTotal = Ranked(r, "hpsW", "hpsMs")
    if hps[1] then
        Add(left, { S_(SI_FURYSQUALITYOFLIFE_RUN_GROUP_HEALING) })
        for _, e in ipairs(hps) do
            Add(left, { Who(e.key), zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_HPS), K(e.value)),
                        hpsTotal > 0 and Pct(e.value * 100 / hpsTotal) or "" }, "sub")
        end
        Blank(left)
    end

    -- your own numbers
    local me = r.me
    Add(left, { S_(SI_FURYSQUALITYOFLIFE_RUN_YOUR_NUMBERS) })
    Add(left, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_DAMAGE_DONE), QOL.Theme.Short(me.dmg)) }, "sub")
    if me.big > 0 then
        Add(left, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_BIGGEST_HIT), QOL.Theme.Num(me.big), zo_strformat(SI_ABILITY_NAME, me.bigName)) }, "sub")
    end
    if me.hits > 0 then
        Add(left, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_CRITS), Pct(me.crits * 100 / me.hits)) }, "sub")
    end
    Add(left, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_TAKEN), QOL.Theme.Short(me.taken),
                me.takenHits > 0 and Pct(me.blocked * 100 / me.takenHits) or Pct(0)) }, "sub")
    Add(left, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_TIME_DEAD), Clock(me.deadMs)) }, "sub")
    if r.xp > 0 then Add(left, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_XP), QOL.Theme.Num(r.xp)) }, "sub") end
    if r.cp > 0 then Add(left, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_CP), r.cp) }, "sub") end

    -- boss fights
    if not r.bosses[1] then Add(right, { S_(SI_FURYSQUALITYOFLIFE_RUN_NO_BOSSES) }, "note") end
    for _, b in ipairs(r.bosses) do
        local head = { b.name }
        local tries = 0
        for _, other in ipairs(r.bosses) do
            if other.name == b.name then tries = tries + 1 end
        end
        if tries > 1 then head[#head + 1] = zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_ATTEMPT), b.attempt) end
        -- a wipe only when everyone was dead at once (Albert's rule). The kill message can be missed: a boss
        -- that got to 0% without a wipe is shown as a kill. Only shown: b.killed stays as saved, so a boss
        -- that vanishes for a phase still carries on as the same attempt.
        local killed = b.killed or (not b.wiped and b.left == 0)
        if b.wiped then head[#head + 1] = S_(SI_FURYSQUALITYOFLIFE_RUN_WIPE) end
        head[#head + 1] = Clock(b.ms)
        Add(right, head, "boss")
        -- 2026.12.21.09 (C4): with Fury's Tank, Healer or DPS Toolset installed, a button to their report of this fight
        if b.at and LibFury.Roles and LibFury.Roles.OpenFight
            and (rawget(_G, "FurysTankTools") or rawget(_G, "FurysHealerToolset") or rawget(_G, "FurysDPSToolset")) then
            right[#right + 1] = { cells = { S_(SI_FURYSQUALITYOFLIFE_RUN_OPEN_FIGHT) }, kind = "link",
                                  at = b.at, seconds = zo_round(b.ms / 1000) }
        end
        -- no share here: each player's DPS counts only their own time on the boss, so it is no share of the damage
        local keys = {}
        for key in pairs(b.people) do keys[#keys + 1] = key end
        table.sort(keys, function(a, c) return b.people[a] > b.people[c] end)
        for _, key in ipairs(keys) do
            Add(right, { Who(key), zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_DPS), K(b.people[key])) }, "sub")
        end
        if killed and b.share then
            Add(right, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_BOSS_SHARE), Pct(b.share)) }, "sub")
        elseif not killed then
            Add(right, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_BOSS_LEFT), Pct(b.left)) }, "sub")
        end
        local dead = {}
        for key, n in pairs(b.deaths) do dead[#dead + 1] = Who(key) .. " " .. n end
        table.sort(dead)
        if dead[1] then
            Add(right, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_DEATHS), table.concat(dead, ", ")) })
        else
            Add(right, { S_(SI_FURYSQUALITYOFLIFE_RUN_FLAWLESS) }, "good")
        end
        Blank(right)
    end
    if r.bosses[1] then Add(right, { S_(SI_FURYSQUALITYOFLIFE_RUN_BOSS_NOTE) }, "note") end
    return left, right
end

local function Strip(r)
    local shared, members = 0, 0
    for _ in pairs(r.sharing) do shared = shared + 1 end
    for _ in pairs(r.members or {}) do members = members + 1 end
    members = zo_max(members, shared)
    local deaths = 0
    for _, n in pairs(r.deaths) do deaths = deaths + n end
    local cells = {
        zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_RUN_COMPLETION_TIME), Clock(r.durMs)),
        zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_RUN_FIGHT_TIME), Clock(r.fightMs)),
        zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_RUN_DEATHS), deaths),
    }
    if members > 1 then cells[#cells + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_RUN_SHARING), shared, members) end
    if r.score then cells[#cells + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_RUN_SCORE), QOL.Theme.Num(r.score)) end
    if r.vitalityMax and r.vitalityMax > 0 then
        cells[#cells + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_RUN_VITALITY), r.vitality or 0, r.vitalityMax)
    end
    return cells
end

local KIND_COLOR = { sub = "SUB", note = "MUTED", good = "GOOD", boss = "TEXT" }

local function Show(rows)
    local out = {}
    for _, row in ipairs(rows) do
        if row.kind == "blank" then
            out[#out + 1] = ""
        else
            local text = table.concat(row.cells, " · ")
            if row.kind == "sub" then
                text = "      " .. Paint("SUB", text)
            else
                text = Paint(KIND_COLOR[row.kind] or "TEXT", text)
            end
            out[#out + 1] = text
        end
    end
    return table.concat(out, "\n")
end

local function CopyText(r, left, right)
    local out = { RunTitle(r), table.concat(Strip(r), "\t"), "", GetString(SI_FURYSQUALITYOFLIFE_RUN_WHOLE_RUN) }
    local function Rows(rows)
        for _, row in ipairs(rows) do
            if row.kind ~= "blank" and row.kind ~= "link" then
                out[#out + 1] = (row.kind == "sub" and "\t" or "") .. table.concat(row.cells, "\t")
            end
        end
    end
    Rows(left)
    out[#out + 1] = ""
    out[#out + 1] = GetString(SI_FURYSQUALITYOFLIFE_RUN_BOSS_FIGHTS)
    Rows(right)
    return table.concat(out, "\n")
end

------------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------------
local function Label(name, parent, font, color)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(QOL.Theme.Font(font))
    label:SetColor(color:UnpackRGBA())
    return label
end

local Fill

local MIN_W, MIN_H, MAX_W, MAX_H = 640, 420, 2400, 1600

-- The two columns share the window's width (each label wraps to its column).
local function LayoutColumns()
    local colW = zo_floor((win.top:GetWidth() - 32 - 40) / 2)
    win.left:SetWidth(colW)
    for _, label in ipairs(win.right) do label:SetWidth(colW) end
    win.rightHead:ClearAnchors()
    win.rightHead:SetAnchor(TOPLEFT, win.scroll:GetNamedChild("ScrollChild"), TOPLEFT, colW + 36, 0)
end

local function SavePlace()
    local top = win.top
    S.runWinW, S.runWinH = zo_round(top:GetWidth()), zo_round(top:GetHeight())
    S.runWinX, S.runWinY = zo_round(top:GetLeft()), zo_round(top:GetTop())
end

local function OpenReport(button)
    local row = button.furyFight
    if not LibFury.Roles.OpenFight(row.at, row.seconds) then
        QOL.Theme.Chat(GetString(SI_FURYSQUALITYOFLIFE_RUN_NO_FIGHT))
    end
end

-- 2026.12.23.08 (Albert): "Open this fight's report" is a button, so the boss column is pieces of text with
-- a button between them. Pieces and buttons are made when first needed and used again.
local BUTTON_IN, BUTTON_GAP = 24, 4
local function FillRight(rows)
    local T = QOL.Theme
    local child = win.scroll:GetNamedChild("ScrollChild")
    local width = win.left:GetWidth()
    local count, piece = 0, {}
    local function EndPiece()
        count = count + 1
        local label = win.right[count]
        if not label then
            label = Label(NAME .. "Right" .. count, child, T.FONT_BODY, T.TEXT)
            if count == 1 then
                label:SetAnchor(TOPLEFT, win.rightHead, BOTTOMLEFT, 0, 8)
            else
                label:SetAnchor(TOPLEFT, win.open[count - 1], BOTTOMLEFT, -BUTTON_IN, BUTTON_GAP)
            end
            win.right[count] = label
        end
        label:SetWidth(width)
        label:SetText(Show(piece))
        label:SetHidden(false)
        piece = {}
    end
    for _, row in ipairs(rows) do
        if row.kind == "link" then
            EndPiece()
            local button = win.open[count]
            if not button then
                button = T.Button(NAME .. "Open" .. count, child, row.cells[1], OpenReport, GetString(SI_FURYSQUALITYOFLIFE_RUN_OPEN_FIGHT_TIP))
                T.FitButton(button)
                button:SetAnchor(TOPLEFT, win.right[count], BOTTOMLEFT, BUTTON_IN, BUTTON_GAP)
                win.open[count] = button
            end
            button.furyFight = row
            button:SetHidden(false)
        else
            piece[#piece + 1] = row
        end
    end
    EndPiece()
    -- left over from a run with more boss fights: emptied too, so they add nothing to the scroll height
    for i = count + 1, #win.right do
        win.right[i]:SetText("")
        win.right[i]:SetHidden(true)
    end
    for i = count, #win.open do win.open[i]:SetHidden(true) end
end

local function SetCopyMode(on)
    copyMode = on
    win.scroll:SetHidden(on)
    win.boxBg:SetHidden(not on)
    win.copy:SetText(on and GetString(SI_FURYSQUALITYOFLIFE_RUN_BACK) or GetString(SI_LIBFURY_W_COPY))
    QOL.Theme.FitButton(win.copy)
    if on then
        win.box:TakeFocus()
        win.box:SelectAll()
    else
        win.box:LoseFocus()
    end
end

local function Make()
    if win then return end
    local T = QOL.Theme
    win = {}
    local top = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    win.top = top
    -- Resizable (Albert 2026-12-20): drag any edge or corner; size and place are remembered.
    top:SetDimensionConstraints(MIN_W, MIN_H, MAX_W, MAX_H)
    top:SetDimensions(S.runWinW or W, S.runWinH or H)
    if S.runWinX then
        top:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, S.runWinX, S.runWinY)
    else
        top:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
    top:SetMouseEnabled(true)
    top:SetMovable(true)
    top:SetClampedToScreen(true)
    top:SetResizeHandleSize(8)
    top:SetHandler("OnMoveStop", SavePlace)
    top:SetHandler("OnResizeStop", function()
        SavePlace()
        LayoutColumns()
    end)
    top:SetHidden(true)
    WINDOW_MANAGER:CreateControl(NAME .. "Bg", top, CT_BACKDROP):SetAnchorFill(top)
    local title = Label(NAME .. "Title", top, T.FONT_TITLE, T.TEXT)
    title:SetAnchor(TOPLEFT, top, TOPLEFT, 20, 12)
    local close = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Close", top, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, top, TOPRIGHT, -12, 12)
    close:SetHandler("OnClicked", function() SCENE_MANAGER:Hide(SCENE) end)
    T.CloseTip(close)
    T.Window(top)
    T.SetTitle(top, GetString(SI_FURYSQUALITYOFLIFE_RUN_SUMMARY_TITLE), QOL.version)
    if T.NotMain then T.NotMain(top) end   -- 2026.12.21.10: a side window, not a main window (One window at a time)
    T.TitleIcons(top, close)   -- 2026.12.21.08 (one-product review, A2): the other Fury addons' icons in the title bar, like every Fury window

    win.drop = T.DropDown(NAME .. "Run", top)
    win.drop:SetAnchor(TOPLEFT, top, TOPLEFT, 16, 62)
    win.kept = Label(NAME .. "Kept", top, T.FONT_SMALL, T.MUTED)
    win.kept:SetAnchor(LEFT, win.drop, RIGHT, 12, 0)
    win.copy = T.Button(NAME .. "Copy", top, GetString(SI_LIBFURY_W_COPY), function() SetCopyMode(not copyMode) end,
        function() return copyMode and GetString(SI_FURYSQUALITYOFLIFE_RUN_BACK_TIP) or GetString(SI_FURYSQUALITYOFLIFE_RUN_COPY_TIP) end)
    win.copy:SetAnchor(TOPRIGHT, top, TOPRIGHT, -16, 62)

    win.strip = Label(NAME .. "Strip", top, T.FONT_BODY, T.TEXT)
    win.strip:SetAnchor(TOPLEFT, top, TOPLEFT, 20, 104)
    win.strip:SetAnchor(TOPRIGHT, top, TOPRIGHT, -20, 104)

    local scroll = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Scroll", top, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, top, TOPLEFT, 16, 140)
    scroll:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, -16, -16)
    win.scroll = scroll
    local child = scroll:GetNamedChild("ScrollChild")
    win.leftHead = Label(NAME .. "LeftHead", child, T.FONT_SECTION, T.BLUE)
    win.leftHead:SetAnchor(TOPLEFT, child, TOPLEFT, 4, 0)
    win.leftHead:SetText(GetString(SI_FURYSQUALITYOFLIFE_RUN_WHOLE_RUN))
    win.left = Label(NAME .. "Left", child, T.FONT_BODY, T.TEXT)
    win.left:SetAnchor(TOPLEFT, win.leftHead, BOTTOMLEFT, 0, 8)
    win.rightHead = Label(NAME .. "RightHead", child, T.FONT_SECTION, T.BLUE)
    win.rightHead:SetText(GetString(SI_FURYSQUALITYOFLIFE_RUN_BOSS_FIGHTS))
    win.right, win.open = {}, {}   -- the boss column's text pieces and the report buttons between them (FillRight)
    LayoutColumns()

    local boxBg = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "BoxBg", top, "ZO_MultiLineEditBackdrop_Keyboard")
    boxBg:SetAnchor(TOPLEFT, top, TOPLEFT, 16, 140)
    boxBg:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, -16, -16)
    boxBg:SetHidden(true)
    local box = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Box", boxBg, "ZO_DefaultEditMultiLineForBackdrop")
    box:SetFont(T.Font(T.FONT_SMALL))
    box:SetMultiLine(true)
    box:SetNewLineEnabled(true)
    box:SetMaxInputChars(20000)
    T.SkinEdit(boxBg, box)
    win.boxBg, win.box = boxBg, box

    local fragment = ZO_SimpleSceneFragment:New(top)
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_HIDDEN then
            if copyMode then SetCopyMode(false) end
            T.HideTip()
        end
    end)
    local scene = ZO_Scene:New(SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    scene:AddFragment(fragment)
end

Fill = function()
    local T = QOL.Theme
    local r = S.runs[shownIndex]
    if not r then return end
    local choices = {}
    for i, each in ipairs(S.runs) do choices[i] = { id = i, label = RunTitle(each) } end
    T.SetDrop(win.drop, { prefix = GetString(SI_FURYSQUALITYOFLIFE_RUN_RUN_PREFIX), choices = choices, value = shownIndex, allId = false,
        tip = GetString(SI_FURYSQUALITYOFLIFE_RUN_PICK_TIP),
        onPick = function(id)
            shownIndex = id
            if copyMode then SetCopyMode(false) end
            Fill()
        end })
    win.kept:SetText(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_RUN_KEPT), #S.runs, S.runKeep))
    win.strip:SetText(table.concat(Strip(r), "      "))
    local left, right = Build(r)
    win.left:SetText(Show(left))
    FillRight(right)
    win.box:SetText(CopyText(r, left, right))
    ZO_Scroll_ResetToTop(win.scroll)
end

ShowRun = function(index)
    if not S.runs[index] then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_RUN_NONE))
        return
    end
    if IsUnitInCombat("player") then
        -- never mid-fight: it opens when this fight is over
        EVENT_MANAGER:RegisterForEvent(NAME .. "Wait", EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
            if inCombat then return end
            EVENT_MANAGER:UnregisterForEvent(NAME .. "Wait", EVENT_PLAYER_COMBAT_STATE)
            ShowRun(index)
        end)
        return
    end
    Make()
    shownIndex = index
    if copyMode then SetCopyMode(false) end
    Fill()
    SCENE_MANAGER:Show(SCENE)
end

------------------------------------------------------------------------------
-- Commands, key, settings
------------------------------------------------------------------------------
function QOL.ToggleRunSummary()
    if not S.runSummary then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_RUN_OFF))
        return
    end
    if win and SCENE_MANAGER:IsShowing(SCENE) then
        SCENE_MANAGER:Hide(SCENE)
        return
    end
    ShowRun(1)
end

-- Settings slider: drops the oldest kept runs past the new limit.
function QOL.TrimRuns()
    S = QOL.SV()
    S.runs = S.runs or {}
    while #S.runs > S.runKeep do table.remove(S.runs) end
    if win and not win.top:IsHidden() then
        shownIndex = zo_min(shownIndex, zo_max(#S.runs, 1))
        Fill()
    end
end

-- Who is in the group: kept on the run so "not sharing" can name them.
local function NoteMembers()
    if not run then return end
    run.members = run.members or {}
    if IsUnitGrouped("player") then
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and DoesUnitExist(tag) then run.members[KeyOf(tag)] = true end
        end
    else
        run.members[MyKey()] = true
    end
end

function QOL.RefreshRunSummary()
    S = QOL.SV()
    S.runs = S.runs or {}
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Zone", EVENT_PLAYER_ACTIVATED)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Zone", EVENT_RAID_TRIAL_COMPLETE)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Zone", EVENT_ACTIVITY_FINDER_ACTIVITY_COMPLETE)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Zone", EVENT_GROUP_MEMBER_JOINED)
    while #S.runs > S.runKeep do table.remove(S.runs) end
    if not S.runSummary then
        -- turned off: the run in progress is dropped, nothing pops up
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Settle")
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "End")
        fight, run = nil, nil
        S.runNow = nil
        ListenFight(false)
        ListenRun(false)
        return
    end
    EVENT_MANAGER:RegisterForEvent(NAME .. "Zone", EVENT_PLAYER_ACTIVATED, function()
        OnActivated()
        NoteMembers()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Zone", EVENT_RAID_TRIAL_COMPLETE, OnTrialComplete)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Zone", EVENT_ACTIVITY_FINDER_ACTIVITY_COMPLETE, OnActivityComplete)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Zone", EVENT_GROUP_MEMBER_JOINED, NoteMembers)
    OnActivated()
    NoteMembers()
end

function QOL.InitRunSummary()
    S = QOL.SV()
    if S.runSummary then QOL.RefreshRunSummary() end
end

-- /fqol rundebug: what the run in progress has so far.
function QOL.RunSummaryDebug()
    if not run then
        QOL.Msg("Run Scorecard: no run in progress (inside an instance: " .. tostring(InInstance()) .. ").")
        return
    end
    local people, bosses = 0, #run.bosses
    for _ in pairs(run.people) do people = people + 1 end
    QOL.Msg(string.format("Run Scorecard: %s, fight %d s, %d people with damage, %d boss fights, my damage %d, LibGroupCombatStats %s, in fight %s.",
        run.zone, zo_floor(run.fightMs / 1000), people, bosses, run.me.dmg, tostring(lgcs ~= nil), tostring(fight ~= nil)))
end
