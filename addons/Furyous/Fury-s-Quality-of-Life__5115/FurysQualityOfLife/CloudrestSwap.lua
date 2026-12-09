-- Fury's Quality of Life - Cloudrest bar swap (2026.12.08.11)
-- Idea from AdvancedLockWeaponSwap by andy.s and Immortalized007 (credited in the settings,
-- README and ESOUI page). Our own code.
--
-- In Cloudrest, Voltaic Overload punishes every bar swap while it lasts. When it lands you swap
-- once, to your less important bar; after that one swap, the bar swap is locked until Voltaic
-- Overload fades, so a second swap by habit can't happen.
--
-- How the lock works: the swap key asks whether the skills window is open; there it only flips
-- the bar being edited, and that flip asks ACTION_BAR_ASSIGNMENT_MANAGER:CanCycleHotbars().
-- While locked, both answer so the key does nothing. The skills window answer is only changed
-- for the few seconds of the lock and put back right after.
-- Off means off: events only inside Cloudrest with the switch on; the hook is made on first use.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "CloudrestSwap"
local CLOUDREST_ZONE = 1051
local VOLTAIC_OVERLOAD = 87346   -- the Voltaic Overload effect on you (same id Code's Combat Alerts uses)

local overload = false   -- Voltaic Overload is on you
local swapped = false    -- you swapped once since it landed
local locked = false
local hooked = false
local gameIsShowing      -- the skills window's own IsShowing while we stand in for it

local function SwapButton()
    return ZO_ActionBar1WeaponSwap
end

local function Lock()
    if locked then return end
    locked = true
    if not hooked then
        hooked = true
        -- true = the game's own check is skipped and the swap doesn't happen
        ZO_PreHook(ACTION_BAR_ASSIGNMENT_MANAGER, "CanCycleHotbars", function() return locked end)
    end
    gameIsShowing = rawget(SKILLS_FRAGMENT, "IsShowing")
    SKILLS_FRAGMENT.IsShowing = function(self)
        if locked then return true end
        local own = gameIsShowing or getmetatable(self).__index.IsShowing
        return own(self)
    end
    ZO_WeaponSwap_SetExternallyLocked(SwapButton(), true)
end

local function Unlock()
    if not locked then return end
    locked = false
    SKILLS_FRAGMENT.IsShowing = gameIsShowing   -- nil puts the class's own back
    gameIsShowing = nil
    ZO_WeaponSwap_SetExternallyLocked(SwapButton(), false)
end

local function OnSwap()
    if overload and not swapped then
        swapped = true
        Lock()
    end
end

local function Ended()
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME)
    overload, swapped = false, false
    Unlock()
end

local function OnOverload(_, changeType, _, _, _, _, endTime)
    if changeType == EFFECT_RESULT_GAINED or changeType == EFFECT_RESULT_UPDATED then
        overload = true
        if changeType == EFFECT_RESULT_GAINED then swapped = false end
        -- safety net: unlock when its time is up, even if the fade never comes (death, reload)
        local ms = endTime and endTime > 0 and math.floor((endTime - GetFrameTimeSeconds()) * 1000) + 500 or 0
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME)
        if ms > 0 then EVENT_MANAGER:RegisterForUpdate(EVENT_NAME, ms, Ended) end
    elseif changeType == EFFECT_RESULT_FADED then
        Ended()
    end
end

local function Listen(on)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_ACTIVE_WEAPON_PAIR_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_EFFECT_CHANGED)
    if on then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, OnSwap)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_EFFECT_CHANGED, OnOverload)
        EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, VOLTAIC_OVERLOAD)
        EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    else
        Ended()
    end
end

local function OnArrive()
    Listen(QOL.SV().cloudrestSwap and GetZoneId(GetUnitZoneIndex("player")) == CLOUDREST_ZONE)
end

function QOL.RefreshCloudrestSwap()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
    if QOL.SV().cloudrestSwap then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, OnArrive)
    end
    OnArrive()
end

function QOL.InitCloudrestSwap()
    if QOL.SV().cloudrestSwap then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, OnArrive)
    end
end
