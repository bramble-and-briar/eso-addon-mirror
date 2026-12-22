--TODO: add mechanics and trial lead health based
--TODO track realm shaper and daydrop in first fight

osseinCage = osseinCage or {}
trialAlerts = trialAlerts or {}

osseinCage.bossTracking = {}
osseinCage.currentMode = nil
osseinCage.shapersKilled = 0
osseinCage.deadShaperTags = {}
osseinCage.twinUnevenWarned = false
osseinCage.twinHealth = {}
osseinCage.twinClashTriggered = {}
osseinCage.firstTwinDead = false

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health ranges for each boss and difficulty
osseinCage.bossHealth = {
    ["Shaper of Flesh"] = {
        --TODO normal HP not yet indexed on UESP
        veteran = 6706426,
        hardMode = 8383033,
    },
    ["Jynorah"] = {
        normal = 10906420,
        veteran = 37257920,
        hardMode = 85320632,
    },
    ["Skorkhif"] = {
        normal = 10906420,
        veteran = 37257920,
        hardMode = 85320632,
    },
    ["Overfiend Kazpian"] = {
        normal = 28402136,
        veteran = 77620640,
        --TODO hardMode HP not yet indexed on UESP (verify live via GetUnitPower("boss1", POWERTYPE_HEALTH))
    },
}

--threshold notifications for each boss and difficulty, local because of running once at runtime
local healthNotifications = {
    ["Overfiend Kazpian"] = {
        normal = {
            [85] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portal, kill the channelers inside", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Portal Soon", 2000)
                end
            end,
            [55] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portal, kill the channelers inside", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Portal Soon", 2000)
                end
            end,
            [35] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portal, kill the channelers inside", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Portal Soon", 2000)
                end
            end,
            [10] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Execute the Boss", 4000)
                end
            end,
        },
        veteran = {
            [85] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portal, kill the channelers inside", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Portal Soon", 2000)
                end
            end,
            [55] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portal, kill the channelers inside", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Portal Soon", 2000)
                end
            end,
            [35] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portal, kill the channelers inside", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Portal Soon", 2000)
                end
            end,
            [10] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Execute the Boss", 4000)
                end
            end,
        },
        hardMode = {
            [85] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portal, kill the channelers inside", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Portal Soon", 2000)
                end
            end,
            [55] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portal, kill the channelers inside", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Portal Soon", 2000)
                end
            end,
            [35] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Portal, kill the channelers inside", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Portal Soon", 2000)
                end
            end,
            [10] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Execute the Boss", 4000)
                end
            end,
        },
    },
}

osseinCage.healthNotifications = trialAlerts.buildAllHealthNotifications(healthNotifications)

