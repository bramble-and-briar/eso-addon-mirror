-- Tracking/Notifications.lua
-- Announces gained items, currency and bag space.
local this = InventoryCompanion
local choices = this.CurrencyChoices
local CAPACITIES = choices.CAPACITIES
local EnsurePreferences = choices.EnsurePreferences
local GetCapacityPreference = choices.GetCapacityPreference
local GetCurrencyPreference = choices.GetCurrencyPreference

local itemCountsCache = {}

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
		
			local formattedCount = LibTimsUtilities.Text.FormatBigNumber(currentCount)
			local currentString = tostring(currentCount)

			local messageText = (formattedCount == currentString) and "You now have" or "You have about "

			local hud = string.format("Gained %d x %s. %s %s.", gained, itemLink, messageText, formattedCount)
			local chat = string.format("%d x %s (%s total)", gained, itemLink, currentString)

            LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, notifyChat and chat or nil, notifyHud and hud or nil, true)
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

function this.GetCurrencyNotificationDestinations(currencyType)
    EnsurePreferences()
    local preference = GetCurrencyPreference(currencyType, false)
    if preference == nil then return false, false end
    assert(type(preference.notifyChat) == "boolean" and type(preference.notifyHud) == "boolean",
        "Currency notification destinations were not prepared")
    return preference.notifyChat, preference.notifyHud
end

function this.IsCurrencyNotificationEnabled(currencyType)
    local chat, hud = this.GetCurrencyNotificationDestinations(currencyType)
    return chat or hud
end

function this.HasCurrencyNotifications()
    for _, currencyType in ipairs(this.GetCurrencyList()) do
        if this.IsCurrencyNotificationEnabled(currencyType) then
            return true
        end
    end
    return false
end

function this.SetCurrencyNotificationDestinations(currencyType, chat, hud)
    assert(type(chat) == "boolean" and type(hud) == "boolean",
        "Currency notification destinations must be boolean")
    EnsurePreferences()
    local preference = GetCurrencyPreference(currencyType, true)
    preference.notifyChat, preference.notifyHud = chat, hud
    preference.notify = (chat or hud) and true or nil
    if chat or hud then
        this.SeedCurrencyNotificationBaselines()
    end
end

function this.GetCapacityNotificationDestinations(resourceKey)
    EnsurePreferences()
    local preference = GetCapacityPreference(resourceKey, false)
    if preference == nil then return false, false end
    assert(type(preference.notifyChat) == "boolean" and type(preference.notifyHud) == "boolean",
        "Capacity notification destinations were not prepared")
    return preference.notifyChat, preference.notifyHud
end

function this.IsCapacityNotificationEnabled(resourceKey)
    local chat, hud = this.GetCapacityNotificationDestinations(resourceKey)
    return chat or hud
end

function this.SetCapacityNotificationDestinations(resourceKey, chat, hud)
    assert(type(chat) == "boolean" and type(hud) == "boolean",
        "Capacity notification destinations must be boolean")
    EnsurePreferences()
    local preference = GetCapacityPreference(resourceKey, true)
    preference.notifyChat, preference.notifyHud = chat, hud
    preference.notify = (chat or hud) and true or nil
    if chat or hud then
        this.SeedCapacityNotificationBaselines()
    end
end

-- Last-known balances per currency/location. ESO reports login balances as changes from 0,
-- so notifications compare against this baseline instead of the event's old amount.
local notificationBaselines = {}

local function GetBaselineKey(currencyType, currencyLocation)
    return tostring(currencyType) .. ":" .. tostring(currencyLocation)
end

function this.SetCurrencyNotificationBaseline(currencyType, currencyLocation, amount)
    notificationBaselines[GetBaselineKey(currencyType, currencyLocation)] = amount
end

function this.SeedCurrencyNotificationBaselines()
    for _, currencyType in ipairs(this.GetCurrencyList()) do
        for _, location in ipairs({ CURRENCY_LOCATION_CHARACTER, CURRENCY_LOCATION_BANK, CURRENCY_LOCATION_ACCOUNT }) do
            this.SetCurrencyNotificationBaseline(currencyType, location, GetCurrencyAmount(currencyType, location))
        end
    end
    this.SeedCapacityNotificationBaselines()
end

