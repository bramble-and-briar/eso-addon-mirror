--TODO: add mechanics and trial lead health based
--track the beyblade spin for groups with lower dps

helRaCitadel = helRaCitadel or {}
trialAlerts = trialAlerts or {}

helRaCitadel.bossTracking = {}
helRaCitadel.currentMode = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health ranges for each boss and difficulty
helRaCitadel.bossHealth = {
    ["Ra Kotu"] = {
        normal = 8725138,
        veteran = 37257920,
    },
    ["Yokeda Rok'dun"] = {
        normal = 6134864,
        veteran = 20957576,
    },
    ["Yokeda Kai"] = {
        normal = 6134864,
        veteran = 20957576,
    },
    ["The Warrior"] = {
        normal = 18177368,
        veteran = 62096516,
        hardMode = 77620648,
    },
}

--helper functions for alerts
local function notifySpin()
    trialAlerts.notify("Boss spinning soon, step back", "Boss spinning soon")
end
local function notifyHealingStatue()
    trialAlerts.notify("Healing circle statue smash", nil)
end
local function notifyDamageStatue()
    trialAlerts.notify("Damage circle statue smash", nil)
end
local function notifyRoof()
    trialAlerts.notify("Roof is coming off", nil)
end

--threshold notifications for each boss and difficulty, local because of running once at runtime
local healthNotifications = {
    ["Ra Kotu"] = {
        normal = {
            [33] = notifySpin,
        },
        veteran = {
            [33] = notifySpin,
        },
    },

    ["The Warrior"] = {
        normal = {
            [86] = notifyHealingStatue,
            [71] = notifyDamageStatue,
            [36] = notifyRoof,
        },
        veteran = {
            [86] = notifyHealingStatue,
            [71] = notifyDamageStatue,
            [36] = notifyRoof,
        },
        hardMode = {
            [86] = notifyHealingStatue,
            [71] = notifyDamageStatue,
            [36] = notifyRoof,
        },
    },
}

helRaCitadel.healthNotifications = trialAlerts.buildAllHealthNotifications(healthNotifications)

--handle combat returns
local function combatReport(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)

end

--handle effect returns
local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)

end

--reset this trials variables
function helRaCitadel.resetLocal()
    helRaCitadel.bossTracking = {}
    helRaCitadel.currentMode = nil
end

--register events
local function registerAlerts()
    if trialAlerts.isTracking then return end
    trialAlerts.isTracking = true
    --detect bosses on arena entry or hard-mode banner changes
    EVENT_MANAGER:RegisterForEvent("hellRaBossesChanged", EVENT_BOSSES_CHANGED, trialAlerts.onBossesChanged)
    --keep track of boss health events
    EVENT_MANAGER:RegisterForEvent("hellRaBossCheck", EVENT_POWER_UPDATE, trialAlerts.onPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent("hellRaBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    EVENT_MANAGER:AddFilterForEvent("hellRaBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    --detect wipes and encounter completion after a 5-second out-of-combat delay
    EVENT_MANAGER:RegisterForEvent("hellRaCombatState", EVENT_PLAYER_COMBAT_STATE, trialAlerts.onCombatStateChanged)
    --re-check wipe state if the last surviving group member dies while the local player is already dead
    EVENT_MANAGER:RegisterForEvent("hellRaGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, trialAlerts.onGroupDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent("hellRaGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    --register for combat notifications, based on list of tracked ids
    for abilityId in pairs(trackedCombatIds) do
        local ns = "hellRaCombat_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_COMBAT_EVENT, combatReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    --register for effect notifications, based on list of tracked ids
    for abilityId in pairs(trackedEffectIds) do
        local ns = "hellRaEffect_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, effectReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    trialAlerts.onBossesChanged()
end

--unregister events
local function unRegisterAlerts()
    if not trialAlerts.isTracking then return end
    EVENT_MANAGER:UnregisterForEvent("hellRaBossesChanged", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("hellRaBossCheck", EVENT_POWER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent("hellRaCombatState", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent("hellRaGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
    for abilityId in pairs(trackedCombatIds) do
        EVENT_MANAGER:UnregisterForEvent("hellRaCombat_" .. abilityId, EVENT_COMBAT_EVENT)
    end

    for abilityId in pairs(trackedEffectIds) do
        EVENT_MANAGER:UnregisterForEvent("hellRaEffect_" .. abilityId, EVENT_EFFECT_CHANGED)
    end
    trialAlerts.isTracking = false
end

--start tracking when entering the zone
function helRaCitadel.startTracking()
    registerAlerts()
    trialAlerts.printMessage("Started tracking: Hell Ra Citadel, " .. tostring(trialAlerts.zoneDifficulty or "Unknown") .. " difficulty detected")
end

--stop tracking and resets state when leaving the zone
function helRaCitadel.stopTracking()
    unRegisterAlerts()
    helRaCitadel.resetLocal()
    trialAlerts.resetToken = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Hell Ra Citadel")
end
