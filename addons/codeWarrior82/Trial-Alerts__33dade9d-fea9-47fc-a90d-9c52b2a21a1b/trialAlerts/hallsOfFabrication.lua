hallsOfFabrication = hallsOfFabrication or {}
trialAlerts = trialAlerts or {}

hallsOfFabrication.bossTracking = {}
hallsOfFabrication.currentMode = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--TODO: need to check both bosses health combined on two dinos, 75%, 50% and 25% shalks spawn
--TODO: need a percentage watcher to notify about percentages for double dino boss
--TODO: not finished health based warnings

--max health values for each boss and difficulty
hallsOfFabrication.bossHealth = {
    ["Hunter-Killer Negatrix"] = {
        normal = 6816516,
        veteran = 25873552,
    },
    ["Hunter-Killer Positrox"] = {
        normal = 6816516,
        veteran = 25873552,
    },
    ["Pinnacle Factotum"] = {
        normal = 10906420,
        veteran = 46572392,
    },
    ["Archcustodian"] = {
        normal = 4771561,
        veteran = 20698840,
    },
    ["Reclaimer"] = {
        normal = 5998532,
        veteran = 28460908,
    },
    ["Reducer"] = {
        normal = 5998532,
        veteran = 28460908,
    },
    ["Reactor"] = {
        normal = 5998532,
        veteran = 28460908,
    },
    ["Assembly General"] = {
        normal = 22721708,
        veteran = 86245152,
        hardMode = 107806440,
    },
}

--threshold notifications for each boss and difficulty, local because of running once at runtime
local healthNotifications = {
    ["Pinnacle Factotum"] = {
        normal = {
            [99] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Focus the Sea Adder and Gryphon when they are alive", 4000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("No more adds now, Block when boss jumps", 4000)
                end
            end,
        },
        veteran = {
            [99] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Focus the Sea Adder and Gryphon when they are alive", 4000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("No more adds now, Block when boss jumps", 4000)
                end
            end,
        },
        hardMode = {
            [99] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Focus the Sea Adder and Gryphon when they are alive", 4000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("No more adds now, Block when boss jumps", 4000)
                end
            end,
        },
    },

    ["Reclaimer"] = {
        normal = {
            [99] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Focus the adds when they spawn in", 4000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("No more adds now, block the meteors", 4000)
                end
            end,
        },
        veteran = {
            [99] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Focus the adds when they spawn in", 4000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("No more adds now, block the meteors", 4000)
                end
            end,
        },
        hardMode = {
            [99] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Focus the Bulwark when he spawns in", 4000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("No more adds now, block the meteors", 4000)
                end
            end,
        },
    },

    ["Assembly General"] = {
        normal = {
            [91] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Line up between boss and Lightning on wall", 4000)
                end
            end,
            [81] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Line up between boss and Lightning on wall", 4000)
                end
            end,
            [75] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Floor is breaking in 5%", 4000)
                end
            end,
            [43] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Floor is breaking in 5%", 4000)
                end
            end,
        },
        veteran = {
            [91] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Line up between boss and Lightning on wall", 4000)
                end
            end,
            [81] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Line up between boss and Lightning on wall", 4000)
                end
            end,
            [75] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Floor is breaking in 5%", 4000)
                end
            end,
            [43] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Floor is breaking in 5%", 4000)
                end
            end,
        },
        hardMode = {
            [91] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Line up between boss and Lightning on wall", 4000)
                end
            end,
            [81] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Line up between boss and Lightning on wall", 4000)
                end
            end,
            [75] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Floor is breaking in 5%", 4000)
                end
            end,
            [43] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Floor is breaking in 5%", 4000)
                end
            end,
        },
    },
}

hallsOfFabrication.healthNotifications = trialAlerts.buildAllHealthNotifications(healthNotifications)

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
    EVENT_MANAGER:RegisterForEvent("hallsBossesChanged", EVENT_BOSSES_CHANGED, trialAlerts.onBossesChanged)
    --keep track of boss health events
    EVENT_MANAGER:RegisterForEvent("hallsBossCheck", EVENT_POWER_UPDATE, trialAlerts.onPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent("hallsBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    EVENT_MANAGER:AddFilterForEvent("hallsBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, POWERTYPE_HEALTH)
    --detect wipes and encounter completion after a 5-second out-of-combat delay
    EVENT_MANAGER:RegisterForEvent("hallsCombatState", EVENT_PLAYER_COMBAT_STATE, trialAlerts.onCombatStateChanged)
    --re-check wipe state if the last surviving group member dies while the local player is already dead
    EVENT_MANAGER:RegisterForEvent("hallsGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, trialAlerts.onGroupDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent("hallsGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    --register for combat notifications, based on list of tracked ids
    for abilityId in pairs(trackedCombatIds) do
        local ns = "hallsCombat_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_COMBAT_EVENT, combatReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    --register for effect notifications, based on list of tracked ids
    for abilityId in pairs(trackedEffectIds) do
        local ns = "hallsEffect_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, effectReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    trialAlerts.onBossesChanged()
end

--unregister events
local function unRegisterAlerts()
    if not trialAlerts.isTracking then return end
    EVENT_MANAGER:UnregisterForEvent("hallsBossesChanged", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("hallsBossCheck", EVENT_POWER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent("hallsCombatState", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent("hallsGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
    for abilityId in pairs(trackedCombatIds) do
        EVENT_MANAGER:UnregisterForEvent("hallsCombat_" .. abilityId, EVENT_COMBAT_EVENT)
    end

    for abilityId in pairs(trackedEffectIds) do
        EVENT_MANAGER:UnregisterForEvent("hallsEffect_" .. abilityId, EVENT_EFFECT_CHANGED)
    end
    trialAlerts.isTracking = false
end

--start tracking when entering the zone
function hallsOfFabrication.startTracking()
    registerAlerts()
    trialAlerts.printMessage("Started tracking: Halls of Fabrication, " .. tostring(trialAlerts.zoneDifficulty or "Unknown") .. " difficulty detected")
end

--stop tracking and resets state when leaving the zone
function hallsOfFabrication.stopTracking()
    unRegisterAlerts()
    trialAlerts.resetToken = nil
    hallsOfFabrication.bossTracking = {}
    hallsOfFabrication.currentMode = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Halls of Fabrication")
end