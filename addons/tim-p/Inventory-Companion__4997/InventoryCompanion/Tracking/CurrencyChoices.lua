-- Tracking/CurrencyChoices.lua
-- What the player chose to show in the Summary panel, and in which order.
local this = InventoryCompanion

local CAPACITIES = {
    bag = {
        name = "Backpack",
        texture = "EsoUI/Art/Tooltips/icon_bag.dds",
    },
    bank = {
        name = "Bank",
        texture = "EsoUI/Art/Tooltips/icon_bank.dds",
    },
}

local malformedPreferenceWarnings = {}

local function WarnMalformedPreference(message)
    if malformedPreferenceWarnings[message] then return end
    malformedPreferenceWarnings[message] = true
    d("[InventoryCompanion] Ignoring malformed currency preference: " .. message)
end

-- Saved variables persist across addon versions and can be edited externally, so validate this
-- input boundary; warn and recover only the affected preference tables, preserving other settings.
local function EnsurePreferences()
    if type(this.GetPanelSettings("Currency").currencyPreferences) ~= "table" then
        if this.GetPanelSettings("Currency").currencyPreferences ~= nil then
            WarnMalformedPreference("currencyPreferences must be a table")
        end
        this.GetPanelSettings("Currency").currencyPreferences = {}
    end
    if type(this.GetPanelSettings("Currency").capacityPreferences) ~= "table" then
        if this.GetPanelSettings("Currency").capacityPreferences ~= nil then
            WarnMalformedPreference("capacityPreferences must be a table")
        end
        this.GetPanelSettings("Currency").capacityPreferences = {}
    end
end

local function GetCurrencyLocationPreference(currencyType, location, create)
    local currencyPreferences = this.GetPanelSettings("Currency").currencyPreferences
    local currencyPreference = currencyPreferences[currencyType]
    if type(currencyPreference) ~= "table" then
        if currencyPreference ~= nil then
            WarnMalformedPreference(string.format("currencyPreferences[%s] must be a table", tostring(currencyType)))
        end
        if not create then return nil end
        currencyPreference = { notifyChat = false, notifyHud = false }
        currencyPreferences[currencyType] = currencyPreference
    end

    local locations = currencyPreference.locations
    if type(locations) ~= "table" then
        if locations ~= nil then
            WarnMalformedPreference(string.format("currencyPreferences[%s].locations must be a table", tostring(currencyType)))
        end
        if not create then return nil end
        locations = {}
        currencyPreference.locations = locations
    end

    local locationPreference = locations[location]
    if type(locationPreference) ~= "table" then
        if locationPreference ~= nil then
            WarnMalformedPreference(string.format("currency preference location %s for ID %s must be a table", tostring(location), tostring(currencyType)))
        end
        if not create then return nil end
        locationPreference = {}
        locations[location] = locationPreference
    end
    return locationPreference
end

local function GetCapacityPreference(resourceKey, create)
    local preferences = this.GetPanelSettings("Currency").capacityPreferences
    local preference = preferences[resourceKey]
    if type(preference) ~= "table" then
        if preference ~= nil then
            WarnMalformedPreference("capacityPreferences." .. resourceKey .. " must be a table")
        end
        if not create then return nil end
        preference = { notifyChat = false, notifyHud = false }
        preferences[resourceKey] = preference
    end
    return preference
end

local function GetCurrencyPreference(currencyType, create)
    local currencyPreferences = this.GetPanelSettings("Currency").currencyPreferences
    local preference = currencyPreferences[currencyType]
    if type(preference) ~= "table" then
        if preference ~= nil then
            WarnMalformedPreference(string.format("currencyPreferences[%s] must be a table", tostring(currencyType)))
        end
        if not create then return nil end
        preference = { notifyChat = false, notifyHud = false }
        currencyPreferences[currencyType] = preference
    end
    return preference
end

local function IsResourceVisible(entry)
    if entry.kind == "currency" then
        local preference = GetCurrencyLocationPreference(entry.currencyType, entry.location, false)
        if preference and preference.hidden ~= nil and type(preference.hidden) ~= "boolean" then
            WarnMalformedPreference("hidden flag for " .. entry.key .. " must be boolean")
        end
        return not (preference and preference.hidden == true)
    end

    local preference = GetCapacityPreference(entry.resourceKey, false)
    if preference and preference.showCompact ~= nil and type(preference.showCompact) ~= "boolean" then
        WarnMalformedPreference("compact visibility flag for " .. entry.key .. " must be boolean")
    end
    return not (preference and preference.showCompact == false)
