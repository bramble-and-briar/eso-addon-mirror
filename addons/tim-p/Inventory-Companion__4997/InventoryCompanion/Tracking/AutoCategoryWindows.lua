-- Tracking/AutoCategoryWindows.lua
-- The windows that set up, repair and reset the AutoCategory integration.
local this = InventoryCompanion
local integration = this.AutoCategoryIntegration
local acState = this.AutoCategoryState
local contexts = acState.contexts
local contextByKey = acState.contextByKey
local status = acState.status
local CopySavedValue = acState.CopySavedValue
local SetStatus = acState.SetStatus
local AppendTraceback = acState.AppendTraceback
local CheckExternalShape = acState.CheckExternalShape
local CheckActiveAssignments = acState.CheckActiveAssignments
local FormatSavedValue = acState.FormatSavedValue
local SetPendingStatus = acState.SetPendingStatus
local acGroups = this.AutoCategoryGroups
local pluginName = acGroups.pluginName
local GetRuntimeRules = acGroups.GetRuntimeRules
local IsOrdinaryRule = acGroups.IsOrdinaryRule
local BuildDefinitions = acGroups.BuildDefinitions
local acOrder = this.AutoCategoryOrder
local FindUnavailableAssignments = acOrder.FindUnavailableAssignments
local BuildPlans = acOrder.BuildPlans
local acSync = this.AutoCategorySync
local CaptureAssignmentState = acSync.CaptureAssignmentState
local RestoreAssignmentState = acSync.RestoreAssignmentState
local ProjectPlans = acSync.ProjectPlans
local ClearAutoCategoryItemCache = acSync.ClearAutoCategoryItemCache
local CancelPendingReconcile = acSync.CancelPendingReconcile
local EndProjection = acSync.EndProjection

local resetProfile

function integration.IsAwaitingSetup()
    local profile = this.GetSettingsProfile()
    return resetProfile == profile and this.accountWide.autoCategoryIntegrationEnabled ~= true
        and profile.autoCategorySetupComplete ~= true
end

function integration.CanRepairAssignments()
    return integration.NeedsRecovery() and #integration.unavailableAssignments > 0
end

