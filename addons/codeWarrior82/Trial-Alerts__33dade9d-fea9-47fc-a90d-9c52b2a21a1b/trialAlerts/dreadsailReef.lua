--TODO: add mechanics and trial lead health based

dreadsailReef = dreadsailReef or {}
trialAlerts = trialAlerts or {}

dreadsailReef.bossTracking = {}
dreadsailReef.currentMode = nil
dreadsailReef.firstTwinName = nil
dreadsailReef.firstTeleportDone = false
dreadsailReef.secondTeleportDone = false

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

--helper functions for alerts
local function notifyAtro()
    local role = trialAlerts.savedVariables.roleType
    if role == "tank" then
        trialAlerts.notify("Off Tank taunt Atronach", "Atronach Spawning")
    elseif role == "dd" then
        trialAlerts.notify("Focus the Atronach", "Atronach Spawning")
    end
end
local function notifySameColorAtro()
    local role = trialAlerts.savedVariables.roleType
    if role == "tank" then
        trialAlerts.notify("Off Tank taunt Atronach", "Same-Color Atronach")
    elseif role == "dd" then
        trialAlerts.notify("Focus Atronach", "Same-Color Atronach")
    else
        trialAlerts.notify(nil, "Same-Color Atronach")
    end
end
local function notifyOffColorAtro()
    local role = trialAlerts.savedVariables.roleType
    if role == "tank" then
        trialAlerts.notify("Off Tank taunt Atronach", "Off-Color Atronach")
    elseif role == "dd" then
        trialAlerts.notify("Focus Atronach", "Off-Color Atronach")
    else
        trialAlerts.notify(nil, "Off-Color Atronach")
    end
end
local function notifyFirstTwinTeleport(bossName)
    if not dreadsailReef.firstTwinName then
        dreadsailReef.firstTwinName = bossName
    end
    if bossName == dreadsailReef.firstTwinName and not dreadsailReef.firstTeleportDone then
        dreadsailReef.firstTeleportDone = true
        trialAlerts.notify("Boss Teleporting - Bash in Domes!", "1st Boss Teleports")
    end
end
local function notifySecondTwinTeleport(bossName)
    if not dreadsailReef.firstTwinName then
        dreadsailReef.firstTwinName = bossName
    end
    if bossName ~= dreadsailReef.firstTwinName and not dreadsailReef.secondTeleportDone then
        dreadsailReef.secondTeleportDone = true
        trialAlerts.notify("2nd Boss Teleporting - Bash in Domes!", "2nd Boss Teleports")
    end
end
local function notifyBridge()
    trialAlerts.notify("Bridge Spawning, Portal Team Cross", "Bridge Spawning")
end

--threshold notifications for each boss and difficulty, local because of running once at runtime
local healthNotifications = {
    ["Lylanar"] = {
        normal = {
            [91] = notifyAtro,
            [81] = notifyAtro,
            [71] = function() notifySecondTwinTeleport("Lylanar") end,
            [66] = function() notifyFirstTwinTeleport("Lylanar") end,
        },
        veteran = {
            [91] = notifyAtro,
            [81] = notifyAtro,
            [71] = function() notifySecondTwinTeleport("Lylanar") end,
            [66] = function() notifyFirstTwinTeleport("Lylanar") end,
        },
        hardMode = {
            [91] = notifySameColorAtro,
            [86] = notifyOffColorAtro,
            [81] = notifySameColorAtro,
            [76] = notifyOffColorAtro,
            [71] = function() notifySecondTwinTeleport("Lylanar") end,
            [66] = function() notifyFirstTwinTeleport("Lylanar") end,
        },
    },

    ["Turlassil"] = {
        normal = {
            [91] = notifyAtro,
            [81] = notifyAtro,
            [71] = function() notifySecondTwinTeleport("Turlassil") end,
            [66] = function() notifyFirstTwinTeleport("Turlassil") end,
        },
        veteran = {
            [91] = notifyAtro,
            [81] = notifyAtro,
            [71] = function() notifySecondTwinTeleport("Turlassil") end,
            [66] = function() notifyFirstTwinTeleport("Turlassil") end,
        },
        hardMode = {
            [91] = notifySameColorAtro,
            [86] = notifyOffColorAtro,
            [81] = notifySameColorAtro,
            [76] = notifyOffColorAtro,
            [71] = function() notifySecondTwinTeleport("Turlassil") end,
            [66] = function() notifyFirstTwinTeleport("Turlassil") end,
        },
    },

    ["Tideborn Taleria"] = {
        normal = {
            [51] = notifyBridge,
            [36] = notifyBridge,
            [21] = notifyBridge,
        },
        veteran = {
            [51] = notifyBridge,
            [36] = notifyBridge,
            [21] = notifyBridge,
        },
        hardMode = {
            [51] = notifyBridge,
            [36] = notifyBridge,
            [21] = notifyBridge,
        },
    },
}

dreadsailReef.healthNotifications = trialAlerts.buildAllHealthNotifications(healthNotifications)

--record which twin took damage first so 71% and 66% teleport checks know who is 1st vs 2nd
local function onTwinPowerUpdate(eventCode, unitTag, powerIndex, powerType, powerValue, powerMax)
    if powerType ~= COMBAT_MECHANIC_FLAGS_HEALTH then return end
    if powerValue == nil or powerMax == nil or powerMax <= 0 then return end
    if dreadsailReef.firstTwinName then return end

    local bossName = zo_strformat("<<1>>", GetUnitName(unitTag))
    if (bossName == "Lylanar" or bossName == "Turlassil") and powerValue < powerMax then
        dreadsailReef.firstTwinName = bossName
    end
end

--single entry point so firstTwinName is recorded before threshold checks run
local function onBossPower(eventCode, unitTag, powerIndex, powerType, powerValue, powerMax)
    onTwinPowerUpdate(eventCode, unitTag, powerIndex, powerType, powerValue, powerMax)
    trialAlerts.onPowerUpdate(eventCode, unitTag, powerIndex, powerType, powerValue, powerMax)
end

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
    dreadsailReef.firstTwinName = nil
    dreadsailReef.firstTeleportDone = false
    dreadsailReef.secondTeleportDone = false
end

--register events
local function registerAlerts()
    if trialAlerts.isTracking then return end
    trialAlerts.isTracking = true
    --detect bosses on arena entry or hard-mode banner changes
    EVENT_MANAGER:RegisterForEvent("dreadsailBossesChanged", EVENT_BOSSES_CHANGED, trialAlerts.onBossesChanged)
    --keep track of boss health events
    EVENT_MANAGER:RegisterForEvent("dreadsailBossCheck", EVENT_POWER_UPDATE, onBossPower)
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
