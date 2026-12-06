-- Fury's Tank Tools - fight details for the tank page
-- Everything about a fight that goes deeper than the Battle Box, shown under Your last fight on
-- the tank page and kept with saved fights:
--   hits on you: normal / critical / blocked / shielded / damage over time, by attack and by enemy
--   the big hits, your deaths and what hit you last, who healed you
--   stamina and magicka spent and gained, the skills you cast, taunts per minute
--   kill or wipe (boss health at the end)
--   your sets' effects: the sets you wear are read from your gear, and any buff or debuff with
--   that set's name is tracked (on the boss, on you, on your group); no list of sets to keep
--   Major and Minor buffs on your group members
--   a graph of your health, stamina, magicka, damage taken and boss health over the fight
-- The ideas come from Combat Metrics by Solinur; written from scratch.
-- Collected only while fights are tracked (TT.FightTracking: the switch, Tank role, not in PvP).

local TT = FurysTankTools

local NAME = "FurysTankTools_Details"
local SAMPLE_MS = 1000         -- sets, group buffs and the graph are read once a second
local GRAPH_EVERY = 2          -- a graph point every 2 samples (2 seconds)
local GRAPH_POINTS = 60        -- most points kept (a long fight is averaged down to this)
local BIG_SHARE = 0.10         -- a hit of 10% of your max health or more goes in the big-hit list
local KEEP_BIG = 30
local TOP_ABILITIES, TOP_ENEMIES, TOP_HEALERS, TOP_CASTS, TOP_GROUP = 10, 8, 8, 12, 12

local d                        -- the current (or last) fight's details
local listening = false
local sampleCount = 0

local function NewDetails(now)
    return {
        startMs = now, active = true,
        hit = { normal = 0, crit = 0, blocked = 0, shielded = 0, dot = 0,
                normalN = 0, critN = 0, blockedN = 0, dotN = 0 },
        abilities = {}, enemies = {}, healers = {}, casts = {},
        big = {}, deaths = {}, lastHit = nil,
        power = { [POWERTYPE_STAMINA] = { spent = 0, gained = 0, last = nil },
                  [POWERTYPE_MAGICKA] = { spent = 0, gained = 0, last = nil } },
        sets = {}, setSamples = 0, targetSamples = 0, groupSamples = 0,
        group = {},            -- [buff name] = { [member name] = samples }, plus members seen
        members = {},          -- [member name] = samples taken of that member
        accounts = {},         -- 1.0.21: [character name] = @account, for group members and you
        graph = { h = {}, s = {}, m = {}, dmg = {}, boss = {} }, graphDamage = 0,
        bossLast = nil, bossName = nil, result = nil,
    }
end
d = NewDetails(0)
d.active = false

-- 1.0.17: a name is cleaned once and remembered (Effects.lua), not on every hit.
local function Clean(name)
    return TT.PlainName(name)
end

local function Seconds(now)
    return math.floor((now - d.startMs) / 1000)
end

------------------------------------------------------------------------------
-- Your sets: read from the gear you wear when the fight starts.
------------------------------------------------------------------------------
local WORN_SLOTS = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
}

local function ReadSets()
    local found, list = {}, {}
    for _, slot in ipairs(WORN_SLOTS) do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then
            local hasSet, setName, _, numEquipped, maxEquipped = GetItemLinkSetInfo(link, true)
            if hasSet then
                local name = Clean(setName)
                if not found[name] then
                    found[name] = true
                    list[#list + 1] = { name = name, worn = numEquipped, max = maxEquipped,
                                        onTarget = 0, onYou = 0, onGroup = 0, groupSamples = 0 }
                end
            end
        end
    end
    return list
end

------------------------------------------------------------------------------
-- Combat events on you
------------------------------------------------------------------------------
local DAMAGE = {
    [ACTION_RESULT_DAMAGE] = "normal", [ACTION_RESULT_CRITICAL_DAMAGE] = "crit",
    [ACTION_RESULT_BLOCKED_DAMAGE] = "blocked",
    [ACTION_RESULT_DOT_TICK] = "dot", [ACTION_RESULT_DOT_TICK_CRITICAL] = "dot",
}
local HEAL = {
    [ACTION_RESULT_HEAL] = true, [ACTION_RESULT_CRITICAL_HEAL] = true,
    [ACTION_RESULT_HOT_TICK] = true, [ACTION_RESULT_HOT_TICK_CRITICAL] = true,
}

