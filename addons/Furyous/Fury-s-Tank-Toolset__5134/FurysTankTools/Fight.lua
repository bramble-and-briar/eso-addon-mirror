-- Fury's Tank Toolset - the fight reader: what the Fights tab says about a tank's fight. It reads only while fights
-- are kept. The numbers that the boxes show too come from LibFury (Now.lua and Taunts.lua there).

local TT = FurysTankTools
local FI = {}
TT.Fight = FI

local Roles, FR, Clean = LibFury.Roles, LibFury.Fight, LibFury.Text.Clean
local N, Ta = Roles.Now, Roles.Taunts

local NAME = "FurysTankTools_Fight"
local SAMPLE_MS = 1000         -- effects, sets, group buffs and the graph are read once a second
local GRAPH_EVERY = 2          -- a graph point every 2 samples
local GRAPH_POINTS = 60        -- most points kept: a long fight is averaged down to this
local BIG_SHARE = 0.10         -- a hit of 10% of your max health or more goes in the big-hit list
local KEEP_BIG = 30
local SHORTEST_MS = 3000       -- a shorter fight has nothing to say
local NEARLY_DEAD = 5          -- %: a boss that vanishes at this health was killed
local TOP_ABILITIES, TOP_ENEMIES, TOP_HEALERS, TOP_CASTS, TOP_GROUP, TOP_SYNERGIES, TOP_MOBS = 10, 8, 8, 12, 12, 8, 12

-- Buffs a tank wants, and debuffs a tank or the group puts on a boss. How long each was up is kept with a fight.
FI.BUFFS = { "Major Resolve", "Minor Resolve", "Major Protection", "Minor Protection", "Major Evasion", "Minor Evasion" }
FI.DEBUFFS = { "Major Breach", "Minor Breach", "Major Vulnerability", "Minor Vulnerability", "Major Maim", "Minor Maim",
    "Off Balance", "Minor Brittle", "Minor Lifesteal", "Minor Magickasteal", "Crusher" }

local d                        -- the current (or last) fight; d.active = it is counted now
local going = false            -- it goes on (also in the 3 seconds after combat)
local tracking = false         -- fights are read
local sampleCount = 0

local function NewDetails(now)
    return {
        startMs = now, active = true,
        hit = { normal = 0, crit = 0, blocked = 0, shielded = 0, dot = 0, normalN = 0, critN = 0, blockedN = 0, dotN = 0 },
        abilities = {}, enemies = {}, healers = {}, casts = {}, given = {},      -- given: synergies you offered
        big = {}, deaths = {}, lastHit = nil,
        power = { [POWERTYPE_STAMINA] = { spent = 0, gained = 0 }, [POWERTYPE_MAGICKA] = { spent = 0, gained = 0 } },
        lowest = 1,                                  -- of the bigger of your two pools, as a share
        sets = {}, buffs = {}, debuffs = {}, mine = {}, looks = 0, targetLooks = 0,
        bosses = {}, bossOf = {},                    -- bosses in the order they joined; bossOf: the same by name
        group = {}, members = {}, accounts = {},     -- group: [buff] = { [member] = looks }
        graph = { h = {}, s = {}, m = {}, dmg = {}, boss = {} }, graphDamage = 0,
        bossLast = nil, bossName = nil, result = nil, cc = 0, breaks = 0,
    }
end
d = NewDetails(0)
d.active = false

local function Seconds(now) return math.floor((now - d.startMs) / 1000) end

-- The entry for a name in one of the fight's lists, made the first time it is needed.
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

local function Named(name)
    name = Clean(name)
    return name ~= "" and name or GetString(SI_FURYSTANKTOOLS_UNKNOWN)
end

-- The @account of a group member, or of you. Pets, companions and people outside your group have none.
local function FindAccount(name)
    if Clean(GetUnitName("player")) == name then return GetUnitDisplayName("player") end
    for index = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(index)
        if tag and DoesUnitExist(tag) and Clean(GetUnitName(tag)) == name then
            return GetUnitDisplayName(tag)
        end
    end
end

