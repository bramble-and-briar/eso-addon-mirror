-- Core/SettingsUpgrade.lua
-- Loads the saved settings at login, upgrades old versions and sets the first-run defaults.
local this = InventoryCompanion
local checks = this.SettingsChecks
local customDisplayDefaults = checks.customDisplayDefaults
local extendedDisplayFlags = checks.extendedDisplayFlags
local invalidAutoCategoryProfiles = checks.invalidAutoCategoryProfiles
local validatedAutoCategoryProfiles = checks.validatedAutoCategoryProfiles
local CheckTrackedItems = checks.CheckTrackedItems
local GetExtendedDefault = checks.GetExtendedDefault
local CheckAutoCategoryOrder = checks.CheckAutoCategoryOrder
local NormalizeAutoCategoryOrder = checks.NormalizeAutoCategoryOrder
local ValidateItemTransferPanelState = checks.ValidateItemTransferPanelState
local ValidateSavedRules = checks.ValidateSavedRules
local ValidateAutoCategoryProfile = checks.ValidateAutoCategoryProfile
local ValidateAutoCategoryBoundary = checks.ValidateAutoCategoryBoundary
local LoadSavedRules = checks.LoadSavedRules
local GetBaseline = checks.GetBaseline
local GetDisplayDefaults = checks.GetDisplayDefaults
local GetPatternList = checks.GetPatternList
local ReconcilePatterns = checks.ReconcilePatterns
local NormalizeRule = checks.NormalizeRule
local CopyValues = checks.CopyValues
local CopySavedValue = checks.CopySavedValue
local trackerSettingFields = checks.trackerSettingFields
local preferenceFields = checks.preferenceFields
local ValidatePanelResourcePreference = checks.ValidatePanelResourcePreference
local ValidateSummaryOrder = checks.ValidateSummaryOrder
local IsSummaryGroupKnown = checks.IsSummaryGroupKnown
local ValidateSummaryProfile = checks.ValidateSummaryProfile
local ValidatePanelSettings = checks.ValidatePanelSettings
local PrepareProfilePreferences = checks.PrepareProfilePreferences
local ValidateOptionalProfilePreferences = checks.ValidateOptionalProfilePreferences
local ValidateAutoCategoryDebug = checks.ValidateAutoCategoryDebug

