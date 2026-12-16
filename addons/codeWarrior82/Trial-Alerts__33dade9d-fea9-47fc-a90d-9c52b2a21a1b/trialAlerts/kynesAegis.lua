local isTracking = false
local resetToken = nil

kynesAegis = kynesAegis or {}
trialAlerts = trialAlerts or {}

--stores health tracking independently for each boss unit tag (up to boss10)
--boss1 stores name, maxHealth, mode and lastPercent; other bosses store name and lastPercent only
kynesAegis.bossTracking = {}
kynesAegis.currentMode = nil

--trialAlerts.updateBox(1, "Boss mechanic", true, 5000)
--trialAlerts.updateBox(2, "Permanent reminder", false)
--TODO: isBoxActive needs to be set

--clean names, remove trailing gender markers, ^Nx ^Mx ^Fx
--zo_strformat("<<1>>", str)

--max health values for each boss and difficulty
kynesAegis.bossHealth = {
    ["Yandir the Butcher"] = {
        normal = 13633026,
        veteran = 58215500,
        hardMode = 72769376,
    },
    ["Captain Vrol"] = {
        normal = 13633026,
        veteran = 58215500,
        hardMode = 72769376,
    },
    ["Lord Falgravn"] = {
        normal = 18177368,
        veteran = 124193032,
        hardMode = 248386064,
    },
}

--TODO: add other bosses here like Lieutenant Njordal or Storm Twins for health based notifications for them
--threshold notifications for each boss and difficulty, local because of running once at runtime
local healthNotifications = {
    ["Yandir the Butcher"] = {
        normal = {
            [99] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Kill the Sea Adder and Gryphon adds when they are alive", 4000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("No more adds now, Block when boss jumps", 4000)
                end
            end,
        },
        veteran = {
            [99] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Kill the Sea Adder and Gryphon adds when they are alive", 4000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("No more adds now, Block when boss jumps", 4000)
                end
            end,
        },
        hardMode = {
            [99] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Kill the Sea Adder and Gryphon adds when they are alive", 4000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("No more adds now, Block when boss jumps", 4000)
                end
            end,
        },
    },

    ["Captain Vrol"] = {
        normal = {
            [50] = function()
                trialAlerts.printMessage("Vrol 50% - Storm Twins")
            end,
        },
        veteran = {
            [50] = function()
                trialAlerts.printMessage("Vrol 50% - Storm Twins + Fire Shamans")
            end,
        },
        hardMode = {
            [50] = function()
                trialAlerts.printMessage("HM Vrol 50% - Storm Twins + Bulwarks")
            end,
        },
    },

    ["Lord Falgravn"] = {
        normal = {
            [71] = function()
                trialAlerts.printMessage("Falgravn 71% - Floor Break")
            end,
            [35] = function()
                trialAlerts.printMessage("Falgravn 35% - Execute Phase")
            end,
        },
        veteran = {
            [91] = function()
                trialAlerts.printMessage("Falgravn 91% - Conduit 1")
            end,
            [81] = function()
                trialAlerts.printMessage("Falgravn 81% - Conduit 2")
            end,
            [71] = function()
                trialAlerts.printMessage("Falgravn 71% - Floor Break")
            end,
            [35] = function()
                trialAlerts.printMessage("Falgravn 35% - Execute Phase")
            end,
        },
        hardMode = {
            [91] = function()
                trialAlerts.printMessage("HM Falgravn 91% - Conduit 1")
            end,
            [81] = function()
                trialAlerts.printMessage("HM Falgravn 81% - Conduit 2")
            end,
            [71] = function()
                trialAlerts.printMessage("HM Falgravn 71% - Floor Break + Torturers")
            end,
            [35] = function()
                trialAlerts.printMessage("HM Falgravn 35% - Execute Phase (6 Instability)")
            end,
        },
    },
}

kynesAegis.healthNotifications = trialAlerts.buildAllHealthNotifications(healthNotifications)

--checks health threshold crossings independently for each boss
local function onBossHealthUpdate(unitTag, bossName, mode, healthPercent)
    local tracking = kynesAegis.bossTracking[unitTag]

    --first health reading establishes the baseline; already-passed thresholds are skipped
    if not tracking or tracking.bossName ~= bossName then
        tracking = {
            bossName = bossName,
            lastPercent = healthPercent,
        }
        kynesAegis.bossTracking[unitTag] = tracking

        return
    end

    local bossNotifications = kynesAegis.healthNotifications[bossName]
    local sortedThresholds = bossNotifications and bossNotifications[mode]
    if not sortedThresholds then
        tracking.lastPercent = healthPercent
        return
    end

    --fire only when health crosses a threshold downward after its baseline
    for _, entry in ipairs(sortedThresholds) do
        if tracking.lastPercent > entry.hp and healthPercent <= entry.hp then
            entry.fn()
        end
    end

    tracking.lastPercent = healthPercent
end