-- Hits and heals on you
local KIND = {
    [ACTION_RESULT_DAMAGE] = "normal", [ACTION_RESULT_CRITICAL_DAMAGE] = "crit", [ACTION_RESULT_BLOCKED_DAMAGE] = "blocked",
    [ACTION_RESULT_DOT_TICK] = "dot", [ACTION_RESULT_DOT_TICK_CRITICAL] = "dot",
}
local HITS = { normal = "normalN", crit = "critN", blocked = "blockedN", dot = "dotN" }
local HEAL = {
    [ACTION_RESULT_HEAL] = true, [ACTION_RESULT_CRITICAL_HEAL] = true,
    [ACTION_RESULT_HOT_TICK] = true, [ACTION_RESULT_HOT_TICK_CRITICAL] = true,
}

local function OnHealed(name, value)
    local entry = Entry(d.healers, name)
    if entry.total == nil then entry.account = FindAccount(name) end
    entry.total = (entry.total or 0) + value
end

local function OnEnemyHit(ability, from, kind, value)
    local entry = Entry(d.abilities, ability)
    entry.hits = (entry.hits or 0) + (kind ~= "dot" and 1 or 0)
    entry.blocked = (entry.blocked or 0) + (kind == "blocked" and 1 or 0)
    entry.total = (entry.total or 0) + value
    entry.max = math.max(entry.max or 0, value)
    entry = Entry(d.enemies, from)
    entry.total, entry.hits = (entry.total or 0) + value, (entry.hits or 0) + 1
    if kind == "dot" then return end
    local _, maxHealth = GetUnitPower("player", POWERTYPE_HEALTH)
    if value < maxHealth * BIG_SHARE then return end
    table.insert(d.big, 1, { t = Seconds(GetFrameTimeMilliseconds()), name = ability, value = value, blocked = kind == "blocked" })
    d.big[KEEP_BIG + 1] = nil
end

-- A hit your damage shield soaked whole comes with 0 damage. It still was a hit, blocked or not, so the list by attack
-- counts it like the "hits blocked" line does; it adds nothing to the damage.
local function OnEnemySoaked(ability, from, kind)
    local entry = Entry(d.abilities, ability)
    entry.hits = (entry.hits or 0) + 1
    entry.blocked = (entry.blocked or 0) + (kind == "blocked" and 1 or 0)
    entry.total, entry.max = entry.total or 0, entry.max or 0
    entry = Entry(d.enemies, from)
    entry.total, entry.hits = entry.total or 0, (entry.hits or 0) + 1
end

local function OnHitOnYou(result, isError, abilityName, _, _, sourceName, sourceType, _, _, value)
    if isError or not d.active then return end
    if value <= 0 then
        local kind = KIND[result]
        local enemy = sourceType ~= COMBAT_UNIT_TYPE_PLAYER and sourceType ~= COMBAT_UNIT_TYPE_PLAYER_PET
        if value == 0 and kind and kind ~= "dot" and enemy then
            OnEnemySoaked(Named(abilityName), Named(sourceName), kind)
        end
        return
    end
    if HEAL[result] then return OnHealed(Named(sourceName), value) end
    if result == ACTION_RESULT_DAMAGE_SHIELDED then
        d.hit.shielded = d.hit.shielded + value
        return
    end
    local kind = KIND[result]
    if not kind then return end
    local ability, from, hit = Named(abilityName), Named(sourceName), d.hit
    hit[kind], hit[HITS[kind]] = hit[kind] + value, hit[HITS[kind]] + 1
    d.graphDamage = d.graphDamage + value
    -- The last hit on you, for what killed you: one record, filled again each time.
    d.lastHit = d.lastHit or {}
    d.lastHit.name, d.lastHit.from, d.lastHit.value = ability, from, value
    if sourceType ~= COMBAT_UNIT_TYPE_PLAYER and sourceType ~= COMBAT_UNIT_TYPE_PLAYER_PET then
        OnEnemyHit(ability, from, kind, value)
    end
end

-- Stuns and break free
local CC_NAMES = {
    [ACTION_RESULT_STUNNED] = "Stun", [ACTION_RESULT_KNOCKBACK] = "Knockback", [ACTION_RESULT_FEARED] = "Fear",
    [ACTION_RESULT_LEVITATED] = "Levitate", [ACTION_RESULT_CHARMED] = "Charm",
}
local CC_MERGE_MS = 1000
local BREAK_FREE_ID = 16565
local BREAK_AFTER_MS = 400     -- a stamina drop this soon after a stun ended still counts as breaking it
local BREAK_MIN_SHARE = 0.05   -- of your max stamina: a smaller drop is no break free
local lastCcAt, lastBreakAt, stunEndedAt = 0, 0, 0
local stunned = false
local ccDebug = false

