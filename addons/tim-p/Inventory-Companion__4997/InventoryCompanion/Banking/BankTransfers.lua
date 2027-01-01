InventoryCompanion = InventoryCompanion or {}
local this = InventoryCompanion

------------------------------------------------------------------
-- 1. Local Constants
------------------------------------------------------------------
local KNOWN_BANK_NAMES = {
    [BAG_BANK]             = "Bank",
    [BAG_SUBSCRIBER_BANK]  = "ESO+ Bank",
    [BAG_HOUSE_BANK_ONE]   = "House Bank",
    [BAG_HOUSE_BANK_TWO]   = "House Bank",
    [BAG_HOUSE_BANK_THREE] = "House Bank",
    [BAG_HOUSE_BANK_FOUR]  = "House Bank",
    [BAG_HOUSE_BANK_FIVE]  = "House Bank",
    [BAG_HOUSE_BANK_SIX]   = "House Bank",
    [BAG_HOUSE_BANK_SEVEN] = "House Bank",
    [BAG_HOUSE_BANK_EIGHT] = "House Bank",
    [BAG_HOUSE_BANK_NINE]  = "House Bank",
    [BAG_HOUSE_BANK_TEN]   = "House Bank",
}

local GUILD_BANK_WITHDRAW_TIMEOUT_MS = 10000
local GUILD_BANK_PARTIAL_DEPOSIT_TIMEOUT_MS = 10000
local GUILD_BANK_PARTIAL_DEPOSIT_POLL_MS = 100
local CONTEXT_STORAGE_TRANSFER_BATCH_SIZE = 200
local CONTEXT_STORAGE_TRANSFER_POLL_MS = 100
local CONTEXT_STORAGE_TRANSFER_TIMEOUT_MS = 10000
local TRANSFER_MIN_SETTLE_MS = 500
local TRANSFER_QUIET_MS = 250
local TRANSFER_MAX_SETTLE_MS = 2000
local guildBankPartialWithdrawal = nil
local guildBankPartialWithdrawalSequence = 0
local guildBankPartialDeposit = nil
local contextStorageWithdrawal = nil
local contextTransferWork = nil
local sharedTransferWork = nil
local groupTransfer = nil
local lastItemTransferResult = nil
local FinishSharedTransfer

local function GetTransferUniqueId(bag, slot)
    local id = GetItemUniqueId(bag, slot)
    if id == nil then return nil end
    return Id64ToString(id)
end

local function SharedTransferContextIsValid(work)
    return IsBankOpen() and not IsGuildBankOpen() and GetBankingBag() == work.bagId
end

local function SharedTransferIsActive()
    local work = sharedTransferWork
    if work and not SharedTransferContextIsValid(work) then
        work.cancelled = true
        if not work.inMove then FinishSharedTransfer(work, false, false) end
        return false
    end
    return sharedTransferWork ~= nil
end

function this.IsSharedTransferWorkRunning()
    return SharedTransferIsActive()
end

function this.GetSharedItemTransferProgress()
    if not SharedTransferIsActive() then return nil end
    return { attemptedCount = sharedTransferWork.attemptedCount, totalCount = sharedTransferWork.totalCount }
end

function this.CancelSharedTransferWork()
    local work = sharedTransferWork
    if work then
        work.cancelled = true
        if not work.inMove then FinishSharedTransfer(work, SharedTransferContextIsValid(work), false) end
    end
end

function this.IsGroupItemTransferRunning()
    return groupTransfer ~= nil
end

function this.IsItemTransferNotificationSuppressed()
    return groupTransfer ~= nil or SharedTransferIsActive()
end

local function TransferReadyAt(operation)
    local readyAt = operation.lastSubmittedMs + TRANSFER_MIN_SETTLE_MS
    if operation.lastInventoryEventMs then
        readyAt = math.max(readyAt, operation.lastInventoryEventMs + TRANSFER_QUIET_MS)
    end
    return readyAt
end

local function TransferWorkIsBusy()
    return groupTransfer ~= nil or SharedTransferIsActive() or contextStorageWithdrawal ~= nil
        or contextTransferWork ~= nil
        or guildBankPartialDeposit ~= nil or guildBankPartialWithdrawal ~= nil
end

function this.IsItemTransferWorkBusy()
    return TransferWorkIsBusy()
end

local function ExecuteGuildBankAction(functionName, ...)
    if IsProtectedFunction(functionName) then
        local succeeded, failure = CallSecureProtected(functionName, ...)
        if not succeeded then return false, failure end
    else
        _G[functionName](...)
    end
    return true
end

local function PlaceCursorInBagSlot(bagId, slotIndex)
    local placed, failure = CallSecureProtected("PlaceInInventory", bagId, slotIndex)
    if not placed then
        return false, "PlaceInInventory failed: " .. tostring(failure)
    end
    return true
end

local function SplitBackpackStackForGuildBankDeposit(sourceSlot, amount)
    local sourceCount = select(2, GetItemInfo(BAG_BACKPACK, sourceSlot))
    local keepInBackpack = sourceCount - amount
    if keepInBackpack <= 0 then return true end

    local cursorReturnSlot = FindFirstEmptySlotInBag(BAG_BACKPACK)
    if not cursorReturnSlot then
        return false, string.format("You need one free slot to deposit %d to a guild bank.", amount)
    end

    local pickedUp, pickupFailure =
        CallSecureProtected("PickupInventoryItem", BAG_BACKPACK, sourceSlot, keepInBackpack)
    if not pickedUp then
        return false, "PickupInventoryItem failed: " .. tostring(pickupFailure)
    end

    local returned, returnFailure = PlaceCursorInBagSlot(BAG_BACKPACK, cursorReturnSlot)
    if not returned then
        return false, returnFailure .. ". The remainder may still be on your cursor."
    end
    return true
end

------------------------------------------------------------------
-- 2. Local Transfer Execution Helpers
------------------------------------------------------------------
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

local function CompleteGuildBankPartialDeposit(operation, succeeded, failure)
    if guildBankPartialDeposit ~= operation then return end
    guildBankPartialDeposit = nil
    operation.onComplete(succeeded, failure, operation)
end

local function PollGuildBankPartialDeposit(operation)
    if guildBankPartialDeposit ~= operation then return end
    if not IsGuildBankOpen() or GetSelectedGuildBankId() ~= operation.guildId then
        CompleteGuildBankPartialDeposit(operation, false,
            "The guild bank closed or changed before the split was confirmed; no transfer was started.")
        return
    end

    local sourceItemId = GetItemId(BAG_BACKPACK, operation.sourceSlot)
    local sourceCount = select(2, GetItemInfo(BAG_BACKPACK, operation.sourceSlot))
    local totalCount = GetTotalItemCountById(BAG_BACKPACK, operation.itemId)
    if sourceItemId == operation.itemId and sourceCount == operation.amount
        and totalCount == operation.initialItemCount then
        local transferStarted, transferFailure =
            ExecuteGuildBankAction("TransferToGuildBank", BAG_BACKPACK, operation.sourceSlot)
        if not transferStarted then
            CompleteGuildBankPartialDeposit(operation, false,
                "TransferToGuildBank failed: " .. tostring(transferFailure))
            return
        end

        CompleteGuildBankPartialDeposit(operation, true)
        return
    end

    zo_callLater(function()
        PollGuildBankPartialDeposit(operation)
    end, GUILD_BANK_PARTIAL_DEPOSIT_POLL_MS)
end

local function TimeoutGuildBankPartialDeposit(operation)
    if guildBankPartialDeposit ~= operation then return end
    local sourceItemId = GetItemId(BAG_BACKPACK, operation.sourceSlot)
    local sourceCount = select(2, GetItemInfo(BAG_BACKPACK, operation.sourceSlot))
    local totalCount = GetTotalItemCountById(BAG_BACKPACK, operation.itemId)
    CompleteGuildBankPartialDeposit(operation, false, string.format(
        "The split did not settle within %d ms (source slot %d has item ID %s and count %s; expected item ID %d and count %d; backpack total is %d of %d); no guild-bank transfer was started.",
        GUILD_BANK_PARTIAL_DEPOSIT_TIMEOUT_MS, operation.sourceSlot, tostring(sourceItemId),
        tostring(sourceCount), operation.itemId, operation.amount, totalCount, operation.initialItemCount))
end

local BeginGuildBankPartialDeposit

