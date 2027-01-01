local this = InventoryCompanion

local adapter = {}
this.TamrielTradeCentre = adapter

local bands
local priceCache = {}
local reported = {}
local lastPriceApi
local lastPriceTable
local lastPriceData
local lastLookup
local observedSource
local availabilityPollRegistered = false

local priceChoices = {
    suggested = { field = "SuggestedPrice", label = "Suggested" },
    suggestedUpper = { field = "SuggestedPrice", label = "Suggested" },
    minimum = { field = "Min", label = "Minimum" },
    maximum = { field = "Max", label = "Maximum" },
    average = { field = "Avg", label = "Average" },
    saleAverage = { field = "SaleAvg", label = "Sale Average" },
}

local function IsFiniteNonnegative(value)
    return type(value) == "number" and value == value and value >= 0 and value < math.huge
end

local function IsIntegerInRange(value, minimum, maximum)
    return IsFiniteNonnegative(value) and value >= minimum and value <= maximum and value % 1 == 0
end

local function ReportOnce(key, message)
    if not reported[key] then
        reported[key] = true
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "TTC integration: " .. message)
    end
end

local function UsablePrice(price, option)
    local value = price[option.field]
    if value ~= nil and not IsFiniteNonnegative(value) then
        ReportOnce(option.field, option.label .. " price is malformed")
        return nil
    end
    return value
end

function adapter.PrepareSettings(value, context)
    if value == nil then value = {} end
    assert(type(value) == "table", context .. " must be a table")
    local result = {}
    for key, entry in pairs(value) do result[key] = entry end
    local defaults = this.defaultsAccount.ttcIntegration
    for _, key in ipairs({ "state", "priceChoice", "trashMaximum", "treasureMinimum" }) do
        if result[key] == nil then result[key] = defaults[key] end
    end
    if result.jackpotMinimum == nil and IsFiniteNonnegative(result.treasureMinimum) then
        result.jackpotMinimum = math.max(defaults.jackpotMinimum, result.treasureMinimum + 1)
    end
    assert(result.state == "off" or result.state == "enabled" or result.state == "suspended",
        context .. ".state must be off, enabled or suspended")
    assert(priceChoices[result.priceChoice], context .. ".priceChoice is invalid")
    assert(IsIntegerInRange(result.trashMaximum, 0, 1000000),
        context .. ".trashMaximum must be an integer from 0 to 1000000")
    assert(IsIntegerInRange(result.treasureMinimum, 1, 2000000),
        context .. ".treasureMinimum must be an integer from 1 to 2000000")
    assert(IsIntegerInRange(result.jackpotMinimum, 2, 3000000),
        context .. ".jackpotMinimum must be an integer from 2 to 3000000")
    assert(result.trashMaximum < result.treasureMinimum,
        context .. " requires trashMaximum below treasureMinimum")
    assert(result.treasureMinimum < result.jackpotMinimum,
        context .. " requires treasureMinimum below jackpotMinimum")
    return result
end

local function ReadinessFailure()
    if type(TamrielTradeCentrePrice) ~= "table"
        or type(TamrielTradeCentrePrice.GetPriceInfo) ~= "function" then
        return "Tamriel Trade Centre price API is unavailable"
    end
    if type(TamrielTradeCentrePrice.PriceTable) ~= "table"
        or type(TamrielTradeCentrePrice.PriceTable.Data) ~= "table" then
        return "Tamriel Trade Centre price table is not ready"
    end
end

function adapter.IsReady()
    return ReadinessFailure() == nil
end

function adapter.GetReadinessReason()
    return ReadinessFailure()
end

function adapter.GetConditionsInactiveReason(conditions)
    for _, list in ipairs({ conditions.include, conditions.exclude }) do
        for _, condition in ipairs(list) do
            if condition.id == "ttcTrash" or condition.id == "ttcTreasure"
                or condition.id == "ttcJackpot" or condition.id == "ttcUnknown" then
                local state = this.accountWide.ttcIntegration.state
                if state == "suspended" then return "TTC suspended" end
                if state ~= "enabled" then return "TTC integration is off" end
                return ReadinessFailure()
            end
        end
    end
end

function adapter.ClearCache()
    priceCache = {}
end

function adapter.BuildTTCBands()
    local settings = this.accountWide.ttcIntegration
    local trash, treasure = settings.trashMaximum, settings.treasureMinimum
    local ratio = treasure / math.max(trash, 1)
    local count = 0
    while ratio >= 10 do
        ratio = ratio / 10
        count = count + 1
    end
    count = math.max(1, count)
    local boundaries = {}
    for index = 1, count - 1 do
        local boundary = (trash + 1) * ((treasure + 1) / (trash + 1)) ^ (index / count) - 1
        boundaries[index] = math.floor(boundary + 0.5)
    end
    bands = { trashMaximum = trash, treasureMinimum = treasure, jackpotMinimum = settings.jackpotMinimum,
        count = count, boundaries = boundaries }
    adapter.ClearCache()
    return bands
