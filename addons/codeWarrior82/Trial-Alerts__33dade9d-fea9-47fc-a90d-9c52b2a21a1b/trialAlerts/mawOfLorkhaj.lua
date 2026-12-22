--TODO: add mechanics and trial lead health based

mawOfLorkhaj = mawOfLorkhaj or {}
trialAlerts = trialAlerts or {}

mawOfLorkhaj.bossTracking = {}
mawOfLorkhaj.currentMode = nil
mawOfLorkhaj.alreadyNotified = false --flag for when one of the twins dies 

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health ranges for each boss and difficulty
mawOfLorkhaj.bossHealth = {
    ["Zhaj'hassa the Forgotten"] = {
        normal = 10906422,
        veteran = 46572392,
    },
    ["Vashai"] = {
        normal = 6543853,
        veteran = 28480908,
    },
	["S'kinrai"] = {
        normal = 6543853,
        veteran = 28480908,
    },
    ["Rakkhat"] = {
        normal = 24993878,
        veteran = 64634364,
		hardMode = 80854832,
    },
}

--threshold notifications for each boss and difficulty, local because of running once at runtime
local healthNotifications = {
    ["Zhaj'hassa the Forgotten"] = {
        normal = {
            [80] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("2 Cats spawned, stay near group", 4000)
                end
            end,
			[70] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Shield, Damage the shield", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Boss Shield", 2000)
                end
            end,
			[60] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("3 Cats spawned, stay near group", 4000)
                end
            end,
			[40] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("4 Cats spawned, stay near group", 4000)
                end
            end,
			[30] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Shield, Damage the shield", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Boss Shield", 2000)
                end
            end,
			[20] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("5 Cats spawned, stay near group", 4000)
                end
            end,
        },
        veteran = {
            [80] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("2 Cats spawned, stay near group", 4000)
                end
            end,
			[70] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Shield, Damage the shield", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Boss Shield", 2000)
                end
            end,
			[60] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("3 Cats spawned, stay near group", 4000)
                end
            end,
			[40] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("4 Cats spawned, stay near group", 4000)
                end
            end,
			[30] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Boss Shield, Damage the shield", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Boss Shield", 2000)
                end
            end,
			[20] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("5 Cats spawned, stay near group", 4000)
                end
            end,
        },
    },

    ["Vashai"] = {
        normal = {
            [0] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and not mawOfLorkhaj.alreadyNotified then
                    mawOfLorkhaj.alreadyNotified = true
                    trialAlerts.notifyLoud("Vashai is dead! Kill S'kinrai!", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and not mawOfLorkhaj.alreadyNotified then
                    mawOfLorkhaj.alreadyNotified = true
                    trialAlerts.notifyNorm("Vashai is dead!", 2000)
                end
            end,
        },
        veteran = {
            [0] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and not mawOfLorkhaj.alreadyNotified then
                    mawOfLorkhaj.alreadyNotified = true
                    trialAlerts.notifyLoud("Vashai is dead! Kill S'kinrai!", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and not mawOfLorkhaj.alreadyNotified then
                    mawOfLorkhaj.alreadyNotified = true
                    trialAlerts.notifyNorm("Vashai is dead!", 2000)
                end
            end,
        },
    },

    ["S'kinrai"] = {
        normal = {
            [0] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and not mawOfLorkhaj.alreadyNotified then
                    mawOfLorkhaj.alreadyNotified = true
                    trialAlerts.notifyLoud("S'kinrai is dead! Kill Vashai!", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and not mawOfLorkhaj.alreadyNotified then
                    mawOfLorkhaj.alreadyNotified = true
                    trialAlerts.notifyNorm("S'kinrai is dead!", 2000)
                end
            end,
        },
        veteran = {
            [0] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and not mawOfLorkhaj.alreadyNotified then
                    mawOfLorkhaj.alreadyNotified = true
                    trialAlerts.notifyLoud("S'kinrai is dead! Kill Vashai!", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and not mawOfLorkhaj.alreadyNotified then
                    mawOfLorkhaj.alreadyNotified = true
                    trialAlerts.notifyNorm("S'kinrai is dead!", 2000)
                end
            end,
        },
    },

    ["Rakkhat"] = {
        normal = {
            [11] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Execute phase, boss is going to the middle", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Execute", 2000)
                end
            end,
        },
        veteran = {
            [11] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Execute phase, boss is going to the middle", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Execute", 2000)
                end
            end,
        },
        hardMode = {
            [11] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Execute phase, boss is going to the middle", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Execute", 2000)
                end
            end,
        },
    },
}

mawOfLorkhaj.healthNotifications = trialAlerts.buildAllHealthNotifications(healthNotifications)

--handle combat returns
local function combatReport(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)

end

--handle effect returns
local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)

end

--reset this trials variables
function mawOfLorkhaj.resetLocal()
    mawOfLorkhaj.bossTracking = {}
    mawOfLorkhaj.currentMode = nil
    mawOfLorkhaj.alreadyNotified = false
end

--register events
local function registerAlerts()
    if trialAlerts.isTracking then return end
    trialAlerts.isTracking = true
    --detect bosses on arena entry or hard-mode banner changes
    EVENT_MANAGER:RegisterForEvent("molBossesChanged", EVENT_BOSSES_CHANGED, trialAlerts.onBossesChanged)
    --keep track of boss health events
    EVENT_MANAGER:RegisterForEvent("molBossCheck", EVENT_POWER_UPDATE, trialAlerts.onPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent("molBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
	EVENT_MANAGER:AddFilterForEvent("molBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    --detect wipes and encounter completion after a 5-second out-of-combat delay
    EVENT_MANAGER:RegisterForEvent("molCombatState", EVENT_PLAYER_COMBAT_STATE, trialAlerts.onCombatStateChanged)
    --re-check wipe state if the last surviving group member dies while the local player is already dead
    EVENT_MANAGER:RegisterForEvent("molGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, trialAlerts.onGroupDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent("molGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    --register for combat notifications, based on list of tracked ids
    for abilityId in pairs(trackedCombatIds) do
        local ns = "molCombat_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_COMBAT_EVENT, combatReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    --register for effect notifications, based on list of tracked ids
    for abilityId in pairs(trackedEffectIds) do
        local ns = "molEffect_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, effectReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    trialAlerts.onBossesChanged()
end

--unregister events
local function unRegisterAlerts()
    if not trialAlerts.isTracking then return end
    EVENT_MANAGER:UnregisterForEvent("molBossesChanged", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("molBossCheck", EVENT_POWER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent("molCombatState", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent("molGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
    for abilityId in pairs(trackedCombatIds) do
        EVENT_MANAGER:UnregisterForEvent("molCombat_" .. abilityId, EVENT_COMBAT_EVENT)
    end

    for abilityId in pairs(trackedEffectIds) do
        EVENT_MANAGER:UnregisterForEvent("molEffect_" .. abilityId, EVENT_EFFECT_CHANGED)
    end
    trialAlerts.isTracking = false
end

--start tracking when entering the zone
function mawOfLorkhaj.startTracking()
    registerAlerts()
    trialAlerts.printMessage("Started tracking: Maw of Lorkhaj, " .. tostring(trialAlerts.zoneDifficulty or "Unknown") .. " difficulty detected")
end

--stop tracking and resets state when leaving the zone
function mawOfLorkhaj.stopTracking()
    unRegisterAlerts()
    mawOfLorkhaj.resetLocal()
    trialAlerts.resetToken = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Maw of Lorkhaj")
end