-- 1.0.17: the entry for a name in one of the fight's lists, made the first time it is needed.
-- Before, every hit built two or three small throwaway lists just to pass its numbers along; now
-- a hit adds its numbers straight to the entry and makes nothing new.
local function Entry(map, key)
    local entry = map[key]
    if not entry then
        entry = { name = key }
        map[key] = entry
    end
    return entry
end

local function Count(map, key)
    local entry = Entry(map, key)
    entry.n = (entry.n or 0) + 1
end

-- 1.0.21: the @account of a character in your group (or you), read when they first show up in
-- a list, so the tank page can show account names (Tank Tools settings > Tank page and fights >
-- Show players as). Pets, companions and people outside your group have none and keep their name.
local function AccountOf(name)
    local known = d.accounts[name]
    if known ~= nil then return known or nil end
    local found = false
    if Clean(GetUnitName("player")) == name then
        found = GetUnitDisplayName("player")
    elseif IsUnitGrouped("player") then
        for index = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(index)
            if tag and DoesUnitExist(tag) and Clean(GetUnitName(tag)) == name then
                found = GetUnitDisplayName(tag)
                break
            end
        end
    end
    if found == "" then found = false end
    d.accounts[name] = found
    return found or nil
end

local COUNT_KEY = { normal = "normalN", crit = "critN", blocked = "blockedN", dot = "dotN" }

local function OnCombatEvent(_, result, isError, abilityName, _, _, sourceName, sourceType, _, _, hitValue)
    if isError or not d.active or hitValue <= 0 or not TT.FightTracking() then return end
    if HEAL[result] then
        local healer = Clean(sourceName)
        if healer == "" then healer = "Unknown" end
        local entry = Entry(d.healers, healer)
        if entry.total == nil then entry.account = AccountOf(healer) end
        entry.total = (entry.total or 0) + hitValue
        return
    end
    if result == ACTION_RESULT_DAMAGE_SHIELDED then
        d.hit.shielded = d.hit.shielded + hitValue
        return
    end
    local kind = DAMAGE[result]
    if not kind then return end
    local ability = Clean(abilityName)
    if ability == "" then ability = "Unknown" end
    local hit, countKey = d.hit, COUNT_KEY[kind]
    hit[kind] = hit[kind] + hitValue
    hit[countKey] = hit[countKey] + 1
    d.graphDamage = d.graphDamage + hitValue
    local enemy = sourceType ~= COMBAT_UNIT_TYPE_PLAYER and sourceType ~= COMBAT_UNIT_TYPE_PLAYER_PET
    local from = Clean(sourceName)
    if from == "" then from = "Unknown" end
    -- The last hit on you (for "what killed you"): one record, filled again each time.
    local last = d.lastHit
    if not last then
        last = {}
        d.lastHit = last
    end
    last.name, last.from, last.value = ability, from, hitValue
    if not enemy then return end
    local entry = Entry(d.abilities, ability)
    entry.hits = (entry.hits or 0) + (kind ~= "dot" and 1 or 0)
    entry.blocked = (entry.blocked or 0) + (kind == "blocked" and 1 or 0)
    entry.total = (entry.total or 0) + hitValue
    entry.max = math.max(entry.max or 0, hitValue)
    entry = Entry(d.enemies, from)
    entry.total = (entry.total or 0) + hitValue
    entry.hits = (entry.hits or 0) + 1
    if kind ~= "dot" then
        local _, maxHealth = GetUnitPower("player", POWERTYPE_HEALTH)
        if hitValue >= maxHealth * BIG_SHARE then
            table.insert(d.big, 1, { t = Seconds(GetFrameTimeMilliseconds()), name = ability, value = hitValue, blocked = kind == "blocked" })
            if #d.big > KEEP_BIG then table.remove(d.big) end
        end
    end
end