BeginGuildBankPartialDeposit = function(sourceSlot, amount, sourceCount, onComplete)
    if guildBankPartialDeposit then
        return false, "A guild-bank partial deposit is already in progress."
    end
    if not this.CanUseGuildBankPartialDeposits() then
        return false, "Guild-bank partial deposits require guild-bank deposit access."
    end

    local itemLink = GetItemLink(BAG_BACKPACK, sourceSlot)
    local itemId = GetItemId(BAG_BACKPACK, sourceSlot)
    local currentCount = select(2, GetItemInfo(BAG_BACKPACK, sourceSlot))
    if not itemLink or itemLink == "" or not itemId or itemId <= 0 or currentCount ~= sourceCount
        or amount < 1 or amount > sourceCount then
        return false, "The backpack stack changed before the partial guild-bank deposit could start."
    end
    if GetNumBagFreeSlots(BAG_GUILDBANK) == 0 or IsItemStolen(BAG_BACKPACK, sourceSlot) then
        return false, "The guild bank has no free slot or this item cannot be deposited."
    end

    local operation = {
        guildId = GetSelectedGuildBankId(),
        itemLink = itemLink,
        itemId = itemId,
        sourceSlot = sourceSlot,
        amount = amount,
        initialItemCount = GetTotalItemCountById(BAG_BACKPACK, itemId),
        onComplete = onComplete,
    }
    guildBankPartialDeposit = operation

    local split, splitFailure = SplitBackpackStackForGuildBankDeposit(sourceSlot, amount)
    if not split then
        guildBankPartialDeposit = nil
        return false, splitFailure
    end

    zo_callLater(function()
        PollGuildBankPartialDeposit(operation)
    end, GUILD_BANK_PARTIAL_DEPOSIT_POLL_MS)
    zo_callLater(function()
        TimeoutGuildBankPartialDeposit(operation)
    end, GUILD_BANK_PARTIAL_DEPOSIT_TIMEOUT_MS)
    return true
end

local function UnregisterGuildBankPartialWithdrawalEvent(operation)
    if operation.eventId then
        EVENT_MANAGER:UnregisterForEvent(operation.eventId, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        operation.eventId = nil
    end
end

local function FinishGuildBankPartialWithdrawal(operation, message, isError)
    if guildBankPartialWithdrawal ~= operation then return end
    UnregisterGuildBankPartialWithdrawalEvent(operation)
    guildBankPartialWithdrawal = nil
    if message then
        if isError then
            LibTimsUtilities.Messages.UserError(this.LibraryRegistration, message, message)
        else
            LibTimsUtilities.Messages.UserMessage(this.LibraryRegistration, message, message)
        end
    end
end

local function FailGuildBankPartialWithdrawal(operation, message)
    FinishGuildBankPartialWithdrawal(operation, message, true)
end

local function ReportGuildBankTransferFailure(operation, functionName, failure, context)
    FinishGuildBankPartialWithdrawal(operation)
    local message = string.format("%s failed: %s. %s",
        functionName, tostring(failure), context)
    LibTimsUtilities.Messages.UserError(this.LibraryRegistration, message, message)
end

local function ProcessGuildBankPartialWithdrawal(operation, planIndex)
    if guildBankPartialWithdrawal ~= operation then return end
    if not IsGuildBankOpen() or GetSelectedGuildBankId() ~= operation.guildId then
        FailGuildBankPartialWithdrawal(operation,
            "Guild-bank partial withdrawal stopped before the remainder was returned. Check your backpack and guild bank.")
        return
    end

    local plan = operation.returnPlans[planIndex]
    if not plan then
        FinishGuildBankPartialWithdrawal(operation,
            string.format("Withdrew x%d %s from the guild bank.", operation.requestedAmount, operation.itemLink), false)
        return
    end

    local currentItemId = GetItemId(BAG_BACKPACK, plan.slotIndex)
    local currentCount = select(2, GetItemInfo(BAG_BACKPACK, plan.slotIndex))
    if currentItemId ~= operation.itemId or not currentCount or currentCount < plan.amount then
        FailGuildBankPartialWithdrawal(operation,
            "Guild-bank partial withdrawal could not safely return the remainder. Check your backpack and guild bank.")
        return
    end

    if GetNumBagFreeSlots(BAG_GUILDBANK) == 0 or IsItemStolen(BAG_BACKPACK, plan.slotIndex) then
        FailGuildBankPartialWithdrawal(operation,
            "Guild-bank partial withdrawal could not return the remainder. Check your guild-bank space and item eligibility.")
        return
    end

    local depositStarted, failure = BeginGuildBankPartialDeposit(
        plan.slotIndex, plan.amount, currentCount,
        function(succeeded, depositFailure)
            if not succeeded then
                ReportGuildBankTransferFailure(operation, "partial guild-bank deposit", depositFailure,
                    "Check your backpack and guild bank before trying again.")
                return
            end

            local delay = this.accountWide.bankItemDelay
            zo_callLater(function()
                ProcessGuildBankPartialWithdrawal(operation, planIndex + 1)
            end, delay)
        end)
    if not depositStarted then
        ReportGuildBankTransferFailure(operation, "partial guild-bank deposit", failure,
            "Check your backpack and guild bank before trying again.")
    end
end

local function BuildGuildBankPartialWithdrawalPlan(operation)
    local currentCounts = GetItemCountsById(BAG_BACKPACK, operation.itemId)
    local remainingStack = operation.sourceCount
    local remainingToKeep = operation.requestedAmount
    local returnPlans = {}

    for slotIndex = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local currentCount = currentCounts[slotIndex]
        if currentCount then
            local addedCount = math.max(currentCount - (operation.beforeCounts[slotIndex] or 0), 0)
            local attributableCount = math.min(addedCount, remainingStack)
            local keepCount = math.min(attributableCount, remainingToKeep)
            local returnCount = attributableCount - keepCount
            if returnCount > 0 then
                table.insert(returnPlans, { slotIndex = slotIndex, amount = returnCount })
            end
            remainingStack = remainingStack - attributableCount
            remainingToKeep = remainingToKeep - keepCount
        end
    end

    if remainingStack > 0 or remainingToKeep > 0 then
        return nil
    end
    return returnPlans
end

local function GetGuildBankPartialWithdrawalAddedCount(operation)
    local currentCounts = GetItemCountsById(BAG_BACKPACK, operation.itemId)
    local addedCount = 0
    for slotIndex, currentCount in pairs(currentCounts) do
        addedCount = addedCount + math.max(currentCount - (operation.beforeCounts[slotIndex] or 0), 0)
    end
    return addedCount
end

local function OnGuildBankPartialWithdrawalInventoryUpdate(operation, _, bagId)
    if guildBankPartialWithdrawal ~= operation or not operation.waitingForWithdrawal or bagId ~= BAG_BACKPACK then return end
    local addedCount = GetGuildBankPartialWithdrawalAddedCount(operation)
    if addedCount < operation.sourceCount then return end

    operation.waitingForWithdrawal = false
    operation.returnPlans = BuildGuildBankPartialWithdrawalPlan(operation)
    if not operation.returnPlans then
        FailGuildBankPartialWithdrawal(operation,
            "Guild-bank partial withdrawal could not identify the withdrawn stack safely. Check your backpack and guild bank.")
        return
    end

    UnregisterGuildBankPartialWithdrawalEvent(operation)
    zo_callLater(function()
        ProcessGuildBankPartialWithdrawal(operation, 1)
    end, this.accountWide.bankItemDelay)
end

local function PollGuildBankPartialWithdrawal(operation)
    if guildBankPartialWithdrawal ~= operation or not operation.waitingForWithdrawal then return end
    OnGuildBankPartialWithdrawalInventoryUpdate(operation, nil, BAG_BACKPACK)
    if operation.waitingForWithdrawal then
        zo_callLater(function()
            PollGuildBankPartialWithdrawal(operation)
        end, 100)
    end
end

function this.CanUseGuildBankPartialWithdrawals()
    if not this.accountWide.guildBankPartialWithdrawEnabled or not IsGuildBankOpen() then return false end
    local guildId = GetSelectedGuildBankId()
    return guildId ~= nil
        and DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_BANK_WITHDRAW)
        and DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_BANK_DEPOSIT)
        and DoesGuildHavePrivilege(guildId, GUILD_PRIVILEGE_BANK_DEPOSIT)
end