--threshold notifications for when shapers die
local shaperDeathNotifications = {
    normal = {
        [1] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                if trialAlerts.savedVariables.roleType == "tank" then
                    trialAlerts.notifyLoud("Taunt the Harvester & Abomination ASAP", 4000)
                elseif trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "healer"then
                    trialAlerts.notifyLoud("Clear adds then get in the Portal", 4000)
                end
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portal Soon", 2000)
            end
        end,
        [2] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                if trialAlerts.savedVariables.roleType == "tank" then
                    trialAlerts.notifyLoud("Taunt the Harvester & Abomination ASAP", 4000)
                elseif trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "healer"then
                    trialAlerts.notifyLoud("Clear adds then get in the Portal", 4000)
                end
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portal Soon", 2000)
            end
        end,
        [3] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                if trialAlerts.savedVariables.roleType == "tank" then
                    trialAlerts.notifyLoud("Taunt the Harvester & Abomination ASAP", 4000)
                elseif trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "healer"then
                    trialAlerts.notifyLoud("Clear adds then get in the Portal", 4000)
                end
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portal Soon", 2000)
            end
        end,
        [4] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                if trialAlerts.savedVariables.roleType == "tank" then
                    trialAlerts.notifyLoud("Taunt the Harvester & Abomination ASAP", 4000)
                elseif trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "healer"then
                    trialAlerts.notifyLoud("Clear adds then get in the Portal", 4000)
                end
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portal Soon", 2000)
            end
        end,
        [5] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                if trialAlerts.savedVariables.roleType == "tank" then
                    trialAlerts.notifyLoud("Taunt the Harvester & Abomination ASAP", 4000)
                elseif trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "healer"then
                    trialAlerts.notifyLoud("Clear adds then get in the Portal", 4000)
                end
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portal Soon", 2000)
            end
        end,
        [6] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                trialAlerts.notifyLoud("Clear Remaining Adds", 4000)
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("All Shapers Dead", 2000)
            end
        end,
    },
    veteran = {
        [1] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                if trialAlerts.savedVariables.roleType == "tank" then
                    trialAlerts.notifyLoud("Taunt the Harvester & Abomination ASAP", 4000)
                elseif trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "healer"then
                    trialAlerts.notifyLoud("Clear adds then get in the Portal", 4000)
                end
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portal Soon", 2000)
            end
        end,
        [2] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                if trialAlerts.savedVariables.roleType == "tank" then
                    trialAlerts.notifyLoud("Taunt the Harvester & Abomination ASAP", 4000)
                elseif trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "healer"then
                    trialAlerts.notifyLoud("Clear adds then get in the Portal", 4000)
                end
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portal Soon", 2000)
            end
        end,
        [3] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                if trialAlerts.savedVariables.roleType == "tank" then
                    trialAlerts.notifyLoud("Taunt the Harvester & Abomination ASAP", 4000)
                elseif trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "healer"then
                    trialAlerts.notifyLoud("Clear adds then get in the Portal", 4000)
                end
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portal Soon", 2000)
            end
        end,
        [4] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                if trialAlerts.savedVariables.roleType == "tank" then
                    trialAlerts.notifyLoud("Taunt the Harvester & Abomination ASAP", 4000)
                elseif trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "healer"then
                    trialAlerts.notifyLoud("Clear adds then get in the Portal", 4000)
                end
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portal Soon", 2000)
            end
        end,
        [5] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                if trialAlerts.savedVariables.roleType == "tank" then
                    trialAlerts.notifyLoud("Taunt the Harvester & Abomination ASAP", 4000)
                elseif trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "healer"then
                    trialAlerts.notifyLoud("Clear adds then get in the Portal", 4000)
                end
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portal Soon", 2000)
            end
        end,
        [6] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                trialAlerts.notifyLoud("Clear Remaining Adds", 4000)
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("All Shapers Dead", 2000)
            end
        end,
    },
    hardMode = {
        [1] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                if trialAlerts.savedVariables.roleType == "tank" then
                    trialAlerts.notifyLoud("Taunt the Harvester & Abomination ASAP", 4000)
                elseif trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "healer"then
                    trialAlerts.notifyLoud("Clear adds then get in the Portal", 4000)
                end
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portal Soon", 2000)
            end
        end,
        [2] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                if trialAlerts.savedVariables.roleType == "tank" then
                    trialAlerts.notifyLoud("Taunt the Harvester & Abomination ASAP", 4000)
                elseif trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "healer"then
                    trialAlerts.notifyLoud("Clear adds then get in the Portal", 4000)
                end
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portal Soon", 2000)
            end
        end,
        [3] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                if trialAlerts.savedVariables.roleType == "tank" then
                    trialAlerts.notifyLoud("Taunt the Harvester & Abomination ASAP", 4000)
                elseif trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "healer"then
                    trialAlerts.notifyLoud("Clear adds then get in the Portal", 4000)
                end
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portal Soon", 2000)
            end
        end,
        [4] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                if trialAlerts.savedVariables.roleType == "tank" then
                    trialAlerts.notifyLoud("Taunt the Harvester & Abomination ASAP", 4000)
                elseif trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "healer"then
                    trialAlerts.notifyLoud("Clear adds then get in the Portal", 4000)
                end
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portal Soon", 2000)
            end
        end,
        [5] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                if trialAlerts.savedVariables.roleType == "tank" then
                    trialAlerts.notifyLoud("Taunt the Harvester & Abomination ASAP", 4000)
                elseif trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "healer"then
                    trialAlerts.notifyLoud("Clear adds then get in the Portal", 4000)
                end
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portal Soon", 2000)
            end
        end,
        [6] = function()
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                trialAlerts.notifyLoud("Clear Remaining Adds", 4000)
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("All Shapers Dead", 2000)
            end
        end,
    },
}

--handle shaper fight boss health thresholds
local function onShaperPowerUpdate(eventCode, unitTag, powerIndex, powerType, powerValue, powerMax)
    if eventCode == nil then return end

    if powerType ~= COMBAT_MECHANIC_FLAGS_HEALTH then return end
    if powerValue > 0 then
        osseinCage.deadShaperTags[unitTag] = nil
        return
    end

    if osseinCage.deadShaperTags[unitTag] then return end

    local bossName = zo_strformat("<<1>>", GetUnitName(unitTag))
    if bossName ~= "Shaper of Flesh" then return end

    osseinCage.deadShaperTags[unitTag] = true
    osseinCage.shapersKilled = osseinCage.shapersKilled + 1

    local mode = trialAlerts.getMode(osseinCage)
    local modeTable = shaperDeathNotifications[mode] or shaperDeathNotifications.veteran
    local notifyFn = modeTable and modeTable[osseinCage.shapersKilled]

    if notifyFn then
        notifyFn()
    end
