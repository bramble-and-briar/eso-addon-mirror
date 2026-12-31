local addonName = "EnemyAttackChat"
local lastEventTime = {}

local recentChatLines = {}
local MAX_RECENT_LINES = 3

-- Edit these directly if you ever want to change behavior
local CONFIG = {
    showCasts = true,
    showPlayerDebuffs = true,
    showEnemyBuffs = true,
    cooldownMs = 1000,
    ignorePassiveNames = true, -- Hides indefinite effects with no duration timer
    ignoreMajorMinor = true,   -- Skips standard Major/Minor buffs & debuffs (e.g., Resolve, Breach)
}

local saved                        -- saved.hidden[lowercase name] = name
local seen, seenByKey = {}, {}     -- names met since the UI loaded, numbered for /eac

-- Adds the name to the /eac list and says whether you've hidden it.
local function IsHidden(name, kind)
    local key = string.lower(name)
    if not seenByKey[key] then
        local entry = { key = key, name = name, kind = kind }
        table.insert(seen, entry)
        seenByKey[key] = entry
    end
    return saved.hidden[key] ~= nil
end

local function PrintLine(msg)
    for _, prev in ipairs(recentChatLines) do
        if prev == msg then
            return
        end
    end

    table.insert(recentChatLines, msg)
    if #recentChatLines > MAX_RECENT_LINES then
        table.remove(recentChatLines, 1)
    end

    d(msg)
end

local function ClearRecentChatLines()
    for i = #recentChatLines, 1, -1 do
        recentChatLines[i] = nil
    end
end

local function OnCombatStateChanged(eventCode, inCombat)
    if not inCombat then
        ClearRecentChatLines()
    end
end

local function ShouldThrottle(key)
    local now = GetGameTimeMilliseconds()
    if lastEventTime[key] and (now - lastEventTime[key]) < CONFIG.cooldownMs then
        return true
    end
    lastEventTime[key] = now
    return false
end

local function IsMajorMinorEffect(rawName, formattedName)
    local candidates = { rawName, formattedName }
    for _, name in ipairs(candidates) do
        if type(name) == "string" and name ~= "" then
            local lower = string.lower(name)
            if string.find(lower, "^major%s+") or string.find(lower, "^minor%s+") then
                return true
            end
        end
    end
    return false
end

-- 1. Incoming Enemy Casts & Hits (No Damage Numbers)
local function OnCombatEvent(
    eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType,
    sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType,
    log, sourceUnitId, targetUnitId, abilityId
)
    if not CONFIG.showCasts then return end
    if isError or abilityName == "" then return end

    -- Ignore yourself, your pets, and group members (keep COMBAT_UNIT_TYPE_NONE for AoEs/NPCs)
    if sourceType == COMBAT_UNIT_TYPE_PLAYER
        or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET
        or sourceType == COMBAT_UNIT_TYPE_GROUP then
        return
    end

    local isChannel = (result == ACTION_RESULT_BEGIN_CHANNEL)
    local isCast = (result == ACTION_RESULT_BEGIN) or isChannel
    local isHitOnPlayer = (targetType == COMBAT_UNIT_TYPE_PLAYER) and (
        result == ACTION_RESULT_DAMAGE
        or result == ACTION_RESULT_CRITICAL_DAMAGE
        or result == ACTION_RESULT_BLOCKED_DAMAGE
        or result == ACTION_RESULT_DODGED
    )

    if not isCast and not isHitOnPlayer then return end

    local cleanAbility = zo_strformat("<<1>>", abilityName)
    if IsHidden(cleanAbility, "attack") then return end

    if ShouldThrottle("atk_" .. tostring(sourceUnitId) .. "_" .. tostring(abilityId)) then return end

    local cleanSource = zo_strformat("<<1>>", sourceName)
    if cleanSource == "" then cleanSource = "Unknown Enemy" end

    local verb = isChannel and "is casting" or "used"
    PrintLine(string.format("|cFF6666%s|r|cFFFFFF %s |r|cFFD700%s|r", cleanSource, verb, cleanAbility))
end

