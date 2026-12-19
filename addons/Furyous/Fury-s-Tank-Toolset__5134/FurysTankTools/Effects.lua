-- Fury's Tank Toolset - one reader for buffs and debuffs (1.0.17)
-- The meter, the Battle Box, the tank page, the fight details and the crosshair warning all need
-- to know which effects are on you, on the boss and on your group. Before, each of them read the
-- game's lists on its own, several times a second, and cleaned every name again each time. Now
-- they all ask here:
--   a name is cleaned once and remembered;
--   your own effects are read again only when the game says one of them changed (and once a
--   second anyway, as a safety net);
--   a boss's or a group member's effects are read at most once every 200 ms, however many parts
--   ask; the enemy under the crosshair once per frame.
-- The lists handed out are never changed afterwards, so a part may keep one.

local TT = FurysTankTools

local NAME = "FurysTankTools_Effects"
local PLAYER_KEEP = 1000       -- ms: your effects are read again at least this often
local OTHER_KEEP = 200         -- ms: a boss or a group member
local SAME_FORMAT = GetString(SI_ABILITY_NAME) == "<<1>>"

------------------------------------------------------------------------------
-- Names, cleaned once
------------------------------------------------------------------------------
local abilityNames = {}        -- as the game sends it -> as an ability name
local plainNames = {}          -- as the game sends it -> plain ("<<1>>")

function TT.AbilityName(raw)
    if raw == nil then raw = "" end
    local name = abilityNames[raw]
    if name == nil then
        name = zo_strformat(SI_ABILITY_NAME, raw)
        abilityNames[raw] = name
    end
    return name
end

function TT.PlainName(raw)
    if raw == nil then raw = "" end
    local name = plainNames[raw]
    if name == nil then
        name = zo_strformat("<<1>>", raw)
        plainNames[raw] = name
    end
    return name
end

------------------------------------------------------------------------------
-- Effects on a unit
------------------------------------------------------------------------------
local cache = {}               -- unit tag -> { at, ability = { [name] = true }, plain = { ... } }
local playerChanged = true
local watching = false

local function OnPlayerEffect()
    playerChanged = true
end

local function OnReticle()
    cache.reticleover = nil
end

-- Starts watching the first time anything asks (so nothing runs with every feature off).
local function Watch()
    if watching then return end
    watching = true
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_EFFECT_CHANGED, OnPlayerEffect)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_RETICLE_TARGET_CHANGED, OnReticle)
end

-- 1.0.28: stops watching when a fight ends (or fight tracking is turned off). The next read
-- starts it again and reads fresh.
function TT.EffectsRest()
    if not watching then return end
    watching = false
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_EFFECT_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_RETICLE_TARGET_CHANGED)
    playerChanged = true
    cache.reticleover = nil
end

local function Entry(unit)
    Watch()
    local now = GetFrameTimeMilliseconds()
    local entry = cache[unit]
    if entry then
        local age = now - entry.at
        if unit == "player" then
            if not playerChanged and age >= 0 and age < PLAYER_KEEP then return entry end
        elseif unit == "reticleover" then
            if age == 0 then return entry end
        elseif age >= 0 and age < OTHER_KEEP then
            return entry
        end
    end
    local ability = {}
    for index = 1, GetNumBuffs(unit) do
        ability[TT.AbilityName(GetUnitBuffInfo(unit, index))] = true
    end
    entry = { at = now, ability = ability }
    cache[unit] = entry
    if unit == "player" then playerChanged = false end
    return entry
end

-- The effects on a unit, by ability name: { ["Major Resolve"] = true, ... }.
function TT.Effects(unit)
    return Entry(unit).ability
end

-- The same, by plain name (how set names are written). In most languages it is the same list.
function TT.EffectsPlain(unit)
    local entry = Entry(unit)
    if SAME_FORMAT then return entry.ability end
    if not entry.plain then
        local plain = {}
        for index = 1, GetNumBuffs(unit) do
            plain[TT.PlainName(GetUnitBuffInfo(unit, index))] = true
        end
        entry.plain = plain
    end
    return entry.plain
end

------------------------------------------------------------------------------
-- The enemy to read debuffs from: the first living boss, or else a hostile enemy under the
-- crosshair. (Was written out twice, in Page.lua and FightDetails.lua.)
------------------------------------------------------------------------------
local BOSS_TAGS = {}
for index = 1, MAX_BOSSES do BOSS_TAGS[index] = "boss" .. index end
TT.BOSS_TAGS = BOSS_TAGS

function TT.TargetUnit()
    for index = 1, #BOSS_TAGS do
        local tag = BOSS_TAGS[index]
        if DoesUnitExist(tag) and not IsUnitDead(tag) then return tag end
    end
    local unit = "reticleover"
    if not DoesUnitExist(unit) or IsUnitPlayer(unit) or IsUnitDead(unit) then return nil end
    if GetUnitReaction(unit) ~= UNIT_REACTION_HOSTILE then return nil end
    return unit
end
