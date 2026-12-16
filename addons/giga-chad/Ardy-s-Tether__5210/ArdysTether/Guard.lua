ArdysTether = ArdysTether or {}
local AT = ArdysTether

-- Guard effect IDs (all ranks and morphs)
local GUARD_EFFECTS = { 61511, 61529, 61536, 63323, 63329, 63335, 63341, 63346, 63351 }
local IS_GUARD = {}
for _, id in ipairs(GUARD_EFFECTS) do IS_GUARD[id] = true end

-- Combat results for an effect starting / ending (numbers kept as a fallback in case
-- the named constants are ever missing from the game's API)
local RESULT_GAINED          = ACTION_RESULT_EFFECT_GAINED or 2240
local RESULT_GAINED_DURATION = ACTION_RESULT_EFFECT_GAINED_DURATION or 2245
local RESULT_FADED           = ACTION_RESULT_EFFECT_FADED or 2250

local OUT_OF_RANGE_CM  = 1400 -- ending this close to Guard's 15 m limit counts as "out of range"
local CHECK_EVERY_MS   = 200
local MISSING_CHECKS   = 2    -- Guard effect gone for this many checks in a row = ended
-- Last resort only, for when the Guard effect can't be seen at all: the game keeps Guard
-- a little past 15 m, so only give up well beyond it.
local FALLBACK_RANGE_CM = 1650
local FALLBACK_RANGE_MS = 500

AT.guardPartner = nil      -- unit tag of whoever you're linked to by Guard
AT.guardDistanceCm = nil   -- last measured distance to them (kept up to date by the drawing loop)

local ME = COMBAT_UNIT_TYPE_PLAYER
local guardSeen, missingCount, beyondSince, lastCheckMs = false, 0, nil, 0

local function Debug(text)
    if AT.debug then AT.Print("|c999999[debug]|r " .. text) end
end

-- Given a Guard event, work out the other person if you're one end of it
local function PartnerFromEvent(sourceName, sourceType, targetName, targetType)
    if sourceType == ME then
        if targetType == COMBAT_UNIT_TYPE_PLAYER_COMPANION then
            return "companion"
        end
        return AT.roster.byCharacter[targetName]
    end
    if targetType == ME then
        return AT.roster.byCharacter[sourceName]
    end
    return nil
end

-- Does this fade event end the Guard we're currently showing?
local function EndsMyGuard(sourceName, sourceType, targetName, targetType)
    local partner = AT.guardPartner
    if sourceType == ME or targetType == ME then
        -- If it names someone, it has to be our current partner. This stops the old Guard
        -- fading from wiping the new one when you move Guard straight to another player.
        local named = PartnerFromEvent(sourceName, sourceType, targetName, targetType)
        return named == nil or named == partner
    end
    local byCharacter = AT.roster.byCharacter
    if byCharacter[sourceName] == partner or byCharacter[targetName] == partner then return true end
    -- Some fade events arrive without names; play it safe and end the tether
    return (sourceName == nil or sourceName == "") and (targetName == nil or targetName == "")
end

local function HasGuardEffect(unitTag)
    if not unitTag or not DoesUnitExist(unitTag) then return false end
    for i = 1, GetNumBuffs(unitTag) do
        local abilityId = select(11, GetUnitBuffInfo(unitTag, i))
        if IS_GUARD[abilityId] then return true end
    end
    return false
end

-- hexColour: "FF0800" etc.
local function ShowAlert(text, hexColour)
    local params = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_SMALL_TEXT, SOUNDS.NONE)
    params:SetText("|c" .. (hexColour or "FF0800") .. text .. "|r") -- default: same red as the author name
    params:SetCSAType(CENTER_SCREEN_ANNOUNCE_TYPE_DISPLAY_ANNOUNCEMENT)
    CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(params)
end

local function AlertsAllowed()
    return AT.sv.guard.enabled and AT.sv.guard.alert and not AT.IsStoodDown()
end

-- withAlert: show "Guard Broken" / "Guard Out of Range" (not for loading screens, dying, etc.)
function AT.EndGuard(withAlert, reason)
    if not AT.guardPartner then return end
    local distance = AT.guardDistanceCm
    AT.guardPartner = nil
    AT.guardDistanceCm = nil
    guardSeen, missingCount, beyondSince = false, 0, nil
    AT.RefreshLoop()
    Debug(string.format("Guard ended (%s), last distance %s", reason or "?",
        distance and string.format("%.1f m", distance / 100) or "unknown"))

    if withAlert == true and AlertsAllowed() then
        if distance and distance >= OUT_OF_RANGE_CM then
            ShowAlert("Guard Out of Range")
        else
            ShowAlert("Guard Broken")
        end
    end
