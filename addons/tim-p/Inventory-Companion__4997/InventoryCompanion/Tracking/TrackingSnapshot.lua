local this = InventoryCompanion
local prepared = {}
this.TrackingSnapshot = prepared
prepared.state = {
    pendingSlotUpdates = {},
    slotUpdateScheduled = false,
    markerPollRegistered = false,
    trackerRefreshGeneration = 0,
}
local snapshotState = prepared.state
local inventoryTraceLimit = 1024

local function CopyTrackedItems(items)
    local copy = {}
    for itemId, data in pairs(items) do copy[itemId] = data end
    return copy
end

local function SameTrackedItemKeys(left, right)
    for itemId in pairs(left) do
        if right[itemId] == nil then return false end
    end
    for itemId in pairs(right) do
        if left[itemId] == nil then return false end
    end
    return true
end

local function TrackerNeedsSnapshot()
    return this.GetPanelSettings("Tracker").showTrackedItemsPanel ~= false
end

function prepared.HasSummaryConsumer()
    if this.SettingsVersion < 17 or this.GetPanelSettings("Currency").showCurrencyPanel == false then return false end
    for _, rule in pairs(this.GetRuntimeRules()) do
        if rule.summary and not rule.display.isHidden and not rule.isInactive then return true end
    end
    return false
end

function prepared.HasConsumers()
    return TrackerNeedsSnapshot() or prepared.HasSummaryConsumer()
end

function prepared.GetGroupIcon(group, groupKey, show)
    if groupKey == "miscellaneous" then return "EsoUI/Art/Tooltips/icon_bag.dds" end
    assert(show == "bag" or show == "bank" or show == "both", "Invalid Summary group location")
    local bestIcon, bestLink, highestQuality
    for _, item in pairs(group.items) do
        local count = show == "bag" and item.bagCount
            or show == "bank" and item.bankCount - item.bagCount or item.bankCount
        if count > 0 then
            local quality = GetItemLinkQuality(item.link) or 0
            if highestQuality == nil or quality > highestQuality
                or quality == highestQuality and item.link < bestLink then
                bestIcon, bestLink, highestQuality = item.icon, item.link, quality
            end
        end
    end
    return bestIcon or "/esoui/art/quickslots/quickslot_emptyslot.dds"
end

function prepared.DescribeSlotRecord(record)
    if not record then return "empty" end
    return string.format("%s x%s", tostring(record.itemData.itemId), tostring(record.itemData.count))
end

function prepared.IndexedSlot(index, bagId, slot)
    local bag = index and index.bags[bagId]
    return bag and bag.slots[slot]
end

function prepared.TraceInventory(phase, bagId, slot, before, after, detail)
    if not this.DiagnosticLog.IsEnabled() then
        snapshotState.inventoryTrace = nil
        return
    end
    local revision = this.DiagnosticLog.GetEnableRevision()
    if not snapshotState.inventoryTrace or snapshotState.inventoryTrace.revision ~= revision then
        snapshotState.inventoryTrace = { revision = revision, sequence = 0, entries = {} }
    end
    local trace = snapshotState.inventoryTrace
    trace.sequence = trace.sequence + 1
    local itemId, count
    if bagId ~= nil and slot ~= nil then
        itemId = GetItemId(bagId, slot)
        count = GetSlotStackSize(bagId, slot)
    end
    local line = string.format(
        "#%d ms=%s %s bag=%s slot=%s raw=%s x%s before=%s after=%s bankOpen=%s "
            .. "generation=%d index=%s scanning=%s queued=%s %s",
        trace.sequence, tostring(GetGameTimeMilliseconds()), phase, tostring(bagId), tostring(slot),
        tostring(itemId), tostring(count), prepared.DescribeSlotRecord(before), prepared.DescribeSlotRecord(after),
        tostring(IsBankOpen()), snapshotState.trackerRefreshGeneration, tostring(snapshotState.trackerSlotIndex),
        tostring(snapshotState.slicedTrackerJob ~= nil), tostring(snapshotState.slotUpdateScheduled), detail or "")
    trace.entries[(trace.sequence - 1) % inventoryTraceLimit + 1] = {
        line = line, bagId = bagId, slot = slot, itemId = itemId,
        beforeId = before and before.itemData.itemId, afterId = after and after.itemData.itemId,
    }
end

function this.NoteTrackerInventoryEvent(phase, bagId, slot, detail)
    prepared.TraceInventory(phase, bagId, slot, prepared.IndexedSlot(snapshotState.trackerSlotIndex, bagId, slot), nil, detail)
end