function this.CanUseGuildBankPartialDeposits()
    if not IsGuildBankOpen() then return false end
    local guildId = GetSelectedGuildBankId()
    return guildId ~= nil
        and DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_BANK_DEPOSIT)
        and DoesGuildHavePrivilege(guildId, GUILD_PRIVILEGE_BANK_DEPOSIT)
end

function this.DepositGuildBankPartial(sourceSlot, amount, sourceCount)
    if groupTransfer or SharedTransferIsActive() or contextStorageWithdrawal or contextTransferWork then
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Another storage transfer is already in progress.")
        return
    end
    if guildBankPartialDeposit then
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "A guild-bank partial deposit is already in progress.")
        return
    end
    if guildBankPartialWithdrawal then
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "A guild-bank partial withdrawal is already in progress.")
        return
    end
    if not this.CanUseGuildBankPartialDeposits() then
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "Guild-bank partial deposits require guild-bank deposit access.")
        return
    end

    local itemLink = GetItemLink(BAG_BACKPACK, sourceSlot)
    local itemId = GetItemId(BAG_BACKPACK, sourceSlot)
    local currentCount = select(2, GetItemInfo(BAG_BACKPACK, sourceSlot))
    if not itemLink or itemLink == "" or not itemId or itemId <= 0 or currentCount ~= sourceCount
        or amount < 1 or amount >= sourceCount then
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "The backpack stack changed before the partial guild-bank deposit could start.")
        return
    end
    if not FindFirstEmptySlotInBag(BAG_BACKPACK) then
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, string.format("You need one free slot to deposit %d to a guild bank.", amount))
        return
    end
    if GetNumBagFreeSlots(BAG_GUILDBANK) == 0 or IsItemStolen(BAG_BACKPACK, sourceSlot) then
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "The guild bank has no free slot or this item cannot be deposited.")
        return
    end

    local started, failure = BeginGuildBankPartialDeposit(sourceSlot, amount, sourceCount,
        function(succeeded, depositFailure, operation)
            if not succeeded then
                local message = string.format("Partial guild-bank deposit failed: %s. Check your cursor, backpack, and guild bank.",
                    tostring(depositFailure))
                LibTimsUtilities.Messages.UserError(this.LibraryRegistration, message, message)
                return
            end

            local message = string.format("Depositing x%d %s to Guild Bank", operation.amount, operation.itemLink)
            LibTimsUtilities.Messages.UserMessage(this.LibraryRegistration, message, message)
        end)
    if not started then
        local message = string.format("Partial guild-bank deposit failed: %s. Check your cursor, backpack, and guild bank.",
            tostring(failure))
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, message, message)
    end
end

function this.WithdrawGuildBankPartial(sourceSlot, requestedAmount, sourceCount)
    if groupTransfer or SharedTransferIsActive() or contextStorageWithdrawal or contextTransferWork then
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Another storage transfer is already in progress.")
        return
    end
    if guildBankPartialWithdrawal then
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "A guild-bank partial withdrawal is already in progress.")
        return
    end
    if guildBankPartialDeposit then
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "A guild-bank partial deposit is already in progress.")
        return
    end
    if not this.CanUseGuildBankPartialWithdrawals() then
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "Guild-bank partial withdrawal requires guild-bank withdrawal and deposit access.")
        return
    end

    local itemLink = GetItemLink(BAG_GUILDBANK, sourceSlot)
    local itemId = GetItemId(BAG_GUILDBANK, sourceSlot)
    local currentCount = select(2, GetItemInfo(BAG_GUILDBANK, sourceSlot))
    if not itemLink or itemLink == "" or not itemId or itemId <= 0 or currentCount ~= sourceCount
        or requestedAmount < 1 or requestedAmount >= sourceCount then
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "The guild-bank stack changed before the partial withdrawal could start.")
        return
    end
    if GetNumBagFreeSlots(BAG_BACKPACK) < 2 then
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, string.format(
            "You need at least 2 slots free to withdraw %d from a guild bank.", sourceCount))
        return
    end
    if not DoesBagHaveSpaceFor(BAG_BACKPACK, BAG_GUILDBANK, sourceSlot) then
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "There is not enough backpack space to withdraw the guild-bank stack.")
        return
    end

    guildBankPartialWithdrawalSequence = guildBankPartialWithdrawalSequence + 1
    local operation = {
        guildId = GetSelectedGuildBankId(),
        itemLink = itemLink,
        itemId = itemId,
        sourceCount = sourceCount,
        requestedAmount = requestedAmount,
        beforeCounts = GetItemCountsById(BAG_BACKPACK, itemId),
        eventId = string.format("%s_GuildBankPartial_%d", this.Name, guildBankPartialWithdrawalSequence),
        waitingForWithdrawal = true,
    }
    guildBankPartialWithdrawal = operation
    EVENT_MANAGER:RegisterForEvent(operation.eventId, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
        function(eventCode, bagId)
            OnGuildBankPartialWithdrawalInventoryUpdate(operation, eventCode, bagId)
        end)
    EVENT_MANAGER:AddFilterForEvent(operation.eventId, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
        REGISTER_FILTER_BAG_ID, BAG_BACKPACK)

    zo_callLater(function()
        if guildBankPartialWithdrawal == operation and operation.waitingForWithdrawal then
            local addedCount = GetGuildBankPartialWithdrawalAddedCount(operation)
            FinishGuildBankPartialWithdrawal(operation)
            local message = string.format(
                "Guild-bank partial withdrawal timed out; detected %d of %d withdrawn items in the backpack.",
                addedCount, operation.sourceCount)
            LibTimsUtilities.Messages.UserError(this.LibraryRegistration, message, message)
        end
    end, GUILD_BANK_WITHDRAW_TIMEOUT_MS)

    local transferStarted, transferFailure = ExecuteGuildBankAction("TransferFromGuildBank", sourceSlot)
    if not transferStarted then
        ReportGuildBankTransferFailure(operation, "TransferFromGuildBank", transferFailure,
            "Check your backpack and guild bank before trying again.")
        return
    end
    zo_callLater(function()
        PollGuildBankPartialWithdrawal(operation)
    end, 100)
end

local function SharedCursorOwnsInstruction(instruction)
    return GetCursorContentType() == MOUSE_CONTENT_INVENTORY_ITEM
        and GetCursorBagId() == instruction.sourceBag and GetCursorSlotIndex() == instruction.sourceSlot
end

local function ExecuteTransferInstruction(work, instruction)
    assert(type(instruction.amount) == "number" and instruction.amount > 0, "Invalid chest transfer amount")
    if GetCursorContentType() ~= MOUSE_CONTENT_EMPTY then
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Automatic chest transfer stopped: the cursor is busy.")
        return false, "notAttempted"
    end
    local pickedUp, failure = CallSecureProtected(
        "PickupInventoryItem", instruction.sourceBag, instruction.sourceSlot, instruction.amount)
    if not pickedUp then
        local returned = GetCursorContentType() == MOUSE_CONTENT_EMPTY
            or SharedCursorOwnsInstruction(instruction) and ClearCursor()
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Automatic chest transfer stopped: PickupInventoryItem failed: "
            .. tostring(failure) .. ". Check your backpack and cursor.")
        return false, returned and "failed" or "unconfirmed"
    end
    if not SharedCursorOwnsInstruction(instruction) then
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Automatic chest transfer stopped: pickup cursor ownership is uncertain.")
        return false, "unconfirmed"
    end
    if work.cancelled or not SharedTransferContextIsValid(work) then
        if ClearCursor() then return false, "notAttempted" end
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Automatic chest transfer stopped: could not return the item to its source. Check your cursor.")
        return false, "unconfirmed"
    end
    local placed
    placed, failure = CallSecureProtected("PlaceInTransfer", instruction.targetBag)
    if not placed then
        local returned = SharedCursorOwnsInstruction(instruction) and ClearCursor()
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Automatic chest transfer stopped: PlaceInTransfer failed: "
            .. tostring(failure) .. ". Check your backpack and cursor.")
        return false, returned and "failed" or "unconfirmed"
    end
    if SharedCursorOwnsInstruction(instruction) then
        local returned = ClearCursor()
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Automatic chest transfer stopped: the item was not accepted. Check your backpack and cursor.")
        return false, returned and "failed" or "unconfirmed"
    end
    if GetCursorContentType() ~= MOUSE_CONTENT_EMPTY then
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Automatic chest transfer stopped: placement cursor ownership is uncertain.")
        return false, "unconfirmed"
    end
    return true
end

