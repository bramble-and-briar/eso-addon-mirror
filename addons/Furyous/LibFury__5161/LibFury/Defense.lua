-- What stops the hits you take: resistance, block, Protection, Aegis, champion stars, the 10% of everyone. For the role toolsets.

local L = LibFury
local Defense = { RESIST_CAP = 33100, BLOCK_CAP = 90 }   -- 50% less damage; percent of a blocked hit
L.Roles.Defense = Defense

local RESIST_PER_PCT = 660      -- resistance per 1% less damage
local MOB_PEN = 100             -- penetration every PvE mob has
local RESIST_MAX_PCT = 50
local MAJOR_BUFF, MINOR_BUFF = 0.10, 0.05     -- Protection and Aegis, each
local EVERYONE = 0.10           -- every player character takes this much less, always

-- Resistance as a fraction of damage stopped, after the mob's 100 penetration, capped at 50%.
local function ResistFraction(resist)
    return zo_clamp((resist - MOB_PEN) / RESIST_PER_PCT, 0, RESIST_MAX_PCT) / 100
end

-- Champion points: the defensive stars you have points in. The value of each comes from the game's own
-- text for that star at your points (the number before the last "%"). A slottable star counts while slotted.
local CP_STARS = {
    { id = 16,  name = "Hardy",            kind = "physical" },
    { id = 15,  name = "Elemental Aegis",  kind = "spell" },
    { id = 265, name = "Ironclad",         kind = "hit" },
    { id = 134, name = "Duelist's Rebuff", kind = "hit" },
    { id = 14,  name = "Preparation",      kind = "hit" },
    { id = 133, name = "Unassailable",     kind = "area" },
    { id = 136, name = "Enduring Resolve", kind = "overtime" },
    { id = 159, name = "Bulwark",          kind = "stat" },
    { id = 13,  name = "Resilience",       kind = "stat" },
}
-- Last resort when the game's texts give no number: value per stage and points per stage.
local CP_FALLBACK = {
    ["Hardy"]            = { 0.01, 10 },
    ["Elemental Aegis"]  = { 0.01, 10 },
    ["Duelist's Rebuff"] = { 0.03, 25 },
    ["Ironclad"]         = { 0.03, 25 },
}
-- Champion points are read again when they can have changed, and every 10 seconds out of combat to be safe.
local CP_WAIT = 10000          -- ms between two safety reads out of combat
local cpCache, cpReadAt = nil, -CP_WAIT
local readInto, readAt = {}, nil
local listening = false

function Defense.ChampionChanged() cpCache, readAt = nil, nil end

local function Listen()
    listening = true
    EVENT_MANAGER:RegisterForEvent("LibFury_Defense", EVENT_CHAMPION_PURCHASE_RESULT, Defense.ChampionChanged)
    EVENT_MANAGER:RegisterForEvent("LibFury_Defense", EVENT_ARMORY_BUILD_RESTORE_RESPONSE, Defense.ChampionChanged)
    EVENT_MANAGER:RegisterForEvent("LibFury_Defense", EVENT_PLAYER_ACTIVATED, Defense.ChampionChanged)
end

local function SlottedStars()
    local slotted = {}
    for _, star in ipairs(L.Loadout.Stars()) do slotted[star.id] = true end
    return slotted
end

-- The number before the last "%" in a text, as a fraction (0.08 for "8%"), or 0.
local function LastPercent(text)
    -- The game colors the numbers ("|cffffff3|r%"), so the color codes go first.
    local plain = L.English(L.Text.Plain(text))   -- "3,5 %" reads as 3.5
    plain = string.gsub(plain, "\194\160", " ")             -- the non-breaking space before a French %
    local found
    for number in string.gmatch(plain, "([%d%.]+)%s*%%") do found = number end
    return (tonumber(found or "") or 0) / 100
end

