lucentCitadel = lucentCitadel or {}

trialAlerts = trialAlerts or {}

--this should start the setup notification process
function lucentCitadel.startTracking()
    trialAlerts.printMessage("Started tracking: Lucent Citadel")
end

--This should stop its notifications and clear its box.
function lucentCitadel.stopTracking()
    trialAlerts.printMessage("Stopped tracking: Lucent Citadel")
end

local function LucentCitadelCombatEvents(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)
    -- Handle Lucent Citadel combat events here
end

local function LucentCitadelEffectEvents(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)
    -- Handle Lucent Citadel effect events here
end