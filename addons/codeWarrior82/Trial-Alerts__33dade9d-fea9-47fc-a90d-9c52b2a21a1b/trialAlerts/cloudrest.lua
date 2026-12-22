--TODO: add mechanics and trial lead health based

cloudrest = cloudrest or {}
trialAlerts = trialAlerts or {}

local debugMessages = true --prints tracking info to chat while testing, set to false when happy

--persists across wipes and encounter ends, only cleared when leaving the zone
cloudrest.fightsKilled = {} --[fightKey] = true once both the rider and gryphon of that side fight are dead

cloudrest.deadThisAttempt = {} --[bossName] = true
cloudrest.plusLevel = nil --0 to 3, locked in when Z'Maja takes her first damage
cloudrest.zmajaLastPercent = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--the three optional side fights, each is a rider and their gryphon
local fightMembers = {
    galenwe = { "Shade of Galenwe", "Shade of Falarielle" },
    relequen = { "Shade of Relequen", "Shade of Belanaril" },
    siroria = { "Shade of Siroria", "Shade of Silaeda" },
}

--reverse lookup, boss name -> side fight
local fightOfBoss = {}
for fightKey, members in pairs(fightMembers) do
    for _, name in ipairs(members) do
        fightOfBoss[name] = fightKey
    end
end

--Z'Maja health percentages where a skipped mini boss joins the fight, indexed by +level
--TODO verify these live, taken from an older guide
local miniSpawnHealth = {
    [0] = {},
    [1] = { 50 },
    [2] = { 65, 35 },
    [3] = { 75, 50, 25 },
}

--alert for a skipped mini boss joining the Z'Maja fight TODO
local function miniSpawnAlert(spawnNumber, totalMinis)
    if trialAlerts.savedVariables.notificationType == "Obnoxious" then
        trialAlerts.notifyLoud("Mini Boss Spawning (" .. spawnNumber .. " of " .. totalMinis .. ")", 4000)
    elseif trialAlerts.savedVariables.notificationType == "Normal" then
        trialAlerts.notifyNorm("Mini Spawning", 2000)
    end
end

--threshold notifications for Z'Maja by +level, built once at load
local zmajaThresholds = {}
for plus = 0, 3 do
    local list = {}
    for index, hp in ipairs(miniSpawnHealth[plus]) do
        table.insert(list, { hp = hp, fn = function() miniSpawnAlert(index, plus) end })
    end
    zmajaThresholds[plus] = list
end

--print tracking info to chat while testing
local function debugPrint(msg)
    if debugMessages then
        trialAlerts.printMessage(msg)
    end
end

--how many side fights have been completed
local function countFightsKilled()
    local count = 0
    for _ in pairs(cloudrest.fightsKilled) do
        count = count + 1
    end
    return count
end

--a side fight is complete when both the rider and the gryphon are dead in this attempt
local function isFightComplete(fightKey)
    for _, name in ipairs(fightMembers[fightKey]) do
        if not cloudrest.deadThisAttempt[name] then
            return false
        end
    end
    return true
end

--lock in the +level on Z'Maja's first damage and fire notifications as she crosses thresholds
local function onZmajaHealth(healthPercent)
    --recalculate dynamically while Z'Maja is at 100% (pre-pull), then lock in once damaged
    if not cloudrest.plusLevel or healthPercent == 100 then
        local currentPlus = 3 - countFightsKilled()
        if cloudrest.plusLevel ~= currentPlus then
            cloudrest.plusLevel = currentPlus
            debugPrint("Z'Maja: Found: +" .. cloudrest.plusLevel)
        end
    end

    --first reading is the baseline, already passed thresholds are skipped
    local lastPercent = cloudrest.zmajaLastPercent
    cloudrest.zmajaLastPercent = healthPercent
    if not lastPercent then return end

    for _, entry in ipairs(zmajaThresholds[cloudrest.plusLevel]) do
        if lastPercent > entry.hp and healthPercent <= entry.hp then
            entry.fn()
        end
    end
end

