--TODO: add mechanics and trial lead health based

lucentCitadel = lucentCitadel or {}
trialAlerts = trialAlerts or {}

lucentCitadel.bossTracking = {}
lucentCitadel.currentMode = nil
lucentCitadel.alreadyNotified = false --flag for when the first 2 bosses reach thresholds at different times

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health ranges for each boss and difficulty
lucentCitadel.bossHealth = {
    ["Count Ryelaz"] = {
        normal = 10250656,
        veteran = 27943440,
        hardMode = 48901020,
    },
    ["Zilyesset"] = {
        normal = 10250656,
        veteran = 27943440,
        hardMode = 48901020,
    },
    ["Cavot Agnan"] = {
        normal = 10211050,
        veteran = 40750848,
    },
    ["Orphic Shattered Shard"] = {
        normal = 21812840,
        veteran = 65201356,
        hardMode = 97802032,
    },
    ["Xoryn"] = {
        normal = 20449536,
        veteran = 77620640,
        hardMode = 118759584,
    },
}

--threshold notifications for each boss and difficulty, local because of running once at runtime
local healthNotifications = {
    ["Count Ryelaz"] = {
        normal = {
            [92] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and not lucentCitadel.alreadyNotified then
                    lucentCitadel.alreadyNotified = true
                    trialAlerts.notifyLoud("Focus the Large adds when they are alive", 4000)
                end
            end,
        },
        veteran = {
            [92] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and not lucentCitadel.alreadyNotified then
                    lucentCitadel.alreadyNotified = true
                    trialAlerts.notifyLoud("Focus the Large adds when they are alive", 4000)
                end
            end,
        },
        hardMode = {
            [92] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and not lucentCitadel.alreadyNotified then
                    lucentCitadel.alreadyNotified = true
                    trialAlerts.notifyLoud("Focus the Large adds when they are alive", 4000)
                end
            end,
        },
    },

    ["Zilyesset"] = {
        normal = {
            [92] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and not lucentCitadel.alreadyNotified then
                    lucentCitadel.alreadyNotified = true
                    trialAlerts.notifyLoud("Focus the Large adds when they are alive", 4000)
                end
            end,
        },
        veteran = {
            [92] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and not lucentCitadel.alreadyNotified then
                    lucentCitadel.alreadyNotified = true
                    trialAlerts.notifyLoud("Focus the Large adds when they are alive", 4000)
                end
            end,
        },
        hardMode = {
            [92] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and not lucentCitadel.alreadyNotified then
                    lucentCitadel.alreadyNotified = true
                    trialAlerts.notifyLoud("Focus the Large adds when they are alive", 4000)
                end
            end,
        },
    },

    ["Cavot Agnan"] = {
        normal = {
            [98] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Go to a Crystal if you have a dark circle at your feet", 4000)
                end
            end,
        },
        veteran = {
            [98] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Go to a Crystal if you have a dark circle at your feet", 4000)
                end
            end,
        },
    },

    ["Orphic Shattered Shard"] = {
        normal = {
            [90] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Change the colour of your Mirror", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Mirrors", 2000)
                end
            end,
            [60] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Change the colour of your Mirror", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Mirrors", 2000)
                end
            end,
            [40] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Change the colour of your Mirror", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Mirrors", 2000)
                end
            end,
            [15] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Change the colour of your Mirror", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Mirrors", 2000)
                end
            end,
        },
        veteran = {
            [90] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Change the colour of your Mirror", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Mirrors", 2000)
                end
            end,
            [60] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Change the colour of your Mirror", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Mirrors", 2000)
                end
            end,
            [40] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Change the colour of your Mirror", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Mirrors", 2000)
                end
            end,
            [15] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Change the colour of your Mirror", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Mirrors", 2000)
                end
            end,
        },
        hardMode = {
            [90] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Change the colour of your Mirror", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Mirrors", 2000)
                end
            end,
            [60] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Change the colour of your Mirror", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Mirrors", 2000)
                end
            end,
            [40] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Change the colour of your Mirror", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Mirrors", 2000)
                end
            end,
            [10] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Change the colour of your Mirror", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Mirrors", 2000)
                end
            end,
        },
    },
}

lucentCitadel.healthNotifications = trialAlerts.buildAllHealthNotifications(healthNotifications)

--handle combat returns
local function combatReport(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)

end

--handle effect returns
local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)

end

--reset this trials variables
function lucentCitadel.resetLocal()
    lucentCitadel.bossTracking = {}
    lucentCitadel.currentMode = nil
    lucentCitadel.alreadyNotified = false
end

--register events
local function registerAlerts()
    if trialAlerts.isTracking then return end
    trialAlerts.isTracking = true
    --detect bosses on arena entry or hard-mode banner changes
    EVENT_MANAGER:RegisterForEvent("lucentBossesChanged", EVENT_BOSSES_CHANGED, trialAlerts.onBossesChanged)
    --keep track of boss health events
    EVENT_MANAGER:RegisterForEvent("lucentBossCheck", EVENT_POWER_UPDATE, trialAlerts.onPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent("lucentBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
	EVENT_MANAGER:AddFilterForEvent("lucentBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    --detect wipes and encounter completion after a 5-second out-of-combat delay
    EVENT_MANAGER:RegisterForEvent("lucentCombatState", EVENT_PLAYER_COMBAT_STATE, trialAlerts.onCombatStateChanged)
    --re-check wipe state if the last surviving group member dies while the local player is already dead
    EVENT_MANAGER:RegisterForEvent("lucentGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, trialAlerts.onGroupDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent("lucentGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    --register for combat notifications, based on list of tracked ids
    for abilityId in pairs(trackedCombatIds) do
        local ns = "lucentCombat_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_COMBAT_EVENT, combatReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    --register for effect notifications, based on list of tracked ids
    for abilityId in pairs(trackedEffectIds) do
        local ns = "lucentEffect_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, effectReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    trialAlerts.onBossesChanged()
end

--unregister events
local function unRegisterAlerts()
    if not trialAlerts.isTracking then return end
    EVENT_MANAGER:UnregisterForEvent("lucentBossesChanged", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("lucentBossCheck", EVENT_POWER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent("lucentCombatState", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent("lucentGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
    for abilityId in pairs(trackedCombatIds) do
        EVENT_MANAGER:UnregisterForEvent("lucentCombat_" .. abilityId, EVENT_COMBAT_EVENT)
    end

    for abilityId in pairs(trackedEffectIds) do
        EVENT_MANAGER:UnregisterForEvent("lucentEffect_" .. abilityId, EVENT_EFFECT_CHANGED)
    end
    trialAlerts.isTracking = false
end

--start tracking when entering the zone
function lucentCitadel.startTracking()
    registerAlerts()
    trialAlerts.printMessage("Started tracking: Lucent Citadel, " .. tostring(trialAlerts.zoneDifficulty or "Unknown") .. " difficulty detected")
end

--stop tracking and resets state when leaving the zone
function lucentCitadel.stopTracking()
    unRegisterAlerts()
    lucentCitadel.resetLocal()
    trialAlerts.resetToken = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Lucent Citadel")
end