-- ESO re-sends balances after load screens (login, wayshrines), so changes are ignored briefly afterwards.
local LOAD_SUPPRESSION_MS = 5000
local suppressNotificationsUntil = 0

-- Rapid changes (e.g. selling many items) are merged and announced once the balance has been quiet for this long.
local NOTIFICATION_QUIET_MS = 1000
-- One record per currency holds net per-location changes; whether it was a gain, spend or bank
-- transfer is decided when the record is flushed.
local pendingNotifications = {}

local BALANCE_ICON_SIZE = 20

function this.FormatBalanceIcon(texturePath)
    return string.format("|t%d:%d:%s|t", BALANCE_ICON_SIZE, BALANCE_ICON_SIZE, texturePath)
end

-- Change markers shown after the currency icon. Swap these to restyle (textures or plain text).
local CHANGE_MARKERS = {
    gain = "EsoUI/Art/Buttons/plus_up.dds",
    spend = "EsoUI/Art/Buttons/minus_up.dds",
    transfer = "EsoUI/Art/Miscellaneous/transform_arrow.dds",
}

-- "kind" is "gain", "spend" or "transfer". Returns "[marker][currency icon]" as a visual prefix.
function this.FormatCurrencyChangeHeader(currencyType, kind)
    local marker = CHANGE_MARKERS[kind]
    if marker:find("%.dds$") then
        marker = this.FormatBalanceIcon(marker)
    end
    local icon = GetCurrencyKeyboardIcon(currencyType)
    if not icon or icon == "" then return marker end
    return marker .. this.FormatBalanceIcon(icon)
end

local BALANCE_PROGRESS_BAR_KEYS = { bag = "capacity:bag", bank = "capacity:bank" }

local function ColorizeText(color, text)
    return string.format("|c%s%s|r", ZO_ColorDef:New(color.r, color.g, color.b, 1):ToHex(), text)
end

-- "kind" is "bag" or "bank". The amount takes the colour the user chose for that progress bar.
function this.FormatBalanceEntry(kind, amountText)
    local color = this.GetProgressBarNormalColor(BALANCE_PROGRESS_BAR_KEYS[kind])
    return string.format("%s %s", this.FormatBalanceIcon(CAPACITIES[kind].texture), ColorizeText(color, amountText))
end

-- Capped currencies read "amount/cap (percent%)", coloured as that currency's progress bar would be
-- at that fill level (normal, warning or danger colour and thresholds from the settings).
-- forcedLevel ("normal", "warning" or "danger") overrides the thresholds; the debug demo uses it.
function this.FormatCappedBalance(currencyType, amount, cap, abbreviated, forcedLevel)
    local function FormatAmount(value)
        return abbreviated and LibTimsUtilities.Text.FormatBigNumber(value) or tostring(value)
    end
    local percent = cap > 0 and amount / cap or 0
    local text = string.format("%s/%s (%d%%)", FormatAmount(amount), FormatAmount(cap), zo_floor(percent * 100))
    local resourceKey = "currency:" .. tostring(currencyType)
    local color
    if forcedLevel then
        color = this.GetProgressBarColorForLevel(resourceKey, forcedLevel)
    else
        color = this.GetProgressBarColorForPercent(resourceKey, percent)
    end
    return color and ColorizeText(color, text) or text
end

-- Untouched locations use the last-known balance, which tracks every event, before the live value.
local function ResolveBalance(currencyType, balances, location)
    local amount = balances[location]
    if amount == nil then
        amount = notificationBaselines[GetBaselineKey(currencyType, location)]
    end
    if amount == nil then
        amount = GetCurrencyAmount(currencyType, location)
    end
    return amount
end

