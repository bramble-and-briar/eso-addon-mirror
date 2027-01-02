-- Tracking/AutoCategorySync.lua
-- Brings AutoCategory in line with the groups and their order, and follows its changes.
local this = InventoryCompanion
local integration = this.AutoCategoryIntegration
local acState = this.AutoCategoryState
local contexts = acState.contexts
local status = acState.status
local CopySavedValue = acState.CopySavedValue
local SetStatus = acState.SetStatus
local CheckExternalShape = acState.CheckExternalShape
local CheckActiveAssignments = acState.CheckActiveAssignments
local ReportProjectionFailure = acState.ReportProjectionFailure
local SetPendingStatus = acState.SetPendingStatus
local acGroups = this.AutoCategoryGroups
local pluginName = acGroups.pluginName
local predicateName = acGroups.predicateName
local otherRuleKey = acGroups.otherRuleKey
local otherRule = acGroups.otherRule
local IsTTCViewKey = acGroups.IsTTCViewKey
local GetRuntimeRules = acGroups.GetRuntimeRules
local BuildDefinitions = acGroups.BuildDefinitions
local CheckDefinitionCollision = acGroups.CheckDefinitionCollision
local SyncDefinitions = acGroups.SyncDefinitions
local GetManagedRuleKey = acGroups.GetManagedRuleKey
local acOrder = this.AutoCategoryOrder
local projectedOrders = acOrder.projectedOrders
local CopySequence = acOrder.CopySequence
local BuildPlans = acOrder.BuildPlans

local ttcViewRules

local registeredPlugin
local reconciling = false
local pendingGeneration = 0
local pendingFullReconcile = false

local nextEmptyLinkEventAt = 0

local function RefreshContexts(ac, changed, rebuildCache, allCraftingLists)
    for _, context in ipairs(contexts) do
        if changed[context.key] then
            if rebuildCache then
                integration.TimePhase("AutoCategory cacheInitBag " .. context.key, ac.cacheInitBag, context.bagType())
            end
            -- Hidden inventories are only marked dirty by ZOS and rebuild when next shown; forcing them re-sorts every bag.
            integration.TimePhase("AutoCategory RefreshList " .. context.key, ac.RefreshList,
                context.inventoryType(), false)
            if context.key == "crafting_station" and allCraftingLists then
                integration.TimePhase("AutoCategory RefreshList improvement", ac.RefreshList, 881, false)
                integration.TimePhase("AutoCategory RefreshList universal deconstruction", ac.RefreshList, 882, false)
            end
        end
    end
end

