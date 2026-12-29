if not BattleScrollsEnvironment.enabled then
    return
end

-- Effect Event Registration for BattleScrolls
-- Owns combat-time EVENT_EFFECT_CHANGED subscriptions and routes them to
-- lightweight core consumers (boss identity, shields) plus optional effect
-- uptime tracking.

BattleScrolls = BattleScrolls or {}

---@type BattleScrollsEffects
local effects = BattleScrolls.effects

---@class EffectsEvents : StateObserver
---@field Initialize fun(self: EffectsEvents) Register as state observer
---@field Cleanup fun(self: EffectsEvents) Unregister all event handlers
local effectsEvents = {}
BattleScrolls.effectsEvents = effectsEvents

---@type string
local PATTERN_GROUP = "^group"
local BOSS_TAGS = BattleScrolls.constants.BOSS_TAGS
local ENEMY_TAGS = { "", "reticleover" }
local DEATH_RESULTS = { ACTION_RESULT_DIED, ACTION_RESULT_DIED_XP, ACTION_RESULT_KILLING_BLOW }

local trackPlayerEffectsThisCombat = false
local trackBossEffectsThisCombat = false
local trackGroupEffectsThisCombat = false

-- =============================================================================
-- SETTINGS HELPERS
-- =============================================================================

---@return boolean
local function isPlayerEffectsNeeded()
    local settings = BattleScrolls.storage and BattleScrolls.storage.savedVariables and BattleScrolls.storage.savedVariables.settings
    if settings and settings.effectTrackingEnabled == false then return false end
    local buffs = not (settings and settings.trackPlayerBuffs == false)
    local debuffs = not (settings and settings.trackPlayerDebuffs == false)
    return buffs or debuffs
end

---@return boolean
local function isBossEffectsNeeded()
    local settings = BattleScrolls.storage and BattleScrolls.storage.savedVariables and BattleScrolls.storage.savedVariables.settings
    if settings and settings.effectTrackingEnabled == false then return false end
    return not (settings and settings.trackBossDebuffs == false)
end

---@return boolean
local function isEliteEffectsNeeded()
    local settings = BattleScrolls.storage and BattleScrolls.storage.savedVariables and BattleScrolls.storage.savedVariables.settings
    if settings and settings.effectTrackingEnabled == false then return false end
    return not (settings and settings.trackEliteEffects == false)
end

---@return boolean
local function isGroupEffectsNeeded()
    local settings = BattleScrolls.storage and BattleScrolls.storage.savedVariables and BattleScrolls.storage.savedVariables.settings
    if settings and settings.effectTrackingEnabled == false then return false end
    return not (settings and settings.trackGroupBuffs == false)
end

-- =============================================================================
-- EVENT HANDLERS
-- =============================================================================

local function onPlayerEffect(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
                              stackCount, iconName, deprecatedBuffType, effectType, abilityType,
                              statusEffectType, unitName, unitId, abilityId, sourceType)
    local s = BattleScrolls.state
    if not s then return end

    local shieldTracker = BattleScrolls.shields
    if shieldTracker and shieldTracker.OnEffectChanged then
        shieldTracker:OnEffectChanged(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
            stackCount, iconName, deprecatedBuffType, effectType, abilityType,
            statusEffectType, unitName, unitId, abilityId, sourceType)
    end

    local traumaTracker = BattleScrolls.trauma
    if traumaTracker and traumaTracker.OnEffectChanged then
        traumaTracker:OnEffectChanged(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
            stackCount, iconName, deprecatedBuffType, effectType, abilityType,
            statusEffectType, unitName, unitId, abilityId, sourceType)
    end

    if changeType ~= EFFECT_RESULT_FADED then
        BattleScrolls.groupMembers.OnVisibleEffect(BattleScrolls.effectSources.PLAYER_KEY, abilityId)
    end

    if trackPlayerEffectsThisCombat then
        effects.handlePlayerEffect(s, changeType, effectSlot, effectType, stackCount, abilityId, sourceType, beginTime)
    end
end

local function onBossEffect(_eventCode, changeType, effectSlot, _effectName, unitTag, beginTime, _endTime,
                            stackCount, _iconName, _deprecatedBuffType, effectType, abilityType,
                            _statusEffectType, unitName, unitId, abilityId, sourceType)
    local s = BattleScrolls.state
    if not s then return end
    -- Correlate boss unitTag↔unitId from authoritative effect events (non-faded only;
    -- faded events can maybe carry stale unitIds from despawned bosses)
    if changeType ~= EFFECT_RESULT_FADED then
        -- Detect tag reuse before CorrelateBossUnitId replaces old BossData
        if s.bossNames[unitTag] and s.bossNames[unitTag] ~= unitName then
            local oldBossData = s.bossesByTag[unitTag]
            effects.retireBossTag(s, unitTag, oldBossData and oldBossData.unitId)
        end
        s:CorrelateBossUnitId(unitTag, unitId, unitName)
    end
    if trackBossEffectsThisCombat then
        -- Z'en/DoT-count tracking rides the same gate as boss effect tracking
        BattleScrolls.zen.handleBossEffect(s, changeType, effectSlot, unitTag, effectType, abilityType, abilityId, sourceType)
        effects.handleBossEffect(s, changeType, effectSlot, unitTag, effectType, stackCount, abilityId, unitId, sourceType, beginTime)
    end
