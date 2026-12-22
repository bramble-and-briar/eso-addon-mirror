--TODO: add mechanics and trial lead health based

kynesAegis = kynesAegis or {}
trialAlerts = trialAlerts or {}

kynesAegis.bossTracking = {}
kynesAegis.currentMode = nil
kynesAegis.alreadyNotified = false --flag for when falgravn breaks floor at 35% but heals back up 6% after dropping to bottom floor

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--local blockMinimum = 600
--[[
local function OnCombatEvent(_, result, _, abilityName, _, _, _, _, targetName, _, hitValue, _, _, _, _, _, abilityId)
    -- Only read hitValue as a timer when the cast begins!
    if result ~= ACTION_RESULT_BEGIN then return end

    -- Fallback in case an animation reports 0ms
    local durationMs = (hitValue and hitValue > 0) and hitValue or 1500
    local seconds = durationMs / 1000
    local psnName = GetPsnName(targetName)

    d(string.format("[Incoming] %s on %s in %.1fs", zo_strformat("<<1>>", abilityName), psnName, seconds))
end
]]



--general mechs
--track how many deaths there have been, set a threshold to be notified when the group needs to get rezzes
--hand quest in reminder, when last boss is over, do reminder

--Infuse - Infuser channels and enrages adds around him 
--Cross Swipe, 136817 - Crimson Knight heavy attack this may be the wrong ability id 
--Blood Fountains, 140294 - Blood Knight
--Focused Healing - Half-Giant Sea Shaman heal

--ALL ROLES
--Exploding Spear, 133936, EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN,,,,avoid if player or just watch your area
--Crashing Wave, 134196, EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN and hitValue = time,,,,countdown and at 0.5 second block
--DD ONLY
--Sanguine Prison, 132473, EVENT_EFFECT_CHANGED, (changeType == EFFECT_RESULT_GAINED and EFFECT_RESULT_FADED),,,,name is in prison
--Conjure Totem, 137509, EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN,,,,totem spawned kill it
--TANK ONLY
--Wrath of Tides, 134050, EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN and hitValue = time,,,,countdown and at 0.5 second block
--Shield Bash, 133685, EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN and hitValue = time,,,,countdown and at 0.5 second block
--Bloodlust, 140184, EVENT_COMBAT_EVENT, ACTION_RESULT_EFFECT_GAINED and hitValue = 1, Crimson Knight enraged, dodge cross swipes



--boss 1 Yandir the Butcher
--Uppercut, 136961, EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN and hitValue = time
--Toxic Tide, 132513, EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN and hitValue = time,,,,same name shows purgeable poison debuff
--Fiery Grip  
--Sundering Strike
--HM meteor, 140606, EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN and hitValue = time
--Thunderous Leap, 132571, EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN and hitValue or 3000
--Hailstone Shield, 133004, EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN and hit value / 16 sec,,,,break shield by damaging
--Bile Spray, 136591, EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN and hit value,,,,block in
--Slam, 136559, EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN and hit value,,,,block in
--Sudden Gust, 136381, EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN and hit value,,,,block in

--shaman and add timers

--reset trigger
--start fight boolean


--local TOTEM_POISON_SPWN event = EVENT_COMBAT_EVENT, result = ACTION_RESULT_BEGIN = 133515 --poison Totem Spawn, 2.5 seconds then purge
--local TOTEM_HARPY_SPWN event = EVENT_COMBAT_EVENT, result = ACTION_RESULT_BEGIN = 133510 --harpy Totem Spawn
--local TOTEM_DRAGON_SPWN event = EVENT_COMBAT_EVENT, result = ACTION_RESULT_BEGIN = 133045 --dragon Totem Spawn
--local TOTEM_GARGYL_SPWN event = EVENT_COMBAT_EVENT, result = ACTION_RESULT_BEGIN = 133513 --gargoyle Totem
--local TOTEM_GARGYL event = EVENT_COMBAT_EVENT, result = ACTION_RESULT_BEGIN = 133546 --totem targeting player, block after 5 seconds


--Boss Health, Yandir the Butcher
--hard mode, enabled/disabled


--meteors
--meteor = {
--	[134023] = true, -- Vrol
--	[140606] = true, -- Yandir
--	[140941] = true, -- Falgravn non-HM
--	[140944] = true, -- Falgravn HM
--},

--use hitValue for timing 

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

