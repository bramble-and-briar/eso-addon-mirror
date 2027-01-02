-- Tracking/AutoCategoryOrder.lua
-- The order of the groups among AutoCategory's own categories, and which ones take part.
local this = InventoryCompanion
local integration = this.AutoCategoryIntegration
local acState = this.AutoCategoryState
local contexts = acState.contexts
local contextByKey = acState.contextByKey
local CopySavedValue = acState.CopySavedValue
local CheckExternalShape = acState.CheckExternalShape
local CheckActiveAssignments = acState.CheckActiveAssignments
local ReportProjectionFailure = acState.ReportProjectionFailure
local acGroups = this.AutoCategoryGroups
local otherRuleKey = acGroups.otherRuleKey
local IsTTCViewKey = acGroups.IsTTCViewKey
local GetRuntimeRules = acGroups.GetRuntimeRules
local IsOrdinaryRule = acGroups.IsOrdinaryRule
local GetOrderedRuleKeys = acGroups.GetOrderedRuleKeys
local IncludeTTCViewRules = acGroups.IncludeTTCViewRules
local BuildDefinitions = acGroups.BuildDefinitions
local CheckDefinitionCollision = acGroups.CheckDefinitionCollision
local GetManagedRuleKey = acGroups.GetManagedRuleKey

local projectedOrders = setmetatable({}, { __mode = "k" })

local function CopySequence(sequence)
    local copy = {}
    for index, value in ipairs(sequence) do copy[index] = value end
    return copy
end

local function SameSequence(left, right)
    if #left ~= #right then return false end
    for index = 1, #left do
        if left[index] ~= right[index] then return false end
    end
    return true
end

local function ValidateAutoCategoryAssignment(assignment, context)
    assert(type(assignment) == "table" and type(assignment.name) == "string" and assignment.name ~= "",
        "AutoCategory assignment is malformed in " .. context)
    assert(assignment.isHidden == nil or type(assignment.isHidden) == "boolean",
        "AutoCategory hidden setting is invalid in " .. context .. ": " .. assignment.name)
    assert(type(assignment.runpriority) == "number" and assignment.runpriority == assignment.runpriority
        and math.abs(assignment.runpriority) < math.huge,
        "AutoCategory run priority is invalid in " .. context .. ": " .. assignment.name)
    assert(type(assignment.showpriority) == "number" and assignment.showpriority == assignment.showpriority
        and math.abs(assignment.showpriority) < math.huge,
        "AutoCategory display priority is invalid in " .. context .. ": " .. assignment.name)
end

local function FindUnavailableAssignments(ac, definitions, rules)
    local definitionsByName, definitionsByKey = {}, {}
    for _, definition in ipairs(definitions) do
        definitionsByName[definition.name] = definition
        definitionsByKey[definition.icRuleKey] = true
    end
    local unavailable = {}
    for _, context in ipairs(contexts) do
        local bag = ac.saved.bags[context.bagType()]
        for index, assignment in ipairs(bag.rules) do
            assert(type(assignment) == "table",
                "AutoCategory assignment is malformed in " .. context.title)
            local ruleKey = GetManagedRuleKey(assignment, definitionsByName)
            local rule = ruleKey and rules[ruleKey]
            if ruleKey ~= nil and ruleKey ~= otherRuleKey
                and not (assignment.icTTCViewOwned == true and IsTTCViewKey(ruleKey))
                and (definitionsByKey[ruleKey] ~= true
                or rule == nil) then
                unavailable[#unavailable + 1] = {
                    context = context.key,
                    bagType = context.bagType(),
                    index = index,
                    ruleKey = ruleKey,
                    line = CopySavedValue(assignment),
                }
            end
        end
    end
    return unavailable
end

local function SortAssignments(entries, mode)
    table.sort(entries, function(left, right)
        if mode == "display" then
            local leftKey = string.format("%04d%s", 1000 - left.assignment.showpriority, left.assignment.name)
            local rightKey = string.format("%04d%s", 1000 - right.assignment.showpriority, right.assignment.name)
            return leftKey < rightKey
        end
        local leftPriority, rightPriority = left.assignment.runpriority, right.assignment.runpriority
        if leftPriority ~= rightPriority then return leftPriority > rightPriority end
        return left.assignment.name < right.assignment.name
    end)
end

