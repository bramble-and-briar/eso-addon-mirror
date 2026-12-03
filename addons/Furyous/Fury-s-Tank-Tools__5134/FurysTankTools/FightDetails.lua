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
        graph = { h = {}, s = {}, m = {}, dmg = {}, boss = {} }, graphDamage = 0,
        bossLast = nil, bossName = nil, result = nil,
    }
end
d = NewDetails(0)
d.active = false

local function Clean(name)
    return zo_strformat("<<1>>", name or "")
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

local function Add(map, key, fields)
    local entry = map[key]
    if not entry then
        entry = { name = key }
        map[key] = entry
    end
    for field, value in pairs(fields) do
        if field == "max" then
            entry.max = math.max(entry.max or 0, value)
        else
            entry[field] = (entry[field] or 0) + value
        end
    end
end

local function OnCombatEvent(_, result, isError, abilityName, _, _, sourceName, sourceType, _, _, hitValue)
    if isError or not d.active or hitValue <= 0 or not TT.FightTracking() then return end
    local now = GetFrameTimeMilliseconds()
    if HEAL[result] then
        Add(d.healers, Clean(sourceName) ~= "" and Clean(sourceName) or "Unknown", { total = hitValue })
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
    d.hit[kind] = d.hit[kind] + hitValue
    d.hit[kind .. "N"] = d.hit[kind .. "N"] + 1
    d.graphDamage = d.graphDamage + hitValue
    local enemy = sourceType ~= COMBAT_UNIT_TYPE_PLAYER and sourceType ~= COMBAT_UNIT_TYPE_PLAYER_PET
    local from = Clean(sourceName)
    if from == "" then from = "Unknown" end
    d.lastHit = { name = ability, from = from, value = hitValue }
    if not enemy then return end
    Add(d.abilities, ability, { hits = kind ~= "dot" and 1 or 0, blocked = kind == "blocked" and 1 or 0,
        total = hitValue, max = hitValue })
    Add(d.enemies, from, { total = hitValue, hits = 1 })
    local _, maxHealth = GetUnitPower("player", POWERTYPE_HEALTH)
    if kind ~= "dot" and hitValue >= maxHealth * BIG_SHARE then
        table.insert(d.big, 1, { t = Seconds(now), name = ability, value = hitValue, blocked = kind == "blocked" })
        if #d.big > KEEP_BIG then table.remove(d.big) end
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
            Add(d.casts, "Roll Dodge", { n = 1 })
        end
    end
    power.last = value
end

-- Skills and ultimates from your action bar. Slots 1 and 2 (weapon attacks, block) are left out:
-- the game reports them oddly, so light and heavy attacks and bashes are counted from their hits.
local function OnSlotUsed(_, slotNum)
    if not d.active or not TT.FightTracking() then return end
    if slotNum < 3 then return end   -- 3 to 8: the five skills and the ultimate
    local name = Clean(GetSlotName(slotNum))
    if name == "" then return end
    Add(d.casts, name, { n = 1 })
end

-- Your hits on enemies: light attacks, heavy attacks and bashes, one count per hit that landed.
local OUT_RESULTS = { ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE, ACTION_RESULT_BLOCKED_DAMAGE }
local function OnYourHit(_, result, isError, abilityName)
    if isError or not d.active or not TT.FightTracking() then return end
    local name = Clean(abilityName)
    local label
    if string.find(name, "^Light Attack") then
        label = "Light attacks"
    elseif string.find(name, "^Heavy Attack") then
        label = "Heavy attacks"
    elseif name == "Bash" then
        label = "Bash"
    end
    if label then Add(d.casts, label, { n = 1 }) end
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
local function HasEffects(unit)
    local has = {}
    for index = 1, GetNumBuffs(unit) do
        has[Clean(GetUnitBuffInfo(unit, index))] = true
    end
    return has
end

local function TargetUnit()
    for index = 1, MAX_BOSSES do
        local tag = "boss" .. index
        if DoesUnitExist(tag) and not IsUnitDead(tag) then return tag end
    end
    local unit = "reticleover"
    if DoesUnitExist(unit) and not IsUnitPlayer(unit) and not IsUnitDead(unit)
        and GetUnitReaction(unit) == UNIT_REACTION_HOSTILE then return unit end
    return nil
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
    local onTarget = target and HasEffects(target) or {}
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
                local has = HasEffects(tag)
                for name in pairs(has) do
                    if string.find(name, "^Major ") or string.find(name, "^Minor ") then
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
        if count > 0 then group[#group + 1] = { name = name, avg = sum / count, low = low, lowName = lowName } end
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

------------------------------------------------------------------------------
function TT.RefreshDetails()
    local sv = TT.SV()
    local want = sv.fightOn
    if want == listening then return end
    listening = want
    if want then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_COMBAT_EVENT, OnCombatEvent)
        EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_COMBAT_EVENT,
            REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_POWER_UPDATE, OnPower)
        EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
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
        EVENT_MANAGER:RegisterForUpdate(NAME, SAMPLE_MS, Sample)
    else
        for index in ipairs(OUT_RESULTS) do
            EVENT_MANAGER:UnregisterForEvent(NAME .. "Out" .. index, EVENT_COMBAT_EVENT)
        end
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_COMBAT_EVENT)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_POWER_UPDATE)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_UNIT_DEATH_STATE_CHANGED)
        EVENT_MANAGER:UnregisterForUpdate(NAME)
    end
end

function TT.InitDetails()
    TT.RefreshDetails()
end
