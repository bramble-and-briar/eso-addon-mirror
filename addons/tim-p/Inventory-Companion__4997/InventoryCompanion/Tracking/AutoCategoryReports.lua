-- Tracking/AutoCategoryReports.lua
-- Reports on the AutoCategory integration, and the tools that test it.
local this = InventoryCompanion
local integration = this.AutoCategoryIntegration
local acState = this.AutoCategoryState
local contexts = acState.contexts
local contextByKey = acState.contextByKey
local status = acState.status
local CopySavedValue = acState.CopySavedValue
local IntegrationSnapshot = acState.IntegrationSnapshot
local CheckExternalShape = acState.CheckExternalShape
local CheckActiveAssignments = acState.CheckActiveAssignments
local FormatSavedValue = acState.FormatSavedValue
local acGroups = this.AutoCategoryGroups
local pluginName = acGroups.pluginName
local otherRuleKey = acGroups.otherRuleKey
local GetRuntimeRules = acGroups.GetRuntimeRules
local IsOrdinaryRule = acGroups.IsOrdinaryRule
local BuildDefinitions = acGroups.BuildDefinitions
local CheckDefinitionCollision = acGroups.CheckDefinitionCollision

local function CheckDebugCollisionReadiness(ac)
    local shapeOk, shapeFailure = pcall(CheckExternalShape, ac)
    if not shapeOk then
        return false, "AutoCategory API/profile shape is incomplete: " .. tostring(shapeFailure)
    end
    if ac.Inited ~= true then return false, "AutoCategory has not finished initialization." end
    for _, profileName in ipairs({ "acctSaved", "charSaved", "saved" }) do
        local profile = ac[profileName]
        if type(profile) ~= "table" or type(profile.rules) ~= "table" or type(profile.bags) ~= "table" then
            return false, "AutoCategory " .. profileName .. " rules or bags are unavailable."
        end
        for _, context in ipairs(contexts) do
            local bagTypeOk, bagType = pcall(context.bagType)
            if not bagTypeOk then
                return false, "AutoCategory bag type is unavailable for " .. context.title .. "."
            end
            local bag = profile.bags[bagType]
            if type(bag) ~= "table" or type(bag.rules) ~= "table" then
                return false, "AutoCategory " .. profileName .. " assignments are unavailable for "
                    .. context.title .. "."
            end
        end
    end
    return true
end

