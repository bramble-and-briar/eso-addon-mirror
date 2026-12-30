GoldNation.AutoRecharge = {}

local EVENT_NAMESPACE = "GoldNationAutoRecharge"
local checkQueued = false
local rechargePending = false
local missingSoulGemWarningShown = false
local playerInCombat = false

local function QueueRechargeCheck()
    if checkQueued or not savedVariables.GN_AutoRecharge then
        return
    end

    checkQueued = true
    zo_callLater(function()
        checkQueued = false
        GoldNation.AutoRecharge.CheckWeapons()
    end, 250)
end

local function FindFilledSoulGem()
    for slotIndex = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if IsItemSoulGem(SOUL_GEM_TYPE_FILLED, BAG_BACKPACK, slotIndex) then
            return BAG_BACKPACK, slotIndex
        end
    end
end

function GoldNation.AutoRecharge.CheckWeapons()
    if not savedVariables.GN_AutoRecharge or not playerInCombat
        or rechargePending or missingSoulGemWarningShown then
        return
    end

    local weaponSlots
    local activeWeaponPair = GetActiveWeaponPairInfo()
    if activeWeaponPair == ACTIVE_WEAPON_PAIR_MAIN then
        weaponSlots = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND }
    elseif activeWeaponPair == ACTIVE_WEAPON_PAIR_BACKUP then
        weaponSlots = { EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF }
    else
        return
    end

    local threshold = tonumber(savedVariables.AR_Threshold) or 20
    threshold = math.max(0, math.min(threshold, 100))

    for _, equipSlot in ipairs(weaponSlots) do
        local charges, maxCharges = GetChargeInfoForItem(BAG_WORN, equipSlot)
        if charges and maxCharges and maxCharges > 0
            and (charges / maxCharges) * 100 < threshold then
            local gemBagId, gemSlotIndex = FindFilledSoulGem()
            if not gemBagId then
                if not missingSoulGemWarningShown then
                    GoldNation.DeliverMessage("AutoRecharge: No filled Soul Gems are available.", "error")
                    missingSoulGemWarningShown = true
                end
                return
            end

            local chargedSlot = equipSlot
            rechargePending = true
            ChargeItemWithSoulGem(BAG_WORN, chargedSlot, gemBagId, gemSlotIndex)

            zo_callLater(function()
                rechargePending = false
                local updatedCharges = GetChargeInfoForItem(BAG_WORN, chargedSlot)
                if updatedCharges and updatedCharges > charges then
                    missingSoulGemWarningShown = false
                    QueueRechargeCheck()
                end
            end, 750)
            return
        end
    end
end

local function OnPlayerCombatStateChanged(_, inCombat)
    playerInCombat = inCombat
    if inCombat then
        QueueRechargeCheck()
    else
        missingSoulGemWarningShown = false
    end
end

local function OnCombatEvent(_, _, _, _, _, _, _, sourceType, _, targetType, hitValue)
    if savedVariables.GN_AutoRecharge and type(hitValue) == "number" and hitValue > 0
        and (sourceType == COMBAT_UNIT_TYPE_PLAYER or targetType == COMBAT_UNIT_TYPE_PLAYER) then
        QueueRechargeCheck()
    end
end

local function OnInventorySingleSlotUpdate(_, bagId, slotIndex)
    if bagId == BAG_BACKPACK
        and IsItemSoulGem(SOUL_GEM_TYPE_FILLED, bagId, slotIndex) then
        missingSoulGemWarningShown = false
        if playerInCombat then
            QueueRechargeCheck()
        end
    end
end

function GoldNation.AutoRecharge.Initialize()
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_COMBAT_STATE, OnPlayerCombatStateChanged)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_COMBAT_EVENT, OnCombatEvent)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnInventorySingleSlotUpdate)
end
