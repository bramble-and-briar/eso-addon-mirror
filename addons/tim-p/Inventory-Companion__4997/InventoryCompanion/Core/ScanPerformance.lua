local this = InventoryCompanion

local RUN_COUNT = 3
local OPERATIONS_PER_RUN = 1000
local FILTER_COMPARISON_PAIRS = 50
local running = false

local function BuildBagIdList()
    local bagIds = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }
    if IsESOPlusSubscriber() then
        bagIds[#bagIds + 1] = BAG_VIRTUAL
    end
    return bagIds
end

local function CountEntries(items)
    local count = 0
    for _ in pairs(items) do count = count + 1 end
    return count
end

local function CountList(items)
    local count = 0
    for _ in ipairs(items) do count = count + 1 end
    return count
end

local function GetSortedTimes(times)
    local sortedTimes = {}
    for index, milliseconds in ipairs(times) do
        sortedTimes[index] = milliseconds
    end
    table.sort(sortedTimes)
    return sortedTimes
end

local function RunTrackerPerformanceTest(onComplete)
    if running then
        local report = "[InventoryCompanion tracker timing] A tracker timing test is already running."
        if onComplete then return onComplete(report) end
        error(report, 0)
    end

    running = true
    local trackedItems = this.GetActiveTrackedItems()
    local bagIds = BuildBagIdList()
    local bankOpen = IsBankOpen()
    local ruleCount = CountEntries(this.GetActiveTrackedRules())
    local scanTimes, displayListTimes, layoutTimes = {}, {}, {}
    local reportLines = {}
    local runIndex, operationIndex = 1, 0
    local runScanMilliseconds, runDisplayListMilliseconds, runLayoutMilliseconds = 0, 0, 0
    local lastSnapshotIdCount, lastDisplayRowCount, lastLayoutRowCount, lastLayoutGroupCount

    local function FinishReport(line)
        if line then reportLines[#reportLines + 1] = line end
        running = false
        local report = table.concat(reportLines, "\n")
        if onComplete then return onComplete(report) end
        error(report, 0)
    end

    reportLines[#reportLines + 1] = string.format(
        "[InventoryCompanion tracker timing] Starting %d runs of %d iterations: scan, display-list build, and layout-model build. Each timer covers only its function; UI yields between iterations. Rules: %d; bags: %d; bank %s.",
        RUN_COUNT, OPERATIONS_PER_RUN, ruleCount, #bagIds, bankOpen and "open" or "closed")
    if onComplete then
        d("[InventoryCompanion tracker timing] Started; the complete report will be recorded in diagnostic SavedVariables when finished.")
    else
        d("[InventoryCompanion tracker timing] Started; the complete report will be raised as an error when finished.")
    end

    local function RunNextOperation()
        if IsBankOpen() ~= bankOpen then
            return FinishReport("[InventoryCompanion tracker timing] Aborted: bank state changed during the test.")
        end

        local activeRules = this.GetActiveTrackedRules()
        local scanOk, snapshot, elapsed = pcall(function()
            local startedAt = GetGameTimeMilliseconds()
            local result = this.GetMasterItemList(trackedItems, activeRules, bagIds)
            return result, GetGameTimeMilliseconds() - startedAt
        end)
        if not scanOk then
            return FinishReport("[InventoryCompanion tracker timing] Scan failed: " .. tostring(snapshot))
        end
        runScanMilliseconds = runScanMilliseconds + elapsed
        if not snapshot or not snapshot.items then
            return FinishReport("[InventoryCompanion tracker timing] Scan failed: GetMasterItemList returned an invalid snapshot.")
        end
        lastSnapshotIdCount = CountEntries(snapshot.items)

        local showEmpty = this.GetPanelSettings("Tracker").showEmptyTrackedItems ~= false
        local displayOk, displayList, displayElapsed = pcall(function()
            local startedAt = GetGameTimeMilliseconds()
            local result = this.BuildTrackerDisplayListForPerformanceTest(
                snapshot, activeRules, trackedItems, showEmpty)
            return result, GetGameTimeMilliseconds() - startedAt
        end)
        if not displayOk then
            return FinishReport("[InventoryCompanion tracker timing] Display-list build failed: " .. tostring(displayList))
        end
        runDisplayListMilliseconds = runDisplayListMilliseconds + displayElapsed
        if type(displayList) ~= "table" then
            return FinishReport("[InventoryCompanion tracker timing] Display-list build failed: builder returned an invalid list.")
        end
        lastDisplayRowCount = CountList(displayList)

        local layoutOk, layoutModel, layoutElapsed = pcall(function()
            local startedAt = GetGameTimeMilliseconds()
            local result = this.BuildTrackerLayoutModelForPerformanceTest(displayList, activeRules)
            return result, GetGameTimeMilliseconds() - startedAt
        end)
        if not layoutOk then
            return FinishReport("[InventoryCompanion tracker timing] Layout-model build failed: " .. tostring(layoutModel))
        end
        runLayoutMilliseconds = runLayoutMilliseconds + layoutElapsed
        if type(layoutModel) ~= "table" then
            return FinishReport("[InventoryCompanion tracker timing] Layout-model build failed: builder returned an invalid model.")
        end
        lastLayoutRowCount = layoutModel.baseRows
        lastLayoutGroupCount = #layoutModel.order

        operationIndex = operationIndex + 1
        if operationIndex == OPERATIONS_PER_RUN then
            scanTimes[runIndex] = runScanMilliseconds / OPERATIONS_PER_RUN
            displayListTimes[runIndex] = runDisplayListMilliseconds / OPERATIONS_PER_RUN
            layoutTimes[runIndex] = runLayoutMilliseconds / OPERATIONS_PER_RUN
            reportLines[#reportLines + 1] = string.format(
                "[InventoryCompanion tracker timing] Run %d/%d (%d iterations): scans %d ms total (%.3f ms/scan); display-list builds %d ms total (%.3f ms/build); layout-model builds %d ms total (%.3f ms/build); last output %d IDs, %d display rows, %d layout rows/%d groups.",
                runIndex, RUN_COUNT, OPERATIONS_PER_RUN,
                runScanMilliseconds, scanTimes[runIndex],
                runDisplayListMilliseconds, displayListTimes[runIndex],
                runLayoutMilliseconds, layoutTimes[runIndex], lastSnapshotIdCount,
                lastDisplayRowCount, lastLayoutRowCount, lastLayoutGroupCount)

            if runIndex == RUN_COUNT then
                local sortedScanTimes = GetSortedTimes(scanTimes)
                local sortedDisplayListTimes = GetSortedTimes(displayListTimes)
                local sortedLayoutTimes = GetSortedTimes(layoutTimes)
                return FinishReport(string.format(
                    "[InventoryCompanion tracker timing] Complete: %d iterations total; scan min/median/max %.3f/%.3f/%.3f ms; display-list %.3f/%.3f/%.3f ms; layout-model %.3f/%.3f/%.3f ms.",
                    RUN_COUNT * OPERATIONS_PER_RUN,
                    sortedScanTimes[1], sortedScanTimes[2], sortedScanTimes[3],
                    sortedDisplayListTimes[1], sortedDisplayListTimes[2], sortedDisplayListTimes[3],
                    sortedLayoutTimes[1], sortedLayoutTimes[2], sortedLayoutTimes[3]))
            end

            runIndex = runIndex + 1
            operationIndex = 0
            runScanMilliseconds, runDisplayListMilliseconds, runLayoutMilliseconds = 0, 0, 0
        end

        zo_callLater(RunNextOperation, 0)
    end

    zo_callLater(RunNextOperation, 0)
end

local function RunTrackerBookkeepingComparisonTest(onComplete)
    if running then
        local report = "[InventoryCompanion tracker timing] A tracker timing test is already running."
        if onComplete then return onComplete(report) end
        error(report, 0)
    end

    running = true
    local trackedItems = this.GetActiveTrackedItems()
    local bagIds = BuildBagIdList()
    local bankOpen = IsBankOpen()
    local ruleCount = CountEntries(this.GetActiveTrackedRules())
    local withBookkeepingTimes, withoutBookkeepingTimes, pairedDifferences = {}, {}, {}
    local reportLines = {}
    local runIndex, pairIndex, variantIndex = 1, 0, 1
    local runWithBookkeepingMilliseconds, runWithoutBookkeepingMilliseconds = 0, 0
    local lastSnapshotIdCount

    local function FinishReport(line)
        if line then reportLines[#reportLines + 1] = line end
        running = false
        local report = table.concat(reportLines, "\n")
        if onComplete then return onComplete(report) end
        error(report, 0)
    end

    reportLines[#reportLines + 1] = string.format(
        "[InventoryCompanion tracker timing] Starting %d runs of %d matched scan pairs: group-count bookkeeping on versus off; the off path retains shared item/index data and uses legacy list-based index deduplication. Variant order alternates; each timer covers only GetMasterItemList. Rules: %d; bags: %d; bank %s.",
        RUN_COUNT, OPERATIONS_PER_RUN, ruleCount, #bagIds, bankOpen and "open" or "closed")
    d("[InventoryCompanion tracker timing] Started; the complete comparison will be raised as an error when finished.")

    local function RunNextScan()
        if IsBankOpen() ~= bankOpen then
            return FinishReport("[InventoryCompanion tracker timing] Aborted: bank state changed during the test.")
        end

        local withFirst = (runIndex + pairIndex) % 2 == 0
        local withBookkeeping = (variantIndex == 1 and withFirst)
            or (variantIndex == 2 and not withFirst)
        local activeRules = this.GetActiveTrackedRules()
        local scanOk, snapshot, elapsed = pcall(function()
            local startedAt = GetGameTimeMilliseconds()
            local result
            if withBookkeeping then
                result = this.GetMasterItemList(trackedItems, activeRules, bagIds)
            else
                result = this.GetMasterItemListWithoutGroupBookkeepingForPerformanceTest(
                    trackedItems, activeRules, bagIds)
            end
            return result, GetGameTimeMilliseconds() - startedAt
        end)
        if not scanOk then
            return FinishReport("[InventoryCompanion tracker timing] Scan failed: " .. tostring(snapshot))
        end
        if not snapshot or type(snapshot.items) ~= "table" then
            return FinishReport("[InventoryCompanion tracker timing] Scan failed: GetMasterItemList returned an invalid snapshot.")
        end
        if withBookkeeping and type(snapshot.groups) ~= "table" then
            return FinishReport("[InventoryCompanion tracker timing] Scan failed: bookkeeping-enabled scan returned no groups.")
        end
        if not withBookkeeping and snapshot.groups ~= nil then
            return FinishReport("[InventoryCompanion tracker timing] Scan failed: bookkeeping-disabled scan returned groups.")
        end

        lastSnapshotIdCount = CountEntries(snapshot.items)
        if withBookkeeping then
            runWithBookkeepingMilliseconds = runWithBookkeepingMilliseconds + elapsed
        else
            runWithoutBookkeepingMilliseconds = runWithoutBookkeepingMilliseconds + elapsed
        end

        if variantIndex == 1 then
            variantIndex = 2
        else
            variantIndex = 1
            pairIndex = pairIndex + 1
            if pairIndex == OPERATIONS_PER_RUN then
                withBookkeepingTimes[runIndex] =
                    runWithBookkeepingMilliseconds / OPERATIONS_PER_RUN
                withoutBookkeepingTimes[runIndex] =
                    runWithoutBookkeepingMilliseconds / OPERATIONS_PER_RUN
                pairedDifferences[runIndex] =
                    withBookkeepingTimes[runIndex] - withoutBookkeepingTimes[runIndex]
                reportLines[#reportLines + 1] = string.format(
                    "[InventoryCompanion tracker timing] Run %d/%d (%d scans per mode): with bookkeeping %d ms total (%.3f ms/scan); without bookkeeping %d ms total (%.3f ms/scan); difference %.3f ms/scan; last output %d IDs.",
                    runIndex, RUN_COUNT, OPERATIONS_PER_RUN,
                    runWithBookkeepingMilliseconds, withBookkeepingTimes[runIndex],
                    runWithoutBookkeepingMilliseconds, withoutBookkeepingTimes[runIndex],
                    pairedDifferences[runIndex],
                    lastSnapshotIdCount)

                if runIndex == RUN_COUNT then
                    local sortedWithBookkeepingTimes = GetSortedTimes(withBookkeepingTimes)
                    local sortedWithoutBookkeepingTimes = GetSortedTimes(withoutBookkeepingTimes)
                    local sortedPairedDifferences = GetSortedTimes(pairedDifferences)
                    return FinishReport(string.format(
                        "[InventoryCompanion tracker timing] Complete: %d scans per mode; with bookkeeping min/median/max %.3f/%.3f/%.3f ms/scan; without bookkeeping %.3f/%.3f/%.3f ms/scan; median paired difference %.3f ms/scan.",
                        RUN_COUNT * OPERATIONS_PER_RUN,
                        sortedWithBookkeepingTimes[1], sortedWithBookkeepingTimes[2],
                        sortedWithBookkeepingTimes[3],
                        sortedWithoutBookkeepingTimes[1], sortedWithoutBookkeepingTimes[2],
                        sortedWithoutBookkeepingTimes[3],
                        sortedPairedDifferences[2]))
                end

                runIndex = runIndex + 1
                pairIndex = 0
                runWithBookkeepingMilliseconds, runWithoutBookkeepingMilliseconds = 0, 0
            end
        end

        zo_callLater(RunNextScan, 0)
    end

    zo_callLater(RunNextScan, 0)
end

local function RunFilterPerformanceComparison(onComplete)
    if running then
        local report = "[InventoryCompanion filter timing] A tracker timing test is already running."
        if onComplete then return onComplete(report) end
        error(report, 0)
    end
    running = true
    local lines, eventNames = {}, {}
    local changed = false
    local prefix = "[InventoryCompanion filter timing] "
    local function Finish(line)
        if line then lines[#lines + 1] = prefix .. line end
        for _, entry in ipairs(eventNames) do EVENT_MANAGER:UnregisterForEvent(entry.name, entry.code) end
        running = false
        local report = table.concat(lines, "\n")
        if onComplete then return onComplete(report) end
        error(report, 0)
    end
    local function Watch(code, suffix, bagId)
        if code then
            local name = this.Name .. "_FilterPerformance_" .. suffix
            EVENT_MANAGER:RegisterForEvent(name, code, function() changed = true end)
            eventNames[#eventNames + 1] = { name = name, code = code }
            if bagId then EVENT_MANAGER:AddFilterForEvent(name, code, REGISTER_FILTER_BAG_ID, bagId) end
        end
    end

    local setupOk, setup = pcall(function()
        local profile = this.GetSettingsProfile()
        local baseRules, trackedItems = this.GetActiveTrackedRules(), this.GetActiveTrackedItems()
        local names, rosterError = this.ItemFilters.GetCharacterNames()
        assert(names, rosterError)
        local filterConditions, filterLabels = {}, {}
        for _, definition in ipairs(this.ItemFilters.GetDefinitions()) do
            local condition = { id = definition.id }
            if definition.characterParameter then
                if names[1] then condition.characterName = names[1] else condition = nil end
            end
            if condition then
                filterConditions[#filterConditions + 1] = condition
                filterLabels[#filterLabels + 1] = definition.name
            else
                lines[#lines + 1] = prefix .. "Limitation: no roster character is available for the selected-character filter."
            end
        end
        local markerConditions, markerLabels = {}, {}
        if this.accountWide.fcoIntegrationState == "enabled" and this.FCOItemSaver.IsReady() then
            local choices, reason = this.FCOItemSaver.GetAvailableMarkerChoices()
            if not choices then
                lines[#lines + 1] = prefix .. "Limitation: FCO marker metadata unavailable: " .. tostring(reason)
            else
                for _, choice in ipairs(choices) do
                    markerConditions[#markerConditions + 1] = choice.id
                    markerLabels[#markerLabels + 1] = choice.name
                end
            end
        end
        if #markerConditions == 0 then
            lines[#lines + 1] = prefix .. "Limitation: no enabled FCO markers are available; marker comparison skipped."
        end
        return {
            profile = profile,
            savedRules = this.CopySavedValue(profile.trackedRules),
            savedItems = this.CopySavedValue(trackedItems),
            trackedItems = trackedItems,
            baseRules = baseRules,
            filterConditions = filterConditions, filterLabels = filterLabels,
            markerConditions = markerConditions, markerLabels = markerLabels,
            bagIds = BuildBagIdList(),
            fcoState = this.accountWide.fcoIntegrationState,
        }
    end)
    if not setupOk then return Finish("Setup failed: " .. tostring(setup)) end
    local watchOk, watchError = pcall(function()
        assert(EVENT_INVENTORY_SINGLE_SLOT_UPDATE, "Inventory slot update event is unavailable")
        for _, bagId in ipairs(setup.bagIds) do
            Watch(EVENT_INVENTORY_SINGLE_SLOT_UPDATE, "Slot" .. bagId, bagId)
        end
        Watch(EVENT_INVENTORY_FULL_UPDATE, "Full")
    end)
    if not watchOk then return Finish("Could not observe inventory updates: " .. tostring(watchError)) end
    lines[#lines + 1] = prefix .. "Comparing real inventory scans; temporary groups exist only in memory."
    lines[#lines + 1] = prefix .. "Limitations: changes reverted between context checks, and changes without inventory events, may not be detected."
    lines[#lines + 1] = prefix .. "Only the reported tracker bags are scanned; house and guild banks and the Furniture Vault are not measured."
    lines[#lines + 1] = prefix .. "The absent-groups difference includes group overhead; matching and bookkeeping also affect both comparisons."
    d(prefix .. "Started; the complete comparison will be reported when finished.")
    local modes = {
        { name = "filters", conditions = setup.filterConditions, labels = setup.filterLabels },
        { name = "markers", conditions = setup.markerConditions, labels = setup.markerLabels },
    }
    local modeIndex = 0

    local function NewVariants(mode)
        local variants = { conditioned = {}, unconditioned = {}, absent = {} }
        for key, rule in pairs(setup.baseRules) do
            for _, rules in pairs(variants) do rules[key] = rule end
        end
        local keys, noPatterns = {}, LibTimsUtilities.Text.PrepareWildcards({})
        for index, condition in ipairs(mode.conditions) do
            local key = "__ic_filter_performance_" .. index
            assert(setup.baseRules[key] == nil, "Performance group key collides with an existing group")
            keys[index] = key
            local plain = {
                displayName = mode.labels[index],
                compiledPatterns = noPatterns, compiledExcludedPatterns = noPatterns,
                display = { show = true, notify = false, bank = false, group = true },
            }
            local conditioned = {
                displayName = plain.displayName,
                compiledPatterns = noPatterns, compiledExcludedPatterns = noPatterns,
                display = plain.display,
            }
            if mode.name == "filters" then
                conditioned.itemFilters = { include = { condition }, exclude = {} }
            else
                conditioned.markerConditions = { include = { condition }, exclude = {} }
            end
            variants.conditioned[key], variants.unconditioned[key] = conditioned, plain
        end
        return variants, keys
    end

    local function CaptureContext(markerIds, rules)
        local bagIds = BuildBagIdList()
        local bankOpen = IsBankOpen()
        local bankingBag = false
        if bankOpen then
            bankingBag = GetBankingBag()
            assert(type(bankingBag) == "number", "Open banking context is unavailable")
        end
        local roster, rosterError = this.ItemFilters.GetCharacterNames()
        assert(roster, rosterError)
        local context = {
            bagIds = bagIds, bankOpen = bankOpen,
            bankingBag = bankingBag,
            alliance = GetUnitAlliance("player"),
            player = GetUnitName("player"),
            roster = roster,
            fcoState = this.accountWide.fcoIntegrationState,
            fcoSignature = this.FCOItemSaver.GetAvailabilitySignature(rules),
            bags = {},
        }
        assert(type(context.alliance) == "number" and type(context.player) == "string" and context.player ~= "",
            "Current character context is unavailable")
        for _, bagId in ipairs(bagIds) do
            local bag = { size = GetBagSize(bagId), slots = {} }
            assert(type(bag.size) == "number", "Bag capacity is unavailable")
            context.bags[bagId] = bag
            for _, item in ipairs(this.InventoryScanner.GetBagContents({ bagId })) do
                assert(item.bagId == bagId and bag.slots[item.slotIndex] == nil,
                    "Invalid or duplicate inventory slot in performance context")
                local slot = {
                    itemId = item.itemId, link = item.link, count = item.count,
                    creator = GetItemCreatorName(bagId, item.slotIndex) or "",
                    junk = IsItemJunk(bagId, item.slotIndex),
                    stolen = IsItemStolen(bagId, item.slotIndex),
                    locked = IsItemPlayerLocked(bagId, item.slotIndex),
                    bound = IsItemLinkBound(item.link),
                    bindType = GetItemLinkBindType(item.link),
                    temporaryBoP = IsItemBoPAndTradeable(bagId, item.slotIndex),
                }
                assert(type(slot.itemId) == "number" and type(slot.link) == "string"
                    and type(slot.count) == "number" and type(slot.creator) == "string"
                    and type(slot.junk) == "boolean" and type(slot.stolen) == "boolean"
                    and type(slot.locked) == "boolean" and type(slot.bound) == "boolean"
                    and type(slot.bindType) == "number" and type(slot.temporaryBoP) == "boolean",
                    "Inventory slot facts are unavailable for performance context")
                if #markerIds > 0 and (bagId == BAG_BACKPACK or bagId == BAG_BANK
                    or bagId == BAG_SUBSCRIBER_BANK) then
                    local _
                    _, slot.markers = this.FCOItemSaver.ReadMarkers(markerIds, bagId, item.slotIndex)
                end
                bag.slots[item.slotIndex] = slot
            end
        end
        return context
    end

    local function Schedule(callback)
        zo_callLater(function()
            local ok, failure = pcall(callback)
            if not ok then
                if running then return Finish("Comparison failed: " .. tostring(failure)) end
                error(failure, 0)
            end
        end, 0)
    end

    local function StartNextMode()
        modeIndex = modeIndex + 1
        local mode = modes[modeIndex]
        if not mode then return Finish("Complete; no pass/fail timing threshold has been set.") end
        if #mode.conditions == 0 then return StartNextMode() end
        local variants, keys = NewVariants(mode)
        local markerIds = this.FCOItemSaver.GetActiveMarkerIds(variants.conditioned)
        local contextOk, initial = pcall(CaptureContext, markerIds, variants.conditioned)
        if not contextOk then return Finish("Context capture failed: " .. tostring(initial)) end
        if not LibTimsUtilities.ValuesEqual(setup.bagIds, initial.bagIds)
            or this.accountWide.fcoIntegrationState ~= setup.fcoState then
            return Finish("Aborted: storage or FCO context changed during the comparison.")
        end
        if changed then return Finish("Aborted: inventory changed during the comparison.") end
        local names = { "conditioned", "unconditioned", "absent" }
        local run, iteration, step = 1, 0, 0
        local totals, averages, coverage = { 0, 0, 0 }, { {}, {}, {} }, {}
        lines[#lines + 1] = string.format("%s%s: %d temporary groups; bags %s; bank %s.",
            prefix, mode.name, #keys, table.concat(initial.bagIds, ","),
            initial.bankOpen and ("open (" .. tostring(initial.bankingBag) .. ")") or "closed")

        local function RunNext()
            if changed then return Finish("Aborted: inventory changed during the comparison.") end
            local unchanged = this.GetSettingsProfile() == setup.profile
                and this.accountWide.fcoIntegrationState == setup.fcoState
                and LibTimsUtilities.ValuesEqual(setup.profile.trackedRules, setup.savedRules)
                and LibTimsUtilities.ValuesEqual(this.GetActiveTrackedItems(), setup.savedItems)
            if not unchanged then return Finish("Aborted: tracked groups or profile changed during the comparison.") end
            local variant = ((iteration + run + step) % 3) + 1
            local ok, snapshot, elapsed = pcall(function()
                local startedAt = GetGameTimeMilliseconds()
                local result = this.GetMasterItemList(setup.trackedItems, variants[names[variant]], setup.bagIds)
                return result, GetGameTimeMilliseconds() - startedAt
            end)
            if not ok then return Finish("Scan failed: " .. tostring(snapshot)) end
            if type(snapshot) ~= "table" or type(snapshot.groups) ~= "table" then
                return Finish("Scan failed: invalid group snapshot.")
            end
            totals[variant] = totals[variant] + elapsed
            if variant == 1 then
                for index, key in ipairs(keys) do
                    assert(snapshot.groups[key], "Performance scan omitted a temporary group")
                    if CountEntries(snapshot.groups[key].items) > 0 then coverage[index] = true end
                end
            end
            step = step + 1
            if step == 3 then
                local captureOk, current = pcall(CaptureContext, markerIds, variants.conditioned)
                if not captureOk then return Finish("Context capture failed: " .. tostring(current)) end
                if changed or not LibTimsUtilities.ValuesEqual(initial, current) then
                    return Finish("Aborted: inventory, markers or storage context changed during the comparison.")
                end
                step, iteration = 0, iteration + 1
                if iteration == FILTER_COMPARISON_PAIRS then
                    for index = 1, 3 do averages[index][run] = totals[index] / FILTER_COMPARISON_PAIRS end
                    lines[#lines + 1] = string.format(
                        "%s%s run %d/%d (%d scans per variant): conditioned %.3f, unconditioned %.3f, absent %.3f ms/scan.",
                        prefix, mode.name, run, RUN_COUNT, FILTER_COMPARISON_PAIRS,
                        averages[1][run], averages[2][run], averages[3][run])
                    run, iteration, totals = run + 1, 0, { 0, 0, 0 }
                    if run > RUN_COUNT then
                        local conditioned, plain, absent = GetSortedTimes(averages[1]),
                            GetSortedTimes(averages[2]), GetSortedTimes(averages[3])
                        local plainDifferences, absentDifferences = {}, {}
                        for index = 1, RUN_COUNT do
                            plainDifferences[index] = averages[1][index] - averages[2][index]
                            absentDifferences[index] = averages[1][index] - averages[3][index]
                        end
                        plainDifferences, absentDifferences = GetSortedTimes(plainDifferences), GetSortedTimes(absentDifferences)
                        lines[#lines + 1] = string.format(
                            "%s%s median ms/scan: conditioned %.3f, unconditioned %.3f, absent %.3f; paired differences %.3f and %.3f.",
                            prefix, mode.name, conditioned[2], plain[2], absent[2], plainDifferences[2], absentDifferences[2])
                        for index, label in ipairs(mode.labels) do
                            if not coverage[index] then
                                lines[#lines + 1] = prefix .. "Limitation: no matching items observed for " .. label .. "."
                            end
                        end
                        return StartNextMode()
                    end
                end
            end
            Schedule(RunNext)
        end
        Schedule(RunNext)
    end
    local ok, failure = pcall(StartNextMode)
    if not ok then
        if running then return Finish("Comparison failed: " .. tostring(failure)) end
        error(failure, 0)
    end
end

this.RunTrackerPerformanceTest = RunTrackerPerformanceTest
this.RunTrackerBookkeepingComparisonTest = RunTrackerBookkeepingComparisonTest
this.RunFilterPerformanceComparison = RunFilterPerformanceComparison
SLASH_COMMANDS["/ictrackperf"] = function() RunTrackerPerformanceTest() end
SLASH_COMMANDS["/ictrackperfcompare"] = function() RunTrackerBookkeepingComparisonTest() end
SLASH_COMMANDS["/icfilterperf"] = function()
    RunFilterPerformanceComparison(function(report)
        local reportLines = {}
        for line in (report .. "\n"):gmatch("(.-)\n") do reportLines[#reportLines + 1] = line end
        local recorded, reason = this.DiagnosticLog.RecordTestReport(reportLines)
        if not recorded then
            LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "Filter timing report could not be saved: " .. tostring(reason), "Filter timing")
            return
        end
        d(string.format("[InventoryCompanion filter timing] Report #%d recorded. /reloadui or log out to save it to disk.",
            recorded.sequence))
    end)
end