end

-- iCastIt: true when you Guarded them, false when they Guarded you
local function StartGuard(partner, iCastIt, how)
    AT.guardPartner = partner
    AT.guardDistanceCm = nil
    guardSeen, missingCount, beyondSince, lastCheckMs = false, 0, nil, 0
    AT.RefreshLoop()
    Debug(string.format("Guard started with %s (%s, %s)", partner, iCastIt and "you cast it" or "cast on you", how))
    if AlertsAllowed() then
        ShowAlert(iCastIt and "Guard Initiated" or "Guard Received", "00FF00") -- always green
    end
end

-- Called by the drawing loop every frame while a Guard is up: backup checks that end the
-- tether even if the game never reports the Guard fading.
function AT.CheckGuardStillUp(nowMs)
    if not AT.guardPartner or nowMs - lastCheckMs < CHECK_EVERY_MS then return end
    lastCheckMs = nowMs

    -- 1) Is the Guard effect still on you or your partner? If we can see it, trust it.
    if HasGuardEffect("player") or HasGuardEffect(AT.guardPartner) then
        if not guardSeen then Debug("Guard effect found on you or your partner") end
        guardSeen, missingCount, beyondSince = true, 0, nil
        return
    end
    if guardSeen then
        missingCount = missingCount + 1
        if missingCount >= MISSING_CHECKS then
            AT.EndGuard(true, "effect gone")
        end
        return
    end

    -- 2) Last resort, only when the Guard effect has never been visible: way past range
    local distance = AT.guardDistanceCm
    if distance and distance > FALLBACK_RANGE_CM then
        beyondSince = beyondSince or nowMs
        if nowMs - beyondSince >= FALLBACK_RANGE_MS then
            AT.EndGuard(true, "far beyond range")
        end
    else
        beyondSince = nil
    end
end

local function OnGuardGained(_, result, _, _, _, _, sourceName, sourceType, targetName, targetType, _, _, _, _, _, _, abilityId)
    Debug(string.format("gained id=%s result=%s src=%s(%s) tgt=%s(%s)", tostring(abilityId), tostring(result),
        tostring(sourceName), tostring(sourceType), tostring(targetName), tostring(targetType)))
    if not AT.sv.guard.enabled then return end
    local partner = PartnerFromEvent(sourceName, sourceType, targetName, targetType)
    if partner and partner ~= AT.guardPartner then
        StartGuard(partner, sourceType == ME, "combat event")
    end
end

local function OnGuardFaded(_, result, _, _, _, _, sourceName, sourceType, targetName, targetType, _, _, _, _, _, _, abilityId)
    Debug(string.format("faded id=%s result=%s src=%s(%s) tgt=%s(%s)", tostring(abilityId), tostring(result),
        tostring(sourceName), tostring(sourceType), tostring(targetName), tostring(targetType)))
    if AT.guardPartner and EndsMyGuard(sourceName, sourceType, targetName, targetType) then
        AT.EndGuard(true, "fade event")
    end
end

local function EndGuardQuietly()
    AT.EndGuard(false, "zone/death/port")
end

function AT.InitGuard()
    -- The game only calls us for these Guard effects starting or ending
    local function Listen(effectId, result, label, handler)
        local name = AT.NAME .. "Guard" .. label .. effectId
        EVENT_MANAGER:RegisterForEvent(name, EVENT_COMBAT_EVENT, handler)
        EVENT_MANAGER:AddFilterForEvent(name, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, effectId)
        EVENT_MANAGER:AddFilterForEvent(name, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result)
    end
    for _, effectId in ipairs(GUARD_EFFECTS) do
        Listen(effectId, RESULT_GAINED, "Gained", OnGuardGained)
        Listen(effectId, RESULT_GAINED_DURATION, "GainedDur", OnGuardGained)
        Listen(effectId, RESULT_FADED, "Faded", OnGuardFaded)
    end

    -- Guard never survives a loading screen, a port or dying (no alert for these)
    local resetName = AT.NAME .. "GuardReset"
    EVENT_MANAGER:RegisterForEvent(resetName, EVENT_PLAYER_ACTIVATED, EndGuardQuietly)
    EVENT_MANAGER:RegisterForEvent(resetName, EVENT_PLAYER_DEAD, EndGuardQuietly)
    EVENT_MANAGER:RegisterForEvent(resetName, EVENT_PLAYER_TELEPORTED_LOCALLY, EndGuardQuietly)
end
