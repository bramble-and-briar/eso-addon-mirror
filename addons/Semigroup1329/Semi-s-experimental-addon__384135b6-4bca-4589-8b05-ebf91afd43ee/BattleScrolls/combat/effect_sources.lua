if not BattleScrollsEnvironment.enabled then
    return
end

-- What EVENT_EFFECT_CHANGED leaves out and EVENT_COMBAT_EVENT has
--
-- 1. Some effects are never shown to add-ons: no effect event, not in GetUnitBuffInfo. Their gain and fade
--    still arrive as combat events (HIDDEN_EFFECTS below).
-- 2. Every source of a Major or Minor is an effect of its own, also hidden. The client merges them into the
--    one visible entry and credits that entry to one player. The combat events of the player's own sources
--    say when his was really on.
--
-- The listener runs outside combat too: auras and prebuffs start before the fight. Everything is kept by
-- unitId. effects.lua connects unitIds to bosses, enemies and group members, and asks here for the state.
--
-- The client reports the fade before it changes the visible entry, and the gain after it. The fade never names
-- who had cast the effect, not even when it was the player (the client passes no source to it).

BattleScrolls = BattleScrolls or {}

---@class EffectSources
local effectSources = {}
BattleScrolls.effectSources = effectSources

-- The player's effects are kept under this key, whatever his current unitId is. No unitId is negative
local PLAYER_KEY = -1
effectSources.PLAYER_KEY = PLAYER_KEY

local LUCENT_ECHOES = 220015
-- On the wearer only. The set does nothing for him, though he has 220015 as well
local LUCENT_ECHOES_WEARER = 220061

---Hidden effects with an uptime of their own, by the list they belong in
---@type table<number, number>
local HIDDEN_EFFECTS = {
    [95134] = BUFF_EFFECT_TYPE_DEBUFF, -- Concussion
    [95136] = BUFF_EFFECT_TYPE_DEBUFF, -- Chilled
    [178118] = BUFF_EFFECT_TYPE_DEBUFF, -- Overcharged
    [178123] = BUFF_EFFECT_TYPE_DEBUFF, -- Sundered
    [178127] = BUFF_EFFECT_TYPE_DEBUFF, -- Diseased
    [124834] = BUFF_EFFECT_TYPE_DEBUFF, -- Taunt Immunity, next to Off Balance Immunity, which the game lists as a debuff
    [LUCENT_ECHOES] = BUFF_EFFECT_TYPE_BUFF,
}
effectSources.HIDDEN_EFFECTS = HIDDEN_EFFECTS

-- One application is reported two or three times over
local REPEAT_WINDOW_MS = 35

---A hidden effect that is on a unit now. A unit has one entry of it, whoever applies it: a new application takes
---the entry over, and it ends once. (Two wearers of Lucent Echoes in one group have an aura each, so there the
---first of the two to stop ends it here.)
---@class HiddenEffect
---@field isOwn boolean Whether the player was the last to apply it
---@field sinceMs number
---@field appliedMs number

-- [abilityId][unitKey]
---@type table<number, table<number, HiddenEffect>>
local hidden = {}
for abilityId in pairs(HIDDEN_EFFECTS) do hidden[abilityId] = {} end

---@type table<number, boolean>
local lucentWearers = {}

-- When the player / somebody else last applied a source of a Major or Minor: [unitKey][source abilityId], while
-- it is on
---@type table<number, table<number, number>>
local ownSources, otherSources = {}, {}
-- [unitKey][buff type] once the player has had a source of it there, so that "none on" can be told from "nothing
-- known"
---@type table<number, table<number, boolean>>
local ownBuffTypes = {}

-- What the unitIds in combat events stand for. "player" is always known; bosses, enemies and group members
-- are linked by effects.lua from their effect events
---@type table<string, number>
local unitKeyByStorageKey = { player = PLAYER_KEY }
---@type table<number, string>
local memberByUnitKey = {}

-- GetAbilityBuffType is asked once per ability
---@type table<number, number>
local buffTypes = {}

