RotationHelper = RotationHelper or {}
local RH = RotationHelper
local Damage = {}
RH.Damage = Damage

-- Measures what each slotted skill really deals in this game, and how soon
-- the current target will die, so that long DoTs can be skipped near the end
-- of a fight (the automatic rotation's execute rule, see Engine).
--
-- Per skill (kept in the saved variables, so data carries over to the next
-- fight): casts, damage in the first second after a cast ("upfront": the
-- hit itself, a charge, the first tick), the rest ("sustained": ticks while
-- the effect runs) and how long the effect was running for that damage.

local UPFRONT = 1.0          -- damage this soon after a cast belongs to its hit
local DECAY_AT = 80          -- halve old data beyond this many casts (stay current)
local TTK_WINDOW, TTK_MIN = 12, 3 -- health samples kept / needed (seconds)
local SAMPLE_STEP = 0.25 -- seconds between kept health samples
local LARGE_TARGET = 2000000 -- health of the fight's own target where State cannot tell (boss, dummy)
local STATS_VERSION = 4
local MAELSTROM_BONUS = 0.12 -- Maelstrom greatsword: +12% direct damage while Stampede's area is up
-- Set procs that fire when a corpse is consumed belong to the skill that
-- consumed it (Combat Metrics: Corpseburster 227072, 12.7% of a fight).
local CORPSE_PROCS = { [227072] = true }
local CORPSE_PROC_WINDOW = 2
-- A successful opener can be confirmed before ESO reports entering combat.
local OPENER_WINDOW = 0.35
local DAMAGING = {blastbones = true, ultimate = true, dot = true, burst = true,
    execute = true, spammable = true}
local TIMED_KINDS = {dot = true, summon = true, buff = true}

Damage.UPFRONT, Damage.MAELSTROM_BONUS = UPFRONT, MAELSTROM_BONUS

local function Call(fn, ...)
    if type(fn) == "function" then
        local ok, a, b, c, d = pcall(fn, ...)
        if ok then return a, b, c, d end
    end
end

local function Now()
    return Call(GetFrameTimeSeconds) or ((Call(GetGameTimeMilliseconds) or 0) / 1000)
end

local function Normalize(value)
    value = tostring(value or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%^.*$", "")
    value = value:match("^%s*(.-)%s*$") or ""
    return Call(zo_strlower, value) or string.lower(value)
end

local function IsResult(result, first, second, third, fourth)
    return result ~= nil and (result == first or result == second or result == third or result == fourth)
end

local function Stats()
    local saved = RH.saved
    if not saved then
        Damage.memory = Damage.memory or {}
        return Damage.memory
    end
    -- Version 2 knows the Combat Metrics damage IDs (Blastbones' explosion,
    -- the Archer's Deathbolt, Corpseburster). Earlier data missed them.
    -- Version 3 counts critical DoT ticks; earlier data undervalued every DoT.
    -- Version 4 (0.11.116) learns skills from boss and dummy fights only: in
    -- the older sums a DoT on dying trash looked worthless (Poison Injection
    -- 6k a cast). The damage per second and the tick times are kept.
    local stats = saved.damageStats
    if not stats or stats.version ~= STATS_VERSION then
        local keep = stats and stats.version == 3 and stats or {}
        saved.damageStats = { version = STATS_VERSION, all = keep.all, direct = keep.direct, ticks = keep.ticks }
    end
    return saved.damageStats
end

local lastCast, learned, skillNames = {}, {}, nil
local fight = nil

local function NewEntry() return { casts = 0, upfront = 0, sustained = 0, active = 0 } end

local function Entry(key)
    local stats = Stats()
    stats.skills = stats.skills or {}
    local entry = stats.skills[key]
    if not entry then
        entry = NewEntry()
        stats.skills[key] = entry
    end
    return entry
end

-- 0.11.116: where a cast and its damage are written down. A fight counts
-- once its target is known to be a boss or a parse dummy; until then the
-- numbers wait in the fight, and a fight that never was one drops them.
local BIG_WAIT = 8 -- a boss that shows up later than this began as trash
local function Book(key)
    if not fight or fight.big then return Entry(key) end
    local held = fight.held[key]
    if not held then
        held = NewEntry()
        fight.held[key] = held
    end
    return held
end

local function MarkBigFight(now)
    if not fight or fight.big then return end
    if now - fight.start <= BIG_WAIT then
        for key, held in pairs(fight.held) do
            local entry = Entry(key)
            for field, value in pairs(held) do entry[field] = (entry[field] or 0) + value end
        end
    else
        -- What was cast among the trash is not measured any further.
        for _, record in pairs(lastCast) do record.stale = true end
    end
    fight.big, fight.held = true, {}
end
Damage.MarkBigFight = MarkBigFight
local MODEL_REFRESH = 0.5
local modelCache = { at = 0 }
local executeFacts = {}
local target = { samples = {} }

function Damage.Reset()
    lastCast, learned, skillNames, fight = {}, {}, nil, nil
    modelCache = { at = 0 }
    target = { samples = {} }
end

-- The bars changed: re-learn which ability IDs belong to which skill.
function Damage.ForgetIds()
    learned, skillNames = {}, nil
    modelCache = { at = 0 }
    Damage.ForgetFacts()
end

-- Wipes the measurements kept between sessions (/rh hasar sıfırla).
function Damage.Clear()
    local stats = Stats()
    stats.skills, stats.direct, stats.all, stats.ticks, stats.status = {}, nil, nil, nil, nil
    modelCache = { at = 0 }
    Damage.lastFight = nil
    Damage.Reset()
end

-- Seconds of a cast's effect that count as "sustained" time.
local function SustainedTime(record, untilTime)
    local span = math.min(record.duration or 0, math.max(0, untilTime - record.at))
    return math.max(0, span - UPFRONT)
end

-- 0.11.48: when each DoT's ticks land, measured from its cast. Kept apart
-- from the damage sums (those are halved to stay current; a time is not).
--   last   = latest tick seen after a cast (seconds)
--   period = shortest gap between two of its ticks
--   done   = a cast outlived "last + period" without another tick, so "last"
--            really is the final tick and not just the last one before a recast
local TICK_GAP_MIN, TICK_GRACE = 0.4, 0.3
local function TickEntry(key, create)
    local stats = Stats()
    if not stats.ticks then
        if not create then return nil end
        stats.ticks = {}
    end
    local entry = stats.ticks[key]
    if not entry and create then
        entry = { casts = 0 }
        stats.ticks[key] = entry
    end
    return entry
end

local function NoteTick(key, record, now, hitValue)
    local offset = now - record.at
    if offset <= 0 or offset > (record.duration or 0) + 1 then return end
    local entry = TickEntry(key, true)
    -- What one tick deals on average (0.11.51), kept current like the sums.
    entry.damage, entry.count = (entry.damage or 0) + (hitValue or 0), (entry.count or 0) + 1
    if entry.count > 400 then entry.damage, entry.count = entry.damage / 2, entry.count / 2 end
    if record.tickAt and now - record.tickAt >= TICK_GAP_MIN then
        local gap = now - record.tickAt
        if not entry.period or gap < entry.period then entry.period = gap end
    end
    if not record.tickAt or now - record.tickAt >= TICK_GAP_MIN then record.tickAt = now end
    if not entry.last or offset > entry.last + TICK_GRACE then
        entry.last, entry.done = offset, nil
    elseif offset > entry.last then
        entry.last = offset
    end
    record.ticked = true
end

-- The next cast came: did this one outlive its last known tick by a period?
local function CloseTicks(key, record, untilTime)
    local entry = record.ticked and TickEntry(key)
    if not entry then return end
    entry.casts = (entry.casts or 0) + 1
    if entry.last and entry.period and untilTime - record.at > entry.last + entry.period + TICK_GRACE then
        entry.done = true
    end
end

-- Seconds after its cast at which the skill's final tick lands (nil while
-- that is not known), whether that is certain, and one tick's average damage. Until a cast has shown where the ticks stop, one more
-- tick is expected if it still fits into the duration.
function Damage.LastTick(key, duration)
    local entry = TickEntry(key)
    if not entry or not entry.last or (entry.casts or 0) < 2 then return nil end
    local value = (entry.count or 0) > 0 and entry.damage / entry.count or nil
    if entry.done or not entry.period then return entry.last, entry.done == true, value end
    if entry.last + entry.period <= (duration or 0) + 0.25 then
        -- Wait just past it, so that its absence can be noticed.
        return entry.last + entry.period + TICK_GRACE, false, value
    end
    return entry.last, true, value
end

local function CloseWindow(key, untilTime, recast)
    local record = lastCast[key]
    if not record or record.closed or record.undone then return end
    if recast then CloseTicks(key, record, untilTime) end
    record.closed = true
    if record.stale then return end
    local entry = Book(key)
    entry.active = entry.active + SustainedTime(record, untilTime)
end

local function Decay(entry)
    if entry.casts > DECAY_AT then
        for field, value in pairs(entry) do entry[field] = value / 2 end
    end
end

local function FightRow(key, skill)
    if not fight then return end
    local row = fight.skills[key]
    if not row then
        skill = skill or lastCast[key]
        if not skill then
            for _, candidate in ipairs((RH.State and RH.State.skills) or {}) do
                if candidate.key == key then skill = candidate; break end
            end
        end
        row = {name = skill and skill.name or key, bar = skill and skill.bar,
            kind = skill and skill.kind, casts = 0, damage = 0}
        fight.skills[key] = row
    end
    return row
end

local function FightCast(key, record)
    local row = FightRow(key, record)
    record.fight, record.row = fight, row
    record.previousFirst, record.previousLast = row.first, row.last
    row.casts, row.last = row.casts + 1, record.at
    if row.casts == 1 then row.first = record.at end
    if #fight.sequence < 400 then
        record.sequence = {t = math.max(0, math.floor((record.at - fight.start) * 100 + 0.5) / 100), key = key}
        fight.sequence[#fight.sequence + 1] = record.sequence
    end
end

-- A new (counted) cast of a slotted skill.
function Damage.OnCast(skill, at)
    if not skill or not skill.key then return end
    at = at or Now()
    CloseWindow(skill.key, at, true)
    local entry = Book(skill.key)
    entry.casts = entry.casts + 1
    Decay(entry)
    local record = {at = at, duration = (skill.toggle and 0) or (skill.duration or 0),
        name = skill.name, bar = skill.bar, kind = skill.kind,
        canStartCombat = not skill.toggle and DAMAGING[skill.kind] == true}
    lastCast[skill.key] = record
    if fight then FightCast(skill.key, record) end
end

-- A counted cast turned out to have failed (an error before any proof).
function Damage.OnUndo(key)
    local record = key and lastCast[key]
    if record and record.undone then return end
    if record then
        record.undone = true
        if fight and record.fight == fight then
            local row = record.row
            row.casts = math.max(0, row.casts - 1)
            row.first, row.last = record.previousFirst, record.previousLast
            for index, item in ipairs(fight.sequence) do
                if item == record.sequence then table.remove(fight.sequence, index); break end
            end
        end
    end
    if not key or record and record.stale then return end
    local entry = Book(key)
    if entry.casts > 0 then entry.casts = entry.casts - 1 end
end

function Damage.OnRevive(key)
    if not key then return end
    local record = lastCast[key]
    if record and not record.undone then return end
    if not (record and record.stale) then
        local entry = Book(key)
        entry.casts = entry.casts + 1
    end
    if record then
        record.undone = false
        if fight and record.fight == fight then
            local row = record.row
            row.casts, row.last = row.casts + 1, record.at
            if row.casts == 1 then row.first = record.at end
            if record.sequence and #fight.sequence < 400 then
                local index = #fight.sequence + 1
                while index > 1 and fight.sequence[index - 1].t > record.sequence.t do index = index - 1 end
                table.insert(fight.sequence, index, record.sequence)
            end
        end
    end
end

-- 0.11.116: what the tooltips say about a skill (SkillFacts in
-- SkillCatalogData.lua), read once per ability ID ---------------------------------
-- The status effects' own damage; Burning (18084), Poisoned (21929) and
-- Hemorrhaging (148801) are over time or smaller and follow from these.
local STATUS_HITS = { [148800] = true, [21487] = true, [148797] = true, [21481] = true, [21925] = true }
local DAMAGE_TYPES = { Magic = "M", Physical = "P", Flame = "F", Frost = "C", Shock = "S", Poison = "V",
    Disease = "D", Bleed = "B" }
local STATUS_NAMES = { { "Burning", "F" }, { "Chill", "C" }, { "Concussion", "S" }, { "Sunder", "P" }, { "Hemorrhaging", "B" },
    { "Poisoned", "V" }, { "Diseased", "D" }, { "Overcharged", "M" } }
local factsById, factIdsByName = {}, nil

local function ParseFacts(text)
    local facts = { hits = {}, sure = {}, buffs = {} }
    for part in text:gmatch("%S+") do
        local damage, count, kind, area, rest = part:match("^(%d+)x?(%d*)(%u)(%*?)(.*)$")
        if damage then
            local item = { damage = tonumber(damage), count = tonumber(count) or 1, kind = kind, area = area == "*" }
            local seconds = rest:match("^/([%d%.]+)$")
            if seconds then
                item.seconds = tonumber(seconds)
                facts.dot = item
            else
                item.at = tonumber(rest:match("^@([%d%.]+)$")) or 0
                facts.hits[#facts.hits + 1] = item
            end
        elseif part:sub(1, 1) == "!" then facts.sure[#facts.sure + 1] = part:sub(2)
        elseif part:sub(1, 1) == "%" then facts.hitChance = tonumber(part:sub(2)) / 100
        elseif part:sub(1, 1) == "~" then facts.tickChance = tonumber(part:sub(2)) / 100
        elseif part:sub(1, 1) == "^" then facts.proc = tonumber(part:sub(2))
        elseif part:sub(1, 1) == "<" then
            local limit, value, mark = part:match("^<(%d+):(%d+)(%a?)")
            if mark == "" or mark == "f" then
                facts.execute = { limit = tonumber(limit), bonus = tonumber(value) / 100, flat = mark == "f" }
            else
                facts.boom = { limit = tonumber(limit), damage = tonumber(value), kind = mark }
            end
        elseif part:sub(1, 1) == "+" then
            local name, amount, seconds = part:match("^%+(%a+)(%d*):(%d+)$")
            facts.buffs[#facts.buffs + 1] = { name = name, amount = tonumber(amount), seconds = tonumber(seconds) }
        elseif part == "manual" then facts.manual = true
        else
            local name, value, seconds = part:match("^(%a+)(%d+):?(%d*)$")
            if name == "se" then facts.spread = { count = tonumber(value), seconds = tonumber(seconds) }
            elseif name then facts[name] = tonumber(value) / 100 end
        end
    end
    return facts
end

-- A skill the table does not know (a scribed one, a new one): its damage
-- numbers from the English tooltip, brought to the table's scale by a slotted
-- skill that is in both.
local function PlainText(id)
    local text = Call(GetAbilityDescription, id, nil, "player")
    -- 0.11.117: a scribed skill may only name its damage in its scripts.
    if type(text) == "string" and not text:find(" Damage") and RH.SkillCatalog and RH.SkillCatalog.ScribedText then
        local scripts = Call(RH.SkillCatalog.ScribedText, id)
        if type(scripts) == "string" then text = text .. "\n" .. scripts end
    end
    return type(text) == "string" and text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("(%d),(%d%d%d)", "%1%2") or ""
end

local function TooltipScale()
    for _, skill in ipairs((RH.State and RH.State.skills) or {}) do
        local text = RH.SkillFacts and (RH.SkillFacts[skill.id or 0] or RH.SkillFacts[skill.baseId or 0])
        local known, count = (text or ""):match("^(%d+)x?(%d*)%u%*?")
        local live = known and text:match("^%d+x?%d*%u%*?(%S?)") == "" and PlainText(skill.id):match("(%d+) %a+ Damage")
        if live then return tonumber(known) / (tonumber(count) or 1) / tonumber(live) end
    end
    return 1
end

local function ReadTooltip(id)
    local text = PlainText(id)
    local facts = { hits = {}, sure = {}, buffs = {}, read = true }
    local scale, from = nil, 1
    while true do
        local _, finish, damage, kind = text:find("(%d+) (%a+) Damage", from)
        if not finish then break end
        from = finish + 1
        kind = DAMAGE_TYPES[kind]
        if kind then
            -- What follows it, up to the next number or the sentence's end.
            local rest = text:sub(from)
            local cut = math.min(rest:find("%.%s") or #rest + 1, rest:find("%d+ %a+ Damage") or #rest + 1)
            rest = rest:sub(1, cut - 1)
            scale = scale or TooltipScale()
            local over, every = rest:match(" over (%d+%.?%d*) second"), rest:match(" every (%d*%.?%d*) ?second")
            local item = { damage = tonumber(damage) * scale, count = 1, kind = kind, at = 0 }
            if every then
                item.seconds = tonumber(rest:match(" for (%d+%.?%d*) second") or 10)
                item.count = math.max(1, math.floor(item.seconds / math.max(0.2, tonumber(every) or 1)))
                item.damage = item.damage * item.count
            elseif over then
                item.seconds = tonumber(over)
                item.count = math.max(1, math.floor(item.seconds / 2))
            end
            if item.seconds then facts.dot = facts.dot or item
            elseif #facts.hits == 0 then facts.hits[1] = item end
        end
    end
    -- "Afflicts enemies with the Concussion, Sundered, and Hemorrhaging status
    -- effects" (Assassin's Misery on Trample and Elemental Explosion).
    for sentence in text:gmatch("[^%.]+") do
        if sentence:find("fflict") and not sentence:find("[Ii]f ") and not sentence:find("chance") and not sentence:find("afflicted by") then
            for _, status in ipairs(STATUS_NAMES) do
                if sentence:find(status[1], 1, true) then facts.sure[#facts.sure + 1] = status[2] end
            end
        end
    end
    return (facts.dot or facts.hits[1]) and facts or false
end

-- 0.11.122 (fight review): a scribed skill's buff depends on its affix script,
-- so the table cannot hold it. Shattering Knife "Grants you Minor Force for 20
-- seconds"; unknown, Barbed Trap was paid for the same buff and still asked
-- for 3.4 s before the end.
local SCRIPT_BUFFS = { ["Minor Force"] = "force", ["Minor Berserk"] = "berserk" }
local function AddScriptBuffs(id, facts)
    if not facts then return end
    facts.read = true -- another script, another buff: read again (ForgetFacts)
    local text = RH.SkillCatalog and RH.SkillCatalog.ScribedText and Call(RH.SkillCatalog.ScribedText, id)
    if type(text) ~= "string" then return end
    text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    for name, buff in pairs(SCRIPT_BUFFS) do
        local seconds = tonumber(text:match("[Gg]rants? you " .. name .. " for (%d+%.?%d*) second"))
        if seconds then facts.buffs[#facts.buffs + 1] = { name = buff, seconds = seconds } end
    end
end

function Damage.Facts(skill)
    if not skill or not skill.id then return nil end
    local known = factsById[skill.id]
    if known ~= nil and not (known and skill.craftedId and not known.read) then return known or nil end
    local data = RH.SkillFacts or {}
    local text = data[skill.id] or data[skill.baseId or 0]
    if not text and GetAbilityName and not skill.craftedId then
        if not factIdsByName then
            factIdsByName = {}
            for id in pairs(data) do
                local name = Normalize(Call(GetAbilityName, id))
                if name ~= "" then factIdsByName[name] = id end
            end
        end
        text = data[factIdsByName[Normalize(skill.name or Call(GetAbilityName, skill.id))] or 0]
    end
    factsById[skill.id] = text and ParseFacts(text) or ReadTooltip(skill.id)
    if skill.craftedId then AddScriptBuffs(skill.id, factsById[skill.id]) end
    return factsById[skill.id] or nil
end

-- A scribed skill keeps its ID when its scripts change. (The names stay: to
-- look all of them up again at every Skull of a Necromancer cost 280 calls.)
function Damage.ForgetFacts()
    for id, facts in pairs(factsById) do if facts == false or facts.read then factsById[id] = nil end end
end

-- How much harder the skill hits at this target health (1 = as usual).
local function ExecuteFactor(facts, health)
    local execute = facts and facts.execute
    if not execute or type(health) ~= "number" or health >= execute.limit then return 1 end
    return 1 + execute.bonus * (execute.flat and 1 or 1 - health / execute.limit)
end
Damage.ExecuteFactor = ExecuteFactor

-- The reticle target's health percent, as last read.
local function TargetPercent()
    if type(target.current) ~= "number" or not target.maximum or target.maximum <= 0 then return nil end
    return target.current * 100 / target.maximum
end

local ID_FIELDS = { "damageIds", "effectIds", "combatEffectIds", "targetEffectIds", "playerEffectIds", "skullStacks" }

local skillsByKey = {}
local function FactsOf(key)
    local skill = skillsByKey[key]
    return skill and Damage.Facts(skill) or nil
end

local function IndexSkills()
    skillNames, skillsByKey = {}, {}
    for _, skill in ipairs((RH.State and RH.State.skills) or {}) do
        if skill.key then skillsByKey[skill.key] = skill end
        if skill.id and learned[skill.id] == nil then learned[skill.id] = skill.key end
        if skill.baseId and learned[skill.baseId] == nil then learned[skill.baseId] = skill.key end
        for _, field in ipairs(ID_FIELDS) do
            for _, id in ipairs(skill[field] or {}) do
                if learned[id] == nil then learned[id] = skill.key end
            end
        end
        local name = Normalize(skill.name)
        if name ~= "" then skillNames[#skillNames + 1] = { name = name, key = skill.key } end
    end
end

-- Which slotted skill a damage event belongs to: its IDs, then its name
-- (DoT ticks and pets often use another ID but the skill's own name).
function Damage.Resolve(abilityId, name)
    if not skillNames then IndexSkills() end
    if abilityId and learned[abilityId] ~= nil then return learned[abilityId] or nil end
    local normalized = Normalize(name)
    if normalized ~= "" then
        for _, skill in ipairs(skillNames) do
            if normalized == skill.name or normalized:sub(1, #skill.name) == skill.name then
                if abilityId then learned[abilityId] = skill.key end
                return skill.key
            end
        end
    end
    if abilityId then learned[abilityId] = false end
    return nil
end

-- 0.11.46: the game's constant is ACTION_RESULT_DOT_TICK_CRITICAL. The name
-- used until now does not exist in ESO, so every critical DoT tick was left
-- out: about a quarter of all damage and most of each DoT's.
local function CriticalTick(result)
    if result == nil then return false end
    return (ACTION_RESULT_DOT_TICK_CRITICAL ~= nil and result == ACTION_RESULT_DOT_TICK_CRITICAL)
        or (ACTION_RESULT_CRITICAL_DOT_TICK ~= nil and result == ACTION_RESULT_CRITICAL_DOT_TICK)
end

local function IsDamage(result)
    return IsResult(result, ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE, ACTION_RESULT_DOT_TICK)
        or CriticalTick(result)
end

local function IsDirect(result)
    return IsResult(result, ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE)
end

-- Damage the player (or the player's pets) dealt to an enemy.
function Damage.OnHit(abilityId, name, hitValue, result, now)
    if type(hitValue) ~= "number" or hitValue <= 0 or not IsDamage(result) then return end
    now = now or Now()
    if fight then
        fight.damage = fight.damage + hitValue
        if IsDirect(result) then fight.direct = fight.direct + hitValue end
        if IsResult(result, ACTION_RESULT_CRITICAL_DAMAGE) or CriticalTick(result) then
            fight.critical = fight.critical + hitValue
        end
    end
    local key
    if STATUS_HITS[abilityId] then
        -- What a status effect deals on this character (Burning, Poisoned and
        -- Hemorrhaging tick, the others land once).
        if fight and fight.big then
            local stats = Stats()
            local status = stats.status or { damage = 0, hits = 0 }
            status.damage, status.hits = status.damage + hitValue, status.hits + 1
            if status.hits > 400 then status.damage, status.hits = status.damage / 2, status.hits / 2 end
            stats.status = status
        end
        return
    end
    if CORPSE_PROCS[abilityId] then
        -- The latest corpse consumer (Siphon, Boneyard) cast just before.
        local best
        for _, skill in ipairs((RH.State and RH.State.skills) or {}) do
            local record = lastCast[skill.key]
            if (skill.requiresCorpse or skill.consumesCorpse) and record and not record.undone and now - record.at <= CORPSE_PROC_WINDOW
                and (not best or record.at > best.at) then best = { key = skill.key, at = record.at } end
        end
        if not best then return end
        -- Counted as part of that cast's hit, whenever it lands.
        if not lastCast[best.key].stale then
            local entry = Book(best.key)
            entry.upfront = entry.upfront + hitValue
        end
        local row = FightRow(best.key)
        if row then row.damage = row.damage + hitValue end
        return
    end
    key = Damage.Resolve(abilityId, name)
    if not key then return end
    local row = FightRow(key)
    if row then row.damage = row.damage + hitValue end
    local record = lastCast[key]
    if record and not record.undone and not IsDirect(result) then NoteTick(key, record, now, hitValue) end
    if record and record.stale then return end
    local entry = Book(key)
    -- A skill that hits harder at low health is remembered without that part.
    hitValue = hitValue / ExecuteFactor(FactsOf(key), TargetPercent())
    if record and now - record.at <= UPFRONT then
        entry.upfront = entry.upfront + hitValue
    else
        entry.sustained = entry.sustained + hitValue
    end
end

-- Pets (Skeletal Archer, Blastbones' skeleton) have their own registration.
function Damage.OnPetCombatEvent(_, result, isError, abilityName, _, _, _, sourceType, _, targetType, hitValue,
    _, _, _, sourceUnitId, targetUnitId, abilityId)
    if isError or (COMBAT_UNIT_TYPE_PLAYER ~= nil and targetType == COMBAT_UNIT_TYPE_PLAYER) then return end
    if abilityId == 117715 and RH.Corpses then
        RH.Corpses.OnHit(abilityId, result, isError, sourceType, Now(), sourceUnitId, targetUnitId)
    end
    Damage.OnHit(abilityId, abilityName, hitValue, result)
end

function Damage.OnCombatState(inCombat, now)
    now = now or Now()
    if inCombat then
        if not fight then
            fight = {start = now, damage = 0, direct = 0, critical = 0, skills = {}, sequence = {}, held = {}}
            -- What was cast just before it belongs to this fight.
            for key, record in pairs(lastCast) do
                if not record.closed and not record.undone and not record.stale then
                    local entry = Entry(key)
                    if entry.casts >= 1 then
                        entry.casts = entry.casts - 1
                        Book(key).casts = Book(key).casts + 1
                    end
                end
            end
            local openerKey, opener
            for key, record in pairs(lastCast) do
                local elapsed = now - record.at
                if record.canStartCombat and not record.closed and not record.undone
                    and elapsed >= 0 and elapsed <= OPENER_WINDOW
                    and (not opener or record.at > opener.at) then openerKey, opener = key, record end
            end
            if opener then FightCast(openerKey, opener) end
        end
        return
    end
    for key in pairs(lastCast) do CloseWindow(key, now) end
    if fight then
        local seconds = now - fight.start
        if seconds >= 5 and fight.direct > 0 and fight.big then
            local stats = Stats()
            local direct = stats.direct or { damage = 0, seconds = 0 }
            direct.damage, direct.seconds = direct.damage + fight.direct, direct.seconds + seconds
            if direct.seconds > 600 then direct.damage, direct.seconds = direct.damage / 2, direct.seconds / 2 end
            stats.direct = direct
            local all = stats.all or { damage = 0, critical = 0, seconds = 0 }
            all.damage, all.critical, all.seconds = all.damage + fight.damage, all.critical + fight.critical, all.seconds + seconds
            if all.seconds > 600 then all.damage, all.critical, all.seconds = all.damage / 2, all.critical / 2, all.seconds / 2 end
            stats.all = all
        end
        Damage.lastFight = { seconds = seconds, damage = fight.damage, direct = fight.direct }
        -- The fight log: per skill casts, average interval and damage, and
        -- the cast sequence. A good manual fight shows the rotation that
        -- works (the same view as Combat Metrics' skill table).
        if seconds >= 10 and RH.saved then
            local log = { seconds = math.floor(seconds * 10 + 0.5) / 10, damage = fight.damage,
                dps = math.floor(fight.damage / seconds + 0.5), critical = fight.critical, direct = fight.direct,
                mode = RH.Profile and RH.Profile.GetMode and RH.Profile.GetMode() or nil,
                version = RH.version, stamp = Call(GetTimeStamp), skills = {}, sequence = fight.sequence }
            for key, row in pairs(fight.skills) do
                if row.casts > 0 or row.damage > 0 then
                    log.skills[key] = { name = row.name, bar = row.bar, kind = row.kind, casts = row.casts, damage = row.damage,
                        every = row.casts > 1 and math.floor((row.last - row.first) / (row.casts - 1) * 100 + 0.5) / 100 or nil }
                end
            end
            RH.saved.fightLog = RH.saved.fightLog or {}
            table.insert(RH.saved.fightLog, 1, log)
            while #RH.saved.fightLog > 5 do table.remove(RH.saved.fightLog) end
            if RH.TraceLog then RH.TraceLog.Later(log, "sequence") end
        end
    end
    -- Nothing of a small fight is measured, its last ticks included.
    if fight and not fight.big then for _, record in pairs(lastCast) do record.stale = true end end
    -- What this fight taught may move the health a finisher starts from.
    if fight and fight.big then Damage.SetThresholds((RH.State or {}).skills) end
    fight = nil
end

-- Direct damage per second: this fight once it has run a while, else the
-- average of earlier fights.
function Damage.DirectDps(now)
    now = now or Now()
    if fight and now - fight.start >= 5 then return fight.direct / (now - fight.start) end
    local direct = Stats().direct
    if direct and direct.seconds > 0 then return direct.damage / direct.seconds end
    return 0
end

-- All of the player's damage per second, and the share of it from critical
-- hits (for Minor Force: more critical damage), this fight or earlier ones.
function Damage.AllDps(now)
    now = now or Now()
    if fight and now - fight.start >= 5 then return fight.damage / (now - fight.start) end
    local all = Stats().all
    if all and all.seconds > 0 then return all.damage / all.seconds end
    return 0
end

function Damage.CritShare()
    if fight and fight.damage > 0 then return fight.critical / fight.damage end
    local all = Stats().all
    if all and all.damage > 0 then return all.critical / all.damage end
    return 0
end

-- What one cast of the skill is worth: { samples, upfront, perSec, perCast }.
function Damage.Model(key, now)
    local skills = Stats().skills
    local entry = skills and skills[key]
    if not entry or entry.casts <= 0 then return nil end
    local open = lastCast[key]
    local counted = open and not open.closed and not open.undone and not open.stale and (not fight or fight.big)
    local active = entry.active + (counted and SustainedTime(open, now or Now()) or 0)
    return {
        samples = entry.casts,
        upfront = entry.upfront / entry.casts,
        perSec = active > 0 and entry.sustained / active or 0,
        perCast = (entry.upfront + entry.sustained) / entry.casts,
        total = entry.upfront + entry.sustained,
    }
end

-- 0.11.116: what one cast is worth ------------------------------------------------
-- Everything in this character's damage, so that a DoT, a buff and a filler
-- can be compared: the hit, the damage over time, the status effects both
-- can cause, and what its buff adds to all other damage while it runs.
-- What was measured in boss and dummy fights counts more with every cast
-- (half after MEASURED_HALF of them); before that the tooltips stand in.
local MEASURED_MIN, MEASURED_HALF = 3, 4
-- Damage dealt per tooltip point (two characters' Combat Metrics logs: hits
-- 5.0 and 5.3, ticks 4.0 and 5.2), until this character's own is known.
local HIT_SCALE, TICK_SHARE = 5, 0.88
local STATUS_POINTS, LIGHT_POINTS, DPS_POINTS = 1900, 2700, 28000
-- Chance for a status effect: 10 % a hit, 5 % an area hit, 3 % a tick, 1 % an
-- area tick, times (1 + the bonuses): 60 % champion points, 235 % Charged
-- (two one-handed weapons or a two-handed one), 100 % destruction staff.
local STATUS_HIT, STATUS_AREA_HIT, STATUS_TICK, STATUS_AREA_TICK = 0.10, 0.05, 0.03, 0.01
local STATUS_POINTS_BONUS, STATUS_CHARGED, STATUS_STAFF = 0.6, 2.35, 1.0
-- Assassin's Misery (scribing) doubles the base chance on its target.
local STATUS_MISERY = 1.0
-- Damage of one status effect against one that lands once (measured).
local STATUS_WEIGHT = { F = 2.15, V = 1.95, B = 0.85, E = 1.4 }
-- Class passives: Glacial Presence, Fan the Flames, Psychic Lesion.
local STATUS_CLASS = { [4] = { C = 2.5 }, [1] = { F = 0.5 }, [117] = { all = 0.55 } }
-- Share of all damage a buff adds. A buff that comes with a damage skill is
-- often there already (potions, the group), so it counts for less.
local BUFFS = { force = 0.033, brut = 0.085, sav = 0.075, berserk = 0.045, mberserk = 0.085, courage = 0.025,
    mcourage = 0.05, vuln = 0.045, breach = 0.10 }
local SIDE_SHARE = { force = 1, dmg = 1, brut = 0.3, sav = 0.3, breach = 0.3, vuln = 0.5, courage = 0.5,
    berserk = 1, mberserk = 1, mcourage = 1 }

local function Median(list)
    if #list == 0 then return nil end
    table.sort(list)
    return list[math.floor(#list / 2) + 1]
end

local function PointsOf(facts, late)
    local total = 0
    for _, hit in ipairs(facts.hits) do if late == nil or (hit.at > UPFRONT) == late then total = total + hit.damage end end
    return total
end

-- Damage per tooltip point, for hits and for ticks: the middle value of the
-- slotted skills that were measured.
local function Scales(skills, models)
    local hits, ticks, seen = {}, {}, {}
    for _, skill in ipairs(skills or {}) do
        local model, facts = models[skill.key], nil
        if model and not seen[skill.key] and model.samples >= MEASURED_MIN then facts = Damage.Facts(skill) end
        seen[skill.key] = true
        if facts and not facts.boom and not facts.proc and not skill.requiresCorpse and not skill.consumesCorpse then
            if facts.dot then
                if model.perSec > 0 then ticks[#ticks + 1] = model.perSec * facts.dot.seconds / facts.dot.damage end
            else
                local points = PointsOf(facts)
                if points > 0 and model.perCast > 0 then hits[#hits + 1] = model.perCast / points end
            end
        end
    end
    local hit, tick = Median(hits), Median(ticks)
    hit = hit or tick and tick / TICK_SHARE or HIT_SCALE
    return hit, tick or hit * TICK_SHARE
end

local STAFFS = { "WEAPONTYPE_FIRE_STAFF", "WEAPONTYPE_FROST_STAFF", "WEAPONTYPE_LIGHTNING_STAFF" }
-- The status effect bonus of each bar's weapons, and whether it holds a
-- destruction staff.
local function WeaponBonus(bar)
    local bonus, staff = STATUS_POINTS_BONUS, false
    for _, item in ipairs((RH.State and RH.State.gear or {}).items or {}) do
        if item.bar ~= nil and item.bar == bar then
            local twoHanded = EQUIP_TYPE_TWO_HAND ~= nil and item.equipType == EQUIP_TYPE_TWO_HAND
            if ITEM_TRAIT_TYPE_WEAPON_CHARGED ~= nil and item.trait == ITEM_TRAIT_TYPE_WEAPON_CHARGED then
                bonus = bonus + STATUS_CHARGED * (twoHanded and 1 or 0.5)
            end
            for _, name in ipairs(STAFFS) do
                if _G[name] ~= nil and item.weaponType == _G[name] then staff = true end
            end
        end
    end
    return bonus + (staff and STATUS_STAFF or 0), staff
end

-- A buff that several slotted skills give counts for one of them only: the
-- one that is cast anyway (it pays without the buff, or it is the filler;
-- for none when there are two of those), else the one whose buff lasts
-- longest. Critical Surge keeps Major Brutality beside an unused Hidden Blade.
local function CreditBuffs(context, skills, givers)
    local plain, filler
    local function Own(skill)
        local value = Damage.CastValue(skill, context)
        local own = value and value.full or 0
        for _, buff in ipairs(value and value.buffs or {}) do own = own - buff[1] * buff[2] end
        return own / math.max(1, tonumber(skill.castDuration) or 0)
    end
    for name, list in pairs(givers) do
        if #list == 1 then context.credit[name] = list[1].skill.key
        elseif name ~= "dmg" then
            if not plain then
                plain = 0
                for _, skill in ipairs(skills) do
                    if skill.kind == "spammable" and Damage.IsFiller(skill) and Own(skill) > plain then plain, filler = Own(skill), skill end
                end
            end
            local free, one, longest = 0, nil, nil
            for _, giver in ipairs(list) do
                if filler and giver.skill.key == filler.key or not Damage.IsFiller(giver.skill) and plain > 0 and Own(giver.skill) >= plain then
                    free, one = free + 1, giver
                end
                if not longest or giver.seconds > longest.seconds
                    or giver.seconds == longest.seconds and Own(giver.skill) > Own(longest.skill) then longest = giver end
            end
            if free < 2 then context.credit[name] = (one or longest).skill.key end
        end
    end
end

-- What the character brings to every cast; made again with the models.
local function Context(skills, models)
    local context = { models = models, bars = {}, staff = {}, credit = {} }
    context.hit, context.tick = Scales(skills, models)
    local status = Stats().status
    context.status = status and status.hits >= 10 and status.damage / status.hits or STATUS_POINTS * context.hit
    context.light = LIGHT_POINTS * context.hit
    local all, direct = Damage.AllDps(), Damage.DirectDps()
    context.allDps = all > 0 and all or DPS_POINTS * context.hit
    context.directDps = direct > 0 and direct or context.allDps * 0.6
    local crit = Damage.CritShare()
    context.critShare = crit > 0 and crit or 0.75
    local misery, count = 0, 0
    for _, skill in ipairs(skills or {}) do
        if skill.miseryDebuff and skill.rotationEnabled ~= false then misery = STATUS_MISERY * 0.8 end
    end
    for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY or 0, HOTBAR_CATEGORY_BACKUP or 1 }) do
        local bonus, staff = WeaponBonus(bar)
        context.bars[bar], context.staff[bar] = 1 + bonus + misery, staff
        context.both, count = (context.both or 0) + 1 + bonus + misery, count + 1
    end
    context.both = context.both / count
    context.class = STATUS_CLASS[Call(GetUnitClassId, "player") or 0] or {}
    local seen, givers = {}, {}
    for _, skill in ipairs(skills or {}) do
        if skill.key and not seen[skill.key] and skill.rotationEnabled ~= false then
            seen[skill.key] = true
            local facts = Damage.Facts(skill)
            for _, buff in ipairs(facts and facts.buffs or {}) do
                givers[buff.name] = givers[buff.name] or {}
                table.insert(givers[buff.name], { skill = skill, seconds = buff.seconds })
            end
        end
    end
    CreditBuffs(context, skills, givers)
    return context
end

local function StatusValue(context, kind, chance, bar)
    local bonus = (context.class[kind] or 0) + (context.class.all or 0)
    local factor = (bar and context.bars[bar] or context.both) + bonus
    return math.min(1, chance * factor) * context.status * (STATUS_WEIGHT[kind] or 1)
end

-- What a buff adds per second to all of the character's damage.
local function BuffValue(context, skill, buff)
    if buff.name ~= "dmg" and context.credit[buff.name] ~= skill.key then return 0 end
    local share = buff.name == "dmg" and (buff.amount or 0) / 100 * 0.9 or BUFFS[buff.name] or 0
    if buff.name == "force" then share = context.critShare * 0.10 / 2.3 end
    if skill.kind ~= "buff" then share = share * (SIDE_SHARE[buff.name] or 1) end
    return share * context.allDps
end

-- 0.11.117: has this skill been seen to deal damage?
function Damage.HasHit(key)
    local entry = key and (Stats().skills or {})[key]
    return entry ~= nil and (entry.casts or 0) > 0 and (entry.upfront or 0) + (entry.sustained or 0) > 0
end

-- 0.11.119: a DoT can run longer than its tooltip says (Dr Breuer's Liquid
-- Lightning: 12 s written, 15 s on the slot and in its ticks). Only believed
-- when the slot and the measured last tick agree.
local function LiveLength(skill, dot)
    local duration = tonumber(skill.duration) or 0
    if skill.kind ~= "dot" or skill.manualDuration or duration < dot.seconds + 1.5 or duration > dot.seconds * 2 then return dot.seconds end
    local entry = TickEntry(skill.key)
    if entry and entry.done and (entry.casts or 0) >= 2 and (entry.last or 0) >= duration - 1.5 then return duration end
    return dot.seconds
end

-- One cast of the skill: { now, rate, from, span, late = {{at, value}},
-- buffs = {{rate, seconds}}, full, pays }; "pays" is when all of it is dealt.
-- health is the target's percent (nil: the ordinary damage).
function Damage.CastValue(skill, context, health, guess)
    local facts, model = Damage.Facts(skill) or guess, context.models[skill.key] or nil
    if model and (model.samples < MEASURED_MIN or model.perCast <= 0) then model = nil end
    if facts and facts.boom then model = nil end -- its explosion only comes at low health
    if not facts and not model then return nil end
    local value = { now = 0, rate = 0, from = 0, span = 0, late = {}, buffs = {}, pays = 0 }
    local factor = ExecuteFactor(facts, health)
    local corpse = facts and facts.corpse and (skill.requiresCorpse or skill.wantsCorpse) and 1 + facts.corpse or 1
    if facts and facts.staff and context.staff[skill.bar] then corpse = corpse * (1 + facts.staff) end
    local weight = model and (facts and model.samples / (model.samples + MEASURED_HALF) or 1) or 0
    local function blend(points, measured) return points * (1 - weight) + (measured or 0) * weight end

    local upfront = facts and PointsOf(facts, false) or 0
    if facts and facts.proc and (skill.procOnly or skill.procReady) then upfront = facts.proc end
    local lateSum = facts and PointsOf(facts, true) or 0
    local dot = facts and facts.dot
    local duration = tonumber(skill.duration) or 0
    if dot then
        -- Ticks land at the end of their period: half a one is always still
        -- to come. What was measured begins after the first second.
        local period = dot.seconds / math.max(1, dot.count)
        value.length = math.max(1, LiveLength(skill, dot))
        value.rate = blend(dot.damage * context.tick * corpse / math.max(1, dot.seconds), model and model.perSec)
        value.span = blend(value.length, model and math.max(1, value.length - UPFRONT))
        value.from = blend(math.min(2, period / 2), model and UPFRONT)
        value.now = blend(upfront * context.hit * corpse, model and model.upfront)
        -- A measured later hit (Siphon's last blast) is in its damage per second.
        for _, hit in ipairs(facts.hits) do
            if hit.at > UPFRONT then value.late[#value.late + 1] = { hit.at, blend(hit.damage * context.hit * corpse) } end
        end
    elseif lateSum > 0 then
        local measured = model and model.perCast / (upfront + lateSum) -- by their share of the tooltip
        value.now = blend(upfront * context.hit, measured and measured * upfront)
        for _, hit in ipairs(facts.hits) do
            if hit.at > UPFRONT then
                value.late[#value.late + 1] = { hit.at, blend(hit.damage * context.hit * corpse, measured and measured * hit.damage) }
            end
        end
    elseif upfront > 0 or not facts then
        local over = not facts and duration > 0 and model.perSec > 0 and skill.kind ~= "burst"
        value.now = blend(upfront * context.hit * corpse, model and (over and model.upfront or model.perCast))
        if over then value.rate, value.from, value.span = model.perSec, UPFRONT, math.max(1, duration - UPFRONT) end
    end
    value.now, value.rate = value.now * factor, value.rate * factor
    for _, hit in ipairs(value.late) do hit[2] = hit[2] * factor end
    if facts and facts.boom and type(health) == "number" and health <= facts.boom.limit then
        value.now = value.now + facts.boom.damage * context.hit
    end

    if facts then
        for _, hit in ipairs(facts.hits) do
            local chance = facts.hitChance or (hit.area and STATUS_AREA_HIT or STATUS_HIT)
            local effects = hit.count * StatusValue(context, hit.kind, chance, skill.bar)
            if hit.at <= UPFRONT then value.now = value.now + effects
            else
                for _, item in ipairs(value.late) do if item[1] == hit.at then item[2] = item[2] + effects; break end end
            end
        end
        for _, kind in ipairs(facts.sure) do value.now = value.now + context.status * (STATUS_WEIGHT[kind] or 1) end
        if dot then
            local chance = facts.tickChance or (dot.area and STATUS_AREA_TICK or STATUS_TICK)
            value.rate = value.rate + dot.count * (value.length / math.max(1, dot.seconds)) * StatusValue(context, dot.kind, chance) / value.span
        end
        if facts.spread then
            value.span, value.from = facts.spread.seconds, facts.spread.seconds / facts.spread.count / 2
            value.rate = facts.spread.count * context.status * STATUS_WEIGHT.E / value.span
        end
        for _, buff in ipairs(facts.buffs) do
            local rate = BuffValue(context, skill, buff)
            if rate > 0 then value.buffs[#value.buffs + 1] = { rate, buff.seconds } end
        end
    elseif (skill.critDamageBonus or 0) > 0 then
        value.buffs[1] = { context.allDps * context.critShare * skill.critDamageBonus / (2.2 + skill.critDamageBonus), duration }
    end
    if (skill.directBonus or 0) > 0 then
        value.buffs[#value.buffs + 1] = { context.directDps * skill.directBonus / (1 + skill.directBonus), duration }
    end

    if value.rate > 0 then value.pays = value.from + value.span end
    for _, hit in ipairs(value.late) do value.pays = math.max(value.pays, hit[1]) end
    for _, buff in ipairs(value.buffs) do value.pays = math.max(value.pays, buff[2]) end
    value.full = Damage.Worth(value)
    return value
end

-- How much of a cast's worth is dealt within "remaining" seconds (nil: all).
function Damage.Worth(value, remaining)
    remaining = remaining or math.huge
    local total = value.now + value.rate * math.min(math.max(0, remaining - value.from), value.span)
    for _, hit in ipairs(value.late) do if remaining >= hit[1] then total = total + hit[2] end end
    for _, buff in ipairs(value.buffs) do total = total + buff[1] * math.min(remaining, buff[2]) end
    return total
end

local function CastTime(skill) return math.max(1, tonumber(skill.castDuration) or 0) end

-- A skill that can be pressed every GCD: what a GCD is spent on when nothing
-- else is due. Stack spenders, procs, corpse skills and "every N skills"
-- are not on offer every GCD (0.11.90, 0.11.116).
local function IsFiller(skill)
    return (skill.kind == "spammable" or skill.kind == "execute") and skill.rotationEnabled ~= false
        and not skill.minStacks and not skill.maxOnlyStacks and not skill.procOnly and not skill.requiresCorpse
        and (tonumber(skill.everyNCasts) or 0) <= 0 and not skill.toggle and not skill.ultimateBlock
end
Damage.IsFiller = IsFiller

-- What it deals per GCD. A channel's damage is spread over its cast, less the
-- Light Attacks that do not fit into it; its own buff counts while it is used.
local function PerGcd(skill, context, health, guess)
    local value = Damage.CastValue(skill, context, health, guess)
    if not value then return nil end
    local total, buffs, cast = value.full, 0, CastTime(skill)
    for _, buff in ipairs(value.buffs) do
        total = total - buff[1] * buff[2]
        buffs = buffs + buff[1]
    end
    -- A filler's own DoT (a type chosen by hand) is renewed by every press.
    if IsFiller(skill) then total = total - value.rate * math.max(0, value.span - cast) end
    value.perGcd = (total + context.light) / cast - context.light + buffs
    return value.perGcd, value
end

-- A filler that builds a slotted spender's stacks (Crux for Fatecarver) is
-- worth its share of that spender: what the two of them deal per GCD, and
-- the seconds one such round takes.
local function RoundWorth(skills, context, filler, worth)
    local best, seconds
    for _, spender in ipairs(skills) do
        local gains, need = spender.stackGainIds, spender.minStacks
        if gains and need and spender.rotationEnabled ~= false and (gains[filler.id or 0] or gains[filler.baseId or 0]) then
            local value, cast = Damage.CastValue(spender, context), CastTime(spender)
            local round = value and (need * (worth + context.light) + value.full + context.light) / (need + cast) - context.light
            if round and round > (best or worth) then best, seconds = round, need + cast end
        end
    end
    return best, seconds
end

-- The best filler at this target health: its worth per GCD, its skill,
-- whether it is one that gains from the low health, and, where that worth is
-- a round with a spender, the seconds it takes and the best single filler.
local function BestFiller(skills, context, health, plain)
    local best, chosen, needs, single
    for _, skill in ipairs(skills or {}) do
        if IsFiller(skill) and not (plain and skill.kind == "execute")
            and (skill.kind ~= "execute" or health == nil or health <= (skill.executeThreshold or 25)) then
            local worth = PerGcd(skill, context, health)
            if worth then
                if not single or worth > single then single = worth end
                local round, seconds = RoundWorth(skills, context, skill, worth)
                if not best or (round or worth) > best then best, chosen, needs = round or worth, skill, seconds end
            end
        end
    end
    if not chosen then return nil end
    local facts = Damage.Facts(chosen)
    local rising = ExecuteFactor(facts, health) > 1
        or facts ~= nil and facts.boom ~= nil and type(health) == "number" and health <= facts.boom.limit
    return best, chosen, rising, needs, single
end

-- 0.11.116: a finisher is suggested from the health at which it really hits
-- harder than the best filler (Killer's Blade about 30 %, Impale 25 %, Radiant
-- Oppression about 34 %), not from a fixed 25 %. Alone it is the filler.
function Damage.SetThresholds(skills)
    local context, plain
    for _, skill in ipairs(skills or {}) do
        local facts = skill.kind == "execute" and Damage.Facts(skill)
        if facts and (facts.execute or facts.boom) then
            if not context then
                local models = {}
                for _, item in ipairs(skills) do models[item.key] = models[item.key] or Damage.Model(item.key) or false end
                context = Context(skills, models)
                plain = BestFiller(skills, context, nil, true)
            end
            local threshold = 100
            if plain then
                threshold = 0
                for health = (facts.execute or facts.boom).limit, 1, -1 do
                    -- Under the limit itself: at it the bonus is still zero.
                    if (PerGcd(skill, context, health - 0.5) or 0) >= plain then threshold = health; break end
                end
            end
            skill.executeThreshold = threshold
        end
    end
end

-- How soon a skill can be used again with full effect, in seconds.
local function Cycle(skill)
    local every = tonumber(skill.everyNCasts) or 0
    if every > 0 then return every end
    if skill.minStacks then
        if skill.stackGroup then return skill.minStacks + CastTime(skill) end
        return math.max(1, tonumber(skill.consumeStacks) or skill.minStacks)
    end
    if skill.procOnly or skill.requiresCorpse and skill.kind == "spammable" then return 3 end
    return math.max(1, tonumber(skill.fullBurstDuration) or tonumber(skill.duration) or 1)
end

-- An average skill of its type, for one that neither the table, its tooltip
-- nor a fight has told anything about (only to give it a place in the order).
local GUESS = {dot = ParseFacts("18000x10P/20"), summon = ParseFacts("18000x10P/20"), burst = ParseFacts("14000P@6"),
    spammable = ParseFacts("9000P"), execute = ParseFacts("4800P <25:300f")}

-- The rehearsal: a fight on paper, one skill per GCD by an order, with the
-- rules the suggestions follow (refresh windows, bursts, "every N skills",
-- stacks, procs, corpses). Its damage tells which of two orders is better.
local TIMED, BURST, EVERY, STACKS, PROC, REST, CORPSE, FILLER = 1, 2, 3, 4, 5, 6, 7, 8
local REHEARSAL_SECONDS, REHEARSAL_ROUNDS, REHEARSAL_GAIN, DROP_GAIN = 120, 6, 0.001, 0.005
-- Seconds per GCD. One pace alone makes some skills fit by chance (12 s are
-- 11 GCDs of 1.08 s, but 12 of 1.05 s), so an order is tried at several.
local PACES = { 1.02, 1.05, 1.08, 1.11 }
-- Missing Assassin's Misery costs about half a status effect a second.
local MISERY_EFFECTS = 0.5

local function RehearsalItem(skill, value, context, lookahead)
    local item = {key = skill.key, cast = CastTime(skill), up = value.now, rate = 0, length = 0, lead = 0, count = 0,
        corpse = skill.requiresCorpse == true or skill.wantsCorpse == true,
        crux = 0, classSkill = skill.classSkill == true, skull = skill.skullStacks ~= nil}
    for _, hit in ipairs(value.late) do item.up = item.up + hit[2] end
    local every = tonumber(skill.everyNCasts) or 0
    if every > 0 then item.form, item.count = EVERY, every
    elseif skill.kind == "blastbones" then item.form, item.count = REST, 3
    elseif skill.kind == "burst" then item.form, item.length = BURST, Cycle(skill)
    elseif TIMED_KINDS[skill.kind] then
        item.form, item.length = TIMED, math.max(1, (tonumber(skill.duration) or 0) > 0 and skill.duration or value.length or value.span)
        item.rate = (value.full - item.up) / item.length
        local window = tonumber(skill.refreshBefore) or skill.kind == "dot" and 0.5 or 0.25
        item.lead = window + (skill.kind == "dot" and window <= 0 and 0 or lookahead)
        item.extend, item.longest = skill.extendDuration, skill.maxDuration
    elseif skill.minStacks then
        item.form, item.count = STACKS, skill.minStacks
        item.spend, item.most = tonumber(skill.consumeStacks) or skill.minStacks, tonumber(skill.maxStacks) or skill.minStacks
        item.group = skill.stackGroup
        item.by = skill.stackGroup or skill.classSkillStacks and "class" or "attack"
        item.gains = skill.stackGainIds
        -- "Yük dolunca en üst öncelik": then its place in the list is not asked.
        item.top = skill.stackTop and (skill.maxOnlyStacks or skill.minStacks) or nil
    elseif skill.procOnly then item.form = PROC
    elseif skill.requiresCorpse then item.form = CORPSE
    else item.form = FILLER end
    if item.form ~= TIMED and value.full > item.up then
        -- A DoT or a buff that comes with it: only the time it adds counts.
        for _, buff in ipairs(value.buffs) do item.rate = item.rate + buff[1] end
        item.rate = item.rate + value.rate
        item.runs = (value.full - item.up) / item.rate
    end
    item.id, item.baseId = skill.id, skill.baseId
    -- Crystal Fragments cast without waiting for its proc: every third one
    -- of the other skills makes the next one stronger.
    local facts = item.form == FILLER and Damage.Facts(skill)
    if facts and facts.proc and not skill.procReady then
        item.proc = math.max(0, facts.proc - PointsOf(facts, false)) * context.hit
    end
    return item
end

-- items: all skills; order: their indexes, first to last. Returns the damage.
local LONG_CAST = 1.5 -- as in the engine: a channel, not a cast
local ends, last, held, runs = {}, {}, {}, {}
local function RehearseAt(items, order, knife, light, pace)
    local count, top = #order, nil
    for index = 1, #items do
        ends[index], last[index], held[index], runs[index] = 0, -100, 0, 0
        if items[index].top then top = index end
    end
    local now, total, casts, procs, skulls, misery = 0, 0, 0, 0, 0, 0
    local corpseA, corpseB = -1, -1 -- when the next two corpses are there (-1: none)
    local corpse
    -- The first skill of the order that can be suggested now; for a short one
    -- in a channel's place, the channel itself and other channels are passed.
    local function Pick(short)
        for place = 1, count do
            local index = order[place]
            local item = items[index]
            local form = item.form
            if knife and misery <= now + 1.2 and (form == TIMED or form == BURST or form == STACKS) then return knife end
            if not (short and item.cast > LONG_CAST) and (not item.corpse or corpse) and (
                form == TIMED and ends[index] <= now + item.lead
                or form == BURST and ends[index] + 0.1 <= now
                or form == EVERY and casts - last[index] >= item.count - 1
                or form == STACKS and held[index] + (item.by == "attack" and 1 or 0) >= item.count
                or form == PROC and ends[index] > now
                or form == REST and now - ends[index] >= 0
                or form == CORPSE or form == FILLER) then return index end
        end
    end
    while now < REHEARSAL_SECONDS do
        corpse = corpseA >= 0 and corpseA <= now or corpseB >= 0 and corpseB <= now
        local full = top and held[top] + (items[top].by == "attack" and 1 or 0) >= items[top].top
        local chosen = full and top or Pick()
        -- A channel waits for an effect that would run out during it.
        if chosen and not full and items[chosen].cast > LONG_CAST then
            local channel, finish, passed = items[chosen], now + items[chosen].cast, false
            for place = 1, count do
                local index = order[place]
                local lapsing = items[index]
                if index == chosen then passed = true
                elseif lapsing.form == TIMED and ends[index] > now and ends[index] < finish then
                    local other = ends[index] <= now + lapsing.lead and index or Pick(true)
                    if other and other ~= index then
                        local item = items[other]
                        if channel.gains and held[chosen] >= channel.most
                            and (channel.gains[item.id or 0] or channel.gains[item.baseId or 0]) then
                            -- Not with one that only fills up its full stacks.
                            other = not passed and index or nil
                        elseif channel.form == FILLER and (channel.perGcd - item.perGcd)
                            * math.max(1, math.ceil(ends[index] - lapsing.lead - now)) > lapsing.rate * (finish - ends[index]) then
                            other = nil -- a channel that is the filler is worth more
                        end
                    end
                    chosen = other or chosen
                    break
                end
            end
        end
        for index = 1, #items do
            local item = items[index]
            if item.by == "attack" and held[index] < item.most then held[index] = held[index] + 1 end
        end
        casts = casts + 1
        local item = chosen and items[chosen]
        if not item then now, total = now + pace, total + light
        else
            total = total + light + item.up
            if chosen == knife then
                local fresh = now + 10.5
                total = total + items[knife].debuff * math.min(10.5, fresh - math.max(now, misery))
                misery = fresh
            end
            local form = item.form
            if form == TIMED then
                local ending, left = nil, ends[chosen] - now
                if item.extend and left > 0 then ending = now + math.min(item.longest or 1000, left + item.extend)
                else ending = now + item.length end
                total = total + item.rate * (math.min(ending, REHEARSAL_SECONDS) - math.max(now, math.min(ends[chosen], ending)))
                ends[chosen] = ending
            elseif form == BURST then ends[chosen] = now + item.length
            elseif form == REST then
                ends[chosen] = now + item.count
                if corpseA < 0 then corpseA = now + 3 else corpseB = now + 3 end
            elseif form == STACKS then
                held[chosen] = math.max(0, held[chosen] - item.spend)
                -- Fatecarver and Tentacular Dread live on the same Crux.
                for index = 1, item.group and #items or 0 do
                    if items[index].group == item.group then held[index] = math.min(held[index], held[chosen]) end
                end
            elseif form == PROC then ends[chosen] = 0
            elseif item.proc and ends[chosen] > now then
                total, ends[chosen] = total + item.proc, 0
            end
            if item.runs then
                local ending = now + item.runs
                total = total + item.rate * (math.min(ending, REHEARSAL_SECONDS) - math.max(now, math.min(runs[chosen], ending)))
                runs[chosen] = ending
            end
            if item.corpse then
                if corpseA >= 0 and corpseA <= now then corpseA, corpseB = corpseB, -1 else corpseB = -1 end
            end
            last[chosen] = casts
            procs = procs + 1
            if item.skull or item.necro then
                skulls = skulls + 1
                if skulls >= 3 and item.skull then
                    skulls = 0
                    if corpseA < 0 then corpseA = now + 0.6 else corpseB = now + 0.6 end
                end
            end
            for index = 1, #items do
                local other = items[index]
                if index ~= chosen then
                    if (other.form == PROC or other.proc) and procs % 3 == 0 then ends[index] = now + 9
                    elseif other.by == "class" and item.classSkill and held[index] < other.most then held[index] = held[index] + 1
                    elseif other.gains and (other.gains[item.id or 0] or other.gains[item.baseId or 0]) and held[index] < other.most then
                        held[index] = held[index] + 1
                    end
                end
            end
            now = now + (item.cast > 1 and item.cast + pace - 1 or pace)
        end
    end
    return total
end

local function Rehearse(items, order, knife, light)
    local total = 0
    for _, pace in ipairs(PACES) do total = total + RehearseAt(items, order, knife, light, pace) end
    return total / #PACES
end

local function Moved(order, from, to)
    local result = {}
    for index, item in ipairs(order) do if index ~= from then result[#result + 1] = item end end
    table.insert(result, to, order[from])
    return result
end

-- Tries every single move of the first "movable" places and keeps the best,
-- as long as it gains at least a tenth of a percent. A skill may also go
-- behind the fillers, where it is never cast (that must gain more: a skill
-- the player slotted is not dropped for a trifle). Returns the order, how
-- many are still in front, and the damage.
local function Improve(items, order, movable, knife, light)
    local best = Rehearse(items, order, knife, light)
    for _ = 1, REHEARSAL_ROUNDS do
        local better, value, front = nil, best * (1 + REHEARSAL_GAIN), movable
        for from = 1, movable do
            for to = 1, movable do
                if from ~= to and to ~= from - 1 then
                    local candidate = Moved(order, from, to)
                    local result = Rehearse(items, candidate, knife, light)
                    if result > value then better, value, front = candidate, result, movable end
                end
            end
            if #order > movable then
                local candidate = Moved(order, from, #order)
                local result = Rehearse(items, candidate, knife, light)
                if result > value and result > best * (1 + DROP_GAIN) then better, value, front = candidate, result, movable - 1 end
            end
        end
        if not better then break end
        order, best, movable = better, value, front
    end
    return order, movable, best
end

-- Which filler goes first (place "first") is rehearsed as well: one that
-- builds Crux or Seething Fury for a spender deals more than its own hit.
local function PickFiller(items, order, first, count, knife, light)
    local best, changed = Rehearse(items, order, knife, light), false
    for from = first + 1, first + count - 1 do
        local candidate = Moved(order, from, first)
        local result = Rehearse(items, candidate, knife, light)
        if result > best * (1 + REHEARSAL_GAIN) then order, best, changed = candidate, result, true end
    end
    return order, changed
end

-- What Damage.Ranks and a rehearsal start from.
local function Prepare(skills, options)
    local models = {}
    for _, skill in ipairs(skills or {}) do models[skill.key] = models[skill.key] or Damage.Model(skill.key) or false end
    local context = Context(skills, models)
    local _, _, _, _, plain = BestFiller(skills, context, nil, true)
    plain = plain or 0
    local lookahead = math.max(0, tonumber((options or RH.saved or {}).lookahead) or 1)
    local ranks, items, due, fillers, knife = {}, {}, {}, {}, nil
    for _, skill in ipairs(skills or {}) do
        if skill.key and not ranks[skill.key] then
            local rank, score = 4, nil
            if skill.overload or skill.toggle or skill.permanentPet and not skill.petActivation then rank = 1
            elseif skill.kind == "ultimate" then rank = 2
            elseif skill.kind == "heal" or skill.kind == "hot" then rank = 5
            elseif IsFiller(skill) then
                rank = skill.kind == "execute" and 6 or 7
                local value
                score, value = PerGcd(skill, context, rank == 6 and 10 or nil, GUESS[skill.kind])
                if value and rank == 7 then
                    items[#items + 1] = RehearsalItem(skill, value, context, lookahead)
                    fillers[#fillers + 1] = #items
                    items[#items].perGcd = score
                    if skill.miseryDebuff and skill.trackDebuff ~= false and (not knife or score > items[knife].perGcd) then
                        knife = #items
                        items[knife].debuff = MISERY_EFFECTS * context.status
                    end
                end
            else
                local value = Damage.CastValue(skill, context, nil, GUESS[skill.kind])
                if value then
                    local cast = CastTime(skill)
                    local gain = value.full - plain * cast - (cast - 1) * context.light
                    rank, score = 3, gain
                    if gain <= 0 then rank = 8
                    else
                        items[#items + 1] = RehearsalItem(skill, value, context, lookahead)
                        items[#items].perGcd = (value.full + context.light) / cast - context.light
                        items[#items].load = cast / Cycle(skill)
                        items[#items].necro = skill.classSkill == true
                        items[#items].dot, items[#items].waits = skill.kind == "dot", skill.lightAttackStacks ~= nil
                        due[#due + 1] = #items
                    end
                end
            end
            ranks[skill.key] = { rank = rank, score = score, perGcd = rank == 7 and score or nil, bar = skill.bar }
        end
    end
    table.sort(fillers, function(a, b) return items[a].perGcd > items[b].perGcd end)
    return ranks, items, due, fillers, knife, context, plain
end

-- The rehearsed damage per second of an order of keys (tests, /rh).
function Damage.Rehearsal(skills, keys, options)
    local _, items, _, fillers, knife, context = Prepare(skills, options)
    local order, listed = {}, {}
    for _, key in ipairs(keys) do
        for index, item in ipairs(items) do
            if item.key == key and not listed[index] then order[#order + 1], listed[index] = index, true end
        end
    end
    for _, index in ipairs(fillers) do if not listed[index] then order[#order + 1] = index end end
    return Rehearse(items, order, knife, context.light) / REHEARSAL_SECONDS
end

-- 0.11.120 (user request): Bound Armaments stands below every DoT that is
-- worth its GCD. Its daggers keep (up to eight), a DoT that has run out does
-- not: with Bound first Liquid Lightning came every 22-28 s instead of 15,
-- while the rehearsed damage of the two orders is the same within 0.5 %.
local function StacksWait(items, order, front)
    local last = 0
    for place = 1, front do if items[order[place]].dot then last = place end end
    for place = last - 1, 1, -1 do
        if items[order[place]].waits then order = Moved(order, place, last); last = last - 1 end
    end
    return order
end

-- 0.11.116: the order "Otomatik sırala" gives. It starts from a rule of
-- thumb (a GCD is worth what the last skill that still fits into the fight
-- deals; what loses most per second of waiting goes first) and is improved
-- in rehearsed fights. rank: 1 special (Overload, banners, a pet that is only
-- suggested while it is missing), 2 ultimates, 3
-- and 4 skills that are due now and then (4: nothing known about it, by its
-- type), 5 heals, 6 finishers, 7 fillers, 8 what never pays for its GCD.
-- Within a rank the higher score goes first. quick: without rehearsing the
-- due skills (to place one new skill, and to look at the fillers). Returns
-- the ranks, what they were made from and the rehearsed damage.
function Damage.Ranks(skills, options, quick)
    local ranks, items, due, fillers, knife, context, plain = Prepare(skills, options)
    -- What a GCD is worth: the skills with most damage per GCD take the time
    -- first; the one that no longer fits (or the filler) sets the price.
    table.sort(due, function(a, b)
        if items[a].perGcd ~= items[b].perGcd then return items[a].perGcd > items[b].perGcd end
        return items[a].key < items[b].key
    end)
    local load, price = 0, plain
    for _, index in ipairs(due) do
        load = load + items[index].load
        if load >= 1 then price = items[index].perGcd; break end
    end
    for _, index in ipairs(due) do
        local item = items[index]
        local above = item.perGcd - price
        item.start = above > 0 and above * item.load or above - 1e9
    end
    table.sort(due, function(a, b)
        if items[a].start ~= items[b].start then return items[a].start > items[b].start end
        return items[a].key < items[b].key
    end)
    local order = {}
    for _, index in ipairs(due) do order[#order + 1] = index end
    for _, index in ipairs(fillers) do order[#order + 1] = index end
    local front, light, changed = #due, context.light, false
    order = PickFiller(items, order, front + 1, #fillers, knife, light)
    if front > 0 and not quick then
        order, front = Improve(items, order, front, knife, light)
        order, changed = PickFiller(items, order, front + 1, #fillers, knife, light)
        if changed then order, front = Improve(items, order, front, knife, light) end
    end
    order = StacksWait(items, order, front)
    for place, index in ipairs(order) do
        local rank = ranks[items[index].key]
        if rank.rank == 3 and place > front then rank.rank = 8 end
        rank.score = 1000 - place
        rank.first = place == front + 1 and rank.rank == 7 or nil -- the filler in use
    end
    return ranks, context, plain, #order > 0 and Rehearse(items, order, knife, light) or 0
end

-- Time to kill: from the reticle target's health dropping over the last
-- seconds (all players' damage counts, as in a group fight).
function Damage.OnReticleTargetChanged()
    target = { samples = {} }
end

function Damage.TrackTarget(hasTarget, now, current, maximum)
    now = now or Now()
    if not hasTarget then return end
    if current == nil or maximum == nil then
        current, maximum = Call(GetUnitPower, "reticleover", COMBAT_MECHANIC_FLAGS_HEALTH)
    end
    if type(current) ~= "number" or type(maximum) ~= "number" or maximum <= 0 then return end
    local name = Call(GetUnitName, "reticleover") or "?"
    if target.name ~= name or target.maximum ~= maximum then target = { name = name, samples = {} } end
    -- The execute rule is for a fight that ends with this target: a boss
    -- or a parse dummy, not one of a pack that area skills also hit.
    -- 0.11.109: the same reading as the ultimate rule (State.MainTarget); by
    -- health alone a trial's large adds counted too, and DoTs that also hit
    -- the rest of the pack were skipped because one add was about to die.
    if RH.State and RH.State.MainTarget then target.large = RH.State.MainTarget(maximum, now, name)
    elseif target.large == nil then
        target.large = maximum >= LARGE_TARGET or (MONSTER_DIFFICULTY_DEADLY ~= nil
            and Call(GetUnitDifficulty, "reticleover") == MONSTER_DIFFICULTY_DEADLY)
    end
    if target.large then MarkBigFight(now) end
    local samples = target.samples
    local last = samples[#samples]
    -- Four samples a second are plenty for a 12 s slope; the newest one is
    -- moved along in between, so the slope always ends at "now".
    local previous = samples[#samples - 1]
    if last and (last.t == now or (previous and last.t - previous.t < SAMPLE_STEP)) then
        last.t, last.hp = now, current
    else samples[#samples + 1] = { t = now, hp = current } end
    while #samples > 1 and now - samples[1].t > TTK_WINDOW do table.remove(samples, 1) end
    target.current, target.maximum = current, maximum
end

-- current, maximum, rate, ttk, large (nothing without enough fresh samples).
local function TargetFacts(now)
    local samples = target.samples or {}
    local first, last = samples[1], samples[#samples]
    if not first or not last or last.t - first.t < TTK_MIN or now - last.t > 1 then return nil end
    local rate = (first.hp - last.hp) / (last.t - first.t)
    if rate <= 0 then return target.current, target.maximum, 0, nil, false end
    return target.current, target.maximum, rate, target.current / rate, target.large == true
end

function Damage.TargetInfo(now)
    local current, maximum, rate, ttk, large = TargetFacts(now or Now())
    if current == nil then return nil end
    return { current = current, maximum = maximum, rate = rate, ttk = ttk, large = large or nil }
end

-- The filler's worth per GCD: the best measured Direct filler on the bars.
function Damage.FillerValue(now, models)
    local best
    for _, skill in ipairs((RH.State and RH.State.skills) or {}) do
        -- 0.11.90 (Arcanist review): the filler is what this GCD could be
        -- spent on instead. A stack spender (Fatecarver at 3 Crux, Molten
        -- Whip, Bound) is not on offer every GCD, and a channel's damage is
        -- spread over its whole cast: Pragmatic Fatecarver's 405k a cast
        -- counted as one GCD made every DoT look worse than "a filler", so
        -- no DoT was ever judged and the execute rule never acted.
        if skill.kind == "spammable" and not skill.minStacks and not skill.maxOnlyStacks
            and not skill.procOnly then
            local model
            if models and models[skill.key] ~= nil then model = models[skill.key]
            else model = Damage.Model(skill.key, now) end
            if model and model.samples >= 3 and model.perCast > 0 then
                local perGcd = model.perCast / math.max(1, tonumber(skill.castDuration) or 0)
                if not best or perGcd > best then best = perGcd end
            end
        end
    end
    return best
end

-- Per snapshot: attach each skill's model and return the execute facts.
function Damage.Execute(skills, hasTarget, now, enabled, current, maximum)
    now = now or Now()
    Damage.TrackTarget(hasTarget, now, current, maximum)
    -- Duplicate front/back slots share one measurement. Reuse its model in
    -- this snapshot, including the filler lookup; live damage/active time
    -- still get a fresh model on the next snapshot.
    -- 0.11.46: the rule now also runs for a manual order, on every HUD
    -- update in combat. The averages move slowly, so one set of models
    -- serves half a second of updates.
    local models = modelCache.models
    if modelCache.skills ~= skills or now < modelCache.at or now - modelCache.at >= MODEL_REFRESH then
        models = {}
        for _, skill in ipairs(skills or {}) do
            if models[skill.key] == nil then models[skill.key] = Damage.Model(skill.key, now) or false end
        end
        modelCache.skills, modelCache.at, modelCache.models = skills, now, models
        -- 0.11.116: what each cast is worth at the target's health right now.
        local context, health = Context(skills, models), hasTarget and TargetPercent() or nil
        for _, skill in ipairs(skills or {}) do
            local _, value = PerGcd(skill, context, health)
            skill.castValue = value
        end
        modelCache.filler, modelCache.fillerSkill, modelCache.rising, modelCache.needs, modelCache.single =
            BestFiller(skills, context, health)
        modelCache.light = context.light
    end
    for _, skill in ipairs(skills or {}) do skill.damageModel = models[skill.key] or nil end
    -- One table per snapshot is avoidable garbage on the HUD's 100 ms poll;
    -- the facts are only read within the update that asked for them.
    local facts = executeFacts
    local current, maximum, rate, ttk, large
    if hasTarget then current, maximum, rate, ttk, large = TargetFacts(now) end
    facts.enabled, facts.ttk, facts.rate, facts.large = enabled == true, ttk, rate, large == true
    facts.current, facts.maximum = current, maximum
    -- A round with a spender only counts while there is time for one.
    local filler = modelCache.needs and ttk and ttk < modelCache.needs and modelCache.single or modelCache.filler
    facts.filler, facts.directDps = filler or Damage.FillerValue(now, models), Damage.DirectDps(now)
    facts.fillerKey = modelCache.fillerSkill and modelCache.fillerSkill.key or nil
    facts.executing, facts.light = modelCache.rising == true, modelCache.light or 0
    facts.allDps, facts.critShare = Damage.AllDps(now), Damage.CritShare()
    return facts
end
