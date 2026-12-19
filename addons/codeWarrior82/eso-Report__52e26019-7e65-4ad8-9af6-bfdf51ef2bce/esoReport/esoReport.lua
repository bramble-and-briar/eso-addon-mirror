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
local function printTrialZoneId()
    local zoneIndex = GetUnitZoneIndex("player")
    local zoneId = GetZoneId(zoneIndex)
	if not zoneId then return end
    printMessage("Current Zone ID: " .. tostring(zoneId))
end

--print boss name and max health
local function printBossMaxHealth(unitTag)
    if not DoesUnitExist(unitTag) then return end
    local bossName = GetUnitName(unitTag)
    local maxHealth = GetUnitMaxHealth(unitTag)
    printMessage("Boss: " .. bossName .. " | Max Health: " .. tostring(maxHealth))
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

    registerAlerts()
	
	zo_callLater(function() printTrialZoneId() end, 2000)
	zo_callLater(function() printBossMaxHealth("boss1") end, 3000)
	zo_callLater(function() printBossMaxHealth("boss2") end, 3100)
	zo_callLater(function() printBossMaxHealth("boss3") end, 3200)
	zo_callLater(function() printBossMaxHealth("boss4") end, 3300)
	zo_callLater(function() printBossMaxHealth("boss5") end, 3400)
	zo_callLater(function() printBossMaxHealth("boss6") end, 3500)
end

--register for notification that an addon has been loaded
EVENT_MANAGER:RegisterForEvent(appName, EVENT_ADD_ON_LOADED, onAddOnLoaded)