local function PrepareAssignmentRepair()
    assert(integration.CanRepairAssignments(), "No specific assignment repair is available for this failure")
    this.ValidateAutoCategoryRecoveryData()
    local ac = AutoCategory
    CheckExternalShape(ac)
    CheckActiveAssignments(ac)
    local rules = GetRuntimeRules()
    assert(next(this.preLoadedRulesets) ~= nil, "Cannot repair assignments without loaded baseline groups")
    for ruleKey in pairs(this.preLoadedRulesets) do
        local saved = this.GetSettingsProfile().trackedRules[ruleKey]
        assert(rules[ruleKey] ~= nil or saved and saved.deletedBuiltIn == true,
            "Cannot repair assignments with an incomplete IC runtime: " .. ruleKey)
    end
    for ruleKey, saved in pairs(this.GetSettingsProfile().trackedRules) do
        assert(rules[ruleKey] ~= nil or saved.deletedBuiltIn == true,
            "Cannot repair assignments with an incomplete IC runtime: " .. ruleKey)
    end
    local unavailable = FindUnavailableAssignments(ac, BuildDefinitions(rules), rules)
    assert(#unavailable > 0, "Assignments changed; retry synchronization before attempting repair")
    local skipped = {}
    for _, record in ipairs(unavailable) do
        skipped[ac.saved.bags[record.bagType].rules[record.index]] = true
    end
    local plans, order, profile = BuildPlans(nil, nil, nil, skipped)
    assert(plans ~= nil, "Assignment repair could not produce a valid synchronization plan")
    return { plans = plans, order = order, profile = profile, bags = ac.saved.bags }, unavailable
end

function integration.RepairAffectedAssignments(expectedProfile, expectedSaved, expectedRows)
    assert(integration.NeedsRecovery(), "Assignment repair requires a failure state")
    local ok, prepared, removed = pcall(PrepareAssignmentRepair)
    if not ok then
        d("[InventoryCompanion] Assignment repair was not applied: " .. tostring(prepared))
        return false
    end
    assert(prepared.profile == expectedProfile and AutoCategory.saved == expectedSaved,
        "Active profiles changed while the repair confirmation was open; no repair was applied")
    assert(#removed == #expectedRows, "Repair candidates changed; reopen the repair confirmation")
    for index, record in ipairs(removed) do
        local expected = expectedRows[index]
        assert(record.context == expected.context and record.index == expected.index
            and FormatSavedValue(record.line) == FormatSavedValue(expected.line),
            "Repair candidates changed; reopen the repair confirmation")
    end
    -- Session-only copies avoid changing the saved schema or feeding the legacy restore archive.
    integration.lastRepairBackup = { saved = expectedSaved, profile = expectedProfile, rows = removed }
    local assignmentSnapshot = CaptureAssignmentState(AutoCategory)
    local originalOrder = expectedProfile.autoCategoryOrder
    this.autoCategoryFailure = nil
    this.autoCategoryFailureTraceback = nil
    SetPendingStatus("Repairing AutoCategory assignments.")
    for _, plan in pairs(prepared.plans) do plan.forceRefresh = true end
    ClearAutoCategoryItemCache()
    integration.ProjectAutoCategory(prepared)
    local recovered = not integration.NeedsRecovery() and status.state == "available"
    if recovered then
        integration.unavailableAssignments = {}
    else
        RestoreAssignmentState(AutoCategory, assignmentSnapshot)
        expectedProfile.autoCategoryOrder = originalOrder
    end
    this.Changes.Announce("AutoCategoryStatus")
    d("[InventoryCompanion] " .. (recovered
        and ("Removed " .. #removed .. " affected IC-owned assignment(s) from the active AC profile and synchronized."
            .. " Recovery copies are available for this session.")
        or "Assignment repair did not recover integration; assignment changes were rolled back. See recovery details."))
    return recovered
end

local repairDialogRegistered = false
function integration.ShowAssignmentRepair()
    local ok, prepared, removed = pcall(PrepareAssignmentRepair)
    if not ok then
        d("[InventoryCompanion] Assignment repair is unavailable: " .. tostring(prepared))
        return false
    end
    if not repairDialogRegistered then
        LibTimsUtilities.RegisterConfirmation("InventoryCompanion_AUTOCATEGORY_REPAIR", {
            title = "Repair AutoCategory Assignments",
            text = function(data) return data.summary end,
            confirmText = SI_DIALOG_CONFIRM,
            onConfirm = function(data) integration.RepairAffectedAssignments(data.profile, data.saved, data.rows) end,
        })
        repairDialogRegistered = true
    end
    local summary = { "Remove " .. #removed
        .. " affected IC-owned assignment(s) from the active AutoCategory profile, then synchronize:", "" }
    local shown = #removed <= 5 and #removed or 3
    for index = 1, shown do
        local record = removed[index]
        summary[#summary + 1] = contextByKey[record.context].title .. ": " .. LibTimsUtilities.Text.EscapeEsoMarkup(record.line.name)
    end
    if #removed > shown then
        summary[#summary + 1] = "... and " .. (#removed - shown) .. " more."
        summary[#summary + 1] = "To see everything that will change, cancel and review the scrollable details in the recovery panel."
    end
    summary[#summary + 1] = "\nIC groups, saved IC order, native AC categories and inactive profiles are preserved."
        .. " Copies of removed rows are retained for this session only; back up saved variables before repair."
    ZO_Dialogs_ShowDialog("InventoryCompanion_AUTOCATEGORY_REPAIR", {
        profile = prepared.profile, saved = AutoCategory.saved, rows = removed, summary = table.concat(summary, "\n"),
    })
    return true
end

local function PrepareIntegrationReset()
    local ac = AutoCategory
    CheckExternalShape(ac)
    assert(ac.Inited == true and ac.Plugins[pluginName] ~= nil,
        "AutoCategory must finish loading the IC plugin before integration can be reset")
    CheckActiveAssignments(ac)
    local rows = {}
    for _, context in ipairs(contexts) do
        local assignments = ac.saved.bags[context.bagType()].rules
        local count = 0
        for index in pairs(assignments) do
            assert(type(index) == "number" and index >= 1 and index % 1 == 0,
                "A malformed AC assignment list prevents a safe integration-only reset")
            count = count + 1
        end
        for index = 1, count do
            local row = assignments[index]
            assert(type(row) == "table", "An unidentified malformed AC row prevents a safe integration-only reset")
            if row.icOwned == true then
                rows[#rows + 1] = {
                    context = context.key, index = index, line = CopySavedValue(row),
                }
            end
        end
    end
    return { profile = this.GetSettingsProfile(), saved = ac.saved, rows = rows }
end

function integration.ResetIntegration(expected, preset)
    assert(preset == "ic" or preset == "ac", "Reset requires a chosen starting arrangement")
    local current = PrepareIntegrationReset()
    assert(current.profile == expected.profile and current.saved == expected.saved,
        "Active profiles changed while reset confirmation was open; no reset was applied")
    assert(FormatSavedValue(current.rows) == FormatSavedValue(expected.rows),
        "IC-owned AC assignments changed; reopen the reset confirmation")
    local ac, profile = AutoCategory, current.profile
    local fields = {
        "autoCategorySetupComplete", "autoCategoryOrder", "autoCategoryInitialized",
    }
    local prior = {}
    local priorEnabled = this.accountWide.autoCategoryIntegrationEnabled
    for _, field in ipairs(fields) do prior[field] = profile[field] end
    local snapshot = CaptureAssignmentState(ac)
    integration.lastResetBackup = { saved = current.saved, profile = profile, rows = current.rows, fields = prior }
    local previousResetProfile = resetProfile
    CancelPendingReconcile()
    local ok, failure = xpcall(function()
        local order = { contexts = {} }
        assert(type(prior.autoCategoryOrder) == "table" and type(prior.autoCategoryOrder.contexts) == "table",
            "Reset cannot preserve inclusion: saved context data is malformed")
        for _, context in ipairs(contexts) do
            order.contexts[context.key] = { display = {}, matching = {}, hidden = {}, displayPositions = {} }
            local previous = prior.autoCategoryOrder.contexts[context.key]
            assert(type(previous) == "table" and type(previous.hidden) == "table",
                "Reset cannot preserve inclusion: saved exclusions are malformed in " .. context.title)
            for reference, hidden in pairs(previous.hidden) do
                assert(type(reference) == "string" and type(hidden) == "boolean",
                    "Reset cannot preserve malformed inclusion data in " .. context.title)
                if reference:sub(1, 3) == "ic:" then order.contexts[context.key].hidden[reference] = hidden end
            end
        end
        profile.autoCategoryInitialized = nil
        profile.autoCategoryOrder = order
        this.ValidateAutoCategoryRecoveryData()
        this.autoCategoryFailure = nil
        this.autoCategoryFailureTraceback = nil
        integration.lastFailureReport = nil
        integration.unavailableAssignments = {}
        SetPendingStatus("Rebuilding AutoCategory integration.")
        local removals = {}
        for _, context in ipairs(contexts) do
            for _, row in ipairs(ac.saved.bags[context.bagType()].rules) do
                if row.icOwned == true then removals[row] = true end
            end
        end
        local plans, rebuilt = BuildPlans(nil, GetRuntimeRules(), preset, removals)
        ProjectPlans(plans)
        profile.autoCategoryOrder = rebuilt
        profile.autoCategorySetupComplete = true
        this.accountWide.autoCategoryIntegrationEnabled = true
        resetProfile = nil
        SetStatus("available", "AutoCategory integration was reset using the chosen starting arrangement.")
    end, AppendTraceback)
    EndProjection()
    if not ok then
        RestoreAssignmentState(ac, snapshot)
        for _, field in ipairs(fields) do profile[field] = prior[field] end
        this.accountWide.autoCategoryIntegrationEnabled = priorEnabled
        resetProfile = previousResetProfile
        this.autoCategoryFailure = nil
        integration.Fail("Integration reset failed; saved changes were rolled back: " .. tostring(failure))
        return false
    end
    d("[InventoryCompanion] Reset complete: the previous arrangement and native AC exclusions were replaced."
        .. " IC groups, item assignments, per-area IC inclusion, native AC categories and inactive profiles were preserved.")
    this.Changes.Announce("AutoCategoryStatus")
    return true
end

local resetDialogRegistered = false
function integration.ShowIntegrationReset()
    local ok, prepared = pcall(PrepareIntegrationReset)
    if not ok then
        d("[InventoryCompanion] Integration reset is unavailable: " .. tostring(prepared))
        return false
    end
    if not resetDialogRegistered then
        LibTimsUtilities.RegisterConfirmation("InventoryCompanion_AUTOCATEGORY_RESET", {
            title = "Reset AutoCategory Integration",
            text = function(data) return data.summary end,
            confirmText = SI_DIALOG_CONFIRM,
            onConfirm = function(data) integration.ShowInitialSetup(data) end,
        })
        resetDialogRegistered = true
    end
    local icScope = prepared.profile == this.accountWide and "account-wide" or "current character"
    local acScope = "active"
    if prepared.saved.bags == AutoCategory.acctSaved.bags then
        acScope = "account-wide"
    elseif prepared.saved.bags == AutoCategory.charSaved.bags then
        acScope = "current character"
    end
    prepared.summary = "Reset the " .. icScope .. " IC integration arrangement in the " .. acScope
        .. " AC profile (all seven inventory contexts)."
        .. "\n\nThe previous arrangement and native AC exclusions will be replaced."
        .. " Next, choose IC categories near the top or at the bottom. Cancelling leaves the existing configuration unchanged."
        .. "\n\nIC groups, per-area IC inclusion, matching rules, tracked items, native AC categories and inactive profiles"
        .. " are preserved. Removed rows and cleared settings are copied for this session only."
        .. "\n\nCustom integration ordering WILL BE LOST. Back up saved variables before continuing."
    ZO_Dialogs_ShowDialog("InventoryCompanion_AUTOCATEGORY_RESET", prepared)
    return true
end

function integration.CompleteInitialSetup(preset, profile)
    assert(preset == "ic" or preset == "ac", "Unknown AutoCategory starting preset")
    assert(profile == this.GetSettingsProfile(), "AutoCategory setup profile changed while the dialog was open")
    assert(profile.autoCategorySetupComplete ~= true, "AutoCategory initial setup is already complete")
    assert(integration.IsAvailable(), "AutoCategory integration is unavailable")
    local rules, participation = {}, {}
    for ruleKey, rule in pairs(GetRuntimeRules()) do
        local copy = {}
        for key, value in pairs(rule) do copy[key] = value end
        rules[ruleKey] = copy
        if IsOrdinaryRule(ruleKey, rule) then
            local display = this.ResolveItemDisplay(rule.display)
            copy.autoCategoryEnabled = rule.autoCategoryEnabled or display.show or display.notify
            if copy.autoCategoryEnabled then participation[#participation + 1] = ruleKey end
        end
    end
    -- Check every context before publishing participation, enablement, or orders.
    local plans, order = BuildPlans(nil, rules, preset)
    if plans == nil then return false end
    integration.ProjectAutoCategory({ plans = plans, order = order, profile = profile, bags = AutoCategory.saved.bags })
    if integration.IsFaulted() then return false end
    for _, ruleKey in ipairs(participation) do
        local saved = profile.trackedRules[ruleKey]
        if saved == nil then saved = {}; profile.trackedRules[ruleKey] = saved end
        saved.autoCategoryEnabled = true
    end
    this.InvalidateRuleCache()
    this.accountWide.autoCategoryIntegrationEnabled = true
    profile.autoCategorySetupComplete = true
    integration.OnEnablementChanged(true)
    this.Changes.Announce("AutoCategoryStatus")
    return true
end

local setupDialogRegistered = false
local function ShowSetupDialog(resetExpected)
    assert(resetExpected ~= nil or integration.IsAvailable(), "AutoCategory integration is unavailable")
    if not setupDialogRegistered then
        local function Choose(dialog, preset)
            if dialog.data.profile ~= this.GetSettingsProfile() then
                d("[InventoryCompanion] AutoCategory setup cancelled because the selected item-list profile changed.")
                this.Changes.Announce("AutoCategoryStatus")
                return
            end
            if dialog.data.resetExpected then
                integration.ResetIntegration(dialog.data.resetExpected, preset)
            else
                integration.CompleteInitialSetup(preset, dialog.data.profile)
            end
        end
        ZO_Dialogs_RegisterCustomDialog("InventoryCompanion_AUTOCATEGORY_SETUP", {
            gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
            title = { text = "Set Up AutoCategory Integration" },
            mainText = { text = "Enable AutoCategory integration to manage category order in Inventory Companion "
                .. "and use your IC groups in your backpack, bank and other inventories.\n\n"
                .. "Where should IC groups appear among your existing AutoCategory categories? "
                .. "You can change this later in the group editor." },
            radioButtons = {
                { text = "Near the top (default)", data = "ic" },
                { text = "At the bottom", data = "ac" },
            },
            buttons = {
                { text = SI_DIALOG_CONFIRM, callback = function(dialog)
                    local selected = dialog.radioButtonGroup:GetClickedButton()
                    assert(selected ~= nil, "AutoCategory setup dialog has no selected arrangement")
                    Choose(dialog, selected.data)
                end },
                { text = SI_DIALOG_CANCEL, callback = function() this.Changes.Announce("AutoCategoryStatus") end },
            },
            noChoiceCallback = function() this.Changes.Announce("AutoCategoryStatus") end,
        })
        setupDialogRegistered = true
    end
    ZO_Dialogs_ShowDialog("InventoryCompanion_AUTOCATEGORY_SETUP", {
        profile = this.GetSettingsProfile(), resetExpected = resetExpected,
    })
    return false
end

-- The reset passes its data. It must work after a failure too, when Run refuses.
function integration.ShowInitialSetup(resetExpected)
    if resetExpected ~= nil then return ShowSetupDialog(resetExpected) end
    return integration.Run(ShowSetupDialog)
end

for _, name in ipairs({
    "Initialize", "OnRuleMutation", "OnProfileChanged", "OnEnablementChanged",
    "ProjectAutoCategory", "MoveEntries", "CopyBothOrders",
    "CompleteInitialSetup",
    "SetEntryIncluded",
}) do
    local operation = integration[name]
    integration[name] = function(...) return integration.TimePhase(name, integration.Run, operation, ...) end
end

function this.SetAutoCategoryIntegrationEnabled(enabled)
    assert(type(enabled) == "boolean", "AutoCategory enablement must be boolean")
    local profile = this.GetSettingsProfile()
    if enabled and profile.autoCategorySetupComplete ~= true then
        return this.AutoCategoryIntegration.ShowInitialSetup()
    end
    if not enabled then this.AutoCategoryIntegration.SetTTCViewEnabled(false) end
    this.accountWide.autoCategoryIntegrationEnabled = enabled and true or nil
    this.AutoCategoryIntegration.OnEnablementChanged(enabled)
    return true
end