end

local function onGroupEffect(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
                             stackCount, iconName, deprecatedBuffType, effectType, abilityType,
                             statusEffectType, unitName, unitId, abilityId, sourceType)
    local s = BattleScrolls.state
    if not s then return end
    if AreUnitsEqual("player", unitTag) then return end
    if IsGroupCompanionUnitTag(unitTag) then return end

    local shieldTracker = BattleScrolls.shields
    if shieldTracker and shieldTracker.OnEffectChanged then
        shieldTracker:OnEffectChanged(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
            stackCount, iconName, deprecatedBuffType, effectType, abilityType,
            statusEffectType, unitName, unitId, abilityId, sourceType)
    end

    if trackGroupEffectsThisCombat then
        if changeType ~= EFFECT_RESULT_FADED then BattleScrolls.groupMembers.OnVisibleEffect(unitId, abilityId) end
        effects.handleGroupEffect(s, changeType, effectSlot, unitTag, effectType, stackCount, abilityId, unitId, sourceType, beginTime, endTime)
    end
end

---Enemies without a boss tag. The client sends an event once per tag a unit has, so these are the ones
---under no tag at all or only under the crosshair
local function onEnemyEffect(_eventCode, changeType, effectSlot, _effectName, unitTag, beginTime, _endTime,
                             stackCount, _iconName, _deprecatedBuffType, effectType, _abilityType,
                             _statusEffectType, unitName, unitId, abilityId, sourceType)
    effects.handleEnemyEffect(BattleScrolls.state, changeType, effectSlot, unitTag, effectType, stackCount, abilityId, unitName, unitId, sourceType, beginTime)
end

local function onReticleTargetChanged()
    effects.handleReticleTarget(BattleScrolls.state)
end

---Death of any unit. EVENT_UNIT_DEATH_STATE_CHANGED has no unitId, and none at all for units without a tag
local function onDeathResult(_eventCode, _result, _isError, _abilityName, _abilityGraphic, _actionSlotType, _sourceName,
                             _sourceType, _targetName, _targetType, _hitValue, _powerType, _damageType, _log, _sourceUnitId, targetUnitId)
    effects.handleEnemyDeath(BattleScrolls.state, targetUnitId)
end

local function onPlayerDeathState(_eventCode, unitTag, isDead)
    if not AreUnitsEqual("player", unitTag) then return end
    local s = BattleScrolls.state
    if not s then return end
    if isDead then
        effects.handlePlayerDeath(s)
    else
        effects.handlePlayerAlive(s)
    end
end

local function onBossDeathState(_eventCode, unitTag, isDead)
    local s = BattleScrolls.state
    if not s then return end
    if isDead then
        effects.handleUnitDeath(s, unitTag)
        BattleScrolls.zen.handleUnitDeath(s, unitTag)
    else
        effects.handleUnitAlive(s, unitTag)
        BattleScrolls.zen.handleUnitAlive(s, unitTag)
    end
end

local function onGroupDeathState(_eventCode, unitTag, isDead)
    if AreUnitsEqual("player", unitTag) then return end
    if IsGroupCompanionUnitTag(unitTag) then return end
    local s = BattleScrolls.state
    if not s then return end
    if isDead then
        effects.handleUnitDeath(s, unitTag)
        BattleScrolls.groupMembers.OnDeath(effects.getGroupDisplayName(unitTag))
    else
        effects.handleUnitAlive(s, unitTag)
    end
end

local function onGroupDestroyed(_eventCode, unitTag)
    if AreUnitsEqual("player", unitTag) then return end
    if IsGroupCompanionUnitTag(unitTag) then return end
    local s = BattleScrolls.state
    if not s then return end
    -- Treat as death if offline OR actually dead
    -- Portal entry = online and not dead = still alive
    if not IsUnitOnline(unitTag) or IsUnitDead(unitTag) then
        effects.handleUnitDeath(s, unitTag)
    end
end

local function onGroupCreated(_eventCode, unitTag)
    if AreUnitsEqual("player", unitTag) then return end
    if IsGroupCompanionUnitTag(unitTag) then return end
    local s = BattleScrolls.state
    if not s then return end
    -- Do full refresh which reconciles both alive state and effects
    effects.handleGroupFullRefresh(s, unitTag)