FinishSharedTransfer = function(work, canScan, refresh)
    if sharedTransferWork ~= work then return end
    sharedTransferWork = nil
    local failed, unconfirmed = work.failedCount, work.unconfirmedCount
    local contents
    if work.submittedCount > 0 and canScan then
        contents = this.InventoryScanner.GetBagContents({ BAG_BACKPACK, work.bagId })
        local unsettled = work.settleTimedOut or work.cancelled and work.lastSubmittedMs
            and GetGameTimeMilliseconds() < TransferReadyAt(work)
        local remaining = {}
        for _, item in ipairs(contents) do
            if item.bagId == BAG_BACKPACK then
                local uniqueId = GetTransferUniqueId(item.bagId, item.slotIndex)
                if uniqueId then remaining[uniqueId] = item end
            end
        end
        for _, source in ipairs(work.sources) do
            if source.submittedCount > 0 then
                local item = source.uniqueId and remaining[source.uniqueId]
                local moved
                if type(source.uniqueId) ~= "string" or source.uniqueId == "" then
                    moved = nil
                elseif item and item.itemId == source.itemId and item.link == source.itemLink then
                    local difference = source.initialCount - item.count
                    if difference >= 0 and difference <= source.submittedCount then moved = difference end
                elseif not item and source.submittedCount == source.initialCount then
                    moved = source.submittedCount
                end
                if moved == nil then
                    unconfirmed = unconfirmed + source.submittedCount
                else
                    local outstanding = source.submittedCount - moved
                    if unsettled then
                        unconfirmed = unconfirmed + outstanding
                    else
                        failed = failed + outstanding
                    end
                end
            end
        end
    elseif work.submittedCount > 0 then
        unconfirmed = unconfirmed + work.submittedCount
    end
    local notAttempted = work.totalCount - work.attemptedCount
    lastItemTransferResult = {
        direction = "deposit",
        transferredCount = work.totalCount - failed - unconfirmed - notAttempted,
        failedCount = failed, unconfirmedCount = unconfirmed, notAttemptedCount = notAttempted,
    }
    if refresh then this.RefreshItemTransfersPanel(contents) end
end

local function WaitForSharedTransferSettlement(work)
    if sharedTransferWork ~= work or not SharedTransferIsActive() then return end
    local now = GetGameTimeMilliseconds()
    local readyAt = TransferReadyAt(work)
    if now >= readyAt or now >= work.lastSubmittedMs + TRANSFER_MAX_SETTLE_MS then
        work.settleTimedOut = now < readyAt
        FinishSharedTransfer(work, true, true)
    else
        zo_callLater(function() WaitForSharedTransferSettlement(work) end,
            math.min(readyAt, work.lastSubmittedMs + TRANSFER_MAX_SETTLE_MS) - now)
    end
end

local function CompleteSharedTransfer(work)
    if work.lastSubmittedMs then
        WaitForSharedTransferSettlement(work)
    else
        FinishSharedTransfer(work, true, true)
    end
end

local function ProcessTransferQueue(work, index)
    if sharedTransferWork ~= work then return end
    if not SharedTransferContextIsValid(work) then
        work.cancelled = true
        FinishSharedTransfer(work, false, false)
        return
    end

    if index > #work.queue then
        CompleteSharedTransfer(work)
        return
    end

    local instruction = work.queue[index]
    work.inMove = true
    local submitted, outcome = ExecuteTransferInstruction(work, instruction)
    work.inMove = false
    if outcome ~= "notAttempted" then work.attemptedCount = work.attemptedCount + instruction.amount end
    if submitted then
        instruction.source.submittedCount = instruction.source.submittedCount + instruction.amount
        work.submittedCount = work.submittedCount + instruction.amount
        work.lastSubmittedMs = GetGameTimeMilliseconds()
    elseif outcome == "failed" then
        work.failedCount = work.failedCount + instruction.amount
    elseif outcome == "unconfirmed" then
        work.unconfirmedCount = work.unconfirmedCount + instruction.amount
    end
    if work.cancelled or not SharedTransferContextIsValid(work) then
        work.cancelled = true
        FinishSharedTransfer(work, SharedTransferContextIsValid(work), false)
        return
    end
    this.RefreshItemTransferStatus()
    if not submitted then
        CompleteSharedTransfer(work)
        return
    end

    local delay = (this.accountWide and this.accountWide.bankItemDelay) or 100
    zo_callLater(function() ProcessTransferQueue(work, index + 1) end, delay)
end

