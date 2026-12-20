local appName = "esoReport"

esoReport = {}

--print message to chat box
local function printMessage(msg)
	local chat = LibChatMessage(appName, "MA")
	chat:Print(msg)
end

--clean player names
local function cleanName(str)
    return str:sub(1, -4)
end

local function combatReport(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName,
    sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)

    if isError then
        return
    end

    --local nameTmp = GetUnitName("player")

    --if nameTmp ~= cleanName(targetName) then
    --    return
    --end

    printMessage(" ")
    printMessage("combatReport")
    printMessage(zo_strformat("eventCode- <<1>>", eventCode))
    printMessage(zo_strformat("result- <<1>>", result))
    printMessage(zo_strformat("abilityName- <<1>>", abilityName))
    printMessage(zo_strformat("sourceName- <<1>>", sourceName))
    --printMessage(zo_strformat("sourceType- <<1>>", sourceType))
    printMessage(zo_strformat("targetName- <<1>>", targetName))
    --printMessage(zo_strformat("targetType- <<1>>", targetType))
    --printMessage(zo_strformat("hitValue- <<1>>", hitValue))
    --printMessage(zo_strformat("powerType- <<1>>", powerType))
    --printMessage(zo_strformat("damageType- <<1>>", damageType))
    printMessage(zo_strformat("sourceUnitId- <<1>>", sourceUnitId))
    --printMessage(zo_strformat("targetUnitId- <<1>>", targetUnitId))
    printMessage(zo_strformat("abilityId- <<1>>", abilityId))
    printMessage(" ")
end

local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, 
    effectType, abilityType, statusEffectType, unitName, unitID, abilityID)

    --(changeType)	 -- 1 is gained, 2 is gone, 3 is update
	--(effectType)	 -- 1 is debuff, 0 is buff
    printMessage(" ")
    printMessage("effectReport")
    if changeType == 1 then
        printMessage("gained effect")
    elseif changeType == 2 then
        printMessage("lost effect")
    elseif changeType == 3 then
        printMessage("effect update")
    else
        printMessage(zo_strformat("changeType- <<1>>", changeType))
    end
    printMessage(zo_strformat("effectName- <<1>>", effectName))
    printMessage(zo_strformat("unitName- <<1>>", unitName))
    printMessage(zo_strformat("unitID- <<1>>", unitID))
    printMessage(zo_strformat("abilityID- <<1>>", abilityID))
    printMessage(zo_strformat("stackCount- <<1>>", stackCount))
    printMessage(" ")


    
end

--register for notifications 
local function registerAlerts()
    --EVENT_MANAGER:RegisterForEvent("effectReport", EVENT_EFFECT_CHANGED, effectReport)
    --EVENT_MANAGER:AddFilterForEvent("effectReport", EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, 46331)
    --EVENT_MANAGER:RegisterForEvent("effectReport2", EVENT_EFFECT_CHANGED, effectReport)
    --EVENT_MANAGER:AddFilterForEvent("effectReport2", EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, 143744)
    --EVENT_MANAGER:RegisterForEvent("combatReport", EVENT_COMBAT_EVENT, combatReport)
    --EVENT_MANAGER:AddFilterForEvent("combatReport", EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, 117691)
end

--print zone id
local function printZoneId()
    local zoneIndex = GetUnitZoneIndex("player")
    local zoneId = GetZoneId(zoneIndex)
	if not zoneId then return end
    printMessage("Current Zone ID: " .. tostring(zoneId))
end

local lastMaxHealth = {}

local function logBossMaxHealth(bossTag)
    if not DoesUnitExist(bossTag) then
        lastMaxHealth[bossTag] = nil
        return
    end

    local bossName = zo_strformat("<<1>>", GetUnitName(bossTag))
    local _, maxHealth = GetUnitPower(bossTag, COMBAT_MECHANIC_FLAGS_HEALTH)

    if maxHealth > 0 and lastMaxHealth[bossTag] ~= maxHealth then
        lastMaxHealth[bossTag] = maxHealth
        printMessage("Boss detected: " .. bossName .. " (" .. bossTag .. ") | Max Health: " .. tostring(maxHealth))
    end
end

local function onBossesChanged()
    for i = 1, 6 do
        logBossMaxHealth("boss" .. i)
    end
end

local function onPowerUpdate(_, unitTag, _, _, _, powerMax)
    logBossMaxHealth(unitTag)
end

--an addon has loaded
local function onAddOnLoaded(event, name)

    --if add-on loaded was not this add-on quit
    if name ~= appName then
        return
    end

    --unregister for notifications of add-on loaded
    EVENT_MANAGER:UnregisterForEvent(appName, EVENT_ADD_ON_LOADED)

	--notify that add-on has been loaded
	zo_callLater(function() printMessage("add-on loaded") end, 500)

	--register for boss detection
	EVENT_MANAGER:RegisterForEvent("esoReportBossesChanged", EVENT_BOSSES_CHANGED, onBossesChanged)
EVENT_MANAGER:RegisterForEvent("esoReportPowerUpdate", EVENT_POWER_UPDATE, onPowerUpdate)
EVENT_MANAGER:AddFilterForEvent("esoReportPowerUpdate", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
EVENT_MANAGER:AddFilterForEvent("esoReportPowerUpdate", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    registerAlerts()
	
	--print zone id
	zo_callLater(function() printZoneId() end, 2000)

end

--register for notification that an addon has been loaded
EVENT_MANAGER:RegisterForEvent(appName, EVENT_ADD_ON_LOADED, onAddOnLoaded)