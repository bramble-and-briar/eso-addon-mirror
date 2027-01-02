-- Tracking/GroupEditing.lua
-- The changes that a player makes to a group.
local this = InventoryCompanion
local checks = this.SettingsChecks
local customDisplayDefaults = checks.customDisplayDefaults
local displayModes = checks.displayModes
local extendedDisplayFlags = checks.extendedDisplayFlags
local GetExtendedDefault = checks.GetExtendedDefault
local CheckMarkerConditions = checks.CheckMarkerConditions
local ValidateGroupPresentation = checks.ValidateGroupPresentation
local GetBaseline = checks.GetBaseline
local GetDisplayDefaults = checks.GetDisplayDefaults
local GetDefaultName = checks.GetDefaultName
local PatternSet = checks.PatternSet
local ReconcilePatterns = checks.ReconcilePatterns
local PruneRule = checks.PruneRule
local CopySavedValue = checks.CopySavedValue
local groups = this.Groups
local GetRawSavedRules = groups.GetRawSavedRules
local AdvanceTrackerContext = groups.AdvanceTrackerContext

function this.SetRuleDisplayMode(ruleName, mode)
    assert(displayModes[mode], "Unknown rule display mode: " .. tostring(mode))
    local base = GetBaseline(ruleName)
    local savedRules = GetRawSavedRules()
    local rule = this.GetRuntimeRules()[ruleName]
    assert(rule ~= nil, "Unknown group: " .. ruleName)
    if rule.display.displayMode == mode then return end
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    local saved = savedRules[ruleName]
    if saved.display == nil then saved.display = {} end
    local defaultMode = GetDisplayDefaults(base).group and "grouped" or "ungrouped"
    saved.display.displayMode = mode ~= defaultMode and mode or nil
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
    this.AutoCategoryIntegration.OnRuleMutation("rename", ruleName)
end

function this.SetRuleSummaryShow(ruleName, show)
    assert(show == nil or show == "bag" or show == "bank" or show == "both",
        "Group summary Show must be bag, bank, both, or nil")
    local rule = this.GetRuntimeRules()[ruleName]
    assert(rule ~= nil, "Unknown group: " .. tostring(ruleName))
    if (rule.summary and rule.summary.show or nil) == show then return end
    local savedRules = GetRawSavedRules()
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    savedRules[ruleName].summary = show and { show = show } or nil
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
end

function this.SetRuleIcon(ruleName, icon, color)
    ValidateGroupPresentation({ icon = icon, iconColor = color }, "Group icon")
    local rule = this.GetRuntimeRules()[ruleName]
    assert(rule ~= nil, "Unknown group: " .. tostring(ruleName))
    if rule.icon == icon and LibTimsUtilities.ValuesEqual(rule.iconColor, color)
        and (icon == nil or not rule.iconAutomatic) then return end
    local savedRules = GetRawSavedRules()
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    savedRules[ruleName].icon = icon
    savedRules[ruleName].iconColor = color and CopySavedValue(color) or nil
    savedRules[ruleName].iconAutomatic = nil
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
end

function this.SetRuleIconAutomatic(ruleName, automatic)
    assert(type(automatic) == "boolean", "Group icon automatic mode must be boolean")
    local rule = assert(this.GetRuntimeRules()[ruleName], "Unknown group: " .. tostring(ruleName))
    assert(automatic or rule.icon ~= nil, "Manual mode requires a group icon")
    if rule.iconAutomatic == automatic then return end
    local savedRules = GetRawSavedRules()
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    savedRules[ruleName].iconAutomatic = automatic and true or nil
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
end

function this.UpdateRuleFlag(ruleName, flagKey, value)
    assert(customDisplayDefaults[flagKey] ~= nil or extendedDisplayFlags[flagKey],
        "Unknown rule display flag: " .. tostring(flagKey))
    assert(value == nil or type(value) == "boolean", "Rule display flags must be boolean or nil")
    if flagKey == "group" then
        local defaults = GetDisplayDefaults(GetBaseline(ruleName))
        local grouped = value
        if grouped == nil then grouped = defaults.group end
        this.SetRuleDisplayMode(ruleName, grouped and "grouped" or "ungrouped")
        return
    end
    local layoutRule
    if flagKey == "isExpanded" then
        layoutRule = assert(this.GetRuntimeRules()[ruleName], "Unknown group: " .. ruleName)
    end
    local base = GetBaseline(ruleName)
    local savedRules = GetRawSavedRules()
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    local saved = savedRules[ruleName]
    local defaults = GetDisplayDefaults(base)
    if saved.display == nil then saved.display = {} end
    local default = defaults[flagKey]
    if extendedDisplayFlags[flagKey] then default = GetExtendedDefault(defaults, saved.display, flagKey) end
    if value == default then value = nil end
    saved.display[flagKey] = value
    PruneRule(savedRules, ruleName)
    if layoutRule then
        if value == nil then layoutRule.display.isExpanded = default
        else layoutRule.display.isExpanded = value end
    else
        this.InvalidateRuleCache()
    end
    this.AutoCategoryIntegration.OnRuleMutation("rename", ruleName)
end

this.SetRuleFlag = this.UpdateRuleFlag

