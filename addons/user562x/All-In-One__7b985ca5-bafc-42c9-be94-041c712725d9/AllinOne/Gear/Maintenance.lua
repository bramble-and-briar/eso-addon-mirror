local ME = AllinOne
local Gear = ME.Gear
local Shared = Gear.share

--------------------------------------------------
-- Maintenance
--------------------------------------------------
local function CareWaiting(key)
    local untilMs = Shared.careWait[key]
    return untilMs ~= nil and GetFrameTimeMilliseconds() < untilMs
end

local function CareHold(key)
    Shared.careWait[key] = GetFrameTimeMilliseconds() + Shared.CARE_WAIT_MS
end

local function CareLog(kind, text)
    if Shared.SV()[Shared.LOG_KEYS[kind]] then ME:Chat(ME:ChatPrefix("Gear") .. text) end
end

local function LinkText(link)
    return ME:Icon(GetItemLinkIcon(link)) .. link
end

local function CareConfirm(check, kind, text)
    zo_callLater(function()
        if check() then CareLog(kind, text) end
    end, Shared.CARE_CHECK_MS)
end

local function IsGroupKit(slot)
    if not (IsItemRepairKit and IsItemNonGroupRepairKit) then return false end
    return IsItemRepairKit(BAG_BACKPACK, slot) and not IsItemNonGroupRepairKit(BAG_BACKPACK, slot)
end

local function FindRepairKits()
    local best, bestTier, crown
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if not IsGroupKit(slot) then
            if IsItemNonCrownRepairKit(BAG_BACKPACK, slot) then
                local tier = GetRepairKitTier(BAG_BACKPACK, slot) or 0
                if not best or tier > bestTier then best, bestTier = slot, tier end
            elseif not crown and GetItemType(BAG_BACKPACK, slot) == ITEMTYPE_CROWN_REPAIR then
                crown = slot
            end
        end
    end
    return best, crown
end

local function FindSoulGem()
    local crown
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if IsItemSoulGem(SOUL_GEM_TYPE_FILLED, BAG_BACKPACK, slot) then
            if not IsItemFromCrownStore(BAG_BACKPACK, slot) then return slot end
            crown = crown or slot
        end
    end
    return crown
end

local function NeedsRepair(slot, below)
    return HasItemInSlot(BAG_WORN, slot) and DoesItemHaveDurability(BAG_WORN, slot)
        and GetItemCondition(BAG_WORN, slot) <= below
end

function Gear:RepairGear()
    local sv = Shared.SV()
    if not sv.gearAutoRepair or IsUnitInCombat("player") then return false end
    if CareWaiting("crown") then return true end
    local below = sv.gearRepairBelow or self.defaults.gearRepairBelow
    for slot = 0, GetBagSize(BAG_WORN) - 1 do
        if NeedsRepair(slot, below) then
            if CareWaiting("repair" .. slot) then return true end
            local kit, crown = FindRepairKits()
            local before = GetItemCondition(BAG_WORN, slot)
            if kit then
                local link = GetItemLink(BAG_WORN, slot, LINK_STYLE_BRACKETS)
                CareHold("repair" .. slot)
                if ME:CallGame("RepairItemWithRepairKit", BAG_WORN, slot, BAG_BACKPACK, kit) then
                    CareConfirm(function() return GetItemCondition(BAG_WORN, slot) > before end,
                        "repair", "Repaired " .. LinkText(link) .. ".")
                end
                return true
            elseif crown then
                CareHold("crown")
                local kitIcon = ME:Icon((GetItemInfo(BAG_BACKPACK, crown)))
                if ME:CallGame("UseItem", BAG_BACKPACK, crown) then
                    CareConfirm(function() return GetItemCondition(BAG_WORN, slot) > before end,
                        "repair", "Used a " .. kitIcon .. "Crown Repair Kit.")
                end
                return true
            end
            return false
        end
    end
    return false
end

function Gear:ChargeWeapons()
    local sv = Shared.SV()
    if not sv.gearAutoCharge then return false end
    local below = sv.gearChargeBelow or self.defaults.gearChargeBelow
    for i = 1, #Shared.WEAPON_SLOTS do
        local slot = Shared.WEAPON_SLOTS[i]
        if HasItemInSlot(BAG_WORN, slot) then
            local charge, maxCharge = GetChargeInfoForItem(BAG_WORN, slot)
            if (maxCharge or 0) > 0 and (charge or 0) / maxCharge * 100 <= below then
                if CareWaiting("charge" .. slot) then return true end
                local gem = FindSoulGem()
                if not gem then return false end
                local link = GetItemLink(BAG_WORN, slot, LINK_STYLE_BRACKETS)
                CareHold("charge" .. slot)
                if ME:CallGame("ChargeItemWithSoulGem", BAG_WORN, slot, BAG_BACKPACK, gem) then
                    CareConfirm(function() return (GetChargeInfoForItem(BAG_WORN, slot) or 0) > (charge or 0) end,
                        "charge", "Recharged " .. LinkText(link) .. ".")
                end
                return true
            end
        end
    end
    return false