function prepared.AppendInventoryTrace(lines, slots, itemIds)
    if not this.DiagnosticLog.IsEnabled() then return end
    local trace = snapshotState.inventoryTrace
    if not trace or trace.revision ~= this.DiagnosticLog.GetEnableRevision() then
        lines[#lines + 1] = "inventory trace: no history for this logging session"
        return
    end
    local relevant, matched = {}, 0
    for sequence = math.max(1, trace.sequence - inventoryTraceLimit + 1), trace.sequence do
        local entry = trace.entries[(sequence - 1) % inventoryTraceLimit + 1]
        if entry.bagId == nil or (slots[entry.bagId] and slots[entry.bagId][entry.slot])
            or itemIds[entry.itemId] or itemIds[entry.beforeId] or itemIds[entry.afterId] then
            matched = matched + 1
            relevant[#relevant + 1] = entry.line
        end
    end
    local first = math.max(1, #relevant - 49)
    lines[#lines + 1] = string.format(
        "inventory trace: retained=%d/%d total=%d relevant=%d omittedRelevant=%d; newest 50 relevant entries",
        math.min(trace.sequence, inventoryTraceLimit), inventoryTraceLimit, trace.sequence, matched, first - 1)
    for index = first, #relevant do lines[#lines + 1] = relevant[index] end
end

local function SupportsMarkers(bagId)
    return bagId == BAG_BACKPACK or bagId == BAG_BANK or bagId == BAG_SUBSCRIBER_BANK
end

local function BuildMarkerKey(markers, markerIds)
    local matched = {}
    for _, markerId in ipairs(markerIds) do
        assert(type(markers[markerId]) == "boolean", "FCO marker answer must be boolean")
        if markers[markerId] then matched[#matched + 1] = tostring(markerId) end
    end
    return table.concat(matched, ",")
end

function prepared.GetPreparedMasterItemList(trackedItems, activeRules, bagIds, work)
    assert(type(activeRules) == "table" and type(bagIds) == "table",
        "Prepared scanning requires rules and bag IDs")
    local started = GetGameTimeMilliseconds()
    local markerIds, keyById = this.FCOItemSaver.GetActiveMarkerIds(activeRules)
    local context = {
        markerIds = markerIds,
        keyById = keyById,
        inputs = {},
        bags = {},
        markerAnswers = {},
    }
    if work then
        work.markerIds = markerIds
        context.Checkpoint = work.checkpoint
    end

    for _, bagId in ipairs(bagIds) do
        context.bags[bagId] = {}
        context.markerAnswers[bagId] = {}
    end

    context.OnBagRead = function(bagId, contents)
        assert(context.bags[bagId] ~= nil, "Prepared scan read an unrequested bag")
        for _, item in ipairs(contents) do
            if context.Checkpoint then context.Checkpoint() end
            assert(item.bagId == bagId, "Scanner returned an item for a different bag")
            context.inputs[#context.inputs + 1] = item
            context.bags[bagId][item.slotIndex] = item
        end
    end

    context.PrepareGroupSlotLists = function(compiledRules)
        local groupSlots = {}
        for ruleKey, rule in pairs(compiledRules) do
            if context.Checkpoint then context.Checkpoint() end
            groupSlots[ruleKey] = {}
            if rule.slotMatcher then
                assert(rule.markerKey == ruleKey and keyById ~= nil,
                    "Prepared scan encountered an invalid FCO slot matcher: " .. ruleKey)
            end
        end
        if #markerIds == 0 then return groupSlots end

        for _, item in ipairs(context.inputs) do
            if context.Checkpoint then context.Checkpoint() end
            if SupportsMarkers(item.bagId) then
                local marked, answers = this.FCOItemSaver.ReadMarkers(markerIds, item.bagId, item.slotIndex)
                assert(type(marked) == "boolean" and type(answers) == "table",
                    "FCO adapter returned invalid prepared marker answers")
                context.markerAnswers[item.bagId][item.slotIndex] = answers
                for markerId, ruleKey in pairs(keyById) do
                    if answers[markerId] then
                        groupSlots[ruleKey][#groupSlots[ruleKey] + 1] = {
                            bagId = item.bagId,
                            slotIndex = item.slotIndex,
                        }
                    end
                end
            end
        end
        return groupSlots
    end

    context.MatchIndexedGroups = function(compiledRules, groupSlots)
        local slotMatches, filterFacts = {}, {}
        for _, item in ipairs(context.inputs) do
            if context.Checkpoint then context.Checkpoint() end
            slotMatches[item] = {}
        end
        -- One item against every group, as the library remembers the last name that it matched.
        for _, item in ipairs(context.inputs) do
            if context.Checkpoint then context.Checkpoint() end
            local name = item.link and GetItemLinkName(item.link)
            local lowerName = name and name:lower()
            local answers = context.markerAnswers[item.bagId][item.slotIndex]
            for ruleKey, rule in pairs(compiledRules) do
                if context.Checkpoint then context.Checkpoint() end
                if not rule.isInactive then
                    if name and rule.itemFilters and filterFacts[item] == nil then
                        filterFacts[item] = this.ItemFilters.NewFacts(item.link, item.bagId, item.slotIndex)
                    end
                    if this.ItemMatchesCompiledRule(lowerName, rule, item.bagId, item.slotIndex, answers, filterFacts[item]) then
                        slotMatches[item][ruleKey] = true
                    end
                end
            end
        end
        return slotMatches
    end

    context.CaptureSlot = function(item, matchedRules, slotIndex)
        local bag = slotIndex.bags[item.bagId]
        assert(not bag.ordered[item.slotIndex], "Prepared scan captured a duplicate slot")
        bag.ordered[item.slotIndex] = true
        bag.order[#bag.order + 1] = item.slotIndex
        bag.slots[item.slotIndex] = {
            itemData = item,
            matchedRules = matchedRules,
            markerKey = SupportsMarkers(item.bagId)
                and BuildMarkerKey(context.markerAnswers[item.bagId][item.slotIndex], markerIds) or "",
        }
    end

    local snapshot, slotIndex = this.GetMasterItemListForPreparedMatchingDiagnostics(
        trackedItems, activeRules, bagIds, context)
    if work then
        work.entries = #context.inputs
    else
        this.DiagnosticLog.Sample("trackerScan", {
            scanMs = GetGameTimeMilliseconds() - started,
            entries = #context.inputs,
            markerCount = #markerIds,
        })
    end
    return snapshot, slotIndex
end

function prepared.IsIndexCurrent(slotIndex, activeRules)
    local profile, revision = this.GetTrackerContext()
    if profile ~= slotIndex.profile or revision ~= slotIndex.revision
        or this.GetRuntimeRules() ~= slotIndex.runtimeRules or IsESOPlusSubscriber() ~= slotIndex.subscriber
        or this.SettingsVersion >= 17 and IsBankOpen() ~= slotIndex.bankOpen then
        return false
    end
    for ruleName in pairs(activeRules) do
        if not slotIndex.ruleNames[ruleName] then return false end
    end
    for ruleName in pairs(slotIndex.ruleNames) do
        if not activeRules[ruleName] then return false end
    end
    local markerIds = this.FCOItemSaver.GetActiveMarkerIds(activeRules)
    if #markerIds ~= #slotIndex.markerIds then return false end
    for index, markerId in ipairs(markerIds) do
        if slotIndex.markerIds[index] ~= markerId then return false end
    end
    return true
end

function prepared.MarkSlot(set, bagId, slotIndex)
    local slots = set[bagId]
    if not slots then slots = {}; set[bagId] = slots end
    slots[slotIndex] = true
end

function prepared.ApplySlotUpdates(slotIndex, changed, rules, phase, trace)
    local slotCount = 0
    for bagId, slots in pairs(changed) do
        local bag = slotIndex.bags[bagId]
        if bag then
            for slot in pairs(slots) do
                slotCount = slotCount + 1
                if not bag.ordered[slot] then
                    bag.ordered[slot] = true
                    bag.order[#bag.order + 1] = slot
                end
                local record = this.EvaluateTrackerSlot(bagId, slot, rules)
                if record then
                    record.markerKey = this.FCOItemSaver.ReadSlotMarkerKey(bagId, slot, slotIndex.markerIds)
                end
                if this.DiagnosticLog.IsEnabled() then
                    trace(phase, bagId, slot, bag.slots[slot], record, "targetIndex=" .. tostring(slotIndex))
                end
                bag.slots[slot] = record
            end
        else
            for slot in pairs(slots) do
                trace("apply-ignored-bag", bagId, slot, nil, nil, phase)
            end
        end
    end
    return slotCount
end

function prepared.CompareSnapshots(left, right)
    local differences = {}
    local itemIds = {}
    for itemId in pairs(left.items) do itemIds[itemId] = true end
    for itemId in pairs(right.items) do itemIds[itemId] = true end
    for itemId in pairs(itemIds) do
        local a, b = left.items[itemId], right.items[itemId]
        local different = a == nil or b == nil
        if not different then
            different = a.bagCount ~= b.bagCount or a.bankCount ~= b.bankCount
            for key in pairs(a.matchedRules) do if not b.matchedRules[key] then different = true end end
            for key in pairs(b.matchedRules) do if not a.matchedRules[key] then different = true end end
        end
        if different then
            differences[#differences + 1] = string.format("item %s indexed=%s fresh=%s",
                tostring(itemId), a and string.format("%d/%d", a.bagCount, a.bankCount) or "missing",
                b and string.format("%d/%d", b.bagCount, b.bankCount) or "missing")
            if #differences >= 20 then break end
        end
    end
    return differences
end

local function CountMarkedSlots(set)
    local count = 0
    for _, slots in pairs(set) do
        for _ in pairs(slots) do count = count + 1 end
    end
    return count
end

local function DescribeSlotDifferences(previous, fresh, dirty)
    local lines, total = {}, 0
    local slots, itemIds = {}, {}
    for _, bagId in ipairs(fresh.bagIds) do
        local previousSlots, freshSlots = previous.bags[bagId].slots, fresh.bags[bagId].slots
        local candidates = {}
        for slot in pairs(previousSlots) do candidates[slot] = true end
        for slot in pairs(freshSlots) do candidates[slot] = true end
        for slot in pairs(candidates) do
            local a, b = previousSlots[slot], freshSlots[slot]
            if not a or not b or a.itemData.itemId ~= b.itemData.itemId or a.itemData.count ~= b.itemData.count then
                total = total + 1
                if #lines < 20 then
                    prepared.MarkSlot(slots, bagId, slot)
                    if a then itemIds[a.itemData.itemId] = true end
                    if b then itemIds[b.itemData.itemId] = true end
                    lines[#lines + 1] = string.format("bag %d slot %d previous=%s fresh=%s live=%s replayed=%s",
                        bagId, slot, prepared.DescribeSlotRecord(a), prepared.DescribeSlotRecord(b),
                        prepared.DescribeSlotRecord(this.EvaluateTrackerSlot(bagId, slot, {})),
                        tostring(dirty[bagId] ~= nil and dirty[bagId][slot] == true))
                end
            end
        end
    end
    return lines, total, slots, itemIds
end

function prepared.AdoptSlotIndex(slotIndex, freshSnapshot, trackedItems, activeRules, job)
    slotIndex.profile, slotIndex.revision = this.GetTrackerContext()
    slotIndex.runtimeRules, slotIndex.subscriber = this.GetRuntimeRules(), IsESOPlusSubscriber()
    slotIndex.bankOpen = IsBankOpen()
    local previous = snapshotState.trackerSlotIndex
    snapshotState.trackerSlotIndex = slotIndex
    if not previous or not prepared.IsIndexCurrent(previous, activeRules) then return end
    local bulkResync = previous.fullUpdateSeen == true
    if not previous.incrementallyUpdated and not bulkResync then return end
    local incremental = this.BuildTrackerSnapshotFromSlotIndex(previous, trackedItems, activeRules)
    local differences = prepared.CompareSnapshots(incremental, freshSnapshot)
    local differenceCount = #differences
    if differenceCount > 0 or (bulkResync and this.DiagnosticLog.IsEnabled()) then
        differences[#differences + 1] = string.format(
            "comparison: reason=%s; reported count differences=%d (limit=20)",
            bulkResync and "EVENT_INVENTORY_FULL_UPDATE invalidated the slot-only baseline"
                or "slot-only verification without a bulk update", differenceCount)
        differences[#differences + 1] = string.format(
            "scan: replayed slots=%d, bankOpen=%s, wallMs=%s, slices=%s, fullUpdateDuringScan=%s, "
                .. "incremental updates applied to previous index=%s (%s slots)",
            CountMarkedSlots(job.dirty), tostring(IsBankOpen()), tostring(job.metrics.wallMs),
            tostring(job.metrics.sliceCount), tostring(job.rerun == true),
            tostring(previous.updateCount), tostring(previous.updatedSlotCount))
        local slots, itemIds = {}, {}
        if differenceCount > 0 then
            local slotLines, slotTotal
            slotLines, slotTotal, slots, itemIds = DescribeSlotDifferences(previous, slotIndex, job.dirty)
            differences[#differences + 1] = string.format("slot differences between previous and fresh index: %d", slotTotal)
            for _, line in ipairs(slotLines) do differences[#differences + 1] = line end
        end

        prepared.AppendInventoryTrace(differences, slots, itemIds)
        if bulkResync then
            this.DiagnosticLog.Event("trackerResync", "Tracker resynchronised after a full inventory update", differences)
        elseif this.DiagnosticLog.Event("trackerMismatch", "Incremental tracker differs from a fresh scan", differences) == true then
            LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "Tracker mismatch logged (TODO F16). Reload the UI, then ask Copilot to analyse the diagnostic log.",
                "Tracker mismatch logged - see TODO F16")
        end
    end
end

function prepared.ScanSynchronously()
    local trackedItems = this.GetActiveTrackedItems()
    local activeRules = this.GetActiveTrackedRules()
    local started = GetGameTimeMilliseconds()
    local snapshot, slotIndex = this.GetMasterItemList(trackedItems, activeRules, this.GetTrackerBagIdList())
    if slotIndex then
        prepared.TraceInventory("scan-sync-adopt", nil, nil, nil, nil, "newIndex=" .. tostring(slotIndex))
        if snapshotState.trackerSlotIndex and snapshotState.trackerSlotIndex.fullUpdateSeen then
            prepared.AdoptSlotIndex(slotIndex, snapshot, trackedItems, activeRules, {
                dirty = {},
                metrics = { wallMs = GetGameTimeMilliseconds() - started, sliceCount = 1 },
            })
        else
            slotIndex.profile, slotIndex.revision = this.GetTrackerContext()
            slotIndex.runtimeRules, slotIndex.subscriber = this.GetRuntimeRules(), IsESOPlusSubscriber()
            slotIndex.bankOpen = IsBankOpen()
            snapshotState.trackerSlotIndex = slotIndex
        end
    end
    snapshotState.snapshot = snapshot
    snapshotState.snapshotTrackedItems = CopyTrackedItems(trackedItems)
    return snapshot, activeRules, trackedItems
end

local slicedTrackerBudgetMs = 8
local slicedTrackerDelayMs = 10
local inventoryRenderIntervalMs = 333

local TraceTrackerInventory = prepared.TraceInventory
local IndexedSlot = prepared.IndexedSlot
local AdoptTrackerSlotIndex = prepared.AdoptSlotIndex
local SlotIndexIsCurrent = this.TrackingSnapshot.IsIndexCurrent
local MarkSlot = this.TrackingSnapshot.MarkSlot

local function ApplySlotsToIndex(slotIndex, changed, rules, phase)
    return this.TrackingSnapshot.ApplySlotUpdates(slotIndex, changed, rules, phase, TraceTrackerInventory)
end


local function ScheduleTrackerRender(render)
    local token = {}
    render.timerToken = token
    if render.handle then zo_removeCallLater(render.handle) end
    render.handle = nil
    local delay = 0
    if snapshotState.lastInventoryRenderAt then
        delay = math.max(0, math.min(inventoryRenderIntervalMs,
            snapshotState.lastInventoryRenderAt + inventoryRenderIntervalMs - GetGameTimeMilliseconds()))
    end
    local started = false
    local handle = zo_callLater(function()
        started = true
        if render.timerToken ~= token then return end
        render.handle = nil
        render.callback()
    end, delay)
    if not started then render.handle = handle end
end

local function CancelPendingIncrementalRender()
    local render = snapshotState.pendingIncrementalRender
    snapshotState.pendingIncrementalRender = nil
    if render then
        render.timerToken = nil
        if render.handle then zo_removeCallLater(render.handle) end
    end
end

local function CurrentTrackerLayout(work)
    if not work or not work.layoutReason then return nil end
    local profile, revision = this.GetTrackerContext()
    if work.layoutProfile ~= profile or work.layoutRevision ~= revision then return nil end
    return work.layoutReason, work.layoutTarget, work.layoutActions
end

local function StartSlicedTrackerRefresh(reason, targetGroup, layoutActions)
    CancelPendingIncrementalRender()
    snapshotState.snapshot = nil
    snapshotState.trackerRefreshGeneration = snapshotState.trackerRefreshGeneration + 1
    local generation = snapshotState.trackerRefreshGeneration
    local trackedItems, rules = CopyTrackedItems(this.GetActiveTrackedItems()), this.GetActiveTrackedRules()
    local profile, revision = this.GetTrackerContext()
    local runtimeRules = this.GetRuntimeRules()
    local bankOpen, subscriber = IsBankOpen(), IsESOPlusSubscriber()
    local job = {
        started = GetGameTimeMilliseconds(),
        dirty = {},
        work = { entries = 0, markerIds = {} },
        metrics = { elapsedMs = 0, maxSliceMs = 0, sliceCount = 0,
            targetSliceMs = slicedTrackerBudgetMs, requestedDelayMs = slicedTrackerDelayMs },
    }
    if reason == "expand" or reason == "collapse" or reason == "settings" then
        job.layoutReason, job.layoutTarget = reason, targetGroup
        job.layoutProfile, job.layoutRevision = profile, revision
        job.layoutActions = layoutActions or {
            { reason = reason, target = targetGroup, budget = this.GetPanelSettings("Tracker").trackerMaxRows },
        }
    end
    snapshotState.slicedTrackerJob = job
    TraceTrackerInventory("scan-start", nil, nil, nil, nil, "reason=" .. tostring(reason))
    local checks = 0
    job.work.checkpoint = function()
        checks = checks + 1
        if checks >= 16 then
            checks = 0
            if GetGameTimeMilliseconds() - job.sliceStarted >= slicedTrackerBudgetMs then coroutine.yield() end
        end
    end
    local bagIds = this.GetTrackerBagIdList()
    local worker = coroutine.create(function()
        local snapshot, slotIndex = this.TrackingSnapshot.GetPreparedMasterItemList(
            trackedItems, rules, bagIds, job.work)
        job.slotIndex = slotIndex
        return snapshot
    end)
    local function Step()
        if snapshotState.slicedTrackerJob ~= job then return end
        local currentProfile, currentRevision = this.GetTrackerContext()
        if currentProfile ~= profile or currentRevision ~= revision or this.GetRuntimeRules() ~= runtimeRules
            or IsBankOpen() ~= bankOpen or IsESOPlusSubscriber() ~= subscriber
            or not prepared.HasConsumers() then
            TraceTrackerInventory("scan-invalidated", nil, nil, nil, nil)
            if this.SettingsVersion >= 17 then prepared.RequestRefresh()
            else
                snapshotState.slicedTrackerJob = nil
                this.RefreshItemTrackerPanel("inventory")
            end
            return
        end
        job.sliceStarted = GetGameTimeMilliseconds()
        local ok, snapshot = coroutine.resume(worker)
        local sliceMs = GetGameTimeMilliseconds() - job.sliceStarted
        job.metrics.elapsedMs = job.metrics.elapsedMs + sliceMs
        job.metrics.maxSliceMs = math.max(job.metrics.maxSliceMs, sliceMs)
        job.metrics.sliceCount = job.metrics.sliceCount + 1
        if not ok then
            snapshotState.slicedTrackerJob = nil
            error(snapshot, 0)
        end
        if coroutine.status(worker) ~= "dead" then
            local started = false
            local handle = zo_callLater(function()
                started = true
                job.handle = nil
                Step()
            end, slicedTrackerDelayMs)
            if not started then job.handle = handle end
            return
        end
        snapshotState.slicedTrackerJob = nil
        job.metrics.status = "completed"
        job.metrics.wallMs = GetGameTimeMilliseconds() - job.started
        local slotIndex = job.slotIndex
        job.metrics.dirtySlots = ApplySlotsToIndex(slotIndex, job.dirty, rules, "apply-dirty")
        if job.metrics.dirtySlots > 0 then
            snapshot = this.BuildTrackerSnapshotFromSlotIndex(slotIndex, trackedItems, rules)
        end
        local previous = snapshotState.trackerSlotIndex
        if previous and SlotIndexIsCurrent(previous, rules) and snapshotState.pendingSlotUpdates then
            local pending = snapshotState.pendingSlotUpdates
            snapshotState.pendingSlotUpdates = {}
            local flushed = ApplySlotsToIndex(previous, pending, rules, "apply-completion-flush")
            if flushed > 0 then
                previous.incrementallyUpdated = true
                previous.updateCount = (previous.updateCount or 0) + 1
                previous.updatedSlotCount = (previous.updatedSlotCount or 0) + flushed
            end
        end
        if job.rerun then slotIndex.fullUpdateSeen = true end
        TraceTrackerInventory("scan-complete", nil, nil, nil, nil,
            "newIndex=" .. tostring(slotIndex) .. " dirtySlots=" .. job.metrics.dirtySlots)
        AdoptTrackerSlotIndex(slotIndex, snapshot, trackedItems, rules, job)
        job.metrics.finishMs = GetGameTimeMilliseconds() - job.started - job.metrics.wallMs
        local render = {
            generation = generation,
            layoutReason = job.layoutReason, layoutTarget = job.layoutTarget,
            layoutProfile = job.layoutProfile, layoutRevision = job.layoutRevision,
            layoutActions = job.layoutActions,
        }
        snapshotState.pendingTrackerRender = render
        render.callback = function()
            if snapshotState.pendingTrackerRender ~= render then return end
            snapshotState.pendingTrackerRender = nil
            local renderStartedAt = GetGameTimeMilliseconds()
            if generation == snapshotState.trackerRefreshGeneration and snapshotState.slicedTrackerJob == nil
                and snapshotState.trackerSlotIndex == slotIndex and prepared.HasConsumers()
                and not (this.SettingsVersion >= 17 and job.rerun) then
                if this.SettingsVersion >= 17 and not SlotIndexIsCurrent(slotIndex, this.GetActiveTrackedRules()) then
                    local layoutReason, layoutTarget, actions = CurrentTrackerLayout(render)
                    prepared.RequestRefresh(layoutReason, layoutTarget, actions)
                else
                    local currentItems = this.GetActiveTrackedItems()
                    if slotIndex.updateCount or not SameTrackedItemKeys(trackedItems, currentItems) then
                        snapshot = this.BuildTrackerSnapshotFromSlotIndex(slotIndex, currentItems, rules)
                    end
                    snapshotState.snapshot = snapshot
                    snapshotState.snapshotTrackedItems = CopyTrackedItems(currentItems)
                    if TrackerNeedsSnapshot() then
                        local renderRules = render.layoutReason and this.GetActiveTrackedRules() or rules
                        local showEmpty = this.GetPanelSettings("Tracker").showEmptyTrackedItems ~= false
                        this.RenderTrackerSnapshot(snapshot, renderRules, currentItems, showEmpty,
                            render.layoutReason or reason, render.layoutTarget or targetGroup, true,
                            render.layoutActions)
                    end
                    if prepared.HasSummaryConsumer() then this.RefreshCurrencyPanel() end
                end
            end
            this.DiagnosticLog.Sample("trackerScan", {
                algorithm = "sliced", status = "completed", scanMs = job.metrics.elapsedMs,
                wallMs = job.metrics.wallMs, maxSliceMs = job.metrics.maxSliceMs,
                sliceCount = job.metrics.sliceCount, targetSliceMs = slicedTrackerBudgetMs,
                requestedDelayMs = slicedTrackerDelayMs, entries = job.work.entries,
                markerCount = #job.work.markerIds, finishMs = job.metrics.finishMs,
            })
            this.DiagnosticLog.Sample("trackerRefresh", {
                reason = tostring(reason), scanMs = job.metrics.elapsedMs,
                renderMs = GetGameTimeMilliseconds() - renderStartedAt,
                rows = job.work.entries, bankOpen = bankOpen,
            })
            if job.rerun then
                if this.SettingsVersion >= 17 then
                    local layoutReason, layoutTarget, actions = CurrentTrackerLayout(render)
                    StartSlicedTrackerRefresh(layoutReason or "inventory", layoutTarget, actions)
                else
                    StartSlicedTrackerRefresh(render.layoutReason or reason, render.layoutTarget or targetGroup)
                end
            end
        end
        ScheduleTrackerRender(render)
    end
    local started = false
    local handle = zo_callLater(function()
        started = true
        job.handle = nil
        Step()
    end, 0)
    if not started then job.handle = handle end
end

function this.CancelSlicedTrackerRefresh()
    TraceTrackerInventory("scan-cancel", nil, nil, nil, nil)
    CancelPendingIncrementalRender()
    snapshotState.trackerRefreshGeneration = snapshotState.trackerRefreshGeneration + 1
    if snapshotState.slicedTrackerJob and snapshotState.slicedTrackerJob.handle then
        zo_removeCallLater(snapshotState.slicedTrackerJob.handle)
        snapshotState.slicedTrackerJob.handle = nil
    end
    if snapshotState.pendingTrackerRender then
        snapshotState.pendingTrackerRender.timerToken = nil
        if snapshotState.pendingTrackerRender.handle then zo_removeCallLater(snapshotState.pendingTrackerRender.handle) end
    end
    snapshotState.pendingTrackerRender = nil
    snapshotState.slicedTrackerJob = nil
end

local function CancelPendingTrackerSlotUpdates()
    TraceTrackerInventory("pending-cancel", nil, nil, nil, nil)
    if snapshotState.slotUpdateHandle then
        zo_removeCallLater(snapshotState.slotUpdateHandle)
        snapshotState.slotUpdateHandle = nil
    end
    snapshotState.pendingSlotUpdates = {}
    snapshotState.slotUpdateScheduled = false
    snapshotState.pendingSlotLayout = nil
end

local function QueueIncrementalTrackerRender(slotIndex, scanMs, count, layout)
    if snapshotState.slicedTrackerJob or snapshotState.pendingTrackerRender then return end
    if snapshotState.pendingIncrementalRender and snapshotState.pendingIncrementalRender.slotIndex ~= slotIndex then
        CancelPendingIncrementalRender()
    end
    if snapshotState.pendingIncrementalRender then
        snapshotState.pendingIncrementalRender.scanMs = snapshotState.pendingIncrementalRender.scanMs + scanMs
        snapshotState.pendingIncrementalRender.rows = snapshotState.pendingIncrementalRender.rows + count
        if layout then
            snapshotState.pendingIncrementalRender.layoutReason = layout.layoutReason
            snapshotState.pendingIncrementalRender.layoutTarget = layout.layoutTarget
            snapshotState.pendingIncrementalRender.layoutProfile = layout.layoutProfile
            snapshotState.pendingIncrementalRender.layoutRevision = layout.layoutRevision
            snapshotState.pendingIncrementalRender.layoutActions = layout.layoutActions
        end
        return
    end
    local render = {
        slotIndex = slotIndex, generation = snapshotState.trackerRefreshGeneration,
        scanMs = scanMs, rows = count,
        layoutReason = layout and layout.layoutReason, layoutTarget = layout and layout.layoutTarget,
        layoutProfile = layout and layout.layoutProfile, layoutRevision = layout and layout.layoutRevision,
        layoutActions = layout and layout.layoutActions,
    }
    snapshotState.pendingIncrementalRender = render
    render.callback = function()
        if snapshotState.pendingIncrementalRender ~= render then return end
        snapshotState.pendingIncrementalRender = nil
        if render.generation ~= snapshotState.trackerRefreshGeneration or snapshotState.trackerSlotIndex ~= slotIndex
            or snapshotState.slicedTrackerJob or not prepared.HasConsumers() then
            return
        end
        local trackedItems, rules = this.GetActiveTrackedItems(), this.GetActiveTrackedRules()
        if not SlotIndexIsCurrent(slotIndex, rules) then
            snapshotState.trackerSlotIndex = nil
            if this.SettingsVersion >= 17 then
                local reason, target, actions = CurrentTrackerLayout(render)
                prepared.RequestRefresh(reason, target, actions)
            else this.RefreshItemTrackerPanel("inventory") end
            return
        end
        local renderStarted = GetGameTimeMilliseconds()
        local snapshot = this.BuildTrackerSnapshotFromSlotIndex(slotIndex, trackedItems, rules)
        local showEmpty = this.GetPanelSettings("Tracker").showEmptyTrackedItems ~= false
        snapshotState.snapshot = snapshot
        snapshotState.snapshotTrackedItems = CopyTrackedItems(trackedItems)
        if TrackerNeedsSnapshot() then
            local reason, target, actions = CurrentTrackerLayout(render)
            this.RenderTrackerSnapshot(snapshot, rules, trackedItems, showEmpty, reason or "inventory", target,
                false, actions)
        end
        if prepared.HasSummaryConsumer() then this.RefreshCurrencyPanel() end
        this.DiagnosticLog.Sample("trackerRefresh", {
            reason = "incremental", scanMs = render.scanMs,
            renderMs = GetGameTimeMilliseconds() - renderStarted,
            rows = render.rows, bankOpen = IsBankOpen(),
        })
    end
    ScheduleTrackerRender(render)
end

local function ApplyTrackerSlotUpdates()
    snapshotState.slotUpdateScheduled = false
    snapshotState.slotUpdateHandle = nil
    local pending = snapshotState.pendingSlotUpdates
    snapshotState.pendingSlotUpdates = {}
    local layout = snapshotState.pendingSlotLayout
    snapshotState.pendingSlotLayout = nil
    local slotIndex = snapshotState.trackerSlotIndex
    if not slotIndex or not prepared.HasConsumers() then
        TraceTrackerInventory("pending-discarded", nil, nil, nil, nil, "no index or tracker disabled")
        return
    end
    local started = GetGameTimeMilliseconds()
    local rules = this.GetActiveTrackedRules()
    if not SlotIndexIsCurrent(slotIndex, rules) then
        TraceTrackerInventory("pending-index-invalid", nil, nil, nil, nil)
        snapshotState.trackerSlotIndex = nil
        if this.SettingsVersion >= 17 then
            local render = snapshotState.pendingIncrementalRender
            layout = layout or render
            local reason, target, actions = CurrentTrackerLayout(layout)
            prepared.RequestRefresh(reason, target, actions)
        else this.RefreshItemTrackerPanel("inventory") end
        return
    end
    local count = ApplySlotsToIndex(slotIndex, pending, rules, "apply-pending")
    if count == 0 then
        QueueIncrementalTrackerRender(slotIndex, GetGameTimeMilliseconds() - started, 0, layout)
        return
    end
    slotIndex.incrementallyUpdated = true
    slotIndex.updateCount = (slotIndex.updateCount or 0) + 1
    slotIndex.updatedSlotCount = (slotIndex.updatedSlotCount or 0) + count
    QueueIncrementalTrackerRender(slotIndex, GetGameTimeMilliseconds() - started, count, layout)
end

function this.QueueTrackerSlotUpdate(bagId, slotIndex)
    snapshotState.snapshot = nil
    TraceTrackerInventory("queue-slot", bagId, slotIndex, IndexedSlot(snapshotState.trackerSlotIndex, bagId, slotIndex), nil)
    if snapshotState.slicedTrackerJob then MarkSlot(snapshotState.slicedTrackerJob.dirty, bagId, slotIndex) end
    if not snapshotState.trackerSlotIndex then
        if not snapshotState.slicedTrackerJob then
            if this.SettingsVersion >= 17 then prepared.RequestRefresh()
            else this.RefreshItemTrackerPanel("inventory") end
        end
        return
    end
    MarkSlot(snapshotState.pendingSlotUpdates, bagId, slotIndex)
    if not snapshotState.slotUpdateScheduled then
        snapshotState.slotUpdateScheduled = true
        local started = false
        local handle = zo_callLater(function()
            started = true
            snapshotState.slotUpdateHandle = nil
            ApplyTrackerSlotUpdates()
        end, 0)
        if not started then snapshotState.slotUpdateHandle = handle end
    end
end

function this.NoteTrackerFullInventoryUpdate()
    snapshotState.snapshot = nil
    TraceTrackerInventory("full-update", nil, nil, nil, nil)
    if snapshotState.trackerSlotIndex then snapshotState.trackerSlotIndex.fullUpdateSeen = true end
    if snapshotState.slicedTrackerJob then snapshotState.slicedTrackerJob.rerun = true
    elseif this.SettingsVersion >= 17 then
        prepared.RequestRefresh()
    else this.RefreshItemTrackerPanel("inventory") end
end

local function MarkerPollAllowed()
    if InventoryCompanion_ItemTrackerFloat:IsHidden()
        and not (prepared.HasSummaryConsumer() and not InventoryCompanion_CurrencyFloat:IsHidden()) then return false end
    local scene = SCENE_MANAGER:GetCurrentScene()
    return scene ~= nil and scene:GetName() ~= "hud"
end

function this.PollTrackerMarkers()
    if this.accountWide.fcoIntegrationState ~= "enabled" then
        this.StopTrackerMarkerPolling()
        return
    end
    local signature = this.FCOItemSaver.GetAvailabilitySignature(this.GetRuntimeRules())
    if signature ~= snapshotState.markerAvailabilitySignature then
        snapshotState.markerAvailabilitySignature = signature
        if snapshotState.markerPollPass and snapshotState.markerPollPass.handle then zo_removeCallLater(snapshotState.markerPollPass.handle) end
        snapshotState.markerPollPass = nil
        this.InvalidateRuleCache()
        if this.SettingsVersion < 17 then this.CancelSlicedTrackerRefresh() end
        this.AutoCategoryIntegration.OnFCOAvailabilityChanged()
        this.RefreshGroupsEditor()
        this.RefreshAutoCategoryEditor()
        if this.SettingsVersion >= 17 then
            prepared.RequestRefresh()
            this.UpdateEventRegistry()
        else
            this.RefreshItemTrackerPanel()
        end
    end
    if not this.FCOItemSaver.IsReady() then return end
    if snapshotState.markerPollPass or not snapshotState.trackerSlotIndex or not MarkerPollAllowed() then return end
    local rules = this.GetActiveTrackedRules()
    if not SlotIndexIsCurrent(snapshotState.trackerSlotIndex, rules) then
        if this.SettingsVersion >= 17 then prepared.RequestRefresh()
        else this.RefreshItemTrackerPanel("inventory") end
        return
    end
    local slotIndex = snapshotState.trackerSlotIndex
    if #slotIndex.markerIds == 0 then return end
    local pass = {}
    snapshotState.markerPollPass = pass
    local worker = coroutine.create(function()
        local checks = 0
        for _, bagId in ipairs(slotIndex.bagIds) do
            local bag = slotIndex.bags[bagId]
            local position = 1
            while bag.order[position] do
                local slot = bag.order[position]
                local record = bag.slots[slot]
                if record and this.FCOItemSaver.ReadSlotMarkerKey(bagId, slot, slotIndex.markerIds) ~= record.markerKey then
                    this.QueueTrackerSlotUpdate(bagId, slot)
                end
                position = position + 1
                checks = checks + 1
                if checks >= 8 then
                    checks = 0
                    if GetGameTimeMilliseconds() - pass.sliceStarted >= 2 then coroutine.yield() end
                end
            end
        end
    end)
    local function Step()
        if snapshotState.markerPollPass ~= pass then return end
        if snapshotState.trackerSlotIndex ~= slotIndex or not MarkerPollAllowed()
            or this.accountWide.fcoIntegrationState ~= "enabled" then
            snapshotState.markerPollPass = nil
            return
        end
        pass.sliceStarted = GetGameTimeMilliseconds()
        local ok, failure = coroutine.resume(worker)
        if not ok then snapshotState.markerPollPass = nil; error(failure, 0) end
        if coroutine.status(worker) ~= "dead" then
            local started = false
            local handle = zo_callLater(function()
                started = true
                pass.handle = nil
                Step()
            end, slicedTrackerDelayMs)
            if not started then pass.handle = handle end
        else snapshotState.markerPollPass = nil end
    end
    Step()
end

function this.StartTrackerMarkerPolling()
    local updateName = this.Name .. "_FCOItemSaverMarkerPoll"
    if this.accountWide.fcoIntegrationState ~= "enabled" then
        this.StopTrackerMarkerPolling()
        return
    end
    local signature = this.FCOItemSaver.GetAvailabilitySignature(this.GetRuntimeRules())
    if not MarkerPollAllowed() and snapshotState.markerPollPass then
        if snapshotState.markerPollPass.handle then zo_removeCallLater(snapshotState.markerPollPass.handle) end
        snapshotState.markerPollPass = nil
    end
    if snapshotState.markerPollRegistered then return end
    snapshotState.markerAvailabilitySignature = signature
    EVENT_MANAGER:RegisterForUpdate(updateName, 1000, this.PollTrackerMarkers)
    snapshotState.markerPollRegistered = true
end

function this.StopTrackerMarkerPolling()
    if snapshotState.markerPollRegistered then
        EVENT_MANAGER:UnregisterForUpdate(this.Name .. "_FCOItemSaverMarkerPoll")
        snapshotState.markerPollRegistered = false
    end
    if snapshotState.markerPollPass and snapshotState.markerPollPass.handle then
        zo_removeCallLater(snapshotState.markerPollPass.handle)
        snapshotState.markerPollPass.handle = nil
    end
    snapshotState.markerPollPass = nil
    snapshotState.markerAvailabilitySignature = nil
end


prepared.StartSlicedTrackerRefresh = StartSlicedTrackerRefresh
prepared.CancelPendingIncrementalRender = CancelPendingIncrementalRender
prepared.CancelPendingTrackerSlotUpdates = CancelPendingTrackerSlotUpdates

function prepared.DeferTrackerLayout(reason, targetGroup)
    local work = snapshotState.slicedTrackerJob or snapshotState.pendingTrackerRender
        or snapshotState.pendingSlotLayout or snapshotState.pendingIncrementalRender
    if not work and snapshotState.slotUpdateScheduled then
        work = {}
        snapshotState.pendingSlotLayout = work
    end
    if not work then return false end
    local _, _, actions = CurrentTrackerLayout(work)
    if not actions then actions = {} end
    actions[#actions + 1] = {
        reason = reason, target = targetGroup, budget = this.GetPanelSettings("Tracker").trackerMaxRows,
    }
    work.layoutReason, work.layoutTarget = reason, targetGroup
    work.layoutProfile, work.layoutRevision = this.GetTrackerContext()
    work.layoutActions = actions
    return true
end

function prepared.GetSnapshot()
    local snapshot, slotIndex = snapshotState.snapshot, snapshotState.trackerSlotIndex
    if snapshot == nil or slotIndex == nil or snapshotState.slicedTrackerJob
        or snapshotState.pendingTrackerRender or snapshotState.pendingIncrementalRender
        or snapshotState.slotUpdateScheduled then return nil end
    local rules = this.GetActiveTrackedRules()
    if not SlotIndexIsCurrent(slotIndex, rules) then return nil end
    local trackedItems = this.GetActiveTrackedItems()
    if not SameTrackedItemKeys(snapshotState.snapshotTrackedItems, trackedItems) then
        snapshot = this.BuildTrackerSnapshotFromSlotIndex(slotIndex, trackedItems, rules)
        snapshotState.snapshot = snapshot
        snapshotState.snapshotTrackedItems = CopyTrackedItems(trackedItems)
    end
    return snapshot
end

function prepared.RequestRefresh(reason, targetGroup, layoutActions)
    if reason ~= "expand" and reason ~= "collapse" and reason ~= "settings" then
        local work = snapshotState.slicedTrackerJob or snapshotState.pendingTrackerRender
            or snapshotState.pendingSlotLayout or snapshotState.pendingIncrementalRender
        local layoutReason, layoutTarget, actions = CurrentTrackerLayout(work)
        if layoutReason then reason, targetGroup, layoutActions = layoutReason, layoutTarget, actions end
    end
    snapshotState.snapshot = nil
    if snapshotState.trackerSlotIndex and next(snapshotState.pendingSlotUpdates) then
        snapshotState.trackerSlotIndex.fullUpdateSeen = true
    end
    this.CancelSlicedTrackerRefresh()
    CancelPendingTrackerSlotUpdates()
    if prepared.HasConsumers() then StartSlicedTrackerRefresh(reason or "inventory", targetGroup, layoutActions) end
end

function prepared.QueueSlotUpdate(bagId, slotIndex)
    this.QueueTrackerSlotUpdate(bagId, slotIndex)
end

function prepared.NoteFullInventoryUpdate()
    this.NoteTrackerFullInventoryUpdate()
end

function prepared.UpdateConsumers(reason, targetGroup)
    if not prepared.HasConsumers() then
        snapshotState.snapshot = nil
        this.CancelSlicedTrackerRefresh()
        CancelPendingTrackerSlotUpdates()
        this.StartTrackerMarkerPolling()
        return
    end
    if not snapshotState.slicedTrackerJob and not snapshotState.pendingTrackerRender
        and not snapshotState.pendingIncrementalRender and not snapshotState.slotUpdateScheduled
        and prepared.GetSnapshot() == nil then
        prepared.RequestRefresh(reason, targetGroup)
    end
    this.StartTrackerMarkerPolling()
end
