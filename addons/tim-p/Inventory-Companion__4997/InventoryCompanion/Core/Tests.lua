InventoryCompanion = InventoryCompanion or {}
local this = InventoryCompanion

local function Check(condition, message)
    if not condition then
        error(message, 2)
    end
end

local function CheckEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s (expected %s, got %s)", message, tostring(expected), tostring(actual)), 2)
    end
end

function this.PruneDiagnosticSavedVariables(accountWide, character)
    local removedCount = 0
    local visited = {}

    local function RemoveLastQueryKeys(values)
        if type(values) ~= "table" or visited[values] then
            return
        end
        visited[values] = true

        for key, value in pairs(values) do
            if type(key) == "string" and key:lower() == "lastquery" then
                values[key] = nil
                removedCount = removedCount + 1
            elseif type(key) == "string"
                and key:lower() ~= "trackeditems"
                and key:lower() ~= "trackedrules"
                and type(value) == "table" then
                RemoveLastQueryKeys(value)
            end
        end
    end

    RemoveLastQueryKeys(accountWide)
    RemoveLastQueryKeys(character)

    if accountWide.currencyInfo ~= nil then
        accountWide.currencyInfo = nil
        removedCount = removedCount + 1
    end

    return removedCount
end

function this.RecordCurrencyName(namesById, currencyType, name, namesChanged)
    local previousName = namesById[currencyType]
    if previousName ~= nil and previousName ~= name then
        Check(type(previousName) == "string", "Saved currency name is invalid for ID " .. currencyType)
        table.insert(namesChanged, string.format(
            "WARN Currency ID %d name changed from '%s' to '%s' (name is localized)",
            currencyType,
            previousName,
            name
        ))
    end
    namesById[currencyType] = name
end

local function AuditCurrencyNames(accountWide)
    local namesById = accountWide.currencyNamesById
    if namesById == nil then
        namesById = {}
        accountWide.currencyNamesById = namesById
    elseif type(namesById) ~= "table" then
        error("Saved currencyNamesById data is not a table")
    end

    local namesChanged = {}
    local currencyCount = 0
    for currencyType = CURT_ITERATION_BEGIN, CURT_ITERATION_END do
        if IsCurrencyValid(currencyType) then
            local name = GetCurrencyName(currencyType, false, false)
            Check(type(name) == "string" and name ~= "", "Currency name is unavailable")
            currencyCount = currencyCount + 1
            this.RecordCurrencyName(namesById, currencyType, name, namesChanged)
        end
    end

    Check(currencyCount > 0, "No valid currency IDs were found")
    return currencyCount, namesChanged
end