end

local MANUAL_NAME  = "AllinOne_GearNow"
local MANUAL_MS    = 400
local MANUAL_LIMIT = 30000
local MANUAL_TRIES = 3

local manual = {}

local function ManualSay(text)
    ME:Chat(ME:ChatPrefix("Gear") .. text)
end

local function Plural(count, word)
    return count .. " " .. word .. (count == 1 and "" or "s")
end

local function RepairStep(job)
    if IsUnitInCombat("player") then return "combat" end
    if CareWaiting("crown") then return "busy" end
    for slot = 0, GetBagSize(BAG_WORN) - 1 do
        if NeedsRepair(slot, 99) and (job.tries[slot] or 0) < MANUAL_TRIES then
            if CareWaiting("repair" .. slot) then return "busy" end
            local kit, crown = FindRepairKits()
            if kit then
                CareHold("repair" .. slot)
                job.tries[slot] = (job.tries[slot] or 0) + 1
                if ME:CallGame("RepairItemWithRepairKit", BAG_WORN, slot, BAG_BACKPACK, kit) then
                    job.done[slot] = true
                end
                return "busy"
            elseif crown then
                CareHold("crown")
                job.tries[slot] = MANUAL_TRIES
                if ME:CallGame("UseItem", BAG_BACKPACK, crown) then job.crown = true end
                return "busy"
            end
            return "empty"
        end
    end
    return "done"
end

local function ChargeStep(job)
    for i = 1, #Shared.WEAPON_SLOTS do
        local slot = Shared.WEAPON_SLOTS[i]
        if HasItemInSlot(BAG_WORN, slot) and (job.tries[slot] or 0) < MANUAL_TRIES then
            local charge, maxCharge = GetChargeInfoForItem(BAG_WORN, slot)
            if (maxCharge or 0) > 0 and (charge or 0) < maxCharge then
                if CareWaiting("charge" .. slot) then return "busy" end
                local gem = FindSoulGem()
                if not gem then return "empty" end
                CareHold("charge" .. slot)
                job.tries[slot] = (job.tries[slot] or 0) + 1
                if ME:CallGame("ChargeItemWithSoulGem", BAG_WORN, slot, BAG_BACKPACK, gem) then
                    job.done[slot] = true
                end
                return "busy"
            end
        end
    end
    return "done"
end

local REPAIR_TEXT = {
    done   = function(count, job)
        if job.crown then return "Used a Crown Repair Kit on your gear." end
        if count == 0 then return "Your gear doesn't need repairing." end
        return "Repaired " .. Plural(count, "piece") .. " of gear."
    end,
    empty  = function(count)
        if count == 0 then return "You don't have any repair kits." end
        return "Repaired " .. Plural(count, "piece") .. ". " .. ME:TipWarn("You're out of repair kits.")
    end,
    combat = function() return "You can't repair your gear during combat." end,
}

local CHARGE_TEXT = {
    done  = function(count)
        if count == 0 then return "Your weapons are already fully charged." end
        return "Recharged " .. Plural(count, "weapon") .. "."
    end,
    empty = function(count)
        if count == 0 then return "You don't have any filled soul gems." end
        return "Recharged " .. Plural(count, "weapon") .. ", then ran out of filled soul gems."
    end,
}

local function RunManual(kind)
    if manual[kind] then return end
    local job = { tries = {}, done = {}, started = GetFrameTimeMilliseconds() }
    manual[kind] = job
    local step = kind == "repair" and RepairStep or ChargeStep
    local texts = kind == "repair" and REPAIR_TEXT or CHARGE_TEXT
    local function Finish(status)
        EVENT_MANAGER:UnregisterForUpdate(MANUAL_NAME .. kind)
        manual[kind] = nil
        local count = 0
        for _ in pairs(job.done) do count = count + 1 end
        local text = texts[status] or texts.done
        ManualSay(text(count, job))
    end
    local function Tick()
        local status = step(job)
        if status ~= "busy" then
            Finish(status)
        elseif GetFrameTimeMilliseconds() - job.started > MANUAL_LIMIT then
            Finish("done")
        end
    end
    EVENT_MANAGER:RegisterForUpdate(MANUAL_NAME .. kind, MANUAL_MS, Tick)
    Tick()
end

function Gear:RepairNow()
    if IsUnitDead("player") then
        ManualSay("Can't repair while you're dead.")
        return
    end
    RunManual("repair")
end

function Gear:RechargeNow()
    if IsUnitDead("player") then
        ManualSay("Can't recharge while you're dead.")
        return
    end
    RunManual("charge")
end

function Gear:CareCheck()
    EVENT_MANAGER:UnregisterForUpdate(Shared.CARE_NAME)
    Shared.careQueued = false
    if not Shared.careWatch or IsUnitDead("player") then return end
    local again = self:ChargeWeapons()
    if self:RepairGear() then again = true end
    if again then self:CareSoon(Shared.CARE_WAIT_MS + 100) end
end

