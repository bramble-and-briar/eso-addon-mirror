-- Banking/GroupTransfers.lua
-- Moves the items of a group between the backpack and the bank.
local this = InventoryCompanion
local state = this.TransferState
local TRANSFER_MAX_SETTLE_MS = state.TRANSFER_MAX_SETTLE_MS
local GetTransferUniqueId = state.GetTransferUniqueId
local TransferReadyAt = state.TransferReadyAt
local TransferWorkIsBusy = state.TransferWorkIsBusy
local SetLastItemTransferResult = state.SetLastItemTransferResult

local groupTransfer = nil

function this.IsGroupItemTransferRunning()
    return groupTransfer ~= nil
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
    SetLastItemTransferResult({
        direction = operation.direction,
        transferredCount = operation.totalCount - failed - unconfirmed - notAttempted,
        failedCount = failed, unconfirmedCount = unconfirmed, notAttemptedCount = notAttempted,
    })
    this.Changes.Announce("Transfers", contents)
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
    this.Changes.Announce("Transfers")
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
    SetLastItemTransferResult(nil)
    groupTransfer = operation
    this.ClearPendingCapacityNotifications()
    this.Changes.Announce("Transfers")
    ProcessNextGroupTransfer(operation)
    return true
end

local function GetGroupTransferOperation()
    return groupTransfer
end

local group = {}
this.GroupTransfers = group
group.GetGroupTransferOperation = GetGroupTransferOperation