---@param storageKey string "player", unitTag for bosses, displayName for group, TrackedEnemy.key
---@return number|nil unitKey
function effectSources.GetUnitKey(storageKey)
    return unitKeyByStorageKey[storageKey]
end

---@param unitKey number
---@return string|nil displayName
function effectSources.GetMember(unitKey)
    return memberByUnitKey[unitKey]
end

---@param storageKey string
function effectSources.UnlinkUnit(storageKey)
    local unitKey = unitKeyByStorageKey[storageKey]
    if not unitKey then return end
    unitKeyByStorageKey[storageKey] = nil
    -- A member can have been tracked as an enemy first, under another storage key
    if memberByUnitKey[unitKey] == storageKey then memberByUnitKey[unitKey] = nil end
end

---@param storageKey string
---@param unitKey number
---@param isMember boolean Whether it is a group member, whose link outlives the fight
function effectSources.LinkUnit(storageKey, unitKey, isMember)
    effectSources.UnlinkUnit(storageKey)
    unitKeyByStorageKey[storageKey] = unitKey
    if isMember then memberByUnitKey[unitKey] = storageKey end
end

---The Major/Minor an ability belongs to, 0 for none
---@param abilityId number
---@return number buffType
function effectSources.GetBuffType(abilityId)
    local buffType = buffTypes[abilityId]
    if not buffType then
        buffType = GetAbilityBuffType(abilityId, "player")
        buffTypes[abilityId] = buffType
    end
    return buffType
end

---@param abilityId number
---@param unitKey number
---@return HiddenEffect|nil
function effectSources.GetHidden(abilityId, unitKey)
    if abilityId == LUCENT_ECHOES and lucentWearers[unitKey] then return nil end
    return hidden[abilityId][unitKey]
end

---Whether the player has a source of this Major/Minor on the unit
---@param unitKey number
---@param buffType number
---@return boolean|nil isOwn nil if none of his was seen there yet
function effectSources.HasOwnSource(unitKey, buffType)
    if not ownBuffTypes[unitKey] or not ownBuffTypes[unitKey][buffType] then return nil end
    for abilityId in pairs(ownSources[unitKey]) do
        if effectSources.GetBuffType(abilityId) == buffType then return true end
    end
    return false
end

---Drops what is known about the sources of one Major/Minor, when the visible entry is gone: an end can go
---unreported, and a new entry starts anew
---@param unitKey number
---@param buffType number
function effectSources.ForgetSources(unitKey, buffType)
    for _, sources in ipairs({ ownSources[unitKey] or {}, otherSources[unitKey] or {} }) do
        for abilityId in pairs(sources) do
            if effectSources.GetBuffType(abilityId) == buffType then sources[abilityId] = nil end
        end
    end
    if ownBuffTypes[unitKey] then ownBuffTypes[unitKey][buffType] = nil end
end

---@param unitKey number
local function forgetAllSources(unitKey)
    ownSources[unitKey], otherSources[unitKey], ownBuffTypes[unitKey] = nil, nil, nil
end

---Drops a unit that died or whose unitId is no longer used
---@param unitKey number
function effectSources.ForgetUnit(unitKey)
    forgetAllSources(unitKey)
    lucentWearers[unitKey] = nil
    for abilityId in pairs(HIDDEN_EFFECTS) do hidden[abilityId][unitKey] = nil end
end

---Drops the hidden debuffs of a unit that died. All of them are short, and their end can go unreported
---@param unitKey number
function effectSources.ForgetHiddenDebuffs(unitKey)
    for abilityId, effectType in pairs(HIDDEN_EFFECTS) do
        if effectType == BUFF_EFFECT_TYPE_DEBUFF then hidden[abilityId][unitKey] = nil end
    end
end

---Drops everybody who is no longer in the group
---@param displayNames table<string, boolean> The current members
function effectSources.KeepMembers(displayNames)
    for unitKey, displayName in pairs(memberByUnitKey) do
        if not displayNames[displayName] then
            effectSources.UnlinkUnit(displayName)
            effectSources.ForgetUnit(unitKey)
        end
    end
