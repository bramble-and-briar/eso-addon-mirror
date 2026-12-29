GoldCap = GoldCap or {}
local GoldCap = GoldCap

local WATCHED_BAGS = {}
local WATCHED_BAG_SET = {}
local function AddWatchedBag(bagId)
    if bagId ~= nil and not WATCHED_BAG_SET[bagId] then
        WATCHED_BAG_SET[bagId] = true
        table.insert(WATCHED_BAGS, bagId)
    end
end

AddWatchedBag(BAG_BACKPACK)
AddWatchedBag(BAG_VIRTUAL)
AddWatchedBag(BAG_BANK)
AddWatchedBag(BAG_SUBSCRIBER_BANK)

local POST_COMPLETE_DELAY_MS = 300
local CRAFT_SAFETY_TIMEOUT_MS = 5000

local stationSlotCache = nil
local inventoryEventsRegistered = false
local craftInProgress = false
local pendingCraft = nil
local craftTransactionId = 0

--------------------------------------------------------------------------------
-- Slot Cache Helpers (active only while interacting with a crafting UI)
--------------------------------------------------------------------------------

local function SnapshotBag(bagId)
    local bagCache = {}
    if bagId == BAG_VIRTUAL then
        local slotId = GetNextVirtualBagSlotId(nil)
        while slotId ~= nil do
            local stackCount = GetSlotStackSize(BAG_VIRTUAL, slotId)
            if stackCount and stackCount > 0 then
                local link = GetItemLink(BAG_VIRTUAL, slotId)
                if link and link ~= "" then
                    bagCache[slotId] = {
                        itemLink = link,
                        count = stackCount,
                        isStolen = IsItemStolen(BAG_VIRTUAL, slotId),
                    }
                end
            end
            slotId = GetNextVirtualBagSlotId(slotId)
        end
    else
        local size = GetBagSize(bagId)
        for slotIndex = 0, size - 1 do
            local stackCount = GetSlotStackSize(bagId, slotIndex)
            if stackCount and stackCount > 0 then
                local link = GetItemLink(bagId, slotIndex)
                if link and link ~= "" then
                    bagCache[slotIndex] = {
                        itemLink = link,
                        count = stackCount,
                        isStolen = IsItemStolen(bagId, slotIndex),
                    }
                end
            end
        end
    end
    return bagCache
end

local function BuildStationSlotCache()
    local cache = {}
    for _, bagId in ipairs(WATCHED_BAGS) do
        cache[bagId] = SnapshotBag(bagId)
    end
    stationSlotCache = cache
end

local function AddDelta(bucket, itemLink, quantity, isStolen)
    if not itemLink or itemLink == "" or not quantity or quantity <= 0 then
        return
    end
    local key = GoldCap:GetItemKey(itemLink)
    if not key then
        return
    end
    local entry = bucket[key]
    if not entry then
        bucket[key] = {
            itemLink = itemLink,
            quantity = quantity,
            isStolen = isStolen and true or false,
        }
    else
        entry.quantity = entry.quantity + quantity
    end
end

--------------------------------------------------------------------------------
-- Craft Transaction Finalization
--------------------------------------------------------------------------------

local function FinalizePendingCraft()
    craftInProgress = false
    if not pendingCraft then
        return
    end

    local tx = pendingCraft
    pendingCraft = nil

    if not GoldCap.sv or not GoldCap.sv.trackCrafting or GoldCap.sv.session.isPaused then
        return
    end

    -- Net consumed vs gained per item key to ignore slot moves / stack splits
    local allKeys = {}
    for key in pairs(tx.consumed) do
        allKeys[key] = true
    end
    for key in pairs(tx.gained) do
        allKeys[key] = true
    end

    local netConsumed = {}
    local netGained = {}

    for key in pairs(allKeys) do
        local c = tx.consumed[key]
        local g = tx.gained[key]
        local cQty = c and c.quantity or 0
        local gQty = g and g.quantity or 0
        local net = gQty - cQty

        if net < 0 and c then
            table.insert(netConsumed, {
                itemLink = c.itemLink,
                quantity = -net,
                isStolen = c.isStolen,
            })
        elseif net > 0 and g then
            table.insert(netGained, {
                itemLink = g.itemLink,
                quantity = net,
                isStolen = g.isStolen,
            })
        end
    end

    if #netConsumed == 0 and #netGained == 0 then
        return
    end

    -- 1. Subtract consumed inputs (session-tracked items always; pre-session only if enabled)
    for _, item in ipairs(netConsumed) do
        GoldCap:RecordItemConsumption(item.itemLink, item.quantity, item.isStolen)
    end

    -- 2. Evaluate gained outputs and sort ascending so highest-value lands at top of Recent Loot
    local evaluatedGains = {}
    for _, item in ipairs(netGained) do
        local res = GoldCap:EvaluateItem(item.itemLink, item.quantity, item.isStolen)
        if res then
            table.insert(evaluatedGains, res)
        end
    end

    table.sort(evaluatedGains, function(a, b)
        return (a.potentialTotal or 0) < (b.potentialTotal or 0)
    end)

    for _, res in ipairs(evaluatedGains) do
        GoldCap:RecordItemGain(res, "craft", true)
    end

    GoldCap:UpdateUI()
end

