-- Tracking/AutoCategoryGroups.lua
-- The groups as AutoCategory knows them, those of the TTC view included.
local this = InventoryCompanion
local integration = this.AutoCategoryIntegration
local acState = this.AutoCategoryState
local contexts = acState.contexts

local pluginName = "Inventory Companion"
local ruleTag = "Inventory Companion"
local predicateName = "ic_group"
local categoryNameMarkupSuffix = "|cFFFFFF|r"
local otherRuleKey = "__ic_other"
local otherRule = {
    displayName = "Other", patterns = { "*" },
    compiledPatterns = LibTimsUtilities.Text.PrepareWildcards({ "*" }),
    compiledExcludedPatterns = LibTimsUtilities.Text.PrepareWildcards({}),
}
local ttcViewPrefix = "__ic_ttc_view_"

local function IsTTCViewKey(key)
    return type(key) == "string" and key:sub(1, #ttcViewPrefix) == ttcViewPrefix
end

function integration.BuildTTCViewGroups()
    local bands = this.TamrielTradeCentre.GetBands()
    local result = {}
    local function Add(key, name, condition)
        result[#result + 1] = {
            key = ttcViewPrefix .. key,
            name = name,
            rule = {
                displayName = name,
                patterns = {},
                compiledPatterns = LibTimsUtilities.Text.PrepareWildcards({}),
                compiledExcludedPatterns = LibTimsUtilities.Text.PrepareWildcards({}),
                display = { show = true, notify = false, bank = false, group = true },
                itemFilters = { include = { condition }, exclude = {} },
                autoCategoryEnabled = true, isPreloaded = false,
            },
        }
    end
    Add("jackpot", "TTC: Jackpot", { id = "ttcJackpot" })
    Add("treasure", "TTC: Valuable", { id = "ttcTreasure" })
    for index = bands.count, 1, -1 do
        local lower = index == 1 and bands.trashMaximum or bands.boundaries[index - 1]
        local upper = index == bands.count and bands.treasureMinimum or bands.boundaries[index]
        Add("middle_" .. index, string.format("TTC: %d - %dg (per slot)", lower, upper),
            { id = "__ttcBand", band = "middle:" .. index })
    end
    Add("trash", "Trash", { id = "ttcTrash" })
    Add("no_data", "No Data", { id = "ttcUnknown" })
    return result
end

local function GetRuntimeRules()
    local rules = this.GetRuntimeRules()
    local profile = this.GetSettingsProfile()
    assert(next(this.preLoadedRulesets) ~= nil, "IC baseline groups have not finished loading")
    assert(rules[otherRuleKey] == nil and profile.trackedRules[otherRuleKey] == nil,
        "IC group identity collides with the internal Other helper")
    for key, baseline in pairs(this.preLoadedRulesets) do
        if not baseline.isFCOGroup or profile.fcoTestGroupsCreated == true then
            assert(rules[key] ~= nil and rules[key].isPreloaded == true,
                "IC runtime is incomplete: missing baseline group " .. key)
        end
    end
    for key in pairs(profile.trackedRules) do
        assert(rules[key] ~= nil, "IC runtime is incomplete: missing saved group " .. key)
    end
    for key, rule in pairs(rules) do
        assert(type(rule.displayName) == "string" and type(rule.autoCategoryEnabled) == "boolean"
            and type(rule.compiledPatterns) == "table" and type(rule.compiledExcludedPatterns) == "table"
            and type(rule.display) == "table" and type(rule.patterns) == "table"
            and (this.preLoadedRulesets[key] ~= nil or profile.trackedRules[key] ~= nil)
            and rule.isPreloaded == (this.preLoadedRulesets[key] ~= nil),
            "IC runtime group is incomplete: " .. key)
    end
    return rules
end

local function IsOrdinaryRule(ruleKey, rule)
    return ruleKey ~= "miscellaneous" and rule.isPreloaded ~= nil
end

local function GetOrderedRuleKeys(rules)
    local keys = {}
    for ruleKey, rule in pairs(rules) do
        if IsOrdinaryRule(ruleKey, rule) then table.insert(keys, ruleKey) end
    end

    table.sort(keys, function(left, right)
        local a, b = rules[left], rules[right]
        local nameA, nameB = a.displayName:lower(), b.displayName:lower()
        if nameA ~= nameB then return nameA < nameB end
        return left < right
    end)
    return keys
end

local function IncludeTTCViewRules(rules)
    local ttcViewRules = this.AutoCategorySync.GetTTCViewRules()
    if not ttcViewRules then return rules end
    local combined, usedNames = {}, {}
    for key, rule in pairs(rules) do
        combined[key] = rule
        usedNames[rule.displayName] = true
    end
    for _, group in ipairs(ttcViewRules) do
        -- The user's own groups may have the same name, such as "Trash".
        local name = group.name
        while usedNames[name] do name = name .. " (TTC)" end
        usedNames[name] = true
        group.rule.displayName = name
        assert(combined[group.key] == nil, "TTC view group identity collides with an existing group: " .. group.key)
        combined[group.key] = group.rule
    end
    return combined
end

local function GetCategoryName(rule)
    return rule.displayName .. categoryNameMarkupSuffix
end

local function QuoteLuaString(value)
    assert(type(value) == "string" and value ~= "", "AutoCategory group key must be a non-empty string")
    return string.format("%q", value)
end

local function BuildDefinition(ruleKey, rule)
    return {
        name = GetCategoryName(rule),
        tag = ruleTag,
        rule = predicateName .. "(" .. QuoteLuaString(ruleKey) .. ")",
        description = "Inventory Companion group: " .. rule.displayName,
        icIntegrationOwned = true,
        icRuleKey = ruleKey,
    }
end

local function BuildDefinitions(rules)
    rules = rules or IncludeTTCViewRules(GetRuntimeRules())
    local definitions = {}
    for _, ruleKey in ipairs(GetOrderedRuleKeys(rules)) do
        definitions[#definitions + 1] = BuildDefinition(ruleKey, rules[ruleKey])
    end
    definitions[#definitions + 1] = BuildDefinition(otherRuleKey, otherRule)
    return definitions
end

local function ContainsName(entries, name)
    if entries == nil then return false end
    assert(type(entries) == "table", "AutoCategory rule collection must be a table")
    for _, entry in pairs(entries) do
        assert(type(entry) == "table", "AutoCategory rule collection contains a malformed entry")
        if entry.name == name then return true end
    end
    return false
end

local function CheckDefinitionCollision(ac, definitions)
    local desiredNames = {}
    for _, definition in ipairs(definitions) do
        assert(not desiredNames[definition.name],
            "IC AutoCategory category name collision: " .. definition.name)
        desiredNames[definition.name] = true
    end
    local sources = {}
    local function AddSource(source)
        if source ~= nil then sources[#sources + 1] = source end
    end
    AddSource(ac.RulesW.ruleList)
    AddSource(ac.predefinedRules)
    AddSource(ac.default_rules and ac.default_rules.rules)
    AddSource(ac.acctRules and ac.acctRules.rules)
    local profiles = {}
    local function AddProfile(profile)
        if profile ~= nil then profiles[#profiles + 1] = profile end
    end
    AddProfile(ac.acctSaved)
    AddProfile(ac.charSaved)
    AddProfile(ac.saved)
    for _, profile in ipairs(profiles) do
        if profile.rules ~= nil then sources[#sources + 1] = profile.rules end
    end
    for pluginKey, plugin in pairs(ac.Plugins) do
        if pluginKey ~= pluginName and plugin.predef then sources[#sources + 1] = plugin.predef end
    end
    for _, definition in ipairs(definitions) do
        for _, source in ipairs(sources) do
            if ContainsName(source, definition.name) then
                local existing
                for _, entry in pairs(source) do
                    if entry.name == definition.name then existing = entry; break end
                end
                if not (existing and existing.icIntegrationOwned) then
                    return false, "AutoCategory name collision: " .. definition.name
                end
            end
        end
        for _, profile in ipairs(profiles) do
            for _, context in ipairs(contexts) do
                local bag = profile.bags and profile.bags[context.bagType()]
                if bag ~= nil then
                    assert(type(bag.rules) == "table", "AutoCategory saved assignments are malformed")
                    for _, assignment in ipairs(bag.rules) do
                        assert(type(assignment) == "table", "AutoCategory assignment is malformed")
                        if assignment.name == definition.name and assignment.icOwned ~= true then
                            return false, "AutoCategory assignment collision: " .. definition.name
                        end
                    end
                end
            end
        end
    end
    return true
end

local function SameDefinition(existing, desired)
    if type(existing) ~= "table" then return false end
    for key, value in pairs(desired) do
        if existing[key] ~= value then return false end
    end
    return true
end

local function DefinitionsMatch(ac, plugin, definitions)
    if #plugin.predef ~= #definitions then return false end
    local pluginByName, predefinedByName = {}, {}
    for _, definition in ipairs(plugin.predef) do pluginByName[definition.name] = definition end
    local ownedCount = 0
    for _, definition in ipairs(ac.predefinedRules) do
        if definition.icIntegrationOwned then
            predefinedByName[definition.name] = definition
            ownedCount = ownedCount + 1
        end
    end
    if ownedCount ~= #definitions then return false end
    for _, definition in ipairs(definitions) do
        if not SameDefinition(pluginByName[definition.name], definition)
            or not SameDefinition(predefinedByName[definition.name], definition)
            or not SameDefinition(ac.GetRuleByName(definition.name), definition) then
            return false
        end
    end
    return true
end

-- AutoCategory 4.7.2's RulesW.AddRule and RuleList.removeRuleByName both raise errors when used on RulesW, so its rule
-- list is edited directly. SyncDefinitions then rebuilds the name lookups and compiles every rule.
local function PutRule(ac, definition)
    -- 4.7 and later call methods on each rule; earlier versions have no mixin to attach.
    if ac.attachRuleMixin then ac.attachRuleMixin(definition) end
    local ruleList = ac.RulesW.ruleList
    for index, rule in ipairs(ruleList) do
        if rule.name == definition.name then
            ruleList[index] = definition
            return
        end
    end
    ruleList[#ruleList + 1] = definition
end

local function RemoveRule(ac, name)
    local ruleList = ac.RulesW.ruleList
    for index = #ruleList, 1, -1 do
        if ruleList[index].name == name then table.remove(ruleList, index) end
    end
end

local function SyncDefinitions(ac, definitions)
    local plugin = ac.Plugins[pluginName]
    assert(plugin and type(plugin.predef) == "table", "AutoCategory did not retain the integration plugin")
    if DefinitionsMatch(ac, plugin, definitions) then return end
    local desiredNames = {}
    for _, definition in ipairs(definitions) do desiredNames[definition.name] = true end

    for index = #plugin.predef, 1, -1 do
        local definition = plugin.predef[index]
        if definition.icIntegrationOwned and not desiredNames[definition.name] then
            RemoveRule(ac, definition.name)
            ac.RulesW.compiled[definition.name] = nil
            table.remove(plugin.predef, index)
            for predefIndex = #ac.predefinedRules, 1, -1 do
                if ac.predefinedRules[predefIndex].name == definition.name
                    and ac.predefinedRules[predefIndex].icIntegrationOwned then
                    table.remove(ac.predefinedRules, predefIndex)
                end
            end
        end
    end
    -- Removing a rule shifts the later ones, so name lookups are stale until rebuilt.
    ac.cacheRuleInitialize()
    for _, definition in ipairs(definitions) do
        local existing = ac.GetRuleByName(definition.name)
        if existing == nil or existing.icIntegrationOwned then
            PutRule(ac, definition)
        else
            error("AutoCategory definition collision appeared after preflight: " .. definition.name)
        end
        local found
        for index, old in ipairs(plugin.predef) do
            if old.icRuleKey == definition.icRuleKey then
                plugin.predef[index] = definition
                found = true
                break
            end
        end
        if not found then plugin.predef[#plugin.predef + 1] = definition end
        found = false
        for index, old in ipairs(ac.predefinedRules) do
            if old.icRuleKey == definition.icRuleKey and old.icIntegrationOwned then
                ac.predefinedRules[index] = definition
                found = true
                break
            end
        end
        if not found then ac.predefinedRules[#ac.predefinedRules + 1] = definition end
    end
    ac.cacheRuleInitialize()
    ac.RulesW.CompileAll(ac.RulesW)
end

local function GetManagedRuleKey(assignment, definitionsByName)
    if assignment.icOwned ~= true then return nil end
    if assignment.icRuleKey ~= nil then
        assert(type(assignment.icRuleKey) == "string" and assignment.icRuleKey ~= "",
            "AutoCategory managed assignment has an invalid IC rule identity")
        return assignment.icRuleKey
    end
    local definition = definitionsByName[assignment.name]
    assert(definition and definition.icRuleKey,
        "AutoCategory managed assignment cannot be mapped to an IC group: " .. tostring(assignment.name))
    return definition.icRuleKey
end

local acGroups = {}
this.AutoCategoryGroups = acGroups
acGroups.pluginName = pluginName
acGroups.predicateName = predicateName
acGroups.otherRuleKey = otherRuleKey
acGroups.otherRule = otherRule
acGroups.IsTTCViewKey = IsTTCViewKey
acGroups.GetRuntimeRules = GetRuntimeRules
acGroups.IsOrdinaryRule = IsOrdinaryRule
acGroups.GetOrderedRuleKeys = GetOrderedRuleKeys
acGroups.IncludeTTCViewRules = IncludeTTCViewRules
acGroups.BuildDefinitions = BuildDefinitions
acGroups.CheckDefinitionCollision = CheckDefinitionCollision
acGroups.SyncDefinitions = SyncDefinitions
acGroups.GetManagedRuleKey = GetManagedRuleKey