-- The game sends no event for a roll dodge that an addon can see. A roll dodge is a stamina drop of
-- exactly your roll dodge cost (within 2%), so that is how it is counted. (The same way Combat Metrics
-- by Solinur, through LibCombat, counts it; written from scratch.)
local function IsRollDodge(drop)
    local _, cost = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_DODGE_COST)
    if not cost or cost <= 0 then return false end
    local ratio = cost / drop
    return ratio >= 0.98 and ratio <= 1.02
end

local POWER_TYPES = { POWERTYPE_STAMINA, POWERTYPE_MAGICKA }
local function OnPower(_, unitTag, _, powerType, value)
    if unitTag ~= "player" or not d.active or not TT.FightTracking() then return end
    local power = d.power[powerType]
    if not power then return end
    -- Dying empties your bars; that is not resource you spent. Start fresh after you get up.
    if IsUnitDead("player") then
        power.last = nil
        return
    end
    if power.last then
        local change = value - power.last
        if change < 0 then power.spent = power.spent - change else power.gained = power.gained + change end
        if change < 0 and powerType == POWERTYPE_STAMINA and IsRollDodge(-change) then
            Count(d.casts, "Roll Dodge")
        end
    end
    power.last = value
end

-- Skills and ultimates from your action bar. Slots 1 and 2 (weapon attacks, block) are left out:
-- the game reports them oddly, so light and heavy attacks and bashes are counted from their hits.
-- 1.0.39: the skill that opens a fight is pressed a moment before the fight starts, so it was
-- left out. The last skill pressed outside a fight is kept, and counted when a fight starts
-- within OPENER_MS of it (TT.DetailsNewFight).
local OPENER_MS = 2000
local openerName, openerAt
local function OnSlotUsed(_, slotNum)
    if not TT.FightTracking() then return end
    if slotNum < 3 then return end   -- 3 to 8: the five skills and the ultimate
    local name = Clean(GetSlotName(slotNum))
    if name == "" then return end
    if d.active then
        Count(d.casts, name)
    else
        openerName, openerAt = name, GetFrameTimeMilliseconds()
    end
end

-- Your hits on enemies: light attacks, heavy attacks and bashes, one count per hit that landed.
local OUT_RESULTS = { ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE, ACTION_RESULT_BLOCKED_DAMAGE }
local outLabel = {}            -- 1.0.17: ability name -> its line, or false; worked out once per name
local function OnYourHit(_, result, isError, abilityName)
    if isError or not d.active or not TT.FightTracking() then return end
    local name = Clean(abilityName)
    local label = outLabel[name]
    if label == nil then
        label = false
        if string.find(name, "^Light Attack") then
            label = "Light attacks"
        elseif string.find(name, "^Heavy Attack") then
            label = "Heavy attacks (landed)"   -- 1.0.33: heavies that hit, also ones let go early
        elseif name == "Bash" then
            label = "Bash (landed)"   -- 1.0.32: bashes that hit; ESO Logs counts every press
        end
        outLabel[name] = label
    end
    if label then Count(d.casts, label) end
end

local function Share(unit, powerType)
    local current, maximum = GetUnitPower(unit, powerType)
    if maximum <= 0 then return 0 end
    return zo_round(current / maximum * 100)
end

-- Rounded down, so a boss at 99.6% reads 99%, not 100%.
local function ShareDown(unit, powerType)
    local current, maximum = GetUnitPower(unit, powerType)
    if maximum <= 0 then return 0 end
    return math.floor(current / maximum * 100)
end

