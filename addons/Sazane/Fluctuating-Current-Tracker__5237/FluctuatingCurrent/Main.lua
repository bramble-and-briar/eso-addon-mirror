-- Main.lua
-- Starts the addon, listens to the game, and runs the practice mode.

local FC = FluctuatingCurrent
local EM = EVENT_MANAGER

-- The game's own names for these are missing from its documentation,
-- so the plain numbers are here as a backup.
local GAINED = ACTION_RESULT_EFFECT_GAINED_DURATION or 2245
local FADED  = ACTION_RESULT_EFFECT_FADED or 2250

local inTrial = false
local idleSince = nil
local names = {} -- unit id -> account name. Combat events only give us the id.

------------------------------------------------------------
-- Listening to the game. The same debuff is watched in two ways,
-- because some debuffs only show up in one of them.
------------------------------------------------------------
local function Report(abilityId, gained, name, length)
    if not name or name == "" then return end
    if FC.practice then FC.StopPractice() end
    if abilityId == FC.CURRENT_ID then
        if gained then FC.CurrentGained(name, length) else FC.CurrentLost(name) end
    else
        if gained then FC.LockGained(name, length) else FC.LockLost(name) end
    end
end

-- Way 1: effects on group members.
local function OnEffectChanged(_, change, _, _, unitTag, beginTime, endTime, _, _, _, _, _, _, _, _, abilityId)
    local name = GetUnitDisplayName(unitTag)
    if change == EFFECT_RESULT_FADED then
        Report(abilityId, false, name)
    elseif change == EFFECT_RESULT_GAINED then
        Report(abilityId, true, name, endTime > beginTime and endTime - FC.Now() or 0)
    end
end

-- Way 2: combat events.
local function OnCombatEvent(_, result, _, _, _, _, _, _, _, targetType, hitValue, _, _, _, _, targetId, abilityId)
    if result ~= GAINED and result ~= FADED then return end
    local name = names[targetId]
    if targetType == COMBAT_UNIT_TYPE_PLAYER then
        name = GetUnitDisplayName("player")
    end
    Report(abilityId, result == GAINED, name, hitValue / 1000)
end

-- Learns which unit id belongs to which group member.
local function OnAnyGroupEffect(_, _, _, _, unitTag, _, _, _, _, _, _, _, _, _, unitId)
    names[unitId] = GetUnitDisplayName(unitTag)
end