-- The value per stage in a star's description ("by 1% per stage"), as a fraction, or 0.
local function PerStage(text)
    local plain = L.English(L.Text.Plain(text))
    plain = string.gsub(plain, "\194\160", " ")
    local number = string.match(plain, "([%d%.]+)%s*%%%s*per stage") or string.match(plain, "([%d%.]+)%s*%%")
    return (tonumber(number or "") or 0) / 100
end

-- How many stages your points have reached: the star's jump points (0, 10, 20 ...) you passed.
local function Stages(id, points)
    local jumps = { GetChampionSkillJumpPoints(id) }
    local stages = 0
    for _, jump in ipairs(jumps) do
        if jump > 0 and jump <= points then stages = stages + 1 end
    end
    return stages, table.concat(jumps, ",")
end

-- One star: its value read three ways (game bonus text, description x stages, built-in table).
local function ReadStar(cp, star, slotted)
    local id = star.id
    local name = zo_strformat(SI_ABILITY_NAME, GetChampionSkillName(id))
    local points = GetNumPointsSpentOnChampionSkill(id)
    if points <= 0 then return end
    -- The second number is the points to show the bonus for: your points (0 gives "0%").
    local text = GetChampionSkillCurrentBonusText(id, points)
    local description = GetChampionSkillDescription(id)
    local slottable = CanChampionSkillTypeBeSlotted(GetChampionSkillType(id))
    local entry = { name = name, kind = star.kind, points = points, text = text, description = description,
                    slottable = slottable, slotted = slotted[id] == true, value = LastPercent(text), source = "game bonus text",
                    bonusRaw = text or "" }
    -- Way 2: value per stage from the description, times the stages your points reached.
    local stages, jumps = Stages(id, points)
    entry.stages, entry.jumps = stages, jumps
    if entry.value <= 0 then
        local per = PerStage(description)
        if per > 0 and stages > 0 then entry.value, entry.source = per * stages, "description x stages" end
    end
    -- Way 3: the numbers kept here.
    local fallback = CP_FALLBACK[star.name]
    if entry.value <= 0 and fallback then
        entry.value = fallback[1] * math.floor(points / fallback[2])
        entry.source = "built-in table"
    end
    if entry.value <= 0 then entry.source = "not read" end
    if entry.text == "" then entry.text = description end
    local lower = zo_strlower((text or "") .. " " .. description)
    entry.pvpOnly = string.find(lower, "player", 1, true) ~= nil and string.find(lower, "non-player", 1, true) == nil
    entry.active = (not slottable or entry.slotted) and not entry.pvpOnly
    -- A star whose value could not be read is listed, but not counted as 0%.
    entry.unread = entry.value <= 0
    entry.counted = entry.active and not entry.unread and (star.kind == "physical" or star.kind == "spell" or star.kind == "hit")
    if entry.counted then
        cp[star.kind] = cp[star.kind] + entry.value
        cp.left[star.kind] = cp.left[star.kind] * (1 - entry.value)
    end
    cp.stars[#cp.stars + 1] = entry
end

local function ReadChampion()
    local now = GetFrameTimeMilliseconds()
    if cpCache and (now - cpReadAt < CP_WAIT or IsUnitInCombat("player")) then return cpCache end
    cpReadAt = now
    local slotted = SlottedStars()
    local cp = { stars = {}, physical = 0, spell = 0, hit = 0, left = { physical = 1, spell = 1, hit = 1 } }
    for _, star in ipairs(CP_STARS) do ReadStar(cp, star, slotted) end
    cpCache = cp
    return cp
end

-- A Major and Minor pair on you: the sum of the two, and what is left of a hit after them.
local function Pair(buffs, major, minor)
    local a = buffs[L.Roles.EffectName(major)] and MAJOR_BUFF or 0
    local b = buffs[L.Roles.EffectName(minor)] and MINOR_BUFF or 0
    return a + b, (1 - a) * (1 - b)
end

-- Your numbers right now: one table, filled at most once per frame. Read it, don't keep it.
function Defense.Read()
    local frame = GetFrameTimeMilliseconds()
    if readAt == frame then return readInto end
    if not listening then Listen() end
    readAt = frame
    local s = readInto
    s.physical = GetPlayerStat(STAT_PHYSICAL_RESIST)
    s.spell = GetPlayerStat(STAT_SPELL_RESIST)
    s.critResist = GetPlayerStat(STAT_CRITICAL_RESISTANCE)
    local _, _, block = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_BLOCK_MITIGATION)
    local _, cost = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_BLOCK_COST)
    s.block = block or 0
    s.blockCost = cost or 0
    local _, health = GetUnitPower("player", POWERTYPE_HEALTH)
    local _, stamina = GetUnitPower("player", POWERTYPE_STAMINA)
    local _, magicka = GetUnitPower("player", POWERTYPE_MAGICKA)
    s.health, s.stamina, s.magicka = health, stamina, magicka
    s.buffs = L.Fight.Names("player")
    s.protection, s.protectionLeft = Pair(s.buffs, "Major Protection", "Minor Protection")
    s.aegis, s.aegisLeft = Pair(s.buffs, "Major Aegis", "Minor Aegis")
    s.everyone = EVERYONE
    s.cp = ReadChampion()
    s.otherLeft, s.others = L.Roles.Charges.TakenLess()
    return s