end

function adapter.GetBands()
    if bands == nil then return adapter.BuildTTCBands() end
    return bands
end

local function CheckPriceSource()
    local api = TamrielTradeCentrePrice
    local priceTable = type(api) == "table" and api.PriceTable or nil
    local priceData = type(priceTable) == "table" and priceTable.Data or nil
    local lookup = type(api) == "table" and api.GetPriceInfo or nil
    if lastPriceApi ~= api or lastPriceTable ~= priceTable or lastPriceData ~= priceData or lastLookup ~= lookup then
        lastPriceApi, lastPriceTable = api, priceTable
        lastPriceData, lastLookup = priceData, lookup
        adapter.ClearCache()
    end
end

function adapter.GetSlotValue(itemLink, bagId, slotIndex)
    assert(type(itemLink) == "string" and itemLink ~= "", "TTC valuation requires an item link")
    CheckPriceSource()
    local reason = ReadinessFailure()
    if reason then return nil, "unavailable", reason end
    if type(GetSlotStackSize) ~= "function" or type(bagId) ~= "number" or type(slotIndex) ~= "number" then
        return nil, "error", "TTC valuation requires an inventory slot"
    end
    local unitPrice = priceCache[itemLink]
    if unitPrice == nil then
        local ok, price = pcall(TamrielTradeCentrePrice.GetPriceInfo, TamrielTradeCentrePrice, itemLink)
        if not ok then
            ReportOnce("lookup", "price lookup failed: " .. tostring(price))
            return nil, "error", tostring(price)
        end
        if price == nil then
            priceCache[itemLink] = false
            return nil, "noData"
        end
        if type(price) ~= "table" then
            ReportOnce("record", "price lookup returned a malformed record")
            return nil, "error", "TTC price record is malformed"
        end
        local choice = this.accountWide.ttcIntegration.priceChoice
        local selected = assert(priceChoices[choice], "Invalid TTC price choice")
        local preferred, average = UsablePrice(price, selected), UsablePrice(price, priceChoices.average)
        unitPrice = preferred or average
        if unitPrice == nil then
            priceCache[itemLink] = false
            return nil, "noData"
        end
        if preferred ~= nil and choice == "suggestedUpper" then
            unitPrice = preferred * 1.25
        end
        priceCache[itemLink] = unitPrice
    end
    if unitPrice == false then return nil, "noData" end
    local quantity, maxStackSize = GetSlotStackSize(bagId, slotIndex)
    if not IsIntegerInRange(quantity, 1, math.huge - 1) then
        ReportOnce("quantity", "inventory slot quantity is invalid")
        return nil, "error", "Inventory slot quantity is invalid"
    end
    if not IsIntegerInRange(maxStackSize, 1, math.huge - 1) then
        ReportOnce("maxStackSize", "inventory slot maximum stack size is invalid")
        return nil, "error", "Inventory slot maximum stack size is invalid"
    end
    local value = unitPrice * math.min(quantity, maxStackSize)
    if not IsFiniteNonnegative(value) then
        ReportOnce("overflow", "slot value is not finite")
        return nil, "error", "TTC slot value is not finite"
    end
    return value, "value"
end

function adapter.ClassifyItem(itemLink, bagId, slotIndex)
    local value, state, detail = adapter.GetSlotValue(itemLink, bagId, slotIndex)
    if state == "noData" then
        return "noData"
    end
    if state ~= "value" then return nil, state, detail end
    local current = adapter.GetBands()
    local band
    if value >= current.jackpotMinimum then
        band = "jackpot"
    elseif value <= current.trashMaximum then
        band = "trash"
    elseif value >= current.treasureMinimum then
        band = "treasure"
    else
        local index = 1
        for _, boundary in ipairs(current.boundaries) do
            if value >= boundary then index = index + 1 else break end
        end
        band = "middle:" .. index
    end
    return band
end

local function InvalidateTTCChanges()
    this.InvalidateRuleCache()
    this.ResetPriorityWatch()
    this.InvalidateEditorHistory()
    this.AutoCategoryIntegration.OnProfileChanged()
    this.RefreshTrackedItemsEditor()
    this.RefreshGroupsEditor()
    this.RefreshAutoCategoryEditor()
    this.TrackingSnapshot.UpdateConsumers()
    this.UpdateEventRegistry()
end