end

---@param abilityId number
---@param unitKey number
---@param isOwn boolean
---@param gained boolean
local function trackHidden(abilityId, unitKey, isOwn, gained)
    if not gained then
        hidden[abilityId][unitKey] = nil
        return
    end
    local nowMs = GetGameTimeMilliseconds()
    local effect = hidden[abilityId][unitKey]
    if not effect then
        hidden[abilityId][unitKey] = { isOwn = isOwn, sinceMs = nowMs, appliedMs = nowMs }
    elseif nowMs - effect.appliedMs > REPEAT_WINDOW_MS then
        effect.isOwn, effect.appliedMs = isOwn, nowMs
    end
end

---@param map table<number, table<number, any>>
---@param unitKey number
---@param key number
---@param value any
local function setForUnit(map, unitKey, key, value)
    local values = map[unitKey]
    if not values then
        values = {}
        map[unitKey] = values
    end
    values[key] = value
end

---Notes the start or end of a source of a Major or Minor
---@param abilityId number
---@param unitKey number
---@param buffType number
---@param isOwn boolean Known for a start only
---@param gained boolean
---@return boolean isOwnChange Whether it was one of the player's
local function trackSource(abilityId, unitKey, buffType, isOwn, gained)
    if gained then
        setForUnit(isOwn and ownSources or otherSources, unitKey, abilityId, GetGameTimeMilliseconds())
        if isOwn then setForUnit(ownBuffTypes, unitKey, buffType, true) end
        return isOwn
    end
    -- The same ability lasts equally long for everybody, so of two the one applied first is the one that ended
    local ownMs = ownSources[unitKey] and ownSources[unitKey][abilityId]
    local otherMs = otherSources[unitKey] and otherSources[unitKey][abilityId]
    if ownMs and (not otherMs or ownMs <= otherMs) then
        ownSources[unitKey][abilityId] = nil
        return true
    end
    if otherMs then otherSources[unitKey][abilityId] = nil end
    return false
end

---@param gained boolean
---@param sourceType number
---@param targetType number
---@param sourceUnitId number
---@param targetUnitId number
---@param abilityId number
local function onEffect(gained, sourceType, targetType, sourceUnitId, targetUnitId, abilityId)
    local unitKey = targetType == COMBAT_UNIT_TYPE_PLAYER and PLAYER_KEY or targetUnitId
    local isOwn = sourceType == COMBAT_UNIT_TYPE_PLAYER
    BattleScrolls.groupMembers.OnEffect(gained, unitKey, sourceType, sourceUnitId, abilityId)

    if HIDDEN_EFFECTS[abilityId] then
        trackHidden(abilityId, unitKey, isOwn, gained)
        BattleScrolls.effects.syncHidden(BattleScrolls.state, unitKey, abilityId)
    elseif abilityId == LUCENT_ECHOES_WEARER then
        lucentWearers[unitKey] = gained or nil
        BattleScrolls.effects.syncHidden(BattleScrolls.state, unitKey, LUCENT_ECHOES)
    else
        local buffType = effectSources.GetBuffType(abilityId)
        if buffType ~= 0 and trackSource(abilityId, unitKey, buffType, isOwn, gained) then
            BattleScrolls.effects.syncOwnSource(BattleScrolls.state, unitKey, buffType)
        end
    end
end

---Drops enemies once a fight is over; what is on the player and his group carries into the next one
function effectSources:OnStatePreReset()
    for _, sources in ipairs({ ownSources, otherSources }) do
        for unitKey in pairs(sources) do
            if unitKey ~= PLAYER_KEY and not memberByUnitKey[unitKey] then forgetAllSources(unitKey) end
        end
    end
    for storageKey, unitKey in pairs(unitKeyByStorageKey) do
        if unitKey ~= PLAYER_KEY and not memberByUnitKey[unitKey] then unitKeyByStorageKey[storageKey] = nil end
    end
    for abilityId, effectType in pairs(HIDDEN_EFFECTS) do
        if effectType == BUFF_EFFECT_TYPE_DEBUFF then hidden[abilityId] = {} end
    end
