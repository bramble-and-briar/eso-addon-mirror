--TODO: add mechanics and trial lead health based

asylumSanctorium = asylumSanctorium or {}
trialAlerts = trialAlerts or {}

asylumSanctorium.bossTracking = {}
asylumSanctorium.currentMode = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health ranges for each boss and difficulty
asylumSanctorium.bossHealth = {
    ["Saint Llothis the Pious"] = {
        normal = 10906422,
        veteran = 46572396,
    },
    ["Saint Felms the Bold"] = {
        normal = 10906420,
        veteran = 46572396,
    },
    ["Saint Olms the Just"] = {
        normal = 26129964,
        veteran = 89263744,
        -- TODO: Asylum Sanctorium +1 / +2 (HM) adds Llothis/Felms to the Olms fight without changing Olms's 89,263,744 base HP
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

asylumSanctorium.healthNotifications = trialAlerts.buildAllHealthNotifications(healthNotifications)

--handle combat returns
local function combatReport(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)

end

--handle effect returns
local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)

end

--reset this trials variables
function asylumSanctorium.resetLocal()
    asylumSanctorium.bossTracking = {}
    asylumSanctorium.currentMode = nil
end

--register events
local function registerAlerts()
    if trialAlerts.isTracking then return end
    trialAlerts.isTracking = true
    --detect bosses on arena entry or hard-mode banner changes
    EVENT_MANAGER:RegisterForEvent("asyBossesChanged", EVENT_BOSSES_CHANGED, trialAlerts.onBossesChanged)
    --keep track of boss health events
    EVENT_MANAGER:RegisterForEvent("asyBossCheck", EVENT_POWER_UPDATE, trialAlerts.onPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent("asyBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    EVENT_MANAGER:AddFilterForEvent("asyBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    --detect wipes and encounter completion after a 5-second out-of-combat delay
    EVENT_MANAGER:RegisterForEvent("asyCombatState", EVENT_PLAYER_COMBAT_STATE, trialAlerts.onCombatStateChanged)
    --re-check wipe state if the last surviving group member dies while the local player is already dead
    EVENT_MANAGER:RegisterForEvent("asyGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, trialAlerts.onGroupDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent("asyGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    --register for combat notifications, based on list of tracked ids
    for abilityId in pairs(trackedCombatIds) do
        local ns = "asyCombat_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_COMBAT_EVENT, combatReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    --register for effect notifications, based on list of tracked ids
    for abilityId in pairs(trackedEffectIds) do
        local ns = "asyEffect_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, effectReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    trialAlerts.onBossesChanged()
end

--unregister events
local function unRegisterAlerts()
    if not trialAlerts.isTracking then return end
    EVENT_MANAGER:UnregisterForEvent("asyBossesChanged", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("asyBossCheck", EVENT_POWER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent("asyCombatState", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent("asyGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
    for abilityId in pairs(trackedCombatIds) do
        EVENT_MANAGER:UnregisterForEvent("asyCombat_" .. abilityId, EVENT_COMBAT_EVENT)
    end

    for abilityId in pairs(trackedEffectIds) do
        EVENT_MANAGER:UnregisterForEvent("asyEffect_" .. abilityId, EVENT_EFFECT_CHANGED)
    end
    trialAlerts.isTracking = false
end

--start tracking when entering the zone
function asylumSanctorium.startTracking()
    registerAlerts()
    trialAlerts.printMessage("Started tracking: Asylum Sanctorium, " .. tostring(trialAlerts.zoneDifficulty or "Unknown") .. " difficulty detected")
end

--stop tracking and resets state when leaving the zone
function asylumSanctorium.stopTracking()
    unRegisterAlerts()
    asylumSanctorium.resetLocal()
    trialAlerts.resetToken = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Asylum Sanctorium")
end
