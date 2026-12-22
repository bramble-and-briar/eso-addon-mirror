--TODO: add mechanics and trial lead health based

dreadsailReef = dreadsailReef or {}
trialAlerts = trialAlerts or {}

dreadsailReef.bossTracking = {}
dreadsailReef.currentMode = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health ranges for each boss and difficulty
dreadsailReef.bossHealth = {
    ["Lylanar"] = {
        normal = 10906420,
        veteran = 27943440,
        hardMode = 55886880,
    },
    ["Turlassil"] = {
        normal = 10906420,
        veteran = 27943440,
        hardMode = 55886880,
    },
    ["Reef Guardian"] = {
        normal = 13633026,
        veteran = 27943440,
        hardMode = 41915160,
    },
    ["Bow Breaker"] = {
        normal = 11928902,
        veteran = 29689904,
    },
    ["Sail Ripper"] = {
        normal = 11928902,
        veteran = 29689904,
    },
    ["Tideborn Taleria"] = {
        normal = 29538220,
        veteran = 100906840,
        hardMode = 181632304,
    },
}

--threshold notifications for each boss and difficulty, local because of running once at runtime TODO
local healthNotifications = {
    ["Z'Maja"] = {
        normal = {
            [95] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Focus the Sea Adder and Gryphon when they are alive", 4000)
                end
            end,
        },
        veteran = {
            [95] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Focus the Sea Adder and Gryphon when they are alive", 4000)
                end
            end,
        },
    },
}

dreadsailReef.healthNotifications = trialAlerts.buildAllHealthNotifications(healthNotifications)

--handle combat returns
local function combatReport(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)

end

--handle effect returns
local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)

end

--reset this trials variables
function dreadsailReef.resetLocal()
    dreadsailReef.bossTracking = {}
    dreadsailReef.currentMode = nil
end

--register events
local function registerAlerts()
    if trialAlerts.isTracking then return end
    trialAlerts.isTracking = true
    --detect bosses on arena entry or hard-mode banner changes
    EVENT_MANAGER:RegisterForEvent("dreadsailBossesChanged", EVENT_BOSSES_CHANGED, trialAlerts.onBossesChanged)
    --keep track of boss health events
    EVENT_MANAGER:RegisterForEvent("dreadsailBossCheck", EVENT_POWER_UPDATE, trialAlerts.onPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent("dreadsailBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    EVENT_MANAGER:AddFilterForEvent("dreadsailBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    --detect wipes and encounter completion after a 5-second out-of-combat delay
    EVENT_MANAGER:RegisterForEvent("dreadsailCombatState", EVENT_PLAYER_COMBAT_STATE, trialAlerts.onCombatStateChanged)
    --re-check wipe state if the last surviving group member dies while the local player is already dead
    EVENT_MANAGER:RegisterForEvent("dreadsailGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, trialAlerts.onGroupDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent("dreadsailGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    --register for combat notifications, based on list of tracked ids
    for abilityId in pairs(trackedCombatIds) do
        local ns = "dreadsailCombat_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_COMBAT_EVENT, combatReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    --register for effect notifications, based on list of tracked ids
    for abilityId in pairs(trackedEffectIds) do
        local ns = "dreadsailEffect_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, effectReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    trialAlerts.onBossesChanged()
end

--unregister events
local function unRegisterAlerts()
    if not trialAlerts.isTracking then return end
    EVENT_MANAGER:UnregisterForEvent("dreadsailBossesChanged", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("dreadsailBossCheck", EVENT_POWER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent("dreadsailCombatState", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent("dreadsailGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
    for abilityId in pairs(trackedCombatIds) do
        EVENT_MANAGER:UnregisterForEvent("dreadsailCombat_" .. abilityId, EVENT_COMBAT_EVENT)
    end

    for abilityId in pairs(trackedEffectIds) do
        EVENT_MANAGER:UnregisterForEvent("dreadsailEffect_" .. abilityId, EVENT_EFFECT_CHANGED)
    end
    trialAlerts.isTracking = false
end

--start tracking when entering the zone
function dreadsailReef.startTracking()
    registerAlerts()
    trialAlerts.printMessage("Started tracking: Dreadsail Reef, " .. tostring(trialAlerts.zoneDifficulty or "Unknown") .. " difficulty detected")
end

--stop tracking and resets state when leaving the zone
function dreadsailReef.stopTracking()
    unRegisterAlerts()
    dreadsailReef.resetLocal()
    trialAlerts.resetToken = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Dreadsail Reef")
end