end

---Every unit gets a new unitId in the next zone, and nothing on the old ones is reported as faded. Effects
---the player keeps are sent again while the new zone loads
local function onPlayerDeactivated()
    ownSources, otherSources, ownBuffTypes = {}, {}, {}
    lucentWearers = {}
    unitKeyByStorageKey = { player = PLAYER_KEY }
    memberByUnitKey = {}
    for abilityId in pairs(HIDDEN_EFFECTS) do
        hidden[abilityId] = {}
        -- The others are closed when they are linked to their new unitId
        BattleScrolls.effects.syncHidden(BattleScrolls.state, PLAYER_KEY, abilityId)
    end
end

---Keeps the unitIds of members known outside combat, when effects.lua does not listen: otherwise one who goes
---out of view before the first fight and comes back with other gear is not recognised, and keeps the old sets
local function onGroupEffect(_, changeType, _, _, unitTag, _, _, _, _, _, _, _, _, _, unitId)
    local state = BattleScrolls.state
    if state.initialized or changeType == EFFECT_RESULT_FADED then return end
    if AreUnitsEqual("player", unitTag) or IsGroupCompanionUnitTag(unitTag) then return end
    if not BattleScrolls.effects.isTracked("group", BUFF_EFFECT_TYPE_BUFF) then return end
    BattleScrolls.effects.linkUnit(state, BattleScrolls.effects.getGroupDisplayName(unitTag), unitId, true)
end

---A member who comes back into view gets a new unit, usually with the same unitId, and everything on him is
---reported as gained again
local function onGroupUnitCreated(_, unitTag)
    local unitKey = unitKeyByStorageKey[BattleScrolls.effects.getGroupDisplayName(unitTag)]
    if not unitKey then return end
    BattleScrolls.groupMembers.OnReturn(unitKey)
    BattleScrolls.effects.forgetSources(BattleScrolls.state, unitKey)
end

function effectSources:Initialize()
    BattleScrolls.state:RegisterObserver(self)

    local results = {
        [ACTION_RESULT_EFFECT_GAINED] = true,
        [ACTION_RESULT_EFFECT_GAINED_DURATION] = true,
        [ACTION_RESULT_EFFECT_FADED] = false,
    }
    for expectedResult, gained in pairs(results) do
        local name = "BattleScrolls_EffectSource" .. expectedResult
        EVENT_MANAGER:RegisterForEvent(name, EVENT_COMBAT_EVENT,
            function(_, _, _, _, _, _, _, sourceType, _, targetType, _, _, _, _, sourceUnitId, targetUnitId, abilityId)
                onEffect(gained, sourceType, targetType, sourceUnitId, targetUnitId, abilityId)
            end)
        EVENT_MANAGER:AddFilterForEvent(name, EVENT_COMBAT_EVENT,
            REGISTER_FILTER_COMBAT_RESULT, expectedResult, REGISTER_FILTER_IS_ERROR, false)
    end

    EVENT_MANAGER:RegisterForEvent("BattleScrolls_EffectSources", EVENT_PLAYER_DEACTIVATED, onPlayerDeactivated)
    EVENT_MANAGER:RegisterForEvent("BattleScrolls_EffectSourcesGroup", EVENT_UNIT_CREATED, onGroupUnitCreated)
    EVENT_MANAGER:AddFilterForEvent("BattleScrolls_EffectSourcesGroup", EVENT_UNIT_CREATED,
        REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    EVENT_MANAGER:RegisterForEvent("BattleScrolls_EffectSourcesMember", EVENT_EFFECT_CHANGED, onGroupEffect)
    EVENT_MANAGER:AddFilterForEvent("BattleScrolls_EffectSourcesMember", EVENT_EFFECT_CHANGED,
        REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
end