local function Listen()
    for _, id in ipairs({ FC.CURRENT_ID, FC.OVERLOADED_ID }) do
        local effect, combat = FC.name .. "Effect" .. id, FC.name .. "Combat" .. id
        EM:RegisterForEvent(effect, EVENT_EFFECT_CHANGED, OnEffectChanged)
        EM:AddFilterForEvent(effect, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, id)
        EM:AddFilterForEvent(effect, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
        EM:RegisterForEvent(combat, EVENT_COMBAT_EVENT, OnCombatEvent)
        EM:AddFilterForEvent(combat, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, id)
    end
    EM:RegisterForEvent(FC.name .. "Ids", EVENT_EFFECT_CHANGED, OnAnyGroupEffect)
    EM:AddFilterForEvent(FC.name .. "Ids", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
end

local function StopListening()
    for _, id in ipairs({ FC.CURRENT_ID, FC.OVERLOADED_ID }) do
        EM:UnregisterForEvent(FC.name .. "Effect" .. id, EVENT_EFFECT_CHANGED)
        EM:UnregisterForEvent(FC.name .. "Combat" .. id, EVENT_COMBAT_EVENT)
    end
    EM:UnregisterForEvent(FC.name .. "Ids", EVENT_EFFECT_CHANGED)
end

------------------------------------------------------------
-- Knowing when the fight starts and ends
------------------------------------------------------------
local function IsXoryn()
    local boss = string.lower(GetUnitName("boss1"))
    return string.find(boss, "xoryn", 1, true) ~= nil
        or string.find(boss, "ゾリン", 1, true) ~= nil -- Japanese client
end

local function OnCombatState(_, inCombat)
    if not inCombat or not inTrial or not IsXoryn() or FC.state.windowStart then return end
    local health, maxHealth = GetUnitPower("boss1", COMBAT_MECHANIC_FLAGS_HEALTH)
    if maxHealth > 0 and health / maxHealth > 0.95 then
        FC.Reset()
        FC.state.nextCast = FC.Now() + FC.FIRST_CAST
    end
end

-- A wipe or a kill: nobody has been in combat for 4 seconds.
local function CheckFightOver(now)
    local s = FC.state
    if not s.windowStart and not s.nextCast then return end
    local fighting = IsUnitInCombat("boss1")
    for _, tag in pairs(FC.units) do
        fighting = fighting or IsUnitInCombat(tag)
    end
    if fighting then
        idleSince = nil
    else
        idleSince = idleSince or now
        if now - idleSince > 4 then
            idleSince = nil
            FC.Reset()
        end
    end
end

------------------------------------------------------------
-- Practice mode
------------------------------------------------------------
function FC.StartPractice()
    local order = FC.GetOrder()
    if #order < 2 then
        order = { "@Healer", GetUnitDisplayName("player"), "@Archer", "@Mage", "@Templar",
            "@Warden", "@Nightblade", "@Arcanist", "@Sorcerer" }
    end
    FC.Reset()
    FC.practice = { order = order, stopAt = FC.Now() + 90 }
    FC.state.nextCast = FC.Now() + 6
    SCENE_MANAGER:ShowBaseScene() -- close the settings menu so you can see it
end

function FC.StopPractice()
    FC.practice = nil
    FC.Reset()
end

-- Plays the part of the game: casts the current, and makes people swap.
local function RunPractice(now)
    local s = FC.state
    if now >= FC.practice.stopAt then
        FC.StopPractice()
    elseif not s.holder then
        if now >= s.nextCast then
            local name = FC.NextUp()
            if name then FC.CurrentGained(name, FC.HM_LENGTH) end
        end
    elseif now >= s.windowEnd then
        local name = s.holderName
        FC.LockGained(name, FC.OVERLOADED_TIME)
        FC.CurrentLost(name)
    elseif FC.NeedsSwap() and now - s.heldSince >= FC.sv.swapAfter + 0.8 then
        local name = FC.NextUp()
        if name then
            local old = s.holderName
            FC.LockGained(old, FC.OVERLOADED_TIME)
            FC.CurrentGained(name, s.windowEnd - now)
        end
    end
end

------------------------------------------------------------
-- Ten times a second
------------------------------------------------------------
local function Update()
    -- Nothing to do outside the trial, so stop here and cost nothing.
    if not inTrial and not FC.practice and not FC.moving then
        FC.UpdateDisplay(false)
        return
    end
    local now = FC.Now()
    FC.RefreshUnits()
    if FC.practice then
        RunPractice(now)
    else
        CheckFightOver(now)
    end
    FC.Expire()
    local fight = inTrial and (IsXoryn() or FC.state.windowStart ~= nil)
    FC.UpdateDisplay(fight or FC.practice ~= nil)
end

------------------------------------------------------------
-- Start-up
------------------------------------------------------------
local function OnPlayerActivated()
    local nowInTrial = GetZoneId(GetUnitZoneIndex("player")) == FC.ZONE_ID
    names = {}
    if nowInTrial ~= inTrial then
        inTrial = nowInTrial
        if FC.practice then FC.practice = nil end
        FC.Reset()
        if inTrial then Listen() else StopListening() end
    end
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= FC.name then return end
    EM:UnregisterForEvent(FC.name, EVENT_ADD_ON_LOADED)

    -- Settings are kept separately for each server (NA, EU, PTS), because the
    -- swap order is made of people from that server.
    local world = GetWorldName()
    local saved = FluctuatingCurrentSavedVars
    if saved and saved["Default"] and not saved[world] then
        -- Versions before 1.0.2 shared one set of settings. Start from a copy of it.
        saved[world] = ZO_DeepTableCopy(saved["Default"])
    end
    FC.sv = ZO_SavedVars:NewAccountWide("FluctuatingCurrentSavedVars", 1, nil, FC.defaults, world)
    FC.CreateDisplay()
    FC.CreateSettings()

    EM:RegisterForEvent(FC.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EM:RegisterForEvent(FC.name, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    EM:RegisterForEvent(FC.name, EVENT_CHAT_MESSAGE_CHANNEL, FC.OnChatMessage)
    EM:RegisterForUpdate(FC.name .. "Update", 100, Update)
end

EM:RegisterForEvent(FC.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