local function RunBankItems(arguments)
    if not this.state or not this.state.isLoaded then
        d("[InventoryCompanion bank items] Addon is not fully loaded.")
        return
    end
    if not IsBankOpen() then
        d("[InventoryCompanion bank items] Open a bank or house chest before running this command.")
        return
    end

    local limitText = tostring(arguments or ""):match("^%s*(.-)%s*$")
    local limit = limitText == "" and 10 or tonumber(limitText)
    if not limit or limit % 1 ~= 0 or limit < 1 or limit > 20 then
        d("[InventoryCompanion bank items] Usage: /icbankitems [1-20]")
        return
    end

    local bags = {
        { id = BAG_BANK, label = "Standard bank" },
        { id = BAG_SUBSCRIBER_BANK, label = "ESO Plus subscriber bank" },
    }

    for _, bag in ipairs(bags) do
        if bag.id ~= BAG_SUBSCRIBER_BANK or IsESOPlusSubscriber() then
            local contents = this.InventoryScanner.GetBagContents({ bag.id })
            d(string.format(
                "[InventoryCompanion bank items] %s: %d occupied slots; listing up to %d.",
                bag.label,
                #contents,
                limit
            ))

            for index = 1, math.min(#contents, limit) do
                local item = contents[index]
                d(string.format(
                    "  x%s %s (item ID %s, slot %s)",
                    tostring(item.count),
                    GetItemLinkName(item.link) or item.link,
                    tostring(item.itemId),
                    tostring(item.slotIndex)
                ))
            end
        else
            d("[InventoryCompanion bank items] ESO Plus subscriber bank unavailable on this account.")
        end
    end
end

local function RunCleanup()
    if not this.state or not this.state.isLoaded then
        d("[InventoryCompanion cleanup] Addon is not fully loaded.")
        return
    end

    local pruneOk, removedDiagnosticCount = pcall(function()
        return this.PruneDiagnosticSavedVariables(this.accountWide, this.character)
    end)
    if pruneOk then
        d(string.format(
            "[InventoryCompanion cleanup] Removed %d known diagnostic saved-variable entries.",
            removedDiagnosticCount
        ))
    else
        d("[InventoryCompanion cleanup] Failed to prune diagnostic entries: " .. tostring(removedDiagnosticCount))
    end

    local currencyAuditOk, currencyCount, changedCurrencyNames = pcall(function()
        local count, changes = AuditCurrencyNames(this.accountWide)
        return count, changes
    end)
    if currencyAuditOk then
        d(string.format("[InventoryCompanion cleanup] Checked %d valid currency IDs.", currencyCount))
        for _, warning in ipairs(changedCurrencyNames) do
            d("[InventoryCompanion cleanup] " .. warning)
        end
    else
        d("[InventoryCompanion cleanup] Failed to audit currency names: " .. tostring(currencyCount))
    end
end

local function CollectTestDiscovery(lines)
    local apiVersion = GetAPIVersion()
    Check(type(apiVersion) == "number" and apiVersion > 0, "Running API version is unavailable")
    table.insert(lines, string.format(
        "INFO Environment: timestamp=%s (Unix UTC); game=%s; API=%d; server=%s; language=%s",
        tostring(GetTimeStamp()), GetESOVersionString(), apiVersion, GetWorldName(), GetCVar("language.2")
    ))
    table.insert(lines, string.format(
        "INFO Installation: %s; runtime version=%s; ESO Plus=%s; bank=%s",
        this.Name, this.Version,
        tostring(IsESOPlusSubscriber()), IsBankOpen() and "open" or "closed"
    ))

    local manager = GetAddOnManager()
    local foundInstallation = false
    for index = 1, manager:GetNumAddOns() do
        local name, _, _, _, enabled, state, isOutOfDate = manager:GetAddOnInfo(index)
        if enabled then
            local version = manager:GetAddOnVersion(index)
            Check(type(version) == "number" and version >= 0 and version % 1 == 0,
                "Integer AddOnVersion is unavailable for " .. tostring(name))
            table.insert(lines, string.format(
                "INFO Enabled add-on: %s; AddOnVersion=%s; state=%s; outOfDate=%s",
                name, tostring(version), tostring(state), tostring(isOutOfDate)
            ))
            if name == this.Name then
                foundInstallation = true
            end
        end
    end
    Check(foundInstallation, "Running installation was not found among enabled add-ons")

    for _, entry in ipairs({
        { name = "Alliance Points", id = CURT_ALLIANCE_POINTS },
        { name = "Transmute Crystals", id = CURT_TRANSMUTE_CRYSTALS },
        { name = "Trade Bars", id = CURT_TRADE_BARS },
    }) do
        local valid = entry.id ~= nil and IsCurrencyValid(entry.id)
        table.insert(lines, string.format(
            "INFO Conditional currency coverage: %s; ID=%s; available=%s",
            entry.name, tostring(entry.id), tostring(valid)
        ))
        if not valid then
            table.insert(lines, "WARN Currency message scenarios unavailable for " .. entry.name)
        elseif entry.id == CURT_TRANSMUTE_CRYSTALS then
            local location = GetCurrencyPlayerStoredLocation(entry.id)
            local capped = IsCurrencyCapped(entry.id, location)
            table.insert(lines, "INFO Transmute Crystals capped-colour assertions enabled=" .. tostring(capped))
            if not capped then
                table.insert(lines, "WARN Transmute Crystals capped-colour assertions are not exercised")
            end
        end
    end
    table.insert(lines, "INFO Human evidence still required: Live/PTS channel, candidate SHA256/installation verification, manifest API/minimum-version comparison, UI/event delivery, transfers, persistence and collision checks.")
    table.insert(lines, "INFO Safety: live scans are read-only; no inventory transfers or intentional saved-variable writes.")
end

local function CheckAutoCategoryRuntime()
    local ac = AutoCategory
    if ac == nil then
        return "WARN AutoCategory runtime check skipped: optional dependency is not loaded."
    end
    Check(type(ac) == "table", "AutoCategory namespace is incompatible")
    Check(type(ac.Plugins) == "table", "AutoCategory plugin registry is unavailable")
    local plugin = ac.Plugins["Inventory Companion"]
    Check(type(plugin) == "table" and type(plugin.predef) == "table" and #plugin.predef > 0,
        "Inventory Companion plugin was not registered with AutoCategory")

    if ac.Inited ~= true then
        return "WARN AutoCategory runtime check pending: plugin is registered, but AutoCategory has not initialized; rerun Debug Key after entering the world."
    end

    local contexts = {
        { title = "Backpack", bagType = AC_BAG_TYPE_BACKPACK },
        { title = "Bank", bagType = AC_BAG_TYPE_BANK },
        { title = "Guild Bank", bagType = AC_BAG_TYPE_GUILDBANK },
        { title = "House Bank", bagType = AC_BAG_TYPE_HOUSEBANK },
        { title = "Crafting Station", bagType = AC_BAG_TYPE_CRAFTSTATION },
        { title = "Craft Bag", bagType = AC_BAG_TYPE_CRAFTBAG },
        { title = "Furniture Vault", bagType = AC_BAG_TYPE_FURNVAULT },
    }
    Check(type(ac.saved) == "table" and type(ac.saved.bags) == "table",
        "AutoCategory active profile assignments are unavailable after initialization")
    local ownedByContext = {}
    local ownedTotal = 0
    for _, context in ipairs(contexts) do
        local bag = ac.saved.bags[context.bagType]
        Check(type(bag) == "table" and type(bag.rules) == "table",
            "AutoCategory active assignments are missing for " .. context.title)
        local owned = 0
        for _, assignment in ipairs(bag.rules) do
            Check(type(assignment) == "table", "AutoCategory assignment is malformed in " .. context.title)
            if assignment.icOwned == true then
                owned = owned + 1
            end
        end
        ownedByContext[context.title] = owned
        ownedTotal = ownedTotal + owned
    end

    local enabled = this.GetAutoCategoryState().enabled
    local status, message = this.AutoCategoryIntegration.GetStatus()
    if enabled and status == "pending" then
        return "WARN AutoCategory runtime check pending: active bags exist, but projection has not completed; rerun Debug Key shortly."
    end
    if enabled and status == "unsupported" then
        return "WARN AutoCategory integration paused by the external AutoCategory layout: " .. tostring(message)
    end
    Check(enabled and status == "available" or not enabled and status == "disabled",
        "AutoCategory integration state mismatch (" .. tostring(status) .. "): " .. tostring(message))

    local groups = 0
    for ruleKey, rule in pairs(this.GetRuntimeRules()) do
        if ruleKey ~= "miscellaneous" and rule.isPreloaded ~= nil then
            groups = groups + 1
        end
    end
    for _, context in ipairs(contexts) do
        local expected = enabled and groups + 1 or 0
        Check(ownedByContext[context.title] == expected,
            string.format("AutoCategory %s has %d Inventory Companion assignments; expected %d",
                context.title, ownedByContext[context.title], expected))
    end
    return string.format(
        "PASS AutoCategory runtime startup: plugin registered; AutoCategory initialized; integration %s; %d ordinary groups plus Other; %d managed assignments across seven contexts.",
        enabled and "active" or "disabled", groups, ownedTotal
    )
end

-- The private test addon adds its checks to the same run. Those that replace game functions are never released.
local extraTests
function this.SetExtraTests(run)
    assert(type(run) == "function" and not extraTests, "Extra tests must be set once, with a function")
    extraTests = run
end

local function FinishTestReport(reportLines, options, passed, total)
    local releaseResult, releaseReason = options.readOnly, nil
    if not options.readOnly then
        releaseResult, releaseReason = this.DiagnosticLog.CompleteReleaseSuite(passed, total)
    end
    if not releaseResult then
        local failure = "Release suite result NOT saved: " .. tostring(releaseReason)
        d("[InventoryCompanion tests] " .. failure)
        LibTimsUtilities.Messages.ShowAlertSmall(failure)
    end
    local completion = string.format("Tests complete: %d/%d passed.", passed, total)
    local report, reason = this.DiagnosticLog.RecordTestReport(reportLines)
    if options.verbose or options.veryverbose then
        for _, line in ipairs(reportLines) do d(line) end
    else
        d("[InventoryCompanion tests] " .. completion)
    end
    LibTimsUtilities.Messages.ShowAlertSmall(completion)
    if report then
        if options.verbose or options.veryverbose then
            d(string.format("[InventoryCompanion tests] Report #%d recorded in diagnostic SavedVariables memory. "
                .. "/reloadui or log out before reading the saved file.", report.sequence))
        end
    else
        local failure = "Report NOT saved: " .. tostring(reason)
        d("[InventoryCompanion tests] " .. failure)
        LibTimsUtilities.Messages.ShowAlertSmall(failure)
    end
end

local function RunTests(arguments)
    if not this.state or not this.state.isLoaded then
        d("[InventoryCompanion tests] Addon is not fully loaded.")
        return
    end

    local options = {}
    for option in tostring(arguments or ""):lower():gmatch("%S+") do
        if option ~= "verbose" and option ~= "veryverbose" and option ~= "copy"
            and option ~= "autocategory" and option ~= "trackerperf" then
            d("[InventoryCompanion tests] Usage: /ictest [verbose] [veryverbose] [copy] [autocategory] [trackerperf]")
            return
        end
        options[option] = true
    end

    -- The read-only checks alone must never count as a tested release.
    options.readOnly = extraTests == nil
    if not options.readOnly then this.DiagnosticLog.BeginReleaseSuite() end
    local liveScanIterations = 100
    local liveScanLimitMs = 600
    local liveScanMs
    local liveItemCount
    local bankOpenDuringLiveScan = IsBankOpen()

    local original = {
        getBagContents = this.InventoryScanner.GetBagContents,
    }

    local results = {}
    local passed = 0
    local autoCategory = this.AutoCategoryIntegration
    local autoCategoryInitiallyFaulted = autoCategory.IsFaulted()
    local discovery = {}
    local discoveryOk, discoveryError = pcall(CollectTestDiscovery, discovery)
    if discoveryOk then
        passed = passed + 1
        table.insert(results, "PASS Runtime and dependency discovery")
    else
        table.insert(results, "FAIL Runtime and dependency discovery: " .. tostring(discoveryError))
    end
    local autoCategoryOk, autoCategoryResult = pcall(CheckAutoCategoryRuntime)
    if autoCategoryOk then
        if autoCategoryResult:sub(1, 5) ~= "WARN " then passed = passed + 1 end
        table.insert(results, autoCategoryResult)
    else
        table.insert(results, "FAIL AutoCategory runtime startup: " .. tostring(autoCategoryResult))
    end
    for _, line in ipairs(this.AutoCategoryIntegration.GetOrphanedAssignmentReport(options.veryverbose == true)) do
        table.insert(discovery, line)
    end

    local liveBagIds = this.GetTrackerBagIdList()

    local scanOk, scanError = pcall(function()
        local startedAt = GetGameTimeMilliseconds()
        for iteration = 1, liveScanIterations do
            local contents = original.getBagContents(liveBagIds)
            if iteration == liveScanIterations then
                liveItemCount = #contents
                for _, itemData in ipairs(contents) do
                    Check(itemData.itemId and itemData.itemId > 0, "Live scan returned an invalid item ID")
                    Check(itemData.link and itemData.link ~= "", "Live scan returned an empty item link")
                    Check(type(itemData.count) == "number", "Live scan returned an invalid stack count")
                end
            end
        end
        liveScanMs = GetGameTimeMilliseconds() - startedAt
    end)

    if scanOk then
        local result = string.format(
            "PASS Live read-only scan: %d scans, %d occupied entries on final scan, bank %s",
            liveScanIterations,
            liveItemCount,
            bankOpenDuringLiveScan and "open" or "closed"
        )
        if liveScanMs > liveScanLimitMs then
            result = string.format(
                "FAIL %s; took %d ms (target <= %d ms)",
                result:sub(6),
                liveScanMs,
                liveScanLimitMs
            )
        else
            passed = passed + 1
        end
        table.insert(results, result)
    else
        table.insert(results, "FAIL Live read-only scan: " .. tostring(scanError))
    end

    local trackerBuildSummary
    local trackerBuildOk, trackerBuildError = pcall(function()
        local sampleCount = 3
        local samples, sampleDetails = {}, {}
        local bagReads = 0
        for sample = 1, sampleCount do
            local sampleEntries, sampleBagReads = 0, 0
            this.InventoryScanner.GetBagContents = function(bagIds, selectFunc)
                sampleBagReads = sampleBagReads + 1
                local contents = original.getBagContents(bagIds, selectFunc)
                sampleEntries = sampleEntries + #contents
                return contents
            end
            local startedAt = GetGameTimeMilliseconds()
            local buildOk, displayList, _, snapshot, differentIds = pcall(this.GetTrackerDisplayList)
            samples[sample] = GetGameTimeMilliseconds() - startedAt
            this.InventoryScanner.GetBagContents = original.getBagContents
            if not buildOk then error(displayList, 0) end

            local itemCount = 0
            for _ in pairs(snapshot.items) do itemCount = itemCount + 1 end
            bagReads = sampleBagReads
            sampleDetails[sample] = string.format("%dms/%d occupied entries/%d snapshot IDs/%d differing/%d rows",
                samples[sample], sampleEntries, itemCount, differentIds, #displayList)
        end
        local sortedSamples = {}
        for index, elapsed in ipairs(samples) do sortedSamples[index] = elapsed end
        table.sort(sortedSamples)
        trackerBuildSummary = string.format(
            "%d probe samples [%s]; min/median/max %d/%d/%d ms; %d bag reads/sample; bank %s; acceptance limit pending",
            sampleCount,
            table.concat(sampleDetails, "; "),
            sortedSamples[1],
            sortedSamples[math.ceil(sampleCount / 2)],
            sortedSamples[sampleCount],
            bagReads,
            bankOpenDuringLiveScan and "open" or "closed"
        )
    end)
    this.InventoryScanner.GetBagContents = original.getBagContents
    if not trackerBuildOk then
        table.insert(results, "FAIL Real-inventory tracker-build probe: " .. tostring(trackerBuildError))
    end

    -- AutoCategory live performance: read-only reorder preflights plus AutoCategory's own registry rebuild
    -- and compile, the operations a group create or rename triggers. Writes no assignments or saved data.
    local autoCategoryPreflightIterations = 5
    local autoCategoryPreflightLimitMs = 250
    local autoCategoryCompileLimitMs = 250
    local autoCategoryPreflightMs, autoCategoryCompileMs
    if AutoCategory == nil or AutoCategory.Inited ~= true
        or not this.AutoCategoryIntegration.IsAvailable() or not this.GetAutoCategoryState().enabled then
        table.insert(results,
            "WARN AutoCategory live performance skipped: integration is not active; enable it and rerun for timing coverage.")
    else
        local perfOk, perfError = pcall(function()
            local startedAt = GetGameTimeMilliseconds()
            for _ = 1, autoCategoryPreflightIterations do
                local prepared, failure = this.AutoCategoryIntegration.PreflightAutoCategory()
                Check(prepared ~= nil, "AutoCategory preflight failed: " .. tostring(failure))
            end
            autoCategoryPreflightMs = GetGameTimeMilliseconds() - startedAt
            startedAt = GetGameTimeMilliseconds()
            AutoCategory.cacheRuleInitialize()
            AutoCategory.RulesW.CompileAll(AutoCategory.RulesW)
            autoCategoryCompileMs = GetGameTimeMilliseconds() - startedAt
        end)
        if perfOk then
            local result = string.format(
                "PASS AutoCategory live performance: %d reorder preflights %d/%d ms; rule registry rebuild and compile %d/%d ms",
                autoCategoryPreflightIterations, autoCategoryPreflightMs, autoCategoryPreflightLimitMs,
                autoCategoryCompileMs, autoCategoryCompileLimitMs)
            if autoCategoryPreflightMs > autoCategoryPreflightLimitMs
                or autoCategoryCompileMs > autoCategoryCompileLimitMs then
                result = "FAIL " .. result:sub(6)
            else
                passed = passed + 1
            end
            table.insert(results, result)
        else
            table.insert(results, "FAIL AutoCategory live performance: " .. tostring(perfError))
        end
    end

    if extraTests then
        local extraPassed, extraSummary = extraTests(results, options)
        passed = passed + extraPassed
        table.insert(discovery, extraSummary)
    end
    if not autoCategoryInitiallyFaulted and autoCategory.IsFaulted() then
        local _, message = autoCategory.GetStatus()
        table.insert(results, "FAIL AutoCategory faulted during diagnostics: " .. message)
    end

    local total = #results
    local summary = string.format("[InventoryCompanion tests] %d/%d passed; %d live backpack/bank%s scans (bank %s): %d/%d ms, %d occupied entries",
        passed,
        total,
        liveScanIterations,
        IsESOPlusSubscriber() and "/craft-bag" or "",
        bankOpenDuringLiveScan and "open" or "closed",
        liveScanMs or 0,
        liveScanLimitMs,
        liveItemCount or 0
    )
    if trackerBuildSummary then
        summary = summary .. "; real tracker build " .. trackerBuildSummary
    end
    if autoCategoryPreflightMs then
        summary = summary .. string.format(
            "; %d AutoCategory preflights: %d/%d ms; AC rule rebuild+compile: %d/%d ms",
            autoCategoryPreflightIterations, autoCategoryPreflightMs, autoCategoryPreflightLimitMs,
            autoCategoryCompileMs, autoCategoryCompileLimitMs)
    end

    local reportLines = { summary }
    for _, line in ipairs(discovery) do
        table.insert(reportLines, "[InventoryCompanion tests] " .. line)
    end
    for _, result in ipairs(results) do
        table.insert(reportLines, "[InventoryCompanion tests] " .. result)
    end
    for _, line in ipairs(this.GetItemTransferDiagnosticLines()) do
        table.insert(reportLines, line)
    end
    if options.autocategory then
        local ok, diagnostic = pcall(this.AutoCategoryIntegration.BuildDebugReport)
        if ok then
            for line in (diagnostic .. "\n"):gmatch("(.-)\n") do
                table.insert(reportLines, line)
            end
        else
            table.insert(reportLines,
                "[InventoryCompanion AutoCategory diagnostics] Collection failed: " .. tostring(diagnostic))
        end
    end

    if options.trackerperf then
        this.RunTrackerPerformanceTest(function(performanceReport)
            for line in (performanceReport .. "\n"):gmatch("(.-)\n") do
                table.insert(reportLines, line)
            end
            FinishTestReport(reportLines, options, passed, total)
        end)
        return
    end

    FinishTestReport(reportLines, options, passed, total)
end

this.RunTests = RunTests
SLASH_COMMANDS["/ictest"] = RunTests
SLASH_COMMANDS["/icclean"] = RunCleanup
SLASH_COMMANDS["/icbankitems"] = RunBankItems
