-- Fury's Quality of Life - Werewolf: four helpers for the time in wolf form. Hold to confirm Pounce, hold to turn back,
-- keep the feeding prompt away in a fight, and the Feeding Frenzy synergy first. Nothing runs in human form.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "Werewolf"
local HIT_NORMAL, HIT_CRITICAL = EVENT_NAME .. "Hit", EVENT_NAME .. "Crit"

local HOLD_MS = 500          -- this long on the key = you mean it
local LOOK_MS = 250
local FIRST = 4              -- a synergy priority high enough to come first

-- Skill -> its switch: Pounce and its morphs, then the three ultimates that turn you back. Carnage and Rampage, which
-- take their place for a while, have ids of their own and are never held.
local HELD = { [32632] = "wolfPounce", [39104] = "wolfPounce", [39105] = "wolfPounce",
    [32455] = "wolfBack", [39075] = "wolfBack", [39076] = "wolfBack" }
local FEEDING_ICON = "/esoui/art/icons/ability_werewolf_007.dds"
local FRENZY = 58775

-- Hold to confirm
local holding = false        -- one of the two switches is on and you are a werewolf
local holdHooked = false
local armed = {}             -- slot -> when its key went down

-- The skill on a key needs holding now: its switch is on, and no other skill has taken its place.
local function NeedsHold(slot)
    local skill = GetSlotBoundId(slot)
    local field = HELD[skill]
    return field and QOL.SV()[field] and HELD[GetEffectiveAbilityIdForAbilityOnHotbar(skill, GetActiveHotbarCategory())]
end

local function OnKeyDown(slot)
    if holding and NeedsHold(slot) then armed[slot] = GetGameTimeMilliseconds() end
end

local function OnKeyUp(slot) armed[slot] = nil end

-- The game asks this for every key of the bar as you let go, and does not say which key: the call's own trail does.
-- True = the press is dropped.
local function OnUse()
    if not next(armed) then return false end
    local trail = debug.traceback()
    if string.find(trail, "GAMEPAD_ACTION_BUTTON_", 1, true) then return false end
    local slot = tonumber(string.match(trail, "ACTION_BUTTON_(%d)"))
    local since = slot and armed[slot]
    if not since or GetGameTimeMilliseconds() - since > HOLD_MS then return false end
    ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK,
        zo_strformat(SI_FURYSQUALITYOFLIFE_WOLF_HOLD_LINE, GetAbilityName(GetSlotBoundId(slot))))
    ZO_ActionBar_OnActionButtonUp(slot)
    return true
end

local function Hold(on)
    holding = on
    ZO_ClearTable(armed)
    if holdHooked or not on then return end
    holdHooked = true
    ZO_PreHook("ZO_ActionBar_OnActionButtonDown", OnKeyDown)
    ZO_PreHook("ZO_ActionBar_OnActionButtonUp", OnKeyUp)
    ZO_PreHook("ZO_ActionBar_CanUseActionSlots", OnUse)
end

-- The feeding prompt
local hiding = false         -- the switch is on and you are a werewolf
local promptHooked = false
local lastHit                -- nil = none yet

local function InTheFight()
    return hiding and lastHit and IsUnitInCombat("player")
        and GetGameTimeMilliseconds() - lastHit < QOL.SV().wolfHungerWait * 1000
end

local function FeedingOffered()
    local offered, _, icon = GetCurrentSynergyInfo()
    return offered and icon ~= nil and zo_strlower(icon) == FEEDING_ICON
end

-- The game looks at the synergy on offer again, and shows or hides its prompt.
local function LookAgain()
    if InTheFight() then return end
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME)
    SYNERGY:OnSynergyAbilityChanged()
end

local function OnPrompt()
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME)
    if not InTheFight() or not FeedingOffered() then return false end
    SHARED_INFORMATION_AREA:SetHidden(SYNERGY, true)
    EVENT_MANAGER:RegisterForUpdate(EVENT_NAME, LOOK_MS, LookAgain)
    return true
end

local function OnHit(_, _, _, _, _, _, _, _, _, targetType)
    if targetType == COMBAT_UNIT_TYPE_PLAYER then return end
    local wasQuiet = not InTheFight()
    lastHit = GetGameTimeMilliseconds()
    if wasQuiet and FeedingOffered() then SYNERGY:OnSynergyAbilityChanged() end
end

local function ListenForHits(name, result)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_COMBAT_EVENT, OnHit)
    EVENT_MANAGER:AddFilterForEvent(name, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
end

local function HidePrompt(on)
    if hiding == on then return end
    hiding = on
    if not on then
        EVENT_MANAGER:UnregisterForEvent(HIT_NORMAL, EVENT_COMBAT_EVENT)
        EVENT_MANAGER:UnregisterForEvent(HIT_CRITICAL, EVENT_COMBAT_EVENT)
        return LookAgain()
    end
    if not promptHooked then
        promptHooked = true
        ZO_PreHook(SYNERGY, "OnSynergyAbilityChanged", OnPrompt)
    end
    ListenForHits(HIT_NORMAL, ACTION_RESULT_DAMAGE)
    ListenForHits(HIT_CRITICAL, ACTION_RESULT_CRITICAL_DAMAGE)
end

-- Feeding Frenzy first
local isFirst = false

local function FrenzyFirst(on)
    if on then SetSynergyPriorityOverride(FRENZY, FIRST)
    elseif isFirst then ClearSynergyPriorityOverride(FRENZY) end
    isFirst = on
end

-- On while a switch is on and you are a werewolf
local function OnForm()
    local sv, wolf = QOL.SV(), IsPlayerInWerewolfForm()
    Hold(wolf and (sv.wolfPounce or sv.wolfBack))
    HidePrompt(wolf and sv.wolfHunger)
    FrenzyFirst(wolf and sv.wolfFrenzy)
end

local function AnyOn()
    local sv = QOL.SV()
    return sv.wolfPounce or sv.wolfBack or sv.wolfHunger or sv.wolfFrenzy
end

function QOL.RefreshWerewolf()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_WEREWOLF_STATE_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
    if AnyOn() then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_WEREWOLF_STATE_CHANGED, OnForm)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, OnForm)
    end
    OnForm()
end

function QOL.InitWerewolf()
    if AnyOn() then QOL.RefreshWerewolf() end
end