local function FormatCurrencyBalances(currencyType, balances, abbreviated, forcedLevel)
    local function FormatAmount(amount)
        return abbreviated and LibTimsUtilities.Text.FormatBigNumber(amount) or tostring(amount)
    end

    if GetCurrencyPlayerStoredLocation(currencyType) == CURRENCY_LOCATION_ACCOUNT then
        local amount = ResolveBalance(currencyType, balances, CURRENCY_LOCATION_ACCOUNT)
        if IsCurrencyCapped(currencyType, CURRENCY_LOCATION_ACCOUNT) then
            local cap = GetMaxPossibleCurrency(currencyType, CURRENCY_LOCATION_ACCOUNT)
            if cap and cap > 0 then
                return this.FormatCappedBalance(currencyType, amount, cap, abbreviated, forcedLevel)
            end
        end
        return FormatAmount(amount)
    end

    local balanceText = this.FormatBalanceEntry(
        "bag", FormatAmount(ResolveBalance(currencyType, balances, CURRENCY_LOCATION_CHARACTER))
    )

    if CanCurrencyBeStoredInLocation(currencyType, CURRENCY_LOCATION_BANK) then
        balanceText = balanceText .. " · " .. this.FormatBalanceEntry(
            "bank", FormatAmount(ResolveBalance(currencyType, balances, CURRENCY_LOCATION_BANK))
        )
    end

    return balanceText
end

local function SendBalanceWarning(chatText, hudText, chat, hud)
    assert(type(chat) == "boolean" and type(hud) == "boolean",
        "Balance notification destinations must be boolean")
    if not chat and not hud then return false end
    LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, chat and chatText or nil, hud and hudText or nil, true)
    return true
end

local function ShowCurrencyNotification(currencyType, delta, balances, forcedLevel, chat, hud)
    local currencyName = GetCurrencyName(currencyType, false, false)
    local header = this.FormatCurrencyChangeHeader(currencyType, delta > 0 and "gain" or "spend")
    local exactChange = tostring(math.abs(delta))
    local abbreviatedChange = LibTimsUtilities.Text.FormatBigNumber(math.abs(delta))
    local exactBalances = FormatCurrencyBalances(currencyType, balances, false, forcedLevel)
    local abbreviatedBalances = FormatCurrencyBalances(currencyType, balances, true, forcedLevel)
    local direction = delta > 0 and "Gained" or "Spent"
    return SendBalanceWarning(
        string.format("%s %s %s %s. You now have %s", header, direction, exactChange, currencyName, exactBalances),
        string.format("%s %s %s %s. You now have %s", header, direction, abbreviatedChange, currencyName, abbreviatedBalances),
        chat, hud
    )
end

local function ShowCurrencyTransfer(currencyType, reason, amount, balances, chat, hud)
    local fromLocation = reason == CURRENCY_CHANGE_REASON_BANK_WITHDRAWAL and "Bank" or "Backpack"
    local toLocation = reason == CURRENCY_CHANGE_REASON_BANK_WITHDRAWAL and "Backpack" or "Bank"
    local currencyName = GetCurrencyName(currencyType, false, false)
    local header = this.FormatCurrencyChangeHeader(currencyType, "transfer")
    local exactBalances = FormatCurrencyBalances(currencyType, balances, false)
    local abbreviatedBalances = FormatCurrencyBalances(currencyType, balances, true)
    return SendBalanceWarning(
        string.format(
            "%s Transferred %s %s from %s to %s. You now have %s",
            header,
            tostring(amount),
            currencyName,
            fromLocation,
            toLocation,
            exactBalances
        ),
        string.format(
            "%s Transferred %s %s from %s to %s. You now have %s",
            header,
            LibTimsUtilities.Text.FormatBigNumber(amount),
            currencyName,
            fromLocation,
            toLocation,
            abbreviatedBalances
        ),
        chat, hud
    )
end

local function FlushCurrencyNotification(key)
    local pending = pendingNotifications[key]
    if not pending then return false end
    pendingNotifications[key] = nil
    if pending.timer then
        zo_removeCallLater(pending.timer)
    end

    local currencyType = pending.currencyType
    local characterDelta = pending.deltas[CURRENCY_LOCATION_CHARACTER] or 0
    local bankDelta = pending.deltas[CURRENCY_LOCATION_BANK] or 0
    local totalDelta = 0
    for _, delta in pairs(pending.deltas) do
        totalDelta = totalDelta + delta
    end

    -- Opposite bag and bank changes during a bank transaction are a transfer; anything left over
    -- (e.g. a pickup in the same window) is announced as a normal gain or spend.
    local transferAmount = 0
    local transferReason
    if pending.hasBankTransfer and characterDelta * bankDelta < 0 then
        transferAmount = math.min(math.abs(characterDelta), math.abs(bankDelta))
        transferReason = characterDelta > 0 and CURRENCY_CHANGE_REASON_BANK_WITHDRAWAL
            or CURRENCY_CHANGE_REASON_BANK_DEPOSIT
    end

    local flushed = false
    local chat, hud = this.GetCurrencyNotificationDestinations(currencyType)
    if totalDelta ~= 0 then
        flushed = ShowCurrencyNotification(currencyType, totalDelta, pending.balances, nil, chat, hud) or flushed
    end
    if transferAmount > 0 then
        flushed = ShowCurrencyTransfer(currencyType, transferReason, transferAmount, pending.balances, chat, hud) or flushed
    end
    return flushed