local function MigrateContextInclusion(profile, order)
    local keys = {}
    for key in pairs(this.preLoadedRulesets) do
        if key ~= "miscellaneous" then keys[key] = true end
    end
    for key in pairs(profile.trackedRules or {}) do
        if key ~= "miscellaneous" then keys[key] = true end
    end
    local sorted = {}
    for key in pairs(keys) do sorted[#sorted + 1] = key end
    table.sort(sorted)
    for _, contextOrder in pairs(order.contexts) do
        for _, key in ipairs(sorted) do
            local saved = profile.trackedRules and profile.trackedRules[key]
            local reference = "ic:" .. key
            contextOrder.hidden[reference] = not (saved and saved.autoCategoryEnabled == true) and true or nil
        end
        for _, mode in ipairs({ "display", "matching" }) do
            local included, excluded, seen = {}, {}, {}
            for _, reference in ipairs(contextOrder[mode]) do
                local list = contextOrder.hidden[reference] and excluded or included
                list[#list + 1], seen[reference] = reference, true
            end
            for _, key in ipairs(sorted) do
                local reference = "ic:" .. key
                if not seen[reference] then
                    local list = contextOrder.hidden[reference] and excluded or included
                    list[#list + 1] = reference
                end
            end
            if mode == "display" then included[#included + 1] = "ic:__ic_other" end
            for _, reference in ipairs(excluded) do included[#included + 1] = reference end
            contextOrder[mode] = included
        end
    end
    return order
end

function this.ValidateSavedRuleProfiles()
    assert(type(this.character.useCharacterItemList) == "boolean",
        "Character.useCharacterItemList must be boolean")
    assert(this.accountWide.itemTransfersPanelOpen == nil, "Quick Transfers panel state must be character-owned")
    assert(this.accountWide.itemTransfersPanelPositions == nil, "Quick Transfers panel positions must be character-owned")
    ValidateItemTransferPanelState(this.character, "Character")
    if this.character.itemTransfersPanelOpen == nil then this.character.itemTransfersPanelOpen = {} end
    if this.character.itemTransfersPanelPositions == nil then this.character.itemTransfersPanelPositions = {} end
    validatedAutoCategoryProfiles[this.accountWide] = nil
    validatedAutoCategoryProfiles[this.character] = nil
    for _, profile in ipairs({ this.accountWide, this.character }) do
        if profile == this.accountWide or profile.itemListInitialized ~= false
            or this.character.useCharacterItemList then
        LoadSavedRules(profile, profile == this.accountWide and "Account-wide" or "Character", true)
        if not invalidAutoCategoryProfiles[profile] then
            profile.autoCategoryOrder = NormalizeAutoCategoryOrder(profile.autoCategoryOrder)
            CheckAutoCategoryOrder(profile.autoCategoryOrder, "Profile.autoCategoryOrder", profile.trackedRules)
        end
        if profile.trackedItems == nil then profile.trackedItems = {} end
        CheckTrackedItems(profile.trackedItems, "Profile.trackedItems")
        for _, item in pairs(profile.trackedItems) do
            if item.display == nil then item.display = {} end
        end
        this.PrepareProfilePreferences(profile)
        if profile.PanelSettings.Currency.summaryOrder == nil then
            profile.PanelSettings.Currency.summaryOrder = {}
        end
        if profile.itemListInitialized == nil and (next(profile.trackedRules) ~= nil
            or next(profile.trackedItems) ~= nil or profile.autoCategorySetupComplete ~= nil
            or profile.autoCategoryIntegrationEnabled ~= nil) then
            profile.itemListInitialized = true
        end
        end
    end
    this.GetSettingsProfile().itemListInitialized = true
end

function this.ApplyFirstRunDefaults()
    local profile = this.accountWide
    local rules = profile.trackedRules
    for key, base in pairs(this.preLoadedRulesets) do
        if not base.isVirtual and not base.isFCOGroup then
            local show = key == "motifs" or key == "crafting_recipes"
            local notify = key == "rare_mats" or key == "harvested_materials"
            rules[key] = { display = {
                showBackpack = show, showBank = false, notifyChat = notify, notifyHud = notify,
            } }
            NormalizeRule(rules, key)
        end
    end
    this.InvalidateRuleCache()

    local settings = profile.PanelSettings
    settings.Tracker.showEmptyTrackedItems = false
    settings.Tracker.trackerMaxRows = 5
    settings.Tracker.Layout_NoScene = { offsetX = 257, offsetY = 67 }
    settings.Currency.showEmptyCurrencies = false
    settings.Currency.Layout_NoScene = { offsetX = 261, offsetY = 0 }
    settings.Currency.currencyPreferences = {}
    settings.Currency.capacityPreferences = {}
    for _, currencyType in ipairs(this.GetCurrencyList()) do
        local preference = { notifyChat = false, notifyHud = false }
        if currencyType == CURT_MONEY then
            preference.notify, preference.notifyChat, preference.notifyHud = true, true, false
        elseif currencyType == CURT_TELVAR_STONES then
            preference.locations = { [CURRENCY_LOCATION_BANK] = { hidden = true } }
        else
            preference.showCompact = false
        end
        settings.Currency.currencyPreferences[currencyType] = preference
    end
    settings["capacity:bag"] = { showBar = true, Layout_NoScene = { offsetX = 0, offsetY = 1054 } }
    settings["capacity:bank"] = { showBar = true, Layout_NoScene = { offsetX = 244, offsetY = 1050 } }
end

local function FindBuiltInNameCollisions(rules, context)
    if rules == nil then return {} end
    local builtInsByName = {}
    for ruleKey, base in pairs(this.preLoadedRulesets) do
        if base.isVirtual ~= true then
            local keys = builtInsByName[base.displayName]
            if keys == nil then
                keys = {}
                builtInsByName[base.displayName] = keys
            end
            keys[#keys + 1] = ruleKey
        end
    end

    local sourcesByTarget = {}
    for ruleKey, saved in pairs(rules) do
        if this.preLoadedRulesets[ruleKey] == nil then
            local displayName = saved.displayName or ruleKey
            local targets = builtInsByName[displayName]
            if targets ~= nil then
                assert(#targets == 1, context .. " matches multiple built-in groups named " .. displayName)
                local targetKey = targets[1]
                local sources = sourcesByTarget[targetKey]
                if sources == nil then
                    sources = {}
                    sourcesByTarget[targetKey] = sources
                end
                sources[#sources + 1] = ruleKey
            end
        end
    end

    local collisions = {}
    for targetKey, sources in pairs(sourcesByTarget) do
        assert(#sources == 1,
            context .. " has multiple custom groups named " .. this.preLoadedRulesets[targetKey].displayName)
        collisions[#collisions + 1] = { sourceKey = sources[1], targetKey = targetKey }
    end
    table.sort(collisions, function(left, right) return left.targetKey < right.targetKey end)
    return collisions
end

local function ValidateBuiltInVirtualNameCollisions()
    assert(type(this.preLoadedRulesets) == "table", "Built-in rules are unavailable")
    for builtInKey, builtIn in pairs(this.preLoadedRulesets) do
        assert(type(builtIn.displayName) == "string" and builtIn.displayName ~= "",
            "Built-in rule " .. tostring(builtInKey) .. " must have a display name")
        assert(builtIn.isVirtual == nil or type(builtIn.isVirtual) == "boolean",
            "Built-in rule " .. tostring(builtInKey) .. ".isVirtual must be boolean")
        if builtIn.isVirtual ~= true then
            for virtualKey, virtual in pairs(this.preLoadedRulesets) do
                assert(type(virtual.displayName) == "string" and virtual.displayName ~= "",
                    "Built-in rule " .. tostring(virtualKey) .. " must have a display name")
                assert(virtual.isVirtual == nil or type(virtual.isVirtual) == "boolean",
                    "Built-in rule " .. tostring(virtualKey) .. ".isVirtual must be boolean")
                if virtual.isVirtual == true and builtIn.displayName == virtual.displayName then
                    error(string.format(
                        "Built-in group '%s' (%s) collides with virtual group '%s' (%s); "
                            .. "initialization stopped before SavedVariables were changed.",
                        builtIn.displayName, builtInKey, virtual.displayName, virtualKey), 2)
                end
            end
        end
    end
end

local function GetEffectiveRuleDisplay(saved, base)
    local defaults = GetDisplayDefaults(base)
    local display = CopyValues(defaults)
    for key, value in pairs(saved.display or {}) do display[key] = value end
    for flag in pairs(extendedDisplayFlags) do
        if display[flag] == nil then
            display[flag] = GetExtendedDefault(defaults, saved.display, flag)
        end
    end
    return this.ResolveItemDisplay(display)
end

local function RemapAutoCategoryOrder(order, sourceKey, targetKey, context)
    assert(type(order) == "table" and type(order.contexts) == "table",
        context .. ".autoCategoryOrder must contain contexts")
    local sourceReference, targetReference = "ic:" .. sourceKey, "ic:" .. targetKey
    for contextKey, contextOrder in pairs(order.contexts) do
        for _, mode in ipairs({ "display", "matching" }) do
            local sequence = contextOrder[mode]
            assert(type(sequence) == "table", context .. ".autoCategoryOrder." .. contextKey .. "." .. mode
                .. " must be a table")
            local hasSourceReference = false
            for _, reference in ipairs(sequence) do
                if reference == sourceReference then
                    hasSourceReference = true
                    break
                end
            end
            local remapped, seen = {}, {}
            for _, reference in ipairs(sequence) do
                -- Keep the custom group's position when both slugs are present.
                if reference ~= targetReference or not hasSourceReference then
                    if reference == sourceReference then reference = targetReference end
                    assert(not seen[reference], context .. ".autoCategoryOrder." .. contextKey .. "." .. mode
                        .. " contains a duplicate after collision promotion")
                    seen[reference] = true
                    remapped[#remapped + 1] = reference
                end
            end
            contextOrder[mode] = remapped
        end
        for _, field in ipairs({ "hidden", "displayPositions" }) do
            local values = contextOrder[field]
            assert(type(values) == "table", context .. ".autoCategoryOrder." .. contextKey .. "." .. field
                .. " must be a table")
            local sourceValue = values[sourceReference]
            if sourceValue ~= nil then values[targetReference] = sourceValue end
            values[sourceReference] = nil
        end
    end
end

local function PromoteBuiltInNameCollisions(profile, context)
    local collisions = FindBuiltInNameCollisions(profile.trackedRules, context .. ".trackedRules")
    if #collisions == 0 then return false end

    CheckAutoCategoryOrder(profile.autoCategoryOrder, context .. ".autoCategoryOrder", profile.trackedRules)
    profile.trackedRules = CopySavedValue(profile.trackedRules)
    profile.autoCategoryOrder = CopySavedValue(profile.autoCategoryOrder)
    for _, collision in ipairs(collisions) do
        local source = CopySavedValue(profile.trackedRules[collision.sourceKey])
        local sourceRules = { [collision.sourceKey] = source }
        NormalizeRule(sourceRules, collision.sourceKey)
        source = sourceRules[collision.sourceKey] or {}
        local patterns = GetPatternList(nil, source)
        local display = GetEffectiveRuleDisplay(source, nil)
        local promoted = source
        promoted.display = {}
        for flag in pairs(customDisplayDefaults) do promoted.display[flag] = display[flag] end
        for flag in pairs(extendedDisplayFlags) do promoted.display[flag] = display[flag] end
        if profile.version >= 17 then
            promoted.display.group = nil
            promoted.display.displayMode = display.displayMode or (display.group and "grouped" or "ungrouped")
        end

        profile.trackedRules[collision.targetKey] = nil
        profile.trackedRules[collision.sourceKey] = nil
        ReconcilePatterns(GetBaseline(collision.targetKey), promoted, patterns)
        profile.trackedRules[collision.targetKey] = promoted
        NormalizeRule(profile.trackedRules, collision.targetKey)
        RemapAutoCategoryOrder(profile.autoCategoryOrder, collision.sourceKey, collision.targetKey, context)
        local panel = profile.PanelSettings and profile.PanelSettings.Currency
        if panel and panel.summaryOrder then
            local sourceReference, targetReference = "group:" .. collision.sourceKey, "group:" .. collision.targetKey
            local hasSource = false
            for _, reference in ipairs(panel.summaryOrder) do
                if reference == sourceReference then hasSource = true; break end
            end
            local remapped = {}
            for _, reference in ipairs(panel.summaryOrder) do
                if reference ~= targetReference or not hasSource then
                    remapped[#remapped + 1] = reference == sourceReference and targetReference or reference
                end
            end
            panel.summaryOrder = remapped
        end
    end
    ValidateSavedRules(profile.trackedRules, context .. ".trackedRules")
    CheckAutoCategoryOrder(profile.autoCategoryOrder, context .. ".autoCategoryOrder", profile.trackedRules)
    return true
end

local legacyPanelFields = {
    "showTrackedItemsPanel", "showEmptyTrackedItems", "trackerOffsetX", "trackerOffsetY",
    "wrapTrackedItemNames", "trackerGroupThreshold", "trackerMaxRows", "trackerTitleSize",
    "showEmptyCurrencies", "currencyGridColumns", "currencyOffsetX", "currencyOffsetY", "currencyPreferences",
    "capacityPreferences", "progressBarPreferences",
}

local function MigrateSummaryOrder(panel, currencyTypes, context)
    assert(panel.summaryOrder == nil, context .. ".summaryOrder collides with schema 17")
    local preferences = panel.currencyPreferences or {}
    local capacities = panel.capacityPreferences or {}
    local discovered, currencyKeys = {}, {}
    for _, currencyType in ipairs(currencyTypes) do
        discovered[currencyType] = true
        currencyKeys[currencyType] = true
    end
    for currencyType in pairs(preferences) do
        assert(type(currencyType) == "number" and currencyType >= 0
            and currencyType < math.huge and currencyType % 1 == 0,
            context .. ".currencyPreferences has an invalid currency ID")
        currencyKeys[currencyType] = true
    end
    local entries = {}
    for currencyType in pairs(currencyKeys) do
        local preference = preferences[currencyType]
        local order = preference and preference.order
        if order == nil and preference and preference.locations then
            local locations = {}
            if discovered[currencyType] then
                local current = GetCurrencyPlayerStoredLocation(currencyType)
                assert(current == CURRENCY_LOCATION_ACCOUNT or current == CURRENCY_LOCATION_CHARACTER
                    or current == CURRENCY_LOCATION_BANK,
                    context .. " could not determine currency location for " .. tostring(currencyType))
                if current == CURRENCY_LOCATION_ACCOUNT then
                    locations[1] = CURRENCY_LOCATION_ACCOUNT
                else
                    locations[1] = CURRENCY_LOCATION_CHARACTER
                    local canStoreInBank = CanCurrencyBeStoredInLocation(currencyType, CURRENCY_LOCATION_BANK)
                    assert(type(canStoreInBank) == "boolean",
                        context .. " could not determine bank availability for currency " .. tostring(currencyType))
                    if canStoreInBank then
                        locations[2] = CURRENCY_LOCATION_BANK
                    end
                end
            else
                for location in pairs(preference.locations) do locations[#locations + 1] = location end
            end
            for _, location in ipairs(locations) do
                local locationPreference = preference.locations[location]
                local locationOrder = locationPreference and locationPreference.order
                if locationOrder and (order == nil or locationOrder < order) then order = locationOrder end
            end
        end
        entries[#entries + 1] = { key = "currency:" .. tostring(currencyType),
            currencyType = currencyType, order = order }
    end
    for index, key in ipairs({ "bag", "bank" }) do
        local preference = capacities[key]
        entries[#entries + 1] = { key = "capacity:" .. key, capacityIndex = index,
            order = preference and preference.order }
    end
    table.sort(entries, function(left, right)
        if left.order ~= right.order then
            if left.order == nil then return false end
            if right.order == nil then return true end
            return left.order < right.order
        end
        if left.currencyType and right.currencyType then return left.currencyType < right.currencyType end
        if left.currencyType then return true end
        if right.currencyType then return false end
        return left.capacityIndex < right.capacityIndex
    end)
    panel.summaryOrder = {}
    for _, entry in ipairs(entries) do panel.summaryOrder[#panel.summaryOrder + 1] = entry.key end
    for _, preference in pairs(preferences) do
        preference.order = nil
        if preference.locations then
            for _, location in pairs(preference.locations) do location.order = nil end
        end
    end
    for _, key in ipairs({ "bag", "bank" }) do
        if capacities[key] then capacities[key].order = nil end
    end
    ValidateSummaryOrder(panel.summaryOrder, context .. ".summaryOrder")
end

-- A leftover reference to a deleted group must not stop the addon loading.
local function RemoveUnknownSummaryGroups(profile, context)
    local panel = profile.PanelSettings and profile.PanelSettings.Currency
    if not panel or not panel.summaryOrder then return end
    ValidateSummaryOrder(panel.summaryOrder, context .. ".PanelSettings.Currency.summaryOrder")
    for index = #panel.summaryOrder, 1, -1 do
        local groupKey = panel.summaryOrder[index]:match("^group:(.+)$")
        if groupKey and not IsSummaryGroupKnown(profile, groupKey) then
            table.remove(panel.summaryOrder, index)
            d("[InventoryCompanion] Removed a deleted group from the Summary Panel order: " .. groupKey)
        end
    end
end

local function CopyOptionalValues(values)
    if values == nil then return nil end
    return CopyValues(values)
end

local function HasLegacyPanelSettings(profile)
    for _, field in ipairs(legacyPanelFields) do
        if profile[field] ~= nil then return true end
    end
    return false
end

local function IsBarPanelKey(panelKey)
    return type(panelKey) == "string" and
        (panelKey:match("^capacity:.+$") ~= nil or panelKey:match("^currency:.+$") ~= nil)
end

local function EnsurePanelRecord(settings, panelKey, context)
    local panel = settings[panelKey]
    if panel == nil then
        panel = {}
        settings[panelKey] = panel
    end
    assert(type(panel) == "table", context .. " must be a table")
    return panel
end

local function EnsureNormalLayout(panel, context)
    local layout = panel.Layout_NoScene
    if layout == nil then
        layout = {}
        panel.Layout_NoScene = layout
    end
    assert(type(layout) == "table", context .. ".Layout_NoScene must be a table")
    return layout
end

local function BuildMigratedPanelSettings(profile, sourceSettings, context, prepareDefaults)
    local settings
    if sourceSettings ~= nil then
        settings = CopySavedValue(sourceSettings)
    elseif prepareDefaults then
        settings = CopySavedValue(this.defaultsAccount.PanelSettings)
    else
        settings = {}
    end

    local tracker = EnsurePanelRecord(settings, "Tracker", context .. ".PanelSettings.Tracker")
    local currency = EnsurePanelRecord(settings, "Currency", context .. ".PanelSettings.Currency")
    for _, field in ipairs(trackerSettingFields) do
        if profile[field] ~= nil then tracker[field] = CopySavedValue(profile[field]) end
    end
    for _, field in ipairs({ "showEmptyCurrencies", "currencyGridColumns", "currencyPreferences", "capacityPreferences" }) do
        if profile[field] ~= nil then currency[field] = CopySavedValue(profile[field]) end
    end

    local trackerLayout = EnsureNormalLayout(tracker, context .. ".PanelSettings.Tracker")
    for _, axis in ipairs({ "offsetX", "offsetY" }) do
        local legacy = axis == "offsetX" and "trackerOffsetX" or "trackerOffsetY"
        if profile[legacy] ~= nil then trackerLayout[axis] = CopySavedValue(profile[legacy]) end
    end
    local currencyLayout = EnsureNormalLayout(currency, context .. ".PanelSettings.Currency")
    for _, axis in ipairs({ "offsetX", "offsetY" }) do
        local legacy = axis == "offsetX" and "currencyOffsetX" or "currencyOffsetY"
        if profile[legacy] ~= nil then currencyLayout[axis] = CopySavedValue(profile[legacy]) end
    end

    local barPreferences = profile.progressBarPreferences
    if barPreferences ~= nil then
        assert(type(barPreferences) == "table", context .. ".progressBarPreferences must be a table")
        for panelKey in pairs(settings) do
            if IsBarPanelKey(panelKey) then settings[panelKey] = nil end
        end
        for resourceKey, preference in pairs(barPreferences) do
            assert(type(resourceKey) == "string" and resourceKey ~= "",
                context .. ".progressBarPreferences keys must be non-empty strings")
            ValidatePanelResourcePreference(preference, resourceKey,
                context .. ".progressBarPreferences[" .. resourceKey .. "]")
            local bar = CopySavedValue(preference)
            local offsetX, offsetY = bar.offsetX, bar.offsetY
            bar.offsetX, bar.offsetY = nil, nil
            local panel = EnsurePanelRecord(settings, resourceKey,
                context .. ".PanelSettings[" .. resourceKey .. "]")
            for key, value in pairs(bar) do panel[key] = value end
            if offsetX ~= nil or offsetY ~= nil then
                local layout = EnsureNormalLayout(panel, context .. ".PanelSettings[" .. resourceKey .. "]")
                if offsetX ~= nil then layout.offsetX = offsetX end
                if offsetY ~= nil then layout.offsetY = offsetY end
            end
        end
    end

    ValidatePanelSettings(settings, context .. ".PanelSettings", prepareDefaults)
    return settings
end

local function HasFCOGroupReferences(value, keys, visited)
    if type(value) ~= "table" then return false end
    visited = visited or {}
    if visited[value] then return false end
    visited[value] = true
    for key, child in pairs(value) do
        if type(key) == "string" then
            if keys[key] or keys[key:gsub("^ic:", "")] then return true end
        end
        if type(child) == "string" and (keys[child] or keys[child:gsub("^ic:", "")]) then return true end
        if HasFCOGroupReferences(child, keys, visited) then return true end
    end
    return false
end

local function HasFCOProfileData(profile, keys, context)
    assert(type(profile) == "table", context .. " must be a table")
    if profile.fcoTestGroupsCreated == true then return true end
    if profile.trackedRules ~= nil then
        assert(type(profile.trackedRules) == "table", context .. ".trackedRules must be a table")
        for key in pairs(profile.trackedRules) do
            if keys[key] then return true end
        end
    end
    return HasFCOGroupReferences(profile.autoCategoryOrder, keys)
end

local function ValidateFCOProfileData(profile, keys, context, integrationState)
    if profile.version ~= nil and profile.version >= 15 then return end
    local created = profile.fcoTestGroupsCreated == true
    local hasReferences = HasFCOProfileData(profile, keys, context)
    assert(created or not hasReferences,
        context .. " contains FCO test-group data while fcoTestGroupsCreated is false")
    if integrationState == "off" then
        assert(not created and not hasReferences,
            context .. " contains FCO test-group data while FCO integration is off")
    end
end

function this.PrepareSavedVariables()
    ValidateBuiltInVirtualNameCollisions()
    local fcoGroupKeys = {}
    for _, group in ipairs(this.FCOItemSaver.GetGroups()) do fcoGroupKeys[group.key] = true end
    local saved = _G[this.SettingsName]
    if saved == nil then return end
    assert(type(saved) == "table", this.SettingsName .. " must be a table; initialization stopped")
    if saved.Default == nil then return end
    assert(type(saved.Default) == "table", this.SettingsName .. ".Default must be a table; initialization stopped")

    local profiles = {}
    for accountName, account in pairs(saved.Default) do
        local accountPath = this.SettingsName .. ".Default[" .. tostring(accountName) .. "]"
        assert(type(account) == "table", accountPath .. " must be a table; initialization stopped")
        local accountProfile = account["$AccountWide"]
        assert(accountProfile == nil or type(accountProfile) == "table",
            accountPath .. ".$AccountWide must be a table; initialization stopped")
        local accountFCOState = accountProfile and accountProfile.fcoIntegrationState or "off"
        assert(accountFCOState == "off" or accountFCOState == "enabled" or accountFCOState == "suspended",
            accountPath .. ".$AccountWide.fcoIntegrationState must be off, enabled or suspended")
        for profileName, profile in pairs(account) do
            local context = accountPath .. "[" .. tostring(profileName) .. "]"
            assert(type(profile) == "table", context .. " must be a table; initialization stopped")
            ValidateItemTransferPanelState(profile, context)
            if profileName == "$AccountWide" then
                assert(profile.itemTransfersPanelOpen == nil,
                    context .. ".itemTransfersPanelOpen is character-owned")
                assert(profile.itemTransfersPanelPositions == nil,
                    context .. ".itemTransfersPanelPositions is character-owned")
                assert(profile.guildBankPartialWithdrawEnabled == nil
                    or type(profile.guildBankPartialWithdrawEnabled) == "boolean",
                    context .. ".guildBankPartialWithdrawEnabled must be boolean")
                assert(profile.diagnosticLoggingEnabled == nil
                    or type(profile.diagnosticLoggingEnabled) == "boolean",
                    context .. ".diagnosticLoggingEnabled must be boolean")
                assert(profile.hideAllPanels == nil or type(profile.hideAllPanels) == "boolean",
                    context .. ".hideAllPanels must be boolean")
                assert(profile.fcoIntegrationState == nil or profile.fcoIntegrationState == "off"
                    or profile.fcoIntegrationState == "enabled" or profile.fcoIntegrationState == "suspended",
                    context .. ".fcoIntegrationState must be off, enabled or suspended")
                this.TamrielTradeCentre.PrepareSettings(profile.ttcIntegration, context .. ".ttcIntegration")
            else
                assert(profile.hideAllPanels == nil,
                    context .. ".hideAllPanels is account-wide and cannot appear in a character profile")
                assert(profile.fcoIntegrationState == nil,
                    context .. ".fcoIntegrationState is account-wide and cannot appear in a character profile")
                assert(profile.ttcIntegration == nil,
                    context .. ".ttcIntegration is account-wide and cannot appear in a character profile")
            end
            assert(profile.fcoTestGroupsCreated == nil or type(profile.fcoTestGroupsCreated) == "boolean",
                context .. ".fcoTestGroupsCreated must be boolean")
            local version = profile.version
            assert(type(version) == "number" and version >= 1 and version < math.huge and version % 1 == 0,
                context .. ".version must be a positive integer; saved data was not changed")
            assert(version <= this.SettingsVersion,
                string.format("[InventoryCompanion] %s uses saved-variable version %s, but this addon supports version %s. "
                    .. "Initialization stopped without changing saved data. Install a compatible newer addon or restore a compatible backup.",
                    context, tostring(version), tostring(this.SettingsVersion)))
            assert(this.SettingsVersion == 17
                and (version == this.SettingsVersion or version == 16 or version == 15 or version == 14 or version <= 11),
                context .. " has no supported migration from version " .. tostring(version)
                    .. " to version " .. tostring(this.SettingsVersion))
            local fcoState = accountFCOState
            ValidateFCOProfileData(profile, fcoGroupKeys, context, fcoState)
            local initialized = profile.itemListInitialized
            if initialized == nil then
                initialized = profile.trackedRules ~= nil and next(profile.trackedRules) ~= nil
                    or profile.trackedItems ~= nil and next(profile.trackedItems) ~= nil
                    or profile.autoCategorySetupComplete ~= nil or profile.autoCategoryIntegrationEnabled ~= nil
                    or profileName ~= "$AccountWide" and profile.useCharacterItemList == true
                if profileName == "$AccountWide" then
                    for key, character in pairs(account) do
                        if key ~= "$AccountWide" and type(character) == "table"
                            and character.useCharacterItemList ~= true then initialized = true end
                    end
                end
            end
            if version < 11 then
                assert(profile.PanelSettings == nil,
                    context .. ".PanelSettings collides with this older saved-data version")
            else
                for _, field in ipairs(legacyPanelFields) do
                    assert(profile[field] == nil,
                        context .. "." .. field .. " is not supported in schema 11")
                end
            end
            table.insert(profiles, { data = profile, context = context, initialized = initialized,
                account = account, name = profileName, fcoState = accountFCOState })
        end
    end

    local requiresSchema17Migration = false
    for _, entry in ipairs(profiles) do
        if entry.data.version < 17 then requiresSchema17Migration = true; break end
    end
    for ruleName in pairs(this.preLoadedRulesets) do GetBaseline(ruleName) end
    local migrations = {}
    for _, entry in ipairs(profiles) do
        local profile, context = entry.data, entry.context
        if profile.trackedRules ~= nil then
            ValidateSavedRules(profile.trackedRules, context .. ".trackedRules", profile.version >= 17, profile.version)
        end
        ValidateAutoCategoryBoundary(profile, context)
        ValidateFCOProfileData(profile, fcoGroupKeys, context, entry.fcoState)
        if profile.debug ~= nil then ValidateAutoCategoryDebug(profile.debug, context .. ".debug") end
        if profile.trackedItems ~= nil then
            CheckTrackedItems(profile.trackedItems, context .. ".trackedItems")
        end
        assert(profile.useCharacterItemList == nil or type(profile.useCharacterItemList) == "boolean",
            context .. ".useCharacterItemList must be boolean")
        if profile.version == 1 then
            local rules = {}
            if profile.trackedRules ~= nil then
                for ruleName, rule in pairs(profile.trackedRules) do
                    local copy = CopyValues(rule)
                    copy.display = CopyOptionalValues(rule.display)
                    rules[ruleName] = copy
                    NormalizeRule(rules, ruleName)
                end
            end
            table.insert(migrations, { profile = profile, rules = rules, initialized = entry.initialized })
        else
            table.insert(migrations, { profile = profile, initialized = entry.initialized })
        end
        local migration = migrations[#migrations]
        if not invalidAutoCategoryProfiles[profile] then
            migration.order = NormalizeAutoCategoryOrder(profile.autoCategoryOrder)
            if profile.version == 5 and profile.autoCategorySetupComplete == nil then
                for _, rule in pairs(profile.trackedRules or {}) do
                    if rule.autoCategoryEnabled ~= nil then migration.setupComplete = true end
                end
                for _, orders in pairs(migration.order.contexts) do
                    for _, mode in ipairs({ "display", "matching" }) do
                        for _, reference in ipairs(orders[mode]) do
                            if reference:sub(1, 3) == "ic:" then migration.setupComplete = true end
                        end
                    end
                end
            end
            if profile.version < 9 then
                migration.order = MigrateContextInclusion(profile, migration.order)
            end
        end
    end

    local candidates = {}
    local migrationCurrencyTypes
    if requiresSchema17Migration then migrationCurrencyTypes = this.GetDiscoverableCurrencyTypes() end
    for index, entry in ipairs(profiles) do
        local migration, candidate = migrations[index], CopyValues(entry.data)
        if migration.rules then candidate.trackedRules = migration.rules end
        if migration.order then candidate.autoCategoryOrder = migration.order end
        if migration.setupComplete then candidate.autoCategorySetupComplete = true end
        candidate.fcoTestGroupsCreated = entry.data.fcoTestGroupsCreated == true
        if entry.name == "$AccountWide" then
            candidate.hideAllPanels = entry.data.hideAllPanels == true
            candidate.diagnosticLoggingEnabled = entry.data.diagnosticLoggingEnabled
            if candidate.diagnosticLoggingEnabled == nil then
                candidate.diagnosticLoggingEnabled = this.defaultsAccount.diagnosticLoggingEnabled
            end
            candidate.fcoIntegrationState = entry.data.fcoIntegrationState or "off"
            candidate.ttcIntegration = this.TamrielTradeCentre.PrepareSettings(
                entry.data.ttcIntegration, entry.context .. ".ttcIntegration")
        end
        candidates[entry.data] = candidate
        migration.candidate = candidate
    end
    local function PrepareProfileCandidate(index, entry, sourceCandidate, initializedOverride)
        local migration, candidate = migrations[index], migrations[index].candidate
        local initialized = entry.name == "$AccountWide" or entry.initialized == true
        if initializedOverride ~= nil then initialized = initializedOverride end
        if entry.data.version < 11 then
            local shouldPrepareDefaults = entry.name == "$AccountWide" or initialized
            local inheritedPanelSettings = sourceCandidate and sourceCandidate.PanelSettings
            local hasLegacySettings = HasLegacyPanelSettings(entry.data)
            if shouldPrepareDefaults or inheritedPanelSettings ~= nil or hasLegacySettings then
                candidate.PanelSettings = BuildMigratedPanelSettings(entry.data, inheritedPanelSettings,
                    entry.context, shouldPrepareDefaults)
            else
                candidate.PanelSettings = nil
            end
            for _, field in ipairs(legacyPanelFields) do candidate[field] = nil end
            migration.removeLegacyPanelFields = true
        elseif candidate.PanelSettings ~= nil then
            candidate.PanelSettings = CopySavedValue(candidate.PanelSettings)
        end

        if initialized then
            PrepareProfilePreferences(candidate, sourceCandidate)
            if candidate.trackedItems == nil then candidate.trackedItems = {} end
            if candidate.trackedRules == nil then candidate.trackedRules = {} end
        else
            ValidateOptionalProfilePreferences(candidate, entry.context)
            candidate.trackedItems, candidate.trackedRules = nil, nil
            candidate.autoCategoryOrder, candidate.autoCategorySetupComplete = nil, nil
        end
        if candidate.fcoTestGroupsCreated == nil then candidate.fcoTestGroupsCreated = false end
        ValidateFCOProfileData(candidate, fcoGroupKeys, entry.context,
            entry.name == "$AccountWide" and (candidate.fcoIntegrationState or "off") or entry.fcoState)
        if entry.name ~= "$AccountWide" then
            candidate.itemListInitialized = initialized
            candidate.useCharacterItemList = candidate.useCharacterItemList == true
            candidate.autoCategoryIntegrationEnabled = nil
        else
            candidate.itemListInitialized = true
        end
        migration.initialized = candidate.itemListInitialized
    end
    for index, entry in ipairs(profiles) do
        if entry.name == "$AccountWide" then
            PrepareProfileCandidate(index, entry, nil)
        end
    end
    for index, entry in ipairs(profiles) do
        if entry.name ~= "$AccountWide" then
            local initialized = entry.initialized == true
                and not (entry.data.version < 10 and entry.data.useCharacterItemList ~= true)
            if entry.data.version == 14 and entry.data.fcoTestGroupsCreated == true then
                initialized = true
            end
            local sourceCandidate
            if entry.data.version < 10 and initialized then
                local account = entry.account["$AccountWide"]
                sourceCandidate = account and candidates[account]
            end
            PrepareProfileCandidate(index, entry, sourceCandidate, initialized)
        end
    end
    local function ConvertLegacyGroups(candidate, context)
        if candidate.fcoTestGroupsCreated ~= true then return end
        assert(type(candidate.trackedRules) == "table", context .. ".trackedRules must be a table")
        candidate.trackedRules = CopySavedValue(candidate.trackedRules)
        for _, group in ipairs(this.FCOItemSaver.GetGroups()) do
            local base = assert(this.preLoadedRulesets[group.key],
                "Missing FCO group baseline during migration: " .. group.key)
            local saved = candidate.trackedRules[group.key] or {}
            local converted = CopySavedValue(saved)
            converted.displayName = saved.displayName or base.displayName
            converted.patterns = saved.patterns and CopySavedValue(saved.patterns) or GetPatternList(base, saved)
            converted.addedPatterns, converted.removedPatterns = nil, nil
            converted.display = CopySavedValue(base.display)
            if saved.display then
                for key, value in pairs(saved.display) do converted.display[key] = value end
            end
            converted.markerConditions = { include = { group.legacyMarkerId }, exclude = {} }
            candidate.trackedRules[group.key] = converted
        end
    end
    for index, entry in ipairs(profiles) do
        local migration, candidate = migrations[index], migrations[index].candidate
        if entry.data.version == 14 and migration.initialized then
            ConvertLegacyGroups(candidate, entry.context)
        end
        if migration.initialized then
            PromoteBuiltInNameCollisions(candidate, entry.context)
        end
        if candidate.trackedRules ~= nil then
            candidate.trackedRules = CopySavedValue(candidate.trackedRules)
            for _, saved in pairs(candidate.trackedRules) do
                if saved.display and saved.display.group ~= nil then
                    saved.display.displayMode = saved.display.group and "grouped" or "ungrouped"
                    saved.display.group = nil
                end
            end
            ValidateSavedRules(candidate.trackedRules, entry.context .. ".trackedRules", true)
        end
        if entry.data.version < 17
            and candidate.PanelSettings and candidate.PanelSettings.Currency then
            MigrateSummaryOrder(candidate.PanelSettings.Currency, migrationCurrencyTypes,
                entry.context .. ".PanelSettings.Currency")
        end
        if candidate.PanelSettings and candidate.PanelSettings.Currency
            and candidate.PanelSettings.Currency.summaryOrder == nil then
            candidate.PanelSettings.Currency.summaryOrder = {}
        end
        RemoveUnknownSummaryGroups(candidate, entry.context)
        ValidateSummaryProfile(candidate, entry.context)
    end

    -- Publish only after every profile has passed validation and conversion.
    for _, migration in ipairs(migrations) do
        if migration.rules ~= nil then migration.profile.trackedRules = migration.rules end
        if not invalidAutoCategoryProfiles[migration.profile] then
            migration.profile.autoCategoryOrder = migration.order
            if migration.setupComplete then migration.profile.autoCategorySetupComplete = true end
        end
        migration.profile.accountWideListBackup = nil
        for _, key in ipairs(preferenceFields) do migration.profile[key] = migration.candidate[key] end
        for _, key in ipairs({ "trackedItems", "trackedRules", "autoCategoryOrder",
            "autoCategorySetupComplete", "autoCategoryIntegrationEnabled", "useCharacterItemList",
            "fcoTestGroupsCreated", "diagnosticLoggingEnabled", "fcoIntegrationState", "hideAllPanels",
            "ttcIntegration" }) do
            migration.profile[key] = migration.candidate[key]
        end
        if migration.removeLegacyPanelFields then
            for _, key in ipairs(legacyPanelFields) do migration.profile[key] = nil end
        end
        migration.profile.version = this.SettingsVersion
        migration.profile.itemListInitialized = migration.initialized
    end
    for _, group in ipairs(this.FCOItemSaver.GetGroups()) do
        local baseline = this.preLoadedRulesets[group.key]
        if baseline and baseline.isFCOGroup then this.preLoadedRulesets[group.key] = nil end
    end
    this.InvalidateRuleCache()
end

function this.ValidateAutoCategoryRecoveryData()
    assert(type(this.character.useCharacterItemList) == "boolean",
        "Character.useCharacterItemList must be boolean")
    for _, entry in ipairs({ { this.accountWide, "Account-wide" }, { this.character, "Character" } }) do
        if entry[1] == this.accountWide or entry[1].itemListInitialized ~= false then
        ValidateSavedRules(entry[1].trackedRules, entry[2] .. ".trackedRules")
        ValidateAutoCategoryProfile(entry[1], entry[2])
        end
    end
    for _, profile in ipairs({ this.accountWide, this.character }) do
        invalidAutoCategoryProfiles[profile] = nil
        validatedAutoCategoryProfiles[profile] = profile.trackedRules
    end
    this.InvalidateRuleCache()
end

function this.ValidateDebugSettings()
    local threshold = this.accountWide.autoCategoryTimingThresholdMs
    if threshold == nil then threshold = this.defaultsAccount.autoCategoryTimingThresholdMs end
    assert(type(threshold) == "number" and threshold == threshold and threshold >= 50 and threshold <= 5000
        and threshold == math.floor(threshold), "Saved autoCategoryTimingThresholdMs must be an integer from 50 to 5000")
    this.accountWide.autoCategoryTimingThresholdMs = threshold
    if this.accountWide.debug == nil then this.accountWide.debug = {} end
    assert(type(this.accountWide.debug) == "table", "Saved debug data must be a table")
    for key in pairs(this.accountWide.debug) do
        assert(key == "autoCategoryRemovedLines", "Saved debug data has an unknown field: " .. tostring(key))
    end
    if this.accountWide.debug.autoCategoryRemovedLines == nil then
        this.accountWide.debug.autoCategoryRemovedLines = {}
    end
    assert(type(this.accountWide.debug.autoCategoryRemovedLines) == "table",
        "Saved AutoCategory removed-line log must be a table")
end

function this.ValidateGuildBankPartialWithdrawSetting()
    local enabled = this.accountWide.guildBankPartialWithdrawEnabled
    if enabled == nil then enabled = this.defaultsAccount.guildBankPartialWithdrawEnabled end
    assert(type(enabled) == "boolean", "Saved guildBankPartialWithdrawEnabled must be a boolean")
    this.accountWide.guildBankPartialWithdrawEnabled = enabled
end

function this.ValidateDiagnosticLoggingSetting()
    local enabled = this.accountWide.diagnosticLoggingEnabled
    if enabled == nil then enabled = this.defaultsAccount.diagnosticLoggingEnabled end
    assert(type(enabled) == "boolean", "Saved diagnosticLoggingEnabled must be a boolean")
    this.accountWide.diagnosticLoggingEnabled = enabled
end