--threshold notifications for each boss and difficulty, local because of running once at runtime
local healthNotifications = {
    ["Yandir the Butcher"] = {
        normal = {
            [95] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Focus the Sea Adder and Gryphon when they are alive", 4000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("No more adds now, Block when boss jumps", 4000)
                end
            end,
        },
        veteran = {
            [95] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Focus the Sea Adder and Gryphon when they are alive", 4000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("No more adds now, Block when boss jumps", 4000)
                end
            end,
        },
        hardMode = {
            [95] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Focus the Sea Adder and Gryphon when they are alive", 4000)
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
            [95] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Focus the adds when they spawn in", 4000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("No more adds now, block the meteors", 4000)
                end
            end,
        },
        veteran = {
            [95] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Focus the adds when they spawn in", 4000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("No more adds now, block the meteors", 4000)
                end
            end,
        },
        hardMode = {
            [95] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Focus the Bulwark when he spawns in", 4000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("No more adds now, block the meteors", 4000)
                end
            end,
        },
    },

    ["Lord Falgravn"] = {
        normal = {
            [90] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Line up between boss and Lightning on wall", 4000)
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    trialAlerts.notifyNorm("Lightning Line", 2000)
                end
            end,
            [80] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Line up between boss and Lightning on wall", 4000)
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    trialAlerts.notifyNorm("Lightning Line", 2000)
                end
            end,
            [75] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Floor is breaking in 5%", 4000)
                end
            end,
            [40] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious"and not kynesAegis.alreadyNotified then
                    kynesAegis.alreadyNotified = true
                    trialAlerts.notifyLoud("Floor is breaking in 5%", 4000)
                end
            end,
        },
        veteran = {
            [90] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Line up between boss and Lightning on wall", 4000)
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    trialAlerts.notifyNorm("Lightning Line", 2000)
                end
            end,
            [80] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Line up between boss and Lightning on wall", 4000)
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    trialAlerts.notifyNorm("Lightning Line", 2000)
                end
            end,
            [75] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Floor is breaking in 5%", 4000)
                end
            end,
            [40] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious"and not kynesAegis.alreadyNotified then
                    kynesAegis.alreadyNotified = true
                    trialAlerts.notifyLoud("Floor is breaking in 5%", 4000)
                end
            end,
        },
        hardMode = {
            [90] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Line up between boss and Lightning on wall", 4000)
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    trialAlerts.notifyNorm("Lightning Line", 2000)
                end
            end,
            [80] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Line up between boss and Lightning on wall", 4000)
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    trialAlerts.notifyNorm("Lightning Line", 2000)
                end
            end,
            [75] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Floor is breaking in 5%", 4000)
                end
            end,
            [40] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and not kynesAegis.alreadyNotified then
                    kynesAegis.alreadyNotified = true
                    trialAlerts.notifyLoud("Floor is breaking in 5%", 4000)
                end
            end,
        },
    },
}

kynesAegis.healthNotifications = trialAlerts.buildAllHealthNotifications(healthNotifications)

--handle combat returns
local function combatReport(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)

end

--handle effect returns
local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)

end

--reset this trials variables
function kynesAegis.resetLocal()
    kynesAegis.bossTracking = {}
    kynesAegis.currentMode = nil
    kynesAegis.alreadyNotified = false
end

--register events
local function registerAlerts()
    if trialAlerts.isTracking then return end
    trialAlerts.isTracking = true
    --detect bosses on arena entry or hard-mode banner changes
    EVENT_MANAGER:RegisterForEvent("kyneBossesChanged", EVENT_BOSSES_CHANGED, trialAlerts.onBossesChanged)
    --keep track of boss health events
    EVENT_MANAGER:RegisterForEvent("kyneBossCheck", EVENT_POWER_UPDATE, trialAlerts.onPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent("kyneBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    EVENT_MANAGER:AddFilterForEvent("kyneBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    --detect wipes and encounter completion after a 5-second out-of-combat delay
    EVENT_MANAGER:RegisterForEvent("kyneCombatState", EVENT_PLAYER_COMBAT_STATE, trialAlerts.onCombatStateChanged)
    --re-check wipe state if the last surviving group member dies while the local player is already dead
    EVENT_MANAGER:RegisterForEvent("kyneGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, trialAlerts.onGroupDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent("kyneGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    --register for combat notifications, based on list of tracked ids
    for abilityId in pairs(trackedCombatIds) do
        local ns = "KyneCombat_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_COMBAT_EVENT, combatReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    --register for effect notifications, based on list of tracked ids
    for abilityId in pairs(trackedEffectIds) do
        local ns = "KyneEffect_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, effectReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    trialAlerts.onBossesChanged()
end

--unregister events
local function unRegisterAlerts()
    if not trialAlerts.isTracking then return end
    EVENT_MANAGER:UnregisterForEvent("kyneBossesChanged", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("kyneBossCheck", EVENT_POWER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent("kyneCombatState", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent("kyneGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
    for abilityId in pairs(trackedCombatIds) do
        EVENT_MANAGER:UnregisterForEvent("KyneCombat_" .. abilityId, EVENT_COMBAT_EVENT)
    end

    for abilityId in pairs(trackedEffectIds) do
        EVENT_MANAGER:UnregisterForEvent("KyneEffect_" .. abilityId, EVENT_EFFECT_CHANGED)
    end
    trialAlerts.isTracking = false
end

--start tracking when entering the zone
function kynesAegis.startTracking()
    registerAlerts()
    trialAlerts.printMessage("Started tracking: Kyne's Aegis, " .. tostring(trialAlerts.zoneDifficulty or "Unknown") .. " difficulty detected")
end

--stop tracking and resets state when leaving the zone
function kynesAegis.stopTracking()
    unRegisterAlerts()
    kynesAegis.resetLocal()
    trialAlerts.resetToken = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Kyne's Aegis")
end