function this.SetRuleTransferEnabled(ruleName, enabled)
    assert(type(enabled) == "boolean", "Transfer participation must be boolean")
    local rule = this.GetRuntimeRules()[ruleName]
    assert(rule and ruleName ~= "miscellaneous" and not rule.isVirtual,
        "Transfer participation requires an existing normal group")
    local savedRules = GetRawSavedRules()
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    savedRules[ruleName].transferEnabled = enabled and true or nil
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
end

function this.UpdateRuleProperty(ruleName, propertyKey, value)
    assert(propertyKey == "displayName", "Use UpdateRulePatterns for pattern edits")
    assert(value == nil or type(value) == "string", "Rule display name must be a string or nil")
    local base = GetBaseline(ruleName)
    local savedRules = GetRawSavedRules()
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    if value == GetDefaultName(ruleName, base) then value = nil end
    savedRules[ruleName][propertyKey] = value
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
    this.AutoCategoryIntegration.OnRuleMutation("rename", ruleName)
end

function this.UpdateRulePatterns(ruleName, uiPatterns)
    assert(type(uiPatterns) == "table", "Rule patterns must be a list")
    -- Validate before creating an override, so failed edits leave saved state unchanged.
    PatternSet(uiPatterns)
    local base = GetBaseline(ruleName)
    local savedRules = GetRawSavedRules()
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    ReconcilePatterns(base, savedRules[ruleName], uiPatterns)
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
    this.AutoCategoryIntegration.OnRuleMutation("patterns", ruleName)
end

function this.UpdateRuleMarkerConditions(ruleName, conditions)
    assert(type(ruleName) == "string" and ruleName ~= "" and ruleName ~= "miscellaneous",
        "Marker conditions require an editable group")
    if conditions ~= nil then CheckMarkerConditions(conditions, "Rule marker conditions") end
    local savedRules = GetRawSavedRules()
    assert(GetBaseline(ruleName) ~= nil or savedRules[ruleName] ~= nil,
        "Marker conditions reference an unknown group: " .. ruleName)
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    savedRules[ruleName].markerConditions = conditions and CopySavedValue(conditions) or nil
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
    this.AutoCategoryIntegration.OnRuleMutation("patterns", ruleName)
end

function this.UpdateRuleItemFilters(ruleName, conditions)
    assert(type(ruleName) == "string" and ruleName ~= "" and ruleName ~= "miscellaneous",
        "Item filters require an editable group")
    if conditions ~= nil then this.ItemFilters.Validate(conditions, "Rule item filters") end
    local savedRules = GetRawSavedRules()
    assert(GetBaseline(ruleName) ~= nil or savedRules[ruleName] ~= nil,
        "Item filters reference an unknown group: " .. ruleName)
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    savedRules[ruleName].itemFilters = conditions and CopySavedValue(conditions) or nil
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
    this.AutoCategoryIntegration.OnRuleMutation("patterns", ruleName)
end

function this.HasResettableRuleOverrides(ruleName)
    local saved = GetRawSavedRules()[ruleName]
    return saved ~= nil and (saved.displayName ~= nil or saved.patterns ~= nil
        or saved.addedPatterns ~= nil or saved.removedPatterns ~= nil or saved.markerConditions ~= nil
        or saved.itemFilters ~= nil)
end

function this.CreateCustomRule(ruleName, displayName)
    local savedRules = GetRawSavedRules()
    assert(not this.preLoadedRulesets[ruleName] and not savedRules[ruleName], "Rule already exists: " .. ruleName)
    this.UpdateRuleProperty(ruleName, "displayName", displayName)
end

function this.DeleteCustomRule(ruleName)
    assert(not this.preLoadedRulesets[ruleName], "Built-in rules cannot be deleted")
    GetRawSavedRules()[ruleName] = nil
    for _, orders in pairs(this.GetSettingsProfile().autoCategoryOrder.contexts) do
        for _, mode in ipairs({ "display", "matching" }) do
            for index = #orders[mode], 1, -1 do
                if orders[mode][index] == "ic:" .. ruleName then table.remove(orders[mode], index) end
            end
        end
        orders.displayPositions["ic:" .. ruleName] = nil
        orders.hidden["ic:" .. ruleName] = nil
    end
    local order = this.GetPanelSettings("Currency").summaryOrder
    for index = #order, 1, -1 do
        if order[index] == "group:" .. ruleName then table.remove(order, index) end
    end
    this.InvalidateRuleCache()
    this.AutoCategoryIntegration.OnRuleMutation("delete", ruleName)
end

function this.ResetRule(ruleName)
    assert(this.preLoadedRulesets[ruleName], "Only built-in rules can be reset")
    local savedRules = GetRawSavedRules()
    local saved = savedRules[ruleName]
    assert(not saved or not saved.deletedBuiltIn, "A deleted built-in rule cannot be reset")
    if saved then
        saved.displayName = nil
        saved.patterns = nil
        saved.addedPatterns = nil
        saved.removedPatterns = nil
        saved.markerConditions = nil
        saved.itemFilters = nil
        PruneRule(savedRules, ruleName)
    end
    this.InvalidateRuleCache()
    AdvanceTrackerContext()
    this.AutoCategoryIntegration.OnRuleMutation("reset", ruleName)
end
