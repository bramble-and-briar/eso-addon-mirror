-- Alternating Equip
-- The game's default equip (double-click, E, or right-click > Equip) calls
-- RequestEquipItem without naming a slot, so a new ring or one-handed weapon
-- keeps replacing slot 1. This fills in the slot: an empty one first, and
-- once both are full it alternates 1, 2, 1, 2, ...
-- Weapons go to the other bar when the active bar is full and the other is empty.

local ADDON_NAME = "AlternatingEquip"

-- Which slot (1 or 2) gets the next item, tracked per character/companion
-- and per slot pair. nil means "start fresh".
local nextSlot = {}

-- Slots we have just sent an item to, before the game reports it as worn.
-- Without this, a fast second double-click would still see the slot as empty.
local pending = {}
local PENDING_MS = 2000

local function IsPending(wornBag, slot)
    local sentAt = pending[wornBag .. ":" .. slot]
    return sentAt ~= nil and GetGameTimeMilliseconds() - sentAt < PENDING_MS
end

local function IsFilled(wornBag, slot)
    return IsPending(wornBag, slot) or GetItemEquipType(wornBag, slot) ~= EQUIP_TYPE_INVALID
end

local FRONT = { "front", EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND }
local BACK = { "back", EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF }

-- Returns which slot to use, or nil to leave the choice to the game.
local function Pick(wornBag, key, first, second, alternate)
    local number
    if not IsFilled(wornBag, first) then
        number = 1
    elseif not IsFilled(wornBag, second) then
        number = 2
    elseif alternate then
        number = nextSlot[wornBag .. key] or 1
    else
        return nil
    end
    nextSlot[wornBag .. key] = 3 - number
    return number == 1 and first or second
end

local function IsTwoHanded(wornBag, slot)
    return not IsPending(wornBag, slot) and GetItemEquipType(wornBag, slot) == EQUIP_TYPE_TWO_HAND
end

local function ChooseWeaponSlot(equipType, wornBag)
    -- Companions only have one weapon bar.
    local active, other = FRONT, BACK
    if wornBag == BAG_WORN and GetActiveWeaponPairInfo() == ACTIVE_WEAPON_PAIR_BACKUP then
        active, other = BACK, FRONT
    end
    local hasOtherBar = wornBag == BAG_WORN

    local activeFull
    if equipType == EQUIP_TYPE_TWO_HAND then
        activeFull = IsFilled(wornBag, active[2])
    else
        activeFull = IsTwoHanded(wornBag, active[2])
            or (IsFilled(wornBag, active[2]) and IsFilled(wornBag, active[3]))
    end

    -- Active bar is full and the other bar is empty: send it there.
    if activeFull and hasOtherBar and not IsFilled(wornBag, other[2]) then
        nextSlot[wornBag .. other[1]] = 2
        return other[2]
    end

    -- Two-handers always go to the main hand of the active bar.
    if equipType == EQUIP_TYPE_TWO_HAND then return nil end

    -- One-hander, other bar half filled with a one-hander: fill its off hand.
    if activeFull and hasOtherBar and not IsTwoHanded(wornBag, other[2])
        and not IsFilled(wornBag, other[3]) then
        nextSlot[wornBag .. other[1]] = 1
        return other[3]
    end

    -- A two-handed weapon has to be replaced in the main hand.
    if IsTwoHanded(wornBag, active[2]) then
        nextSlot[wornBag .. active[1]] = 2
        return active[2]
    end

    return Pick(wornBag, active[1], active[2], active[3], true)
end

local function ChooseSlot(bagId, slotIndex, wornBag)
    local equipType = GetItemEquipType(bagId, slotIndex)
    local slot
    if equipType == EQUIP_TYPE_RING then
        slot = Pick(wornBag, "ring", EQUIP_SLOT_RING1, EQUIP_SLOT_RING2, true)
    elseif equipType == EQUIP_TYPE_ONE_HAND or equipType == EQUIP_TYPE_TWO_HAND then
        slot = ChooseWeaponSlot(equipType, wornBag)
    end
    -- Everything else (armor, shields) is left to the game.
    if slot then
        pending[wornBag .. ":" .. slot] = GetGameTimeMilliseconds()
    end
    return slot
end

local originalRequestEquipItem = RequestEquipItem

RequestEquipItem = function(bagId, slotIndex, wornBag, equipSlot)
    -- If a slot was already named (another add-on, a loadout), respect it.
    -- ChooseSlot returns nil for gear we leave to the game.
    return originalRequestEquipItem(bagId, slotIndex, wornBag,
        equipSlot or ChooseSlot(bagId, slotIndex, wornBag))
end

local function OnWornSlotUpdate(_, bagId, slotIndex)
    pending[bagId .. ":" .. slotIndex] = nil
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    -- Once the game updates a worn slot, trust what it reports again.
    -- The filters stop bag, bank and loot updates from ever reaching us.
    for _, wornBag in ipairs({ BAG_WORN, BAG_COMPANION_WORN }) do
        local name = ADDON_NAME .. wornBag
        EVENT_MANAGER:RegisterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnWornSlotUpdate)
        EVENT_MANAGER:AddFilterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, wornBag)
    end

    -- Opening any screen (inventory included) starts again at slot 1.
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", function(_, _, newState)
        if newState == SCENE_SHOWN then
            nextSlot = {}
        end
    end)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
