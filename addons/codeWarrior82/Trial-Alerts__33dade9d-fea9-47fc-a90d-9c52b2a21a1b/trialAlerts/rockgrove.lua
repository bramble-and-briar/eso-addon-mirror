--TODO: add mechanics and trial lead health based
--track prime meteor after 30% in Flame-Herald Bahsei fight

rockgrove = rockgrove or {}
trialAlerts = trialAlerts or {}

rockgrove.bossTracking = {}
rockgrove.currentMode = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health ranges for each boss and difficulty
rockgrove.bossHealth = {
    ["Basks-In-Snakes"] = {
        normal = 14723668,
        veteran = 18628960,
    },
    ["Oaxiltso"] = {
        normal = 19086236,
        veteran = 62872740,
        hardMode = 125745480,
    },
    ["Flame-Herald Bahsei"] = {
        normal = 21812840,
        veteran = 65201356,
        hardMode = 123882576,
    },
    ["Xalvakka"] = {
        normal = 25084768,
        veteran = 53558256,
        hardMode = 214233024,
    },
}

--helper functions for alerts
local function notifyHavocrel()
    local role = trialAlerts.savedVariables.roleType
    if role == "dd" then
        trialAlerts.notify("Kill mini boss, Havocrel", "Mini spawning")
    elseif role == "tank" then
        trialAlerts.notify("Off Tank taunts mini boss", "Mini spawning")
    end
end
local function notifyHavocrelHM50()
    local role = trialAlerts.savedVariables.roleType
    if role == "dd" then
        trialAlerts.notify("Kill mini boss, Havocrel", "Mini spawning")
    elseif role == "tank" then
        trialAlerts.notify("Off Tank taunts mini boss", "Mini spawning")
    elseif role == "healer" then
        trialAlerts.notify("Boss starts to double charge", "Double Charges Started")
    end
end
local function notifyAbomination()
    local role = trialAlerts.savedVariables.roleType
    if role == "tank" then
        trialAlerts.notify("Off Tank takes Abomination", "Abomination Spawning")
    elseif role == "dd" then
        trialAlerts.notify("Focus damage on the Abomination", "Abomination Spawning")
    else
        trialAlerts.notify(nil, "Abomination Spawning")
    end
end
local function notifyBehemoth()
    local role = trialAlerts.savedVariables.roleType
    if role == "tank" then
        trialAlerts.notify("Off Tank takes Bohemoth", "Bohemoth Spawning")
    elseif role == "dd" then
        trialAlerts.notify("Focus damage on the Bohemoth", "Bohemoth Spawning")
    else
        trialAlerts.notify(nil, "Bohemoth Spawning")
    end
end
local function notifyBehemothExecute()
    local role = trialAlerts.savedVariables.roleType
    if role == "tank" then
        trialAlerts.notify("Off Tank takes Bohemoth", "Bohemoth Spawning")
    elseif role == "dd" then
        trialAlerts.notify("Focus damage on the Main Boss", "Bohemoth Spawning")
    else
        trialAlerts.notify(nil, "Bohemoth Spawning")
    end
end
local function notifyXalvakkaRun()
    trialAlerts.notify("Run soon, along bridge and up stairs", "Run Soon")
end