local function Debug(text, ...)
    if ccDebug then TT.Msg("[cc] " .. string.format(text, ...)) end
end

local function CountCc(how)
    local now = GetFrameTimeMilliseconds()
    local same = now - lastCcAt < CC_MERGE_MS
    lastCcAt = now
    if same or not d.active then return Debug("%s (not counted)", how) end
    d.cc = d.cc + 1
    Debug("%s: stunned or knocked down #%d", how, d.cc)
end

local function CountBreak(how)
    local now = GetFrameTimeMilliseconds()
    if now - lastBreakAt < CC_MERGE_MS or not d.active then return end
    lastBreakAt, d.breaks = now, d.breaks + 1
    Debug("%s: broke free #%d", how, d.breaks)
end

local function OnStunned(isStunned)
    stunned = isStunned
    if isStunned then return CountCc("Stunned (game state)") end
    stunEndedAt = GetFrameTimeMilliseconds()
    Debug("Stun ended")
end
local function OnCcHit(_, result, isError, abilityName)
    if not isError then CountCc(string.format("%s from %s", CC_NAMES[result], Clean(abilityName))) end
end
local function OnBreakFree(_, _, isError)
    if not isError then CountBreak("Break Free cast") end
end

-- /ftank ccdebug: a chat line for each stun, break free and synergy, for testing.
function TT.CcDebug()
    ccDebug = not ccDebug
    local on = tracking and SI_FURYSTANKTOOLS_STUN_AND_SYNERGY_DEBUG_ON_EACH or SI_FURYSTANKTOOLS_STUN_AND_SYNERGY_DEBUG_ON_BUT
    TT.Msg(GetString(ccDebug and on or SI_FURYSTANKTOOLS_STUN_AND_SYNERGY_DEBUG_OFF))
end
N.OnSynergy(function(name) Debug("Synergy taken: %s", name) end)

-- Resources, casts and your own hits
-- The game tells addons of no roll dodge. It is a stamina drop of your roll dodge cost, within 2%.
local function IsRollDodge(drop)
    local _, cost = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_DODGE_COST)
    return cost ~= nil and cost > 0 and math.abs(cost / drop - 1) <= 0.02
end

local function OnStaminaDrop(drop)
    if IsRollDodge(drop) then return Count(d.casts, GetString(SI_FURYSTANKTOOLS_ROLL_DODGE)) end
    if not stunned and GetFrameTimeMilliseconds() - stunEndedAt > BREAK_AFTER_MS then return end
    local _, maxStamina = GetUnitPower("player", POWERTYPE_STAMINA)
    if maxStamina > 0 and drop >= maxStamina * BREAK_MIN_SHARE then
        CountBreak("Stamina drop while stunned")
    end
end

local function OnPower(unitTag, _, powerType, value)
    local power = d.power[powerType]
    if unitTag ~= "player" or not d.active or not power then return end
    -- Dying empties your bars; that is not resource you spent. Start fresh after you get up.
    if IsUnitDead("player") then
        power.last = nil
        return
    end
    local change = value - (power.last or value)
    power.last = value
    if change >= 0 then
        power.gained = power.gained + change
        return
    end
    power.spent = power.spent - change
    if powerType == POWERTYPE_STAMINA then OnStaminaDrop(-change) end
end

-- A slotted skill whose text offers a synergy is a synergy you gave each time you cast it: who took it is not
-- told to addons. English text only.
local synergyGiver = {}        -- ability id -> true or false
function FI.GivesSynergy(id)
    if id == 0 then return false end
    if synergyGiver[id] == nil then
        local text = string.lower(LibFury.Text.Plain(GetAbilityDescription(id, nil, "player")))
        synergyGiver[id] = string.find(text, "synergy", 1, true) ~= nil
    end
    return synergyGiver[id]
end