local function BuildContextModel(context, definitions, rules, repairAssignments)
    local ac = AutoCategory
    local bag = ac.saved.bags[context.bagType()]
    local definitionsByName, definitionsByKey = {}, {}
    for _, definition in ipairs(definitions) do
        definitionsByName[definition.name] = definition
        definitionsByKey[definition.icRuleKey] = definition
    end
    local entries, members, actualAssignments, nativeNames = {}, {}, {}, {}
    local templates = {}
    if bag.icAssignmentTemplates ~= nil then
        assert(type(bag.icAssignmentTemplates) == "table", "AutoCategory IC assignment templates must be a table")
        for key, template in pairs(bag.icAssignmentTemplates) do
            assert(type(key) == "string" and type(template) == "table"
                and template.icOwned == true and template.icRuleKey == key,
                "AutoCategory IC assignment template has an invalid ownership identity")
            assert(template.isHidden == nil or type(template.isHidden) == "boolean",
                "AutoCategory IC assignment template has an invalid hidden setting")
            if not (template.icTTCViewOwned == true and IsTTCViewKey(key)) then
                templates[key] = CopySavedValue(template)
            end
        end
    end
    local assignments = bag.rules
    local assignmentCount = 0
    for index in pairs(assignments) do
        assert(type(index) == "number" and index >= 1 and index % 1 == 0,
            "AutoCategory assignments must be a dense list in " .. context.title)
        assignmentCount = assignmentCount + 1
    end
    for index = 1, assignmentCount do
        assert(rawget(assignments, index) ~= nil, "AutoCategory assignments contain a hole in " .. context.title)
    end
    if repairAssignments then
        assignments = {}
        for _, assignment in ipairs(bag.rules) do
            if assignment.icOwned == true then
                local key = GetManagedRuleKey(assignment, definitionsByName)
                local template = CopySavedValue(assignment)
                template.icRuleKey = key
                templates[key] = template
            end
            if not repairAssignments[assignment] then assignments[#assignments + 1] = assignment end
        end
    end
    for _, assignment in ipairs(assignments) do
        ValidateAutoCategoryAssignment(assignment, context.title)
        local ruleKey = GetManagedRuleKey(assignment, definitionsByName)
        local reference
        if ruleKey then
            reference = "ic:" .. ruleKey
            assert(actualAssignments[reference] == nil,
                "AutoCategory has duplicate managed assignments for " .. reference .. " in " .. context.title)
            actualAssignments[reference] = assignment
            local template = CopySavedValue(assignment)
            template.icRuleKey = ruleKey
            if not (assignment.icTTCViewOwned == true and IsTTCViewKey(ruleKey)) then
                templates[ruleKey] = template
            end
            local rule = rules[ruleKey]
            if rule and IsOrdinaryRule(ruleKey, rule) then
                members[reference] = { reference = reference, ruleKey = ruleKey, assignment = assignment }
            end
        else
            assert(nativeNames[assignment.name] == nil,
                "AutoCategory has duplicate native assignments named '" .. assignment.name .. "' in " .. context.title)
            nativeNames[assignment.name] = assignment
            reference = "ac:" .. assignment.name
            members[reference] = { reference = reference, name = assignment.name, assignment = assignment }
        end
        entries[#entries + 1] = {
            reference = reference,
            assignment = assignment,
        }
    end
    for ruleKey, rule in pairs(rules) do
        if IsOrdinaryRule(ruleKey, rule) then
            local reference = "ic:" .. ruleKey
            if members[reference] == nil then
                members[reference] = {
                    reference = reference,
                    ruleKey = ruleKey,
                    assignment = templates[ruleKey]
                        or { name = definitionsByKey[ruleKey].name, runpriority = 0, showpriority = 0 },
                }
            end
        end
    end
    for _, mode in ipairs({ "display", "matching" }) do
        local sorted = {}
        for _, entry in ipairs(entries) do
            if members[entry.reference] or mode == "display" and entry.reference == "ic:" .. otherRuleKey then
                sorted[#sorted + 1] = entry
            end
        end
        SortAssignments(sorted, mode)
        local sequence = {}
        for index, entry in ipairs(sorted) do sequence[index] = entry.reference end
        entries[mode] = sequence
    end
    return {
        entries = entries, members = members, definitions = definitionsByKey,
        templates = templates, actualAssignments = actualAssignments,
    }
end

local function FilterToMembers(sequence, members)
    local result, seen = {}, {}
    for _, reference in ipairs(sequence) do
        if members[reference] and not seen[reference] then
            result[#result + 1] = reference
            seen[reference] = true
        end
    end
    return result, seen
end

local function MergeObservedReferences(saved, observed, members)
    local result, present = FilterToMembers(saved, members)
    for index, reference in ipairs(observed) do
        if members[reference] and not present[reference] then
            local insertion
            for nextIndex = index + 1, #observed do
                for resultIndex, existing in ipairs(result) do
                    if existing == observed[nextIndex] then insertion = resultIndex; break end
                end

                if insertion then break end
            end
            if insertion then
                table.insert(result, insertion, reference)
            else
                local previous
                for previousIndex = index - 1, 1, -1 do
                    for resultIndex, existing in ipairs(result) do
                        if existing == observed[previousIndex] then previous = resultIndex; break end
                    end
                    if previous then break end
                end
                table.insert(result, previous and previous + 1 or #result + 1, reference)
            end
            present[reference] = true
        end
    end
    local missing = {}
    for reference in pairs(members) do
        if not present[reference] then missing[#missing + 1] = reference end
    end
    table.sort(missing)
    for _, reference in ipairs(missing) do
        local insertion = #result + 1
        if reference ~= "ic:" .. otherRuleKey then
            for index, value in ipairs(result) do
                if value == "ic:" .. otherRuleKey then insertion = index; break end
            end
        end
        table.insert(result, insertion, reference)
    end
    return result
end

local function PreserveDormantNativeReferences(saved, active, members, previous)
    local result = CopySequence(active)
    local previouslyPresent = {}
    if previous then
        for _, reference in ipairs(previous) do previouslyPresent[reference] = true end
    end
    for index = #saved, 1, -1 do
        local reference = saved[index]
        if reference:sub(1, 3) == "ac:" and not members[reference] and not previouslyPresent[reference] then
            local insertion = #result + 1
            for nextIndex = index + 1, #saved do
                local found = false
                for position, existing in ipairs(result) do
                    if existing == saved[nextIndex] then insertion = position; found = true; break end
                end
                if found then break end
            end
            table.insert(result, insertion, reference)
        end
    end
    return result
end

local function SnapshotMatches(snapshot, observed, members)
    if snapshot == nil then return false end
    local observedSet = {}
    for _, reference in ipairs(observed) do observedSet[reference] = true end
    local expected = {}
    for _, reference in ipairs(snapshot) do
        if members[reference] and observedSet[reference] then expected[#expected + 1] = reference end
    end
    return SameSequence(expected, observed)
end

local function ValidateCompleteSequence(sequence, members, context, mode)
    assert(type(sequence) == "table", context .. " " .. mode .. " order must be a list")
    local seen = {}
    for index, reference in ipairs(sequence) do
        assert(type(reference) == "string" and members[reference],
            context .. " " .. mode .. " order has an unavailable reference at position " .. tostring(index))
        assert(not seen[reference], context .. " " .. mode .. " order repeats " .. reference)
        seen[reference] = true
    end
    local memberCount = 0
    for reference in pairs(members) do
        memberCount = memberCount + 1
        assert(seen[reference], context .. " " .. mode .. " order is missing " .. reference)
    end
    assert(#sequence == memberCount, context .. " " .. mode .. " order is not a complete permutation")
    assert(memberCount <= 999,
        context .. " has " .. tostring(memberCount) .. " assignments; AutoCategory supports at most 999 per order")
end

local function GetCurrentOrderData()
    local profile = this.GetSettingsProfile()
    local order = profile.autoCategoryOrder
    assert(type(order) == "table" and type(order.contexts) == "table",
        "Schema-5 AutoCategory context orders are unavailable")
    return profile, order
end

local function BuildStartingSequence(model, mode, rules, preset, hidden)
    local sequence, groups = {}, {}
    for _, reference in ipairs(model.entries[mode]) do
        if reference:sub(1, 3) == "ac:" then sequence[#sequence + 1] = reference end
    end
    for _, ruleKey in ipairs(GetOrderedRuleKeys(rules)) do
        if not hidden["ic:" .. ruleKey] then groups[#groups + 1] = "ic:" .. ruleKey end
    end
    local insertion = #sequence + 1
    if preset == "ic" then
        insertion = 1
        assert(SI_AC_DEFAULT_CATEGORY_NEW ~= nil, "AutoCategory's default New category string is unavailable")
        local newName = GetString(SI_AC_DEFAULT_CATEGORY_NEW)
        assert(type(newName) == "string" and newName ~= "",
            "AutoCategory's default New category name is unavailable")
        local newReference = "ac:" .. newName
        for index, reference in ipairs(sequence) do
            if reference == newReference and model.members[reference].assignment.isHidden ~= true then
                insertion = index + 1
                break
            end
        end
    end
    for index, reference in ipairs(groups) do table.insert(sequence, insertion + index - 1, reference) end
    return sequence
end

local function BuildPlans(orderOverride, setupRules, preset, repairAssignments)
    local ac = AutoCategory
    local ttcViewRules = this.AutoCategorySync.GetTTCViewRules()
    CheckExternalShape(ac)
    assert(ac.Inited == true, "AutoCategory must finish initialization before projection")
    CheckActiveAssignments(ac)
    assert(setupRules ~= nil or this.GetAutoCategoryState().enabled
        or repairAssignments ~= nil and this.GetAutoCategoryState().configuredEnabled,
        "Cannot project while AutoCategory integration is disabled")
    local rules = setupRules or GetRuntimeRules()
    if setupRules and not preset and not repairAssignments then
        local currentRules = GetRuntimeRules()
        repairAssignments = {}
        for _, context in ipairs(contexts) do
            for _, row in ipairs(ac.saved.bags[context.bagType()].rules) do
                if row.icOwned == true and currentRules[row.icRuleKey] and not rules[row.icRuleKey] then
                    repairAssignments[row] = true
                end
            end
        end
    end
    local definitions = BuildDefinitions(IncludeTTCViewRules(rules))
    integration.unavailableAssignments = FindUnavailableAssignments(ac, definitions, rules)
    local collisionFree, collision = CheckDefinitionCollision(ac, definitions)
    assert(collisionFree, collision)
    local profile, storedOrder = GetCurrentOrderData()
    local snapshotByContext = projectedOrders[ac.saved.bags]
    if snapshotByContext and snapshotByContext.profile ~= profile then snapshotByContext = nil end
    local plans, reconciled = {}, { contexts = {} }
    for _, context in ipairs(contexts) do
        local model = BuildContextModel(context, definitions, rules, repairAssignments)
        local savedContext = storedOrder.contexts[context.key]
        assert(type(savedContext) == "table", "Missing saved AutoCategory context: " .. context.key)
        local override = orderOverride and orderOverride[context.key]
        local priorSnapshot = snapshotByContext and snapshotByContext[context.key]
        local resolved = {
            hidden = CopySavedValue(override and override.hidden or savedContext.hidden),
            displayPositions = CopySavedValue(override and override.displayPositions or savedContext.displayPositions),
        }
        if preset and not repairAssignments then
            for key, rule in pairs(rules) do
                if IsOrdinaryRule(key, rule) then
                    resolved.hidden["ic:" .. key] = not rule.autoCategoryEnabled and true or nil
                end
            end
        end
        for _, mode in ipairs({ "display", "matching" }) do
            local members = {}
            for reference, entry in pairs(model.members) do members[reference] = entry end
            if mode == "display" then
                members["ic:" .. otherRuleKey] = {
                    ruleKey = otherRuleKey, assignment = model.templates[otherRuleKey] or {},
                }
            end
            local observed = model.entries[mode]
            local savedSequence = savedContext[mode]
            assert(type(savedSequence) == "table", "Missing saved AutoCategory " .. mode .. " order: " .. context.key)
            if mode == "display" then
                local savedOther = false
                for _, reference in ipairs(savedSequence) do
                    if reference == "ic:" .. otherRuleKey then savedOther = true; break end
                end
                if not savedOther then
                    observed = {}
                    for _, reference in ipairs(model.entries[mode]) do
                        if reference ~= "ic:" .. otherRuleKey then observed[#observed + 1] = reference end
                    end
                end
            end
            local sequence
            if preset then
                sequence = BuildStartingSequence(model, mode, rules, preset, resolved.hidden)
                sequence = MergeObservedReferences(sequence, {}, members)
            elseif override and override[mode] ~= nil then
                local seen = {}
                for _, reference in ipairs(override[mode]) do
                    assert(type(reference) == "string" and not seen[reference],
                        "AutoCategory order override contains an invalid or duplicate reference")
                    seen[reference] = true
                    local known = members[reference] ~= nil
                    for _, savedReference in ipairs(savedSequence) do
                        if reference == savedReference and reference:sub(1, 3) == "ac:" then known = true; break end
                    end
                    assert(known, "AutoCategory order override has an unavailable reference: " .. tostring(reference))
                end
                sequence = FilterToMembers(override[mode], members)
                for _, reference in ipairs(savedSequence) do
                    if resolved.hidden[reference] and members[reference] then
                        local present = false
                        for _, existing in ipairs(sequence) do
                            if reference == existing then present = true; break end
                        end
                        if not present then sequence[#sequence + 1] = reference end
                    end
                end
            elseif priorSnapshot and SnapshotMatches(priorSnapshot[mode], observed, model.members) then
                sequence = MergeObservedReferences(savedSequence, observed, members)
            else
                sequence = MergeObservedReferences(savedSequence, observed, members)
            end
            local included, hidden = {}, {}
            for _, reference in ipairs(sequence) do
                local destination = resolved.hidden[reference] and hidden or included
                destination[#destination + 1] = reference
            end
            for _, reference in ipairs(hidden) do included[#included + 1] = reference end
            ValidateCompleteSequence(included, members, context.title, mode)
            assert(#included <= (mode == "display" and 999 or 998),
                context.title .. " supports at most 998 assignments plus the IC Other helper")
            resolved[mode] = included
        end
        local normalOrders = {
            display = CopySequence(resolved.display),
            matching = CopySequence(resolved.matching),
        }
        if ttcViewRules then
            for index = #ttcViewRules, 1, -1 do
                local group = ttcViewRules[index]
                local reference = "ic:" .. group.key
                local existing = model.actualAssignments[reference]
                assert(existing == nil or existing.icTTCViewOwned == true,
                    "TTC view assignment collides with an existing group: " .. group.key)
                model.members[reference] = {
                    ruleKey = group.key, isTTCView = true,
                    assignment = existing or { icTTCViewOwned = true },
                }
                table.insert(resolved.display, 1, reference)
                table.insert(resolved.matching, 1, reference)
            end
            assert(#resolved.display <= 999 and #resolved.matching <= 998,
                context.title .. " does not have enough AutoCategory assignment capacity for the TTC view")
        end
        local planned = {}
        for _, mode in ipairs({ "display", "matching" }) do
            local field = mode == "display" and "showpriority" or "runpriority"
            for index, reference in ipairs(resolved[mode]) do
                local entry = model.members[reference]
                if reference == "ic:" .. otherRuleKey then
                    entry = { ruleKey = otherRuleKey, assignment = model.templates[otherRuleKey] or {} }
                end
                local target = planned[reference]
                if target == nil then
                    target = {
                        reference = reference, ruleKey = entry.ruleKey, name = entry.name,
                        assignment = entry.assignment, isManaged = reference:sub(1, 3) == "ic:",
                        isTTCView = entry.isTTCView,
                    }
                    if target.isManaged then target.name = model.definitions[entry.ruleKey].name end
                    planned[reference] = target
                end
                local hidden = resolved.hidden[reference] == true
                target[field] = 1001 - index - (mode == "matching" and hidden and 1 or 0)
            end
        end
        local includedCount = 0
        for _, reference in ipairs(resolved.matching) do
            if not resolved.hidden[reference] then includedCount = includedCount + 1 end
        end
        planned["ic:" .. otherRuleKey].runpriority = 1000 - includedCount
        plans[context.key] = {
            assignments = planned,
            orders = resolved,
            templates = model.templates,
        }
        reconciled.contexts[context.key] = {
            hidden = resolved.hidden, displayPositions = resolved.displayPositions,
        }
        for _, mode in ipairs({ "display", "matching" }) do
            reconciled.contexts[context.key][mode] = preset and normalOrders[mode]
                or PreserveDormantNativeReferences(savedContext[mode], normalOrders[mode], model.members,
                    priorSnapshot and priorSnapshot[mode])
        end
    end
    return plans, reconciled, profile
end

function integration.SetEntryIncluded(reference, contextKey, included)
    assert(type(included) == "boolean" and type(reference) == "string", "Invalid AutoCategory inclusion change")
    assert(this.GetAutoCategoryState().enabled, "Cannot change inclusion while integration is disabled")
    assert(contextByKey[contextKey], "Inclusion requires an AutoCategory context")
    local profile = this.GetSettingsProfile()
    local _, order = BuildPlans()
    local rules = GetRuntimeRules()
    local ruleKey = reference:sub(1, 3) == "ic:" and reference:sub(4) or nil
    if ruleKey then
        assert(IsOrdinaryRule(ruleKey, assert(rules[ruleKey], "Unknown IC inclusion group")),
            "Only ordinary IC groups can participate")
    else
        assert(reference:sub(1, 3) == "ac:" and contextByKey[contextKey], "Invalid native AC inclusion reference")
        local present = false
        for _, assignment in ipairs(AutoCategory.saved.bags[contextByKey[contextKey].bagType()].rules) do
            if assignment.icOwned ~= true and "ac:" .. assignment.name == reference then present = true; break end
        end
        assert(present, "Native AC inclusion references an unavailable category")
    end
    if (order.contexts[contextKey].hidden[reference] ~= true) == included then return true end
    local overrides = {}
    for _, context in ipairs(contexts) do
        if context.key == contextKey then
            local saved = order.contexts[context.key]
            local hidden, positions = CopySavedValue(saved.hidden), CopySavedValue(saved.displayPositions)
            local available = {}
            for _, row in ipairs(AutoCategory.saved.bags[context.bagType()].rules) do
                if row.icOwned ~= true then available["ac:" .. row.name] = true end
            end
            for key, rule in pairs(rules) do
                if IsOrdinaryRule(key, rule) then available["ic:" .. key] = true end
            end
            available["ic:" .. otherRuleKey] = true
            hidden[reference] = not included and true or nil
            local currentDisplay, displayIndex = nil, 0
            for _, value in ipairs(saved.display) do
                if available[value] and not saved.hidden[value] then
                    displayIndex = displayIndex + 1
                    if value == reference then currentDisplay = displayIndex; break end
                end
            end
            if not included and currentDisplay then positions[reference] = currentDisplay end
            local replacement = { hidden = hidden, displayPositions = positions }
            local restoredDisplay
            for _, mode in ipairs({ "display", "matching" }) do
                local sequence, excluded = {}, {}
                for _, value in ipairs(saved[mode]) do
                    if value ~= reference and available[value] then
                        local destination = hidden[value] and excluded or sequence
                        destination[#destination + 1] = value
                    end
                end
                if included then
                    local insertionReference = mode == "display" and positions[reference] or restoredDisplay
                    local insertion = insertionReference and math.min(insertionReference + 1, #sequence + 1) or #sequence + 1
                    table.insert(sequence, insertion, reference)
                    if mode == "display" then restoredDisplay = insertion end
                else
                    excluded[#excluded + 1] = reference
                end
                for _, value in ipairs(excluded) do sequence[#sequence + 1] = value end
                replacement[mode] = sequence
            end
            overrides[context.key] = replacement
        end
    end
    local plans, reconciled = BuildPlans(overrides)
    if integration.ProjectAutoCategory({
        plans = plans, order = reconciled, profile = profile, bags = AutoCategory.saved.bags,
        persistNormalOrder = true,
    }) == false then return false end
    return true
end

function integration.ResolveAutoCategoryOrder(contextKey, options)
    assert(contextByKey[contextKey], "Unknown AutoCategory context: " .. tostring(contextKey))
    local mode = options and options.mode or "display"
    assert(mode == "display" or mode == "matching", "Unknown AutoCategory ordering mode: " .. tostring(mode))
    local _, order = GetCurrentOrderData()
    local nativeNames = {}
    for _, assignment in ipairs(AutoCategory.saved.bags[contextByKey[contextKey].bagType()].rules) do
        if assignment.icOwned ~= true then nativeNames["ac:" .. assignment.name] = true end
    end
    local function ActiveSequence(modeName)
        local active = {}
        for _, reference in ipairs(order.contexts[contextKey][modeName]) do
            if reference:sub(1, 3) == "ic:" or nativeNames[reference] then active[#active + 1] = reference end
        end
        return active
    end
    local sequence = ActiveSequence(mode)
    local rules = GetRuntimeRules()
    -- The two mode lists only share membership after reconciliation, so the other list may lack a reference.
    local positions = { display = {}, matching = {} }
    for _, modeName in ipairs({ "display", "matching" }) do
        for index, reference in ipairs(ActiveSequence(modeName)) do
            positions[modeName][reference] = index
        end
    end
    local rows, excluded = {}, {}
    for index, reference in ipairs(sequence) do
        local hidden = order.contexts[contextKey].hidden[reference] == true
        local destination = hidden and excluded or rows
        if reference == "ic:" .. otherRuleKey then
            assert(mode == "display" and not hidden, "Other must be included in Display only")
            rows[#rows + 1] = {
                kind = "other", reference = reference, name = "Other", included = true, index = #rows + 1,
                displayPosition = positions.display[reference],
            }
        elseif reference:sub(1, 3) == "ic:" then
            local ruleKey = reference:sub(4)
            local rule = rules[ruleKey]
            assert(rule and IsOrdinaryRule(ruleKey, rule),
                "Saved AutoCategory order references an unknown IC group: " .. ruleKey)
            destination[#destination + 1] = {
                kind = "group", reference = reference, ruleKey = ruleKey,
                name = rule.displayName, participating = not hidden, included = not hidden, index = #rows + 1,
                displayPosition = positions.display[reference], matchingPosition = positions.matching[reference],
            }
        else
            destination[#destination + 1] = {
                kind = "heading", reference = reference, name = reference:sub(4),
                index = #rows + 1, hidden = hidden, included = not hidden,
                scopeLabel = contextByKey[contextKey].title,
                displayPosition = positions.display[reference], matchingPosition = positions.matching[reference],
            }
        end
    end
    local includedCount = #rows
    if #excluded > 0 then
        rows[#rows + 1] = { kind = "divider", reference = "__excluded", name = "Excluded", included = false }
        for _, entry in ipairs(excluded) do rows[#rows + 1] = entry end
    end
    for _, row in ipairs(rows) do row.orderCount = includedCount end
    return rows
end

function integration.GetIncludedSequence(contextKey, mode)
    local sequence = {}
    for _, row in ipairs(integration.ResolveAutoCategoryOrder(contextKey, { mode = mode })) do
        if row.included then sequence[#sequence + 1] = row.reference end
    end
    return sequence
end

local function ApplyOrderOverride(orderOverride)
    local prepared, failure = integration.PreflightAutoCategory(orderOverride)
    if prepared == nil then return ReportProjectionFailure(failure) end
    return integration.ProjectAutoCategory(prepared) ~= false
end

function integration.MoveEntries(selection, contextKey, mode, movement)
    assert(contextByKey[contextKey], "Unknown AutoCategory context: " .. tostring(contextKey))
    assert(mode == "display" or mode == "matching", "Unknown AutoCategory ordering mode: " .. tostring(mode))
    local sequence, changed = LibTimsUtilities.MoveSelected(integration.GetIncludedSequence(contextKey, mode), selection, movement)
    if not changed then return false end
    return ApplyOrderOverride({ [contextKey] = { [mode] = sequence } })
end

local function MergeDestinationSlots(source, destination)
    local destinationSet, sourceSet, shared, result = {}, {}, {}, {}
    for _, reference in ipairs(destination) do destinationSet[reference] = true end
    for _, reference in ipairs(source) do
        sourceSet[reference] = true
        if destinationSet[reference] then shared[#shared + 1] = reference end
    end
    local sharedIndex = 1
    for index, reference in ipairs(destination) do
        if not sourceSet[reference] then
            result[index] = reference
        else
            result[index] = shared[sharedIndex]
            sharedIndex = sharedIndex + 1
        end
    end
    assert(sharedIndex == #shared + 1, "Cross-context copy lost a shared AutoCategory reference")
    return result
end

function integration.CopyBothOrders(sourceContext, destinationContext)
    assert(contextByKey[sourceContext] and contextByKey[destinationContext],
        "Unknown AutoCategory copy context")
    if sourceContext == destinationContext then return false end
    local _, order = GetCurrentOrderData()
    local source, destination = order.contexts[sourceContext], order.contexts[destinationContext]
    local override = { [destinationContext] = {} }
    for _, mode in ipairs({ "display", "matching" }) do
        override[destinationContext][mode] = MergeDestinationSlots(source[mode], destination[mode])
    end
    return ApplyOrderOverride(override)
end

local acOrder = {}
this.AutoCategoryOrder = acOrder
acOrder.projectedOrders = projectedOrders
acOrder.CopySequence = CopySequence
acOrder.FindUnavailableAssignments = FindUnavailableAssignments
acOrder.BuildPlans = BuildPlans