local function GetSourceIdentity()
    local api = TamrielTradeCentrePrice
    local tableValue = type(api) == "table" and api.PriceTable or nil
    return {
        reason = ReadinessFailure(),
        api = api,
        lookup = type(api) == "table" and api.GetPriceInfo or nil,
        priceTable = tableValue,
        data = type(tableValue) == "table" and tableValue.Data or nil,
    }
end

function adapter.PollAvailability()
    local current = GetSourceIdentity()
    local previous = observedSource
    observedSource = current
    if previous and (previous.reason ~= current.reason or previous.api ~= current.api
        or previous.lookup ~= current.lookup or previous.priceTable ~= current.priceTable
        or previous.data ~= current.data) then
        adapter.ClearCache()
        InvalidateTTCChanges()
    end
end

function adapter.UpdateAvailabilityPolling()
    local name = this.Name .. "_TTCAvailability"
    if this.accountWide.ttcIntegration.state == "enabled" then
        observedSource = GetSourceIdentity()
        if not availabilityPollRegistered then
            EVENT_MANAGER:RegisterForUpdate(name, 1000, adapter.PollAvailability)
            availabilityPollRegistered = true
        end
    elseif availabilityPollRegistered then
        EVENT_MANAGER:UnregisterForUpdate(name)
        availabilityPollRegistered = false
        observedSource = nil
    end
end

function adapter.Enable()
    assert(adapter.IsReady(), adapter.GetReadinessReason() or "TTC is not ready")
    assert(this.accountWide.ttcIntegration.state == "off", "TTC integration is not off")
    this.accountWide.ttcIntegration.state = "enabled"
    adapter.UpdateAvailabilityPolling()
    InvalidateTTCChanges()
end

function adapter.Suspend()
    local settings = this.accountWide.ttcIntegration
    assert(settings.state == "enabled" or settings.state == "suspended",
        "TTC integration is not enabled or suspended")
    if settings.state == "suspended" then return end
    settings.state = "suspended"
    adapter.UpdateAvailabilityPolling()
    adapter.ClearCache()
    InvalidateTTCChanges()
end

function adapter.Resume()
    assert(this.accountWide.ttcIntegration.state == "suspended", "TTC integration is not suspended")
    assert(adapter.IsReady(), adapter.GetReadinessReason() or "TTC is not ready")
    this.accountWide.ttcIntegration.state = "enabled"
    adapter.UpdateAvailabilityPolling()
    InvalidateTTCChanges()
end

function adapter.TurnOff()
    this.FCOItemSaver.CleanMatchingGroups(function(rule)
        if not rule.itemFilters then return false end
        for _, list in ipairs({ rule.itemFilters.include, rule.itemFilters.exclude }) do
            for _, condition in ipairs(list) do
                if condition.id == "ttcTrash" or condition.id == "ttcTreasure"
                    or condition.id == "ttcJackpot" or condition.id == "ttcUnknown" then
                    return true
                end
            end
        end
        return false
    end, false)
    this.accountWide.ttcIntegration.state = "off"
    adapter.UpdateAvailabilityPolling()
    adapter.ClearCache()
    InvalidateTTCChanges()
end

function adapter.SetPriceChoice(choice)
    assert(priceChoices[choice], "Invalid TTC price choice")
    local settings = this.accountWide.ttcIntegration
    if settings.priceChoice == choice then return end
    settings.priceChoice = choice
    adapter.ClearCache()
    InvalidateTTCChanges()
end

function adapter.SetThreshold(which, value)
    assert(which == "trashMaximum" or which == "treasureMinimum" or which == "jackpotMinimum",
        "Invalid TTC threshold name")
    local maximum = which == "trashMaximum" and 1000000 or which == "treasureMinimum" and 2000000 or 3000000
    local minimum = which == "trashMaximum" and 0 or which == "treasureMinimum" and 1 or 2
    if not IsIntegerInRange(value, minimum, maximum) then return false end
    local settings = this.accountWide.ttcIntegration
    local trash, treasure, jackpot = settings.trashMaximum, settings.treasureMinimum, settings.jackpotMinimum
    if which == "trashMaximum" then
        trash = value
        if trash >= treasure then treasure = trash + 1 end
        if treasure >= jackpot then jackpot = treasure + 1 end
    elseif which == "treasureMinimum" then
        treasure = value
        if treasure <= trash then trash = treasure - 1 end
        if treasure >= jackpot then jackpot = treasure + 1 end
    else
        jackpot = value
        if jackpot <= treasure then treasure = jackpot - 1 end
        if treasure <= trash then trash = treasure - 1 end
    end
    if trash == settings.trashMaximum and treasure == settings.treasureMinimum
        and jackpot == settings.jackpotMinimum then return true end
    settings.trashMaximum, settings.treasureMinimum, settings.jackpotMinimum = trash, treasure, jackpot
    adapter.BuildTTCBands()
    InvalidateTTCChanges()
    return true
end