-- Your skills and ultimates. The last one from before the fight opened it.
local OPENER_MS = 2000
local openerName, openerAt
local function OnCast(_, _, id, slotName)
    local name = Clean(slotName)
    if name == "" then return end
    if not d.active then
        openerName, openerAt = name, GetFrameTimeMilliseconds()
        return
    end
    Count(d.casts, name)
    if FI.GivesSynergy(id) then Count(d.given, name) end
end

-- Light attacks, heavy attacks and bashes: one count per hit that landed. The game says what kind of attack a hit
-- was; a bash goes by the game's own name for it. The English names are a second way to know them.
local LANDED = { [ACTION_RESULT_DAMAGE] = true, [ACTION_RESULT_CRITICAL_DAMAGE] = true, [ACTION_RESULT_BLOCKED_DAMAGE] = true }
local BASH_NAME = Clean(GetAbilityName(21970))
local attackLabel = {}         -- ability name -> its line, or false
local function LabelOf(name, slotType)
    if slotType == ACTION_SLOT_TYPE_LIGHT_ATTACK or string.find(name, "^Light Attack") then
        return GetString(SI_LIBFURY_LIGHT_ATTACKS)
    end
    if slotType == ACTION_SLOT_TYPE_HEAVY_ATTACK or string.find(name, "^Heavy Attack") then
        return GetString(SI_FURYSTANKTOOLS_HEAVY_ATTACKS_LANDED)
    end
    return (name == "Bash" or name == BASH_NAME) and name ~= "" and GetString(SI_FURYSTANKTOOLS_BASH_LANDED)
end
local function OnYourHit(result, isError, abilityName, _, slotType)
    if isError or not d.active or not LANDED[result] then return end
    local name = Clean(abilityName)
    if attackLabel[name] == nil then attackLabel[name] = LabelOf(name, slotType) end
    if attackLabel[name] then Count(d.casts, attackLabel[name]) end
end

-- Samples, once a second
local function Share(unit, powerType, Round)
    local current, maximum = GetUnitPower(unit, powerType)
    return maximum > 0 and (Round or zo_round)(current / maximum * 100) or 0
end

