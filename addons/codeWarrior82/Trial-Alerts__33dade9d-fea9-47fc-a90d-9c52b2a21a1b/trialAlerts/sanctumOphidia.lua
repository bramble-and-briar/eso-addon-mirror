--TODO: add mechanics

sanctumOphidia = sanctumOphidia or {}
trialAlerts = trialAlerts or {}

sanctumOphidia.bossTracking = {}
sanctumOphidia.currentMode = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health ranges for each boss and difficulty
sanctumOphidia.bossHealth = {
    ["Possessed Mantikora"] = {
        normal = 10906420,
        veteran = 34929296,
    },
    ["Stonebreaker"] = {
        normal = 6816516,
        veteran = 25614820,
    },
    ["Ozara"] = {
        normal = 6816516,
        veteran = 27943440,
    },
    ["The Serpent"] = {
        normal = 22721708,
        veteran = 47434832,
        hardMode = 53364196,
    },
}

--threshold notifications for each boss and difficulty, local because of running once at runtime
local healthNotifications = {
    --no health based mechanics
}

sanctumOphidia.healthNotifications = trialAlerts.buildAllHealthNotifications(healthNotifications)

--handle combat returns
local function combatReport(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)

end

--handle effect returns
local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)

end

--reset this trials variables
function sanctumOphidia.resetLocal()
    sanctumOphidia.bossTracking = {}
    sanctumOphidia.currentMode = nil
end

--register events
local function registerAlerts()
    if trialAlerts.isTracking then return end
    trialAlerts.isTracking = true
    --detect bosses on arena entry or hard-mode banner changes
    EVENT_MANAGER:RegisterForEvent("sanctumBossesChanged", EVENT_BOSSES_CHANGED, trialAlerts.onBossesChanged)
    --keep track of boss health events
    EVENT_MANAGER:RegisterForEvent("sanctumBossCheck", EVENT_POWER_UPDATE, trialAlerts.onPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent("sanctumBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    EVENT_MANAGER:AddFilterForEvent("sanctumBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    --detect wipes and encounter completion after a 5-second out-of-combat delay
    EVENT_MANAGER:RegisterForEvent("sanctumCombatState", EVENT_PLAYER_COMBAT_STATE, trialAlerts.onCombatStateChanged)
    --re-check wipe state if the last surviving group member dies while the local player is already dead
    EVENT_MANAGER:RegisterForEvent("sanctumGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, trialAlerts.onGroupDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent("sanctumGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    --register for combat notifications, based on list of tracked ids
    for abilityId in pairs(trackedCombatIds) do
        local ns = "sanctumCombat_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_COMBAT_EVENT, combatReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    --register for effect notifications, based on list of tracked ids
    for abilityId in pairs(trackedEffectIds) do
        local ns = "sanctumEffect_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, effectReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    trialAlerts.onBossesChanged()
end

--unregister events
local function unRegisterAlerts()
    if not trialAlerts.isTracking then return end
    EVENT_MANAGER:UnregisterForEvent("sanctumBossesChanged", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("sanctumBossCheck", EVENT_POWER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent("sanctumCombatState", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent("sanctumGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
    for abilityId in pairs(trackedCombatIds) do
        EVENT_MANAGER:UnregisterForEvent("sanctumCombat_" .. abilityId, EVENT_COMBAT_EVENT)
    end

    for abilityId in pairs(trackedEffectIds) do
        EVENT_MANAGER:UnregisterForEvent("sanctumEffect_" .. abilityId, EVENT_EFFECT_CHANGED)
    end
    trialAlerts.isTracking = false
end

--start tracking when entering the zone
function sanctumOphidia.startTracking()
    registerAlerts()
    trialAlerts.printMessage("Started tracking: Sanctum Ophidia, " .. tostring(trialAlerts.zoneDifficulty or "Unknown") .. " difficulty detected")
end

--stop tracking and resets state when leaving the zone
function sanctumOphidia.stopTracking()
    unRegisterAlerts()
    sanctumOphidia.resetLocal()
    trialAlerts.resetToken = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Sanctum Ophidia")
end