end

-- What is left after everything but resistance and block. Each part is its own multiplier.
local function BonusLeft(kind, s)
    return s.protectionLeft * s.cp.left.hit * s.cp.left[kind] * s.otherLeft
end

-- Fraction of a hit stopped, with block on top when blocking. kind is "physical" or "spell". Aegis counts wherever
-- you stand: the page shows what your gear does against the monsters it is for.
function Defense.Taken(kind, s, blocking)
    local left = (1 - ResistFraction(s[kind])) * (1 - s.everyone) * s.aegisLeft * BonusLeft(kind, s)
    if blocking then left = left * (1 - math.min(s.block, Defense.BLOCK_CAP) / 100) end
    return 1 - left
end

-- Aegis works against the monsters of dungeons, trials and arenas only.
local function AegisWorks()
    return GetCurrentZoneDungeonDifficulty() ~= DUNGEON_DIFFICULTY_NONE or IsPlayerInRaid() or GetCurrentParticipatingRaidId() ~= 0
end

-- What is left of a hit after Protection, Aegis, champion stars and held charges, per kind, and after block. The damage you
-- took divided by these is what it would have been with your resistance only ("If base only").
-- The 10% every character has is not in it: nobody can be without it.
local activeLeft = { physical = 1, spell = 1, block = 1 }   -- filled again, not made new
function Defense.ActiveLeft()
    local s = Defense.Read()
    local aegis = AegisWorks() and s.aegisLeft or 1
    activeLeft.physical = aegis * BonusLeft("physical", s)
    activeLeft.spell = aegis * BonusLeft("spell", s)
    activeLeft.block = 1 - math.min(s.block, Defense.BLOCK_CAP) / 100
    return activeLeft
end

-- The damage stopped, not blocking and blocking.
local mitigation = {}          -- filled again, not made new
function Defense.Mitigation()
    local s = Defense.Read()
    mitigation.physOpen, mitigation.physBlock = Defense.Taken("physical", s, false), Defense.Taken("physical", s, true)
    mitigation.spellOpen, mitigation.spellBlock = Defense.Taken("spell", s, false), Defense.Taken("spell", s, true)
    return mitigation
end

-- How far each resistance is past the cap (0 when not), and the "close enough" margin.
Defense.OVER_SMALL, Defense.OVER_BIG = 1000, 3000
function Defense.ResistWaste()
    local cap = Defense.RESIST_CAP
    return math.max(GetPlayerStat(STAT_PHYSICAL_RESIST) - cap, 0), math.max(GetPlayerStat(STAT_SPELL_RESIST) - cap, 0),
        Defense.OVER_SMALL
end
