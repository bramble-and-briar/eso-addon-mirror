-- Tracking/ItemDatabase.lua
local this = InventoryCompanion

local itemCountsCache = {}
local cacheInvalid = true
local runtimeRules, cachedSavedRules, cachedBaseline
local runtimeRuleDiagnostics = {}
local CompilePatterns

function this.GetMovedSequence(sequence, selection, movement)
    assert(movement == "top" or movement == "bottom"
        or movement == -1 or movement == 1 or movement == -5 or movement == 5
        or movement == -10 or movement == 10, "Unknown sequence movement")
    local present = {}
    for _, key in ipairs(sequence) do present[key] = true end
    for key, selected in pairs(selection) do
        assert(selected == true and present[key], "Selection references a missing entry: " .. tostring(key))
    end
    local result = {}
    if movement == "top" or movement == "bottom" then
        for _, selected in ipairs({ movement == "top", movement ~= "top" }) do
            for _, key in ipairs(sequence) do
                if (selection[key] == true) == selected then result[#result + 1] = key end
            end
        end
    else
        for index, key in ipairs(sequence) do result[index] = key end
        local first, last, step = 2, #result, 1
        if movement > 0 then first, last, step = #result - 1, 1, -1 end
        for _ = 1, math.abs(movement) do
            for index = first, last, step do
                local neighbour = index - step
                if selection[result[index]] and not selection[result[neighbour]] then
                    result[index], result[neighbour] = result[neighbour], result[index]
                end
            end
        end
    end
    for index, key in ipairs(result) do
        if key ~= sequence[index] then return result, true end
    end
    return result, false
end

local function CountEntries(values)
    if type(values) ~= "table" then return 0 end
    local count = 0
    for _ in pairs(values) do count = count + 1 end
    return count
end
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
        assert(this.SettingsVersion >= 17 and displayModes[display.displayMode],
            context .. ".displayMode must be grouped, ungrouped, or headingOnly")
        assert(display.group == nil, context .. " cannot combine group and displayMode")
    end
    for key, value in pairs(display) do
        if rule then
            assert(customDisplayDefaults[key] ~= nil or extendedDisplayFlags[key]
                or key == "displayMode" and this.SettingsVersion >= 17,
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

local function CheckAutoCategoryPlacement(placement, context, allowPartial)
    assert(type(placement) == "table", context .. " must be a table")
    for key, value in pairs(placement) do
        assert(key == "anchor" or key == "rank", context .. " has an unknown field: " .. tostring(key))
        if key == "anchor" then
            assert(type(value) == "string" and value ~= "", context .. ".anchor must be a non-empty string")
        else
            assert(type(value) == "number" and value == math.floor(value) and value > 0 and value <= 0xFFFFFF,
                context .. ".rank must be an integer from 1 to 16777215")
        end
    end
    if allowPartial then
        assert(next(placement) ~= nil, context .. " must override an anchor or rank")
    else
        assert(type(placement.anchor) == "string" and placement.anchor ~= "",
            context .. ".anchor must be a non-empty string")
        assert(type(placement.rank) == "number" and placement.rank == math.floor(placement.rank)
            and placement.rank > 0 and placement.rank <= 0xFFFFFF,
            context .. ".rank must be an integer from 1 to 16777215")
    end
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
        if this.SettingsVersion >= 17 then ValidateGroupPresentation(saved, path) end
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
        if this.SettingsVersion >= 17 and profile.PanelSettings.Currency.summaryOrder == nil then
            profile.PanelSettings.Currency.summaryOrder = {}
        end
        if profile.itemListInitialized == nil and (next(profile.trackedRules) ~= nil
            or next(profile.trackedItems) ~= nil or profile.autoCategorySetupComplete ~= nil
            or profile.autoCategoryIntegrationEnabled ~= nil) then
            profile.itemListInitialized = true
        end
        end
    end
    this.GetAutoCategoryProfile().itemListInitialized = true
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

function this.InvalidateRuleCache()
    if candidateSavedRules == nil then cacheInvalid = true end
end

-- Items
function this.GetActiveTrackedItems()
    return this.GetSettingsProfile().trackedItems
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

local trackerContextRevision = 0

function this.RunWithIsolatedRuleState(callback)
    local counts, invalid = itemCountsCache, cacheInvalid
    local rules, saved, baseline = runtimeRules, cachedSavedRules, cachedBaseline
    local diagnostics, revision = runtimeRuleDiagnostics, trackerContextRevision
    itemCountsCache, cacheInvalid = {}, true
    runtimeRules, cachedSavedRules, cachedBaseline = nil, nil, nil
    runtimeRuleDiagnostics, trackerContextRevision = {}, 0
    local ok, result = pcall(callback)
    itemCountsCache, cacheInvalid = counts, invalid
    runtimeRules, cachedSavedRules, cachedBaseline = rules, saved, baseline
    runtimeRuleDiagnostics, trackerContextRevision = diagnostics, revision
    if not ok then error(result, 0) end
    return result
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
        if this.SettingsVersion >= 17 and profile.version >= 17 then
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
        if this.SettingsVersion >= 17 and panel and panel.summaryOrder then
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

local trackerSettingFields = {
    "showTrackedItemsPanel", "showEmptyTrackedItems", "wrapTrackedItemNames",
    "trackerGroupThreshold", "trackerMaxRows", "trackerTitleSize",
}
local currencySettingFields = { "showCurrencyPanel", "showEmptyCurrencies", "currencyGridColumns", "currencyPreferences", "capacityPreferences" }
local legacyPanelFields = {
    "showTrackedItemsPanel", "showEmptyTrackedItems", "trackerOffsetX", "trackerOffsetY",
    "wrapTrackedItemNames", "trackerGroupThreshold", "trackerMaxRows", "trackerTitleSize",
    "showEmptyCurrencies", "currencyGridColumns", "currencyOffsetX", "currencyOffsetY", "currencyPreferences",
    "capacityPreferences", "progressBarPreferences",
}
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

function this.GetSettingsProfile()
    if this.character.useCharacterItemList then return this.character end
    return this.accountWide
end

function this.GetItemTransfersPanelPosition(context)
    assert(context == "bank" or context == "houseBank", "Unknown Quick Transfers position context")
    return this.character.itemTransfersPanelPositions[context]
end

function this.SaveItemTransfersPanelPosition(context, offsetX, offsetY)
    assert(context == "bank" or context == "houseBank", "Unknown Quick Transfers position context")
    ValidateCoordinate(offsetX, "Quick Transfers offsetX", true)
    ValidateCoordinate(offsetY, "Quick Transfers offsetY", true)
    this.character.itemTransfersPanelPositions[context] = { offsetX = offsetX, offsetY = offsetY }
end

function this.GetPanelSettings(panelKey)
    assert(IsKnownPanelKey(panelKey), "Unknown panel ID: " .. tostring(panelKey))
    local settings = this.GetSettingsProfile().PanelSettings[panelKey]
    assert(type(settings) == "table", "Panel settings were not prepared for " .. panelKey)
    return settings
end

local function ValidateLayoutKey(layoutKey)
    assert(layoutKey == "Layout_NoScene" or knownSceneLayouts[layoutKey] == true,
        "Unknown panel layout ID: " .. tostring(layoutKey))
end

function this.GetPanelLayout(panelKey, layoutKey, characterId)
    assert(IsKnownPanelKey(panelKey), "Unknown panel ID: " .. tostring(panelKey))
    ValidateLayoutKey(layoutKey)
    local panel = this.GetPanelSettings(panelKey)
    if layoutKey == "Layout_NoScene" then
        local position = panel.Layout_NoScene
        assert(type(position) == "table", "Normal panel layout was not prepared for " .. panelKey)
        return position
    end
    assert(type(characterId) == "string" and characterId ~= "",
        "Scene panel layouts require a non-empty character ID")
    local layout = panel[layoutKey]
    if layout == nil then return nil end
    assert(type(layout) == "table", "Panel layout must be a table: " .. layoutKey)
    return layout[characterId]
end

function this.SavePanelLayout(panelKey, layoutKey, characterId, offsetX, offsetY)
    assert(IsKnownPanelKey(panelKey), "Unknown panel ID: " .. tostring(panelKey))
    ValidateLayoutKey(layoutKey)
    local allowNegative = panelKey == "Tracker" or panelKey == "Currency"
    ValidateCoordinate(offsetX, "Panel offsetX", allowNegative)
    ValidateCoordinate(offsetY, "Panel offsetY", allowNegative)
    local panel = this.GetPanelSettings(panelKey)
    if layoutKey == "Layout_NoScene" then
        local position = panel.Layout_NoScene
        assert(type(position) == "table", "Normal panel layout was not prepared for " .. panelKey)
        position.offsetX, position.offsetY = offsetX, offsetY
        return
    end
    assert(type(characterId) == "string" and characterId ~= "",
        "Scene panel layouts require a non-empty character ID")
    local layout = panel[layoutKey]
    if layout == nil then
        layout = {}
        panel[layoutKey] = layout
    end
    assert(type(layout) == "table", "Panel layout must be a table: " .. layoutKey)
    local position = layout[characterId]
    if position == nil then
        position = {}
        layout[characterId] = position
    end
    assert(type(position) == "table", "Panel scene position must be a table")
    position.offsetX, position.offsetY = offsetX, offsetY
end

function this.ResetPanelLayouts(panelKey)
    assert(IsKnownPanelKey(panelKey), "Unknown panel ID: " .. tostring(panelKey))
    local panel = this.GetPanelSettings(panelKey)
    local normalDefaults
    if panelKey == "Tracker" or panelKey == "Currency" then
        normalDefaults = this.defaultsAccount.PanelSettings[panelKey].Layout_NoScene
    else
        for _, resource in ipairs(this.GetProgressBarResources()) do
            if resource.key == panelKey then
                normalDefaults = { offsetX = resource.defaultOffsetX, offsetY = resource.defaultOffsetY }
                break
            end
        end
        assert(normalDefaults ~= nil, "No default position is registered for panel " .. panelKey)
    end
    panel.Layout_NoScene = CopySavedValue(normalDefaults)
    for layoutKey in pairs(knownSceneLayouts) do panel[layoutKey] = nil end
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

local function IsSummaryGroupKnown(profile, groupKey)
    local saved = profile.trackedRules and profile.trackedRules[groupKey]
    return (saved ~= nil or this.preLoadedRulesets[groupKey] ~= nil) and not (saved and saved.deletedBuiltIn)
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
                if this.SettingsVersion >= 17 and panel.summaryOrder ~= nil then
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

function this.RefreshProfileSettings()
    this.ValidateTrackerSettings()
    this.InitializeProgressBarResources()
    this.RefreshResourceProgressBars()
    this.RefreshCurrencyPanel()
    this.SeedCurrencyNotificationBaselines()
    this.RefreshItemTrackerPanel()
    this.PanelLayout.OnProfileChanged()
    this.UpdateEventRegistry()
    this.RefreshAutoCategoryUI()
end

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

local function CopyOptionalValues(values)
    if values == nil then return nil end
    return CopyValues(values)
end

function this.ValidateFCOCleanupProfile(profile, context)
    if profile.trackedRules ~= nil then ValidateSavedRules(profile.trackedRules, context .. ".trackedRules") end
    if profile.trackedItems ~= nil then CheckTrackedItems(profile.trackedItems, context .. ".trackedItems") end
    ValidateAutoCategoryProfile(profile, context)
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
            assert((this.SettingsVersion == 16 or this.SettingsVersion == 17)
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
    if this.SettingsVersion >= 17 then
        for _, entry in ipairs(profiles) do
            if entry.data.version < 17 then requiresSchema17Migration = true; break end
        end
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
            if profile.version < 9 and this.SettingsVersion >= 9 then
                migration.order = MigrateContextInclusion(profile, migration.order)
            end
        end
    end

    if this.SettingsVersion >= 10 then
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
        if this.SettingsVersion >= 10 then
            for index, entry in ipairs(profiles) do
                local migration, candidate = migrations[index], migrations[index].candidate
                if entry.data.version == 14 and migration.initialized then
                    ConvertLegacyGroups(candidate, entry.context)
                end
                if migration.initialized then
                    PromoteBuiltInNameCollisions(candidate, entry.context)
                end
                if this.SettingsVersion >= 17 and candidate.trackedRules ~= nil then
                    candidate.trackedRules = CopySavedValue(candidate.trackedRules)
                    for _, saved in pairs(candidate.trackedRules) do
                        if saved.display and saved.display.group ~= nil then
                            saved.display.displayMode = saved.display.group and "grouped" or "ungrouped"
                            saved.display.group = nil
                        end
                    end
                    ValidateSavedRules(candidate.trackedRules, entry.context .. ".trackedRules", true)
                end
                if entry.data.version < 17 and this.SettingsVersion >= 17
                    and candidate.PanelSettings and candidate.PanelSettings.Currency then
                    MigrateSummaryOrder(candidate.PanelSettings.Currency, migrationCurrencyTypes,
                        entry.context .. ".PanelSettings.Currency")
                end
                if this.SettingsVersion >= 17 and candidate.PanelSettings and candidate.PanelSettings.Currency
                    and candidate.PanelSettings.Currency.summaryOrder == nil then
                    candidate.PanelSettings.Currency.summaryOrder = {}
                end
                if this.SettingsVersion >= 17 then
                    RemoveUnknownSummaryGroups(candidate, entry.context)
                    ValidateSummaryProfile(candidate, entry.context)
                end
            end
        end
    end

    -- Publish only after every profile has passed validation and conversion.
    for _, migration in ipairs(migrations) do
        if migration.rules ~= nil then migration.profile.trackedRules = migration.rules end
        if not invalidAutoCategoryProfiles[migration.profile] then
            migration.profile.autoCategoryOrder = migration.order
            if migration.setupComplete then migration.profile.autoCategorySetupComplete = true end
        end
        if this.SettingsVersion >= 17 then migration.profile.accountWideListBackup = nil end
        if migration.candidate then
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

function this.GetRuntimeRules(candidateSavedRules, candidateFCOCreated)
    local savedRules = candidateSavedRules or GetRawSavedRules()
    if candidateSavedRules then ValidateSavedRules(savedRules, "Candidate rules") end
    local fcoGroupsCreated = candidateSavedRules and candidateFCOCreated == true or candidateFCOCreated
    if fcoGroupsCreated == nil and candidateSavedRules == nil then
        fcoGroupsCreated = this.GetAutoCategoryProfile().fcoTestGroupsCreated == true
    end
    local firstAccess
    if candidateSavedRules == nil and runtimeRuleDiagnostics.firstAccess == nil then
        local caller = "unavailable"
        if type(debug) == "table" and type(debug.getinfo) == "function" then
            local callerInfo = debug.getinfo(2, "Sl")
            if callerInfo then
                caller = tostring(callerInfo.short_src) .. ":" .. tostring(callerInfo.currentline)
            end
        end
        firstAccess = {
            caller = caller,
            selectedProfile = this.character.useCharacterItemList and "character-specific" or "account-wide",
            cacheInvalid = cacheInvalid,
            cacheBuilt = runtimeRules ~= nil,
            cacheMatchesSavedRules = cachedSavedRules == savedRules,
            cacheMatchesBaselines = cachedBaseline == this.preLoadedRulesets,
            baselineRuleCount = CountEntries(this.preLoadedRulesets),
            savedRuleCount = CountEntries(savedRules),
            cachedRuleCount = CountEntries(runtimeRules),
        }
        runtimeRuleDiagnostics.firstAccess = firstAccess
    end
    if candidateSavedRules == nil and not cacheInvalid and cachedSavedRules == savedRules and cachedBaseline == this.preLoadedRulesets then
        if firstAccess then
            firstAccess.cachePath = "reused"
            firstAccess.returnedRuleCount = CountEntries(runtimeRules)
        end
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
        if this.SettingsVersion >= 17 then
            display.displayMode = display.displayMode or (display.group and "grouped" or "ungrouped")
            display.group = display.displayMode == "grouped"
        end
        local patterns = GetPatternList(base, saved)
        local includePatterns, excludePatterns = SplitStoredPatterns(patterns)
        local displayName = saved.displayName
        if displayName == nil then displayName = GetDefaultName(ruleName, base) end
        resolvedRules[ruleName] = {
            displayName = displayName,
            patterns = patterns,
            compiledPatterns = CompilePatterns(includePatterns),
            compiledExcludedPatterns = CompilePatterns(excludePatterns),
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
    if firstAccess then
        firstAccess.cachePath = "built"
        firstAccess.returnedRuleCount = CountEntries(runtimeRules)
    end
    return runtimeRules
end

function this.GetRuntimeRuleDiagnostics(ruleKey)
    assert(type(ruleKey) == "string" and ruleKey ~= "", "Runtime rule diagnostic requires a rule key")
    assert(type(this.accountWide) == "table" and type(this.character) == "table",
        "Saved profiles are required for runtime rule diagnostics")
    assert(type(this.character.useCharacterItemList) == "boolean",
        "Character list preference must be validated before runtime rule diagnostics")
    local accountRules = this.accountWide.trackedRules
    local characterRules = this.character.trackedRules
    local activeRules = this.character.useCharacterItemList and characterRules or accountRules
    local firstAccess = runtimeRuleDiagnostics.firstAccess
    return {
        selectedProfile = this.character.useCharacterItemList and "character-specific" or "account-wide",
        accountSavedRuleCount = CountEntries(accountRules),
        characterSavedRuleCount = CountEntries(characterRules),
        activeSavedRuleCount = CountEntries(activeRules),
        accountHasRule = type(accountRules) == "table" and rawget(accountRules, ruleKey) ~= nil,
        characterHasRule = type(characterRules) == "table" and rawget(characterRules, ruleKey) ~= nil,
        activeHasRule = type(activeRules) == "table" and rawget(activeRules, ruleKey) ~= nil,
        baselineRuleCount = CountEntries(this.preLoadedRulesets),
        baselineHasRule = type(this.preLoadedRulesets) == "table"
            and rawget(this.preLoadedRulesets, ruleKey) ~= nil,
        cacheBuilt = runtimeRules ~= nil,
        cacheInvalid = cacheInvalid,
        cacheMatchesActiveRules = cachedSavedRules == activeRules,
        cacheMatchesBaselines = cachedBaseline == this.preLoadedRulesets,
        runtimeRuleCount = CountEntries(runtimeRules),
        runtimeHasRule = type(runtimeRules) == "table" and rawget(runtimeRules, ruleKey) ~= nil,
        firstAccess = firstAccess and {
            caller = firstAccess.caller,
            selectedProfile = firstAccess.selectedProfile,
            cacheInvalid = firstAccess.cacheInvalid,
            cacheBuilt = firstAccess.cacheBuilt,
            cacheMatchesSavedRules = firstAccess.cacheMatchesSavedRules,
            cacheMatchesBaselines = firstAccess.cacheMatchesBaselines,
            baselineRuleCount = firstAccess.baselineRuleCount,
            savedRuleCount = firstAccess.savedRuleCount,
            cachedRuleCount = firstAccess.cachedRuleCount,
            cachePath = firstAccess.cachePath,
            returnedRuleCount = firstAccess.returnedRuleCount,
        } or nil,
    }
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

function this.GetAutoCategoryProfile()
    if this.character.useCharacterItemList then return this.character end
    return this.accountWide
end

function this.GetAutoCategoryState()
    local profile = this.GetAutoCategoryProfile()
    local configuredEnabled = this.accountWide.autoCategoryIntegrationEnabled == true
    local failed = this.AutoCategoryIntegration.NeedsRecovery()
    return {
        enabled = configuredEnabled and not failed,
        configuredEnabled = configuredEnabled,
        failed = failed,
        order = profile.autoCategoryOrder,
    }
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

function this.SetAutoCategoryParticipation(ruleKey, enabled)
    assert(type(enabled) == "boolean", "AutoCategory participation must be boolean")
    assert(not this.AutoCategoryIntegration.NeedsRecovery(),
        "AutoCategory participation cannot change while integration needs recovery")
    local runtimeRule = this.GetRuntimeRules()[ruleKey]
    assert(runtimeRule ~= nil and ruleKey ~= "miscellaneous",
        "AutoCategory participation requires an ordinary group: " .. tostring(ruleKey))
    if this.AutoCategoryIntegration.IsEditorActive() then
        for contextKey in pairs(autoCategoryContexts) do
            if not this.AutoCategoryIntegration.SetEntryIncluded("ic:" .. ruleKey, contextKey, enabled) then return false end
        end
        return true
    end
    local savedRules = GetRawSavedRules()
    local saved = savedRules[ruleKey] or {}
    savedRules[ruleKey] = saved
    saved.autoCategoryEnabled = enabled and true or nil
    for _, orders in pairs(this.GetAutoCategoryProfile().autoCategoryOrder.contexts) do
        orders.hidden["ic:" .. ruleKey] = not enabled and true or nil
    end
    ValidateSavedRules(savedRules, "AutoCategory participation")
    PruneRule(savedRules, ruleKey)
    this.InvalidateRuleCache()
    this.AutoCategoryIntegration.OnRuleMutation("participation", ruleKey)
end

function this.SetAutoCategoryContextOrder(contextKey, mode, sequence)
    assert(autoCategoryContexts[contextKey], "Unknown AutoCategory context: " .. tostring(contextKey))
    assert(mode == "display" or mode == "matching", "Unknown AutoCategory ordering mode: " .. tostring(mode))
    assert(type(sequence) == "table", "AutoCategory ordering sequence must be a list")
    local prepared, failure = this.AutoCategoryIntegration.PreflightAutoCategory({
        [contextKey] = { [mode] = sequence },
    })
    if prepared == nil then
        this.AutoCategoryIntegration.Fail(failure)
        return false
    end
    return this.AutoCategoryIntegration.ProjectAutoCategory(prepared) ~= false
end

function this.SetAutoCategoryIntegrationEnabled(enabled)
    assert(type(enabled) == "boolean", "AutoCategory enablement must be boolean")
    local profile = this.GetAutoCategoryProfile()
    if enabled and profile.autoCategorySetupComplete ~= true then
        return this.AutoCategoryIntegration.ShowInitialSetup()
    end
    if not enabled then this.AutoCategoryIntegration.SetTTCViewEnabled(false) end
    this.accountWide.autoCategoryIntegrationEnabled = enabled and true or nil
    this.AutoCategoryIntegration.OnEnablementChanged(enabled)
    return true
end

local function NormalizeAccountName(name)
    assert(type(name) == "string" and name ~= "", "ESO account name must be a non-empty string")
    return name:lower():gsub("^@", "")
end

function this.CleanAutoCategorySavedData(accountName)
    assert(type(accountName) == "string" and NormalizeAccountName(accountName) == "tim-p",
        "AutoCategory saved-data cleanup is restricted to the @Tim-P account")
    local saved = _G[this.SettingsName]
    assert(type(saved) == "table" and type(saved.Default) == "table",
        "Inventory Companion saved profiles are unavailable; no cleanup was performed")

    local account
    for savedAccountName, savedAccount in pairs(saved.Default) do
        assert(type(savedAccount) == "table", "Saved account profiles are malformed; no cleanup was performed")
        if NormalizeAccountName(savedAccountName) == "tim-p" then
            assert(account == nil, "Duplicate @Tim-P saved-variable account buckets; no cleanup was performed")
            account = savedAccount
        end
    end
    assert(account ~= nil, "No @Tim-P Inventory Companion saved profiles were found; no cleanup was performed")

    local profilePlans = {}
    for profileName, profile in pairs(account) do
        assert(type(profile) == "table",
            "Saved profile " .. tostring(profileName) .. " is malformed; no cleanup was performed")
        local version = profile.version
        assert(type(version) == "number" and version >= 1 and version % 1 == 0
                and version <= this.SettingsVersion,
            "Saved profile " .. tostring(profileName) .. " has an unsupported version; no cleanup was performed")
        local rules = profile.trackedRules
        assert(rules == nil or type(rules) == "table",
            "Saved rules in profile " .. tostring(profileName) .. " are malformed; no cleanup was performed")
        if rules ~= nil then
            for ruleKey, rule in pairs(rules) do
                assert(type(ruleKey) == "string" and type(rule) == "table",
                    "Saved rule in profile " .. tostring(profileName) .. " is malformed; no cleanup was performed")
            end
        end
        profilePlans[#profilePlans + 1] = profile
    end

    local assignmentRemovals = this.AutoCategoryIntegration.PreflightSavedDataCleanup()
    for _, profile in ipairs(profilePlans) do
        invalidAutoCategoryProfiles[profile] = nil
        profile.autoCategoryIntegrationEnabled = nil
        profile.autoCategorySetupComplete = nil
        profile.autoCategoryOrder = nil
        profile.autoCategoryInitialized = nil
        for _, rule in pairs(profile.trackedRules or {}) do
            rule.autoCategoryEnabled = nil
            rule.autoCategoryAnchor = nil
            rule.autoCategoryRank = nil
            rule.autoCategoryOverrides = nil
        end
    end
    local removedAssignments = 0
    if assignmentRemovals ~= nil then
        removedAssignments = this.AutoCategoryIntegration.ApplySavedDataCleanup(assignmentRemovals)
    end

    if this.accountWide ~= nil and this.character ~= nil then
        this.InvalidateRuleCache()
        this.ValidateSavedRuleProfiles()
        this.AutoCategoryIntegration.OnEnablementChanged(false)
        this.RefreshTrackedItemsEditor()
        this.RefreshGroupsEditor()
        this.RefreshAutoCategoryEditor()
        this.RefreshItemTrackerPanel()
    end
    return #profilePlans, removedAssignments
end

local function CopyItemListProfile(source, destination)
    if source.trackedRules ~= nil then
        ValidateSavedRules(source.trackedRules, "Source profile.trackedRules", this.SettingsVersion >= 17)
    end
    if source.trackedItems ~= nil then CheckTrackedItems(source.trackedItems, "Source profile.trackedItems") end
    ValidateAutoCategoryProfile(source, "Source profile")
    local rules = source.trackedRules == nil and {} or CopySavedValue(source.trackedRules)
    local items = source.trackedItems == nil and {} or CopySavedValue(source.trackedItems)
    for _, item in pairs(items) do
        if item.display == nil then item.display = {} end
        if item.mode ~= nil then
            item.display.show = item.display.show ~= false or item.mode ~= 3
            item.display.notify = item.display.notify == true or item.mode == 2
            item.mode = nil
        end
    end
    for ruleKey in pairs(rules) do NormalizeRule(rules, ruleKey) end
    local order = NormalizeAutoCategoryOrder(source.autoCategoryOrder)
    CheckAutoCategoryOrder(order, "Copied profile.autoCategoryOrder", rules)
    local preferences = {}
    for _, key in ipairs(preferenceFields) do preferences[key] = CopySavedValue(source[key]) end
    PrepareProfilePreferences(preferences)
    if this.SettingsVersion >= 17 then
        if preferences.PanelSettings.Currency.summaryOrder == nil then
            preferences.PanelSettings.Currency.summaryOrder = {}
        end
        ValidateSummaryProfile({ trackedRules = rules, PanelSettings = preferences.PanelSettings }, "Copied profile")
    end
    destination.trackedRules = rules
    destination.trackedItems = items
    destination.fcoTestGroupsCreated = source.fcoTestGroupsCreated == true
    destination.autoCategorySetupComplete = source.autoCategorySetupComplete
    destination.autoCategoryOrder = order
    for _, key in ipairs(preferenceFields) do destination[key] = CopySavedValue(preferences[key]) end
    destination.itemListInitialized = true
end

function this.SetUseCharacterItemList(value)
    assert(type(value) == "boolean", "Character list preference must be boolean")
    local source = this.GetAutoCategoryProfile()
    local destination = value and this.character or this.accountWide
    if destination ~= source then this.AutoCategoryIntegration.SetTTCViewEnabled(false) end
    if value and destination ~= source and destination.itemListInitialized ~= true then
        CopyItemListProfile(this.accountWide, destination)
    end
    this.character.useCharacterItemList = value
    trackerContextRevision = trackerContextRevision + 1
    this.InvalidateRuleCache()
    this.AutoCategoryIntegration.OnProfileChanged()
    this.StartTrackerMarkerPolling()
end

function this.SetRuleDisplayMode(ruleName, mode)
    assert(this.SettingsVersion >= 17, "Display modes require schema 17")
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
    assert(this.SettingsVersion >= 17, "Group summaries require schema 17")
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
    assert(this.SettingsVersion >= 17, "Group icons require schema 17")
    ValidateGroupPresentation({ icon = icon, iconColor = color }, "Group icon")
    local rule = this.GetRuntimeRules()[ruleName]
    assert(rule ~= nil, "Unknown group: " .. tostring(ruleName))
    if rule.icon == icon and this.SavedValuesEqual(rule.iconColor, color)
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
    assert(this.SettingsVersion >= 17, "Group icons require schema 17")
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
    if this.SettingsVersion >= 17 and flagKey == "group" then
        local defaults = GetDisplayDefaults(GetBaseline(ruleName))
        local grouped = value
        if grouped == nil then grouped = defaults.group end
        this.SetRuleDisplayMode(ruleName, grouped and "grouped" or "ungrouped")
        return
    end
    local layoutRule
    if this.SettingsVersion >= 17 and flagKey == "isExpanded" then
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
    for _, orders in pairs(this.GetAutoCategoryProfile().autoCategoryOrder.contexts) do
        for _, mode in ipairs({ "display", "matching" }) do
            for index = #orders[mode], 1, -1 do
                if orders[mode][index] == "ic:" .. ruleName then table.remove(orders[mode], index) end
            end
        end
        orders.displayPositions["ic:" .. ruleName] = nil
        orders.hidden["ic:" .. ruleName] = nil
    end
    if this.SettingsVersion >= 17 then
        local order = this.GetPanelSettings("Currency").summaryOrder
        for index = #order, 1, -1 do
            if order[index] == "group:" .. ruleName then table.remove(order, index) end
        end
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
    trackerContextRevision = trackerContextRevision + 1
    this.AutoCategoryIntegration.OnRuleMutation("reset", ruleName)
end

------------------------------------------------------------------
-- Profile Copying Logic
------------------------------------------------------------------
function this.GetSavedAccountProfiles()
    local saved = _G[this.SettingsName]
    assert(type(saved) == "table" and type(saved.Default) == "table", "Saved profile namespace is unavailable")
    local account = saved.Default[GetDisplayName()]
    assert(type(account) == "table", "Current account's saved profiles are unavailable")
    return account
end

function this.CopyProfile(sourceKey)
    assert(type(sourceKey) == "string" and sourceKey ~= "", "Profile source key must be a non-empty string")
    local sourceBlock = this.GetSavedAccountProfiles()[sourceKey]

    if sourceBlock == nil then return false end
    local context = "Imported profile " .. sourceKey
    assert(type(sourceBlock) == "table", context .. " must be a table")
    local destination = this.GetSettingsProfile()
    assert(sourceBlock ~= destination and sourceBlock.trackedRules ~= destination.trackedRules,
        "Cannot copy a profile onto itself")
    assert(sourceBlock.itemListInitialized ~= false, "Cannot copy an uninitialized character profile")
    if sourceBlock.trackedRules ~= nil then
        ValidateSavedRules(sourceBlock.trackedRules, context .. ".trackedRules", this.SettingsVersion >= 17)
    end
    if not ValidateAutoCategoryBoundary(sourceBlock, context) then return false end
    if sourceBlock.trackedItems ~= nil then
        CheckTrackedItems(sourceBlock.trackedItems, context .. ".trackedItems")
    end
    this.AutoCategoryIntegration.SetTTCViewEnabled(false)
    CopyItemListProfile(sourceBlock, destination)
    this.InvalidateRuleCache()
    trackerContextRevision = trackerContextRevision + 1
    this.AutoCategoryIntegration.OnProfileChanged()
    this.StartTrackerMarkerPolling()
    return true
end

function this.SavedValuesEqual(left, right)
    if type(left) ~= type(right) then return false end
    if type(left) ~= "table" then return left == right end
    for key, value in pairs(left) do
        if not this.SavedValuesEqual(value, right[key]) then return false end
    end
    for key in pairs(right) do if left[key] == nil then return false end end
    return true
end

function this.CaptureEditorState(panel, contextKey, mode)
    local profile = this.GetSettingsProfile()
    if panel == "currencies" then
        local settings = profile.PanelSettings.Currency
        local snapshot = { currencyPreferences = {}, capacityPreferences = {} }
        for _, name in ipairs({ "currencyPreferences", "capacityPreferences" }) do
            for key, preference in pairs(settings[name]) do
                local saved = {}
                for _, field in ipairs({ "showCompact", "order", "notify", "notifyChat", "notifyHud" }) do
                    saved[field] = preference[field]
                end
                if name == "currencyPreferences" and preference.locations ~= nil then
                    saved.locations = {}
                    for location, value in pairs(preference.locations) do
                        saved.locations[location] = { hidden = value.hidden, order = value.order }
                    end
                end
                snapshot[name][key] = saved
            end
        end
        if this.SettingsVersion >= 17 then
            snapshot.summaryOrder = CopySavedValue(settings.summaryOrder)
            snapshot.groupSummaries = {}
            for key, rule in pairs(profile.trackedRules) do
                if rule.summary then snapshot.groupSummaries[key] = CopySavedValue(rule.summary) end
            end
        end
        return snapshot
    end
    if panel == "autocategory" then
        local contextOrder = profile.autoCategoryOrder.contexts[contextKey]
        return { order = CopySavedValue(contextOrder[mode]), hidden = CopySavedValue(contextOrder.hidden),
            displayPositions = CopySavedValue(contextOrder.displayPositions) }
    end
    assert(panel == "items" or panel == "groups", "Unknown editor snapshot scope")
    local snapshot = {
        trackedRules = CopySavedValue(profile.trackedRules),
        autoCategoryOrder = CopySavedValue(profile.autoCategoryOrder),
        autoCategorySetupComplete = profile.autoCategorySetupComplete,
    }
    if panel == "groups" and this.SettingsVersion >= 17 then
        snapshot.summaryGroups = {}
        for index, reference in ipairs(profile.PanelSettings.Currency.summaryOrder) do
            if reference:sub(1, 6) == "group:" then
                snapshot.summaryGroups[#snapshot.summaryGroups + 1] = { index = index, reference = reference }
            end
        end
    end
    if panel == "items" then
        snapshot.trackedItems = CopySavedValue(profile.trackedItems)
        for _, key in ipairs({ "filterShow", "filterNotify", "filterMute", "filterUntracked", "filterCraftbag" }) do
            snapshot[key] = profile[key]
        end
    end
    return snapshot
end

function this.RestoreEditorState(panel, snapshot, contextKey, mode)
    local profile = this.GetSettingsProfile()
    if panel == "currencies" then
        local candidate = CopySavedValue(profile.PanelSettings)
        local settings = candidate.Currency
        for _, name in ipairs({ "currencyPreferences", "capacityPreferences" }) do
            local preferences, saved = settings[name], snapshot[name]
            local keys = {}
            for key in pairs(preferences) do keys[key] = true end
            for key in pairs(saved) do keys[key] = true end
            for key in pairs(keys) do
                local preference = preferences[key] or {}
                local source = saved[key] or {}
                for _, field in ipairs({ "showCompact", "order", "notify", "notifyChat", "notifyHud" }) do
                    preference[field] = source[field]
                end
                if name == "currencyPreferences" then
                    local locations = preference.locations or {}
                    local sourceLocations = source.locations or {}
                    local locationKeys = {}
                    for location in pairs(locations) do locationKeys[location] = true end
                    for location in pairs(sourceLocations) do locationKeys[location] = true end
                    for location in pairs(locationKeys) do
                        local value = locations[location] or {}
                        local original = sourceLocations[location] or {}
                        value.hidden, value.order = original.hidden, original.order
                        locations[location] = next(value) and value or nil
                    end
                    preference.locations = next(locations) and locations or nil
                end
                preferences[key] = next(preference) and preference or nil
            end
        end
        local candidateRules
        if this.SettingsVersion >= 17 then
            settings.summaryOrder = CopySavedValue(snapshot.summaryOrder)
            candidateRules = CopySavedValue(profile.trackedRules)
            for key, rule in pairs(candidateRules) do
                rule.summary = nil
                PruneRule(candidateRules, key)
            end
            for key, summary in pairs(snapshot.groupSummaries) do
                assert(candidateRules[key] or this.preLoadedRulesets[key],
                    "Undo summary references an unknown group: " .. key)
                if candidateRules[key] == nil then candidateRules[key] = {} end
                candidateRules[key].summary = CopySavedValue(summary)
            end
            ValidateSavedRules(candidateRules, "Undo candidate.trackedRules", true)
            local candidateProfile = CopyValues(profile)
            candidateProfile.PanelSettings = candidate
            candidateProfile.trackedRules = candidateRules
            ValidateSummaryProfile(candidateProfile, "Undo candidate")
        end
        ValidatePanelSettings(candidate, "Undo candidate.PanelSettings", true)
        profile.PanelSettings.Currency.currencyPreferences = settings.currencyPreferences
        profile.PanelSettings.Currency.capacityPreferences = settings.capacityPreferences
        if this.SettingsVersion >= 17 then
            profile.PanelSettings.Currency.summaryOrder = settings.summaryOrder
            profile.trackedRules = candidateRules
            this.InvalidateRuleCache()
            this.TrackingSnapshot.UpdateConsumers()
            this.InitializeCurrencyGridColumns()
        end
        this.SeedCurrencyNotificationBaselines()
        this.RefreshCurrencyPanel()
        this.UpdateEventRegistry()
        return true
    end
    local candidate = CopyValues(profile)
    local overrides
    if panel == "autocategory" then
        candidate.autoCategoryOrder = CopySavedValue(profile.autoCategoryOrder)
        local restored = candidate.autoCategoryOrder.contexts[contextKey]
        restored[mode] = CopySavedValue(snapshot.order)
        restored.hidden = CopySavedValue(snapshot.hidden)
        restored.displayPositions = CopySavedValue(snapshot.displayPositions)
        overrides = { [contextKey] = restored }
    else
        for key, value in pairs(snapshot) do
            if key ~= "summaryGroups" then candidate[key] = CopySavedValue(value) end
        end
        if panel == "groups" and this.SettingsVersion >= 17 then
            candidate.PanelSettings = CopySavedValue(profile.PanelSettings)
            local order = {}
            for _, reference in ipairs(candidate.PanelSettings.Currency.summaryOrder) do
                if reference:sub(1, 6) ~= "group:" then order[#order + 1] = reference end
            end
            for _, entry in ipairs(snapshot.summaryGroups) do
                table.insert(order, math.min(entry.index, #order + 1), entry.reference)
            end
            candidate.PanelSettings.Currency.summaryOrder = order
            ValidateSummaryProfile(candidate, "Undo candidate")
        end
        candidate.autoCategorySetupComplete = snapshot.autoCategorySetupComplete
        overrides = candidate.autoCategoryOrder.contexts
    end
    ValidateSavedRules(candidate.trackedRules, "Undo candidate.trackedRules")
    CheckTrackedItems(candidate.trackedItems, "Undo candidate.trackedItems")
    CheckAutoCategoryOrder(candidate.autoCategoryOrder, "Undo candidate.autoCategoryOrder", candidate.trackedRules)
    if this.AutoCategoryIntegration.IsEditorActive() then
        local rules = this.GetRuntimeRules(candidate.trackedRules, candidate.fcoTestGroupsCreated)
        for key, order in pairs(overrides) do
            local available = {}
            for _, row in ipairs(this.AutoCategoryIntegration.ResolveAutoCategoryOrder(key, { mode = "display" })) do
                available[row.reference] = true
            end
            for _, orderMode in ipairs({ "display", "matching" }) do
                for _, reference in ipairs(order[orderMode]) do
                    if reference:sub(1, 3) == "ac:" and not available[reference] then
                        this.Utils.UserError("A category in the opening state no longer exists. Close and reopen the editor.",
                            "Undo changes unavailable")
                        return false
                    end
                end
            end
        end
        local prepared = this.AutoCategoryIntegration.PreflightAutoCategory(overrides, rules)
        if not prepared then return false end
        this.AutoCategoryIntegration.ProjectAutoCategory(prepared)
        candidate.autoCategoryOrder = prepared.order
    end
    if panel ~= "autocategory" then
        profile.trackedRules = candidate.trackedRules
        profile.autoCategorySetupComplete = candidate.autoCategorySetupComplete
        if panel == "groups" and this.SettingsVersion >= 17 then
            profile.PanelSettings.Currency.summaryOrder = candidate.PanelSettings.Currency.summaryOrder
        end
        if panel == "items" then
            profile.trackedItems = candidate.trackedItems
            for _, key in ipairs({ "filterShow", "filterNotify", "filterMute", "filterUntracked", "filterCraftbag" }) do
                profile[key] = candidate[key]
            end
        end
    end
    profile.autoCategoryOrder = candidate.autoCategoryOrder
    this.InvalidateRuleCache()
    trackerContextRevision = trackerContextRevision + 1
    if this.SettingsVersion >= 17 then
        this.TrackingSnapshot.UpdateConsumers()
        this.InitializeCurrencyGridColumns()
    end
    this.UpdateEventRegistry()
    this.RefreshItemTrackerPanel()
    if panel == "groups" and this.SettingsVersion >= 17 then this.RefreshCurrencyPanel() end
    return true
end

------------------------------------------------------------------
-- Pattern Compilation & Matching
------------------------------------------------------------------
CompilePatterns = function(patterns)
    local compiled = {}
    for _, pattern in ipairs(patterns) do
        if pattern ~= "" then
            local cleaned = pattern:lower()
            if cleaned:find("*", 1, true) then
                local p = cleaned:gsub("([%^%$%(%)%%%.%[%+%-%?])", "%%%1")
                p = p:gsub("%*", ".*")
                table.insert(compiled, "^" .. p .. "$")
            else
                local p = cleaned:gsub("([%^%$%(%)%%%.%[%+%-%?])", "%%%1")
                table.insert(compiled, p)
            end
        end
    end
    return compiled
end

function this.ItemMatchesCompiledRule(lowerName, rule, bagId, slotIndex, markerAnswers, filterFacts)
    if lowerName == nil or rule.isInactive then return false end
    local conditions = rule.markerConditions
    local itemFilters = rule.itemFilters
    if itemFilters then
        assert(filterFacts ~= nil, "Item filter matching requires the item's fact context")
    end
    if conditions then
        assert(type(bagId) == "number" and type(slotIndex) == "number",
            "FCO group matching requires the item's bag and slot")
    end
    local supportsMarkers = bagId == BAG_BACKPACK or bagId == BAG_BANK or bagId == BAG_SUBSCRIBER_BANK
    if conditions and markerAnswers == nil and supportsMarkers then
        local ids, seen = {}, {}
        for _, list in ipairs({ conditions.include, conditions.exclude }) do
            for _, markerId in ipairs(list) do
                if not seen[markerId] then
                    seen[markerId] = true
                    ids[#ids + 1] = markerId
                end
            end
        end
        local _, answers = this.FCOItemSaver.ReadMarkers(ids, bagId, slotIndex)
        markerAnswers = answers
    end
    local included = false
    for _, pattern in ipairs(rule.compiledPatterns) do
        if lowerName:match(pattern) ~= nil then
            included = true
            break
        end
    end
    if not included and conditions and supportsMarkers then
        for _, markerId in ipairs(conditions.include) do
            if markerAnswers[markerId] then included = true; break end
        end
    end
    if not included and rule.slotMatcher and (rule.markerId == nil or supportsMarkers) then
        if markerAnswers ~= nil and rule.markerId ~= nil and markerAnswers[rule.markerId] ~= nil then
            included = markerAnswers[rule.markerId]
        else
            assert(type(bagId) == "number" and type(slotIndex) == "number",
                "FCO group matching requires the item's bag and slot")
            included = rule.slotMatcher(bagId, slotIndex)
        end
        assert(type(included) == "boolean", "FCO slot matcher must return a boolean")
    end
    if not included and itemFilters then
        for _, condition in ipairs(itemFilters.include) do
            if this.ItemFilters.Evaluate(condition, filterFacts) == true then included = true; break end
        end
    end
    if not included then return false end

    for _, pattern in ipairs(rule.compiledExcludedPatterns) do
        if lowerName:match(pattern) ~= nil then return false end
    end
    if conditions and supportsMarkers then
        for _, markerId in ipairs(conditions.exclude) do
            if markerAnswers[markerId] then return false end
        end
    end
    if itemFilters then
        for _, condition in ipairs(itemFilters.exclude) do
            if this.ItemFilters.Evaluate(condition, filterFacts) ~= false then return false end
        end
    end
    return true
end

function this.ItemMatchesRuntimeRule(itemLink, rule, bagId, slotIndex)
    if rule.isInactive then return false end
    local name = GetItemLinkName(itemLink)
    if not name then return false end
    local facts = rule.itemFilters and this.ItemFilters.NewFacts(itemLink, bagId, slotIndex) or nil
    return this.ItemMatchesCompiledRule(name:lower(), rule, bagId, slotIndex, nil, facts)
end

function this.ItemMatchesRule(itemLink, pattern)
    local name = GetItemLinkName(itemLink)
    if not name then return false end
    local compiled = CompilePatterns({pattern})
    if not compiled[1] then return false end
    return name:lower():match(compiled[1]) ~= nil
end

function this.ItemMatchesAnyRule(itemLink, patterns)
    if not patterns then return false end
    for _, pattern in ipairs(patterns) do
        if this.ItemMatchesRule(itemLink, pattern) then
            return true
        end
    end
    return false
end

------------------------------------------------------------------
-- Update Display List
------------------------------------------------------------------

function this.GetTrackedItemCount(itemId)
    if not itemId then return 0 end

    local bagList = { BAG_BACKPACK }
    if IsESOPlusSubscriber() then
        table.insert(bagList, BAG_VIRTUAL)
    end

    local contents = this.InventoryScanner.GetBagContents(bagList, function(item)
        return item.itemId == itemId
    end)

    local total = 0
    for _, item in ipairs(contents) do
        total = total + item.count
    end

    return total
end

function this.HandleTrackedItemInventoryUpdate(bagId, slotIndex, stackCountChange)
    if bagId ~= BAG_BACKPACK and bagId ~= BAG_VIRTUAL then return end

    local itemId = GetItemId(bagId, slotIndex)
    if not itemId or itemId <= 0 then return end

    local itemLink = GetItemLink(bagId, slotIndex)
    if not itemLink or itemLink == "" then return end

    local trackedList = this.GetActiveTrackedItems()
    local trackedRules = this.GetRuntimeRules()
    
    local targetData = trackedList[itemId]
    local notifyChat, notifyHud = false, false
    if targetData then
        local display = this.ResolveItemDisplay(targetData.display)
        notifyChat, notifyHud = display.notifyChat, display.notifyHud
    end
    for ruleName, ruleData in pairs(trackedRules) do
        local display = ruleData.display
        if (ruleName == "miscellaneous" or not display.isHidden)
            and display.notify and this.ItemMatchesRuntimeRule(itemLink, ruleData, bagId, slotIndex) then
            notifyChat = notifyChat or display.notifyChat
            notifyHud = notifyHud or display.notifyHud
        end
    end

    if notifyChat or notifyHud then
        local currentCount = this.GetTrackedItemCount(itemId)
        local gained = (stackCountChange and stackCountChange > 0) and stackCountChange or 0

        if gained <= 0 then
            local previousCount = itemCountsCache[itemId] or currentCount
            gained = currentCount - previousCount
        end

        if gained > 0 and not this.IsItemTransferNotificationSuppressed() then
		
			local formattedCount = this.Utils.FormatBigNumber(currentCount)
			local currentString = tostring(currentCount)

			local messageText = (formattedCount == currentString) and "You now have" or "You have about "

			local hud = string.format("Gained %d x %s. %s %s.", gained, itemLink, messageText, formattedCount)
			local chat = string.format("%d x %s (%s total)", gained, itemLink, currentString)

            this.Utils.UserWarning(notifyChat and chat or nil, notifyHud and hud or nil, true)
        end

        itemCountsCache[itemId] = currentCount
    end
end

function this.HasTrackedItemNotifications()
    for _, item in pairs(this.GetActiveTrackedItems()) do
        if this.ResolveItemDisplay(item.display).notify then return true end
    end
    for key, rule in pairs(this.GetRuntimeRules()) do
        if (key == "miscellaneous" or not rule.display.isHidden) and rule.display.notify then return true end
    end
    return false
end

------------------------------------------------------------------
-- Internal Helpers & Scan Engine
------------------------------------------------------------------
local function addToRuleIndex(ruleIndex, ruleIndexSets, ruleName, itemId)
    if ruleIndexSets then
        if ruleIndexSets[ruleName][itemId] then return end
        ruleIndexSets[ruleName][itemId] = true
        ruleIndex[ruleName] = ruleIndex[ruleName] or {}
        table.insert(ruleIndex[ruleName], itemId)
        return
    end

    local list = ruleIndex[ruleName]
    if list then
        for _, id in ipairs(list) do
            if id == itemId then return end
        end
    else
        list = {}
        ruleIndex[ruleName] = list
    end
    table.insert(list, itemId)
end

local function findMatchingRulesCompiled(lowerName, compiledRules, itemData)
    local matchedRules = {}
    if lowerName == nil then return matchedRules end
    local markerIds, seen = {}, {}
    for _, rule in pairs(compiledRules) do
        if not rule.isInactive and rule.markerConditions then
            for _, list in ipairs({ rule.markerConditions.include, rule.markerConditions.exclude }) do
                for _, markerId in ipairs(list) do
                    if not seen[markerId] then
                        seen[markerId] = true
                        markerIds[#markerIds + 1] = markerId
                    end
                end
            end
        end
    end
    local markerAnswers
    if #markerIds > 0 and (itemData.bagId == BAG_BACKPACK or itemData.bagId == BAG_BANK
        or itemData.bagId == BAG_SUBSCRIBER_BANK) then
        local _
        _, markerAnswers = this.FCOItemSaver.ReadMarkers(markerIds, itemData.bagId, itemData.slotIndex)
    end
    local filterFacts
    for ruleName, rule in pairs(compiledRules) do
        if rule.itemFilters and not rule.isInactive and filterFacts == nil then
            filterFacts = this.ItemFilters.NewFacts(itemData.link, itemData.bagId, itemData.slotIndex)
        end
        if this.ItemMatchesCompiledRule(lowerName, rule, itemData.bagId, itemData.slotIndex, markerAnswers, filterFacts) then
            matchedRules[ruleName] = true
        end
    end
    return matchedRules
end

local function hasAnyMatch(matchedRules)
    for _ in pairs(matchedRules) do return true end
    return false
end

local function updateItemCounts(itemRecord, count, isBank)
    if not isBank then
        itemRecord.bagCount = itemRecord.bagCount + count
    end
    itemRecord.bankCount = itemRecord.bankCount + count
end

local function registerItemRules(itemRecord, groups, ruleIndex, ruleIndexSets, matchedRules, itemData, isBank)
    for ruleName in pairs(matchedRules) do
        itemRecord.matchedRules[ruleName] = true
        addToRuleIndex(ruleIndex, ruleIndexSets, ruleName, itemData.itemId)

        if groups then
            local group = groups[ruleName]
            local groupItem = group.items[itemData.itemId]
            if not groupItem then
                groupItem = {
                    itemId = itemData.itemId,
                    link = itemData.link,
                    icon = itemData.icon or GetItemLinkIcon(itemData.link),
                    bagCount = 0,
                    bankCount = 0,
                }
                group.items[itemData.itemId] = groupItem
            end
            updateItemCounts(groupItem, itemData.count, isBank)
            updateItemCounts(group, itemData.count, isBank)
        end
    end
end

local function recordMatchedItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
    matchedRules, itemData, isBank)
    local itemId = itemData.itemId
    local link = itemData.link
    local isTracked = trackedItems and trackedItems[itemId] ~= nil

    if not isTracked and not hasAnyMatch(matchedRules) then return end

    if not masterItems[itemId] then
        masterItems[itemId] = {
            itemId = itemId,
            link = link,
            icon = itemData.icon or GetItemLinkIcon(link),
            bagCount = 0,
            bankCount = 0,
            matchedRules = {},
        }
    end

    local itemRecord = masterItems[itemId]
    updateItemCounts(itemRecord, itemData.count, isBank)
    registerItemRules(itemRecord, groups, ruleIndex, ruleIndexSets, matchedRules, itemData, isBank)
end

local function evaluateAndRecordItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
    compiledRules, itemData, isBank, diagnostic)
    if diagnostic and diagnostic.Checkpoint then diagnostic.Checkpoint() end
    local itemName = diagnostic and diagnostic.GetName(itemData.link) or GetItemLinkName(itemData.link)
    local lowerName = itemName and (diagnostic and diagnostic.NormalizeName(itemName) or itemName:lower())
    local matchedRules = findMatchingRulesCompiled(lowerName, compiledRules, itemData)
    recordMatchedItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
        matchedRules, itemData, isBank)
end

local function addRescuePassForTrackedItems(masterItems, trackedItems)
    if not trackedItems then return end
    
    for itemId, data in pairs(trackedItems) do
        if not masterItems[itemId] then
            masterItems[itemId] = {
                itemId = itemId,
                link = data.link,
                icon = data.icon or GetItemLinkIcon(data.link),
                bagCount = 0,
                bankCount = 0,
                matchedRules = {},
            }
        end
    end
end

local function BuildMasterItemList(trackedItems, activeRules, bagIdList, collectGroupBookkeeping,
    diagnostic, groupSlotLists, prepareIndexedGroups)
    assert(type(collectGroupBookkeeping) == "boolean", "collectGroupBookkeeping must be a boolean")
    local masterItems = {}
    local groups = collectGroupBookkeeping and {} or nil
    local ruleIndex = {}
    local ruleIndexSets = collectGroupBookkeeping and {} or nil

    local compiledRules = {}
    for ruleName, ruleData in pairs(activeRules) do
        if diagnostic and diagnostic.Checkpoint then diagnostic.Checkpoint() end
        assert(type(ruleData.compiledPatterns) == "table", "Rule " .. ruleName .. " is missing compiledPatterns")
        assert(type(ruleData.compiledExcludedPatterns) == "table",
            "Rule " .. ruleName .. " is missing compiledExcludedPatterns")
        compiledRules[ruleName] = {
            compiledPatterns = ruleData.compiledPatterns,
            compiledExcludedPatterns = ruleData.compiledExcludedPatterns,
            slotMatcher = ruleData.slotMatcher,
            markerKey = ruleData.markerKey,
            markerId = ruleData.markerId,
            markerConditions = ruleData.markerConditions,
            itemFilters = ruleData.itemFilters,
            isInactive = ruleData.isInactive,
        }
        if collectGroupBookkeeping then
            groups[ruleName] = {
                displayName = ruleData.displayName,
                items = {},
                bagCount = 0,
                bankCount = 0,
            }
            ruleIndexSets[ruleName] = {}
        end
    end

    local indexed = groupSlotLists ~= nil or prepareIndexedGroups == true
    local capturedBags = indexed and {}
    for _, bagId in ipairs(bagIdList) do
        local isBank = (bagId ~= BAG_BACKPACK)
        local contents = this.InventoryScanner.GetBagContents({ bagId }, nil, diagnostic and diagnostic.Checkpoint)
        if diagnostic then diagnostic.OnBagRead(bagId, contents) end
        if indexed then
            capturedBags[bagId] = contents
        else
            for _, itemData in ipairs(contents) do
                evaluateAndRecordItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
                    compiledRules, itemData, isBank, diagnostic)
            end
        end
    end

    if indexed then
        if prepareIndexedGroups then groupSlotLists = diagnostic.PrepareGroupSlotLists(compiledRules) end
        local matches = diagnostic.MatchIndexedGroups(compiledRules, groupSlotLists)
        for _, bagId in ipairs(bagIdList) do
            for _, itemData in ipairs(capturedBags[bagId]) do
                if diagnostic.Checkpoint then diagnostic.Checkpoint() end
                if diagnostic.CaptureSlot then diagnostic.CaptureSlot(itemData, matches[itemData]) end
                recordMatchedItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
                    matches[itemData], itemData, bagId ~= BAG_BACKPACK)
            end
        end
    end

    addRescuePassForTrackedItems(masterItems, trackedItems, diagnostic and diagnostic.Checkpoint)

    return {
        items = masterItems,
        groups = groups,
        ruleIndex = ruleIndex,
    }
end

function this.GetMasterItemList(trackedItems, activeRules, bagIdList)
    return this.TrackingSnapshot.GetPreparedMasterItemList(trackedItems, activeRules, bagIdList)
end

function this.GetMasterItemListForPreparedMatchingDiagnostics(trackedItems, activeRules, bagIdList, diagnostic)
    assert(type(diagnostic) == "table" and type(diagnostic.PrepareGroupSlotLists) == "function"
        and type(diagnostic.MatchIndexedGroups) == "function" and type(diagnostic.OnBagRead) == "function",
        "Prepared matching requires its complete scan context")
    local slotIndex = { bagIds = {}, bags = {}, ruleNames = {}, markerIds = diagnostic.markerIds }
    for index, bagId in ipairs(bagIdList) do
        slotIndex.bagIds[index] = bagId
        slotIndex.bags[bagId] = { order = {}, ordered = {}, slots = {} }
    end
    for ruleKey in pairs(activeRules) do slotIndex.ruleNames[ruleKey] = true end
    local capture = diagnostic.CaptureSlot
    diagnostic.CaptureSlot = function(item, matchedRules)
        capture(item, matchedRules, slotIndex)
    end
    local snapshot = BuildMasterItemList(trackedItems, activeRules, bagIdList, true,
        diagnostic, nil, true)
    return snapshot, slotIndex
end

function this.GetMasterItemListWithoutGroupBookkeepingForPerformanceTest(trackedItems, activeRules, bagIdList)
    return BuildMasterItemList(trackedItems, activeRules, bagIdList, false)
end

function this.EvaluateTrackerSlot(bagId, slotIndex, activeRules)
    local itemData = this.InventoryScanner.ReadSlot(bagId, slotIndex)
    if not itemData then return nil end
    local itemName = GetItemLinkName(itemData.link)
    local lowerName = itemName and itemName:lower()
    return {
        itemData = itemData,
        matchedRules = findMatchingRulesCompiled(lowerName, activeRules, itemData),
    }
end

function this.BuildTrackerSnapshotFromSlotIndex(slotIndex, trackedItems, activeRules)
    local masterItems, groups, ruleIndex, ruleIndexSets = {}, {}, {}, {}
    for ruleName, ruleData in pairs(activeRules) do
        assert(slotIndex.ruleNames[ruleName], "Slot index was not evaluated for rule " .. ruleName)
        groups[ruleName] = {
            displayName = ruleData.displayName,
            items = {},
            bagCount = 0,
            bankCount = 0,
        }
        ruleIndexSets[ruleName] = {}
    end
    for _, bagId in ipairs(slotIndex.bagIds) do
        local bag = slotIndex.bags[bagId]
        for _, slot in ipairs(bag.order) do
            local record = bag.slots[slot]
            if record then
                local matched = {}
                for ruleName in pairs(record.matchedRules) do
                    if activeRules[ruleName] and not activeRules[ruleName].isInactive then
                        matched[ruleName] = true
                    end
                end
                recordMatchedItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
                    matched, record.itemData, bagId ~= BAG_BACKPACK)
            end
        end
    end
    addRescuePassForTrackedItems(masterItems, trackedItems)
    return { items = masterItems, groups = groups, ruleIndex = ruleIndex }
end

function this.GetTrackerBagIdList()
    local bagIdList = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }
    if IsESOPlusSubscriber() then
        table.insert(bagIdList, BAG_VIRTUAL)
    end
    return bagIdList
end