local function StartSharedTransferQueue(queue)
    if TransferWorkIsBusy() then
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Another storage transfer is already in progress.")
        return false
    end
    if not this.ShowAutomaticItemTransfers() then return false end
    local totalCount = 0
    for _, instruction in ipairs(queue) do totalCount = totalCount + instruction.amount end
    local sources, seenSources = {}, {}
    for _, instruction in ipairs(queue) do
        if not seenSources[instruction.source] then
            sources[#sources + 1] = instruction.source
            seenSources[instruction.source] = true
        end
    end
    local work = { queue = queue, sources = sources, bagId = GetBankingBag(),
        attemptedCount = 0, totalCount = totalCount, submittedCount = 0, failedCount = 0, unconfirmedCount = 0 }
    lastItemTransferResult = nil
    sharedTransferWork = work
    this.ClearPendingCapacityNotifications()
    this.RefreshItemTransfersPanel()
    ProcessTransferQueue(work, 1)
    return true
end

------------------------------------------------------------------
-- 3. Local Stack Merging Helpers
------------------------------------------------------------------
local function GetHouseChestName(bankType)
    local collectibleId = GetCollectibleForHouseBankBag(bankType)
    if not collectibleId or collectibleId == 0 then return nil end

    local nickname = GetCollectibleNickname(collectibleId)
    if nickname and nickname ~= "" then return nickname end

    return GetCollectibleName(collectibleId)
end

local function MapBagContentsByName(bagId)   
    local slotMap = {}
    local contents = this.InventoryScanner.GetBagContents({ bagId })

    d(string.format("[IC Debug] MapBagContentsByName scanning bag ID: %d (Total items found: %d)", bagId, #contents))

    for _, itemData in ipairs(contents) do
        local itemName = GetItemLinkName(itemData.link)
        if itemName then
            d(string.format("[IC Debug]   -> Found item: '%s' (Slot: %d, Count: %d/%d)", itemName, itemData.slotIndex, itemData.count, itemData.maxCount))
            slotMap[itemName] = slotMap[itemName] or { slots = {} }

            table.insert(slotMap[itemName].slots, {
                slotIndex    = itemData.slotIndex,
                currentCount = itemData.count,
                maxCount     = itemData.maxCount,
            })
        end
    end

    return slotMap
end

local function BuildChestMergePlan(containerBagId)
    local chestMap = MapBagContentsByName(containerBagId)
    local backpackMap = MapBagContentsByName(BAG_BACKPACK)

    local commonItems = {}
    for itemName, backpackEntry in pairs(backpackMap) do
        if chestMap[itemName] then
            commonItems[itemName] = backpackEntry
        end
    end

    local mergePlan = {}

    for itemName, backpackEntry in pairs(commonItems) do
        local chestEntry = chestMap[itemName]

        for _, backpackSlot in ipairs(backpackEntry.slots) do
            local remainingSourceCount = backpackSlot.currentCount
            local viableTargets = {}

            for _, chestSlot in ipairs(chestEntry.slots) do
                local availableSpace = chestSlot.maxCount - chestSlot.currentCount
                if availableSpace > 0 then
                    local amountToTransfer = math.min(remainingSourceCount, availableSpace)
                    table.insert(viableTargets, {
                        targetSlotIndex = chestSlot.slotIndex,
                        transferAmount  = amountToTransfer,
                    })

                    remainingSourceCount = remainingSourceCount - amountToTransfer
                    if remainingSourceCount <= 0 then break end
                end
            end

            if #viableTargets > 0 then
                table.insert(mergePlan, {
                    itemName          = itemName,
                    backpackSlotIndex = backpackSlot.slotIndex,
                    sourceCount       = backpackSlot.currentCount,
                    targets           = viableTargets,
                })
            end
        end
    end

    return mergePlan
end

local function QueueChestMergeInstructions(containerBagId)
    local mergePlan  = BuildChestMergePlan(containerBagId)
    local queue      = {}

    for _, planEntry in ipairs(mergePlan) do
        local slot = planEntry.backpackSlotIndex
        local source = {
            initialCount = planEntry.sourceCount,
            itemId = GetItemId(BAG_BACKPACK, slot),
            itemLink = GetItemLink(BAG_BACKPACK, slot),
            uniqueId = GetTransferUniqueId(BAG_BACKPACK, slot),
            submittedCount = 0,
        }
        for _, target in ipairs(planEntry.targets) do
            table.insert(queue, {
                sourceBag  = BAG_BACKPACK,
                sourceSlot = slot,
                targetBag  = containerBagId,
                amount     = target.transferAmount,
                source     = source,
            })
        end
    end

    return queue
end

------------------------------------------------------------------
-- 4. Local Target Slot Finder
------------------------------------------------------------------
local function FindTargetSlotForItem(targetBag, sourceBag, sourceSlot, amount)
    local itemLink = GetItemLink(sourceBag, sourceSlot)
    if not itemLink or itemLink == "" then return nil end

    local itemName = GetItemLinkName(itemLink)
    local bagSize = GetBagSize(targetBag)

    -- Pass 1: Look for an existing stack of the same item with available capacity
    for slotIndex = 0, bagSize - 1 do
        local slotLink = GetItemLink(targetBag, slotIndex)
        if slotLink and slotLink ~= "" then
            if GetItemLinkName(slotLink) == itemName then
                local currentCount, maxCount = GetSlotStackSize(targetBag, slotIndex)
                if currentCount < maxCount and (not amount or maxCount - currentCount >= amount) then
                    return slotIndex
                end
            end
        end
    end

    -- Pass 2: Fallback to the first empty slot
    return FindFirstEmptySlotInBag(targetBag)
end

local function ReportContextStorageWithdrawalFailure(operation, reason)
    if contextStorageWithdrawal ~= operation then return end
    contextStorageWithdrawal = nil

    local movedCount = operation.requestedAmount - operation.remainingAmount
    local message
    if movedCount > 0 then
        message = string.format(
            "Storage withdrawal stopped; %d of %d items were confirmed moved before the failure: %s. Check your backpack and source storage.",
            movedCount, operation.requestedAmount, reason)
    else
        message = string.format("Storage withdrawal failed: %s. Check your backpack and source storage.", reason)
    end
    LibTimsUtilities.Messages.UserError(this.LibraryRegistration, message, message)
end

local SendNextContextStorageWithdrawalBatch

local function PollContextStorageWithdrawal(operation)
    if contextStorageWithdrawal ~= operation then return end
    if IsGuildBankOpen() then
        ReportContextStorageWithdrawalFailure(operation, "the guild bank opened")
        return
    end

    local itemId = GetItemId(operation.sourceBag, operation.sourceSlot)
    local itemLink = GetItemLink(operation.sourceBag, operation.sourceSlot)
    local currentCount = select(2, GetItemInfo(operation.sourceBag, operation.sourceSlot))
    local sourceIsEmpty = itemId == nil and currentCount == 0
    if (itemId ~= operation.itemId or itemLink ~= operation.expectedItemLink) and not sourceIsEmpty then
        ReportContextStorageWithdrawalFailure(operation, "the source stack changed")
        return
    end
    if sourceIsEmpty then currentCount = 0 end
    if not currentCount then
        ReportContextStorageWithdrawalFailure(operation, "the source stack changed")
        return
    end

    local sourceMovedCount = operation.batchStartCount - currentCount
    local backpackMovedCount =
        GetTotalItemCountById(BAG_BACKPACK, operation.itemId) - operation.batchStartBackpackCount
    if sourceMovedCount < 0 or sourceMovedCount > operation.batchAmount
        or backpackMovedCount < 0 or backpackMovedCount > operation.batchAmount then
        ReportContextStorageWithdrawalFailure(operation, "the source count changed unexpectedly")
        return
    end

    if sourceMovedCount > 0 and sourceMovedCount == backpackMovedCount then
        operation.remainingAmount = operation.remainingAmount - sourceMovedCount
        operation.expectedCount = currentCount
        if operation.remainingAmount == 0 then
            contextStorageWithdrawal = nil
            LibTimsUtilities.Messages.UserMessage(this.LibraryRegistration, operation.moveText, operation.moveText)
            return
        end
        if not SendNextContextStorageWithdrawalBatch(operation) then return end
        return
    end

    operation.pollElapsedMs = operation.pollElapsedMs + CONTEXT_STORAGE_TRANSFER_POLL_MS
    if operation.pollElapsedMs >= CONTEXT_STORAGE_TRANSFER_TIMEOUT_MS then
        ReportContextStorageWithdrawalFailure(operation, "the transfer timed out")
        return
    end

    zo_callLater(function()
        PollContextStorageWithdrawal(operation)
    end, CONTEXT_STORAGE_TRANSFER_POLL_MS)
end

SendNextContextStorageWithdrawalBatch = function(operation)
    if contextStorageWithdrawal ~= operation then return false end
    if IsGuildBankOpen() then
        ReportContextStorageWithdrawalFailure(operation, "the guild bank opened")
        return false
    end

    local itemId = GetItemId(operation.sourceBag, operation.sourceSlot)
    local itemLink = GetItemLink(operation.sourceBag, operation.sourceSlot)
    local currentCount = select(2, GetItemInfo(operation.sourceBag, operation.sourceSlot))
    if itemId ~= operation.itemId or itemLink ~= operation.expectedItemLink
        or currentCount ~= operation.expectedCount then
        ReportContextStorageWithdrawalFailure(operation, "the source stack changed")
        return false
    end

    operation.batchAmount = math.min(operation.remainingAmount, CONTEXT_STORAGE_TRANSFER_BATCH_SIZE)
    local targetSlot = FindTargetSlotForItem(
        BAG_BACKPACK, operation.sourceBag, operation.sourceSlot, operation.batchAmount)
    if not targetSlot then
        if operation.remainingAmount == operation.requestedAmount then
            contextStorageWithdrawal = nil
            ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, SI_INVENTORY_ERROR_INVENTORY_FULL)
        else
            ReportContextStorageWithdrawalFailure(operation, "there is no backpack space for the next stack")
        end
        return false
    end

    operation.batchStartCount = currentCount
    operation.batchStartBackpackCount = GetTotalItemCountById(BAG_BACKPACK, operation.itemId)
    operation.pollElapsedMs = 0
    local started, failure = CallSecureProtected("RequestMoveItem",
        operation.sourceBag, operation.sourceSlot, BAG_BACKPACK, targetSlot, operation.batchAmount)
    if not started then
        ReportContextStorageWithdrawalFailure(operation, "RequestMoveItem failed: " .. tostring(failure))
        return false
    end

    zo_callLater(function()
        PollContextStorageWithdrawal(operation)
    end, CONTEXT_STORAGE_TRANSFER_POLL_MS)
    return true
end

function this.GetItemTransferContext()
    if not IsBankOpen() or IsGuildBankOpen() then return nil end
    local bagId = GetBankingBag()
    if bagId == BAG_BANK or bagId == BAG_SUBSCRIBER_BANK then
        return { key = "bank", bagId = bagId }
    end
    if type(bagId) == "number" and IsHouseBankBag(bagId) then
        return { key = "houseBank", bagId = bagId }
    end
    return nil
end

local function SameTransferContext(context)
    local current = this.GetItemTransferContext()
    return current ~= nil and context ~= nil
        and current.key == context.key and current.bagId == context.bagId
end

local function GetTransferRule(profile, ruleKey, context)
    if profile ~= this.GetSettingsProfile() or not SameTransferContext(context) then return nil end
    local rule = this.GetRuntimeRules()[ruleKey]
    local base = this.preLoadedRulesets[ruleKey]
    if not rule or ruleKey == "miscellaneous" or rule.isVirtual
        or (base and base.isVirtual) or not rule.transferEnabled or rule.isInactive then
        return nil
    end
    return rule
end

local function GetTransferBags(direction, context)
    assert(direction == "deposit" or direction == "withdraw", "Invalid transfer direction")
    if direction == "deposit" then return { BAG_BACKPACK }, context.bagId end
    if context.key == "bank" then return { BAG_BANK, BAG_SUBSCRIBER_BANK }, BAG_BACKPACK end
    return { context.bagId }, BAG_BACKPACK
end

local function GroupTransferCandidate(rule, direction, targetBag, item)
    if item.count <= 0
        or direction == "deposit" and IsItemStolen(item.bagId, item.slotIndex)
        or not this.ItemMatchesRuntimeRule(item.link, rule, item.bagId, item.slotIndex) then
        return nil
    end
    local uniqueId = GetTransferUniqueId(item.bagId, item.slotIndex)
    if type(uniqueId) ~= "string" or uniqueId == "" then return nil end
    return {
        sourceBag = item.bagId, sourceSlot = item.slotIndex, targetBag = targetBag,
        itemId = item.itemId, itemLink = item.link, uniqueId = uniqueId,
        count = item.count, amount = item.count,
    }
end

function this.GetGroupTransferSlotCandidate(profile, ruleKey, direction, context, item)
    local rule = GetTransferRule(profile, ruleKey, context)
    if not rule then return nil end
    local sourceBags, targetBag = GetTransferBags(direction, context)
    for _, bag in ipairs(sourceBags) do
        if bag == item.bagId then return GroupTransferCandidate(rule, direction, targetBag, item) end
    end
end

function this.CollectGroupTransferCandidates(profile, ruleKey, direction, context)
    assert(direction == "deposit" or direction == "withdraw", "Invalid transfer direction")
    local rule = GetTransferRule(profile, ruleKey, context)
    if not rule then return {}, 0 end
    local sourceBags, targetBag = GetTransferBags(direction, context)
    local candidates, seen, total = {}, {}, 0
    for _, item in ipairs(this.InventoryScanner.GetBagContents(sourceBags)) do
        local slotKey = tostring(item.bagId) .. ":" .. tostring(item.slotIndex)
        if not seen[slotKey] then
            local candidate = GroupTransferCandidate(rule, direction, targetBag, item)
            if candidate then
                seen[slotKey] = true
                candidates[#candidates + 1] = candidate
                total = total + candidate.count
            end
        end
    end
    return candidates, total
end

local function CopyTransferValue(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, entry in pairs(value) do copy[key] = CopyTransferValue(entry) end
    return copy
end

local function TransferRuleMembership(rule)
    return {
        patterns = rule.patterns,
        compiledPatterns = rule.compiledPatterns,
        compiledExcludedPatterns = rule.compiledExcludedPatterns,
        markerConditions = rule.markerConditions,
        itemFilters = rule.itemFilters,
        markerKey = rule.markerKey,
        markerId = rule.markerId,
        slotMatcher = rule.slotMatcher,
    }
end

local function GroupTransferStillValid(operation)
    local rule = GetTransferRule(operation.profile, operation.ruleKey, operation.context)
    if not rule or operation.profile.trackedRules[operation.ruleKey] ~= operation.savedRule then
        return false
    end
    return LibTimsUtilities.ValuesEqual(operation.membership, TransferRuleMembership(rule))
end

local function CursorIsEmpty()
    return GetCursorContentType() == MOUSE_CONTENT_EMPTY
end

local function CursorOwnsCandidate(candidate)
    return GetCursorContentType() == MOUSE_CONTENT_INVENTORY_ITEM
        and GetCursorBagId() == candidate.sourceBag and GetCursorSlotIndex() == candidate.sourceSlot
end

local function CandidateStillMatches(operation, candidate)
    local bag, slot = candidate.sourceBag, candidate.sourceSlot
    return GetItemId(bag, slot) == candidate.itemId
        and GetItemLink(bag, slot) == candidate.itemLink
        and select(2, GetItemInfo(bag, slot)) == candidate.count
        and GetTransferUniqueId(bag, slot) == candidate.uniqueId
        and (operation.direction ~= "deposit" or not IsItemStolen(bag, slot))
        and this.ItemMatchesRuntimeRule(candidate.itemLink,
            this.GetRuntimeRules()[operation.ruleKey], bag, slot)
end

local function AddDiagnosticFailure(operation, candidates, candidate)
    if #candidates < 100 then
        candidates[#candidates + 1] = candidate
    else
        operation.diagnostics.omitted = operation.diagnostics.omitted + 1
    end
end

local function RecordGroupTransferDiagnostics(operation, failedCandidates, failed, unconfirmed, notAttempted, reason)
    if not operation.diagnostics then return end
    local details = {}
    for _, candidate in ipairs(failedCandidates) do
        details[#details + 1] = string.format(
            "source=%s:%s item=%s unique=%s requested=%d outcome=%s submittedMs=%s finalSource=%s:%s finalSourceCount=%s",
            tostring(candidate.sourceBag), tostring(candidate.sourceSlot), tostring(candidate.itemId),
            tostring(candidate.uniqueId), candidate.count, candidate.rejected and "rejected" or "submitted",
            tostring(candidate.submittedMs), tostring(candidate.finalSourceBag or candidate.sourceBag),
            tostring(candidate.finalSourceSlot or candidate.sourceSlot), tostring(candidate.finalSourceCount))
    end
    local label = string.format("group=%s direction=%s startedMs=%d",
        operation.ruleKey, operation.direction, operation.diagnostics.startedMs)
    this.DiagnosticLog.Event("groupTransfer", string.format(
        "%s delay=%d attempted=%d submitted=%d failed=%d unconfirmed=%d notAttempted=%d observedStacks=%d omittedStacks=%d lastSubmittedMs=%s lastEventMs=%s settleTimedOut=%s reason=%s",
        label, operation.diagnostics.delay, operation.attemptedCount, operation.submittedCount,
        failed, unconfirmed, notAttempted, #failedCandidates, operation.diagnostics.omitted,
        tostring(operation.lastSubmittedMs), tostring(operation.lastInventoryEventMs),
        tostring(operation.settleTimedOut == true), tostring(reason)), details)
    if #failedCandidates == 0 then return end
    for _, delay in ipairs({ 250, 1000 }) do
        zo_callLater(function()
            if not this.DiagnosticLog.IsEnabled() then return end
            if not SameTransferContext(operation.context) then
                this.DiagnosticLog.Event("groupTransferObservation",
                    string.format("%s after=%dms storage changed", label, delay))
                return
            end
            local observations = {}
            for _, candidate in ipairs(failedCandidates) do
                local bag = candidate.finalSourceBag or candidate.sourceBag
                local slot = candidate.finalSourceSlot or candidate.sourceSlot
                local itemId = GetItemId(bag, slot)
                local uniqueId = itemId and itemId > 0 and GetTransferUniqueId(bag, slot) or nil
                local count = select(2, GetItemInfo(bag, slot))
                observations[#observations + 1] = string.format(
                    "source=%s:%s expectedItem=%s expectedUnique=%s currentItem=%s currentUnique=%s currentCount=%s",
                    tostring(bag), tostring(slot), tostring(candidate.itemId), tostring(candidate.uniqueId),
                    tostring(itemId), tostring(uniqueId), tostring(count))
            end
            this.DiagnosticLog.Event("groupTransferObservation",
                string.format("%s after=%dms", label, delay), observations)
        end, delay)
    end
end

local function FinishGroupTransfer(operation, reason)
    if groupTransfer ~= operation then return end
    groupTransfer = nil
    local failed = operation.failedCount
    local unconfirmed = operation.attemptedCount - operation.submittedCount - operation.failedCount
    local unsettled = operation.settleTimedOut or (reason ~= nil and operation.submittedCount > 0
        and GetGameTimeMilliseconds() < TransferReadyAt(operation))
    local failedCandidates = {}
    if operation.diagnostics then
        for _, candidate in ipairs(operation.candidates) do
            if candidate.rejected then AddDiagnosticFailure(operation, failedCandidates, candidate) end
        end
    end
    local contents
    if SameTransferContext(operation.context) then
        local bags = { BAG_BACKPACK }
        if operation.context.key == "bank" then
            bags[#bags + 1], bags[#bags + 2] = BAG_BANK, BAG_SUBSCRIBER_BANK
        else
            bags[#bags + 1] = operation.context.bagId
        end
        contents = this.InventoryScanner.GetBagContents(bags)
        local remaining = {}
        for _, item in ipairs(contents) do
            local uniqueId = GetTransferUniqueId(item.bagId, item.slotIndex)
            if uniqueId then
                for _, sourceBag in ipairs(operation.sourceBags) do
                    if item.bagId == sourceBag then remaining[uniqueId] = item; break end
                end
            end
        end
        for _, candidate in ipairs(operation.candidates) do
            if candidate.submitted then
                local item = remaining[candidate.uniqueId]
                if item and item.itemId == candidate.itemId and item.link == candidate.itemLink then
                    local remainingCount = math.min(item.count, candidate.count)
                    if unsettled then
                        unconfirmed = unconfirmed + remainingCount
                    else
                        failed = failed + remainingCount
                    end
                    if operation.diagnostics then
                        candidate.finalSourceBag, candidate.finalSourceSlot = item.bagId, item.slotIndex
                        candidate.finalSourceCount = item.count
                        AddDiagnosticFailure(operation, failedCandidates, candidate)
                    end
                end
            end
        end
    else
        unconfirmed = unconfirmed + operation.submittedCount
    end
    local notAttempted = operation.totalCount - operation.attemptedCount
    RecordGroupTransferDiagnostics(operation, failedCandidates, failed, unconfirmed, notAttempted, reason)
    if failed > 0 or unconfirmed > 0 or notAttempted > 0 or reason then
        local message = string.format("Item transfer: %d failed; %d unconfirmed; %d not attempted%s. Check storage before retrying.",
            failed, unconfirmed, notAttempted, reason and (" (" .. reason .. ")") or "")
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, message, message)
    end
    lastItemTransferResult = {
        direction = operation.direction,
        transferredCount = operation.totalCount - failed - unconfirmed - notAttempted,
        failedCount = failed, unconfirmedCount = unconfirmed, notAttemptedCount = notAttempted,
    }
    this.RefreshItemTransfersPanel(contents)
end

function this.GetGroupItemTransferProgress()
    local operation = groupTransfer
    if not operation then return nil end
    return {
        attemptedCount = operation.attemptedCount, totalCount = operation.totalCount,
        candidates = operation.candidates,
        failedCount = operation.failedCount, direction = operation.direction,
        profile = operation.profile, ruleKey = operation.ruleKey,
        cancelled = operation.cancelled ~= nil,
    }
end

function this.GetLastItemTransferResult()
    return lastItemTransferResult
end

function this.NoteItemTransferInventoryUpdate(bagId)
    local operation = groupTransfer
    if operation and (bagId == nil or bagId == BAG_BACKPACK or bagId == operation.context.bagId
        or operation.context.key == "bank" and (bagId == BAG_BANK or bagId == BAG_SUBSCRIBER_BANK)) then
        operation.lastInventoryEventMs = GetGameTimeMilliseconds()
    end
    local work = sharedTransferWork
    if work and (bagId == nil or bagId == BAG_BACKPACK or bagId == work.bagId) then
        work.lastInventoryEventMs = GetGameTimeMilliseconds()
    end
end

function this.CancelGroupItemTransfers(reason)
    local operation = groupTransfer
    if not operation or operation.cancelled then return end
    operation.cancelled = reason or "cancelled"
    if not operation.inMove then FinishGroupTransfer(operation, operation.cancelled) end
end

local ProcessNextGroupTransfer

local function WaitForGroupTransferSettlement(operation)
    if groupTransfer ~= operation then return end
    if operation.cancelled then FinishGroupTransfer(operation, operation.cancelled); return end
    if not GroupTransferStillValid(operation) then
        FinishGroupTransfer(operation, "storage, profile or group changed")
        return
    end
    local now = GetGameTimeMilliseconds()
    local readyAt = TransferReadyAt(operation)
    if now >= readyAt then
        FinishGroupTransfer(operation)
    elseif now >= operation.settleDeadlineMs then
        operation.settleTimedOut = true
        FinishGroupTransfer(operation)
    else
        zo_callLater(function() WaitForGroupTransferSettlement(operation) end,
            math.min(readyAt, operation.settleDeadlineMs) - now)
    end
end

local function ContinueGroupTransfer(operation)
    operation.inMove = false
    this.RefreshItemTransfersPanel()
    if groupTransfer ~= operation then return end
    if operation.cancelled then
        FinishGroupTransfer(operation, operation.cancelled)
    else
        zo_callLater(function() ProcessNextGroupTransfer(operation) end, this.accountWide.bankItemDelay)
    end
end

ProcessNextGroupTransfer = function(operation)
    if groupTransfer ~= operation then return end
    if operation.cancelled then FinishGroupTransfer(operation, operation.cancelled); return end
    if not GroupTransferStillValid(operation) then
        FinishGroupTransfer(operation, "storage, profile or group changed")
        return
    end
    local candidate = operation.candidates[operation.index]
    if not candidate then
        if operation.submittedCount == 0 then
            FinishGroupTransfer(operation)
        else
            operation.settleDeadlineMs = operation.lastSubmittedMs + TRANSFER_MAX_SETTLE_MS
            WaitForGroupTransferSettlement(operation)
        end
        return
    end
    if not CandidateStillMatches(operation, candidate) then
        FinishGroupTransfer(operation, "source stack or membership changed")
        return
    end
    if not CursorIsEmpty() then FinishGroupTransfer(operation, "cursor is busy"); return end
    operation.inMove = true
    candidate.attempted = true
    operation.attemptedCount = operation.attemptedCount + candidate.count
    local pickedUp = CallSecureProtected("PickupInventoryItem",
        candidate.sourceBag, candidate.sourceSlot, candidate.count)
    if not CursorOwnsCandidate(candidate) then
        if not pickedUp and CursorIsEmpty() then
            candidate.rejected = true
            operation.failedCount = operation.failedCount + candidate.count
            operation.index = operation.index + 1
            ContinueGroupTransfer(operation)
        else
            FinishGroupTransfer(operation, "pickup cursor ownership is uncertain")
        end
        return
    end
    if groupTransfer ~= operation or operation.cancelled or not GroupTransferStillValid(operation) then
        local cleared = ClearCursor()
        if cleared then
            candidate.attempted = false
            operation.attemptedCount = operation.attemptedCount - candidate.count
        end
        FinishGroupTransfer(operation, cleared and (operation.cancelled or "storage, profile or group changed")
            or "could not return the picked-up item to its source")
        return
    end
    if not pickedUp then
        if not ClearCursor() then
            FinishGroupTransfer(operation, "could not return the rejected item to its source")
            return
        end
        candidate.rejected = true
        operation.failedCount = operation.failedCount + candidate.count
        operation.index = operation.index + 1
        ContinueGroupTransfer(operation)
        return
    end
    local placed, failure = CallSecureProtected("PlaceInTransfer", candidate.targetBag)
    if not placed and not CursorOwnsCandidate(candidate) then
        local reason = CursorIsEmpty()
            and ("PlaceInTransfer failed: " .. tostring(failure))
            or ("PlaceInTransfer failed; placement cursor ownership is uncertain: " .. tostring(failure))
        FinishGroupTransfer(operation, reason)
        return
    end
    if CursorOwnsCandidate(candidate) then
        if not ClearCursor() then
            FinishGroupTransfer(operation, "could not return the rejected item to its source")
            return
        end
        candidate.rejected = true
        operation.failedCount = operation.failedCount + candidate.count
        operation.index = operation.index + 1
        ContinueGroupTransfer(operation)
    elseif not CursorIsEmpty() then
        FinishGroupTransfer(operation, "placement cursor ownership is uncertain")
    else
        candidate.submitted = true
        operation.lastSubmittedMs = GetGameTimeMilliseconds()
        if operation.diagnostics then candidate.submittedMs = operation.lastSubmittedMs end
        operation.submittedCount = operation.submittedCount + candidate.count
        operation.index = operation.index + 1
        ContinueGroupTransfer(operation)
    end
end

function this.QueueGroupItemTransfers(profile, ruleKey, direction, context)
    if TransferWorkIsBusy() then
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Another storage transfer is already in progress.")
        return false
    end
    local candidates, total = this.CollectGroupTransferCandidates(profile, ruleKey, direction, context)
    if #candidates == 0 then return false end
    local rule = GetTransferRule(profile, ruleKey, context)
    local sourceBags = GetTransferBags(direction, context)
    local operation = {
        profile = profile, ruleKey = ruleKey, direction = direction,
        context = { key = context.key, bagId = context.bagId },
        savedRule = profile.trackedRules[ruleKey],
        membership = CopyTransferValue(TransferRuleMembership(rule)),
        candidates = candidates, totalCount = total, attemptedCount = 0, submittedCount = 0, failedCount = 0,
        index = 1, sourceBags = sourceBags,
    }
    if this.DiagnosticLog.IsEnabled() then
        operation.diagnostics = { startedMs = GetGameTimeMilliseconds(), delay = this.accountWide.bankItemDelay,
            omitted = 0 }
    end
    lastItemTransferResult = nil
    groupTransfer = operation
    this.ClearPendingCapacityNotifications()
    this.RefreshItemTransfersPanel()
    ProcessNextGroupTransfer(operation)
    return true
end

------------------------------------------------------------------
-- 5. Exported Module Endpoints (this.*)
------------------------------------------------------------------

local function TrackContextTransfer(sourceBag, sourceSlot, itemLink, sourceCount)
    local work = { elapsed = 0 }
    contextTransferWork = work
    local function Poll()
        if contextTransferWork ~= work then return end
        local count = select(2, GetItemInfo(sourceBag, sourceSlot))
        if GetItemLink(sourceBag, sourceSlot) ~= itemLink or count ~= sourceCount
            or work.elapsed >= CONTEXT_STORAGE_TRANSFER_TIMEOUT_MS then
            contextTransferWork = nil
            return
        end
        work.elapsed = work.elapsed + CONTEXT_STORAGE_TRANSFER_POLL_MS
        zo_callLater(Poll, CONTEXT_STORAGE_TRANSFER_POLL_MS)
    end
    zo_callLater(Poll, CONTEXT_STORAGE_TRANSFER_POLL_MS)
end

--- Handler invoked when opening a bank or house chest
function this.OnBankOpened(eventCode, bankType)
    local bankName = KNOWN_BANK_NAMES[bankType]
    
    if not bankName then 
        if this.accountWide.debugEnabled then 
            LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Bank ID " .. bankType .. " is not in the list of known banks", "Unknown bank! - ID: " .. bankType)
        end
        return
    end 

    if IsHouseBankBag(bankType) then 
        bankName = GetHouseChestName(bankType) or "House Chest"
        
        if this.accountWide then
            this.accountWide.houseBankNames = this.accountWide.houseBankNames or {}
            this.accountWide.houseBankNames[bankType] = bankName
        end

        if not this.accountWide or this.accountWide.autoMergeChests ~= false then
            if not TransferWorkIsBusy() then
                local queue = QueueChestMergeInstructions(bankType)
                if #queue > 0 then
                    StartSharedTransferQueue(queue)
                end
            end
        end
    end
    
    if this.accountWide.debugEnabled then
        LibTimsUtilities.Messages.UserMessage(this.LibraryRegistration, "", "Opened " .. bankName)                 
    end
end

function this.StowContextItem(sourceSlot, amount, sourceCount, expectedItemLink, gemmableConfirmed)
    if groupTransfer or SharedTransferIsActive() or contextTransferWork then
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Another storage transfer is already in progress.")
        return
    end
    if contextStorageWithdrawal then
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "A storage withdrawal is already in progress.")
        return
    end
    if IsGuildBankOpen() then return end

    local currentCount = select(2, GetItemInfo(BAG_BACKPACK, sourceSlot))
    local itemLink = GetItemLink(BAG_BACKPACK, sourceSlot)
    if not itemLink or itemLink == "" or currentCount ~= sourceCount
        or itemLink ~= expectedItemLink or amount < 1 or amount > sourceCount then
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "The backpack stack changed before the Craft Bag stow could start.")
        return
    end
    if not HasCraftBagAccess() or not CanItemBeVirtual(BAG_BACKPACK, sourceSlot)
        or IsItemStolen(BAG_BACKPACK, sourceSlot) then
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "This item can no longer be stowed in the Craft Bag.")
        return
    end

    local slotData = SHARED_INVENTORY:GenerateSingleSlotData(BAG_BACKPACK, sourceSlot)
    if not slotData or (slotData.isGemmable and not gemmableConfirmed) then
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "This item requires Craft Bag stow confirmation.")
        return
    end

    local pickedUp, pickupFailure =
        CallSecureProtected("PickupInventoryItem", BAG_BACKPACK, sourceSlot, amount)
    if not pickedUp then
        local message = "Partial Craft Bag stow failed: PickupInventoryItem failed: " .. tostring(pickupFailure)
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, message, message)
        return
    end

    local stowed, stowFailure = CallSecureProtected("PlaceInInventory", BAG_VIRTUAL, 0)
    if not stowed then
        local message = "Partial Craft Bag stow failed: PlaceInInventory failed: " .. tostring(stowFailure)
            .. ". The selected items may still be on your cursor."
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, message, message)
        return
    end
    TrackContextTransfer(BAG_BACKPACK, sourceSlot, itemLink, sourceCount)

    local message = string.format("Stowing x%d %s in Craft Bag", amount, itemLink)
    LibTimsUtilities.Messages.UserMessage(this.LibraryRegistration, message, message)
    PlaySound(SOUNDS.DIALOG_ACCEPT)
