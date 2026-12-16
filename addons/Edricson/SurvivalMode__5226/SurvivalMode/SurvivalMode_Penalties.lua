-- SurvivalMode_Penalties.lua
-- Optional gear penalties for critically depleted needs:
--   * Hunger OR thirst below the threshold -> weapons are unequipped (by default
--     again every tick, 5 s, while it stays that low; never during combat).
--   * Fatigue below the threshold          -> armor is taken off.
--
-- Each rule is edge-triggered: it fires once when the need FALLS below the
-- threshold, then re-arms only after the need has recovered to the threshold
-- or above. That way the player can put gear back on (e.g. to fight their way
-- to food) without being stripped again every tick.
--
-- Unequipping is skipped while in combat or dead (equipment changes are
-- restricted in combat) and while the backpack is full (an unequipped item
-- needs a free slot). In those cases the rule stays armed and is retried on
-- the next tick, so it takes effect as soon as the blocker is gone.
--
-- A rule is NOT triggered at login if the need is already below the
-- threshold; it has to rise to the threshold and fall again first.
--
-- UnequipItem and the EQUIP_SLOT_* constants are the standard ESO equipment
-- API; every call is wrapped in pcall so a rejected call can never break the
-- addon tick.

local RN = SurvivalMode

local Penalties = {}
RN.Penalties = Penalties

local WEAPON_SLOT_NAMES = {
    "EQUIP_SLOT_MAIN_HAND", "EQUIP_SLOT_OFF_HAND",
    "EQUIP_SLOT_BACKUP_MAIN", "EQUIP_SLOT_BACKUP_OFF",
}
local ARMOR_SLOT_NAMES = {
    "EQUIP_SLOT_HEAD", "EQUIP_SLOT_SHOULDERS", "EQUIP_SLOT_CHEST",
    "EQUIP_SLOT_HAND", "EQUIP_SLOT_WAIST", "EQUIP_SLOT_LEGS", "EQUIP_SLOT_FEET",
}

-- Resolved by global name so a constant missing from this client is skipped
-- instead of erroring.
local function ResolveSlots(names)
    local slots = {}
    for _, name in ipairs(names) do
        local slot = _G[name]
        if slot ~= nil then table.insert(slots, slot) end
    end
    return slots
end

local _armed = { weapons = nil, armor = nil }   -- nil until first tick has seen the need
local _noSpaceWarned = false

local function Say(text)
    RN.Feedback.Notify(text, { chatOnly = true })
end

-- Unequips every occupied slot in `slots`. Returns (unequippedCount, blockedBySpace).
local function UnequipSlots(slots)
    local removed, blocked, failed = 0, false, 0
    local freeSlots = GetNumBagFreeSlots(BAG_BACKPACK) or 0
    for _, slot in ipairs(slots) do
        if HasItemInSlot(BAG_WORN, slot) then
            if freeSlots <= 0 then
                blocked = true
            else
                local ok = pcall(UnequipItem, slot)
                if ok then
                    removed = removed + 1
                    freeSlots = freeSlots - 1
                else
                    failed = failed + 1   -- the game refused the call (e.g. blocked in combat)
                end
            end
        end
    end
    return removed, blocked, failed
end

local function CanChangeGearNow()
    if IsUnitInCombat("player") then return false end
    if IsUnitDead("player") then return false end
    return true
end

-- rule: "weapons" or "armor"; belowThreshold: bool; apply: function() -> removed, blocked
local function RunRule(rule, enabled, belowThreshold, apply, doneMessage)
    if not enabled then
        _armed[rule] = nil   -- re-evaluated fresh when it's switched back on
        return
    end

    if _armed[rule] == nil then
        -- First look at this need since login / enabling: only arm if it is
        -- currently fine, so we never strip the player on login.
        _armed[rule] = not belowThreshold
        return
    end

    if not belowThreshold then
        _armed[rule] = true
        _noSpaceWarned = false
        return
    end

    if not _armed[rule] then return end          -- already fired for this dip
    if not CanChangeGearNow() then return end    -- retry next tick

    local removed, blocked = apply()
    if removed > 0 then
        Say(doneMessage)
    end
    if blocked then
        if not _noSpaceWarned then
            Say("Your pack is full - there's nowhere to put your gear, so it stays on.")
            _noSpaceWarned = true
        end
        -- stay armed: retry once there's room
        if removed == 0 then return end
    end
    _armed[rule] = false
end

-- Weapons, repeating mode: for as long as hunger/thirst is below the threshold,
-- every tick (5 s) any weapon that is worn gets taken off again - so
-- re-equipping doesn't help. Equipment can't be changed during combat, so
-- nothing is attempted then; it resumes on the first tick after the fight.
local _lastWeaponMsgMs = -1e9

local function RunRepeatingWeapons(s, starving)
    if not s.penaltyUnequipWeapons or not starving then
        _noSpaceWarned = false
        return
    end
    if IsUnitDead("player") or IsUnitInCombat("player") then return end

    local removed, blocked = UnequipSlots(ResolveSlots(WEAPON_SLOT_NAMES))

    -- Don't repeat the chat line every 5 seconds while the player keeps re-equipping.
    local now = GetGameTimeMilliseconds()
    if removed > 0 and (now - _lastWeaponMsgMs) > 30000 then
        Say("Weak with hunger and thirst, you can no longer hold your weapons.")
        _lastWeaponMsgMs = now
    end
    if blocked and not _noSpaceWarned then
        Say("Your pack is full - there's nowhere to put your weapons, so they stay on.")
        _noSpaceWarned = true
    end
end

function Penalties.OnTick(sv)
    local s = sv.settings
    local threshold = s.penaltyThresholdPercent or 10

    local starving = (sv.needs.hunger < threshold) or (sv.needs.thirst < threshold)
    if s.penaltyKeepUnequipping ~= false then
        RunRepeatingWeapons(s, starving)
    else
        RunRule("weapons", s.penaltyUnequipWeapons, starving,
            function() return UnequipSlots(ResolveSlots(WEAPON_SLOT_NAMES)) end,
            "Weak with hunger and thirst, you can no longer hold your weapons.")
    end

    local exhausted = sv.needs.fatigue < threshold
    RunRule("armor", s.penaltyShedArmor, exhausted,
        function() return UnequipSlots(ResolveSlots(ARMOR_SLOT_NAMES)) end,
        "Too exhausted to bear the weight, you shed your armor.")
end
