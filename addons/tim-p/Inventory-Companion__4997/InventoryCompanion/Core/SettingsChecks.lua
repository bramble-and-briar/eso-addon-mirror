-- Core/SettingsChecks.lua
-- What valid saved settings look like, and how a group is stored compared with its defaults.
local this = InventoryCompanion

local customDisplayDefaults = {
    show = true, notify = false, bank = false, group = true, isExpanded = true, isHidden = false,
}
local displayModes = { grouped = true, ungrouped = true, headingOnly = true }
local extendedDisplayFlags = { showBackpack = true, showBank = true, notifyChat = true, notifyHud = true }
local autoCategoryContexts = {
    backpack = true,
    bank = true,
    guild_bank = true,
    house_bank = true,
    crafting_station = true,
    craft_bag = true,
    furniture_vault = true,
}
local autoCategoryRuleFields = {
    autoCategoryEnabled = true,
}
local autoCategoryOrderFields = { contexts = true }
local autoCategoryOrderModes = { display = true, matching = true, hidden = true, displayPositions = true }
local autoCategoryReferenceNamespaces = { ic = true, ac = true }
local invalidAutoCategoryProfiles = setmetatable({}, { __mode = "k" })
-- profile -> trackedRules table it was validated with; the AutoCategory matcher reads rules per item, so
-- boundary validation must not rerun on every read.
local validatedAutoCategoryProfiles = setmetatable({}, { __mode = "k" })

function this.ResolveItemDisplay(display)
    local resolved = {}
    for key, value in pairs(display) do resolved[key] = value end
    if resolved.showBackpack == nil then resolved.showBackpack = display.show ~= false end
    if resolved.showBank == nil then resolved.showBank = display.show ~= false and display.bank == true end
    if resolved.notifyChat == nil then resolved.notifyChat = display.notify == true end
    if resolved.notifyHud == nil then resolved.notifyHud = display.notify == true end
    resolved.show = resolved.showBackpack or resolved.showBank
    resolved.notify = resolved.notifyChat or resolved.notifyHud
    return resolved
end

local function CheckDisplay(display, context, rule)
    assert(type(display) == "table", context .. " must be a table")
    if rule and display.displayMode ~= nil then
        assert(displayModes[display.displayMode],
            context .. ".displayMode must be grouped, ungrouped, or headingOnly")
        assert(display.group == nil, context .. " cannot combine group and displayMode")
    end
    for key, value in pairs(display) do
        if rule then
            assert(customDisplayDefaults[key] ~= nil or extendedDisplayFlags[key]
                or key == "displayMode",
                context .. " has an unknown flag: " .. tostring(key))
        end
        if customDisplayDefaults[key] ~= nil or extendedDisplayFlags[key] then
            assert(type(value) == "boolean", context .. "." .. key .. " must be boolean")
        end
    end
end

local function CheckTrackedItems(items, context)
    assert(type(items) == "table", context .. " must be a table")
    for key, item in pairs(items) do
        local path = context .. "[" .. tostring(key) .. "]"
        assert(type(item) == "table", path .. " must be a table")
        if item.display ~= nil then CheckDisplay(item.display, path .. ".display", false) end
        assert(item.mode == nil or item.mode == 1 or item.mode == 2 or item.mode == 3,
            path .. ".mode must be 1, 2, or 3")
    end
end

local function GetExtendedDefault(defaults, display, flag)
    local legacy = {}
    for key, value in pairs(defaults) do legacy[key] = value end
    if display ~= nil then
        for key, value in pairs(display) do
            if not extendedDisplayFlags[key] then legacy[key] = value end
        end
    end
    return this.ResolveItemDisplay(legacy)[flag]
end
local validatedSavedRules = setmetatable({}, { __mode = "k" })

local function CheckPatternList(patterns, context)
    assert(type(patterns) == "table", context .. " must be a dense array of strings")
    local count = 0
    for key, pattern in pairs(patterns) do
        assert(type(key) == "number" and key >= 1 and key % 1 == 0,
            context .. " must contain only positive integer indices")
        assert(type(pattern) == "string", context .. "[" .. tostring(key) .. "] must be a string")
        count = count + 1
    end
    for index = 1, count do
        assert(rawget(patterns, index) ~= nil, context .. " must not contain holes")
    end
end

