--TODO: add mechanics and trial lead health based
--track last shrapnel after 25% using timer
--countdown for the ritual, ansuul fight, when detect mini boss health portal was takem ? end countdown, maybe track attunement
--track phobia in hard mode after 20% with timer

sanitysEdge = sanitysEdge or {}
trialAlerts = trialAlerts or {}

sanitysEdge.bossTracking = {}
sanitysEdge.currentMode = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health values for each boss and difficulty
sanitysEdge.bossHealth = {
    ["Exarchanic Yaseyla"] = {
        normal = 21812840,
        veteran = 65201356,
        hardMode = 97802032,
    },
    ["Archwizard Twelvane"] = {
        normal = 5112387,
        veteran = 17464648,
        hardMode = 34929296,
    },
    ["Chimera"] = {
        normal = 6359630,
        veteran = 46572396,
        hardMode = 93144792,
    },
    ["Ansuul the Tormentor"] = {
        normal = 40899072,
        veteran = 69858576,
        hardMode = 160674720,
    },
}

--helper functions for alerts
local function notifyWamasu()
    if trialAlerts.savedVariables.roleType == "dd" then
        trialAlerts.notify("Kill the Wamasu and Interrupt archers", "Wamasu and Archers")
    end
end
local function notifyPortals()
    if trialAlerts.savedVariables.roleType == "dd" then
        trialAlerts.notify("Enter Portals and Kill Ghosts", "Portals")
    end
end
local function notifyWamasuAndFrost()
    local role = trialAlerts.savedVariables.roleType
    if role == "dd" then
        trialAlerts.notify("Kill the Wamasu and Interrupt archers", "Wamasu and Archers")
    elseif role == "healer" then
        trialAlerts.notify("Double Frost Bombs for rest of fight", "Double Frost Bombs started")
    end
end
local function notifyShrapnel()
    local role = trialAlerts.savedVariables.roleType
    if role == "dd" then
        trialAlerts.notify("Shrapnel, Stack up for healers", "Shrapnel")
    elseif role == "healer" then
        trialAlerts.notify("Shrapnel, Heal the group", "Shrapnel Heal Check")
    end
end
local function notifyManicPhobia()
    local role = trialAlerts.savedVariables.roleType
    if role == "tank" then
        trialAlerts.notify("Swap taunt on Main Boss", "Manic Phobia")
    elseif role == "dd" then
        trialAlerts.notify("Kill the red manifestation add", "Manic Phobia")
    end
end
local function notifyRitual()
    trialAlerts.notify("Get to the edge", "The Ritual")
end
local function notifyAnsuulSplit()
	local role = trialAlerts.savedVariables.roleType
    if role == "tank" then
        trialAlerts.notify("Ansuul Split and Phobia", "Ansuul Split")
    elseif role == "dd" then
        trialAlerts.notify("Gold Health Bar means move to next boss", "Ansuul Split")
    end
end
local function notifyAnsuulSplitHM()
    local role = trialAlerts.savedVariables.roleType
    if role == "tank" then
        trialAlerts.notify("Ansuul Split and Phobia", "Ansuul Split and Phobia")
    elseif role == "dd" then
        trialAlerts.notify("Gold Health Bar means move to next boss", "Ansuul Split")
    end
end

