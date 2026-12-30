-- Skill list. To add a morph: put its effect id into "effects".
RaidTools.SkillTimers = {}
local ST = RaidTools.SkillTimers

ST.name = "SkillTimers"

-- kind:
--   single : one hit when the effect ends
--   phases : two hits, each with its own effect id (value = phase number)
--   waves  : aura hitting every "period" seconds
--   armed  : no countdown, shown until it procs or expires
ST.skills = {
    {
        key = "deepFissure", kind = "phases", color = { 0.30, 0.75, 0.35 },
        effects = { [86015] = 1, [178028] = 2 },
        secondAt = 9.0,  -- second hit, seconds after the cast (measured in game)
    },
    {
        key = "proxDet", kind = "single", color = { 0.45, 0.45, 0.95 },
        effects = { [61500] = 1 },
    },
    {
        key = "incinerate", kind = "waves", color = { 0.95, 0.45, 0.15 },
        effects = { [32853] = 1 },
        period = 5, waves = 3,
    },
    {
        key = "soulOfFlame", kind = "single", color = { 0.90, 0.20, 0.25 },
        effects = { [32792] = 1 },
    },
    {
        key = "contingency", kind = "armed", color = { 0.20, 0.75, 0.85 },
        effects = { [217528] = 1 },
    },
}

ST.byId, ST.byKey = {}, {}
for _, skill in ipairs(ST.skills) do
    ST.byKey[skill.key] = skill
    for id in pairs(skill.effects) do
        ST.byId[id] = skill
    end
end

ST.defaults = {
    left = 600, top = 300,
    width = 320, rowHeight = 28, scale = 1,
    warnAt = 1.0,
    barScale = 8,         -- seconds that fill the whole bar, same for every row
    contingencyOnTop = false,
    deepFissureTick = 1,  -- 1, 2 or 0 (both, one after another)
    incinerateWave = 1,   -- 1, 2, 3 or 0 (each next one)
    -- look
    showBg = true, bgAlpha = 0.6,
    barAlpha = 0.85,
    mirror = false,
    growUp = false,
    gap = 2,              -- space between rows
    showIcon = true, showName = true, showAccount = true, showTime = true,
    fontSize = 18,
    fontStyle = "soft-shadow-thin",
    contingencyIconOnly = false,
    colors = {},          -- filled below from ST.skills
    enabled = { deepFissure = true, proxDet = true, incinerate = true, soulOfFlame = true, contingency = true },
    offset = { deepFissure = 0, proxDet = 0, incinerate = 0, soulOfFlame = 0 }, -- ms
}

for _, skill in ipairs(ST.skills) do
    local c = skill.color
    ST.defaults.colors[skill.key] = { c[1], c[2], c[3] }
end

-- { min, max, step } for the settings sliders
ST.limits = {
    left = { -10000, 10000 }, top = { -10000, 10000 },
    width = { 200, 600, 10 }, rowHeight = { 20, 50, 1 }, scale = { 0.5, 2, 0.05 },
    gap = { 0, 30, 1 }, fontSize = { 10, 32, 1 },
    bgAlpha = { 0, 1, 0.05 }, barAlpha = { 0, 1, 0.05 },
    barScale = { 3, 15, 1 }, warnAt = { 0, 3, 0.1 },
    offset = { -1000, 1000, 50 },
}

ST.choices = {
    deepFissureTick = { 0, 1, 2 },
    incinerateWave = { 0, 1, 2, 3 },
    fontStyle = { "none", "shadow", "soft-shadow-thin", "soft-shadow-thick", "outline", "thick-outline" },
}

-- Ulfsild's Contingency has a separate effect per focus script. Besides the known id,
-- variants are recognised by the grimoire they belong to or by their name.
local BASE = 217528
local EXCLUDED = { [217608] = true, [222285] = true, [240150] = true } -- warding and healing
local cache = {}

local function detect(abilityId)
    if EXCLUDED[abilityId] then return false end
    local name = string.lower(GetAbilityName(abilityId))
    if string.find(name, "healing contingency", 1, true) or string.find(name, "warding contingency", 1, true) then
        return false
    end
    local grimoire = GetAbilityCraftedAbilityId(BASE)
    if grimoire ~= 0 and GetAbilityCraftedAbilityId(abilityId) == grimoire then return true end
    return string.find(name, "contingency", 1, true) ~= nil
end

function ST.IsContingency(abilityId)
    if cache[abilityId] == nil then cache[abilityId] = detect(abilityId) end
    return cache[abilityId]
end