end

local function QueueCurrencyChange(currencyType, currencyLocation, delta, newAmount, isBankTransfer)
    local key = tostring(currencyType)
    local pending = pendingNotifications[key]
    if not pending then
        pending = {
            currencyType = currencyType,
            deltas = {},
            balances = {},
        }
        pendingNotifications[key] = pending
    elseif pending.timer then
        zo_removeCallLater(pending.timer)
    end

    pending.deltas[currencyLocation] = (pending.deltas[currencyLocation] or 0) + delta
    pending.balances[currencyLocation] = newAmount
    pending.hasBankTransfer = pending.hasBankTransfer or isBankTransfer
    pending.timer = zo_callLater(function()
        pending.timer = nil
        FlushCurrencyNotification(key)
    end, NOTIFICATION_QUIET_MS)
end

-- Bag and bank space notifications. Baselines and changes are in used slots; the percentage and
-- colours come from the same thresholds as the capacity progress bars.
local CAPACITY_KINDS = { "bag", "bank" }
local capacityBaselines = {}
local pendingCapacity = nil

function this.ClearPendingCapacityNotifications()
    if pendingCapacity then
        if pendingCapacity.timer then
            zo_removeCallLater(pendingCapacity.timer)
        end
        pendingCapacity = nil
    end
end

local function GetCapacityUsage(kind)
    if kind == "bag" then
        return GetNumBagUsedSlots(BAG_BACKPACK), GetBagSize(BAG_BACKPACK)
    end
    return GetNumBagUsedSlots(BAG_BANK) + GetNumBagUsedSlots(BAG_SUBSCRIBER_BANK),
        GetBagSize(BAG_BANK) + GetBagUseableSize(BAG_SUBSCRIBER_BANK)
end

function this.HasCapacityNotifications()
    return this.IsCapacityNotificationEnabled("bag") or this.IsCapacityNotificationEnabled("bank")
end

function this.SetCapacityNotificationBaseline(kind, used)
    capacityBaselines[kind] = used
end

function this.SeedCapacityNotificationBaselines()
    for _, kind in ipairs(CAPACITY_KINDS) do
        local used = GetCapacityUsage(kind)
        capacityBaselines[kind] = used
    end
end

-- "used/max (percent%)" coloured as that capacity's progress bar would be at that fill level.
-- forcedLevel ("normal", "warning" or "danger") overrides the thresholds; the debug demo uses it.
function this.FormatCapacityBalance(kind, used, max, forcedLevel)
    local percent = max > 0 and used / max or 0
    local text = string.format("%d/%d (%d%%)", used, max, zo_floor(percent * 100))
    local resourceKey = BALANCE_PROGRESS_BAR_KEYS[kind]
    local color
    if forcedLevel then
        color = this.GetProgressBarColorForLevel(resourceKey, forcedLevel)
    else
        color = this.GetProgressBarColorForPercent(resourceKey, percent)
    end
    return color and ColorizeText(color, text) or text
end

local function FormatCapacityEntry(kind, used, max, forcedLevel)
    return this.FormatBalanceIcon(CAPACITIES[kind].texture) .. " " .. this.FormatCapacityBalance(kind, used, max, forcedLevel)
end

local function FormatChangeMarker(kind)
    return this.FormatBalanceIcon(CHANGE_MARKERS[kind])
end

local function ShowCapacityChange(kind, delta, used, max, forcedLevel, chat, hud)
    local marker = FormatChangeMarker(delta < 0 and "gain" or "spend")
    local header = marker .. this.FormatBalanceIcon(CAPACITIES[kind].texture)
    local label = kind == "bag" and "Bag" or "Bank"
    local text
    if delta < 0 then
        text = string.format("%s Freed up %d %s Space. You now have %s", header, -delta, label,
            this.FormatCapacityBalance(kind, used, max, forcedLevel))
    else
        text = string.format("%s Used an additional %d %s Space. You now have %s", header, delta, label,
            this.FormatCapacityBalance(kind, used, max, forcedLevel))
    end
    return SendBalanceWarning(text, text, chat, hud)