local function AddSavedRuleDiagnostics(lines, profileName, profile)
    if type(profile) ~= "table" then
        lines[#lines + 1] = "Saved profile " .. profileName .. ": unavailable"
        return
    end
    local savedRules = profile.trackedRules
    if savedRules == nil then
        lines[#lines + 1] = "Saved profile " .. profileName .. ": trackedRules unavailable"
        return
    end
    assert(type(savedRules) == "table", profileName .. ".trackedRules must be a table")
    local identitiesByName, profileKeys = {}, {}
    for ruleKey, baseline in pairs(this.preLoadedRulesets) do
        if ruleKey ~= "miscellaneous" then
            profileKeys[ruleKey] = baseline.displayName
        end
    end
    for ruleKey, saved in pairs(savedRules) do
        assert(type(ruleKey) == "string" and type(saved) == "table",
            profileName .. ".trackedRules contains malformed rule data")
        local baseline = this.preLoadedRulesets[ruleKey]
        local displayName = saved.displayName or (baseline and baseline.displayName) or ruleKey
        profileKeys[ruleKey] = displayName
    end
    local keys = {}
    for ruleKey in pairs(profileKeys) do keys[#keys + 1] = ruleKey end
    table.sort(keys)
    lines[#lines + 1] = "Saved profile " .. profileName .. ": " .. #keys .. " groups (built-in and saved)"
    for _, ruleKey in ipairs(keys) do
        local saved = savedRules[ruleKey]
        local displayName = profileKeys[ruleKey]
        identitiesByName[displayName] = identitiesByName[displayName] or {}
        identitiesByName[displayName][#identitiesByName[displayName] + 1] = ruleKey
        lines[#lines + 1] = string.format("  key=%s name=%s autoCategoryEnabled=%s",
            ruleKey, displayName, tostring(saved and saved.autoCategoryEnabled == true))
    end
    local duplicateNames = {}
    for displayName, ruleKeys in pairs(identitiesByName) do
        if #ruleKeys > 1 then
            table.sort(ruleKeys)
            duplicateNames[#duplicateNames + 1] = { name = displayName, keys = ruleKeys }
        end
    end
    table.sort(duplicateNames, function(left, right) return left.name < right.name end)
    for _, duplicate in ipairs(duplicateNames) do
        lines[#lines + 1] = "  Duplicate profile group name: " .. duplicate.name
            .. " [" .. table.concat(duplicate.keys, ", ") .. "]"
    end
end

function integration.BuildDebugReport()
    local lines = { "[InventoryCompanion AutoCategory diagnostics]" }
    local state, message = integration.GetStatus()
    local snapshot = IntegrationSnapshot()
    local activeProfileName = this.character.useCharacterItemList and "character" or "account-wide"
    local activeProfile = this.GetSettingsProfile()
    lines[#lines + 1] = "Integration state: " .. tostring(state)
    lines[#lines + 1] = "Integration message: " .. tostring(message)
    lines[#lines + 1] = "Faulted: " .. tostring(snapshot.faulted)
        .. "; reconciling: " .. tostring(snapshot.reconciling)
        .. "; AutoCategory loaded: " .. tostring(AutoCategory ~= nil)
        .. "; AutoCategory initialized: " .. tostring(snapshot.autoCategoryInited)
    lines[#lines + 1] = "Active IC profile: " .. activeProfileName
        .. "; integration enabled: " .. tostring(this.GetAutoCategoryState().enabled)
        .. "; setup complete: " .. tostring(activeProfile.autoCategorySetupComplete)

    AddSavedRuleDiagnostics(lines, "account-wide", this.accountWide)
    AddSavedRuleDiagnostics(lines, "character", this.character)

    local runtimeOk, rulesOrFailure = pcall(function()
        assert(type(activeProfile.trackedRules) == "table",
            "Active profile trackedRules are unavailable for read-only inspection")
        return this.GetRuntimeRules(CopySavedValue(activeProfile.trackedRules),
            activeProfile.fcoTestGroupsCreated)
    end)
    if not runtimeOk then
        lines[#lines + 1] = "Runtime group inspection failed: " .. tostring(rulesOrFailure)
    else
        local rules = rulesOrFailure
        local identitiesByName = {}
        local ruleKeys = {}
        for ruleKey, rule in pairs(rules) do
            if IsOrdinaryRule(ruleKey, rule) then
                ruleKeys[#ruleKeys + 1] = ruleKey
                identitiesByName[rule.displayName] = identitiesByName[rule.displayName] or {}
                identitiesByName[rule.displayName][#identitiesByName[rule.displayName] + 1] = ruleKey
            end
        end
        table.sort(ruleKeys)
        for _, ruleKey in ipairs(ruleKeys) do
            local rule = rules[ruleKey]
            lines[#lines + 1] = string.format("Runtime group: key=%s name=%s preloaded=%s autoCategoryEnabled=%s",
                ruleKey, rule.displayName, tostring(rule.isPreloaded), tostring(rule.autoCategoryEnabled))
        end
        for displayName, identities in pairs(identitiesByName) do
            if #identities > 1 then
                table.sort(identities)
                lines[#lines + 1] = "Duplicate runtime group name: " .. displayName
                    .. " [" .. table.concat(identities, ", ") .. "]"
            end
        end

        if AutoCategory == nil then
            lines[#lines + 1] = "Category collision preflight: skipped; AutoCategory is not loaded."
        else
            local definitionsOk, definitionsOrFailure = pcall(BuildDefinitions, rules)
            if not definitionsOk then
                lines[#lines + 1] = "Category definition build failed: " .. tostring(definitionsOrFailure)
            else
                local definitions = definitionsOrFailure
                for _, definition in ipairs(definitions) do
                    lines[#lines + 1] = "Desired AutoCategory definition: key="
                        .. tostring(definition.icRuleKey) .. " name=" .. tostring(definition.name)
                end
                local ready, readinessMessage = CheckDebugCollisionReadiness(AutoCategory)
                if not ready then
                    lines[#lines + 1] = "Category collision preflight: incomplete; " .. readinessMessage
                else
                    local collisionOk, collisionFree, collision =
                        pcall(CheckDefinitionCollision, AutoCategory, definitions)
                    if not collisionOk then
                        lines[#lines + 1] = "Category collision preflight raised: " .. tostring(collisionFree)
                    elseif collisionFree then
                        lines[#lines + 1] = "Category collision preflight: clear."
                    else
                        lines[#lines + 1] = "Category collision preflight: " .. tostring(collision)
                    end
                end
            end

            local plugin = type(AutoCategory.Plugins) == "table" and AutoCategory.Plugins[pluginName]
            if type(plugin) == "table" and type(plugin.predef) == "table" then
                for _, definition in ipairs(plugin.predef) do
                    if definition.icIntegrationOwned then
                        lines[#lines + 1] = "Registered plugin definition: key="
                            .. tostring(definition.icRuleKey) .. " name=" .. tostring(definition.name)
                    end
                end
            else
                lines[#lines + 1] = "Registered AutoCategory plugin: unavailable"
            end

            local unavailable = integration.unavailableAssignments
            lines[#lines + 1] = "Unavailable assignments: " .. tostring(#unavailable)
            for _, record in ipairs(unavailable) do
                local context = contextByKey[record.context]
                lines[#lines + 1] = "  " .. (context and context.title or tostring(record.context))
                    .. ": " .. tostring(record.line.name) .. " [key=" .. tostring(record.ruleKey) .. "]"
            end
        end
    end

    if this.autoCategoryFailure ~= nil then
        lines[#lines + 1] = "Stored AutoCategory failure: " .. tostring(this.autoCategoryFailure)
    end
    if this.autoCategoryFailureTraceback ~= nil then
        lines[#lines + 1] = "Stored AutoCategory traceback:\n" .. tostring(this.autoCategoryFailureTraceback)
    end
    return table.concat(lines, "\n")
end

function integration.GetOrphanedAssignmentReport(veryVerbose)
    assert(type(veryVerbose) == "boolean", "AutoCategory recovery report verbosity must be boolean")
    local archived = this.accountWide.debug.autoCategoryRemovedLines
    local restoredCount = 0
    for _, record in ipairs(archived) do
        if record.restored == true then restoredCount = restoredCount + 1 end
    end
    local unavailable = integration.unavailableAssignments
    local lines = {
        "AutoCategory archived assignment lines: " .. tostring(#archived)
            .. "; restored: " .. tostring(restoredCount),
        "Current active-profile mismatches ignored: " .. tostring(#unavailable),
    }
    if veryVerbose then
        for index, record in ipairs(archived) do
            lines[#lines + 1] = string.format("  archive #%d %s context=%s bag=%s index=%d restored=%s line=%s",
                index, record.dateTime, record.context, tostring(record.bagType), record.index,
                tostring(record.restored == true),
                FormatSavedValue(record.line))
        end
        for index, record in ipairs(unavailable) do
            lines[#lines + 1] = string.format("  ignored #%d context=%s bag=%s index=%d key=%s line=%s",
                index, record.context, tostring(record.bagType), record.index, record.ruleKey,
                FormatSavedValue(record.line))
        end
    end
    return lines
end

local testAssignmentKey = "_ic_dev_recovery_test_missing_group"
local testAssignmentName = "IC DEV recovery test (missing group)"
local testScenarios = {}
for scenario = 1, 4 do
    local records = {}
    local count = ({ 3, 7, 30, 5 })[scenario]
    for index = 1, count do
        local group = scenario == 2 and 1 or index
        records[index] = {
            context = scenario == 2 and contexts[index] or contextByKey.backpack,
            key = testAssignmentKey .. "_scenario" .. scenario .. "_group" .. group,
            name = string.format("IC DEV recovery test %d - Group %02d", scenario, group),
        }
    end
    testScenarios[scenario] = records
end

local function IsTestAssignment(row)
    if row.icOwned ~= true then return false end
    if row.icRuleKey == testAssignmentKey and row.name == testAssignmentName then return true end
    for _, records in ipairs(testScenarios) do
        for _, record in ipairs(records) do
            if row.icRuleKey == record.key and row.name == record.name then return true end
        end
    end
    return false
end

local function RemoveTestRows()
    local removed = 0
    for _, context in ipairs(contexts) do
        local rows = AutoCategory.saved.bags[context.bagType()].rules
        for index = #rows, 1, -1 do
            if IsTestAssignment(rows[index]) then
                table.remove(rows, index)
                removed = removed + 1
            end
        end
    end
    return removed
end

local function GetTestAssignmentList()
    CheckExternalShape(AutoCategory)
    assert(AutoCategory.Inited == true, "AutoCategory must finish loading before saved-data testing")
    CheckActiveAssignments(AutoCategory)
    return AutoCategory.saved.bags[contextByKey.backpack.bagType()].rules
end

local testMutationDialogRegistered = false

function integration.ShowTestMutation(action, scenario)
    assert(action == "inject" or action == "remove", "Unknown AutoCategory test mutation")
    assert(scenario == nil or action == "inject" and testScenarios[scenario] ~= nil,
        "Unknown AutoCategory injection scenario")
    GetTestAssignmentList()
    if not testMutationDialogRegistered then
        LibTimsUtilities.RegisterConfirmation("InventoryCompanion_AUTOCATEGORY_TEST_MUTATION", {
            title = "Modify AutoCategory Test Data",
            text = function(data)
                if data.action == "inject" then
                    return "Insert deliberately malformed test assignments into the current AutoCategory profile?"
                        .. "\nThis modifies saved settings and may put the integration into recovery."
                        .. "\nBack up your settings first. Use /icactest remove to clean up test assignments."
                end
                return "Remove reserved Inventory Companion test assignments from the current AutoCategory profile?"
                    .. "\nThis modifies saved settings and may retry synchronization. Other assignments are preserved."
            end,
            confirmText = SI_DIALOG_CONFIRM,
            onConfirm = function(data)
                assert(data.profile == this.GetSettingsProfile(), "AutoCategory test IC profile changed")
                assert(data.autoCategoryProfile == AutoCategory.saved, "AutoCategory test AC profile changed")
                if data.action == "inject" then
                    integration.InjectTestAssignment(data.scenario)
                else
                    integration.RemoveTestAssignment()
                end
            end,
        })
        testMutationDialogRegistered = true
    end
    ZO_Dialogs_ShowDialog("InventoryCompanion_AUTOCATEGORY_TEST_MUTATION", {
        action = action, scenario = scenario, profile = this.GetSettingsProfile(),
        autoCategoryProfile = AutoCategory.saved,
    })
end

function integration.InjectTestAssignment(scenario)
    GetTestAssignmentList()
    assert(scenario == nil or testScenarios[scenario] ~= nil, "Unknown AutoCategory injection scenario")
    local records = scenario and testScenarios[scenario] or {
        { context = contextByKey.backpack, key = testAssignmentKey, name = testAssignmentName },
    }
    local rules = GetRuntimeRules()
    for _, record in ipairs(records) do
        assert(rules[record.key] == nil, "The reserved test group key already exists in IC: " .. record.key)
        assert(AutoCategory.GetRuleByName(record.name) == nil,
            "The reserved test category name already exists: " .. record.name)
    end
    local removed = RemoveTestRows()
    if removed > 0 then
        d("[InventoryCompanion] Removed " .. removed .. " prior test scenario row(s) from the active AC profile.")
        if integration.NeedsRecovery() then integration.RetrySynchronization() end
    end
    assert(integration.IsEditorActive(), "Start with a working enabled integration before injecting test data")
    for _, record in ipairs(records) do
        local assignments = AutoCategory.saved.bags[record.context.bagType()].rules
        assignments[#assignments + 1] = {
            name = record.name, icOwned = true, icRuleKey = record.key,
            runpriority = "IC DEV invalid priority", showpriority = 1, isHidden = false,
        }
    end
    d("[InventoryCompanion] Inserted " .. #records .. " malformed-priority IC-owned assignment(s) for "
        .. (scenario and ("scenario " .. scenario) or "the original single-row test") .. " into the active AC profile."
        .. " Use Repair affected assignments in the IC AutoCategory panel, or confirm /icactest remove in this same AC profile.")
    integration.ProjectAutoCategory()
end

function integration.RemoveTestAssignment()
    GetTestAssignmentList()
    local removed = RemoveTestRows()
    d("[InventoryCompanion] Removed " .. removed .. " test assignment(s) from the active AC profile.")
    if integration.NeedsRecovery() then integration.RetrySynchronization() end
    return removed
end

function integration.VerifyTestAssignment()
    GetTestAssignmentList()
    local profile = this.GetSettingsProfile()
    local acScope = "unidentified active profile"
    if AutoCategory.saved.bags == AutoCategory.acctSaved.bags then
        acScope = "account-wide"
    elseif AutoCategory.saved.bags == AutoCategory.charSaved.bags then
        acScope = "current character"
    end
    local counts = { test = 0, managed = 0, native = 0, unavailable = 0 }
    local lines = {
        "[InventoryCompanion] AutoCategory saved-data verification (read-only)",
        "IC profile: " .. (profile == this.accountWide and "account-wide" or "current character"),
        "AC profile: " .. acScope,
        "Integration status: " .. status.state,
        "Saved enablement: " .. tostring(this.accountWide.autoCategoryIntegrationEnabled == true),
        "Setup complete: " .. tostring(profile.autoCategorySetupComplete == true),
        "The reserved injected test row is checked separately from real IC-owned assignments.",
        "",
    }
    for _, context in ipairs(contexts) do
        local contextCounts = { test = 0, managed = 0, native = 0, unavailable = 0 }
        local details = {}
        for _, row in pairs(AutoCategory.saved.bags[context.bagType()].rules) do
            assert(type(row) == "table", "Cannot verify a malformed AC assignment list")
            if IsTestAssignment(row) then
                contextCounts.test = contextCounts.test + 1
            end
            if row.icOwned == true then
                contextCounts.managed = contextCounts.managed + 1
                local key = row.icRuleKey
                local reason
                if type(key) ~= "string" or key == "" then
                    reason = "missing or invalid IC group key"
                elseif key ~= otherRuleKey and this.preLoadedRulesets[key] == nil and profile.trackedRules[key] == nil then
                    reason = "group missing from selected IC profile"
                end
                if reason then
                    contextCounts.unavailable = contextCounts.unavailable + 1
                    details[#details + 1] = "  Unavailable: " .. tostring(row.name)
                        .. " [key=" .. tostring(key) .. "]: " .. reason
                end
            else
                contextCounts.native = contextCounts.native + 1
            end
        end
        lines[#lines + 1] = context.title .. ": test=" .. contextCounts.test
            .. ", IC-owned=" .. contextCounts.managed .. ", native=" .. contextCounts.native
            .. ", unavailable=" .. contextCounts.unavailable
        for _, detail in ipairs(details) do lines[#lines + 1] = detail end
        for key, value in pairs(contextCounts) do counts[key] = counts[key] + value end
    end
    local result
    if counts.test > 0 then result = "test item still present"
    elseif counts.managed > 0 then result = "item gone"
    else result = "everything gone - its lonely in here" end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Reserved test row result: " .. result
    lines[#lines + 1] = "Real assignment check: " .. counts.unavailable .. " unavailable IC-owned assignment(s)."
    lines[#lines + 1] = "'item gone' means only that the reserved test row is absent; it does not prove a real repair succeeded."
    lines[#lines + 1] = "Totals: test=" .. counts.test .. ", IC-owned=" .. counts.managed
        .. ", native=" .. counts.native .. ", unavailable=" .. counts.unavailable
    lines[#lines + 1] = "Read-only check of loaded AC saved tables across all seven supported contexts."
        .. " Native categories are not reset; inactive profiles and files on disk were not checked."
        .. " Run again after /reloadui to verify the persisted result."
    local report = table.concat(lines, "\n")
    integration.lastVerificationReport = report
    d("[InventoryCompanion] " .. result .. " (test=" .. counts.test .. ", IC-owned=" .. counts.managed
        .. ", native=" .. counts.native .. ", unavailable=" .. counts.unavailable .. ").")
    d("[InventoryCompanion] 'item gone' checks the reserved test row only. Full report opens in the error window.")
    return counts, report
end

function integration.ShowTestVerification()
    local _, report = integration.VerifyTestAssignment()
    -- This deliberate report is not an integration failure and must bypass Run.
    error(report, 0)
end
