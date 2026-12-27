GroundHealMarkers = GroundHealMarkers or {}
local GHM = GroundHealMarkers

--[[
  Skill definitions. Radius / duration / range are the max-rank values from UESP (Dec 2026).

  Abilities are matched by ability ID *or* by English name, so a wrong or
  missing ID still works on English clients. If a skill is not picked up,
  type /ghm debug in game, cast it, and add the printed ID to `ids`
  (or add the name/ID under "Custom abilities" in the settings menu).

  shape    "ground" = placed where you aim (camera ray to the floor)
           "self"   = area dropped at the caster's feet, stays there
           "pulse"  = instant burst around the caster (shown briefly)
           "rect"   = instant burst in a rectangle in front of the caster (length x width, shown briefly)
           "orb"    = spawns at the caster and floats forward (speed m/s; Energy Orb measured from gameplay, others from patch notes)
  radius   metres
  forward  metres, "self" only: the area's centre is this far in front of you
  duration seconds the area exists (pulse/rect: how long the buff/HoT lasts, shown in the debug panel)
  range    metres, max placement distance for "ground"
  ally     true = also draw an (estimated) circle when an ally's version heals you
  color    default colour {r, g, b}
]]

local GREEN = { 0.10, 1.00, 0.12 } -- matches the game's own friendly ground-target circle

-- 1.7.3: base (unmorphed) skills removed, only morphs are listed
GHM.SKILL_GROUPS = {
    {
        name = "Restoration Staff",
        skills = {
            { key = "healingSprings",     name = "Healing Springs",        ids = { 40058 }, shape = "ground", radius = 8,  duration = 10, range = 28, ally = true, color = GREEN },
            { key = "illustriousHealing", name = "Illustrious Healing",    ids = { 40060 }, shape = "ground", radius = 8,  duration = 15, range = 28, ally = true, color = GREEN },
            { key = "blessingRestoration",name = "Blessing of Restoration",ids = {},        shape = "rect", length = 20, width = 8, radius = 20, duration = 20, ally = false, color = { 1.00, 0.90, 0.35 } },
            { key = "combatPrayer",       name = "Combat Prayer",          ids = {},        shape = "rect", length = 20, width = 8, radius = 20, duration = 10, ally = false, color = { 1.00, 0.85, 0.25 } },
        },
    },
    {
        name = "Warden",
        skills = {
            { key = "buddingSeeds",     name = "Budding Seeds",     ids = { 85840 }, shape = "ground", radius = 8, duration = 6, range = 28, ally = true, color = GREEN },
            { key = "corruptingPollen", name = "Corrupting Pollen", ids = { 85845 }, shape = "ground", radius = 8, duration = 6, range = 28, ally = true, color = GREEN },
            { key = "enchantedForest",  name = "Enchanted Forest",  ids = { 85804 }, shape = "ground", radius = 8, duration = 6, range = 28, ally = true, color = GREEN },
            { key = "healingThicket",   name = "Healing Thicket",   ids = { 85807 }, shape = "ground", radius = 8, duration = 6, range = 28, ally = true, color = GREEN },
        },
    },
    {
        name = "Templar",
        skills = {
            { key = "ritualOfRetribution", name = "Ritual of Retribution", ids = { 22259 }, shape = "self", radius = 12, duration = 20, ally = false, color = { 1.00, 0.75, 0.15 } },
            { key = "extendedRitual",      name = "Extended Ritual",       ids = { 22262 }, shape = "self", radius = 12, duration = 30, ally = true,  color = { 1.00, 0.85, 0.25 } },
            { key = "channeledFocus",      name = "Channeled Focus",       ids = { 24164 }, shape = "self", radius = 3,  duration = 25, ally = false, personal = true, color = { 0.40, 0.80, 1.00 } },
            { key = "restoringFocus",      name = "Restoring Focus",       ids = { 24166 }, shape = "self", radius = 3,  duration = 20, ally = false, personal = true, color = { 0.40, 0.80, 1.00 } },
        },
    },
    {
        name = "Dragonknight",
        skills = {
            -- Ardent Flame (1.6.9). Ground, 22 m range, 8 m radius, 15 s; matched by name, real size/duration read from the game
            { key = "fireKeeper",    name = "Fire Keeper",    ids = {}, shape = "ground", radius = 8, duration = 15, range = 22, ally = true, color = { 1.00, 0.55, 0.20 } },
            { key = "hearthAndHome", name = "Hearth and Home", ids = {}, shape = "ground", radius = 8, duration = 15, range = 22, ally = true, color = { 1.00, 0.55, 0.20 } },
            -- Ultimate (1.10.0). Only this morph: it buffs the group. Planted 1.5 m in front of you
            -- (measured from a screenshot, 1.10.1); it doesn't heal, so ally = false
            { key = "standardOfMight", name = "Standard of Might", ids = { 32947 }, shape = "self", forward = 1.5, radius = 8, duration = 16, ally = false, color = { 1.00, 0.30, 0.10 } },
            -- Draconic Power (1.10.0). Instant buff for you and group members within 12 m (6 s less projectile damage)
            { key = "protectTheBrood", name = "Protect the Brood", ids = { 21017 }, shape = "pulse", radius = 12, duration = 6, ally = false, color = { 1.00, 0.80, 0.30 } },
        },
    },
    {
        name = "Arcanist",
        skills = {
            { key = "glyphicOfTheTides", name = "Glyphic of the Tides", ids = {}, shape = "ground", radius = 15, duration = 15, range = 28, ally = true, color = GREEN },
            { key = "resonatingGlyphic", name = "Resonating Glyphic",   ids = {}, shape = "ground", radius = 15, duration = 15, range = 28, ally = true, color = GREEN },
        },
    },
    {
        name = "Undaunted",
        skills = {
            { key = "energyOrb",   name = "Energy Orb",   ids = {}, shape = "orb", radius = 8, duration = 10, speed = 1.5, ally = false, color = GREEN },
            { key = "mysticOrb",   name = "Mystic Orb",   ids = {}, shape = "orb", radius = 8, duration = 10, speed = 1.2, ally = false, color = { 0.75, 0.35, 1.00 } },
        },
    },
    {
        name = "Assault",
        skills = {
            { key = "echoingVigor", name = "Echoing Vigor", ids = {}, shape = "pulse", radius = 15, duration = 16, ally = false, color = GREEN },
        },
    },
    {
        name = "Nightblade",
        skills = {
            { key = "bolsteringDarkness", name = "Bolstering Darkness", ids = {}, shape = "self", radius = 5, duration = 13, ally = false, color = { 0.65, 0.35, 1.00 } },
        },
    },
    {
        name = "Alliance War (Support)",
        skills = {
            { key = "siegeWeaponShield", name = "Siege Weapon Shield", ids = {}, shape = "self", radius = 10, duration = 20, ally = false, color = { 0.30, 0.60, 1.00 } },
            { key = "propellingShield",  name = "Propelling Shield",   ids = {}, shape = "self", radius = 10, duration = 20, ally = false, color = { 0.30, 0.60, 1.00 } },
        },
    },
}