local function GraphPoint(health)
    local g, dead = d.graph, IsUnitDead("player")
    g.h[#g.h + 1] = health or Share("player", POWERTYPE_HEALTH)
    -- While dead your bars read empty, so the last stamina and magicka stay.
    g.s[#g.s + 1] = dead and g.s[#g.s] or Share("player", POWERTYPE_STAMINA)
    g.m[#g.m + 1] = dead and g.m[#g.m] or Share("player", POWERTYPE_MAGICKA)
    g.dmg[#g.dmg + 1] = zo_round(d.graphDamage / (SAMPLE_MS * GRAPH_EVERY / 1000))
    g.boss[#g.boss + 1] = DoesUnitExist("boss1") and Share("boss1", POWERTYPE_HEALTH) or -1
    d.graphDamage = 0
end

local function OnDeath(unitTag, isDead)
    if unitTag ~= "player" or not isDead or not d.active then return end
    local last, unknown = d.lastHit or {}, GetString(SI_FURYSTANKTOOLS_UNKNOWN)
    d.deaths[#d.deaths + 1] = { t = Seconds(GetFrameTimeMilliseconds()), name = last.name or unknown, from = last.from or unknown,
        value = last.value or 0 }
    GraphPoint(0)              -- so the death shows on the graph
end

-- Major and Minor effects by their name in the game's language: { [name] = true or false }.
local majorMinor
local function IsMajorMinor(name)
    if not majorMinor then
        majorMinor = {}
        for _, effect in ipairs(Roles.EFFECTS) do
            majorMinor[Roles.EffectName(effect[1])] = string.find(effect[1], "^M[ai][jn]or ") ~= nil
        end
    end
    if majorMinor[name] == nil then
        majorMinor[name] = string.find(name, "^Major ") ~= nil or string.find(name, "^Minor ") ~= nil
    end
    return majorMinor[name]
end
FI.IsMajorMinor = IsMajorMinor

-- One living group member: the Major and Minor buffs on them, and those of your sets.
local function SampleMember(tag)
    local member = Clean(GetUnitName(tag))
    d.members[member] = (d.members[member] or 0) + 1
    d.accounts[member] = d.accounts[member] or GetUnitDisplayName(tag)
    for name in pairs(FR.Names(tag)) do
        if IsMajorMinor(name) then
            local byMember = d.group[name] or {}
            d.group[name], byMember[member] = byMember, (byMember[member] or 0) + 1
        end
    end
    local has = FR.Names(tag, true)
    for _, set in ipairs(d.sets) do
        set.groupLooks = set.groupLooks + 1
        if has[set.name] then set.onGroup = set.onGroup + 1 end
    end
end

-- Which debuffs on the enemy were yours at least once: What to fix names only these.
local function SampleMine(tag, mine)
    for _, e in ipairs(FR.Buffs(tag)) do
        if e.byMe then mine[e.name] = true end
    end
end

local function CountEffects(tag, list, into)
    local names = FR.Names(tag)
    for _, name in ipairs(list) do
        if names[Roles.EffectName(name)] then into[name] = (into[name] or 0) + 1 end
    end
end

local function SampleEffects(tag, list, into, field)
    CountEffects(tag, list, into)
    local plain = FR.Names(tag, true)
    for _, set in ipairs(d.sets) do
        if plain[set.name] then set[field] = set[field] + 1 end
    end
end

-- A boss is in the fight from its first lost health, while it lives and is there. These four show even at 0%.
local function SampleDebuffs(tag, name)
    local boss = d.bossOf[name]
    if IsUnitDead(tag) or not boss and Share(tag, POWERTYPE_HEALTH, math.floor) >= 100 then return end
    if not boss then
        boss = { name = name, looks = 0, mine = {},
            debuffs = { ["Major Breach"] = 0, ["Minor Breach"] = 0, ["Minor Vulnerability"] = 0, ["Off Balance"] = 0 } }
        d.bossOf[name], d.bosses[#d.bosses + 1] = boss, boss
    end
    boss.looks = boss.looks + 1
    CountEffects(tag, FI.DEBUFFS, boss.debuffs)
    SampleMine(tag, boss.mine)
end

-- Bosses with the same name are told apart by a number.
local function SampleBosses()
    local seen = {}
    for _, tag in ipairs(FR.BOSSES) do
        if DoesUnitExist(tag) then
            local name = Clean(GetUnitName(tag))
            seen[name] = (seen[name] or 0) + 1
            SampleDebuffs(tag, seen[name] > 1 and name .. " " .. seen[name] or name)
        end
    end
end

-- Not in trash next to a boss that only stands there: that has no kill and no wipe.
local function SampleBoss()
    if not FR.BossName() or not DoesUnitExist("boss1") then return end
    -- Rounded down, so a boss at 99.6% reads 99%.
    d.bossLast, d.bossName = Share("boss1", POWERTYPE_HEALTH, math.floor), d.bossName or Clean(GetUnitName("boss1"))
end

local function SampleLowest()
    local magicka, magickaMax = GetUnitPower("player", POWERTYPE_MAGICKA)
    local stamina, staminaMax = GetUnitPower("player", POWERTYPE_STAMINA)
    if magickaMax > staminaMax then stamina, staminaMax = magicka, magickaMax end
    if staminaMax > 0 and not IsUnitDead("player") then
        d.lowest = math.min(d.lowest, stamina / staminaMax)
    end
end

local function Sample()
    if not d.active or not IsUnitInCombat("player") then return end
    sampleCount = sampleCount + 1
    SampleBoss()
    SampleBosses()
    SampleLowest()
    d.looks = d.looks + 1
    SampleEffects("player", FI.BUFFS, d.buffs, "onYou")
    local target = FR.Target()
    if target then
        d.targetLooks, d.targetName = d.targetLooks + 1, Clean(GetUnitName(target))
        SampleEffects(target, FI.DEBUFFS, d.debuffs, "onTarget")
        SampleMine(target, d.mine)
    end
    for index = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(index)
        if tag and DoesUnitExist(tag) and IsUnitOnline(tag) and not IsUnitDead(tag) then SampleMember(tag) end
    end
    if sampleCount % GRAPH_EVERY == 0 then GraphPoint() end
end
local Loop = FR.Every(SAMPLE_MS, Sample)

-- The record: plain numbers and texts
-- The first `count` of a list by a field, as copies, and how many there were.
local function Top(map, field, count)
    local list, top = {}, {}
    for _, entry in pairs(map) do list[#list + 1] = entry end
    table.sort(list, function(a, b) return (a[field] or 0) > (b[field] or 0) end)
    for index = 1, math.min(#list, count) do top[index] = ZO_ShallowTableCopy(list[index]) end
    return top, #list
end

-- Averages of runs of points, or with `lowest` the lowest of each run.
local function Shrink(values, lowest)
    if #values <= GRAPH_POINTS then return ZO_ShallowTableCopy(values) end
    local out, step = {}, #values / GRAPH_POINTS
    for index = 1, GRAPH_POINTS do
        local first = math.floor((index - 1) * step) + 1
        local last = math.max(math.floor(index * step), first)
        local sum, low = 0, values[first]
        for at = first, last do sum, low = sum + values[at], math.min(low, values[at]) end
        out[index] = lowest and low or zo_round(sum / (last - first + 1))
    end
    return out
end

-- The Major and Minor buffs on your group: the average over the members, and who had each one least.
local function GroupBuffs()
    local list = {}
    for name, byMember in pairs(d.group) do
        local sum, count, lowName, low = 0, 0, nil, 2
        for member, looks in pairs(d.members) do
            local share = (byMember[member] or 0) / looks
            sum, count = sum + share, count + 1
            if share < low then low, lowName = share, member end
        end
        list[#list + 1] = { name = name, avg = sum / count, low = low, lowName = lowName, lowAccount = d.accounts[lowName] }
    end
    return (Top(list, "avg", TOP_GROUP))
end

local function SetUptimes()
    local list = {}
    local function Up(n, looks) return looks > 0 and n / looks or nil end
    for i, set in ipairs(d.sets) do
        list[i] = { name = set.name, worn = set.worn, max = set.max, onTarget = Up(set.onTarget, d.targetLooks),
            onYou = Up(set.onYou, d.looks), onGroup = Up(set.onGroup, set.groupLooks) }
    end
    return list
end

-- mine = the names of effects that were yours, or nil.
local function Uptimes(names, counts, looks, mine)
    if looks == 0 then return nil end
    local list = {}
    for _, name in ipairs(names) do
        if counts[name] then
            list[#list + 1] = { name = name, up = counts[name] / looks, mine = mine and mine[Roles.EffectName(name)] }
        end
    end
    return list
end

-- The debuffs on each boss, for a fight with two or more. What one boss had shows on the others too, at 0%.
local function BossDebuffs()
    if #d.bosses < 2 then return nil end
    local any, list = {}, {}
    for _, boss in ipairs(d.bosses) do
        for name in pairs(boss.debuffs) do any[name] = 0 end
    end
    for i, boss in ipairs(d.bosses) do
        local counts = ZO_ShallowTableCopy(any)
        ZO_ShallowTableCopy(boss.debuffs, counts)
        list[i] = { name = boss.name, debuffs = Uptimes(FI.DEBUFFS, counts, boss.looks, boss.mine) }
    end
    return list
end

-- Every Battle Box line that a tank has.
local function Lines(c, now)
    local list = {}
    for _, line in ipairs(TT.HudLines("live")) do
        if line.role == nil or line.role == "tank" then
            local text, color = line.value(c, now, TT.Theme)
            list[#list + 1] = { key = line.key, text = text, color = color or "GOOD" }
        end
    end
    return list
end

local function Drops(fight, now)
    local list = {}
    for i, drop in ipairs(Ta.Drops(fight, now)) do
        list[i] = { name = drop.name, at = math.max((drop.fromMs - d.startMs) / 1000, 0), len = (drop.toMs - drop.fromMs) / 1000,
            open = drop.open }
    end
    return list
end

-- Whole sentences for one and for more taunts and mobs, so each language can say them its own way.
local NOTES = { { SI_FURYSTANKTOOLS_LONG_1_TAUNT_CAST_ON_1_MOB, SI_FURYSTANKTOOLS_LONG_1_TAUNT_CAST_ON_N_MOBS },
    { SI_FURYSTANKTOOLS_LONG_N_TAUNTS_CAST_ON_1_MOB, SI_FURYSTANKTOOLS_LONG_N_TAUNTS_CAST_ON_N_MOBS } }

local function AddTaunts(snap, now)
    local fight = Ta.Fight()
    local mobs, stop = {}, fight.endMs or now
    for _, mob in pairs(fight.mobs) do mobs[#mobs + 1] = mob end
    table.sort(mobs, function(a, b) return a.firstMs < b.firstMs end)
    snap.taunts, snap.moreMobs = {}, math.max(#mobs - TOP_MOBS, 0)
    for i = 1, math.min(#mobs, TOP_MOBS) do
        local mob = mobs[i]
        local up = mob.upMs + (mob.since and now - mob.since or 0)
        snap.taunts[i] = { name = mob.name, dead = mob.dead, up = zo_clamp(up / math.max(Ta.Span(mob, stop), 1), 0, 1),
            losses = #Ta.Drops({ mobs = { mob }, endMs = fight.endMs }, now), immunes = mob.immunes }
    end
    local first = Ta.First(fight)
    local details = snap.details
    details.taunts = fight.taunts
    details.tauntFirst = first and math.max((first - d.startMs) / 1000, 0)
    details.tauntDrops = Drops(fight, now)
    if #mobs == 0 then return end
    local note = NOTES[fight.taunts == 1 and 1 or 2][#mobs == 1 and 1 or 2]
    snap.tauntNote = string.format(GetString(note), GetString(going and SI_FURYSTANKTOOLS_GOING_ON or SI_FURYSTANKTOOLS_OVER),
        LibFury.Clock(stop - fight.startMs), fight.taunts, #mobs)
    if fight.misses > 0 then
        snap.tauntNote = snap.tauntNote .. string.format(GetString(SI_FURYSTANKTOOLS_MORE_DID_NOT_LAND), fight.misses)
    end
end

local function Details(c, ms)
    local g, stamina, magicka = d.graph, d.power[POWERTYPE_STAMINA], d.power[POWERTYPE_MAGICKA]
    local abilities, moreAbilities = Top(d.abilities, "total", TOP_ABILITIES)
    local took = {}
    for name, entry in pairs(c.took) do took[#took + 1] = { name = name, n = entry.n } end
    return {
        started = true, result = d.result, seconds = math.max(ms / 1000, 1), lowest = d.lowest,
        hit = ZO_ShallowTableCopy(d.hit), big = ZO_DeepTableCopy(d.big), deaths = ZO_DeepTableCopy(d.deaths),
        abilities = abilities, moreAbilities = moreAbilities, enemies = Top(d.enemies, "total", TOP_ENEMIES),
        healers = Top(d.healers, "total", TOP_HEALERS), casts = Top(d.casts, "n", TOP_CASTS),
        cc = d.cc, breaks = d.breaks, synergies = Top(took, "n", TOP_SYNERGIES), given = Top(d.given, "n", TOP_SYNERGIES),
        stamina = { spent = stamina.spent, gained = stamina.gained }, magicka = { spent = magicka.spent, gained = magicka.gained },
        sets = SetUptimes(), group = GroupBuffs(), groupSize = NonContiguousCount(d.members),
        graph = { h = Shrink(g.h, true), s = Shrink(g.s, true), m = Shrink(g.m, true), dmg = Shrink(g.dmg), boss = Shrink(g.boss) },
    }
end

local function Snapshot(now)
    local c = N.Fight()
    local ms, missed = N.Ms(c, now), {}
    for i, miss in ipairs(c.miss.recent) do missed[i] = string.format("%s %s", miss.name, LibFury.Num(miss.value)) end
    local snap = { ms = ms, zone = c.zone, boss = c.boss, lines = Lines(c, now), missed = missed, misses = c.miss.count,
        biggestMissed = c.miss.count > 0 and c.miss.biggest or nil, details = Details(c, ms),
        buffs = Uptimes(FI.BUFFS, d.buffs, d.looks), debuffs = Uptimes(FI.DEBUFFS, d.debuffs, d.targetLooks, d.mine),
        bosses = BossDebuffs() }
    AddTaunts(snap, now)
    return snap
end

-- What is known of the last fight, or of the one you are in, for the Setup check. Second result: it goes on.
function FI.Last()
    if going then d.ms = N.Ms(N.Fight(), GetFrameTimeMilliseconds()) end
    return d, going
end

-- The fight you are in, for the Fights tab.
function FI.Live(now) return going and Snapshot(now) or nil end

-- When fights are read
local FEEDS = { hitOnPlayer = OnHitOnYou, stamina = OnPower, magicka = OnPower, cast = OnCast, death = OnDeath,
    playerDamage = OnYourHit, stunned = OnStunned }
local listening = false
local function Listen(on)
    if on == listening then return end
    listening = on
    for feed, fn in pairs(FEEDS) do
        if on then FR.On(NAME, feed, fn) else FR.Off(NAME, feed) end
    end
    if not on then
        for result in pairs(CC_NAMES) do EVENT_MANAGER:UnregisterForEvent(NAME .. result, EVENT_COMBAT_EVENT) end
        EVENT_MANAGER:UnregisterForEvent(NAME .. "BreakFree", EVENT_COMBAT_EVENT)
        Loop(false)
        d.active, going = false, false
        return
    end
    stunned = IsPlayerStunned()
    for result in pairs(CC_NAMES) do
        EVENT_MANAGER:RegisterForEvent(NAME .. result, EVENT_COMBAT_EVENT, OnCcHit)
        EVENT_MANAGER:AddFilterForEvent(NAME .. result, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result,
            REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    end
    EVENT_MANAGER:RegisterForEvent(NAME .. "BreakFree", EVENT_COMBAT_EVENT, OnBreakFree)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "BreakFree", EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, BREAK_FREE_ID,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
end

local function InPvP() return IsPlayerInAvAWorld() or IsActiveWorldBattleground() end

-- Asked with every change of a setting and at every start of a fight: which of the shared numbers a fight needs.
N.User(function(Want)
    local sv = TT.SV()
    local needed = sv ~= nil and TT.Fights.Needed() and not (sv.fightOffPvP and InPvP())
    tracking = needed and TT.Fights.Keeps()
    if tracking then
        for _, part in ipairs({ "time", "taken", "levels", "debuffs", "taunts", "took" }) do Want(part, sv.missPercent) end
    end
    return needed
end)
N.OnWants(function() Listen(tracking) end)

local function ReadSets()
    local list = {}
    for i, set in ipairs(LibFury.Loadout.Sets()) do
        list[i] = { name = set.name, worn = math.min(set.worn, set.max), max = set.max, onTarget = 0, onYou = 0, onGroup = 0,
            groupLooks = 0 }
    end
    return list
end

local function Begin(startMs)
    if not tracking then return end
    d, going, sampleCount = NewDetails(startMs), true, 0
    d.sets = ReadSets()
    if openerName and GetFrameTimeMilliseconds() - openerAt <= OPENER_MS then Count(d.casts, openerName) end
    openerName = nil
    for powerType, power in pairs(d.power) do power.last = GetUnitPower("player", powerType) end
    Loop(true)
end

-- Out of combat: how the boss fight ended, as far as it can be seen.
local function Pause()
    d.active = false
    if not d.bossName then return end
    local there = DoesUnitExist("boss1")
    local health = there and Share("boss1", POWERTYPE_HEALTH, math.floor) or d.bossLast or 100
    if (there and (IsUnitDead("boss1") or health == 0)) or (not there and health <= NEARLY_DEAD) then
        d.result = GetString(SI_FURYSTANKTOOLS_KILLED)
    else
        d.result = string.format(GetString(SI_FURYSTANKTOOLS_WIPE_OR_RESET_AT), d.bossLast or 100)
    end
end

-- One frame later: the taunt tracker ends its part of the fight first.
local function Finish()
    going = false
    Loop(false)
    if d.active then Pause() end
    zo_callLater(function()
        local snap = Snapshot(GetFrameTimeMilliseconds())
        d.ms = snap.ms
        if snap.ms < SHORTEST_MS then return end
        snap.trk = TT.Trk.Report()
        TT.Fights.Ended(FR.Record(snap, snap.ms, snap.zone, snap.boss))
    end, 0)
end

local ON = {
    start = Begin,
    out = function() if going then Pause() end end,
    back = function() if going then d.active, d.result = true, nil end end,
    ["end"] = function() if going then Finish() end end,
}
N.OnFight(function(what, startMs) ON[what](startMs) end)

FI.Refresh = N.Refresh