local function OnInventorySingleSlotUpdate(eventCode, bagId, slotIndex)
    if not stationSlotCache then
        return
    end

    local bagCache = stationSlotCache[bagId]
    if not bagCache then
        bagCache = {}
        stationSlotCache[bagId] = bagCache
    end

    local oldEntry = bagCache[slotIndex]
    local newCount = GetSlotStackSize(bagId, slotIndex)
    local newLink = (newCount > 0) and GetItemLink(bagId, slotIndex) or ""
    local newStolen = (newCount > 0) and IsItemStolen(bagId, slotIndex) or false

    if craftInProgress and pendingCraft then
        if oldEntry then
            if newCount == 0 or newLink == "" or newLink ~= oldEntry.itemLink then
                AddDelta(pendingCraft.consumed, oldEntry.itemLink, oldEntry.count, oldEntry.isStolen)
                if newCount > 0 and newLink ~= "" then
                    AddDelta(pendingCraft.gained, newLink, newCount, newStolen)
                end
            else
                local diff = newCount - oldEntry.count
                if diff < 0 then
                    AddDelta(pendingCraft.consumed, oldEntry.itemLink, -diff, oldEntry.isStolen)
                elseif diff > 0 then
                    AddDelta(pendingCraft.gained, newLink, diff, newStolen)
                end
            end
        elseif newCount > 0 and newLink ~= "" then
            AddDelta(pendingCraft.gained, newLink, newCount, newStolen)
        end
    end

    if newCount > 0 and newLink ~= "" then
        bagCache[slotIndex] = {
            itemLink = newLink,
            count = newCount,
            isStolen = newStolen,
        }
    else
        bagCache[slotIndex] = nil
    end
end

local function OnInventoryFullUpdate(eventCode, bagId)
    if not stationSlotCache or craftInProgress then
        return
    end
    if bagId and WATCHED_BAG_SET[bagId] then
        stationSlotCache[bagId] = SnapshotBag(bagId)
    else
        BuildStationSlotCache()
    end
end

local function RegisterInventoryEvents()
    if inventoryEventsRegistered then
        return
    end
    inventoryEventsRegistered = true

    for _, bagId in ipairs(WATCHED_BAGS) do
        local ns = GoldCap.name .. "CraftInv" .. bagId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnInventorySingleSlotUpdate)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, bagId)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
    end

    EVENT_MANAGER:RegisterForEvent(GoldCap.name .. "CraftInvFull", EVENT_INVENTORY_FULL_UPDATE, OnInventoryFullUpdate)
end

local function UnregisterInventoryEvents()
    if not inventoryEventsRegistered then
        return
    end
    inventoryEventsRegistered = false

    for _, bagId in ipairs(WATCHED_BAGS) do
        EVENT_MANAGER:UnregisterForEvent(GoldCap.name .. "CraftInv" .. bagId, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    end
    EVENT_MANAGER:UnregisterForEvent(GoldCap.name .. "CraftInvFull", EVENT_INVENTORY_FULL_UPDATE)
end

--------------------------------------------------------------------------------
-- Crafting Station Event Handlers
--------------------------------------------------------------------------------

local function OnCraftingStationInteract()
    FinalizePendingCraft()
    BuildStationSlotCache()
    RegisterInventoryEvents()
end

local function OnEndCraftingStationInteract()
    FinalizePendingCraft()
    UnregisterInventoryEvents()
    stationSlotCache = nil
end

local function OnCraftStarted()
    if pendingCraft then
        FinalizePendingCraft()
    end

    if not stationSlotCache then
        BuildStationSlotCache()
        RegisterInventoryEvents()
    end

    craftTransactionId = craftTransactionId + 1
    local txId = craftTransactionId
    craftInProgress = true
    pendingCraft = {
        consumed = {},
        gained = {},
    }

    -- Safety fallback in case EVENT_CRAFT_COMPLETED is skipped/interrupted
    zo_callLater(function()
        if craftTransactionId == txId and craftInProgress then
            FinalizePendingCraft()
        end
    end, CRAFT_SAFETY_TIMEOUT_MS)
end

local function OnCraftCompleted()
    if not craftInProgress then
        return
    end
    local txId = craftTransactionId
    zo_callLater(function()
        if craftTransactionId == txId and craftInProgress then
            FinalizePendingCraft()
        end
    end, POST_COMPLETE_DELAY_MS)
end

--------------------------------------------------------------------------------
-- Initialization
--------------------------------------------------------------------------------

function GoldCap:InitCrafting()
    EVENT_MANAGER:RegisterForEvent(self.name .. "Craft", EVENT_CRAFTING_STATION_INTERACT, OnCraftingStationInteract)
    EVENT_MANAGER:RegisterForEvent(self.name .. "Craft", EVENT_END_CRAFTING_STATION_INTERACT, OnEndCraftingStationInteract)
    EVENT_MANAGER:RegisterForEvent(self.name .. "Craft", EVENT_CRAFT_STARTED, OnCraftStarted)
    EVENT_MANAGER:RegisterForEvent(self.name .. "Craft", EVENT_CRAFT_COMPLETED, OnCraftCompleted)

    -- Also support Universal Deconstruction assistant (Giladil the Ragpicker)
    local function HookDeconScene(sceneName)
        local scene = SCENE_MANAGER and SCENE_MANAGER:GetScene(sceneName)
        if scene then
            scene:RegisterCallback("StateChange", function(oldState, newState)
                if newState == SCENE_SHOWING then
                    OnCraftingStationInteract()
                elseif newState == SCENE_HIDDEN then
                    OnEndCraftingStationInteract()
                end
            end)
        end
    end
    HookDeconScene("universalDeconstructionSceneKeyboard")
    HookDeconScene("universalDeconstructionSceneGamepad")
end