end

--threshold notifications for twins
local twinNotifications = {
    normal = {
        [75] = function(lowerBoss)
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                trialAlerts.notifyLoud("Get to your portal, (" .. lowerBoss .. " is Lower)", 4000)
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portals, (" .. lowerBoss .. " Lower)", 2000)
            end
        end,
        [35] = function(lowerBoss)
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                trialAlerts.notifyLoud("Get to your portal, (" .. lowerBoss .. " is Lower)", 4000)
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portals, (" .. lowerBoss .. " Lower)", 2000)
            end
        end,
        [10] = function(higherBoss)
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                trialAlerts.notifyLoud("Uneven Health! Focus " .. higherBoss .. " Now", 4000)
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Uneven Boss Health", 2000)
            end
        end,
        [0] = function(deadBoss)
            local otherBoss = (deadBoss == "Jynorah") and "Skorkhif" or "Jynorah"
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                trialAlerts.notifyLoud(deadBoss .. " Dead - Kill " .. otherBoss .. " within 15s!", 4000)
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Kill " .. otherBoss, 2000)
            end
        end,
    },
    veteran = {
        [75] = function(lowerBoss)
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                trialAlerts.notifyLoud("Get to your portal, (" .. lowerBoss .. " is Lower)", 4000)
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portals, (" .. lowerBoss .. " Lower)", 2000)
            end
        end,
        [35] = function(lowerBoss)
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                trialAlerts.notifyLoud("Get to your portal, (" .. lowerBoss .. " is Lower)", 4000)
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portals, (" .. lowerBoss .. " Lower)", 2000)
            end
        end,
        [10] = function(higherBoss)
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                trialAlerts.notifyLoud("Uneven Health! Focus " .. higherBoss .. " Now", 4000)
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Uneven Boss Health", 2000)
            end
        end,
        [0] = function(deadBoss)
            local otherBoss = (deadBoss == "Jynorah") and "Skorkhif" or "Jynorah"
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                trialAlerts.notifyLoud(deadBoss .. " Dead - Kill " .. otherBoss .. " within 15s!", 4000)
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Kill " .. otherBoss, 2000)
            end
        end,
    },
    hardMode = {
        [75] = function(lowerBoss)
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                trialAlerts.notifyLoud("Get to your portal, (" .. lowerBoss .. " is Lower)", 4000)
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portals, (" .. lowerBoss .. " Lower)", 2000)
            end
        end,
        [35] = function(lowerBoss)
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                trialAlerts.notifyLoud("Get to your portal, (" .. lowerBoss .. " is Lower)", 4000)
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Portals, (" .. lowerBoss .. " Lower)", 2000)
            end
        end,
        [10] = function(higherBoss)
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                trialAlerts.notifyLoud("Uneven Health! Focus " .. higherBoss .. " Now", 4000)
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Uneven Boss Health", 2000)
            end
        end,
        [0] = function(deadBoss)
            local otherBoss = (deadBoss == "Jynorah") and "Skorkhif" or "Jynorah"
            if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                trialAlerts.notifyLoud(deadBoss .. " Dead - Kill " .. otherBoss .. " within 15s!", 4000)
            elseif trialAlerts.savedVariables.notificationType == "Normal" then
                trialAlerts.notifyNorm("Kill " .. otherBoss, 2000)
            end
        end,
    },
}

--handle twin fight boss thresholds
local function onTwinPowerUpdate(eventCode, unitTag, powerIndex, powerType, powerValue, powerMax)
    if powerType ~= COMBAT_MECHANIC_FLAGS_HEALTH then return end
    if powerMax == nil or powerMax <= 0 then return end

    local bossName = zo_strformat("<<1>>", GetUnitName(unitTag))
    if bossName ~= "Jynorah" and bossName ~= "Skorkhif" then return end

    local healthPercent = (powerValue / powerMax) * 100
    osseinCage.twinHealth[bossName] = healthPercent

    local jynHp = osseinCage.twinHealth["Jynorah"]
    local skoHp = osseinCage.twinHealth["Skorkhif"]

    --wait until both twins have reported at least once so collective HP doesn't prematurely read ~50%
    if jynHp == nil or skoHp == nil then return end

    local mode = trialAlerts.getMode(osseinCage)
    local modeTable = twinNotifications[mode] or twinNotifications.veteran
    if not modeTable then return end

    --check joint-boss death (first twin reaches 0 HP)
    if powerValue <= 0 and not osseinCage.firstTwinDead then
        osseinCage.firstTwinDead = true
        if modeTable[0] then
            modeTable[0](bossName)
        end
        return
    end


    --check uneven health when either twin reaches <= 10%
    if not osseinCage.twinUnevenWarned and (jynHp <= 10 or skoHp <= 10) then
        local maxDiff = (mode == "hardMode") and 5 or 10
        if math.abs(jynHp - skoHp) > maxDiff then
            osseinCage.twinUnevenWarned = true
            local higherBoss = (jynHp > skoHp) and "Jynorah" or "Skorkhif"
            if modeTable[10] then
                modeTable[10](higherBoss)
            end
        end
    end

    --check collective health thresholds (75% and 35% Titanic Clash)
    local collectivePercent = (jynHp + skoHp) / 2
    local lowerBoss = (jynHp < skoHp) and "Jynorah" or "Skorkhif"

    for _, threshold in ipairs({ 75, 35 }) do
        if collectivePercent <= threshold and not osseinCage.twinClashTriggered[threshold] then
            osseinCage.twinClashTriggered[threshold] = true
            if modeTable[threshold] then
                modeTable[threshold](lowerBoss)
            end
        end
    end