-- User-added abilities (radius/duration come from saved variables)
GHM.CUSTOM_SKILL = { key = "custom", name = "Custom abilities", ids = {}, shape = "ground", radius = 8, duration = 10, range = 28, ally = true, color = GREEN }

GHM.SHAPE_LABELS = {
    ground = "placed",
    self   = "at your feet",
    pulse  = "burst around you",
    rect   = "in front of you",
    orb    = "moving orb",
}

GHM.skillsByKey = {}
GHM.skillsById = {}
GHM.skillsByName = {}
-- [ability id] = skill, or false if not tracked (1.7.4): a fight repeats the same few
-- hundred ids, and matching one by name means formatting strings every time
local idCache = {}

local function NormalizeName(name)
    if not name or name == "" then return nil end
    return zo_strlower(zo_strformat(SI_ABILITY_NAME, name))
end
GHM.NormalizeName = NormalizeName

local function Register(skill)
    GHM.skillsByKey[skill.key] = skill
    local n = NormalizeName(skill.name)
    if n then GHM.skillsByName[n] = skill end
    for _, id in ipairs(skill.ids) do
        GHM.skillsById[id] = skill
        -- also learn the localized name so non-English clients match by name
        local localized = NormalizeName(GetAbilityName(id))
        if localized and not GHM.skillsByName[localized] then
            GHM.skillsByName[localized] = skill
        end
    end
end

function GHM.BuildSkillLookups()
    GHM.skillsByKey, GHM.skillsById, GHM.skillsByName = {}, {}, {}
    idCache = {}
    for _, group in ipairs(GHM.SKILL_GROUPS) do
        for _, skill in ipairs(group.skills) do Register(skill) end
    end
    Register(GHM.CUSTOM_SKILL)
end

-- Parses the "custom abilities" text (comma/newline separated names or IDs)
function GHM.ApplyCustomAbilities(text)
    local custom = GHM.CUSTOM_SKILL
    custom.ids = {}
    local extraNames = {}
    for entry in zo_strgmatch(text or "", "[^,\n]+") do
        entry = zo_strtrim(entry)
        if entry ~= "" then
            local id = tonumber(entry)
            if id then
                custom.ids[#custom.ids + 1] = id
            else
                extraNames[#extraNames + 1] = entry
            end
        end
    end
    GHM.BuildSkillLookups()
    for _, name in ipairs(extraNames) do
        local n = NormalizeName(name)
        if n then GHM.skillsByName[n] = custom end
    end
end

-- the tracked skill for an ability: by id, else by the name given, else by the id's own name
function GHM.FindSkill(abilityId, abilityName)
    if not abilityId or abilityId == 0 then
        local n = NormalizeName(abilityName)
        return n and GHM.skillsByName[n] or nil
    end
    local cached = idCache[abilityId]
    if cached ~= nil then return cached or nil end
    local skill = GHM.skillsById[abilityId]
    if not skill then
        local n = NormalizeName(abilityName)
        skill = n and GHM.skillsByName[n]
        if not skill then
            n = NormalizeName(GetAbilityName(abilityId))
            skill = n and GHM.skillsByName[n]
        end
    end
    idCache[abilityId] = skill or false
    return skill or nil
end