--threshold notifications for each boss and difficulty, local because of running once at runtime
local healthNotifications = {
    ["Exarchanic Yaseyla"] = {
        normal = {
            [91] = notifyWamasu,
            [71] = notifyWamasu,
            [61] = notifyPortals,
            [51] = notifyWamasuAndFrost,
            [36] = notifyPortals,
            [31] = notifyWamasu,
            [21] = notifyWamasu,
            [11] = notifyWamasu,
        },
        veteran = {
            [91] = notifyWamasu,
            [71] = notifyWamasu,
            [61] = notifyPortals,
            [51] = notifyWamasuAndFrost,
            [36] = notifyPortals,
            [31] = notifyWamasu,
            [21] = notifyWamasu,
            [11] = notifyWamasu,
        },
        hardMode = {
            [91] = notifyWamasu,
            [81] = notifyShrapnel,
            [71] = notifyWamasu,
            [61] = notifyPortals,
            [59] = notifyWamasu,
            [56] = notifyShrapnel,
            [51] = notifyWamasuAndFrost,
            [36] = notifyPortals,
            [34] = notifyWamasu,
            [31] = notifyWamasu,
            [26] = notifyShrapnel,
            [21] = notifyWamasu,
            [11] = notifyWamasu,
        },
    },

    ["Ansuul the Tormentor"] = {
        normal = {
            [91] = notifyManicPhobia,
            [81] = notifyRitual,
            [71] = notifyManicPhobia,
            [61] = notifyRitual,
            [51] = notifyManicPhobia,
            [41] = notifyRitual,
            [31] = notifyManicPhobia,
            [21] = notifyAnsuulSplit,
        },
        veteran = {
            [91] = notifyManicPhobia,
            [81] = notifyRitual,
            [71] = notifyManicPhobia,
            [61] = notifyRitual,
            [51] = notifyManicPhobia,
            [41] = notifyRitual,
            [31] = notifyManicPhobia,
            [21] = notifyAnsuulSplit,
        },
        hardMode = {
            [91] = notifyManicPhobia,
            [81] = notifyRitual,
            [71] = notifyManicPhobia,
            [61] = notifyRitual,
            [51] = notifyManicPhobia,
            [41] = notifyRitual,
            [31] = notifyManicPhobia,
            [21] = notifyAnsuulSplitHM,
        },
    },
}

sanitysEdge.healthNotifications = trialAlerts.buildAllHealthNotifications(healthNotifications)

--handle combat returns
local function combatReport(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)

end

--handle effect returns
local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)

end

--reset this trials variables
function sanitysEdge.resetLocal()
    sanitysEdge.bossTracking = {}
    sanitysEdge.currentMode = nil
end

--register events
local function registerAlerts()
    if trialAlerts.isTracking then return end
    trialAlerts.isTracking = true
    --detect bosses on arena entry or hard-mode banner changes
    EVENT_MANAGER:RegisterForEvent("sanityBossesChanged", EVENT_BOSSES_CHANGED, trialAlerts.onBossesChanged)
    --keep track of boss health events
    EVENT_MANAGER:RegisterForEvent("sanityBossCheck", EVENT_POWER_UPDATE, trialAlerts.onPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent("sanityBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    EVENT_MANAGER:AddFilterForEvent("sanityBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    --detect wipes and encounter completion after a 5-second out-of-combat delay
    EVENT_MANAGER:RegisterForEvent("sanityCombatState", EVENT_PLAYER_COMBAT_STATE, trialAlerts.onCombatStateChanged)
    --re-check wipe state if the last surviving group member dies while the local player is already dead
    EVENT_MANAGER:RegisterForEvent("sanityGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, trialAlerts.onGroupDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent("sanityGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    --register for combat notifications, based on list of tracked ids
    for abilityId in pairs(trackedCombatIds) do
        local ns = "sanityCombat_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_COMBAT_EVENT, combatReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    --register for effect notifications, based on list of tracked ids
    for abilityId in pairs(trackedEffectIds) do
        local ns = "sanityEffect_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, effectReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    trialAlerts.onBossesChanged()
end

--unregister events
local function unRegisterAlerts()
    if not trialAlerts.isTracking then return end
    EVENT_MANAGER:UnregisterForEvent("sanityBossesChanged", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("sanityBossCheck", EVENT_POWER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent("sanityCombatState", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent("sanityGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
    for abilityId in pairs(trackedCombatIds) do
        EVENT_MANAGER:UnregisterForEvent("sanityCombat_" .. abilityId, EVENT_COMBAT_EVENT)
    end

    for abilityId in pairs(trackedEffectIds) do
        EVENT_MANAGER:UnregisterForEvent("sanityEffect_" .. abilityId, EVENT_EFFECT_CHANGED)
    end
    trialAlerts.isTracking = false
end

--start tracking when entering the zone
function sanitysEdge.startTracking()
    registerAlerts()
    trialAlerts.printMessage("Started tracking: Sanity's Edge, " .. tostring(trialAlerts.zoneDifficulty or "Unknown") .. " difficulty detected")
end

--stop tracking and resets state when leaving the zone
function sanitysEdge.stopTracking()
    unRegisterAlerts()
    sanitysEdge.resetLocal()
    trialAlerts.resetToken = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Sanity's Edge")
end
