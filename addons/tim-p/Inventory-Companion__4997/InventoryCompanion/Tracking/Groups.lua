-- Tracking/Groups.lua
-- Works out each group from its defaults and the player's changes, and remembers the result.
local this = InventoryCompanion
local checks = this.SettingsChecks
local ValidateSavedRules = checks.ValidateSavedRules
local LoadSavedRules = checks.LoadSavedRules
local GetBaseline = checks.GetBaseline
local GetDisplayDefaults = checks.GetDisplayDefaults
local GetDefaultName = checks.GetDefaultName
local GetPatternList = checks.GetPatternList
local NormalizeRule = checks.NormalizeRule
local CopyValues = checks.CopyValues

local cacheInvalid = true
local runtimeRules, cachedSavedRules, cachedBaseline

local function SplitStoredPatterns(patterns)
    local includes, excludes = {}, {}
    local suffix = this.constants.RULE_PATTERN_EXCLUSION_SUFFIX
    for _, pattern in ipairs(patterns) do
        if pattern:sub(-#suffix) == suffix then
            table.insert(excludes, pattern:sub(1, #pattern - #suffix))
        else
            table.insert(includes, pattern)
        end
    end
    return includes, excludes
end

function this.InvalidateRuleCache()
    cacheInvalid = true
end

------------------------------------------------------------------
-- Rules
------------------------------------------------------------------
local function GetRawSavedRules()
    assert(type(this.character.useCharacterItemList) == "boolean", "Character list preference must be boolean")
    if this.character.useCharacterItemList then
        return LoadSavedRules(this.character, "Character")
    else
        return LoadSavedRules(this.accountWide, "Account-wide")
    end
end

local trackerContextRevision = 0

function this.RunWithIsolatedRuleState(callback)
    local counts, invalid = this.Notifications.SwapItemCounts({}), cacheInvalid
    local rules, saved, baseline = runtimeRules, cachedSavedRules, cachedBaseline
    local revision = trackerContextRevision
    cacheInvalid = true
    runtimeRules, cachedSavedRules, cachedBaseline = nil, nil, nil
    trackerContextRevision = 0
    local ok, result = pcall(callback)
    this.Notifications.SwapItemCounts(counts)
    cacheInvalid = invalid
    runtimeRules, cachedSavedRules, cachedBaseline = rules, saved, baseline
    trackerContextRevision = revision
    if not ok then error(result, 0) end
    return result
end

function this.GetRuntimeRules(candidateSavedRules, candidateFCOCreated)
    local savedRules = candidateSavedRules or GetRawSavedRules()
    if candidateSavedRules then ValidateSavedRules(savedRules, "Candidate rules") end
    local fcoGroupsCreated = candidateSavedRules and candidateFCOCreated == true or candidateFCOCreated
    if fcoGroupsCreated == nil and candidateSavedRules == nil then
        fcoGroupsCreated = this.GetSettingsProfile().fcoTestGroupsCreated == true
    end
    if candidateSavedRules == nil and not cacheInvalid and cachedSavedRules == savedRules and cachedBaseline == this.preLoadedRulesets then
        return runtimeRules
    end
    cacheInvalid = true
    for ruleName in pairs(this.preLoadedRulesets) do GetBaseline(ruleName) end
    for ruleName in pairs(savedRules) do NormalizeRule(savedRules, ruleName) end
    local resolvedRules = {}
    local function Resolve(ruleName, base)
        local saved = savedRules[ruleName]
        if saved == nil then saved = {} end
        local display = {}
        for key, value in pairs(GetDisplayDefaults(base)) do
            display[key] = value
        end
        if saved.display ~= nil then
            for key, value in pairs(saved.display) do display[key] = value end
        end
        display.displayMode = display.displayMode or (display.group and "grouped" or "ungrouped")
        display.group = display.displayMode == "grouped"
        local patterns = GetPatternList(base, saved)
        local includePatterns, excludePatterns = SplitStoredPatterns(patterns)
        local displayName = saved.displayName
        if displayName == nil then displayName = GetDefaultName(ruleName, base) end
        resolvedRules[ruleName] = {
            displayName = displayName,
            patterns = patterns,
            compiledPatterns = LibTimsUtilities.Text.PrepareWildcards(includePatterns),
            compiledExcludedPatterns = LibTimsUtilities.Text.PrepareWildcards(excludePatterns),
            display = this.ResolveItemDisplay(display),
            isPreloaded = base ~= nil,
            autoCategoryEnabled = saved.autoCategoryEnabled == true,
            transferEnabled = saved.transferEnabled == true,
            isVirtual = base and base.isVirtual == true or false,
            isFCOGroup = base and base.isFCOGroup == true or false,
            markerKey = base and base.markerKey or nil,
            markerId = base and base.isFCOGroup and this.FCOItemSaver.GetMarkerId(ruleName) or nil,
            slotMatcher = base and base.slotMatcher or nil,
            markerConditions = saved.markerConditions,
            itemFilters = saved.itemFilters,
            icon = saved.icon,
            iconColor = saved.iconColor,
            iconAutomatic = saved.icon == nil or saved.iconAutomatic == true,
            summary = saved.summary,
        }
        if base and base.isFCOGroup then
            assert(fcoGroupsCreated == true,
                "FCO test group is not configured in the selected profile: " .. ruleName)
            resolvedRules[ruleName].inactiveReason = this.FCOItemSaver.GetInactiveReason(ruleName)
            resolvedRules[ruleName].isInactive = resolvedRules[ruleName].inactiveReason ~= nil
        elseif saved.markerConditions then
            resolvedRules[ruleName].inactiveReason = this.FCOItemSaver.GetConditionsInactiveReason(saved.markerConditions)
            resolvedRules[ruleName].isInactive = resolvedRules[ruleName].inactiveReason ~= nil
        end
        if saved.itemFilters then
            local reason = this.TamrielTradeCentre.GetConditionsInactiveReason(saved.itemFilters)
            if reason then
                local previous = resolvedRules[ruleName].inactiveReason
                resolvedRules[ruleName].inactiveReason = previous and (previous .. "; " .. reason) or reason
                resolvedRules[ruleName].isInactive = true
            end
        end
    end
    for ruleName, base in pairs(this.preLoadedRulesets) do
        if (not savedRules[ruleName] or not savedRules[ruleName].deletedBuiltIn)
            and (not base.isFCOGroup or fcoGroupsCreated) then Resolve(ruleName, base) end
    end
    for ruleName in pairs(savedRules) do
        if not this.preLoadedRulesets[ruleName] then Resolve(ruleName) end
    end
    if candidateSavedRules then return resolvedRules end
    runtimeRules = resolvedRules
    cachedSavedRules, cachedBaseline = savedRules, this.preLoadedRulesets
    cacheInvalid = false
    return runtimeRules
end

function this.GetActiveTrackedRules(includeHidden)
    local rules = {}
    for ruleName, rule in pairs(this.GetRuntimeRules()) do
        if includeHidden or ruleName == "miscellaneous" or not rule.display.isHidden then
            -- Editors and HUD layout may change their view without changing cached rules.
            rules[ruleName] = {
                displayName = rule.displayName,
                patterns = CopyValues(rule.patterns),
                compiledPatterns = rule.compiledPatterns,
                compiledExcludedPatterns = rule.compiledExcludedPatterns,
                display = CopyValues(rule.display),
                isPreloaded = rule.isPreloaded,
                autoCategoryEnabled = rule.autoCategoryEnabled,
                transferEnabled = rule.transferEnabled,
                isVirtual = rule.isVirtual,
                isFCOGroup = rule.isFCOGroup,
                markerKey = rule.markerKey,
                markerId = rule.markerId,
                slotMatcher = rule.slotMatcher,
                markerConditions = rule.markerConditions,
                itemFilters = rule.itemFilters,
                icon = rule.icon,
                iconColor = rule.iconColor and CopyValues(rule.iconColor),
                iconAutomatic = rule.iconAutomatic,
                summary = rule.summary and CopyValues(rule.summary),
                isInactive = rule.isInactive,
                inactiveReason = rule.inactiveReason,
            }
        end
    end
    return rules
end

function this.GetTrackerContext()
    return GetRawSavedRules(), trackerContextRevision
end

-- Tells the tracker that the list in use was replaced, or that a group went back to its defaults.
local function AdvanceTrackerContext()
    trackerContextRevision = trackerContextRevision + 1
end

-- For the files that change groups and lists.
local groups = {}
this.Groups = groups
groups.GetRawSavedRules = GetRawSavedRules
groups.AdvanceTrackerContext = AdvanceTrackerContext