end

local function onGroupConnectedStatus(_eventCode, unitTag, isOnline)
    if AreUnitsEqual("player", unitTag) then return end
    if IsGroupCompanionUnitTag(unitTag) then return end
    if not unitTag:find(PATTERN_GROUP) then return end
    local s = BattleScrolls.state
    if not s then return end
    if isOnline then
        -- Do full refresh which reconciles both alive state and effects
        effects.handleGroupFullRefresh(s, unitTag)
    else
        -- Offline = treat as dead for effect tracking purposes
        effects.handleUnitDeath(s, unitTag)
    end
end

---Freezes Z'en tracking on bosses that are dead or gone, resumes it on the others
---@param s BattleScrollsState
local function refreshZenBosses(s)
    for i = BOSS_RANK_ITERATION_BEGIN, BOSS_RANK_ITERATION_END do
        local bossTag = BOSS_TAGS[i]
        if GetRawUnitName(bossTag) == "" or IsUnitDead(bossTag) then
            BattleScrolls.zen.handleUnitDeath(s, bossTag)
        else
            BattleScrolls.zen.handleUnitAlive(s, bossTag)
        end
    end
end

---The client takes all boss tags back and hands them out again, then sends only this event. Boss tags
---never get EVENT_UNIT_CREATED or EVENT_UNIT_DESTROYED.
local function onBossesChanged()
    local s = BattleScrolls.state
    if not s then return end
    effects.handleBossListRefresh(s)
    refreshZenBosses(s)
end

---EVENT_EFFECTS_FULL_UPDATE, and EVENT_PLAYER_ACTIVATED because a loading screen drops effects without FADED
local function onFullUpdate()
    local s = BattleScrolls.state
    if not s then return end
    effects.handleFullRefreshAll(s)
    refreshZenBosses(s)
end

-- =============================================================================
-- EVENT SUBSCRIPTION
-- =============================================================================