--tracks side fight kills before Z'Maja, then Z'Maja's health once she is engaged
local function onPowerUpdate(eventCode, unitTag, powerIndex, powerType, powerValue, powerMax)
    if powerType ~= COMBAT_MECHANIC_FLAGS_HEALTH then return end
    if not unitTag or not string.match(unitTag, "^boss%d+$") then return end
    --bosses can report 0 max health as they spawn, ignore that or it looks like a death
    if powerValue == nil or powerMax == nil or powerMax <= 0 then return end

    local bossName = zo_strformat("<<1>>", GetUnitName(unitTag))
    if not bossName or bossName == "" then return end

    local healthPercent = (powerValue / powerMax) * 100

    if bossName == "Z'Maja" then
        onZmajaHealth(healthPercent)
        return
    end

    --once Z'Maja is engaged any shades are joining her, they are not side fights
    if cloudrest.zmajaLastPercent and cloudrest.zmajaLastPercent < 100 then return end

    local fightKey = fightOfBoss[bossName]
    if not fightKey then return end

    --alive again, so clear any dead flag
    if powerValue > 0 then
        cloudrest.deadThisAttempt[bossName] = nil
        return
    end

    if cloudrest.deadThisAttempt[bossName] then return end
    cloudrest.deadThisAttempt[bossName] = true

    if not cloudrest.fightsKilled[fightKey] and isFightComplete(fightKey) then
        cloudrest.fightsKilled[fightKey] = true
        debugPrint("Side fight complete: " .. fightKey .. " (" .. countFightsKilled() .. " of 3)")
    end
end

--detect bosses on arena entry and when the boss list changes
local function onBossesChanged()
    for i = 1, 10 do
        local unitTag = "boss" .. i
        if DoesUnitExist(unitTag) then
            local powerValue, powerMax = GetUnitPower(unitTag, COMBAT_MECHANIC_FLAGS_HEALTH)
            onPowerUpdate(nil, unitTag, nil, COMBAT_MECHANIC_FLAGS_HEALTH, powerValue, powerMax)
        end
    end
end

--handle combat returns
local function combatReport(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)

end

--handle effect returns
local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)

end

--reset this attempt, runs after every wipe or encounter end. Completed side fights are kept.
function cloudrest.resetLocal()
    
    cloudrest.deadThisAttempt = {}
    cloudrest.plusLevel = nil
    cloudrest.zmajaLastPercent = nil
end

--register events
local function registerAlerts()
    if trialAlerts.isTracking then return end
    trialAlerts.isTracking = true
    --detect bosses on arena entry
    EVENT_MANAGER:RegisterForEvent("cloudBossesChanged", EVENT_BOSSES_CHANGED, onBossesChanged)
    --keep track of side fight kills and Z'Maja health
    EVENT_MANAGER:RegisterForEvent("cloudBossCheck", EVENT_POWER_UPDATE, onPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent("cloudBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    EVENT_MANAGER:AddFilterForEvent("cloudBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    --detect wipes and encounter completion after a 5-second out-of-combat delay
    EVENT_MANAGER:RegisterForEvent("cloudCombatState", EVENT_PLAYER_COMBAT_STATE, trialAlerts.onCombatStateChanged)
    --re-check wipe state if the last surviving group member dies while the local player is already dead
    EVENT_MANAGER:RegisterForEvent("cloudGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, trialAlerts.onGroupDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent("cloudGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    --register for combat notifications, based on list of tracked ids
    for abilityId in pairs(trackedCombatIds) do
        local ns = "cloudCombat_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_COMBAT_EVENT, combatReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    --register for effect notifications, based on list of tracked ids
    for abilityId in pairs(trackedEffectIds) do
        local ns = "cloudEffect_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, effectReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    onBossesChanged()
end

--unregister events
local function unRegisterAlerts()
    if not trialAlerts.isTracking then return end
    EVENT_MANAGER:UnregisterForEvent("cloudBossesChanged", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("cloudBossCheck", EVENT_POWER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent("cloudCombatState", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent("cloudGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
    for abilityId in pairs(trackedCombatIds) do
        EVENT_MANAGER:UnregisterForEvent("cloudCombat_" .. abilityId, EVENT_COMBAT_EVENT)
    end

    for abilityId in pairs(trackedEffectIds) do
        EVENT_MANAGER:UnregisterForEvent("cloudEffect_" .. abilityId, EVENT_EFFECT_CHANGED)
    end
    trialAlerts.isTracking = false
end

--start tracking when entering the zone
function cloudrest.startTracking()
    registerAlerts()
    trialAlerts.printMessage("Started tracking: Cloudrest, " .. tostring(trialAlerts.zoneDifficulty or "Unknown") .. " difficulty detected")
end

--stop tracking and resets state when leaving the zone
function cloudrest.stopTracking()
    unRegisterAlerts()
    cloudrest.resetLocal()
    cloudrest.fightsKilled = {}
    trialAlerts.resetToken = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Cloudrest")
end