-- 2. Debuffs on You & Buffs on Your Target Enemy
local function OnEffectChanged(
    eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
    stackCount, iconName, buffType, effectType, abilityType, statusEffectType,
    unitName, unitId, abilityId, sourceType
)
    if changeType ~= EFFECT_RESULT_GAINED then return end
    if effectName == "" then return end

    local cleanEffect = zo_strformat("<<1>>", effectName)
    if CONFIG.ignoreMajorMinor and IsMajorMinorEffect(effectName, cleanEffect) then return end

    local duration = (endTime and beginTime) and (endTime - beginTime) or 0
    if CONFIG.ignorePassiveNames and duration <= 0 then return end

    -- Case A: Debuff inflicted on YOU
    if unitTag == "player" and CONFIG.showPlayerDebuffs and effectType == BUFF_EFFECT_TYPE_DEBUFF then
        if IsHidden(cleanEffect, "debuff on you") then return end
        if ShouldThrottle("pdebuff_" .. tostring(abilityId)) then return end
        PrintLine(string.format("|cFFFFFFYou are inflicted with |r|cFFD700%s|r", cleanEffect))
    end

    -- Case B: Buff granted to the ENEMY you are looking at (reticleover)
    if unitTag == "reticleover" and CONFIG.showEnemyBuffs and effectType == BUFF_EFFECT_TYPE_BUFF then
        if GetUnitReaction("reticleover") ~= UNIT_REACTION_HOSTILE then return end
        if IsHidden(cleanEffect, "enemy buff") then return end
        if ShouldThrottle("ebuff_" .. tostring(unitId) .. "_" .. tostring(abilityId)) then return end

        local enemyName = zo_strformat("<<1>>", GetUnitName("reticleover"))
        if enemyName == "" then enemyName = "Enemy" end

        PrintLine(string.format("|cFF6666%s|r|cFFFFFF gained |r|cFFD700%s|r", enemyName, cleanEffect))
    end
end

local function HiddenList()
    local list = {}
    for key, name in pairs(saved.hidden) do table.insert(list, { key = key, name = name }) end
    table.sort(list, function(a, b) return a.key < b.key end)
    return list
end

-- /eac              list the last 20 different names seen
-- /eac hide 3       hide number 3 from that list
-- /eac hidden       list what you've hidden
-- /eac show 1       unhide number 1 from the hidden list
local function OnCommand(text)
    local command, number = string.match(string.lower(text or ""), "^%s*(%a*)%s*(%d*)")
    number = tonumber(number)

    if command == "" then
        if #seen == 0 then d("Enemy Attack Chat: nothing seen yet.") end
        for i = math.max(1, #seen - 19), #seen do
            local entry = seen[i]
            d(string.format("%d. %s (%s)%s", i, entry.name, entry.kind, saved.hidden[entry.key] and " - hidden" or ""))
        end
    elseif command == "hide" and seen[number] then
        saved.hidden[seen[number].key] = seen[number].name
        d("Enemy Attack Chat: hidden " .. seen[number].name)
    elseif command == "hidden" then
        local list = HiddenList()
        if #list == 0 then d("Enemy Attack Chat: nothing is hidden.") end
        for i, entry in ipairs(list) do d(string.format("%d. %s", i, entry.name)) end
    elseif command == "show" and HiddenList()[number] then
        local entry = HiddenList()[number]
        saved.hidden[entry.key] = nil
        d("Enemy Attack Chat: showing " .. entry.name)
    else
        d("Enemy Attack Chat: /eac, /eac hide <number>, /eac hidden, /eac show <number>")
    end
end

local function OnAddOnLoaded(event, name)
    if name ~= addonName then return end
    EVENT_MANAGER:UnregisterForEvent(addonName, EVENT_ADD_ON_LOADED)

    saved = ZO_SavedVars:NewAccountWide("EnemyAttackChatSaved", 1, nil, { hidden = {} })
    SLASH_COMMANDS["/eac"] = OnCommand

    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_COMBAT_EVENT, OnCombatEvent)

    EVENT_MANAGER:RegisterForEvent(addonName .. "_PlayerEffect", EVENT_EFFECT_CHANGED, OnEffectChanged)
    EVENT_MANAGER:AddFilterForEvent(addonName .. "_PlayerEffect", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")

    EVENT_MANAGER:RegisterForEvent(addonName .. "_TargetEffect", EVENT_EFFECT_CHANGED, OnEffectChanged)
    EVENT_MANAGER:AddFilterForEvent(addonName .. "_TargetEffect", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "reticleover")

    EVENT_MANAGER:RegisterForEvent(addonName .. "_CombatState", EVENT_PLAYER_COMBAT_STATE, OnCombatStateChanged)
end

EVENT_MANAGER:RegisterForEvent(addonName, EVENT_ADD_ON_LOADED, OnAddOnLoaded)