--detects boss1 difficulty from max health; other bosses use boss1's current mode
local function onPowerUpdate(eventCode, unitTag, powerIndex, powerType, powerValue, powerMax)
    if powerType ~= POWERTYPE_HEALTH then return end
    if not unitTag or not string.match(unitTag, "^boss%d+$") then return end

    local bossNumber = tonumber(string.match(unitTag, "^boss(%d+)$"))
    if not bossNumber or bossNumber > 10 then return end
    if powerValue == nil or powerMax == nil or powerMax <= 0 then return end

    local bossName = zo_strformat("<<1>>", GetUnitName(unitTag))
    if not bossName or bossName == "" then return end

    local healthPercent = (powerValue / powerMax) * 100
    local mode = kynesAegis.currentMode

    if unitTag == "boss1" then
        local bossData = kynesAegis.bossHealth[bossName]
        if not bossData then return end

        local tracking = kynesAegis.bossTracking[unitTag]
        local isNewBoss1 = not tracking or tracking.bossName ~= bossName
        local detectedMode

        --identify initially, then recheck only while boss1 remains above 99%
        if isNewBoss1 or healthPercent > 99 then
            for difficulty, referenceHealth in pairs(bossData) do
                if powerMax == referenceHealth then
                    detectedMode = difficulty
                    break
                end
            end
        else
            detectedMode = tracking.mode
        end

        --initially identify boss1's mode even if joining the fight below 100% health
        if not tracking or tracking.bossName ~= bossName then
            tracking = {
                bossName = bossName,
                maxHealth = powerMax,
                mode = detectedMode,
                lastPercent = healthPercent,
            }
            kynesAegis.bossTracking[unitTag] = tracking
            kynesAegis.currentMode = detectedMode
            return
        end

        --difficulty/max-health changes are only checked while boss1 remains above 99%
        if healthPercent > 99 and detectedMode and
            (tracking.mode ~= detectedMode or tracking.maxHealth ~= powerMax) then

            tracking.mode = detectedMode
            tracking.maxHealth = powerMax
            tracking.lastPercent = healthPercent
            kynesAegis.currentMode = detectedMode
            return
        end

        --once boss1 reaches 99%, retain its established mode for the rest of the fight
        mode = tracking.mode
        kynesAegis.currentMode = mode
    end

    --boss2-boss10 only track name and health percentage; difficulty comes from boss1
    onBossHealthUpdate(unitTag, bossName, mode, healthPercent)
end

--detect bosses on arena entry and when the boss list changes
local function onBossesChanged()
    for i = 1, 10 do
        local unitTag = "boss" .. i
        if DoesUnitExist(unitTag) then
            local powerValue, powerMax = GetUnitPower(unitTag, POWERTYPE_HEALTH)
            onPowerUpdate(nil, unitTag, nil, POWERTYPE_HEALTH, powerValue, powerMax)
        end
    end
end

--reset boss tracking 5 seconds after the player leaves combat
local function onCombatStateChanged(eventCode, inCombat)
    if inCombat then
        --cancel a pending reset if combat resumes during the delay
        resetToken = nil
        return
    end

    local myToken = {}
    resetToken = myToken

    zo_callLater(function()
        if resetToken == myToken and not IsUnitInCombat("player") then
            resetToken = nil
            kynesAegis.bossTracking = {}
            kynesAegis.currentMode = nil
        end
    end, 5000)
end

--register Kyne's Aegis events
local function registerAlerts()
    if isTracking then return end
    isTracking = true
    --detect bosses on arena entry or hard-mode banner changes
    EVENT_MANAGER:RegisterForEvent("kyneBossesChanged", EVENT_BOSSES_CHANGED, onBossesChanged)
    --keep track of boss health events
    EVENT_MANAGER:RegisterForEvent("kyneBossCheck", EVENT_POWER_UPDATE, onPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent("kyneBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    --detect wipes and encounter completion after a 5-second out-of-combat delay
    EVENT_MANAGER:RegisterForEvent("kyneCombatState", EVENT_PLAYER_COMBAT_STATE, onCombatStateChanged)
    --effect events
    --EVENT_MANAGER:RegisterForEvent("kyneEffect", EVENT_EFFECT_CHANGED, effectReport)
    --EVENT_MANAGER:AddFilterForEvent("kyneEffect", EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, someAbilityId)
    --combat events
    --EVENT_MANAGER:RegisterForEvent("kyneCombat", EVENT_COMBAT_EVENT, combatReport)
    --EVENT_MANAGER:AddFilterForEvent("kyneCombat", EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, someAbilityId)
end

--unregister Kyne's Aegis events
local function unRegisterAlerts()
    if not isTracking then return end
    EVENT_MANAGER:UnregisterForEvent("kyneBossesChanged", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("kyneBossCheck", EVENT_POWER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent("kyneCombatState", EVENT_PLAYER_COMBAT_STATE)
    --EVENT_MANAGER:UnregisterForEvent("kyneEffect", EVENT_EFFECT_CHANGED)
    --EVENT_MANAGER:UnregisterForEvent("kyneCombat", EVENT_COMBAT_EVENT)
    isTracking = false
end

--start Kyne's Aegis tracking when entering the zone
function kynesAegis.startTracking()
    registerAlerts()
    trialAlerts.printMessage("Started tracking: Kyne's Aegis, " .. tostring(trialAlerts.zoneDifficulty or "Unknown") .. " difficulty detected")
end

--stop Kyne's Aegis tracking and resets state when leaving the zone
function kynesAegis.stopTracking()
    unRegisterAlerts()
    resetToken = nil
    kynesAegis.bossTracking = {}
    kynesAegis.currentMode = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Kyne's Aegis")
end