local function RemoveOwnedAssignments(refresh)
    local ac = AutoCategory
    CheckExternalShape(ac)
    if not CheckActiveAssignments(ac, true) then return end
    local templatesByContext, collapseRemovals = {}, {}
    for _, context in ipairs(contexts) do
        local bag = ac.saved.bags[context.bagType()]
        local templates = bag.icAssignmentTemplates == nil and {} or CopySavedValue(bag.icAssignmentTemplates)
        assert(type(templates) == "table", "AutoCategory IC assignment templates must be a table")
        for key, template in pairs(templates) do
            if type(template) == "table" and template.icTTCViewOwned == true and IsTTCViewKey(key) then
                templates[key] = nil
            end
        end
        for _, assignment in ipairs(bag.rules) do
            if assignment.icOwned == true then
                assert(type(assignment.icRuleKey) == "string" and assignment.icRuleKey ~= "",
                    "Cannot preserve an IC assignment without its stable identity")
                if assignment.icTTCViewOwned == true and IsTTCViewKey(assignment.icRuleKey) then
                    templates[assignment.icRuleKey] = nil
                    local collapse = ac.saved.collapses and ac.saved.collapses[context.bagType()]
                    if collapse and collapse[assignment.name] ~= nil then
                        for _, other in ipairs(bag.rules) do
                            assert(other == assignment or other.name ~= assignment.name,
                                "TTC view collapse cleanup conflicts with an existing AutoCategory category: "
                                    .. assignment.name)
                        end
                        collapseRemovals[#collapseRemovals + 1] = { collapse = collapse, name = assignment.name }
                    end
                else
                    templates[assignment.icRuleKey] = CopySavedValue(assignment)
                end
            end
        end
        templatesByContext[context.key] = templates
    end
    for _, removal in ipairs(collapseRemovals) do removal.collapse[removal.name] = nil end
    local changed = {}
    for _, context in ipairs(contexts) do
        local bag = ac.saved.bags[context.bagType()]
        for index = #bag.rules, 1, -1 do
            if bag.rules[index].icOwned == true then
                table.remove(bag.rules, index)
                changed[context.key] = true
            end
            bag.icAssignmentTemplates = templatesByContext[context.key]
        end
    end
    if refresh then RefreshContexts(ac, changed, true) end
end

function integration.PreflightDeletedFCOGroups(keys)
    if AutoCategory == nil or next(keys) == nil then return {} end
    CheckExternalShape(AutoCategory)
    local removals, seen = {}, {}
    for _, profile in ipairs({ AutoCategory.acctSaved, AutoCategory.charSaved, AutoCategory.saved }) do
        assert(type(profile) == "table" and type(profile.bags) == "table",
            "AutoCategory saved assignments are unavailable; no FCO cleanup was performed")
        for _, context in ipairs(contexts) do
            local bag = profile.bags[context.bagType()]
            -- A character's AutoCategory data made before a bag type existed has no entry for it.
            assert(bag == nil or type(bag) == "table" and type(bag.rules) == "table",
                "AutoCategory assignments are malformed for " .. context.title)
            if bag and not seen[bag] then
                seen[bag] = true
                assert(bag.icAssignmentTemplates == nil or type(bag.icAssignmentTemplates) == "table",
                    "AutoCategory IC assignment templates are malformed")
                if bag.icAssignmentTemplates then
                    for key in pairs(keys) do
                        local template = bag.icAssignmentTemplates[key]
                        if template ~= nil then
                            assert(type(template) == "table" and template.icOwned == true
                                and template.icRuleKey == key, "AutoCategory IC assignment template is malformed")
                            removals[#removals + 1] = { templates = bag.icAssignmentTemplates, key = key }
                        end
                    end
                end
                for index = #bag.rules, 1, -1 do
                    local assignment = bag.rules[index]
                    assert(type(assignment) == "table", "AutoCategory assignment is malformed")
                    if assignment.icOwned == true and keys[assignment.icRuleKey] then
                        removals[#removals + 1] = { rules = bag.rules, index = index, assignment = assignment }
                    end
                end
            end
        end
    end
    return removals
end

function integration.ApplyDeletedFCOGroups(removals)
    for _, removal in ipairs(removals) do
        if removal.templates then
            removal.templates[removal.key] = nil
        else
            assert(removal.rules[removal.index] == removal.assignment,
                "AutoCategory assignments changed after FCO cleanup preflight")
            table.remove(removal.rules, removal.index)
        end
    end
end

local function ScheduleReconcile(refreshOnly)
    if AutoCategory == nil or status.state == "absent" or not this.GetAutoCategoryState().enabled then return end
    pendingFullReconcile = pendingFullReconcile or not refreshOnly
    pendingGeneration = pendingGeneration + 1
    local generation = pendingGeneration
    zo_callLater(function()
        integration.Run(function()
            if generation ~= pendingGeneration or not this.GetAutoCategoryState().enabled then return end
            if AutoCategory.Inited ~= true then return end
            local project = pendingFullReconcile
            pendingFullReconcile = false
            if not project then
                local changed = {}
                for _, context in ipairs(contexts) do changed[context.key] = true end
                RefreshContexts(AutoCategory, changed, false)
            else
                integration.ProjectAutoCategory()
            end
        end)
    end, 100)
end

function integration.OnRuleMutation(kind, ruleKey)
    if AutoCategory == nil or status.state == "absent" then return end
    if not this.GetAutoCategoryState().enabled then return end
    if kind == "patterns" then
        local rule = GetRuntimeRules()[ruleKey]
        assert(rule ~= nil, "Pattern mutation references an unknown Inventory Companion group: "
            .. tostring(ruleKey))
    end
    ScheduleReconcile(kind == "patterns")
end

function integration.OnProfileChanged()
    if integration.IsFaulted() then return end
    if ttcViewRules then
        if this.accountWide.ttcIntegration.state ~= "enabled" or not this.TamrielTradeCentre.IsReady()
            or AutoCategory.Enabled ~= true then
            integration.SetTTCViewEnabled(false)
        else
            integration.RefreshTTCView()
            return
        end
    end
    pendingGeneration = pendingGeneration + 1
    if AutoCategory == nil or status.state == "absent" then return end
    if this.GetAutoCategoryState().configuredEnabled then
        if status.state == "unsupported" then
            integration.RetrySynchronization()
            return
        end
        ScheduleReconcile(false)
    else
        integration.unavailableAssignments = {}
        RemoveOwnedAssignments(AutoCategory.Inited == true)
        SetStatus("disabled", "AutoCategory integration is disabled account-wide.")
    end
end

local hooksInstalled = false
local function InstallLifecycleHooks()
    if hooksInstalled then return end
    local ac = AutoCategory
    assert(type(ac) == "table" and type(ac.UpdateCurrentSavedVars) == "function"
        and type(ac.cacheInitBag) == "function" and type(ac.cacheInitialize) == "function",
        "AutoCategory lifecycle hook targets are unavailable")
    assert(type(ZO_PostHook) == "function", "ESO post-hook API is unavailable")
    assert(type(ZO_PreHook) == "function", "ESO pre-hook API is unavailable")
    ZO_PreHook(ac, "UpdateCurrentSavedVars", function()
        if not reconciling and ttcViewRules then
            local restored = integration.Run(function()
                integration.SetTTCViewEnabled(false)
                return true
            end)
            if not restored then return true end
        end
        return false
    end)
    ZO_PostHook(ac, "UpdateCurrentSavedVars", function() integration.Run(function()
        if not reconciling then integration.OnProfileChanged() end
    end) end)
    assert(type(ac.RefreshCurrentList) == "function", "AutoCategory refresh hook target is unavailable")
    ZO_PostHook(ac, "RefreshCurrentList", function() integration.Run(function()
        if not reconciling and ttcViewRules and ac.Enabled ~= true then
            integration.SetTTCViewEnabled(false)
        end
    end) end)
    ZO_PostHook(ac, "cacheInitBag", function() integration.Run(function()
        if not reconciling and this.GetAutoCategoryState().enabled then ScheduleReconcile(false) end
    end) end)
    ZO_PostHook(ac, "cacheInitialize", function() integration.Run(function()
        if not reconciling and this.GetAutoCategoryState().enabled then ScheduleReconcile(false) end
    end) end)
    hooksInstalled = true
end

local renameHookInstalled = false
local function InstallRenameHook()
    if renameHookInstalled then return end
    local ac = AutoCategory
    assert(type(ac.renameBagRule) == "function", "AutoCategory renameBagRule hook target is unavailable")
    ZO_PostHook(ac, "renameBagRule", function(oldName, newName) integration.Run(function()
        if integration.NeedsRecovery() or reconciling or ac.Inited ~= true then return end
        assert(type(oldName) == "string" and oldName ~= "" and type(newName) == "string" and newName ~= "",
            "AutoCategory rename hook supplied invalid names")
        if oldName == newName then return end
        local profile = this.GetSettingsProfile()
        local oldReference, newReference = "ac:" .. oldName, "ac:" .. newName
        for _, context in ipairs(contexts) do
            local lists = profile.autoCategoryOrder.contexts[context.key]
            lists.hidden[newReference], lists.hidden[oldReference] = lists.hidden[oldReference], nil
            lists.displayPositions[newReference], lists.displayPositions[oldReference] =
                lists.displayPositions[oldReference], nil
            for _, mode in ipairs({ "display", "matching" }) do
                local seen = {}
                for index, reference in ipairs(lists[mode]) do
                    if reference == oldReference then lists[mode][index] = newReference end
                    assert(not seen[lists[mode][index]],
                        "AutoCategory rename creates duplicate order reference: " .. newReference)
                    seen[lists[mode][index]] = true
                end
            end
        end
        local snapshots = projectedOrders[ac.saved.bags]
        if snapshots then
            for _, context in ipairs(contexts) do
                for _, mode in ipairs({ "display", "matching" }) do
                    for index, reference in ipairs(snapshots[context.key][mode]) do
                        if reference == oldReference then snapshots[context.key][mode][index] = newReference end
                    end
                end
            end
        end
        ScheduleReconcile(false)
    end) end)
    renameHookInstalled = true
end

local function InstallExternalHooks()
    InstallLifecycleHooks()
    InstallRenameHook()
end

function integration.OnEnablementChanged(enabled)
    assert(type(enabled) == "boolean", "AutoCategory enablement must be boolean")
    if integration.IsFaulted() then return end
    pendingGeneration = pendingGeneration + 1
    if AutoCategory == nil or status.state == "absent" then
        SetStatus("absent", "AutoCategory is not loaded; saved integration choices are preserved.")
        return
    end
    if enabled then
        InstallExternalHooks()
        ScheduleReconcile(false)
    else
        integration.unavailableAssignments = {}
        RemoveOwnedAssignments(AutoCategory.Inited == true)
        SetStatus("disabled", "AutoCategory integration is disabled for this Inventory Companion profile.")
        d("[InventoryCompanion] IC exclusions will stop applying."
            .. " AutoCategory keeps the last matching order set by IC; previously excluded categories may match later than others.")
    end
end

-- AutoCategory 4.7 moved the item being checked from checkingItem* fields into one "checking" table.
local function GetCheckedItem(ac)
    local checking = ac.checking
    if type(checking) == "table" then return checking.ItemLink, checking.BagId, checking.SlotIndex end
    return ac.checkingItemLink, ac.checkingItemBagId, ac.checkingItemSlotIndex
end

local function RegisterPlugin()
    local ac = AutoCategory
    if ac == nil then
        SetStatus("absent", "AutoCategory is not loaded; saved integration choices are preserved.")
        return false
    end
    local ok, failure = pcall(CheckExternalShape, ac)
    if not ok then
        integration.Fail(failure)
        return false
    end
    if ac.Inited == true then
        integration.Fail("AutoCategory initialized before Inventory Companion could register its plugin.")
        return false
    end
    local definitions = BuildDefinitions()
    local collisionFree, collision = CheckDefinitionCollision(ac, definitions)
    if not collisionFree then
        integration.Fail(collision)
        return false
    end
    if ac.Plugins[pluginName] ~= nil then
        integration.Fail("AutoCategory plugin name is already registered.")
        return false
    end
    ac.RegisterPlugin(pluginName, function() integration.Run(function()
        if integration.IsFaulted() then return end
        local function MatchesRule(ruleKey)
            if not this.GetAutoCategoryState().enabled then return false end
            local itemLink, bagId, slotIndex = GetCheckedItem(ac)
            assert(type(itemLink) == "string", "AutoCategory checkingItemLink must be a string")
            local rule
            if ruleKey == otherRuleKey then
                rule = otherRule
            else
                if ttcViewRules then
                    for _, group in ipairs(ttcViewRules) do
                        if group.key == ruleKey then rule = group.rule; break end
                    end
                end
                if rule == nil then rule = GetRuntimeRules()[ruleKey] end
                assert(rule ~= nil, "Registered AutoCategory expression references unknown Inventory Companion group: "
                    .. tostring(ruleKey))
            end
            if itemLink == "" then
                local now = GetGameTimeMilliseconds()
                if now >= nextEmptyLinkEventAt then
                    nextEmptyLinkEventAt = now + 1000
                    this.DiagnosticLog.Event("acEmptyItemLink", "AutoCategory supplied an empty item link; no match.",
                        { string.format("bag=%s slot=%s rule=%s", tostring(bagId),
                            tostring(slotIndex), tostring(ruleKey)) })
                end
                return false
            end
            return this.ItemMatchesRuntimeRule(itemLink, rule,
                bagId, slotIndex)
        end
        ac.AddRuleFunc(predicateName, function(ruleKey)
            return integration.Run(MatchesRule, ruleKey) == true
        end)
        if this.GetAutoCategoryState().enabled then
            -- AutoCategory sets Inited synchronously after plugin initializers, before this deferred call runs.
            ScheduleReconcile(false)
        else
            RemoveOwnedAssignments(false)
        end
    end) end, definitions)
    registeredPlugin = ac.Plugins[pluginName]
    assert(registeredPlugin and registeredPlugin.predef == definitions,
        "AutoCategory did not retain Inventory Companion's plugin definitions")
    local enabled = this.GetAutoCategoryState().enabled
    SetStatus(enabled and "pending" or "disabled",
        enabled and "AutoCategory plugin is registered; integration will activate after AutoCategory initializes."
            or "AutoCategory integration is disabled for this Inventory Companion profile.")
    if enabled then InstallExternalHooks() end
    return true
end

function integration.Initialize()
    if AutoCategory == nil then
        SetStatus("absent", "AutoCategory is not loaded; saved integration choices are preserved.")
        return
    end
    RegisterPlugin()
end

local assignmentStateFields = { "name", "icOwned", "icRuleKey", "icTTCViewOwned", "runpriority", "showpriority" }

local function CaptureAssignmentState(ac)
    local snapshot = {}
    for _, context in ipairs(contexts) do
        local rules = ac.saved.bags[context.bagType()].rules
        local collapse = ac.saved.collapses and ac.saved.collapses[context.bagType()]
        assert(collapse == nil or type(collapse) == "table", "AutoCategory collapse data must be a table")
        local entries = {}
        for index, assignment in ipairs(rules) do
            local values = {}
            for _, field in ipairs(assignmentStateFields) do values[field] = assignment[field] end
            entries[index] = { assignment = assignment, values = values }
        end
        snapshot[context.key] = {
            rules = rules, entries = entries,
            templates = ac.saved.bags[context.bagType()].icAssignmentTemplates,
            collapse = collapse, collapseValues = collapse and CopySavedValue(collapse),
            collapses = ac.saved.collapses,
        }
    end
    return snapshot
end

local function RestoreAssignmentState(ac, snapshot)
    for _, context in ipairs(contexts) do
        local rules = ac.saved.bags[context.bagType()].rules
        local saved = snapshot[context.key]
        ac.saved.bags[context.bagType()].icAssignmentTemplates = saved.templates
        assert(rules == saved.rules, "AutoCategory replaced an assignment list during projection")
        for index = #rules, 1, -1 do rules[index] = nil end
        for index, entry in ipairs(saved.entries) do
            for _, field in ipairs(assignmentStateFields) do entry.assignment[field] = entry.values[field] end
            rules[index] = entry.assignment
        end
        if saved.collapse then
            assert(ac.saved.collapses[context.bagType()] == saved.collapse,
                "AutoCategory replaced collapse data during projection")
            for key in pairs(saved.collapse) do saved.collapse[key] = nil end
            for key, value in pairs(saved.collapseValues) do saved.collapse[key] = value end
        elseif saved.collapses then
            assert(ac.saved.collapses == saved.collapses, "AutoCategory replaced collapse data during projection")
            saved.collapses[context.bagType()] = nil
        end
    end
end

local function ProjectPlans(plans)
    local ac = AutoCategory
    local definitions = integration.TimePhase("BuildDefinitions", BuildDefinitions)
    integration.TimePhase("SyncDefinitions", SyncDefinitions, ac, definitions)
    local definitionsByName = {}
    for _, definition in ipairs(definitions) do definitionsByName[definition.name] = definition end
    local changed = {}
    for _, context in ipairs(contexts) do
        if plans[context.key].forceRefresh then changed[context.key] = true end
    end
    reconciling = true
    local ok, failure = xpcall(function()
        for _, context in ipairs(contexts) do
            local bag = ac.saved.bags[context.bagType()]
            local plan = plans[context.key]
            local managedByKey, wantedManaged = {}, {}
            for _, assignment in ipairs(bag.rules) do
                if assignment.icOwned == true then
                    local key = GetManagedRuleKey(assignment, definitionsByName)
                    managedByKey[key] = assignment
                end
            end
            for _, target in pairs(plan.assignments) do
                if target.isManaged then wantedManaged[target.ruleKey] = true end
            end
            for index = #bag.rules, 1, -1 do
                local assignment = bag.rules[index]
                if assignment.icOwned == true then
                    local key = GetManagedRuleKey(assignment, definitionsByName)
                    if not wantedManaged[key] then
                        if assignment.icTTCViewOwned == true and IsTTCViewKey(key) then
                            for _, other in ipairs(bag.rules) do
                                assert(other == assignment or other.name ~= assignment.name,
                                    "TTC view collapse cleanup conflicts with an existing AutoCategory category: "
                                        .. assignment.name)
                            end
                            local collapse = ac.saved.collapses and ac.saved.collapses[context.bagType()]
                            if collapse then collapse[assignment.name] = nil end
                        end
                        table.remove(bag.rules, index)
                        changed[context.key] = true
                    end
                end
            end
            local nativeByName = {}
            for _, assignment in ipairs(bag.rules) do
                if assignment.icOwned ~= true then nativeByName[assignment.name] = assignment end
            end
            -- TTC view headings go first, so that a renamed user group can take a name they are giving up.
            local targets = {}
            for _, target in pairs(plan.assignments) do
                if target.isTTCView then table.insert(targets, 1, target) else targets[#targets + 1] = target end
            end
            for _, target in ipairs(targets) do
                local assignment
                if target.isManaged then
                    assignment = managedByKey[target.ruleKey]
                    if assignment == nil then
                        assignment = CopySavedValue(target.assignment)
                        assignment.name, assignment.icOwned, assignment.icRuleKey = target.name, true, target.ruleKey
                        bag.rules[#bag.rules + 1] = assignment
                        managedByKey[target.ruleKey] = assignment
                        changed[context.key] = true
                    end
                    if assignment.name ~= target.name then
                        if target.isTTCView then
                            local collapse = ac.saved.collapses and ac.saved.collapses[context.bagType()]
                            if collapse and collapse[assignment.name] ~= nil then
                                for _, other in ipairs(bag.rules) do
                                    assert(other == assignment or other.name ~= assignment.name,
                                        "TTC view collapse cleanup conflicts with an existing AutoCategory category: "
                                            .. assignment.name)
                                end
                                collapse[assignment.name] = nil
                            end
                        end
                        assignment.name = target.name
                        changed[context.key] = true
                    end
                    if assignment.icRuleKey ~= target.ruleKey then
                        assignment.icRuleKey = target.ruleKey
                        changed[context.key] = true
                    end
                    if target.isTTCView then
                        assert(assignment.icTTCViewOwned == true,
                            "TTC view assignment lost its ownership marker: " .. target.ruleKey)
                    end
                else
                    assignment = nativeByName[target.name]
                    assert(assignment ~= nil, "AutoCategory native assignment disappeared after preflight: " .. target.name)
                end
                if assignment.runpriority ~= target.runpriority then
                    assignment.runpriority = target.runpriority
                    changed[context.key] = true
                end
                if assignment.showpriority ~= target.showpriority then
                    assignment.showpriority = target.showpriority
                    changed[context.key] = true
                end
                bag.icAssignmentTemplates = plan.templates
            end
        end
        RefreshContexts(ac, changed, true, plans.crafting_station.ttcViewRefresh)
    end, function(errorValue)
        reconciling = false
        return errorValue
    end)
    reconciling = false
    if not ok then error(failure) end
    local snapshots = { profile = this.GetSettingsProfile() }
    for _, context in ipairs(contexts) do
        snapshots[context.key] = {
            display = CopySequence(plans[context.key].orders.display),
            matching = CopySequence(plans[context.key].orders.matching),
        }
    end
    projectedOrders[ac.saved.bags] = snapshots
    return changed
end

function integration.PreflightAutoCategory(orderOverride, candidateRules)
    if integration.IsFaulted() then return nil, this.autoCategoryFailure end
    local ok, plans, reconciled, profile, unavailableReason = pcall(
        integration.TimePhase, "BuildPlans", BuildPlans, orderOverride, candidateRules)
    if not ok then
        integration.Fail(plans)
        return nil, tostring(plans)
    end
    if plans == nil then return nil, unavailableReason end
    return {
        plans = plans, order = reconciled, profile = profile, bags = AutoCategory.saved.bags,
        persistNormalOrder = orderOverride ~= nil,
    }
end

function integration.ProjectAutoCategory(preflight)
    if status.state == "unsupported" then return false, status.message end
    assert(not integration.NeedsRecovery(), "AutoCategory projection requires recovery before writing")
    local prepared = preflight
    if prepared == nil then
        local failure
        prepared, failure = integration.PreflightAutoCategory()
        if prepared == nil then return ReportProjectionFailure(failure) end
    end

    local ac = AutoCategory
    assert(prepared.profile == this.GetSettingsProfile() and prepared.bags == ac.saved.bags,
        "Active profiles changed after AutoCategory preflight")
    local assignmentSnapshot = CaptureAssignmentState(ac)
    local ok, changed = xpcall(function()
        return integration.TimePhase("ProjectPlans", ProjectPlans, prepared.plans)
    end, function(failure)
        return debug.traceback(tostring(failure), 2)
    end)
    if not ok then
        local restored, restoreFailure = xpcall(function()
            RestoreAssignmentState(ac, assignmentSnapshot)
        end, function(failure)
            return debug.traceback(tostring(failure), 2)
        end)
        if not restored then
            error("AutoCategory projection failed and assignment rollback also failed: "
                .. tostring(changed) .. "\n" .. tostring(restoreFailure), 0)
        end
        error(changed, 0)
    end
    if not ttcViewRules or prepared.persistNormalOrder then prepared.profile.autoCategoryOrder = prepared.order end
    integration.unavailableAssignments = {}
    SetStatus("available", "AutoCategory display and matching orders are synchronized for the selected context.")
    return changed
end

local function ClearAutoCategoryItemCache()
    local function ClearBag(bagSlots)
        if type(bagSlots) ~= "table" then return end
        for _, data in pairs(bagSlots) do
            if type(data) == "table" then data.AC_hash = nil end
        end
    end
    local function ClearScroll(list)
        if list == nil or type(ZO_ScrollList_GetDataList) ~= "function" then return end
        local entries = ZO_ScrollList_GetDataList(list)
        if type(entries) ~= "table" then return end
        for _, entry in pairs(entries) do
            if type(entry) == "table" and type(entry.data) == "table" then entry.data.AC_hash = nil end
        end
    end
    local inventories = type(PLAYER_INVENTORY) == "table" and PLAYER_INVENTORY.inventories
    for _, inventory in pairs(type(inventories) == "table" and inventories or {}) do
        if type(inventory) == "table" then
            ClearScroll(inventory.listView)
            if type(inventory.slots) == "table" then
                for _, bagSlots in pairs(inventory.slots) do ClearBag(bagSlots) end
            end
            if type(inventory.backingBags) == "table" and type(SHARED_INVENTORY) == "table"
                and type(SHARED_INVENTORY.GetBagCache) == "function" then
                -- Reopening a bank can reuse shared records that are absent from its current UI slots.
                for _, bagId in ipairs(inventory.backingBags) do
                    ClearBag(SHARED_INVENTORY:GetBagCache(bagId))
                end
            end
        end
    end
    local function ClearCrafting(panel)
        if type(panel) == "table" and type(panel.inventory) == "table" then ClearScroll(panel.inventory.list) end
    end
    if type(SMITHING) == "table" then
        ClearCrafting(SMITHING.deconstructionPanel)
        ClearCrafting(SMITHING.improvementPanel)
    end
    if type(UNIVERSAL_DECONSTRUCTION) == "table" then ClearCrafting(UNIVERSAL_DECONSTRUCTION.deconstructionPanel) end
end

function integration.IsTTCViewEnabled()
    return ttcViewRules ~= nil
end

local function ProjectTTCView(groups)
    local previous = ttcViewRules
    ttcViewRules = groups
    local ok, failure = xpcall(function()
        local prepared, reason = integration.PreflightAutoCategory()
        assert(prepared, reason)
        for _, plan in pairs(prepared.plans) do
            plan.forceRefresh = true
            plan.ttcViewRefresh = true
        end
        ClearAutoCategoryItemCache()
        local changed, failure = integration.ProjectAutoCategory(prepared)
        assert(changed ~= false, failure)
    end, function(errorValue) return debug.traceback(tostring(errorValue), 2) end)
    if not ok then
        ttcViewRules = previous
        local restored, restoreFailure = pcall(function() SyncDefinitions(AutoCategory, BuildDefinitions()) end)
        if not restored then
            error(failure .. "\nTTC view definition rollback failed: " .. tostring(restoreFailure), 0)
        end
        error(failure, 0)
    end
end

function integration.SetTTCViewEnabled(enabled)
    assert(type(enabled) == "boolean", "TTC view enablement must be boolean")
    if enabled == (ttcViewRules ~= nil) then return end
    if enabled then
        assert(this.accountWide.ttcIntegration.state == "enabled" and this.TamrielTradeCentre.IsReady(),
            "TTC integration is not ready")
        assert(integration.IsAvailable() and this.GetAutoCategoryState().enabled and AutoCategory.Enabled == true,
            "AutoCategory integration is not ready")
    end
    ProjectTTCView(enabled and integration.BuildTTCViewGroups() or nil)
end

function integration.RefreshTTCView()
    assert(ttcViewRules ~= nil, "Cannot refresh an inactive TTC view")
    ProjectTTCView(integration.BuildTTCViewGroups())
end

function integration.OnFCOAvailabilityChanged()
    if AutoCategory == nil or status.state == "absent" or not this.GetAutoCategoryState().configuredEnabled
        or AutoCategory.Inited ~= true or integration.IsFaulted() then return end
    integration.Run(function()
        local prepared = integration.PreflightAutoCategory()
        if prepared == nil then return end
        for _, plan in pairs(prepared.plans) do plan.forceRefresh = true end
        ClearAutoCategoryItemCache()
        integration.ProjectAutoCategory(prepared)
    end)
end

function integration.RetrySynchronization()
    assert(integration.NeedsRecovery(), "AutoCategory retry requires a failure state")
    pendingGeneration = pendingGeneration + 1
    this.autoCategoryFailure = nil
    this.autoCategoryFailureTraceback = nil
    integration.lastFailureReport = nil
    SetPendingStatus("Retrying AutoCategory synchronization.")
    local recovered = integration.Run(function()
        this.ValidateAutoCategoryRecoveryData()
        CheckExternalShape(AutoCategory)
        assert(AutoCategory.Inited == true, "AutoCategory is not initialized; finish loading or /reloadui before retrying")
        assert(AutoCategory.Plugins[pluginName] ~= nil,
            "AutoCategory plugin registration did not finish; /reloadui is required")
        if this.GetAutoCategoryState().configuredEnabled then
            local prepared = integration.PreflightAutoCategory()
            if prepared == nil then return false end
            for _, plan in pairs(prepared.plans) do plan.forceRefresh = true end
            ClearAutoCategoryItemCache()
            integration.ProjectAutoCategory(prepared)
            return not integration.NeedsRecovery() and status.state == "available"
        end
        SetStatus("disabled", "AutoCategory integration is disabled. Saved choices are preserved.")
        return true
    end)
    this.Changes.Announce("AutoCategoryStatus")
    d("[InventoryCompanion] " .. (recovered == true
        and "AutoCategory recovery succeeded."
        or "AutoCategory still needs attention. Open the IC AutoCategory panel for details."))
    return recovered == true
end

-- Nil while the TTC view is off.
local function GetTTCViewRules()
    return ttcViewRules
end

local function IsReconciling()
    return reconciling
end

local function CancelPendingReconcile()
    pendingGeneration = pendingGeneration + 1
end

-- For a projection that an error stopped.
local function EndProjection()
    reconciling = false
end

local acSync = {}
this.AutoCategorySync = acSync
acSync.CaptureAssignmentState = CaptureAssignmentState
acSync.RestoreAssignmentState = RestoreAssignmentState
acSync.ProjectPlans = ProjectPlans
acSync.ClearAutoCategoryItemCache = ClearAutoCategoryItemCache
acSync.GetTTCViewRules = GetTTCViewRules
acSync.IsReconciling = IsReconciling
acSync.CancelPendingReconcile = CancelPendingReconcile
acSync.EndProjection = EndProjection