---Subscribes to death/alive/lifecycle events (always needed during combat for alive tracking)
local function subscribeAliveEvents()
    -- Player death state
    EVENT_MANAGER:RegisterForEvent("BS_Effects_Death_Player", EVENT_UNIT_DEATH_STATE_CHANGED, onPlayerDeathState)
    EVENT_MANAGER:AddFilterForEvent("BS_Effects_Death_Player", EVENT_UNIT_DEATH_STATE_CHANGED,
        REGISTER_FILTER_UNIT_TAG, "player")

    -- Boss death state
    EVENT_MANAGER:RegisterForEvent("BS_Effects_Death_Boss", EVENT_UNIT_DEATH_STATE_CHANGED, onBossDeathState)
    EVENT_MANAGER:AddFilterForEvent("BS_Effects_Death_Boss", EVENT_UNIT_DEATH_STATE_CHANGED,
        REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")

    -- Group death state
    EVENT_MANAGER:RegisterForEvent("BS_Effects_Death_Group", EVENT_UNIT_DEATH_STATE_CHANGED, onGroupDeathState)
    EVENT_MANAGER:AddFilterForEvent("BS_Effects_Death_Group", EVENT_UNIT_DEATH_STATE_CHANGED,
        REGISTER_FILTER_UNIT_TAG_PREFIX, "group")

    -- Boss spawned, despawned (treated like death) or replaced
    EVENT_MANAGER:RegisterForEvent("BS_Effects_Bosses", EVENT_BOSSES_CHANGED, onBossesChanged)

    -- Group destroyed
    EVENT_MANAGER:RegisterForEvent("BS_Effects_Destroyed_Group", EVENT_UNIT_DESTROYED, onGroupDestroyed)
    EVENT_MANAGER:AddFilterForEvent("BS_Effects_Destroyed_Group", EVENT_UNIT_DESTROYED,
        REGISTER_FILTER_UNIT_TAG_PREFIX, "group")

    -- Group created
    EVENT_MANAGER:RegisterForEvent("BS_Effects_Created_Group", EVENT_UNIT_CREATED, onGroupCreated)
    EVENT_MANAGER:AddFilterForEvent("BS_Effects_Created_Group", EVENT_UNIT_CREATED,
        REGISTER_FILTER_UNIT_TAG_PREFIX, "group")

    -- Group connected status (online/offline)
    EVENT_MANAGER:RegisterForEvent("BS_Effects_Connected_Group", EVENT_GROUP_MEMBER_CONNECTED_STATUS, onGroupConnectedStatus)

    -- Full effect refresh (runs alive reconciliation unconditionally)
    EVENT_MANAGER:RegisterForEvent("BS_Effects_FullUpdate", EVENT_EFFECTS_FULL_UPDATE, onFullUpdate)
    EVENT_MANAGER:RegisterForEvent("BS_Effects_Activated", EVENT_PLAYER_ACTIVATED, onFullUpdate)
end

---Subscribes to effect change events needed by core combat plumbing.
local function subscribeEffectEvents()
    trackPlayerEffectsThisCombat = isPlayerEffectsNeeded()
    trackBossEffectsThisCombat = isBossEffectsNeeded()
    trackGroupEffectsThisCombat = isGroupEffectsNeeded()

    EVENT_MANAGER:RegisterForEvent("BS_Effects_Player", EVENT_EFFECT_CHANGED, onPlayerEffect)
    EVENT_MANAGER:AddFilterForEvent("BS_Effects_Player", EVENT_EFFECT_CHANGED,
        REGISTER_FILTER_UNIT_TAG, "player")

    EVENT_MANAGER:RegisterForEvent("BS_Effects_Boss", EVENT_EFFECT_CHANGED, onBossEffect)
    EVENT_MANAGER:AddFilterForEvent("BS_Effects_Boss", EVENT_EFFECT_CHANGED,
        REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")

    if isEliteEffectsNeeded() then
        for _, unitTag in ipairs(ENEMY_TAGS) do
            local name = "BS_Effects_Enemy" .. unitTag
            EVENT_MANAGER:RegisterForEvent(name, EVENT_EFFECT_CHANGED, onEnemyEffect)
            EVENT_MANAGER:AddFilterForEvent(name, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, unitTag)
        end
        EVENT_MANAGER:RegisterForEvent("BS_Effects_EnemyTarget", EVENT_RETICLE_TARGET_CHANGED, onReticleTargetChanged)
        for _, result in ipairs(DEATH_RESULTS) do
            local name = "BS_Effects_EnemyDeath" .. result
            EVENT_MANAGER:RegisterForEvent(name, EVENT_COMBAT_EVENT, onDeathResult)
            EVENT_MANAGER:AddFilterForEvent(name, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result)
        end
    end

    EVENT_MANAGER:RegisterForEvent("BS_Effects_Group", EVENT_EFFECT_CHANGED, onGroupEffect)
    EVENT_MANAGER:AddFilterForEvent("BS_Effects_Group", EVENT_EFFECT_CHANGED,
        REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
end

---Unsubscribes from all events
local function unsubscribeAll()
    -- Effect events (may not be registered — UnregisterForEvent is safe to call regardless)
    EVENT_MANAGER:UnregisterForEvent("BS_Effects_Player", EVENT_EFFECT_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("BS_Effects_Boss", EVENT_EFFECT_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("BS_Effects_Group", EVENT_EFFECT_CHANGED)
    for _, unitTag in ipairs(ENEMY_TAGS) do
        EVENT_MANAGER:UnregisterForEvent("BS_Effects_Enemy" .. unitTag, EVENT_EFFECT_CHANGED)
    end
    EVENT_MANAGER:UnregisterForEvent("BS_Effects_EnemyTarget", EVENT_RETICLE_TARGET_CHANGED)
    for _, result in ipairs(DEATH_RESULTS) do
        EVENT_MANAGER:UnregisterForEvent("BS_Effects_EnemyDeath" .. result, EVENT_COMBAT_EVENT)
    end

    -- Alive/lifecycle events
    EVENT_MANAGER:UnregisterForEvent("BS_Effects_Death_Player", EVENT_UNIT_DEATH_STATE_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("BS_Effects_Death_Boss", EVENT_UNIT_DEATH_STATE_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("BS_Effects_Death_Group", EVENT_UNIT_DEATH_STATE_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("BS_Effects_Bosses", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("BS_Effects_Destroyed_Group", EVENT_UNIT_DESTROYED)
    EVENT_MANAGER:UnregisterForEvent("BS_Effects_Created_Group", EVENT_UNIT_CREATED)
    EVENT_MANAGER:UnregisterForEvent("BS_Effects_Connected_Group", EVENT_GROUP_MEMBER_CONNECTED_STATUS)
    EVENT_MANAGER:UnregisterForEvent("BS_Effects_FullUpdate", EVENT_EFFECTS_FULL_UPDATE)
    EVENT_MANAGER:UnregisterForEvent("BS_Effects_Activated", EVENT_PLAYER_ACTIVATED)

    trackPlayerEffectsThisCombat = false
    trackBossEffectsThisCombat = false
    trackGroupEffectsThisCombat = false
end

-- =============================================================================
-- STATE OBSERVER
-- =============================================================================

function effectsEvents:OnStateInitialized()
    subscribeAliveEvents()
    subscribeEffectEvents()
end

function effectsEvents:OnStatePreReset()
    unsubscribeAll()
end

-- =============================================================================
-- INITIALIZATION
-- =============================================================================

function effectsEvents:Initialize()
    BattleScrolls.state:RegisterObserver(self)
end

function effectsEvents:Cleanup()
    unsubscribeAll()
end
