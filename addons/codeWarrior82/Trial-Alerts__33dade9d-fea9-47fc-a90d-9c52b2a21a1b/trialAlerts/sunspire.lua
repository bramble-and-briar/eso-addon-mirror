sunspire = sunspire or {}
trialAlerts = trialAlerts or {}

sunspire.bossTracking = {}
sunspire.currentMode = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health ranges for each boss and difficulty
sunspire.bossHealth = {
    ["Lokkestiiz"] = {
        normal = 18177368,
        veteran = 77620640,
        hardMode = 97025800,
    },
    ["Yolnahkriin"] = {
        normal = 22721708,
        veteran = 116430960,
        hardMode = 145538704,
    },
    ["Nahviintaas"] = {
        normal = 27266052,
        veteran = 93144776,
        hardMode = 116430968,
    },
    ["Eternal Servant"] = {
        normal = 2587354,
        veteran = 3234192,
        hardMode = 10187706,
    },
}

--threshold notifications for each boss and difficulty, local because of running once at runtime
local healthNotifications = {
    ["Lokkestiiz"] = {
        normal = {
            [81] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Kill Storm Atros then Block Beam", 4000)
                end
            end,
            [51] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Block Beam then Kill Storm Atros", 4000)
                end
            end,
            [21] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Kill Storm Atros then Block Beam", 4000)
                end
            end,
        },
        veteran = {
            [81] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Kill Storm Atros then Block Beam", 4000)
                end
            end,
            [51] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Block Beam then Kill Storm Atros", 4000)
                end
            end,
            [21] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Kill Storm Atros then Block Beam", 4000)
                end
            end,
        },
        hardMode = {
            [81] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Kill Storm Atros then Block Beam", 4000)
                end
            end,
            [51] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Block Beam then Kill Storm Atros", 4000)
                end
            end,
            [21] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Kill Storm Atros then Block Beam", 4000)
                end
            end,
        },
    },

    ["Yolnahkriin"] = {
        normal = {
            [76] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Get to the edge", 4000)
                end
            end,
            [51] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Get to the edge", 4000)
                end
            end,
            [26] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Get to the edge", 4000)
                end
            end,
        },
        veteran = {
            [76] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Get to the edge", 4000)
                end
            end,
            [51] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Get to the edge", 4000)
                end
            end,
            [26] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Get to the edge", 4000)
                end
            end,
        },
        hardMode = {
            [76] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Get to the edge", 4000)
                end
            end,
            [51] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Get to the edge", 4000)
                end
            end,
            [26] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Get to the edge", 4000)
                end
            end,
        },
    },

    ["Nahviintaas"] = {
        normal = {
            [91] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portals", 4000)
                end
            end,
            [81] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Kill the Adds", 4000)
                end
            end,
            [71] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portals", 4000)
                end
            end,
            [61] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Kill the Adds", 4000)
                end
            end,
            [51] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portals", 4000)
                end
            end,
            [41] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Kill the Adds", 4000)
                end
            end,
            [33] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Move Meteors out of the group", 4000)
                end
            end,
        },
        veteran = {
            [91] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portals", 4000)
                end
            end,
            [81] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Kill the Adds", 4000)
                end
            end,
            [71] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portals", 4000)
                end
            end,
            [61] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Kill the Adds", 4000)
                end
            end,
            [51] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portals", 4000)
                end
            end,
            [41] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Kill the Adds", 4000)
                end
            end,
            [33] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Move Meteors out of the group", 4000)
                end
            end,
        },
        hardMode = {
            [91] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portals", 4000)
                end
            end,
            [81] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Kill the Adds", 4000)
                end
            end,
            [71] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portals", 4000)
                end
            end,
            [61] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Kill the Adds", 4000)
                end
            end,
            [51] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portals", 4000)
                end
            end,
            [41] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Flying, Kill the Adds", 4000)
                end
            end,
            [33] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Move Meteors out of the group", 4000)
                end
            end,
        },
    },
}

sunspire.healthNotifications = trialAlerts.buildAllHealthNotifications(healthNotifications)

--handle combat returns
local function combatReport(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)

end

--handle effect returns
local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)

end

--register events
local function registerAlerts()
    if trialAlerts.isTracking then return end
    trialAlerts.isTracking = true
    --detect bosses on arena entry or hard-mode banner changes
    EVENT_MANAGER:RegisterForEvent("sunspireBossesChanged", EVENT_BOSSES_CHANGED, trialAlerts.onBossesChanged)
    --keep track of boss health events
    EVENT_MANAGER:RegisterForEvent("sunspireBossCheck", EVENT_POWER_UPDATE, trialAlerts.onPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent("sunspireBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    EVENT_MANAGER:AddFilterForEvent("sunspireBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, POWERTYPE_HEALTH)
    --detect wipes and encounter completion after a 5-second out-of-combat delay
    EVENT_MANAGER:RegisterForEvent("sunspireCombatState", EVENT_PLAYER_COMBAT_STATE, trialAlerts.onCombatStateChanged)
    --re-check wipe state if the last surviving group member dies while the local player is already dead
    EVENT_MANAGER:RegisterForEvent("sunspireGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, trialAlerts.onGroupDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent("sunspireGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    --register for combat notifications, based on list of tracked ids
    for abilityId in pairs(trackedCombatIds) do
        local ns = "sunspireCombat_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_COMBAT_EVENT, combatReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    --register for effect notifications, based on list of tracked ids
    for abilityId in pairs(trackedEffectIds) do
        local ns = "sunspireEffect_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, effectReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    trialAlerts.onBossesChanged()
end

--unregister events
local function unRegisterAlerts()
    if not trialAlerts.isTracking then return end
    EVENT_MANAGER:UnregisterForEvent("sunspireBossesChanged", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("sunspireBossCheck", EVENT_POWER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent("sunspireCombatState", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent("sunspireGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
    for abilityId in pairs(trackedCombatIds) do
        EVENT_MANAGER:UnregisterForEvent("sunspireCombat_" .. abilityId, EVENT_COMBAT_EVENT)
    end

    for abilityId in pairs(trackedEffectIds) do
        EVENT_MANAGER:UnregisterForEvent("sunspireEffect_" .. abilityId, EVENT_EFFECT_CHANGED)
    end
    trialAlerts.isTracking = false
end

--start tracking when entering the zone
function sunspire.startTracking()
    registerAlerts()
    trialAlerts.printMessage("Started tracking: Sunspire, " .. tostring(trialAlerts.zoneDifficulty or "Unknown") .. " difficulty detected")
end

--stop tracking and resets state when leaving the zone
function sunspire.stopTracking()
    unRegisterAlerts()
    trialAlerts.resetToken = nil
    sunspire.bossTracking = {}
    sunspire.currentMode = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Sunspire")
end