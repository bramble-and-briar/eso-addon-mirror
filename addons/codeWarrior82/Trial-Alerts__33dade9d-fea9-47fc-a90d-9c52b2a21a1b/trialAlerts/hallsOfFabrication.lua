--TODO: add mechanics and trial lead health based

hallsOfFabrication = hallsOfFabrication or {}
trialAlerts = trialAlerts or {}

hallsOfFabrication.bossTracking = {}
hallsOfFabrication.currentMode = nil

--Hunter-Killer Negatrix & Positrox combined health & balance tracking
hallsOfFabrication.dinoHealth = {} -- [bossName] = { value = num, max = num, percent = num }
hallsOfFabrication.dinoLastJointPercent = nil
hallsOfFabrication.dinoBalanceChecked = {} -- [bossName] = true once 15% balance check has fired for that boss

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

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

--helper functions for alerts
local function notifyKillAdds()
    if trialAlerts.savedVariables.roleType == "tank" then
        trialAlerts.notify("Off tank taunt adds", "Adds Spawning")
    end
end
local function notifyDestroyTerminals()
    if trialAlerts.savedVariables.roleType == "dd" then
        trialAlerts.notify("Destroy terminals", "Terminals")
    end
end
local function notifyGetToMiddle()
    trialAlerts.notify("Get to the middle", "Execute Phase")
end

--helper functions for triplets boss (Reducer, Reactor, Reclaimer)
local function notifyTripletOvercharge(bossName)
    trialAlerts.notify(bossName .. " almost overcharged", bossName .. " Overcharging")
end
local function notifyTripletEnrage(bossName)
    trialAlerts.notify(bossName .. " almost enraged - Burn Reclaimer", bossName .. " Enrage")
end
local function notifyReclaimerExecute()
    trialAlerts.notify("Execute Reclaimer", "Execute")
end

local function buildTripletThresholds(bossName, isReclaimer)
    local executeFn = isReclaimer and notifyReclaimerExecute or function() notifyTripletEnrage(bossName) end
    return {
        [75] = function() notifyTripletOvercharge(bossName) end,
        [45] = function() notifyTripletOvercharge(bossName) end,
        [25] = function() notifyTripletOvercharge(bossName) end,
        [16] = executeFn,
    }
end

local reducerThresholds = buildTripletThresholds("Reducer", false)
local reactorThresholds = buildTripletThresholds("Reactor", false)
local reclaimerThresholds = buildTripletThresholds("Reclaimer", true)

--threshold notifications
local assemblyGeneralThresholds = {
    [90] = notifyKillAdds,
    [88] = notifyKillAdds,
    [85] = notifyDestroyTerminals,
    [70] = notifyKillAdds,
    [68] = notifyKillAdds,
    [65] = notifyDestroyTerminals,
    [50] = notifyKillAdds,
    [48] = notifyKillAdds,
    [45] = notifyDestroyTerminals,
    [30] = notifyKillAdds,
    [28] = notifyKillAdds,
    [25] = notifyGetToMiddle,
}

--threshold notifications for each boss and difficulty, local because of running once at runtime
local healthNotifications = {
    ["Reducer"] = {
        normal = reducerThresholds,
        veteran = reducerThresholds,
        hardMode = reducerThresholds,
    },
    ["Reactor"] = {
        normal = reactorThresholds,
        veteran = reactorThresholds,
        hardMode = reactorThresholds,
    },
    ["Reclaimer"] = {
        normal = reclaimerThresholds,
        veteran = reclaimerThresholds,
        hardMode = reclaimerThresholds,
    },
    ["Assembly General"] = {
        normal = assemblyGeneralThresholds,
        veteran = assemblyGeneralThresholds,
        hardMode = assemblyGeneralThresholds,
    },
}

hallsOfFabrication.healthNotifications = trialAlerts.buildAllHealthNotifications(healthNotifications)

--refs for dino bosses
local dinoBosses = {
    ["Hunter-Killer Negatrix"] = "Hunter-Killer Positrox",
    ["Hunter-Killer Positrox"] = "Hunter-Killer Negatrix",
}

