--TODO: add mechanics and trial lead health based

asylumSanctorium = asylumSanctorium or {}
trialAlerts = trialAlerts or {}

local debugMessages = true --prints tracking info to chat while testing

--persists across wipes and encounter ends, only cleared when leaving the zone
asylumSanctorium.fightsKilled = {} --[bossName] = true once killed in their own side room

asylumSanctorium.plusLevel = nil
asylumSanctorium.olmsLastPercent = nil
asylumSanctorium.minisJoined = {} --[bossName] = true once a skipped mini-boss enters the Olms fight

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--the two optional side bosses
local sideBosses = {
    ["Saint Llothis the Pious"] = true,
    ["Saint Felms the Bold"] = true,
}

--saint Olms health percentages for big jumps (Gusts of Steam)
local olmsJumpThresholds = {
    { hp = 91, isExecute = false },
    { hp = 76, isExecute = false },
    { hp = 51, isExecute = false },
    { hp = 26, isExecute = true },
}

--print tracking info to chat while testing
local function debugPrint(msg)
    if debugMessages then
        trialAlerts.printMessage(msg)
    end
end

--how many side bosses have been defeated in their side rooms
local function countFightsKilled()
    local count = 0
    for _ in pairs(asylumSanctorium.fightsKilled) do
        count = count + 1
    end
    return count
end

--alert for Saint Olms big jumps (Gusts of Steam)
local function olmsJumpAlert(hp, isExecute)
    if trialAlerts.savedVariables.notificationType == "Obnoxious" then
        if isExecute then
            trialAlerts.notify("Olms Jumping (Don't stand in 2 fire areas)", "Olms Jumping (" .. hp .. "%)")
        else
            trialAlerts.notify("Olms Jumping, Move to Sides!", "Olms Jumping (" .. hp .. "%)")
        end
    end
end

--alert when a skipped mini-boss joins the Saint Olms fight
local function miniBossJoinedAlert(bossName)
    local shortName = (bossName == "Saint Llothis the Pious") and "Llothis" or "Felms"
    trialAlerts.notify(shortName .. " Entering the Fight!", shortName .. " Spawning")
end

--recalculate +level while Olms is at 100% HP, lock in once damaged, and fire jump alerts
local function onOlmsHealth(healthPercent)
    if not asylumSanctorium.plusLevel or healthPercent == 100 then
        local currentPlus = 2 - countFightsKilled()
        if asylumSanctorium.plusLevel ~= currentPlus then
            asylumSanctorium.plusLevel = currentPlus
            debugPrint("Saint Olms: Found: +" .. asylumSanctorium.plusLevel)
        end
    end

    --first reading is the baseline, already passed thresholds are skipped
    local lastPercent = asylumSanctorium.olmsLastPercent
    asylumSanctorium.olmsLastPercent = healthPercent
    if not lastPercent then return end

    for _, entry in ipairs(olmsJumpThresholds) do
        if lastPercent > entry.hp and healthPercent <= entry.hp then
            olmsJumpAlert(entry.hp, entry.isExecute)
        end
    end
end

--tracks side boss kills before Olms, then Olms health and mini-boss entries once engaged
local function onPowerUpdate(eventCode, unitTag, powerIndex, powerType, powerValue, powerMax)
    if powerType ~= COMBAT_MECHANIC_FLAGS_HEALTH then return end
    if not unitTag or not string.match(unitTag, "^boss%d+$") then return end
    --bosses can report 0 max health as they spawn, ignore that or it looks like a death
    if powerValue == nil or powerMax == nil or powerMax <= 0 then return end

    local bossName = zo_strformat("<<1>>", GetUnitName(unitTag))
    if not bossName or bossName == "" then return end

    local healthPercent = (powerValue / powerMax) * 100

    if bossName == "Saint Olms the Just" then
        onOlmsHealth(healthPercent)
        return
    end

    if not sideBosses[bossName] then return end

    --if Olms has already been engaged, Llothis/Felms appearing means they are joining the Olms fight
    if asylumSanctorium.olmsLastPercent and asylumSanctorium.olmsLastPercent < 100 then
        if powerValue > 0 and not asylumSanctorium.minisJoined[bossName] then
            asylumSanctorium.minisJoined[bossName] = true
            debugPrint("Mini-boss joined Olms: " .. bossName)
            miniBossJoinedAlert(bossName)
        end
        return
    end

    --otherwise we are in a side room before Olms; record when the side boss dies
    if powerValue <= 0 and not asylumSanctorium.fightsKilled[bossName] then
        asylumSanctorium.fightsKilled[bossName] = true
        debugPrint("Side boss defeated: " .. bossName .. " (" .. countFightsKilled() .. " of 2)")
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
function asylumSanctorium.resetLocal()
    asylumSanctorium.plusLevel = nil
    asylumSanctorium.olmsLastPercent = nil
    asylumSanctorium.minisJoined = {}
end

--register events
local function registerAlerts()
    if trialAlerts.isTracking then return end
    trialAlerts.isTracking = true
    --detect bosses on arena entry
    EVENT_MANAGER:RegisterForEvent("asyBossesChanged", EVENT_BOSSES_CHANGED, onBossesChanged)
    --keep track of side boss kills, Olms health, and mini-boss spawns
    EVENT_MANAGER:RegisterForEvent("asyBossCheck", EVENT_POWER_UPDATE, onPowerUpdate)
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
    onBossesChanged()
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
    asylumSanctorium.fightsKilled = {}
    trialAlerts.resetToken = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Asylum Sanctorium")
end
