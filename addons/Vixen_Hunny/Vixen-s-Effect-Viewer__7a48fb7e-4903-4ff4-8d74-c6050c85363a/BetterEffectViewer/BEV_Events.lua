-- Game event wiring.
local BEV = BetterEffectViewer

local RETICLE_TAGS = { "reticleover", "reticleoverplayer" }
local IS_RETICLE_TAG = { reticleover = true, reticleoverplayer = true }

local function setOf(...)
    local set = {}
    for i = 1, select("#", ...) do
        local value = select(i, ...)
        if value ~= nil then
            set[value] = true
        end
    end
    return set
end

-- Direct hits only: DoT ticks land on enemies you aren't looking at.
local DIRECT_DAMAGE_RESULTS = setOf(
    ACTION_RESULT_DAMAGE,
    ACTION_RESULT_CRITICAL_DAMAGE,
    ACTION_RESULT_BLOCKED_DAMAGE,
    ACTION_RESULT_DAMAGE_SHIELDED
)

local DEATH_RESULTS = { ACTION_RESULT_DIED, ACTION_RESULT_DIED_XP }

local function applyEffectChange(changeType, effectName, beginTime, endTime, stackCount, iconName,
                                 effectType, abilityId, sourceType)
    if changeType == EFFECT_RESULT_FADED
        or changeType == EFFECT_RESULT_FULLY_REMOVED
        or changeType == EFFECT_RESULT_TRANSFER then
        if BEV:RemoveEffect(BEV:MakeEffectKey(abilityId, effectType)) then
            BEV.needsRedraw = true
        end
        -- Another source may still have this effect up; let a quick rescan restore it.
        BEV:RequestRescan(0.2)
        return
    end

    if changeType == EFFECT_RESULT_GAINED or changeType == EFFECT_RESULT_UPDATED then
        if not effectName or effectName == "" then
            return
        end
        local castByPlayer = sourceType == COMBAT_UNIT_TYPE_PLAYER
        if BEV:UpsertEffect(effectName, abilityId, iconName, effectType, beginTime, endTime, stackCount,
            castByPlayer, GetFrameTimeSeconds()) then
            BEV.needsRedraw = true
        end
    end
end

-- Reticle-filtered effect events (always registered).
local function OnReticleEffectChanged(_, changeType, _, effectName, unitTag, beginTime, endTime, stackCount, iconName,
                                      _, effectType, _, _, _, unitId, abilityId, sourceType)
    if unitId and unitId ~= 0 and IS_RETICLE_TAG[unitTag] then
        local confirmsLock = BEV.lockedUnitId and unitId == BEV.lockedUnitId and BEV.reticleUnitId ~= unitId
        BEV.reticleUnitId = unitId
        if confirmsLock then
            BEV:RequestRescan(0)
        end
    end

    if BEV.lockedUnitId then
        if unitId ~= BEV.lockedUnitId then
            return
        end
    elseif not BEV.hasTarget or BEV.targetLostAt then
        return
    end

    applyEffectChange(changeType, effectName, beginTime, endTime, stackCount, iconName, effectType, abilityId, sourceType)
end

-- Unfiltered effect events, registered only while a target is locked, so the
-- locked target keeps updating while you look elsewhere. The game only reports
-- some effects on units without a tag (mainly your own), so a full rescan
-- happens again whenever the reticle returns to it.
local function OnLockedEffectChanged(_, changeType, _, effectName, unitTag, beginTime, endTime, stackCount, iconName,
                                     _, effectType, _, _, _, unitId, abilityId, sourceType)
    if unitId ~= BEV.lockedUnitId or IS_RETICLE_TAG[unitTag] then
        return
    end
    applyEffectChange(changeType, effectName, beginTime, endTime, stackCount, iconName, effectType, abilityId, sourceType)
end

local function OnPlayerCombatEvent(_, result, isError, _, _, _, _, _, targetName, targetType, _, _, _, _, _, targetUnitId)
    if isError or not DIRECT_DAMAGE_RESULTS[result] or targetType == COMBAT_UNIT_TYPE_PLAYER then
        return
    end
    BEV:OnPlayerDealtDamage(targetUnitId, targetName)
end

local function OnDeathEvent(_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, targetUnitId)
    BEV:OnUnitDied(targetUnitId)
end

function BEV:SetLockedEffectListener(enabled)
    local namespace = self.name .. "_Effect_Locked"
    if enabled == self.lockedListenerOn then
        return
    end
    self.lockedListenerOn = enabled
    if enabled then
        EVENT_MANAGER:RegisterForEvent(namespace, EVENT_EFFECT_CHANGED, OnLockedEffectChanged)
    else
        EVENT_MANAGER:UnregisterForEvent(namespace, EVENT_EFFECT_CHANGED)
    end
end

function BEV:RegisterEvents()
    local name = self.name

    EVENT_MANAGER:RegisterForEvent(name, EVENT_RETICLE_TARGET_CHANGED, function()
        self:OnReticleTargetChanged()
    end)

    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, function()
        self:ReleaseLock()
        self:ApplyCurrentLayout()
        self:OnReticleTargetChanged()
    end)

    -- Filters must be added after the event is registered for that namespace.
    for _, unitTag in ipairs(RETICLE_TAGS) do
        local namespace = name .. "_Effect_" .. unitTag
        EVENT_MANAGER:RegisterForEvent(namespace, EVENT_EFFECT_CHANGED, OnReticleEffectChanged)
        EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, unitTag)
    end

    if EVENT_EFFECTS_FULL_UPDATE then
        EVENT_MANAGER:RegisterForEvent(name, EVENT_EFFECTS_FULL_UPDATE, function()
            self:RequestRescan(0)
        end)
    end

    -- Combat lock: your hits pick the target, deaths and leaving combat release it.
    local damageNamespace = name .. "_PlayerDamage"
    EVENT_MANAGER:RegisterForEvent(damageNamespace, EVENT_COMBAT_EVENT, OnPlayerCombatEvent)
    EVENT_MANAGER:AddFilterForEvent(damageNamespace, EVENT_COMBAT_EVENT,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)

    for _, result in ipairs(DEATH_RESULTS) do
        local namespace = name .. "_Death" .. result
        EVENT_MANAGER:RegisterForEvent(namespace, EVENT_COMBAT_EVENT, OnDeathEvent)
        EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result)
    end

    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        self:OnCombatStateChanged(inCombat)
    end)

    EVENT_MANAGER:RegisterForUpdate(name .. "_Update", 100, function()
        self:OnUpdate()
    end)
end