local dinoJointThresholds = { 76, 51, 26 }

local function onDinoPowerUpdate(unitTag, powerValue, powerMax)
    if not unitTag or not string.match(unitTag, "^boss%d+$") then return end
    if powerValue == nil or powerMax == nil or powerMax <= 0 then return end

    local bossName = zo_strformat("<<1>>", GetUnitName(unitTag))
    local partnerName = dinoBosses[bossName]
    if not partnerName then return end

    local currentPercent = (powerValue / powerMax) * 100
    hallsOfFabrication.dinoHealth[bossName] = {
        value = powerValue,
        max = powerMax,
        percent = currentPercent,
    }

    local negatrix = hallsOfFabrication.dinoHealth["Hunter-Killer Negatrix"]
    local positrox = hallsOfFabrication.dinoHealth["Hunter-Killer Positrox"]

    --both bosses must be registered before evaluating combined health or balance
    if not negatrix or not positrox then return end

    --check when one reaches <= 15% health to verify the other is at or below 25%
    if currentPercent <= 15 and not hallsOfFabrication.dinoBalanceChecked[bossName] then
        hallsOfFabrication.dinoBalanceChecked[bossName] = true
        local partnerData = hallsOfFabrication.dinoHealth[partnerName]
        if partnerData and partnerData.percent > 25 then
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                trialAlerts.notifyLoud("Check other boss's health!", 4000)
            end
        end
    end

    --combined health tracking for 75%, 50%, and 25% Shalk spawns
    local totalValue = negatrix.value + positrox.value
    local totalMax = negatrix.max + positrox.max
    if totalMax <= 0 then return end

    local jointPercent = (totalValue / totalMax) * 100
    local lastJoint = hallsOfFabrication.dinoLastJointPercent
    hallsOfFabrication.dinoLastJointPercent = jointPercent
    if not lastJoint then return end

    for _, hp in ipairs(dinoJointThresholds) do
        if lastJoint > hp and jointPercent <= hp then
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                trialAlerts.notifyLoud("Shalks spawning!", 4000)
            end
        end
    end
end

local function onPowerUpdate(eventCode, unitTag, powerIndex, powerType, powerValue, powerMax)
    if powerType == COMBAT_MECHANIC_FLAGS_HEALTH then
        onDinoPowerUpdate(unitTag, powerValue, powerMax)
    end
    if trialAlerts.onPowerUpdate then
        trialAlerts.onPowerUpdate(eventCode, unitTag, powerIndex, powerType, powerValue, powerMax)
    end
end

local function onBossesChanged()
    for i = 1, 10 do
        local unitTag = "boss" .. i
        if DoesUnitExist(unitTag) then
            local powerValue, powerMax = GetUnitPower(unitTag, COMBAT_MECHANIC_FLAGS_HEALTH)
            onDinoPowerUpdate(unitTag, powerValue, powerMax)
        end
    end
    if trialAlerts.onBossesChanged then
        trialAlerts.onBossesChanged()
    end
end

--handle combat returns
local function combatReport(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)

end

--handle effect returns
local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)

end

--reset this trials variables
function hallsOfFabrication.resetLocal()
    hallsOfFabrication.bossTracking = {}
    hallsOfFabrication.currentMode = nil
    hallsOfFabrication.dinoHealth = {}
    hallsOfFabrication.dinoLastJointPercent = nil
    hallsOfFabrication.dinoBalanceChecked = {}
end

--register events
local function registerAlerts()
    if trialAlerts.isTracking then return end
    trialAlerts.isTracking = true
    --detect bosses on arena entry or hard-mode banner changes
    EVENT_MANAGER:RegisterForEvent("hallsBossesChanged", EVENT_BOSSES_CHANGED, onBossesChanged)
    --keep track of boss health events
    EVENT_MANAGER:RegisterForEvent("hallsBossCheck", EVENT_POWER_UPDATE, onPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent("hallsBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    EVENT_MANAGER:AddFilterForEvent("hallsBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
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
    onBossesChanged()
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
    hallsOfFabrication.resetLocal()
    trialAlerts.resetToken = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Halls of Fabrication")
end
