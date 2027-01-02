-- Banking/ChestMerging.lua
-- Tops up the stacks in a house chest from the backpack when it opens.
local this = InventoryCompanion
local state = this.TransferState
local TRANSFER_MAX_SETTLE_MS = state.TRANSFER_MAX_SETTLE_MS
local GetTransferUniqueId = state.GetTransferUniqueId
local TransferReadyAt = state.TransferReadyAt
local TransferWorkIsBusy = state.TransferWorkIsBusy
local SetLastItemTransferResult = state.SetLastItemTransferResult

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

local sharedTransferWork = nil

local FinishSharedTransfer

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
    SetLastItemTransferResult({
        direction = "deposit",
        transferredCount = work.totalCount - failed - unconfirmed - notAttempted,
        failedCount = failed, unconfirmedCount = unconfirmed, notAttemptedCount = notAttempted,
    })
    if refresh then this.Changes.Announce("Transfers", contents) end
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
    this.Changes.Announce("TransferProgress")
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
    SetLastItemTransferResult(nil)
    sharedTransferWork = work
    this.ClearPendingCapacityNotifications()
    this.Changes.Announce("Transfers")
    ProcessTransferQueue(work, 1)
    return true
end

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


    for _, itemData in ipairs(contents) do
        local itemName = GetItemLinkName(itemData.link)
        if itemName then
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

-- Nil when no chest is being filled. Doesn't end a run that is no longer valid, as IsSharedTransferWorkRunning does.
local function GetChestTransferWork()
    return sharedTransferWork
end

local chest = {}
this.ChestMerging = chest
chest.GetChestTransferWork = GetChestTransferWork
