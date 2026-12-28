-- Opt-in input guards. Native bindings call this public eligibility gate
-- BEFORE their private OnSlotDown/Up functions; never call those ourselves.
-- See ESOUI ingame/globals/bindings.xml and libraries/utility/zo_hook.lua.
local RH = RotationHelper
local Guard = {}
RH.ToggleGuard = Guard

local installed, enabled, powerEnabled, bannerEnabled, ultimateEnabled = false, false, false, false, false
local guarded, powerSlots = {}, {}
local powerActive, powerClosedAt
-- Seconds after a native close during which reopening is blocked (0.11.34: 3, was 1).
local REOPEN_LOCK = 3
Guard.REOPEN_LOCK = REOPEN_LOCK

local function now()
    return GetFrameTimeSeconds and GetFrameTimeSeconds() or GetGameTimeMilliseconds() / 1000
end

function Guard.IsSupported()
    return type(ZO_PreHook) == "function" and type(ZO_ActionBar_CanUseActionSlots) == "function"
        and type(debug) == "table" and type(debug.traceback) == "function"
end

function Guard.Reset()
    powerActive, powerClosedAt = nil, nil
end

function Guard.ObserveOverload(active, at)
    if not powerEnabled or type(active) ~= "boolean" then return end
    if powerActive == true and active == false then powerClosedAt = at or now() end
    powerActive = active
end

function Guard.ReopenDeadline()
    return powerEnabled and powerClosedAt and powerClosedAt + REOPEN_LOCK or nil
end

local function currentSkill(slot, bar)
    local skill = guarded[bar] and guarded[bar][slot]
    if not skill then return end
    local bound = GetSlotBoundId(slot, bar)
    -- Never block a different skill if a hotbar update is still pending.
    -- Scribed slots bind a grimoire ID, not the resolved ability ID stored
    -- in id/baseId. Banner therefore never matched the normal-ability test.
    local slotType = GetSlotType(slot, bar)
    if skill.craftedId then
        if slotType == ACTION_TYPE_CRAFTED_ABILITY and bound == skill.craftedId then return skill end
    elseif slotType == ACTION_TYPE_ABILITY and (bound == skill.baseId or bound == skill.id) then
        return skill
    end
end

function Guard.ShouldBlock(slot, bar, at)
    if not enabled or type(slot) ~= "number" or slot < 3 or slot > 8 or IsUnitDead("player") then return false end
    bar, at = bar or GetActiveHotbarCategory(), at or now()
    local skill = currentSkill(slot, bar)
    if not skill then return false end
    local active = IsSlotToggled(slot, bar)
    if skill.overload and skill.overloadReopenLock then
        Guard.ObserveOverload(active, at)
        return active == false and powerClosedAt ~= nil and at < powerClosedAt + REOPEN_LOCK
    end
    -- 0.11.55: an ultimate kept for its passives is not cast in combat.
    if skill.ultimateBlock then return IsUnitInCombat("player") == true end
    return skill.key == "banner" and skill.bannerCombatLock == true
        and IsUnitInCombat("player") and active == true
end

local function blockInput()
    if not enabled or IsUnitDead("player") then return false end
    local at, bar = now(), GetActiveHotbarCategory()
    local powerSlot = powerSlots[bar]
    if powerSlot and currentSkill(powerSlot, bar) then
        Guard.ObserveOverload(IsSlotToggled(powerSlot, bar), at)
    end
    -- Avoid creating a traceback for every ordinary input when no guard
    -- could apply. There is no update timer or full state scan on this path.
    local reopening = powerEnabled and powerClosedAt ~= nil and at < powerClosedAt + REOPEN_LOCK
    if not reopening and not ((bannerEnabled or ultimateEnabled) and IsUnitInCombat("player")) then return false end
    local slot = tonumber(debug.traceback():match("ACTION_BUTTON_(%d+)"))
    -- Also matches GAMEPAD_ACTION_BUTTON_N. Unknown callers and quickslots
    -- pass through, preserving other addons' existing eligibility checks.
    return Guard.ShouldBlock(slot, bar, at)
end

function Guard.Refresh()
    local hadPower = powerEnabled
    guarded, powerSlots = {}, {}
    enabled, powerEnabled, bannerEnabled, ultimateEnabled = false, false, false, false
    for _, skill in ipairs(RH.State.skills or {}) do
        if (skill.overload and skill.overloadReopenLock) or (skill.key == "banner" and skill.bannerCombatLock)
            or skill.ultimateBlock then
            guarded[skill.bar] = guarded[skill.bar] or {}
            guarded[skill.bar][skill.slot] = skill
            enabled = true
            if skill.overload then powerEnabled = true; powerSlots[skill.bar] = skill.slot
            elseif skill.ultimateBlock then ultimateEnabled = true
            else bannerEnabled = true end
        end
    end
    if not powerEnabled or not hadPower then Guard.Reset() end
    if powerEnabled then
        local bar = GetActiveHotbarCategory()
        local slot = powerSlots[bar]
        if slot and currentSkill(slot, bar) then Guard.ObserveOverload(IsSlotToggled(slot, bar), now()) end
    end
    if enabled and not installed and Guard.IsSupported() then
        installed = ZO_PreHook("ZO_ActionBar_CanUseActionSlots", blockInput) ~= nil
    end
end