end

--handle combat returns
local function combatReport(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)

end

--handle effect returns
local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)

end

--single entry point so the main tracker always sets currentMode first
local function onBossPower(eventCode, unitTag, powerIndex, powerType, powerValue, powerMax)
    trialAlerts.onPowerUpdate(eventCode, unitTag, powerIndex, powerType, powerValue, powerMax)
    onTwinPowerUpdate(eventCode, unitTag, powerIndex, powerType, powerValue, powerMax)
    onShaperPowerUpdate(eventCode, unitTag, powerIndex, powerType, powerValue, powerMax)
end

--reset this trials variables
function osseinCage.resetLocal()
    osseinCage.bossTracking = {}
    osseinCage.currentMode = nil
    osseinCage.shapersKilled = 0
    osseinCage.deadShaperTags = {}
    osseinCage.twinUnevenWarned = false
    osseinCage.twinHealth = {}
    osseinCage.twinClashTriggered = {}
    osseinCage.firstTwinDead = false
end

--register events
local function registerAlerts()
    if trialAlerts.isTracking then return end
    trialAlerts.isTracking = true
    --detect bosses on arena entry or hard-mode banner changes
    EVENT_MANAGER:RegisterForEvent("osseinBossesChanged", EVENT_BOSSES_CHANGED, trialAlerts.onBossesChanged)
    --track main, shaper fight and twin fight boss health boss health
    EVENT_MANAGER:RegisterForEvent("osseinBossPower", EVENT_POWER_UPDATE, onBossPower)
    EVENT_MANAGER:AddFilterForEvent("osseinBossPower", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    EVENT_MANAGER:AddFilterForEvent("osseinBossPower", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    --detect wipes and encounter completion after a 5-second out-of-combat delay
    EVENT_MANAGER:RegisterForEvent("osseinCombatState", EVENT_PLAYER_COMBAT_STATE, trialAlerts.onCombatStateChanged)
    --re-check wipe state if the last surviving group member dies while the local player is already dead
    EVENT_MANAGER:RegisterForEvent("osseinGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, trialAlerts.onGroupDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent("osseinGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    --register for combat notifications, based on list of tracked ids
    for abilityId in pairs(trackedCombatIds) do
        local ns = "osseinCombat_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_COMBAT_EVENT, combatReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    --register for effect notifications, based on list of tracked ids
    for abilityId in pairs(trackedEffectIds) do
        local ns = "osseinEffect_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, effectReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    trialAlerts.onBossesChanged()
end

--unregister events
local function unRegisterAlerts()
    if not trialAlerts.isTracking then return end
    EVENT_MANAGER:UnregisterForEvent("osseinBossesChanged", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("osseinBossPower", EVENT_POWER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent("osseinCombatState", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent("osseinGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
    for abilityId in pairs(trackedCombatIds) do
        EVENT_MANAGER:UnregisterForEvent("osseinCombat_" .. abilityId, EVENT_COMBAT_EVENT)
    end

    for abilityId in pairs(trackedEffectIds) do
        EVENT_MANAGER:UnregisterForEvent("osseinEffect_" .. abilityId, EVENT_EFFECT_CHANGED)
    end
    trialAlerts.isTracking = false
end

--start tracking when entering the zone
function osseinCage.startTracking()
    registerAlerts()
    trialAlerts.printMessage("Started tracking: Ossein Cage, " .. tostring(trialAlerts.zoneDifficulty or "Unknown") .. " difficulty detected")
end

--stop tracking and resets state when leaving the zone
function osseinCage.stopTracking()
    unRegisterAlerts()
    osseinCage.resetLocal()
    trialAlerts.resetToken = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Ossein Cage")
end