end

--- Context Menu single-item or bulk transfer helper
function this.TransferContextItem(sourceBag, sourceSlot, amount, expectedSourceCount, expectedItemLink)
    if groupTransfer or SharedTransferIsActive() or contextTransferWork then
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Another storage transfer is already in progress.")
        return
    end
    if contextStorageWithdrawal then
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "A storage withdrawal is already in progress.")
        return
    end

    local isVirtualStorage = sourceBag == BAG_VIRTUAL or sourceBag == BAG_FURNITURE_VAULT
    if isVirtualStorage then
        if IsGuildBankOpen() then return end
    elseif not IsBankOpen() then
        return
    end

    local currentCount = select(2, GetItemInfo(sourceBag, sourceSlot))
    if not currentCount or currentCount <= 0 then return end
    local itemLink = GetItemLink(sourceBag, sourceSlot)
    if currentCount ~= expectedSourceCount or not itemLink or itemLink == ""
        or itemLink ~= expectedItemLink then
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "The source stack changed before the storage transfer could start.")
        return
    end
    if amount < 1 or amount > currentCount then
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "The requested transfer amount is no longer valid for this stack.")
        return
    end

    local mode = (sourceBag == BAG_BACKPACK) and "Deposit" or "Withdraw"
    local targetBag = (mode == "Deposit") and GetBankingBag() or BAG_BACKPACK
    local targetName = (mode == "Deposit")
        and ((this.accountWide.houseBankNames and this.accountWide.houseBankNames[targetBag]) or "Bank")
        or "Backpack"
    local moveText = string.format("Moving x%d %s to %s", amount, itemLink, targetName)

    if isVirtualStorage then
        local itemId = GetItemId(sourceBag, sourceSlot)
        if not itemLink or itemLink == "" or not itemId or itemId <= 0 then
            LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "The source stack changed before the storage withdrawal could start.")
            return
        end

        local operation = {
            sourceBag = sourceBag,
            sourceSlot = sourceSlot,
            itemId = itemId,
            expectedItemLink = itemLink,
            requestedAmount = amount,
            remainingAmount = amount,
            expectedCount = currentCount,
            moveText = moveText,
        }
        contextStorageWithdrawal = operation
        if not SendNextContextStorageWithdrawalBatch(operation) then return end
        PlaySound(SOUNDS.DIALOG_ACCEPT)
        return
    end

    local targetSlot = FindTargetSlotForItem(
        targetBag, sourceBag, sourceSlot, isVirtualStorage and amount or nil)

    -- Fallback for ESO Plus Subscriber Bank when depositing to standard bank
    if not targetSlot then
        if targetBag == BAG_BANK and IsESOPlusSubscriber() then
            targetBag = BAG_SUBSCRIBER_BANK
            targetSlot = FindTargetSlotForItem(targetBag, sourceBag, sourceSlot)
        elseif targetBag == BAG_SUBSCRIBER_BANK then
            targetBag = BAG_BANK
            targetSlot = FindTargetSlotForItem(targetBag, sourceBag, sourceSlot)
        end
    end

    if not targetSlot then
        local errorStringId = (targetBag == BAG_BACKPACK) and SI_INVENTORY_ERROR_INVENTORY_FULL or SI_INVENTORY_ERROR_BANK_FULL
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, errorStringId)
        return
    end

    local moved, failure = CallSecureProtected("RequestMoveItem", sourceBag, sourceSlot, targetBag, targetSlot, amount)
    if not moved then
        local message = "Storage transfer failed: " .. tostring(failure)
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, message, message)
        return
    end
    TrackContextTransfer(sourceBag, sourceSlot, itemLink, currentCount)

    LibTimsUtilities.Messages.UserMessage(this.LibraryRegistration, moveText, moveText)
    PlaySound(SOUNDS.DIALOG_ACCEPT)
end