function Gear:CareSoon(delay)
    if Shared.careQueued or not Shared.careWatch then return end
    Shared.careQueued = true
    EVENT_MANAGER:RegisterForUpdate(Shared.CARE_NAME, delay or Shared.CARE_SOON_MS, function() Gear:CareCheck() end)
end

local function OnCareChanged()
    Gear:CareSoon()
end

local function OnCombatState(_, inCombat)
    if not inCombat then Gear:CareSoon() end
end

local function IsCareItem(bagId, slotId)
    if GetItemType(bagId, slotId) == ITEMTYPE_CROWN_REPAIR then return true end
    if IsItemNonCrownRepairKit(bagId, slotId) then return true end
    return IsItemSoulGem(SOUL_GEM_TYPE_FILLED, bagId, slotId)
end

local function BindNewItem(bagId, slotId)
    if not Shared.SV().gearAutoBind then return end
    local itemType = GetItemType(bagId, slotId)
    if itemType ~= ITEMTYPE_ARMOR and itemType ~= ITEMTYPE_WEAPON then return end
    if IsItemBound(bagId, slotId) then return end
    local link = GetItemLink(bagId, slotId, LINK_STYLE_BRACKETS)
    if not IsItemLinkSetCollectionPiece(link) then return end
    if IsItemSetCollectionPieceUnlocked(GetItemLinkItemId(link)) then return end
    if ME:CallGame("BindItem", bagId, slotId) then
        CareConfirm(function() return IsItemBound(bagId, slotId) end,
            "bind", "Bound " .. LinkText(link) .. ".")
    end
end

local function OnBagItem(_, bagId, slotId, isNewItem)
    local sv = Shared.SV()
    if (sv.gearAutoRepair or sv.gearAutoCharge) and IsCareItem(bagId, slotId) then
        Gear:CareSoon()
    end
    if isNewItem then BindNewItem(bagId, slotId) end
end

local repairShort = false

local function OnOpenStore()
    repairShort = false
    if not Shared.SV().gearMerchantRepair or not CanStoreRepair() then return end
    local cost = GetRepairAllCost()
    if not cost or cost <= 0 then return end
    if cost > GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) then
        repairShort = true
        return
    end
    if ME:CallGame("RepairAll") then
        CareLog("repair", "Repaired all for " .. ZO_CommaDelimitNumber(cost) .. " "
            .. (ME:GameIcon("gold"):gsub("%s+$", "")) .. ".")
    end
end

function Gear:RetryMerchantRepair()
    if repairShort then OnOpenStore() end
end

function Gear:RefreshCare()
    local sv = Shared.SV()
    local on = sv.gearAutoRepair == true or sv.gearAutoCharge == true
        or sv.gearMerchantRepair == true or sv.gearAutoBind == true
    if on and not Shared.careWatch then
        local charge, durability, new = Shared.CARE_NAME .. "Charge", Shared.CARE_NAME .. "Durability", Shared.CARE_NAME .. "New"
        EVENT_MANAGER:RegisterForEvent(charge, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnCareChanged)
        EVENT_MANAGER:AddFilterForEvent(charge, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
            REGISTER_FILTER_BAG_ID, BAG_WORN,
            REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_ITEM_CHARGE)
        EVENT_MANAGER:RegisterForEvent(durability, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnCareChanged)
        EVENT_MANAGER:AddFilterForEvent(durability, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
            REGISTER_FILTER_BAG_ID, BAG_WORN,
            REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DURABILITY_CHANGE)
        EVENT_MANAGER:RegisterForEvent(new, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnBagItem)
        EVENT_MANAGER:AddFilterForEvent(new, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
            REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
        EVENT_MANAGER:RegisterForEvent(Shared.CARE_NAME .. "Combat", EVENT_PLAYER_COMBAT_STATE, OnCombatState)
        EVENT_MANAGER:RegisterForEvent(Shared.CARE_NAME .. "Alive", EVENT_PLAYER_ALIVE, OnCareChanged)
        EVENT_MANAGER:RegisterForEvent(Shared.CARE_NAME .. "Store", EVENT_OPEN_STORE, OnOpenStore)
    elseif not on and Shared.careWatch then
        EVENT_MANAGER:UnregisterForEvent(Shared.CARE_NAME .. "Charge", EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        EVENT_MANAGER:UnregisterForEvent(Shared.CARE_NAME .. "Durability", EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        EVENT_MANAGER:UnregisterForEvent(Shared.CARE_NAME .. "New", EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        EVENT_MANAGER:UnregisterForEvent(Shared.CARE_NAME .. "Combat", EVENT_PLAYER_COMBAT_STATE)
        EVENT_MANAGER:UnregisterForEvent(Shared.CARE_NAME .. "Alive", EVENT_PLAYER_ALIVE)
        EVENT_MANAGER:UnregisterForEvent(Shared.CARE_NAME .. "Store", EVENT_OPEN_STORE)
        EVENT_MANAGER:UnregisterForUpdate(Shared.CARE_NAME)
        Shared.careQueued = false
    end
    Shared.careWatch = on
    if on then self:CareSoon() end
end

ME:RegisterFeature(Gear)
