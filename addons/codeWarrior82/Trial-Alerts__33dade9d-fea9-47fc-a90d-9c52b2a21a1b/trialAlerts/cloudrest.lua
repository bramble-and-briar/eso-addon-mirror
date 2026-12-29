--TODO: add mechanics and trial lead health based

cloudrest = cloudrest or {}
trialAlerts = trialAlerts or {}

local debugMessages = true --prints tracking info to chat while testing

--persists across wipes and encounter ends, only cleared when leaving the zone
cloudrest.BossesKilled = {} --[fightKey] = true once both the rider and gryphon of that side fight are dead

cloudrest.deadThisAttempt = {} --[bossName] = true
cloudrest.activeSideFight = nil --tracks the fightKey of the side boss we are currently engaging
cloudrest.wipeDetected = false --latched immediately when all online group members are dead
cloudrest.plusLevel = nil
cloudrest.zmajaLastPercent = nil
cloudrest.zmajaLastUpdateTime = nil --timestamp of last health reading to detect portal gaps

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
local miniSpawnHealth = {
    [0] = {},
    [1] = { 51 },
    [2] = { 66, 36 },
    [3] = { 76, 51, 26 },
}

--threshold notifications for Z'Maja by +level, built once at load
local zmajaThresholds = {}
for plus = 0, 3 do
    local list = {}
    for index, hp in ipairs(miniSpawnHealth[plus]) do
        table.insert(list, { hp = hp, fn = function() trialAlerts.notify("Mini Boss Spawning soon", "Mini Spawning") end })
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
local function countBossesKilled()
    local count = 0
    for _ in pairs(cloudrest.BossesKilled) do
        count = 1 + count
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

--helper to mark a side fight complete and announce it
local function completeSideFight(fightKey, reason)
    if not fightKey or cloudrest.BossesKilled[fightKey] then return end
    cloudrest.BossesKilled[fightKey] = true
    --ensure both members are marked dead in case one died while player was in portal
    for _, name in ipairs(fightMembers[fightKey]) do
        cloudrest.deadThisAttempt[name] = true
    end
    if cloudrest.activeSideFight == fightKey then
        cloudrest.activeSideFight = nil
    end
    debugPrint("Side fight complete (" .. reason .. "): " .. fightKey .. " (" .. countBossesKilled() .. " of 3)")
end

--checks if the entire group is currently dead
local function isGroupWiped()
    local groupSize = GetGroupSize()
    if groupSize == 0 then
        return IsUnitDead("player")
    end

    local hasOnlineMember = false
    for i = 1, groupSize do
        local unitTag = GetGroupUnitTagByIndex(i)
        if unitTag and DoesUnitExist(unitTag) and IsUnitOnline(unitTag) then
            hasOnlineMember = true
            if not IsUnitDead(unitTag) then
                return false
            end
        end
    end

    return hasOnlineMember
end

--lock in the +level when detecting z'maja, fire notifications as she crosses thresholds
local function onZmajaHealth(healthPercent)
    --if reaching Z'Maja and still had an active side fight that wasn't wiped on, it must have died while in the portal
    if cloudrest.activeSideFight then
        completeSideFight(cloudrest.activeSideFight, "inferred on Z'Maja")
    end

    --recalculate dynamically while Z'Maja is at 100% (pre-pull), then lock in once damaged
    if not cloudrest.plusLevel or healthPercent == 100 then
        local currentPlus = 3 - countBossesKilled()
        if cloudrest.plusLevel ~= currentPlus then
            cloudrest.plusLevel = currentPlus
            debugPrint("Z'Maja: Found: +" .. cloudrest.plusLevel)
        end
    end

    local now = GetGameTimeMilliseconds()
    local lastPercent = cloudrest.zmajaLastPercent
    local lastTime = cloudrest.zmajaLastUpdateTime

    cloudrest.zmajaLastPercent = healthPercent
    cloudrest.zmajaLastUpdateTime = now

    --first reading is the baseline, already passed thresholds are skipped
    if not lastPercent then return end

    --if more than 2 seconds passed since the last health update (e.g., returning from portal),
    --re-baseline to current health without firing missed threshold alerts
    if lastTime and (now - lastTime) > 2000 then
        debugPrint("Z'Maja health re-baselined after gap (" .. string.format("%.1f", lastPercent) .. "% -> " .. string.format("%.1f", healthPercent) .. "%)")
        return
    end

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

    --if detected a different side fight than the one last fighting (and resetLocal wasn't called from a wipe),
    -- the previous side fight was finished while in the portal
    if cloudrest.activeSideFight and cloudrest.activeSideFight ~= fightKey then
        completeSideFight(cloudrest.activeSideFight, "inferred on next boss")
    end

    --alive again, so clear any dead flag and mark this side fight as active
    if powerValue > 0 then
        cloudrest.deadThisAttempt[bossName] = nil
        if not cloudrest.BossesKilled[fightKey] then
            cloudrest.activeSideFight = fightKey
        end
        return
    end

    if cloudrest.deadThisAttempt[bossName] then return end
    cloudrest.deadThisAttempt[bossName] = true

    if not cloudrest.BossesKilled[fightKey] and isFightComplete(fightKey) then
        completeSideFight(fightKey, "direct kill")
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

--latch wipeDetected the instant the last player dies (before anyone can respawn)
local function onGroupDeathStateChanged(eventCode, unitTag, isDead)
    if isDead and isGroupWiped() then
        cloudrest.wipeDetected = true
    end
    if trialAlerts.onGroupDeathStateChanged then
        trialAlerts.onGroupDeathStateChanged(eventCode, unitTag, isDead)
    end
end

--clear any latched wipe flag if combat resumes (e.g., mid-wipe resurrect)
local function onCombatStateChanged(eventCode, inCombat)
    if inCombat then
        cloudrest.wipeDetected = false
    end
    if trialAlerts.onCombatStateChanged then
        trialAlerts.onCombatStateChanged(eventCode, inCombat)
    end
end

--handle combat returns
local function combatReport(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)

end

--handle effect returns
local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)

end

--reset this attempt, runs after a confirmed group wipe (or forced on zone exit). Completed side fights are kept.
function cloudrest.resetLocal(force)
    if not force and not cloudrest.wipeDetected and not isGroupWiped() then
        debugPrint("Combat ended without wipe - keeping attempt state")
        return
    end

    debugPrint("Group wipe confirmed - resetting attempt state")
    cloudrest.deadThisAttempt = {}
    cloudrest.activeSideFight = nil
    cloudrest.wipeDetected = false
    cloudrest.plusLevel = nil
    cloudrest.zmajaLastPercent = nil
    cloudrest.zmajaLastUpdateTime = nil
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
    EVENT_MANAGER:RegisterForEvent("cloudCombatState", EVENT_PLAYER_COMBAT_STATE, onCombatStateChanged)
    --latch wipe state the instant the last surviving group member dies
    EVENT_MANAGER:RegisterForEvent("cloudGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, onGroupDeathStateChanged)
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
    cloudrest.resetLocal(true)
    cloudrest.BossesKilled = {}
    trialAlerts.resetToken = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Cloudrest")
end