end

-- "toBag" is true when items moved from the bank to the backpack.
local function ShowCapacityTransfer(toBag, count, bagUsed, bagMax, bankUsed, bankMax, bagLevel, bankLevel, chat, hud)
    local text = string.format(
        "%s You just moved %d %s from your %s to your %s. You now have %s · %s",
        FormatChangeMarker("transfer"),
        count,
        count == 1 and "item" or "items",
        toBag and "bank" or "bag",
        toBag and "bag" or "bank",
        FormatCapacityEntry("bag", bagUsed, bagMax, bagLevel),
        FormatCapacityEntry("bank", bankUsed, bankMax, bankLevel)
    )
    return SendBalanceWarning(text, text, chat, hud)
end

local function FlushCapacityNotification()
    local pending = pendingCapacity
    if not pending then return false end
    pendingCapacity = nil
    if pending.timer then
        zo_removeCallLater(pending.timer)
    end

    local bagDelta = pending.deltas.bag or 0
    local bankDelta = pending.deltas.bank or 0
    local bagUsed = pending.used.bag or capacityBaselines.bag
    local bankUsed = pending.used.bank or capacityBaselines.bank

    -- Opposite bag and bank changes during a bank visit are a transfer; any remainder
    -- (e.g. a pickup in the same window) is announced as a normal bag change.
    -- Item counts (from slot-update stack changes) say how many items moved; slot counts only
    -- decide what is left over, since a stack merged into an existing one changes no slots.
    local flushed = false
    local bagItems = pending.items.bag or 0
    local bankItems = pending.items.bank or 0
    local slotMove = bagDelta * bankDelta < 0 and math.min(math.abs(bagDelta), math.abs(bankDelta)) or 0
    local itemMove = bagItems * bankItems < 0 and math.min(math.abs(bagItems), math.abs(bankItems)) or 0
    if pending.hasBankTransfer and (itemMove > 0 or slotMove > 0) then
        local toBag = itemMove > 0 and bagItems > 0 or (itemMove == 0 and bagDelta > 0)
        local bagChat, bagHud = this.GetCapacityNotificationDestinations("bag")
        local bankChat, bankHud = this.GetCapacityNotificationDestinations("bank")
        flushed = ShowCapacityTransfer(toBag, itemMove > 0 and itemMove or slotMove,
            bagUsed, pending.max.bag, bankUsed, pending.max.bank, nil, nil,
            bagChat or bankChat, bagHud or bankHud) or flushed
        if slotMove > 0 then
            bagDelta = bagDelta > 0 and bagDelta - slotMove or bagDelta + slotMove
        end
        bankDelta = 0
    end
    if bagDelta ~= 0 then
        local chat, hud = this.GetCapacityNotificationDestinations("bag")
        flushed = ShowCapacityChange("bag", bagDelta, bagUsed, pending.max.bag, nil, chat, hud) or flushed
    end
    if bankDelta ~= 0 and pending.hasBankTransfer then
        local chat, hud = this.GetCapacityNotificationDestinations("bank")
        flushed = ShowCapacityChange("bank", bankDelta, bankUsed, pending.max.bank, nil, chat, hud) or flushed
    end
    return flushed
end

local function QueueCapacityChange(kind, delta, used, max, isBankTransfer, itemDelta)
    if not pendingCapacity then
        pendingCapacity = { deltas = {}, used = {}, max = {}, items = {} }
    elseif pendingCapacity.timer then
        zo_removeCallLater(pendingCapacity.timer)
    end
    local pending = pendingCapacity
    pending.deltas[kind] = (pending.deltas[kind] or 0) + delta
    if isBankTransfer and itemDelta then
        pending.items[kind] = (pending.items[kind] or 0) + itemDelta
    end
    pending.used[kind] = used
    pending.max[kind] = max
    pending.hasBankTransfer = pending.hasBankTransfer or isBankTransfer
    pending.timer = zo_callLater(function()
        pending.timer = nil
        FlushCapacityNotification()
    end, NOTIFICATION_QUIET_MS)