local function CheckMarkerConditions(conditions, context)
    assert(type(conditions) == "table", context .. " must be a table")
    for key in pairs(conditions) do
        assert(key == "include" or key == "exclude", context .. " has an unknown field: " .. tostring(key))
    end
    for _, kind in ipairs({ "include", "exclude" }) do
        local list = conditions[kind]
        assert(type(list) == "table", context .. "." .. kind .. " must be a dense array")
        local count, seen = 0, {}
        for index, markerId in pairs(list) do
            assert(type(index) == "number" and index >= 1 and index < math.huge and index % 1 == 0,
                context .. "." .. kind .. " has an invalid index")
            assert(type(markerId) == "number" and markerId >= 1 and markerId < math.huge and markerId % 1 == 0,
                context .. "." .. kind .. " has an invalid marker ID")
            assert(not seen[markerId], context .. "." .. kind .. " repeats marker " .. markerId)
            seen[markerId] = true
            count = count + 1
        end
        for index = 1, count do
            assert(rawget(list, index) ~= nil, context .. "." .. kind .. " must not contain holes")
        end
    end
    assert(#conditions.include + #conditions.exclude > 0, context .. " must contain a marker")
end

local function CheckAutoCategoryOrder(order, context, trackedRules)
    assert(type(order) == "table", context .. " must be a table")
    for key in pairs(order) do
        assert(autoCategoryOrderFields[key], context .. " has an unknown field: " .. tostring(key))
    end
    assert(type(order.contexts) == "table", context .. ".contexts must be a table")
    for contextKey, contextOrder in pairs(order.contexts) do
        local path = context .. ".contexts[" .. tostring(contextKey) .. "]"
        assert(autoCategoryContexts[contextKey], path .. " has an unknown context")
        assert(type(contextOrder) == "table", path .. " must be a table")
        for key in pairs(contextOrder) do
            assert(autoCategoryOrderModes[key], path .. " has an unknown order: " .. tostring(key))
        end
        for _, field in ipairs({ "hidden", "displayPositions" }) do
            local values = contextOrder[field]
            assert(values == nil or type(values) == "table", path .. "." .. field .. " must be a table")
            for reference, value in pairs(values or {}) do
                assert(type(reference) == "string" and reference:match("^..:.+$"),
                    path .. "." .. field .. " has an invalid reference")
                local namespace, identity = reference:match("^([^:]+):(.*)$")
                assert(autoCategoryReferenceNamespaces[namespace], path .. "." .. field .. " has an unsupported reference")
                if field == "hidden" then
                    assert(type(value) == "boolean" and not (namespace == "ic" and identity == "__ic_other"),
                        path .. ".hidden must map ordinary references to booleans")
                    assert(namespace ~= "ic" or identity ~= "miscellaneous"
                        and (this.preLoadedRulesets[identity] ~= nil or trackedRules ~= nil and trackedRules[identity] ~= nil),
                        path .. ".hidden references an unknown IC group: " .. identity)
                else
                    assert(type(value) == "number" and value >= 1 and value < math.huge and value % 1 == 0,
                        path .. ".displayPositions must contain positive integer positions")
                    assert(namespace ~= "ic" or identity ~= "miscellaneous"
                        and (this.preLoadedRulesets[identity] ~= nil or trackedRules ~= nil and trackedRules[identity] ~= nil),
                        path .. ".displayPositions references an unknown IC group: " .. identity)
                end
            end
        end
        for _, mode in ipairs({ "display", "matching" }) do
            local references = contextOrder[mode]
            assert(type(references) == "table", path .. "." .. mode .. " must be a dense list")
            local count, seen = 0, {}
            for index, reference in pairs(references) do
                assert(type(index) == "number" and index >= 1 and index % 1 == 0,
                    path .. "." .. mode .. " must contain only positive integer indices")
                assert(type(reference) == "string", path .. "." .. mode .. "[" .. tostring(index) .. "] must be a string")
                local namespace, identity = reference:match("^([^:]+):(.*)$")
                assert(namespace and autoCategoryReferenceNamespaces[namespace] and identity ~= "",
                    path .. "." .. mode .. "[" .. tostring(index) .. "] has an unsupported reference")
                if namespace == "ic" then
                    assert(identity == "__ic_other" and mode == "display"
                        or identity ~= "miscellaneous" and identity ~= "__ic_other"
                        and (this.preLoadedRulesets[identity] ~= nil
                            or trackedRules ~= nil and trackedRules[identity] ~= nil),
                        path .. "." .. mode .. "[" .. tostring(index) .. "] references an unknown IC group: " .. identity)
                end
                assert(not seen[reference], path .. "." .. mode .. " contains a duplicate reference: " .. reference)
                seen[reference] = true
                count = count + 1
            end
            for index = 1, count do
                assert(rawget(references, index) ~= nil, path .. "." .. mode .. " must not contain holes")
            end
        end
    end
end

local function HasLegacyAutoCategoryOrdering(profile)
    if profile.autoCategoryInitialized ~= nil or profile.autoCategoryOrder ~= nil then return true end
    for _, rule in pairs(profile.trackedRules or {}) do
        if rule.autoCategoryAnchor ~= nil or rule.autoCategoryRank ~= nil
            or rule.autoCategoryOverrides ~= nil or rule.autoCategoryEnabled == true then
            return true
        end
    end
    return false
end

local function NewAutoCategoryOrder()
    local order = { contexts = {} }
    for contextKey in pairs(autoCategoryContexts) do
        order.contexts[contextKey] = { display = {}, matching = {}, hidden = {}, displayPositions = {} }
    end
    return order
end

local function NormalizeAutoCategoryOrder(order)
    if order == nil then return NewAutoCategoryOrder() end
    assert(type(order) == "table" and type(order.contexts) == "table",
        "AutoCategory order must contain a contexts table")
    local function CopyList(values)
        if values == nil then return {} end
        assert(type(values) == "table", "AutoCategory order sequence must be a table")
        local copy = {}
        for key, value in pairs(values) do copy[key] = value end
        return copy
    end
    local normalized = { contexts = {} }
    for contextKey, contextOrder in pairs(order.contexts) do
        assert(autoCategoryContexts[contextKey], "AutoCategory order has an unknown context: " .. tostring(contextKey))
        assert(type(contextOrder) == "table", "AutoCategory context order must be a table")
        normalized.contexts[contextKey] = {
            display = CopyList(contextOrder.display),
            matching = CopyList(contextOrder.matching),
            hidden = CopyList(contextOrder.hidden),
            displayPositions = CopyList(contextOrder.displayPositions),
        }
    end
    for contextKey in pairs(autoCategoryContexts) do
        if normalized.contexts[contextKey] == nil then
            normalized.contexts[contextKey] = { display = {}, matching = {}, hidden = {}, displayPositions = {} }
        end
    end
    return normalized
end

local function ValidateCoordinate(value, context, allowNegative)
    assert(type(value) == "number" and value == value and math.abs(value) < math.huge,
        context .. " must be finite")
    if not allowNegative then assert(value >= 0, context .. " must be nonnegative") end
end

local function ValidateItemTransferPanelState(profile, context)
    local state = profile.itemTransfersPanelOpen
    if state ~= nil then
        assert(type(state) == "table", context .. ".itemTransfersPanelOpen must be a table")
        for key, value in pairs(state) do
            assert(key == "bank" or key == "houseBank",
                context .. ".itemTransfersPanelOpen has an unknown context: " .. tostring(key))
            assert(type(value) == "boolean", context .. ".itemTransfersPanelOpen." .. key .. " must be boolean")
        end
    end
    local positions = profile.itemTransfersPanelPositions
    if positions == nil then return end
    assert(type(positions) == "table", context .. ".itemTransfersPanelPositions must be a table")
    for key, position in pairs(positions) do
        assert(key == "bank" or key == "houseBank",
            context .. ".itemTransfersPanelPositions has an unknown context: " .. tostring(key))
        local path = context .. ".itemTransfersPanelPositions." .. key
        assert(type(position) == "table", path .. " must be a table")
        for field in pairs(position) do
            assert(field == "offsetX" or field == "offsetY", path .. " has an unknown field: " .. tostring(field))
        end
        ValidateCoordinate(position.offsetX, path .. ".offsetX", true)
        ValidateCoordinate(position.offsetY, path .. ".offsetY", true)
    end
end

local function ValidateGroupPresentation(saved, context)
    assert(saved.iconAutomatic == nil or type(saved.iconAutomatic) == "boolean",
        context .. ".iconAutomatic must be boolean")
    if saved.icon ~= nil then
        assert(type(saved.icon) == "string" and saved.icon:lower():match(".+%.dds$")
            and not saved.icon:find("[%z\1-\31|]"),
            context .. ".icon must be a usable DDS texture path")
    end
    if saved.iconColor ~= nil then
        assert(type(saved.iconColor) == "table", context .. ".iconColor must be an RGBA array")
        for key in pairs(saved.iconColor) do
            assert(type(key) == "number" and key >= 1 and key <= 4 and key % 1 == 0,
                context .. ".iconColor must contain exactly four components")
        end
        for index = 1, 4 do
            local component = saved.iconColor[index]
            assert(type(component) == "number" and component == component and component >= 0 and component <= 1,
                context .. ".iconColor must contain four components between 0 and 1")
        end
    end
    if saved.summary ~= nil then
        assert(type(saved.summary) == "table", context .. ".summary must be a table")
        for key in pairs(saved.summary) do
            assert(key == "show", context .. ".summary has an unknown field: " .. tostring(key))
        end
        local show = saved.summary.show
        assert(show == "bag" or show == "bank" or show == "both",
            context .. ".summary.show must be bag, bank, or both")
    end
end

local function ValidateSavedRules(rules, context, requireDisplayMode, sourceVersion)
    assert(type(rules) == "table", context .. " must be a table; saved data was not changed")
    for ruleName, saved in pairs(rules) do
        assert(type(ruleName) == "string" and ruleName ~= "", context .. " has an invalid rule key")
        local path = context .. "[" .. ruleName .. "]"
        assert(type(saved) == "table", path .. " must be a table")
        ValidateGroupPresentation(saved, path)
        assert(saved.transferEnabled == nil or type(saved.transferEnabled) == "boolean",
            path .. ".transferEnabled must be boolean")
        local base = this.preLoadedRulesets[ruleName]
        assert(saved.transferEnabled == nil or ruleName ~= "miscellaneous" and not (base and base.isVirtual),
            path .. ".transferEnabled requires a normal group")
        if saved.deletedBuiltIn ~= nil then
            assert(saved.deletedBuiltIn == true and this.preLoadedRulesets[ruleName] ~= nil
                and this.preLoadedRulesets[ruleName].isVirtual ~= true,
                path .. ".deletedBuiltIn must identify a non-virtual built-in")
            for field in pairs(saved) do
                assert(field == "deletedBuiltIn", path .. " cannot combine deletion with rule fields")
            end
        end
        assert(saved.displayName == nil or type(saved.displayName) == "string",
            path .. ".displayName must be a string")
        for _, field in ipairs({ "patterns", "addedPatterns", "removedPatterns" }) do
            if saved[field] ~= nil then CheckPatternList(saved[field], path .. "." .. field) end
        end
        if saved.markerConditions ~= nil then
            assert(ruleName ~= "miscellaneous", path .. " cannot have marker conditions")
            CheckMarkerConditions(saved.markerConditions, path .. ".markerConditions")
        end
        if saved.itemFilters ~= nil then
            assert(ruleName ~= "miscellaneous", path .. " cannot have item filters")
            this.ItemFilters.Validate(saved.itemFilters, path .. ".itemFilters")
        end
        if saved.display ~= nil then
            assert(type(saved.display) == "table", path .. ".display must be a table")
            CheckDisplay(saved.display, path .. ".display", true)
            if requireDisplayMode then
                assert(saved.display.group == nil, path .. ".display.group is obsolete in schema 17")
            end
            if sourceVersion and sourceVersion < 17 then
                assert(saved.display.displayMode == nil, path .. ".display.displayMode requires schema 17")
            end
        end
    end
end

local function ValidateAutoCategoryProfile(profile, context)
    assert(profile.itemListInitialized == nil or type(profile.itemListInitialized) == "boolean",
        context .. ".itemListInitialized must be boolean")
    if profile.version == 4 then
        assert(not HasLegacyAutoCategoryOrdering(profile),
            context .. " contains schema-4 AutoCategory ordering data that schema 5 cannot migrate safely. "
                .. "Restore a compatible saved-variable backup and rebuild AutoCategory integration.")
    end
    for ruleName, saved in pairs(profile.trackedRules or {}) do
        local path = context .. ".trackedRules[" .. ruleName .. "]"
        assert(saved.autoCategoryEnabled == nil or type(saved.autoCategoryEnabled) == "boolean",
            path .. ".autoCategoryEnabled must be boolean")
        assert(saved.autoCategoryAnchor == nil and saved.autoCategoryRank == nil
            and saved.autoCategoryOverrides == nil,
            path .. " contains obsolete rank-based AutoCategory ordering data")
        for field in pairs(autoCategoryRuleFields) do
            assert(saved[field] == nil or ruleName ~= "miscellaneous",
                path .. " cannot participate in AutoCategory integration")
        end
    end
    assert(profile.autoCategoryIntegrationEnabled == nil or type(profile.autoCategoryIntegrationEnabled) == "boolean",
        context .. ".autoCategoryIntegrationEnabled must be boolean")
    assert(profile.autoCategorySetupComplete == nil or type(profile.autoCategorySetupComplete) == "boolean",
        context .. ".autoCategorySetupComplete must be boolean")
    assert(profile.autoCategoryInitialized == nil,
        context .. ".autoCategoryInitialized is obsolete in schema 5")
    if profile.autoCategoryOrder ~= nil then
        CheckAutoCategoryOrder(profile.autoCategoryOrder, context .. ".autoCategoryOrder", profile.trackedRules)
    end
end

local function ValidateAutoCategoryBoundary(profile, context)
    if invalidAutoCategoryProfiles[profile] then return false end
    local ok, failure = pcall(ValidateAutoCategoryProfile, profile, context)
    if not ok then
        invalidAutoCategoryProfiles[profile] = true
        this.AutoCategoryIntegration.Fail(failure)
    end
    return ok
end

local function LoadSavedRules(profile, context, initializeMissing)
    assert(type(profile) == "table", "Required profile is missing: " .. context)
    local rules = profile.trackedRules
    if rules == nil and initializeMissing then
        rules = {}
        profile.trackedRules = rules
    end
    if not validatedSavedRules[rules] then
        ValidateSavedRules(rules, context .. ".trackedRules")
        validatedSavedRules[rules] = true
    end
    if rules == nil or validatedAutoCategoryProfiles[profile] ~= rules then
        if ValidateAutoCategoryBoundary(profile, context) and rules ~= nil then
            validatedAutoCategoryProfiles[profile] = rules
        end
    end
    return rules
end

local function GetBaseline(ruleName)
    assert(type(ruleName) == "string" and ruleName ~= "", "Rule name must be a non-empty string")
    local base = this.preLoadedRulesets[ruleName]
    if base ~= nil then
        local context = "Built-in rule " .. ruleName
        assert(type(base) == "table", context .. " must be a table")
        assert(type(base.displayName) == "string", context .. ".displayName must be a string")
        CheckPatternList(base.patterns, context .. ".patterns")
        assert(type(base.display) == "table", context .. ".display must be a table")
        for flag in pairs(customDisplayDefaults) do
            assert(type(base.display[flag]) == "boolean", context .. ".display." .. flag .. " must be boolean")
        end
        CheckDisplay(base.display, context .. ".display", true)
    end
    return base
end

local function GetDisplayDefaults(base)
    if base ~= nil then return base.display end
    return customDisplayDefaults
end

local function GetDefaultName(ruleName, base)
    if base ~= nil then return base.displayName end
    return ruleName
end

local function PatternSet(patterns)
    CheckPatternList(patterns, "Rule patterns")
    local values = {}
    for _, pattern in ipairs(patterns) do
        values[pattern] = true
    end
    return values
end

local function SortedPatterns(values)
    local patterns = {}
    for pattern in pairs(values) do
        table.insert(patterns, pattern)
    end
    table.sort(patterns)
    return patterns
end

local function GetPatternList(base, saved)
    local values = {}
    if base ~= nil then values = PatternSet(base.patterns) end
    if saved.removedPatterns ~= nil then
        for _, pattern in ipairs(saved.removedPatterns) do values[pattern] = nil end
    end
    if saved.addedPatterns ~= nil then
        for _, pattern in ipairs(saved.addedPatterns) do values[pattern] = true end
    end
    return SortedPatterns(values)
end

local function ReconcilePatterns(base, saved, patterns)
    local defaults = {}
    if base ~= nil then defaults = PatternSet(base.patterns) end
    local edited = PatternSet(patterns)
    local added, removed = {}, {}
    for pattern in pairs(edited) do
        if not defaults[pattern] then added[pattern] = true end
    end
    for pattern in pairs(defaults) do
        if not edited[pattern] then removed[pattern] = true end
    end
    saved.addedPatterns = next(added) and SortedPatterns(added) or nil
    saved.removedPatterns = next(removed) and SortedPatterns(removed) or nil
    saved.patterns = nil
end

local function PruneRule(savedRules, ruleName)
    local saved = savedRules[ruleName]
    if saved.display ~= nil and not next(saved.display) then saved.display = nil end
    if this.preLoadedRulesets[ruleName] and not next(saved) then
        savedRules[ruleName] = nil
    end
end

local function NormalizeRule(savedRules, ruleName)
    local saved = savedRules[ruleName]
    local base = GetBaseline(ruleName)
    if saved.patterns ~= nil then
        ReconcilePatterns(base, saved, saved.patterns)
    end
    local defaultName = GetDefaultName(ruleName, base)
    if saved.displayName == defaultName then saved.displayName = nil end
    local defaults = GetDisplayDefaults(base)
    if saved.display ~= nil then
        for key in pairs(extendedDisplayFlags) do
            if saved.display[key] == GetExtendedDefault(defaults, saved.display, key) then
                saved.display[key] = nil
            end
        end
        for key, value in pairs(saved.display) do
            if value == defaults[key] then saved.display[key] = nil end
        end
    end
    PruneRule(savedRules, ruleName)
end

local function CopyValues(values)
    local copy = {}
    for key, value in pairs(values) do copy[key] = value end
    return copy
end

local function CopySavedValue(value, activeTables)
    local valueType = type(value)
    assert(valueType == "table" or valueType == "nil" or valueType == "boolean"
        or valueType == "number" or valueType == "string",
        "Saved list contains an unsupported value")
    if valueType ~= "table" then return value end
    activeTables = activeTables or {}
    assert(not activeTables[value], "Saved list contains a circular table")
    activeTables[value] = true
    local copy = {}
    for key, nestedValue in pairs(value) do
        assert(type(key) == "string" or type(key) == "number", "Saved list contains an unsupported key")
        copy[key] = CopySavedValue(nestedValue, activeTables)
    end
    activeTables[value] = nil
    return copy
end

this.CopySavedValue = CopySavedValue

local trackerSettingFields = {
    "showTrackedItemsPanel", "showEmptyTrackedItems", "wrapTrackedItemNames",
    "trackerGroupThreshold", "trackerMaxRows", "trackerTitleSize",
}
local currencySettingFields = { "showCurrencyPanel", "showEmptyCurrencies", "currencyGridColumns", "currencyPreferences", "capacityPreferences" }

local preferenceFields = {
    "PanelSettings", "progressBarAlertColors",
    "filterShow", "filterNotify", "filterCraftbag", "filterMute", "filterUntracked",
}
local preferenceDefaults = {
    PanelSettings = {},
    progressBarAlertColors = {},
    filterShow = true, filterNotify = true, filterCraftbag = false, filterMute = true, filterUntracked = false,
}
local knownSceneLayouts = {
    Layout_InventoryScene = true,
    Layout_BankScene = true,
    Layout_HouseBankScene = true,
    Layout_GuildBankScene = true,
    Layout_FurnitureVaultScene = true,
    Layout_MerchantScene = true,
    Layout_FenceScene = true,
    Layout_EditorScene = true,
    Layout_SettingsScene = true,
}
local knownPanelKeys = { Tracker = true, Currency = true, ["capacity:bag"] = true, ["capacity:bank"] = true }
local function IsResourcePanelKey(panelKey)
    return type(panelKey) == "string" and panelKey:match("^currency:%d+$") ~= nil
end

local function IsKnownPanelKey(panelKey)
    return knownPanelKeys[panelKey] == true or IsResourcePanelKey(panelKey)
end

local function ValidateResourcePreference(preference, context)
    assert(type(preference) == "table", context .. " must be a table")
    for _, key in ipairs({ "showCompact", "hidden", "showBar" }) do
        assert(preference[key] == nil or type(preference[key]) == "boolean",
            context .. "." .. key .. " must be boolean")
    end
    for _, key in ipairs({ "order", "offsetX", "offsetY", "warningThreshold", "dangerThreshold" }) do
        local value = preference[key]
        if value ~= nil then
            assert(type(value) == "number" and value == value and math.abs(value) < math.huge,
                context .. "." .. key .. " must be finite")
            if key == "order" then
                assert(value > 0 and value % 1 == 0, context .. ".order must be a positive integer")
            elseif key == "warningThreshold" or key == "dangerThreshold" then
                assert(value >= 0 and value <= 1, context .. "." .. key .. " must be between zero and one")
            else
                assert(value >= 0, context .. "." .. key .. " must be nonnegative")
            end
        end
    end
end

local function PrepareNotificationPreference(preference, context)
    assert(preference.notify == nil or type(preference.notify) == "boolean",
        context .. ".notify must be boolean")
    local chat, hud = preference.notifyChat, preference.notifyHud
    assert((chat == nil and hud == nil) or (type(chat) == "boolean" and type(hud) == "boolean"),
        context .. " notification destinations must both be absent or boolean")
    if chat == nil then
        preference.notifyChat = preference.notify == true
        preference.notifyHud = preference.notify == true
    end
end

local function ValidatePreferenceColor(color, context)
    assert(type(color) == "table", context .. " must be a color table")
    for _, channel in ipairs({ "r", "g", "b", "a" }) do
        local value = color[channel]
        assert(type(value) == "number" and value >= 0 and value <= 1,
            context .. "." .. channel .. " must be between zero and one")
    end
end

local function ValidatePanelLayout(panelKey, layoutKey, layout, context, prepareDefaults)
    assert(type(layout) == "table", context .. " must be a table")
    CopySavedValue(layout)
    if layoutKey == "Layout_NoScene" then
        local defaults
        if panelKey == "Tracker" then
            defaults = this.defaultsAccount.PanelSettings.Tracker.Layout_NoScene
        elseif panelKey == "Currency" then
            defaults = this.defaultsAccount.PanelSettings.Currency.Layout_NoScene
        end
        for _, axis in ipairs({ "offsetX", "offsetY" }) do
            if prepareDefaults and layout[axis] == nil and defaults ~= nil then layout[axis] = defaults[axis] end
            if layout[axis] ~= nil then
                ValidateCoordinate(layout[axis], context .. "." .. axis, panelKey == "Tracker" or panelKey == "Currency")
            end
        end
    elseif knownSceneLayouts[layoutKey] then
        for characterId, position in pairs(layout) do
            local positionContext = context .. "[" .. tostring(characterId) .. "]"
            assert(type(characterId) == "string" and characterId ~= "",
                context .. " character IDs must be non-empty strings")
            assert(type(position) == "table", positionContext .. " must be a table")
            CopySavedValue(position)
            assert(position.offsetX ~= nil and position.offsetY ~= nil,
                positionContext .. " must contain a complete coordinate pair")
            local allowNegative = panelKey == "Tracker" or panelKey == "Currency"
            ValidateCoordinate(position.offsetX, positionContext .. ".offsetX", allowNegative)
            ValidateCoordinate(position.offsetY, positionContext .. ".offsetY", allowNegative)
        end
    end
end

local function ValidatePanelResourcePreference(settings, panelKey, context)
    ValidateResourcePreference(settings, context)
    if settings.normalColor ~= nil then
        ValidatePreferenceColor(settings.normalColor, context .. ".normalColor")
    end
    local defaultWarningThreshold, defaultDangerThreshold
    if panelKey == "capacity:bag" then
        defaultWarningThreshold, defaultDangerThreshold = 0.75, 0.90
    elseif panelKey == "capacity:bank" then
        defaultWarningThreshold, defaultDangerThreshold = 0.80, 0.95
    elseif IsResourcePanelKey(panelKey) then
        defaultWarningThreshold, defaultDangerThreshold = 0.75, 0.90
    end
    if defaultWarningThreshold ~= nil then
        local warningThreshold = settings.warningThreshold or defaultWarningThreshold
        local dangerThreshold = settings.dangerThreshold or defaultDangerThreshold
        if warningThreshold > dangerThreshold then
            settings.warningThreshold = defaultWarningThreshold
            settings.dangerThreshold = defaultDangerThreshold
        end
    end
end

local function ValidateSummaryOrder(order, context)
    assert(type(order) == "table", context .. " must be a dense array")
    local count, seen = 0, {}
    for index, reference in pairs(order) do
        assert(type(index) == "number" and index >= 1 and index < math.huge and index % 1 == 0,
            context .. " has an invalid index")
        assert(type(reference) == "string", context .. " has a non-string reference")
        local currency = reference:match("^currency:(%d+)$")
        local group = reference:match("^group:(.+)$")
        assert(currency and tonumber(currency) and tonumber(currency) >= 0
                and tonumber(currency) < math.huge and tostring(tonumber(currency)) == currency
            or reference == "capacity:bag" or reference == "capacity:bank" or group,
            context .. " has an invalid reference: " .. reference)
        assert(not seen[reference], context .. " repeats reference: " .. reference)
        seen[reference] = true
        count = count + 1
    end
    for index = 1, count do
        assert(rawget(order, index) ~= nil, context .. " must not contain holes")
    end
end

local function IsSummaryGroupKnown(profile, groupKey)
    local saved = profile.trackedRules and profile.trackedRules[groupKey]
    return (saved ~= nil or this.preLoadedRulesets[groupKey] ~= nil) and not (saved and saved.deletedBuiltIn)
end

local function ValidateSummaryProfile(profile, context)
    if not profile.PanelSettings or not profile.PanelSettings.Currency then return end
    local panel = profile.PanelSettings.Currency
    if panel.summaryOrder then
        ValidateSummaryOrder(panel.summaryOrder, context .. ".PanelSettings.Currency.summaryOrder")
        for _, reference in ipairs(panel.summaryOrder) do
            local groupKey = reference:match("^group:(.+)$")
            if groupKey then
                assert(IsSummaryGroupKnown(profile, groupKey),
                    context .. ".PanelSettings.Currency.summaryOrder references an unknown group: " .. groupKey)
            end
        end
    end
    for _, preference in pairs(panel.currencyPreferences or {}) do
        assert(preference.order == nil, context .. ".PanelSettings.Currency has obsolete currency order")
        for _, location in pairs(preference.locations or {}) do
            assert(location.order == nil, context .. ".PanelSettings.Currency has obsolete currency location order")
        end
    end
    for _, key in ipairs({ "bag", "bank" }) do
        local preference = (panel.capacityPreferences or {})[key]
        assert(not preference or preference.order == nil,
            context .. ".PanelSettings.Currency has obsolete capacity order")
    end
end

local function ValidatePanelSettings(settings, context, prepareDefaults)
    assert(type(settings) == "table", context .. " must be a table")
    CopySavedValue(settings)

    for _, panelKey in ipairs({ "Tracker", "Currency" }) do
        local panel = settings[panelKey]
        if panel == nil then
            if prepareDefaults then
                panel = CopySavedValue(this.defaultsAccount.PanelSettings[panelKey])
                settings[panelKey] = panel
            end
        end
        if panel ~= nil then
            assert(type(panel) == "table", context .. "." .. panelKey .. " must be a table")
            if prepareDefaults and panel.Layout_NoScene == nil then
                local defaults = this.defaultsAccount.PanelSettings[panelKey].Layout_NoScene
                panel.Layout_NoScene = CopySavedValue(defaults)
            end
            for _, field in ipairs(panelKey == "Tracker" and trackerSettingFields or currencySettingFields) do
                local default = this.defaultsAccount.PanelSettings[panelKey][field]
                if prepareDefaults and panel[field] == nil then panel[field] = CopySavedValue(default) end
                if panel[field] ~= nil then
                    if type(default) == "boolean" then
                        assert(type(panel[field]) == "boolean",
                            context .. "." .. panelKey .. "." .. field .. " must be boolean")
                    elseif type(default) == "number" then
                        local value = panel[field]
                        assert(type(value) == "number" and value == value and math.abs(value) < math.huge,
                            context .. "." .. panelKey .. "." .. field .. " must be finite")
                        if field == "currencyGridColumns" then
                            assert(value > 0 and value % 1 == 0,
                                context .. ".Currency.currencyGridColumns must be a positive integer")
                        else
                            local range = { trackerGroupThreshold = { 1, 30 }, trackerMaxRows = { 5, 50 }, trackerTitleSize = { 16, 28 } }
                            local limits = range[field]
                            assert(limits ~= nil and value >= limits[1] and value <= limits[2] and value % 1 == 0,
                                context .. "." .. panelKey .. "." .. field .. " is outside its supported integer range")
                        end
                    elseif type(default) == "table" then
                        assert(type(panel[field]) == "table",
                            context .. "." .. panelKey .. "." .. field .. " must be a table")
                        CopySavedValue(panel[field])
                    end
                end
            end
            local panelContext = context .. "." .. panelKey
            if panelKey == "Currency" then
                if panel.summaryOrder ~= nil then
                    ValidateSummaryOrder(panel.summaryOrder, panelContext .. ".summaryOrder")
                end
                assert(panel.showCurrencyPanel == nil or type(panel.showCurrencyPanel) == "boolean",
                    panelContext .. ".showCurrencyPanel must be boolean")
                for key, preference in pairs(panel.currencyPreferences or {}) do
                    local preferenceContext = panelContext .. ".currencyPreferences[" .. tostring(key) .. "]"
                    ValidateResourcePreference(preference, preferenceContext)
                    PrepareNotificationPreference(preference, preferenceContext)
                    if preference.locations ~= nil then
                        assert(type(preference.locations) == "table", preferenceContext .. ".locations must be a table")
                        CopySavedValue(preference.locations)
                        for location, value in pairs(preference.locations) do
                            ValidateResourcePreference(value, preferenceContext .. ".locations[" .. tostring(location) .. "]")
                        end
                    end
                end
                for key, preference in pairs(panel.capacityPreferences or {}) do
                    local preferenceContext = panelContext .. ".capacityPreferences[" .. tostring(key) .. "]"
                    ValidateResourcePreference(preference, preferenceContext)
                    PrepareNotificationPreference(preference, preferenceContext)
                end
            end
        end
    end

    for panelKey, panel in pairs(settings) do
        if IsKnownPanelKey(panelKey) then
            local panelContext = context .. "[" .. tostring(panelKey) .. "]"
            assert(type(panel) == "table", panelContext .. " must be a table")
            for layoutKey, layout in pairs(panel) do
                if type(layoutKey) == "string" and layoutKey:match("^Layout_") then
                    ValidatePanelLayout(panelKey, layoutKey, layout, panelContext .. "." .. layoutKey, prepareDefaults)
                end
            end
            if panelKey ~= "Tracker" and panelKey ~= "Currency" then
                ValidatePanelResourcePreference(panel, panelKey, panelContext)
            end
        end
    end
end

local function PrepareProfilePreferences(profile, source)
    for _, key in ipairs(preferenceFields) do
        local default = preferenceDefaults[key]
        local value = profile[key]
        if value == nil then
            value = source and source[key]
            if value == nil then
                value = key == "PanelSettings" and this.defaultsAccount.PanelSettings or default
            end
            profile[key] = CopySavedValue(value)
        end
        assert(type(profile[key]) == type(default), "Saved profile." .. key .. " has an invalid type")
        if type(default) == "table" then CopySavedValue(profile[key]) end
    end
    assert(type(profile.PanelSettings) == "table", "Saved profile.PanelSettings must be a table")
    ValidatePanelSettings(profile.PanelSettings, "Saved profile.PanelSettings", true)
    for _, key in ipairs({ "warning", "danger" }) do
        if profile.progressBarAlertColors[key] ~= nil then
            ValidatePreferenceColor(profile.progressBarAlertColors[key], "Saved profile.progressBarAlertColors." .. key)
        end
    end
end

local function ValidateOptionalProfilePreferences(profile, context)
    if profile.PanelSettings ~= nil then
        ValidatePanelSettings(profile.PanelSettings, context .. ".PanelSettings", false)
    end
    for _, key in ipairs({ "filterShow", "filterNotify", "filterCraftbag", "filterMute", "filterUntracked" }) do
        assert(profile[key] == nil or type(profile[key]) == "boolean",
            context .. "." .. key .. " must be boolean")
    end
    if profile.progressBarAlertColors ~= nil then
        assert(type(profile.progressBarAlertColors) == "table",
            context .. ".progressBarAlertColors must be a table")
        CopySavedValue(profile.progressBarAlertColors)
        for _, key in ipairs({ "warning", "danger" }) do
            if profile.progressBarAlertColors[key] ~= nil then
                ValidatePreferenceColor(profile.progressBarAlertColors[key],
                    context .. ".progressBarAlertColors." .. key)
            end
        end
    end
end
this.PrepareProfilePreferences = PrepareProfilePreferences

local function ValidateAutoCategoryDebug(debugData, context)
    assert(type(debugData) == "table", context .. " must be a table")
    for key in pairs(debugData) do
        assert(key == "autoCategoryRemovedLines", context .. " has an unknown field: " .. tostring(key))
    end
    local lines = debugData.autoCategoryRemovedLines
    if lines == nil then return end
    assert(type(lines) == "table", context .. ".autoCategoryRemovedLines must be an array")
    local count = 0
    for index, record in pairs(lines) do
        assert(type(index) == "number" and index >= 1 and index % 1 == 0,
            context .. ".autoCategoryRemovedLines must contain only positive integer indices")
        count = count + 1
        local recordContext = context .. ".autoCategoryRemovedLines[" .. tostring(index) .. "]"
        assert(type(record) == "table", recordContext .. " must be a table")
        for key in pairs(record) do
            assert(key == "timestamp" or key == "dateTime" or key == "context" or key == "bagType"
                or key == "index" or key == "line" or key == "restored",
                recordContext .. " has an unknown field: " .. tostring(key))
        end
        assert(record.restored == nil or type(record.restored) == "boolean",
            recordContext .. ".restored must be boolean when present")
        assert(type(record.timestamp) == "number" and record.timestamp > 0
            and record.timestamp < math.huge and record.timestamp % 1 == 0,
            recordContext .. ".timestamp must be a positive integer")
        assert(type(record.dateTime) == "string" and record.dateTime ~= "",
            recordContext .. ".dateTime must be a non-empty string")
        assert(type(record.context) == "string" and record.context ~= "",
            recordContext .. ".context must be a non-empty string")
        assert(type(record.bagType) == "number" and record.bagType > 0
            and record.bagType < math.huge and record.bagType % 1 == 0,
            recordContext .. ".bagType must be a positive integer")
        assert(type(record.index) == "number" and record.index > 0
            and record.index < math.huge and record.index % 1 == 0,
            recordContext .. ".index must be a positive integer")
        assert(type(record.line) == "table" and record.line.icOwned == true
            and type(record.line.icRuleKey) == "string" and record.line.icRuleKey ~= ""
            and type(record.line.name) == "string" and record.line.name ~= "",
            recordContext .. ".line must be an IC-owned assignment")
        CopySavedValue(record.line)
    end
    for index = 1, count do
        assert(rawget(lines, index) ~= nil, context .. ".autoCategoryRemovedLines must not contain holes")
    end
end

function this.ValidateFCOCleanupProfile(profile, context)
    if profile.trackedRules ~= nil then ValidateSavedRules(profile.trackedRules, context .. ".trackedRules") end
    if profile.trackedItems ~= nil then CheckTrackedItems(profile.trackedItems, context .. ".trackedItems") end
    ValidateAutoCategoryProfile(profile, context)
end

function this.ValidateTrackerSettings()
    local value = this.GetPanelSettings("Tracker").trackerMaxRows
    if value == nil then
        value = this.defaultsAccount.PanelSettings.Tracker.trackerMaxRows
    end
    assert(type(value) == "number" and value == value and value >= 5 and value <= 50
        and value == math.floor(value), "Saved trackerMaxRows must be an integer from 5 to 50")
    this.GetPanelSettings("Tracker").trackerMaxRows = value
    local titleSize = this.GetPanelSettings("Tracker").trackerTitleSize
    if titleSize == nil then titleSize = this.defaultsAccount.PanelSettings.Tracker.trackerTitleSize end
    assert(type(titleSize) == "number" and titleSize == titleSize and titleSize >= 16
        and titleSize <= 28 and titleSize == math.floor(titleSize),
        "Saved trackerTitleSize must be an integer from 16 to 28")
    this.GetPanelSettings("Tracker").trackerTitleSize = titleSize
end

-- For the other files that load, upgrade or change saved settings.
local checks = {}
this.SettingsChecks = checks
checks.customDisplayDefaults = customDisplayDefaults
checks.displayModes = displayModes
checks.extendedDisplayFlags = extendedDisplayFlags
checks.invalidAutoCategoryProfiles = invalidAutoCategoryProfiles
checks.validatedAutoCategoryProfiles = validatedAutoCategoryProfiles
checks.CheckTrackedItems = CheckTrackedItems
checks.GetExtendedDefault = GetExtendedDefault
checks.CheckMarkerConditions = CheckMarkerConditions
checks.CheckAutoCategoryOrder = CheckAutoCategoryOrder
checks.NormalizeAutoCategoryOrder = NormalizeAutoCategoryOrder
checks.ValidateCoordinate = ValidateCoordinate
checks.ValidateItemTransferPanelState = ValidateItemTransferPanelState
checks.ValidateGroupPresentation = ValidateGroupPresentation
checks.ValidateSavedRules = ValidateSavedRules
checks.ValidateAutoCategoryProfile = ValidateAutoCategoryProfile
checks.ValidateAutoCategoryBoundary = ValidateAutoCategoryBoundary
checks.LoadSavedRules = LoadSavedRules
checks.GetBaseline = GetBaseline
checks.GetDisplayDefaults = GetDisplayDefaults
checks.GetDefaultName = GetDefaultName
checks.PatternSet = PatternSet
checks.GetPatternList = GetPatternList
checks.ReconcilePatterns = ReconcilePatterns
checks.PruneRule = PruneRule
checks.NormalizeRule = NormalizeRule
checks.CopyValues = CopyValues
checks.CopySavedValue = CopySavedValue
checks.trackerSettingFields = trackerSettingFields
checks.preferenceFields = preferenceFields
checks.knownSceneLayouts = knownSceneLayouts
checks.IsKnownPanelKey = IsKnownPanelKey
checks.ValidatePanelResourcePreference = ValidatePanelResourcePreference
checks.ValidateSummaryOrder = ValidateSummaryOrder
checks.IsSummaryGroupKnown = IsSummaryGroupKnown
checks.ValidateSummaryProfile = ValidateSummaryProfile
checks.ValidatePanelSettings = ValidatePanelSettings
checks.PrepareProfilePreferences = PrepareProfilePreferences
checks.ValidateOptionalProfilePreferences = ValidateOptionalProfilePreferences
checks.ValidateAutoCategoryDebug = ValidateAutoCategoryDebug