end

local function IsCurrencySettingsRowVisible(currencyType)
    local preference = GetCurrencyPreference(currencyType, false)
    if preference and preference.showCompact ~= nil then
        if type(preference.showCompact) ~= "boolean" then
            WarnMalformedPreference("compact visibility flag for currency:" .. tostring(currencyType) .. " must be boolean")
        else
            return preference.showCompact
        end
    end

    for _, location in ipairs({ CURRENCY_LOCATION_CHARACTER, CURRENCY_LOCATION_BANK, CURRENCY_LOCATION_ACCOUNT }) do
        local locationPreference = GetCurrencyLocationPreference(currencyType, location, false)
        if not (locationPreference and locationPreference.hidden == true) then
            return true
        end
    end
    return false
end

local function GetResourceEntries()
    local entries = {}
    local discoveryIndex = 0

    for _, currencyType in ipairs(this.GetCurrencyList()) do
        local summary = this.GetInfo(currencyType)
        assert(summary, "Discovered currency is missing summary information")
        local locations = {}
        if summary.isAccountWide then
            locations[1] = CURRENCY_LOCATION_ACCOUNT
        else
            locations[1] = CURRENCY_LOCATION_CHARACTER
            if summary.canBeStoredInBank then
                locations[2] = CURRENCY_LOCATION_BANK
            end
        end

        for _, location in ipairs(locations) do
            local info = this.GetInfoAtLocation(currencyType, location)
            assert(info, "Discovered currency is missing location information")
            discoveryIndex = discoveryIndex + 1
            table.insert(entries, {
                kind = "currency",
                currencyType = currencyType,
                location = location,
                name = info.name,
                locationName = info.locationName,
                amount = info.amount,
                cap = info.cap,
                texture = info.keyboardTexture,
                discoveryIndex = discoveryIndex,
                key = string.format("currency:%d:%d", currencyType, location),
            })
        end
    end

    for _, resourceKey in ipairs({ "bag", "bank" }) do
        local capacity = CAPACITIES[resourceKey]
        discoveryIndex = discoveryIndex + 1
        table.insert(entries, {
            kind = "capacity",
            resourceKey = resourceKey,
            name = capacity.name,
            texture = capacity.texture,
            discoveryIndex = discoveryIndex,
            key = "capacity:" .. resourceKey,
        })
    end

    local order = this.GetPanelSettings("Currency").summaryOrder
    local summaryIndices = {}
    for index, key in ipairs(order) do summaryIndices[key] = index end
    for _, entry in ipairs(entries) do
        local key = entry.kind == "currency" and "currency:" .. tostring(entry.currencyType) or entry.key
        if summaryIndices[key] == nil then
            order[#order + 1] = key
            summaryIndices[key] = #order
        end
    end
    for _, entry in ipairs(entries) do
        local key = entry.kind == "currency" and "currency:" .. tostring(entry.currencyType) or entry.key
        entry.order = assert(summaryIndices[key], "Missing Summary order reference: " .. key)
        entry.isVisible = IsResourceVisible(entry)
    end

    table.sort(entries, function(left, right)
        if left.order ~= right.order then
            return left.order < right.order
        elseif left.discoveryIndex ~= right.discoveryIndex then
            return left.discoveryIndex < right.discoveryIndex
        end
        return left.key < right.key
    end)

    for index, entry in ipairs(entries) do
        if entry.kind == "capacity" then
            if entry.resourceKey == "bag" then
                entry.amount = GetNumBagUsedSlots(BAG_BACKPACK)
                entry.cap = GetBagSize(BAG_BACKPACK)
            else
                entry.amount = GetNumBagUsedSlots(BAG_BANK) + GetNumBagUsedSlots(BAG_SUBSCRIBER_BANK)
                entry.cap = GetBagSize(BAG_BANK) + GetBagUseableSize(BAG_SUBSCRIBER_BANK)
            end
        end
    end
    return entries
end

local function GetSummaryEntries(entries)
    entries = entries or this.GetCurrencyPanelResourceEntries()
    local order = this.GetPanelSettings("Currency").summaryOrder
    local indices = {}
    for index, key in ipairs(order) do indices[key] = index end
    local rules = this.GetRuntimeRules()
    local missing = {}
    for key, rule in pairs(rules) do
        if rule.summary and not indices["group:" .. key] then
            missing[#missing + 1] = key
        end
    end
    table.sort(missing, function(a, b)
        local left, right = rules[a].displayName or a, rules[b].displayName or b
        return left == right and a < b or left < right
    end)
    for _, key in ipairs(missing) do
        order[#order + 1] = "group:" .. key
        indices["group:" .. key] = #order
    end
    for _, reference in ipairs(order) do
        local groupKey = reference:match("^group:(.+)$")
        if groupKey then
            local rule = rules[groupKey]
            if rule and not rule.display.isHidden and not rule.isInactive then
                entries[#entries + 1] = {
                    kind = "group", key = reference, groupKey = groupKey,
                    name = rule.displayName or groupKey, rule = rule,
                    summaryShow = rule.summary and rule.summary.show or nil,
                    isVisible = rule.summary ~= nil, order = indices[reference],
                    discoveryIndex = #entries + 1,
                }
            end
        end
    end
    table.sort(entries, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        if a.discoveryIndex ~= b.discoveryIndex then return a.discoveryIndex < b.discoveryIndex end
        return a.key < b.key
    end)
    return entries
end

local function InitializeCurrencyPanelPreferences()
    local isFirstInitialization = this.GetPanelSettings("Currency").currencyPreferences == nil
    EnsurePreferences()
    if not isFirstInitialization then return end

    -- Keep the existing currency set out by default; currencies discovered in later sessions have no preference and remain visible.
    for _, entry in ipairs(GetResourceEntries()) do
        if entry.kind == "currency" and entry.currencyType ~= CURT_MONEY then
            local preference = GetCurrencyPreference(entry.currencyType, true)
            preference.showCompact = false
            local locationPreference = GetCurrencyLocationPreference(entry.currencyType, entry.location, true)
            locationPreference.hidden = true
        end
    end
end

local function SetEntryPreference(entry, visible)
    if entry.kind == "currency" then
        local preference = GetCurrencyLocationPreference(entry.currencyType, entry.location, true)
        if visible then
            preference.hidden = nil
        else
            preference.hidden = true
        end
    else
        local preference = GetCapacityPreference(entry.resourceKey, true)
        if visible then
            preference.showCompact = nil
        else
            preference.showCompact = false
        end
    end
    entry.isVisible = visible
end

local function GetResourceSettingsRows(entries)
    local rows = {}
    local rowsByKey = {}

    for index, entry in ipairs(entries) do
        local rowKey = entry.kind == "currency"
            and string.format("currency:%d", entry.currencyType)
            or entry.key
        local row = rowsByKey[rowKey]
        if not row then
            row = {
                key = rowKey,
                kind = entry.kind,
                currencyType = entry.currencyType,
                resourceKey = entry.resourceKey,
                groupKey = entry.groupKey,
                name = entry.name,
                texture = entry.texture,
                entries = {},
                isVisible = false,
                discoveryIndex = index,
            }
            if entry.kind == "currency" then
                row.isVisible = IsCurrencySettingsRowVisible(entry.currencyType)
            else
                row.isVisible = entry.isVisible
            end
            rowsByKey[rowKey] = row
            table.insert(rows, row)
        end
        table.insert(row.entries, entry)
        if entry.order then
            row.orderIndex = row.orderIndex and math.min(row.orderIndex, entry.order) or entry.order
        end
        if entry.kind == "currency" and entry.location == CURRENCY_LOCATION_ACCOUNT then
            row.hasSelectedLocation = row.isVisible
        elseif entry.isVisible then
            row.hasSelectedLocation = true
        end
    end

    table.sort(rows, function(left, right)
        local leftOrder = left.orderIndex or math.huge
        local rightOrder = right.orderIndex or math.huge
        if leftOrder ~= rightOrder then
            return leftOrder < rightOrder
        end
        if left.discoveryIndex ~= right.discoveryIndex then
            return left.discoveryIndex < right.discoveryIndex
        end
        return left.key < right.key
    end)

    return rows
end

local function SaveSettingsRowOrder(shownRows)
    local order = this.GetPanelSettings("Currency").summaryOrder
    local selected = {}
    for _, row in ipairs(shownRows) do
        assert(not selected[row.key], "Duplicate Summary order row: " .. row.key)
        selected[row.key] = true
    end
    local index, candidate = 1, {}
    for position, key in ipairs(order) do
        if selected[key] then
            candidate[position] = shownRows[index].key
            index = index + 1
        else
            candidate[position] = key
        end
    end
    assert(index == #shownRows + 1, "Summary order is missing a shown row")
    this.GetPanelSettings("Currency").summaryOrder = candidate
end

function this.GetCurrencyEditorRows()
    EnsurePreferences()
    local rows = GetResourceSettingsRows(GetSummaryEntries(GetResourceEntries()))
    for _, row in ipairs(rows) do
        if row.kind == "group" then
            row.show = row.entries[1].summaryShow or "none"
        elseif row.kind == "capacity" then
            row.show = row.isVisible and "yes" or "none"
        elseif row.entries[1].location == CURRENCY_LOCATION_ACCOUNT then
            row.show = row.isVisible and "account" or "none"
        else
            local character, bank = false, false
            for _, entry in ipairs(row.entries) do
                if entry.location == CURRENCY_LOCATION_CHARACTER then
                    character = entry.isVisible
                    row.hasCharacter = true
                elseif entry.location == CURRENCY_LOCATION_BANK then
                    bank = entry.isVisible
                    row.hasBank = true
                end
            end
            row.show = not row.isVisible and "none"
                or character and bank and "both"
                or character and "character"
                or bank and "bank"
                or "none"
        end
    end
    return rows
end

function this.SetCurrencyEditorShow(row, show)
    if row.kind == "group" then
        assert(show == "bag" or show == "bank" or show == "both" or show == "none",
            "Invalid group Summary Show choice")
        local wasShown = this.GetRuntimeRules()[row.groupKey].summary ~= nil
        this.SetRuleSummaryShow(row.groupKey, show ~= "none" and show or nil)
        local order, key, found = this.GetPanelSettings("Currency").summaryOrder, "group:" .. row.groupKey, false
        for index = #order, 1, -1 do
            if order[index] == key then
                if show ~= "none" and not wasShown then table.remove(order, index)
                else found = true end
            end
        end
        if show ~= "none" and not found then order[#order + 1] = key end
        this.TrackingSnapshot.UpdateConsumers()
    elseif row.kind == "capacity" then
        assert(show == "yes" or show == "none", "Invalid capacity Show choice")
        SetEntryPreference(row.entries[1], show == "yes")
    else
        local preference = GetCurrencyPreference(row.currencyType, true)
        if row.entries[1].location == CURRENCY_LOCATION_ACCOUNT then
            assert(show == "account" or show == "none", "Invalid account currency Show choice")
            if show == "none" then preference.showCompact = false else preference.showCompact = nil end
        elseif show == "none" then
            preference.showCompact = false
        else
            assert(show == "character" or show == "bank" or show == "both",
                "Invalid currency Show choice")
            assert((show ~= "character" and show ~= "both") or row.hasCharacter,
                "Currency is not available on the character")
            assert((show ~= "bank" and show ~= "both") or row.hasBank,
                "Currency is not available in the bank")
            preference.showCompact = nil
            for _, entry in ipairs(row.entries) do
                SetEntryPreference(entry, entry.location == CURRENCY_LOCATION_CHARACTER
                    and (show == "character" or show == "both")
                    or entry.location == CURRENCY_LOCATION_BANK and (show == "bank" or show == "both"))
            end
        end
    end
    this.Changes.Announce("Summary")
    this.UpdateEventRegistry()
end

function this.SaveCurrencyEditorOrder(rows)
    SaveSettingsRowOrder(rows)
    this.Changes.Announce("Summary")
    this.UpdateEventRegistry()
end

function this.IsCurrencyResourceVisible(currencyType, location)
    if this.GetPanelSettings("Currency").showCurrencyPanel == false then return false end
    EnsurePreferences()
    if not IsCurrencySettingsRowVisible(currencyType) then return false end
    local preference = GetCurrencyLocationPreference(currencyType, location, false)
    if location == CURRENCY_LOCATION_ACCOUNT then return true end
    return not (preference and preference.hidden == true)
end

function this.IsCapacityResourceVisible(resourceKey)
    if this.GetPanelSettings("Currency").showCurrencyPanel == false then return false end
    EnsurePreferences()
    local preference = GetCapacityPreference(resourceKey, false)
    return not (preference and preference.showCompact == false)
end

function this.GetCurrencyPanelResourceEntries()
    EnsurePreferences()
    return GetResourceEntries()
end

-- For the Summary panel and the notifications.
local choices = {}
this.CurrencyChoices = choices
choices.CAPACITIES = CAPACITIES
choices.EnsurePreferences = EnsurePreferences
choices.GetCapacityPreference = GetCapacityPreference
choices.GetCurrencyPreference = GetCurrencyPreference
choices.IsCurrencySettingsRowVisible = IsCurrencySettingsRowVisible
choices.GetSummaryEntries = GetSummaryEntries
choices.InitializeCurrencyPanelPreferences = InitializeCurrencyPanelPreferences