local function GraphPoint(health)
    local g = d.graph
    g.h[#g.h + 1] = health or Share("player", POWERTYPE_HEALTH)
    -- While dead your bars read empty, so keep the last stamina and magicka instead.
    local dead = IsUnitDead("player")
    g.s[#g.s + 1] = (dead and g.s[#g.s]) or Share("player", POWERTYPE_STAMINA)
    g.m[#g.m + 1] = (dead and g.m[#g.m]) or Share("player", POWERTYPE_MAGICKA)
    g.dmg[#g.dmg + 1] = zo_round(d.graphDamage / (SAMPLE_MS * GRAPH_EVERY / 1000))
    g.boss[#g.boss + 1] = DoesUnitExist("boss1") and Share("boss1", POWERTYPE_HEALTH) or -1
    d.graphDamage = 0
end

local function OnDeath(_, unitTag, isDead)
    if unitTag ~= "player" or not isDead or not d.active or not TT.FightTracking() then return end
    local last = d.lastHit or {}
    d.deaths[#d.deaths + 1] = { t = Seconds(GetFrameTimeMilliseconds()), name = last.name or "Unknown",
                                from = last.from or "Unknown", value = last.value or 0 }
    -- One more graph point right away, so the death shows on the graph.
    GraphPoint(0)
end

------------------------------------------------------------------------------
-- Samples once a second: sets, group Major/Minor, boss health, the graph
------------------------------------------------------------------------------
-- 1.0.17: both come from the shared reader (Effects.lua), so the boss and you are read once
-- for every part of the addon, and the names are not cleaned again each second.
local function HasEffects(unit)
    return TT.EffectsPlain(unit)
end

local function TargetUnit()
    return TT.TargetUnit()
end

local NO_EFFECTS = {}
local majorMinor = {}          -- effect name -> true when it starts with "Major " or "Minor "
local function IsMajorMinor(name)
    local known = majorMinor[name]
    if known == nil then
        known = string.find(name, "^Major ") ~= nil or string.find(name, "^Minor ") ~= nil
        majorMinor[name] = known
    end
    return known
end

local function Sample()
    if not d.active or not TT.FightTracking() or not IsUnitInCombat("player") then return end
    sampleCount = sampleCount + 1
    -- Boss health (for kill or wipe, and the graph).
    if DoesUnitExist("boss1") then
        d.bossLast = ShareDown("boss1", POWERTYPE_HEALTH)
        d.bossName = d.bossName or Clean(GetUnitName("boss1"))
    end
    -- Your sets on the target and on you.
    d.setSamples = d.setSamples + 1
    local mine = HasEffects("player")
    local target = TargetUnit()
    local onTarget = target and HasEffects(target) or NO_EFFECTS
    if target then d.targetSamples = d.targetSamples + 1 end
    for _, set in ipairs(d.sets) do
        if mine[set.name] then set.onYou = set.onYou + 1 end
        if onTarget[set.name] then set.onTarget = set.onTarget + 1 end
    end
    -- Your group: Major and Minor buffs per member, and your sets' buffs on them.
    if IsUnitGrouped("player") then
        d.groupSamples = d.groupSamples + 1
        for index = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(index)
            if tag and DoesUnitExist(tag) and IsUnitOnline(tag) and not IsUnitDead(tag) then
                local member = Clean(GetUnitName(tag))
                d.members[member] = (d.members[member] or 0) + 1
                if d.accounts[member] == nil then d.accounts[member] = GetUnitDisplayName(tag) end
                local has = HasEffects(tag)
                for name in pairs(has) do
                    if IsMajorMinor(name) then
                        local byMember = d.group[name]
                        if not byMember then
                            byMember = {}
                            d.group[name] = byMember
                        end
                        byMember[member] = (byMember[member] or 0) + 1
                    end
                end
                for _, set in ipairs(d.sets) do
                    set.groupSamples = set.groupSamples + 1
                    if has[set.name] then set.onGroup = set.onGroup + 1 end
                end
            end
        end
    end
    -- The graph: a point every 2 seconds.
    if sampleCount % GRAPH_EVERY == 0 then GraphPoint() end
end

------------------------------------------------------------------------------
-- Fight start and end (called by Mini.lua, which owns the fight)
------------------------------------------------------------------------------
function TT.DetailsNewFight(now)
    d = NewDetails(now)
    if openerName and GetFrameTimeMilliseconds() - openerAt <= OPENER_MS then Count(d.casts, openerName) end
    openerName, openerAt = nil, nil
    d.sets = ReadSets()
    sampleCount = 0
    for powerType, power in pairs(d.power) do
        power.last = GetUnitPower("player", powerType)
    end
end

function TT.DetailsFightEnded()
    if not d.active then return end
    d.active = false
    d.endMs = GetFrameTimeMilliseconds()
    if d.bossName then
        local dead = DoesUnitExist("boss1") and (IsUnitDead("boss1") or ShareDown("boss1", POWERTYPE_HEALTH) == 0)
        -- A killed boss often disappears at once; it counts as killed when it was nearly dead.
        if dead or (not DoesUnitExist("boss1") and (d.bossLast or 100) <= 5) then
            d.result = "Killed"
        else
            d.result = string.format("Wipe or reset at %d%%", d.bossLast or 100)
        end
    end
end

-- A short break in combat: the same fight goes on.
function TT.DetailsResume()
    if d.startMs == 0 then return end
    d.active = true
    d.endMs = nil
    d.result = nil
end

-- Off in PvP (T15): true in Cyrodil, Imperial City and battlegrounds.
function TT.InPvP()
    return IsPlayerInAvAWorld() or IsActiveWorldBattleground()
end

------------------------------------------------------------------------------
-- Snapshot: plain numbers and text, for the page and for saved fights
------------------------------------------------------------------------------
local function Top(map, field, count)
    local list = {}
    for _, entry in pairs(map) do list[#list + 1] = entry end
    table.sort(list, function(a, b) return (a[field] or 0) > (b[field] or 0) end)
    local top = {}
    for index = 1, math.min(#list, count) do top[index] = list[index] end
    return top, #list
end

-- Fewer graph points for keeping: averages of runs of points.
-- Long fights are cut down to GRAPH_POINTS. `lowest` keeps the lowest reading of each group
-- (for health, stamina and magicka: a tank needs to see the dips, and a death must show as 0);
-- otherwise the group is averaged.
local function Shrink(values, lowest)
    if #values <= GRAPH_POINTS then return ZO_ShallowTableCopy(values) end
    local out, step = {}, #values / GRAPH_POINTS
    for index = 1, GRAPH_POINTS do
        local first, last = math.floor((index - 1) * step) + 1, math.floor(index * step)
        local sum, n, low = 0, 0, nil
        for at = first, math.max(last, first) do
            if values[at] then
                sum = sum + values[at]; n = n + 1
                low = low and math.min(low, values[at]) or values[at]
            end
        end
        if lowest then
            out[index] = low or 0
        else
            out[index] = n > 0 and zo_round(sum / n) or 0
        end
    end
    return out
end

-- When the current (or last) fight's details started (ms).
function TT.DetailsStartMs()
    return d.startMs
end

function TT.DetailsSnapshot(now)
    local seconds = math.max(((d.endMs or now) - d.startMs) / 1000, 1)
    local snap = { started = d.startMs > 0, result = d.result, seconds = seconds }
    snap.hit = ZO_ShallowTableCopy(d.hit)
    snap.abilities, snap.moreAbilities = Top(d.abilities, "total", TOP_ABILITIES)
    snap.enemies, snap.moreEnemies = Top(d.enemies, "total", TOP_ENEMIES)
    snap.healers = Top(d.healers, "total", TOP_HEALERS)
    snap.casts = Top(d.casts, "n", TOP_CASTS)
    for _, list in ipairs({ snap.abilities, snap.enemies, snap.healers, snap.casts }) do
        for index, entry in ipairs(list) do list[index] = ZO_ShallowTableCopy(entry) end
    end
    snap.big = ZO_DeepTableCopy(d.big)
    snap.deaths = ZO_DeepTableCopy(d.deaths)
    snap.stamina = { spent = d.power[POWERTYPE_STAMINA].spent, gained = d.power[POWERTYPE_STAMINA].gained }
    snap.magicka = { spent = d.power[POWERTYPE_MAGICKA].spent, gained = d.power[POWERTYPE_MAGICKA].gained }
    -- Taunts per minute and time between taunts (Taunts.lua).
    local fight = TT.FightSummary()
    snap.taunts = fight.taunts or 0
    snap.sets = {}
    for _, set in ipairs(d.sets) do
        snap.sets[#snap.sets + 1] = {
            name = set.name, worn = set.worn, max = set.max,
            onTarget = d.targetSamples > 0 and set.onTarget / d.targetSamples or nil,
            onYou = d.setSamples > 0 and set.onYou / d.setSamples or nil,
            onGroup = set.groupSamples > 0 and set.onGroup / set.groupSamples or nil,
        }
    end
    -- Group Major/Minor: the average over members, and who had it least.
    local group = {}
    for name, byMember in pairs(d.group) do
        local sum, count, lowName, low = 0, 0, nil, 2
        for member, samples in pairs(d.members) do
            local share = (byMember[member] or 0) / samples
            sum = sum + share
            count = count + 1
            if share < low then low, lowName = share, member end
        end
        if count > 0 then
            group[#group + 1] = { name = name, avg = sum / count, low = low, lowName = lowName,
                                  lowAccount = lowName and d.accounts[lowName] or nil }
        end
    end
    table.sort(group, function(a, b) return a.avg > b.avg end)
    snap.group = {}
    for index = 1, math.min(#group, TOP_GROUP) do snap.group[index] = group[index] end
    snap.groupSize = NonContiguousCount(d.members)
    snap.graph = {
        h = Shrink(d.graph.h, true), s = Shrink(d.graph.s, true), m = Shrink(d.graph.m, true),
        dmg = Shrink(d.graph.dmg), boss = Shrink(d.graph.boss),
    }
    return snap
end

local sampleRunning = false
local function SampleGate(_, inCombat)
    if inCombat and not sampleRunning then
        sampleRunning = true
        EVENT_MANAGER:RegisterForUpdate(NAME, SAMPLE_MS, Sample)
    elseif not inCombat and sampleRunning then
        sampleRunning = false
        EVENT_MANAGER:UnregisterForUpdate(NAME)
    end
end

------------------------------------------------------------------------------
function TT.RefreshDetails()
    TT.FightTrackingChanged()
    local sv = TT.SV()
    local want = sv.fightOn
    if want == listening then return end
    listening = want
    if want then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_COMBAT_EVENT, OnCombatEvent)
        EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_COMBAT_EVENT,
            REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
        -- 1.0.17: only stamina and magicka changes are sent here (before, every health and
        -- ultimate change of yours came in too and was thrown away).
        for _, powerType in ipairs(POWER_TYPES) do
            local name = NAME .. "Power" .. powerType
            EVENT_MANAGER:RegisterForEvent(name, EVENT_POWER_UPDATE, OnPower)
            EVENT_MANAGER:AddFilterForEvent(name, EVENT_POWER_UPDATE,
                REGISTER_FILTER_UNIT_TAG, "player", REGISTER_FILTER_POWER_TYPE, powerType)
        end
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED, OnSlotUsed)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_UNIT_DEATH_STATE_CHANGED, OnDeath)
        EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
        for index, result in ipairs(OUT_RESULTS) do
            local name = NAME .. "Out" .. index
            EVENT_MANAGER:RegisterForEvent(name, EVENT_COMBAT_EVENT, OnYourHit)
            EVENT_MANAGER:AddFilterForEvent(name, EVENT_COMBAT_EVENT,
                REGISTER_FILTER_COMBAT_RESULT, result,
                REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
        end
        -- 1.0.28 (ESOUI best practice): the once-a-second read runs only while you are in combat.
        EVENT_MANAGER:RegisterForEvent(NAME .. "SampleGate", EVENT_PLAYER_COMBAT_STATE, SampleGate)
        SampleGate(nil, IsUnitInCombat("player"))
    else
        for index in ipairs(OUT_RESULTS) do
            EVENT_MANAGER:UnregisterForEvent(NAME .. "Out" .. index, EVENT_COMBAT_EVENT)
        end
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_COMBAT_EVENT)
        for _, powerType in ipairs(POWER_TYPES) do
            EVENT_MANAGER:UnregisterForEvent(NAME .. "Power" .. powerType, EVENT_POWER_UPDATE)
        end
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_UNIT_DEATH_STATE_CHANGED)
        EVENT_MANAGER:UnregisterForEvent(NAME .. "SampleGate", EVENT_PLAYER_COMBAT_STATE)
        SampleGate(nil, false)
    end
end

function TT.InitDetails()
    TT.RefreshDetails()
end