--threshold notifications for each boss and difficulty, local because of running once at runtime
local healthNotifications = {
    ["Oaxiltso"] = {
        normal = {
            [96] = notifyHavocrel,
            [76] = notifyHavocrel,
            [51] = notifyHavocrel,
            [26] = notifyHavocrel,
        },
        veteran = {
            [96] = notifyHavocrel,
            [76] = notifyHavocrel,
            [51] = notifyHavocrel,
            [26] = notifyHavocrel,
        },
        hardMode = {
            [96] = notifyHavocrel,
            [76] = notifyHavocrel,
            [51] = notifyHavocrelHM50,
            [26] = notifyHavocrel,
        },
    },

    ["Flame-Herald Bahsei"] = {
        normal = {
            [91] = notifyAbomination,
            [86] = notifyAbomination,
            [81] = notifyAbomination,
            [76] = notifyAbomination,
            [71] = notifyAbomination,
            [66] = notifyAbomination,
            [61] = notifyAbomination,
            [51] = notifyBehemoth,
            [41] = notifyBehemoth,
            [26] = notifyBehemoth,
            [21] = notifyBehemoth,
            [11] = notifyBehemothExecute,
        },
        veteran = {
            [91] = notifyAbomination,
            [86] = notifyAbomination,
            [81] = notifyAbomination,
            [76] = notifyAbomination,
            [71] = notifyAbomination,
            [66] = notifyAbomination,
            [61] = notifyAbomination,
            [51] = notifyBehemoth,
            [41] = notifyBehemoth,
            [26] = notifyBehemoth,
            [21] = notifyBehemoth,
            [11] = notifyBehemothExecute,
        },
        hardMode = {
            [91] = notifyAbomination,
            [86] = notifyAbomination,
            [81] = notifyAbomination,
            [76] = notifyAbomination,
            [71] = notifyAbomination,
            [66] = notifyAbomination,
            [61] = notifyAbomination,
            [51] = notifyBehemoth,
            [41] = notifyBehemoth,
            [26] = notifyBehemoth,
            [21] = notifyBehemoth,
            [11] = notifyBehemothExecute,
        },
    },

    ["Xalvakka"] = {
        normal = {
            [71] = notifyXalvakkaRun,
            [41] = notifyXalvakkaRun,
        },
        veteran = {
            [71] = notifyXalvakkaRun,
            [41] = notifyXalvakkaRun,
        },
        hardMode = {
            [71] = notifyXalvakkaRun,
            [41] = notifyXalvakkaRun,
        },
    },
}

rockgrove.healthNotifications = trialAlerts.buildAllHealthNotifications(healthNotifications)

--handle combat returns
local function combatReport(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)

end

--handle effect returns
local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)

end

--reset this trials variables
function rockgrove.resetLocal()
    rockgrove.bossTracking = {}
    rockgrove.currentMode = nil
end

--register events
local function registerAlerts()
    if trialAlerts.isTracking then return end
    trialAlerts.isTracking = true
    --detect bosses on arena entry or hard-mode banner changes
    EVENT_MANAGER:RegisterForEvent("rockBossesChanged", EVENT_BOSSES_CHANGED, trialAlerts.onBossesChanged)
    --keep track of boss health events
    EVENT_MANAGER:RegisterForEvent("rockBossCheck", EVENT_POWER_UPDATE, trialAlerts.onPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent("rockBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    EVENT_MANAGER:AddFilterForEvent("rockBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    --detect wipes and encounter completion after a 5-second out-of-combat delay
    EVENT_MANAGER:RegisterForEvent("rockCombatState", EVENT_PLAYER_COMBAT_STATE, trialAlerts.onCombatStateChanged)
    --re-check wipe state if the last surviving group member dies while the local player is already dead
    EVENT_MANAGER:RegisterForEvent("rockGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, trialAlerts.onGroupDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent("rockGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    --register for combat notifications, based on list of tracked ids
    for abilityId in pairs(trackedCombatIds) do
        local ns = "rockCombat_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_COMBAT_EVENT, combatReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    --register for effect notifications, based on list of tracked ids
    for abilityId in pairs(trackedEffectIds) do
        local ns = "rockEffect_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, effectReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    trialAlerts.onBossesChanged()
end

--unregister events
local function unRegisterAlerts()
    if not trialAlerts.isTracking then return end
    EVENT_MANAGER:UnregisterForEvent("rockBossesChanged", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("rockBossCheck", EVENT_POWER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent("rockCombatState", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent("rockGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
    for abilityId in pairs(trackedCombatIds) do
        EVENT_MANAGER:UnregisterForEvent("rockCombat_" .. abilityId, EVENT_COMBAT_EVENT)
    end

    for abilityId in pairs(trackedEffectIds) do
        EVENT_MANAGER:UnregisterForEvent("rockEffect_" .. abilityId, EVENT_EFFECT_CHANGED)
    end
    trialAlerts.isTracking = false
end

--start tracking when entering the zone
function rockgrove.startTracking()
    registerAlerts()
    trialAlerts.printMessage("Started tracking: Rockgrove, " .. tostring(trialAlerts.zoneDifficulty or "Unknown") .. " difficulty detected")
end

--stop tracking and resets state when leaving the zone
function rockgrove.stopTracking()
    unRegisterAlerts()
    rockgrove.resetLocal()
    trialAlerts.resetToken = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Rockgrove")
end
