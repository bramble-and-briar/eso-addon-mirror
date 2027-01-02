-- Banking/TransferState.lua
-- Lets only one transfer run at a time, and keeps the result of the last one.
local this = InventoryCompanion

local TRANSFER_MIN_SETTLE_MS = 500
local TRANSFER_QUIET_MS = 250
local TRANSFER_MAX_SETTLE_MS = 2000

local lastItemTransferResult = nil

local function GetTransferUniqueId(bag, slot)
    local id = GetItemUniqueId(bag, slot)
    if id == nil then return nil end
    return Id64ToString(id)
end

function this.IsItemTransferNotificationSuppressed()
    return this.IsGroupItemTransferRunning() or this.IsSharedTransferWorkRunning()
end

local function TransferReadyAt(operation)
    local readyAt = operation.lastSubmittedMs + TRANSFER_MIN_SETTLE_MS
    if operation.lastInventoryEventMs then
        readyAt = math.max(readyAt, operation.lastInventoryEventMs + TRANSFER_QUIET_MS)
    end
    return readyAt
end

local function TransferWorkIsBusy()
    return this.IsGroupItemTransferRunning() or this.IsSharedTransferWorkRunning()
        or this.ItemMenuTransfers.IsItemMenuTransferRunning()
        or this.GuildBankTransfers.IsGuildBankTransferRunning()
end

local function GetItemCountsById(bagId, itemId)
    local counts = {}
    for slotIndex = 0, GetBagSize(bagId) - 1 do
        if GetItemId(bagId, slotIndex) == itemId then
            counts[slotIndex] = select(2, GetItemInfo(bagId, slotIndex))
        end
    end
    return counts
end

local function GetTotalItemCountById(bagId, itemId)
    local totalCount = 0
    for _, count in pairs(GetItemCountsById(bagId, itemId)) do
        totalCount = totalCount + count
    end
    return totalCount
end

function this.GetLastItemTransferResult()
    return lastItemTransferResult
end

function this.NoteItemTransferInventoryUpdate(bagId)
    local operation = this.GroupTransfers.GetGroupTransferOperation()
    if operation and (bagId == nil or bagId == BAG_BACKPACK or bagId == operation.context.bagId
        or operation.context.key == "bank" and (bagId == BAG_BANK or bagId == BAG_SUBSCRIBER_BANK)) then
        operation.lastInventoryEventMs = GetGameTimeMilliseconds()
    end
    local work = this.ChestMerging.GetChestTransferWork()
    if work and (bagId == nil or bagId == BAG_BACKPACK or bagId == work.bagId) then
        work.lastInventoryEventMs = GetGameTimeMilliseconds()
    end
end

-- For the transfers themselves. Nil means that one is starting.
local function SetLastItemTransferResult(result)
    lastItemTransferResult = result
end

local state = {}
this.TransferState = state
state.TRANSFER_MAX_SETTLE_MS = TRANSFER_MAX_SETTLE_MS
state.GetTransferUniqueId = GetTransferUniqueId
state.TransferReadyAt = TransferReadyAt
state.TransferWorkIsBusy = TransferWorkIsBusy
state.GetItemCountsById = GetItemCountsById
state.GetTotalItemCountById = GetTotalItemCountById
state.SetLastItemTransferResult = SetLastItemTransferResult