end

-- Returns true when the change was queued; the announcement is sent after the quiet period.
-- itemDelta (optional) is the stack-size change behind this update; it only counts while at the bank.
function this.NotifyCapacityChange(kind, used, max, now, isBankTransfer, itemDelta)
    if type(used) ~= "number" or type(max) ~= "number" then return false end
    local previous = capacityBaselines[kind]
    capacityBaselines[kind] = used
    if this.IsItemTransferNotificationSuppressed() then
        this.ClearPendingCapacityNotifications()
        return false
    end
    local hasItemMove = isBankTransfer == true and type(itemDelta) == "number" and itemDelta ~= 0
    if (now or GetGameTimeMilliseconds()) < suppressNotificationsUntil
        or previous == nil
        or (previous == used and not hasItemMove)
        or (not this.IsCapacityNotificationEnabled(kind)
            and not (isBankTransfer and this.HasCapacityNotifications())) then
        return false
    end
    QueueCapacityChange(kind, used - previous, used, max, isBankTransfer == true, itemDelta)
    return true
end

-- Reads live slot usage; called for every inventory slot update while a capacity notification is enabled.
-- eventKind ("bag" or "bank") and itemDelta describe the slot update that triggered the read.
function this.NotifyLiveCapacityChanges(now, eventKind, itemDelta)
    local isBankTransfer = IsBankOpen()
    for _, kind in ipairs(CAPACITY_KINDS) do
        local used, max = GetCapacityUsage(kind)
        this.NotifyCapacityChange(kind, used, max, now, isBankTransfer, kind == eventKind and itemDelta or nil)
    end
end

function this.FlushCurrencyNotifications()
    local flushed = false
    local keys = {}
    for key in pairs(pendingNotifications) do
        keys[#keys + 1] = key
    end
    for _, key in ipairs(keys) do
        flushed = FlushCurrencyNotification(key) or flushed
    end
    return FlushCapacityNotification() or flushed
end

function this.BeginCurrencyNotificationSuppression(now)
    suppressNotificationsUntil = (now or GetGameTimeMilliseconds()) + LOAD_SUPPRESSION_MS
    this.SeedCurrencyNotificationBaselines()
    for key, pending in pairs(pendingNotifications) do
        if pending.timer then
            zo_removeCallLater(pending.timer)
        end
        pendingNotifications[key] = nil
    end
    this.ClearPendingCapacityNotifications()
end

-- Returns true when the change was queued; the announcement is sent after the quiet period.
function this.NotifyCurrencyChange(currencyType, currencyLocation, newAmount, reason, now)
    if type(newAmount) ~= "number" then return false end

    local key = GetBaselineKey(currencyType, currencyLocation)
    local previousAmount = notificationBaselines[key]
    notificationBaselines[key] = newAmount

    local isInitialReport = CURRENCY_CHANGE_REASON_PLAYER_INIT ~= nil
        and reason == CURRENCY_CHANGE_REASON_PLAYER_INIT
    if isInitialReport
        or (now or GetGameTimeMilliseconds()) < suppressNotificationsUntil
        or previousAmount == nil
        or previousAmount == newAmount
        or not this.IsCurrencyNotificationEnabled(currencyType) then
        return false
    end

    local delta = newAmount - previousAmount
    local isBankTransferReason = (CURRENCY_CHANGE_REASON_BANK_DEPOSIT ~= nil
            and reason == CURRENCY_CHANGE_REASON_BANK_DEPOSIT)
        or (CURRENCY_CHANGE_REASON_BANK_WITHDRAWAL ~= nil
            and reason == CURRENCY_CHANGE_REASON_BANK_WITHDRAWAL)
    local isBankTransfer = isBankTransferReason
        and (currencyLocation == CURRENCY_LOCATION_CHARACTER or currencyLocation == CURRENCY_LOCATION_BANK)
    QueueCurrencyChange(currencyType, currencyLocation, delta, newAmount, isBankTransfer)
    return true
end

-- Remembers other counts from now on, and returns those from before.
local function SwapItemCounts(counts)
    local previous = itemCountsCache
    itemCountsCache = counts
    return previous
end

local notifications = {}
this.Notifications = notifications
notifications.SwapItemCounts = SwapItemCounts
