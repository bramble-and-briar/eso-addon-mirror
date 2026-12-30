--------------------------------------------------------------
-- RagsToRiches.lua — Stand-alone v1.7.2 (PS5 + Safe Inventory Automation)
-- Author: SugaComa
--------------------------------------------------------------

local ADDON_NAME = "RagsToRiches"
local EM = EVENT_MANAGER

--------------------------------------------------------------
-- Message output
--------------------------------------------------------------
local MESSAGE_OUTPUT_MODES = { "Chat", "Top Right", "Both", "None" }
local function ParseMessageOutput(value)
    if value == "Top Corner" or value == "Top Left" then return "Top Right" end
    if type(value) == "table" then
        return ParseMessageOutput(value.data) or ParseMessageOutput(value.name) or ParseMessageOutput(value.value) or ParseMessageOutput(value.index)
    end
    if type(value) == "string" and tonumber(value) then value = tonumber(value) end
    if type(value) == "number" then return MESSAGE_OUTPUT_MODES[value] end
    for _, mode in ipairs(MESSAGE_OUTPUT_MODES) do
        if value == mode then return mode end
    end
    return nil
end

-- Serialize RTR alerts through the native alert area without clearing ZOS alerts.
local alertQueue = {}
local alertPumpRunning = false
local function WantsAlertOutput()
    local mode = ParseMessageOutput(RagsToRiches and RagsToRiches.SV and RagsToRiches.SV.messageOutput)
    return mode == "Top Right" or mode == "Both"
end
local function PumpAlertQueue()
    if not WantsAlertOutput() then
        alertQueue = {}
        alertPumpRunning = false
        return
    end
    if #alertQueue == 0 then
        alertPumpRunning = false
        return
    end
    local gamepad = IsInGamepadPreferredMode()
    local manager = gamepad and ALERT_MESSAGES_GAMEPAD or ALERT_MESSAGES
    local busy = not manager
    if manager then
        if manager.HasActiveEntries then
            busy = manager:HasActiveEntries()
        elseif manager.alerts then
            busy = manager.alerts:HasQueuedEntry() or manager.alerts:HasEntries()
        else
            busy = true
        end
    end
    if not busy then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.NONE, table.remove(alertQueue, 1))
    end
    zo_callLater(PumpAlertQueue, 250)
end
local function ShowCornerMessage(text)
    table.insert(alertQueue, text)
    if not alertPumpRunning then
        alertPumpRunning = true
        PumpAlertQueue()
    end
end

local function chat(msg)
    local mode = ParseMessageOutput(RagsToRiches and RagsToRiches.SV and RagsToRiches.SV.messageOutput) or "Chat"
    local text = "|c00FF99[RagsToRiches]|r " .. tostring(msg)
    if mode == "Chat" or mode == "Both" then
        if CHAT_SYSTEM and CHAT_SYSTEM.AddMessage then
            CHAT_SYSTEM:AddMessage(text)
        else
            d(text)
        end
    end
    if mode == "Top Right" or mode == "Both" then
        ShowCornerMessage(text)
    end
end

--------------------------------------------------------------
local function debugChat(msg)
    if RagsToRiches and RagsToRiches.SV and RagsToRiches.SV.debug then
        chat("[Debug] " .. tostring(msg))
    end
end

--------------------------------------------------------------
-- Normal NPC summaries are generated from result events, not request counts.
local pendingLaunders = {}
local pendingDeconstruction = 0
local summaries = {}
local function AddResultSummary(kind, count, gold)
    local row = summaries[kind] or { count = 0, gold = 0, generation = 0 }
    summaries[kind] = row
    row.count = row.count + count
    row.gold = row.gold + gold
    row.generation = row.generation + 1
    local generation = row.generation
    zo_callLater(function()
        if row.generation ~= generation then return end
        if kind == "launder" then
            chat(string.format("Laundered %d - %d gold.", row.count, row.gold))
        elseif kind == "fence" then
            chat(string.format("Fenced %d items for |cFFD700%dG|r.", row.count, row.gold))
        else
            chat(string.format("Sold %d items for |cFFD700%dG|r.", row.count, row.gold))
        end
        summaries[kind] = nil
    end, 1000)
end
local function RequestItemSale(bag, slot, quantity, kind)
    SellInventoryItem(bag, slot, quantity)
end
local function RequestItemLaunder(bag, slot, quantity)
    table.insert(pendingLaunders, {quantity = quantity, gold = GetItemLaunderPrice(bag, slot) * quantity})
    LaunderItem(bag, slot, quantity)
end
local saleLocation = "merchant"
local function OnSaleReceipt(_, name, quantity, money)
    -- Receipts are authoritative; formatted/localised names must not gate totals.
    if RagsToRiches and RagsToRiches.SV and RagsToRiches.SV.enabled then
        AddResultSummary(saleLocation, quantity, money)
    end
end
local function OnLaunderResult(_, result)
    local request = table.remove(pendingLaunders, 1)
    if request and result == ITEM_LAUNDER_RESULT_SUCCESS then
        AddResultSummary("launder", request.quantity, request.gold)
    end
end

-- Currency whitelist + names (top 4 only)
--------------------------------------------------------------
local RTR_ALLOWED_CURRENCIES = {
    [CURT_MONEY]           = true, -- Gold
    [CURT_ALLIANCE_POINTS] = true, -- AP
    [CURT_TELVAR_STONES]   = true, -- Tel Var
    [CURT_WRIT_VOUCHERS]   = true, -- Writ Vouchers
}

local RTR_CURRENCY_NAMES = {
    [CURT_MONEY]           = "gold",
    [CURT_ALLIANCE_POINTS] = "alliance points",
    [CURT_TELVAR_STONES]   = "Tel Var stones",
    [CURT_WRIT_VOUCHERS]   = "writ vouchers",
}

--------------------------------------------------------------
-- Number narration (for accessibility mode)
--------------------------------------------------------------
local ONES = {
    [0]  = "zero",
    [1]  = "one",
    [2]  = "two",
    [3]  = "three",
    [4]  = "four",
    [5]  = "five",
    [6]  = "six",
    [7]  = "seven",
    [8]  = "eight",
    [9]  = "nine",
    [10] = "ten",
    [11] = "eleven",
    [12] = "twelve",
    [13] = "thirteen",
    [14] = "fourteen",
    [15] = "fifteen",
    [16] = "sixteen",
    [17] = "seventeen",
    [18] = "eighteen",
    [19] = "nineteen",
}

local TENS = {
    [2] = "twenty",
    [3] = "thirty",
    [4] = "forty",
    [5] = "fifty",
    [6] = "sixty",
    [7] = "seventy",
    [8] = "eighty",
    [9] = "ninety",
}

local SCALE = { "thousand", "million", "billion" }

local function NarrateNumber(n)
    n = tonumber(n) or 0
    n = math.floor(n + 0.5)

    if n < 0 then
        return "minus " .. NarrateNumber(-n)
    end

    if n < 20 then
        return ONES[n]
    end

    if n < 100 then
        local t = math.floor(n / 10)
        local r = n % 10
        if r == 0 then
            return TENS[t]
        else
            return TENS[t] .. " " .. ONES[r]
        end
    end

    if n < 1000 then
        local h = math.floor(n / 100)
        local r = n % 100
        if r == 0 then
            return ONES[h] .. " hundred"
        else
            return ONES[h] .. " hundred " .. NarrateNumber(r)
        end
    end

    -- thousands, millions, billions
    local words = {}
    local unit = 0

    while n > 0 do
        local chunk = n % 1000
        if chunk > 0 then
            local chunkText = NarrateNumber(chunk)
            if unit > 0 and SCALE[unit] then
                chunkText = chunkText .. " " .. SCALE[unit]
            end
            table.insert(words, 1, chunkText)
        end
        n = math.floor(n / 1000)
        unit = unit + 1
    end

    return table.concat(words, " ")
end

-- FormatAmount: numeric normally, narrated words if accessibility mode is active
local function FormatAmount(amount)
    amount = tonumber(amount) or 0

    if IsAccessibilityModeEnabled and IsAccessibilityModeEnabled() then
        return NarrateNumber(amount)
    elseif ZO_LocalizeDecimalNumber then
        return ZO_LocalizeDecimalNumber(amount)
    else
        return tostring(amount)
    end
end

--------------------------------------------------------------
-- Currency helpers
--------------------------------------------------------------

-- Get character & bank amounts
local function GetCharBank(currency)
    local char = GetCurrencyAmount(currency, CURRENCY_LOCATION_CHARACTER)
    local bank = GetCurrencyAmount(currency, CURRENCY_LOCATION_BANK)
    return char, bank
end

-- Move currency between bank <-> character (all 4 use TransferCurrency on PS5)
local function MoveCurrency(currency, fromBankToChar, amount)
    if not amount or amount <= 0 then return end

    -- Currency MUST be a numeric ESO CURT_* constant (1,2,3,6)
    -- Reject anything else (string, table, nil, narration text)
    if type(currency) ~= "number" 
       or currency <= 0 
       or not RTR_ALLOWED_CURRENCIES[currency] then

        if RagsToRiches and RagsToRiches.SV and RagsToRiches.SV.debug then
            chat("Skipping unsupported currency: " .. tostring(currency))
        end
        return
    end


    local fromLoc = fromBankToChar and CURRENCY_LOCATION_BANK or CURRENCY_LOCATION_CHARACTER
    local toLoc   = fromBankToChar and CURRENCY_LOCATION_CHARACTER or CURRENCY_LOCATION_BANK

    if TransferCurrency then
        TransferCurrency(currency, amount, fromLoc, toLoc)
        chat(string.format("Transfer requested: %s %s, %s to %s.", FormatAmount(amount), RTR_CURRENCY_NAMES[currency] or tostring(currency), fromBankToChar and "bank" or "character", fromBankToChar and "character" or "bank"))
    else
        -- API not ready yet, retry once
        zo_callLater(function()
            if TransferCurrency then
                TransferCurrency(currency, amount, fromLoc, toLoc)
                chat(string.format("Transfer requested: %s %s, %s to %s.", FormatAmount(amount), RTR_CURRENCY_NAMES[currency] or tostring(currency), fromBankToChar and "bank" or "character", fromBankToChar and "character" or "bank"))
            elseif RagsToRiches and RagsToRiches.SV and RagsToRiches.SV.debug then
                chat("Currency transfer failed.")
            end
        end, 150)
    end
end

--------------------------------------------------------------
-- Core rebalance logic
--------------------------------------------------------------
local function Rebalance(currency, cfg)
    if not cfg.enabled or cfg.target < 0 then return end

    local charAmt, bankAmt = GetCharBank(currency)
    local target = cfg.target

    if RagsToRiches.SV.debug then
        chat(string.format(
            "%s: char=%s bank=%s target=%s",
            RTR_CURRENCY_NAMES[currency],
            FormatAmount(charAmt),
            FormatAmount(bankAmt),
            FormatAmount(target)
        ))
    end


    -- Deposit excess to bank
    if charAmt > target then
        local deposit = charAmt - target
        MoveCurrency(currency, false, deposit)
        return
    end

    -- Withdraw shortage
    if charAmt < target then
        local need = target - charAmt
        local pull = math.min(need, bankAmt)
        if pull > 0 then
            MoveCurrency(currency, true, pull)
        end
    end
end

--------------------------------------------------------------
-- Rebalance all currencies
--------------------------------------------------------------
local function RebalanceAll()
    if not RagsToRiches.SV.enabled then return end

		Rebalance(CURT_MONEY,           RagsToRiches.SV.gold)
		Rebalance(CURT_ALLIANCE_POINTS, RagsToRiches.SV.ap)
		Rebalance(CURT_WRIT_VOUCHERS,   RagsToRiches.SV.writs)
		Rebalance(CURT_TELVAR_STONES,   RagsToRiches.SV.telvar)


end

local IsFilledSoulGem, IsInventoryReviewItem
local Gear = {}
-- Item IDs work in bank slots even when inventory-use predicates are false.
-- Keep group and Crown variants out of the single-item repair path.
local function KitKind(bag, slot)
    local kind, sub = GetItemType(bag, slot)
    if kind == ITEMTYPE_GROUP_REPAIR or sub == SPECIALIZED_ITEMTYPE_GROUP_REPAIR then return "group" end
    if kind == ITEMTYPE_AVA_REPAIR then return end
    local id = GetItemId(bag, slot)
    if not id or id == 0 then return end
    if kind == ITEMTYPE_CROWN_REPAIR or sub == SPECIALIZED_ITEMTYPE_CROWN_REPAIR or id == 61079 then return "crown" end
    if id == 44879 then return "standard" end
    -- Exact English fallback for variants whose type is just Tool.
    local name = string.lower(GetItemName(bag, slot) or ""):gsub("%^.*$", "")
    if name:find("group repair kit", 1, true) then return "group" end
    if name == "crown repair kit" then return "crown" end
    if name == "equipment repair kit" or name == "grand repair kit" then return "standard" end
    -- Same predicate as ZO_RepairKits_Gamepad. Do not require three
    -- independent repair predicates to succeed on the same inventory slot.
    if IsItemNonCrownRepairKit(bag, slot) then return "standard" end
end

local function AvailableSupply(bag, slot)
    return not IsItemStolen(bag, slot) and not IsItemPlayerLocked(bag, slot)
        and not IsInventoryReviewItem(bag, slot)
end

--------------------------------------------------------------
-- Item stock control
--------------------------------------------------------------
local bankSessionRunning = false
local stockQueueRunning = false
local lockpickExcessNotified = false

local LOCKPICK_ACTIONS = {
    [1] = "Keep",
    [2] = "Sell",
    [3] = "Notify",
}

local function NormalizeLockpickAction(value)
    if type(value) == "table" then
        value = value.data or value.name or value.value or value.index
    end
    if type(value) == "number" then
        value = LOCKPICK_ACTIONS[value]
    elseif type(value) == "string" then
        local numeric = tonumber(value)
        if numeric and LOCKPICK_ACTIONS[numeric] then
            value = LOCKPICK_ACTIONS[numeric]
        end
    end
    if value == "Keep" or value == "Sell" or value == "Notify" then
        return value
    end
    return "Notify"
end

local function GetLockpickAction()
    local cfg = RagsToRiches and RagsToRiches.SV and RagsToRiches.SV.stock
        and RagsToRiches.SV.stock.lockpicks
    return NormalizeLockpickAction(cfg and cfg.action)
end

local function FindItemSlots(bagId, predicate)
    local slots, total = {}, 0
    for slotIndex = 0, GetBagSize(bagId) - 1 do
        local _, stack = GetItemInfo(bagId, slotIndex)
        if stack and stack > 0 and predicate(bagId, slotIndex) then
            table.insert(slots, { slot = slotIndex, count = stack })
            total = total + stack
        end
    end
    return slots, total
end

local function IsCleanLockpick(bagId, slotIndex)
    return GetItemType(bagId, slotIndex) == ITEMTYPE_LOCKPICK
        and not IsItemStolen(bagId, slotIndex)
end

local function GetCleanBankLockpickCount()
    local total = 0
    for _, bankBag in ipairs({ BAG_BANK, BAG_SUBSCRIBER_BANK }) do
        if bankBag then
            local _, count = FindItemSlots(bankBag, IsCleanLockpick)
            total = total + count
        end
    end
    return total
end

local function NotifyLockpickGuildStoreExcess()
    if lockpickExcessNotified or not bankSessionRunning then return end

    local cfg = RagsToRiches.SV.stock and RagsToRiches.SV.stock.lockpicks
    if not cfg or cfg.enabled == false or GetLockpickAction() ~= "Notify" then return end

    local stackSize = math.max(1, tonumber(cfg.stackSize) or 200)
    local bankStacks = math.max(0, math.floor(tonumber(cfg.bankStacks) or 20))
    local reserve = bankStacks * stackSize
    local bankTotal = GetCleanBankLockpickCount()
    local excess = math.max(0, bankTotal - reserve)
    local completeStacks = math.floor(excess / stackSize)
    if completeStacks < 1 then return end

    lockpickExcessNotified = true
    debugChat("You have excess clean lockpicks — sell in the guild store for 8g each.")
    debugChat(string.format("Guild-store stock: %d complete stack%s of %d above your bank reserve.",
        completeStacks, completeStacks == 1 and "" or "s", stackSize))
end

local function QueueMove(queue, bagFrom, slotFrom, bagTo, quantity)
    queue[#queue + 1] = {
        bagFrom = bagFrom,
        slotFrom = slotFrom,
        bagTo = bagTo,
        quantity = quantity,
    }
end

local function SecureMoveItem(bagFrom, slotFrom, bagTo, slotTo, quantity)
    if not CallSecureProtected then return false end
    CallSecureProtected("RequestMoveItem", bagFrom, slotFrom, bagTo, slotTo, quantity)
    return true
end

local function RunStockQueue(queue, onDone)
    if stockQueueRunning then return end
    if not queue or #queue == 0 then
        if onDone then onDone(0, nil) end
        return
    end

    stockQueueRunning = true
    local index, moved = 1, 0
    local handle = ADDON_NAME .. "_STOCK_QUEUE"
    EM:UnregisterForUpdate(handle)
    EM:RegisterForUpdate(handle, 750, function()
        if not bankSessionRunning then
            EM:UnregisterForUpdate(handle)
            stockQueueRunning = false
            if onDone then onDone(moved, "bank closed") end
            return
        end

        local move = queue[index]
        if not move then
            EM:UnregisterForUpdate(handle)
            stockQueueRunning = false
            if onDone then onDone(moved, nil) end
            return
        end

        if move.kit then
            -- Inventory can change during the queued delay. Never move a replacement.
            local sv = RagsToRiches.SV
            local _, count = GetItemInfo(move.bagFrom, move.slotFrom)
            if not sv.enabled or not sv.stock.enabled or not sv.gear.manage
                or sv.gear[move.kit] ~= move.target or count ~= move.count
                or GetItemId(move.bagFrom, move.slotFrom) ~= move.itemId
                or KitKind(move.bagFrom, move.slotFrom) ~= move.kit
                or not AvailableSupply(move.bagFrom, move.slotFrom) then
                index = index + 1
                return
            end
        end
        local destination = GetFreeSlotInBag and GetFreeSlotInBag(move.bagTo)
        if destination == nil and FindFirstEmptySlotInBag then
            destination = FindFirstEmptySlotInBag(move.bagTo)
        end
        if destination == nil and move.kit and move.bagTo == BAG_BANK and IsESOPlusSubscriber() then
            move.bagTo = BAG_SUBSCRIBER_BANK
            destination = FindFirstEmptySlotInBag(move.bagTo)
        end
        if destination == nil then
            EM:UnregisterForUpdate(handle)
            stockQueueRunning = false
            if onDone then onDone(moved, "destination full") end
            return
        end

        if SecureMoveItem(move.bagFrom, move.slotFrom, move.bagTo, destination, move.quantity) then
            moved = moved + move.quantity
        end
        index = index + 1
    end)
end

local function AddFullStackMoves(queue, fromBag, toBag, slots, stacksNeeded, stackSize)
    local added = 0
    for _, entry in ipairs(slots) do
        if added >= stacksNeeded then break end
        -- Stock control deliberately moves complete stacks only.
        if entry.count == stackSize then
            QueueMove(queue, fromBag, entry.slot, toBag, stackSize)
            added = added + 1
        end
    end
    return added
end

-- Retain the last account-bank scan so it can be inspected from Settings
-- after the controller has left the bank scene.
local kitBankSnapshot
local function ScanKits(bag, totals)
    for slot = 0, GetBagSize(bag) - 1 do
        local _, count = GetItemInfo(bag, slot)
        if count and count > 0 then
            local kind = KitKind(bag, slot)
            if kind then
                local row = totals[kind]
                row.total = row.total + count
                if AvailableSupply(bag, slot) then row.available = row.available + count end
            elseif RagsToRiches.SV.debug then
                local name = GetItemName(bag, slot) or ""
                if string.find(string.lower(name), "repair kit", 1, true) and GetItemType(bag, slot) ~= ITEMTYPE_AVA_REPAIR then
                    totals.unknown = totals.unknown or {}
                    totals.unknown[GetItemId(bag, slot)] = name
                end
            end
        end
    end
end

local function KitTotals()
    return { standard = {total=0, available=0}, crown = {total=0, available=0}, group = {total=0, available=0} }
end

local function RecordBankKits()
    if not bankSessionRunning then return end
    kitBankSnapshot = KitTotals()
    ScanKits(BAG_BANK, kitBankSnapshot)
    ScanKits(BAG_SUBSCRIBER_BANK, kitBankSnapshot)
end

function Gear.Report()
    local sv, carried = RagsToRiches.SV, KitTotals()
    ScanKits(BAG_BACKPACK, carried)
    if bankSessionRunning and not kitBankSnapshot then RecordBankKits() end
    local state = not sv.enabled and "addon off" or not sv.stock.enabled and "Stock Control off"
        or not sv.gear.manage and "Balance Repair Kits off" or "balancing on"
    chat("Repair kits - " .. state .. ". Counts show available/total.")
    for _, kind in ipairs({ "standard", "crown", "group" }) do
        local bag, bank = carried[kind], kitBankSnapshot and kitBankSnapshot[kind]
        chat(string.format("%s - carried %d/%d, last bank %s, target %d.", kind == "group" and "group (manual)" or kind,
            bag.available, bag.total, bank and string.format("%d/%d", bank.available, bank.total) or "not scanned", sv.gear[kind]))
    end
    if sv.debug then
        for _, totals in ipairs({ carried, kitBankSnapshot }) do
            for id, name in pairs(totals.unknown or {}) do
                debugChat(string.format("Unclassified %s kit - %s (%d)", totals == carried and "backpack" or "bank", name, id))
            end
        end
    end
end

-- Count individual kits so small reserves do not require a complete stack.
function Gear.QueueKits(queue)
    local sv = RagsToRiches.SV
    if not sv.enabled or not sv.gear.manage then return end
    for _, kind in ipairs({ "standard", "crown", "group" }) do
        local target = sv.gear[kind]
        local function matches(bag, slot)
            return KitKind(bag, slot) == kind and AvailableSupply(bag, slot)
        end
        local carried, total = FindItemSlots(BAG_BACKPACK, matches)
        local remaining = math.abs(total - target)
        local function transfer(from, to, slots)
            for _, entry in ipairs(slots) do
                if remaining == 0 then break end
                local amount = math.min(entry.count, remaining)
                QueueMove(queue, from, entry.slot, to, amount)
                local move = queue[#queue]
                move.kit, move.target, move.count = kind, target, entry.count
                move.itemId = GetItemId(from, entry.slot)
                remaining = remaining - amount
            end
        end
        if total > target then
            transfer(BAG_BACKPACK, BAG_BANK, carried)
        elseif total < target then
            for _, bank in ipairs({ BAG_BANK, BAG_SUBSCRIBER_BANK }) do
                if remaining > 0 then transfer(bank, BAG_BACKPACK, FindItemSlots(bank, matches)) end
            end
        end
    end
end

local function ProcessStockControl(bankBag)
    local cfg = RagsToRiches.SV.stock
    if not cfg or not cfg.enabled or not CallSecureProtected or stockQueueRunning then return end

    local soulPredicate = function(bagId, slotIndex)
        return IsFilledSoulGem(bagId, slotIndex)
    end

    local queue = {}

    -- Clean lockpick working stock:
    --   * Keep mode touches no lockpicks.
    --   * Sell/Notify withdraw one complete stack when carried stock falls below 50.
    --   * Sell/Notify deposit complete stacks whenever carried stock exceeds 399.
    -- Stolen lockpicks are never banked; their fence action is handled separately.
    local lockRule = cfg.lockpicks
    local lockAction = GetLockpickAction()
    if lockRule and lockRule.enabled ~= false and lockAction ~= "Keep" then
        local bagSlots, bagCount = FindItemSlots(BAG_BACKPACK, IsCleanLockpick)
        local bankSlots, bankCount = FindItemSlots(bankBag, IsCleanLockpick)
        local stackSize = math.max(1, tonumber(lockRule.stackSize) or 200)
        local carryMax = math.max(stackSize, tonumber(lockRule.carryMax) or 399)
        local low = math.max(0, tonumber(lockRule.low) or 50)

        if bagCount < low and bankCount >= stackSize then
            AddFullStackMoves(queue, bankBag, BAG_BACKPACK, bankSlots, 1, stackSize)
        elseif bagCount > carryMax then
            local stacksToDeposit = math.max(0, math.ceil((bagCount - carryMax) / stackSize))
            AddFullStackMoves(queue, BAG_BACKPACK, bankBag, bagSlots, stacksToDeposit, stackSize)
        end
    end

    -- Filled soul gems: keep a configurable number of stacks carried and in
    -- the bank. Only fill unused bank capacity; anything above the combined
    -- allowance stays carried so a merchant can sell complete excess stacks.
    local soulRule = cfg.soulGems
    if soulRule and soulRule.enabled then
        local bagSlots, bagCount = FindItemSlots(BAG_BACKPACK, soulPredicate)
        local bankSlots, bankCount = FindItemSlots(bankBag, soulPredicate)
        local stackSize = math.max(1, tonumber(soulRule.stackSize) or 200)
        local carryStacks = math.max(1, tonumber(soulRule.characterStacks) or 2)
        local bankStacks = math.max(0, tonumber(soulRule.bankStacks) or 5)
        local carryReserve = carryStacks * stackSize
        local bankReserve = bankStacks * stackSize
        local low = math.max(0, tonumber(soulRule.low) or 50)

        if bagCount < low and bankCount >= stackSize then
            AddFullStackMoves(queue, bankBag, BAG_BACKPACK, bankSlots, 1, stackSize)
        elseif bagCount >= carryReserve + stackSize and bankCount < bankReserve then
            local carryExcessStacks = math.floor((bagCount - carryReserve) / stackSize)
            local bankCapacityStacks = math.floor((bankReserve - bankCount) / stackSize)
            local stacksToDeposit = math.max(0, math.min(carryExcessStacks, bankCapacityStacks))
            AddFullStackMoves(queue, BAG_BACKPACK, bankBag, bagSlots, stacksToDeposit, stackSize)
        end
    end

    Gear.QueueKits(queue)
    if RagsToRiches.SV.debug then Gear.Report() end
    RunStockQueue(queue, function(moved, reason)
        if moved > 0 then RecordBankKits() end
        if moved > 0 then chat(string.format("Stock transfer requested for %d item%s.", moved, moved == 1 and "" or "s")) end
        if reason then debugChat("Stock control stopped: " .. reason .. ".") end
        -- Allow the secure inventory moves to settle before counting the bank.
        if GetLockpickAction() == "Notify" then
            zo_callLater(NotifyLockpickGuildStoreExcess, 500)
        end
    end)
end

--------------------------------------------------------------
-- Banking event control — PS5 SAFE VERSION
--------------------------------------------------------------
local hasBalanced = false
local bankVisit = 0

local function OnBankOpened(_, bag)
    -- Only react to actual account banks
    if bag ~= BAG_BANK and bag ~= BAG_SUBSCRIBER_BANK then
        return
    end

    bankSessionRunning = true
    if hasBalanced then return end

    local visit = bankVisit
    local function safeTry()
        if not bankSessionRunning or visit ~= bankVisit or hasBalanced then return end
        if not TransferCurrency then
            zo_callLater(safeTry, 100)
            return
        end

        RebalanceAll()
        RecordBankKits()
        ProcessStockControl(bag)
        hasBalanced = true
    end

    zo_callLater(safeTry, 250)
end



local function OnBankClosed()
    bankVisit = bankVisit + 1
    bankSessionRunning = false
    stockQueueRunning = false
    lockpickExcessNotified = false
    EM:UnregisterForUpdate(ADDON_NAME .. "_STOCK_QUEUE")
    hasBalanced = false
end


--------------------------------------------------------------
-- Backpack monitor and safe inventory automation
--------------------------------------------------------------
local backpackWarningBand = nil
local merchantBusy = false
local fenceBusy = false
local fencePreviewHooksInstalled = false
local fencePreviewSelections = { sell = {}, launder = {} }
local fencePreviewDeselections = { sell = {}, launder = {} }

-- Accidental theft protection -------------------------------------------------
-- Do not call SetSetting here: ESO treats it as a private/protected function on
-- console. Instead, intercept the interaction before ESO starts it. If the
-- reticle target is owned and the player is not in one of ESO's safe stealth
-- states, the interaction is ignored. This follows the same interaction-level
-- approach used by established auto-loot addons and leaves the player's own
-- base-game settings untouched.
local theftInteractionHookInstalled = false

local function IsPlayerHiddenForTheftProtection()
    local state = GetUnitStealthState("player")
    return state == STEALTH_STATE_HIDDEN
        or state == STEALTH_STATE_HIDDEN_ALMOST_DETECTED
        or state == STEALTH_STATE_STEALTH
        or state == STEALTH_STATE_STEALTH_ALMOST_DETECTED
end

local function IsThievesTroveInteractable()
    if not GetGameCameraInteractableActionInfo then return false end
    local _, name = GetGameCameraInteractableActionInfo()
    if type(name) ~= "string" or name == "" then return false end

    -- Thieves Troves are competitive world containers. Do not hold the player
    -- at the reticle waiting for stealth while another player can take the trove.
    -- The displayed interactable name is the only public target detail that
    -- distinguishes the trove from ordinary owned containers at interaction time.
    local normalizedName = zo_strlower(name)
    return normalizedName:find("thieves trove", 1, true) ~= nil
        or normalizedName:find("thieves' trove", 1, true) ~= nil
end

local function InstallAccidentalTheftProtection()
    if theftInteractionHookInstalled then return end
    if not INTERACTIVE_WHEEL_MANAGER or not INTERACTIVE_WHEEL_MANAGER.StartInteraction then return end

    local originalStartInteraction = INTERACTIVE_WHEEL_MANAGER.StartInteraction

    INTERACTIVE_WHEEL_MANAGER.StartInteraction = function(self, interactionType, ...)
        local enabled = RagsToRiches
            and RagsToRiches.SV
            and RagsToRiches.SV.fence
            and RagsToRiches.SV.fence.preventAccidentalTheftUnlessHidden == true

        if enabled then
            local _, _, _, isOwned = GetGameCameraInteractableActionInfo()
            local thievesTrove = IsThievesTroveInteractable()
            if isOwned and not thievesTrove and not IsPlayerHiddenForTheftProtection() then
                if RagsToRiches.SV.debug then
                    chat("Theft blocked - not hidden.")
                end
                return true
            elseif thievesTrove and RagsToRiches.SV.debug then
                debugChat("Thieves Trove: stealth check skipped.")
            end
        end

        return originalStartInteraction(self, interactionType, ...)
    end

    theftInteractionHookInstalled = true
end
local craftBusy = false
local stolenContainerBusy = false
local deconstructionPreviewPrepared = false
local containerLootPending = false

local ORNATE_TRAITS = {
    [ITEM_TRAIT_TYPE_ARMOR_ORNATE] = true,
    [ITEM_TRAIT_TYPE_WEAPON_ORNATE] = true,
    [ITEM_TRAIT_TYPE_JEWELRY_ORNATE] = true,
}

local INTRICATE_TRAITS = {
    [ITEM_TRAIT_TYPE_ARMOR_INTRICATE] = true,
    [ITEM_TRAIT_TYPE_WEAPON_INTRICATE] = true,
    [ITEM_TRAIT_TYPE_JEWELRY_INTRICATE] = true,
}

local INTRICATE_ACTIONS = {
    [1] = "Keep",
    [2] = "Deconstruct",
    [3] = "Sell",
}

local function NormalizeIntricateAction(value)
    if type(value) == "table" then
        value = value.data or value.name or value.value or value.index
    end
    if type(value) == "number" then
        value = INTRICATE_ACTIONS[value]
    elseif type(value) == "string" then
        local numeric = tonumber(value)
        if numeric and INTRICATE_ACTIONS[numeric] then
            value = INTRICATE_ACTIONS[numeric]
        end
    end
    if value == "Keep" or value == "Deconstruct" or value == "Sell" then
        return value
    end
    return "Keep"
end

local function GetIntricateAction()
    local cfg = RagsToRiches and RagsToRiches.SV and RagsToRiches.SV.deconstruct
    return NormalizeIntricateAction(cfg and cfg.intricateAction)
end

local CATEGORY_ACTIONS = {
    [1] = "Keep",
    [2] = "Deconstruct",
    [3] = "Sell",
}

local function NormalizeCategoryAction(value, fallback)
    if type(value) == "table" then
        value = value.data or value.name or value.value or value.index
    end
    if type(value) == "number" then
        value = CATEGORY_ACTIONS[value]
    elseif type(value) == "string" then
        local numeric = tonumber(value)
        if numeric and CATEGORY_ACTIONS[numeric] then value = CATEGORY_ACTIONS[numeric] end
    end
    if value == "Keep" or value == "Deconstruct" or value == "Sell" then return value end
    return fallback or "Keep"
end

local function GetEquipmentCategory(bagId, slotIndex, itemType)
    itemType = itemType or GetItemType(bagId, slotIndex)
    if itemType == ITEMTYPE_GLYPH_ARMOR
        or itemType == ITEMTYPE_GLYPH_WEAPON
        or itemType == ITEMTYPE_GLYPH_JEWELRY then
        return "enchants", "enchantment"
    end

    local equipType = GetItemEquipType(bagId, slotIndex)
    if equipType == EQUIP_TYPE_RING or equipType == EQUIP_TYPE_NECK then
        return "jewelry", "jewellery"
    end
    if GetItemWeaponType(bagId, slotIndex) ~= WEAPONTYPE_NONE then
        return "weapons", "weapon"
    end
    if itemType == ITEMTYPE_ARMOR then return "armor", "armour" end
    return nil, nil
end

local function GetEquipmentCategoryAction(categoryKey)
    local cfg = RagsToRiches and RagsToRiches.SV and RagsToRiches.SV.deconstruct or {}
    local actionKeys = {
        weapons = "weaponAction",
        armor = "armorAction",
        enchants = "enchantAction",
        jewelry = "jewelryAction",
    }
    return NormalizeCategoryAction(cfg[actionKeys[categoryKey]], "Keep")
end

local function IsProtectedLegendary(bagId, slotIndex)
    local cfg = RagsToRiches.SV.protection or {}
    if cfg.legendary == false then return false end
    local displayQuality = GetItemDisplayQuality(bagId, slotIndex)
    local functionalQuality = tonumber(GetItemFunctionalQuality(bagId, slotIndex)) or 0
    local legendaryQuality = tonumber(ITEM_FUNCTIONAL_QUALITY_LEGENDARY)
        or tonumber(ITEM_QUALITY_LEGENDARY) or 5
    if ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE and displayQuality == ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE then
        return false
    end
    return functionalQuality >= legendaryQuality
end


IsFilledSoulGem = function(bagId, slotIndex)
    if GetItemType(bagId, slotIndex) ~= ITEMTYPE_SOUL_GEM then return false end
    if IsItemSoulGem then return IsItemSoulGem(SOUL_GEM_TYPE_FILLED, bagId, slotIndex) end
    local link = GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT)
    if GetItemLinkSoulGemInfo then
        local soulGemType = GetItemLinkSoulGemInfo(link)
        return soulGemType == SOUL_GEM_TYPE_FILLED
    end
    return false
end

local function IsTripot(bagId, slotIndex)
    local itemType = GetItemType(bagId, slotIndex)
    if itemType ~= ITEMTYPE_POTION then return false end
    local name = zo_strlower(GetItemName(bagId, slotIndex) or '')
    return name:find('tri', 1, true) ~= nil
        or name:find('three', 1, true) ~= nil
        or name:find('restoration', 1, true) ~= nil
end

local function LargeAlert(text, sound)
    local chosenSound = (RagsToRiches.SV.backpack.sound and sound) or SOUNDS.NONE
    local CSA = CENTER_SCREEN_ANNOUNCE
    if CSA and CSA.CreateMessageParams then
        local params = CSA:CreateMessageParams(CSA_CATEGORY_LARGE_TEXT, chosenSound)
        params:SetText(text)
        params:SetCSAType(CENTER_SCREEN_ANNOUNCE_TYPE_BAG_CAPACITY_CHANGED)
        CSA:DisplayMessage(params)
    else
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, chosenSound, text)
    end
end

local function GetBackpackFreeSlots()
    return math.max(0, GetBagSize(BAG_BACKPACK) - GetNumBagUsedSlots(BAG_BACKPACK))
end

local function GetWarningBand(freeSlots)
    local cfg = RagsToRiches.SV.backpack
    local threshold = math.max(0, tonumber(cfg.threshold) or 10)
    local step = math.max(1, tonumber(cfg.repeatStep) or 5)
    if freeSlots > threshold then return nil end
    if freeSlots <= 0 then return 0 end
    return math.floor((freeSlots - 1) / step) * step + 1
end

local function CheckBackpackSpace(force)
    local cfg = RagsToRiches.SV.backpack
    if not cfg.enabled then
        backpackWarningBand = nil
        return
    end

    local freeSlots = GetBackpackFreeSlots()
    local band = GetWarningBand(freeSlots)
    if band == nil then
        backpackWarningBand = nil
        return
    end

    if force or band ~= backpackWarningBand then
        backpackWarningBand = band
        if freeSlots == 0 then
            LargeAlert("BACKPACK FULL", SOUNDS.NEGATIVE_CLICK)
        else
            LargeAlert(string.format("Backpack: %d spaces left.", freeSlots), SOUNDS.NEGATIVE_CLICK)
        end
    end
end

local function MatchesDefinedConstant(value, ...)
    for index = 1, select("#", ...) do
        local constant = select(index, ...)
        if constant ~= nil and value == constant then
            return true
        end
    end
    return false
end

local function IsScribingScriptItem(bagId, slotIndex, itemLink, itemType, specializedType)
    itemLink = itemLink or GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT)
    itemType = itemType or GetItemType(bagId, slotIndex)
    specializedType = specializedType or (GetItemSpecializedType and GetItemSpecializedType(bagId, slotIndex))

    local linkItemType, linkSpecializedType
    if GetItemLinkItemType and itemLink and itemLink ~= "" then
        linkItemType, linkSpecializedType = GetItemLinkItemType(itemLink)
    end
    if not linkSpecializedType and GetItemLinkSpecializedItemType and itemLink and itemLink ~= "" then
        linkSpecializedType = GetItemLinkSpecializedItemType(itemLink)
    end

    if MatchesDefinedConstant(itemType, ITEMTYPE_CRAFTED_ABILITY_SCRIPT)
        or MatchesDefinedConstant(linkItemType, ITEMTYPE_CRAFTED_ABILITY_SCRIPT) then
        return true
    end

    return MatchesDefinedConstant(specializedType,
            SPECIALIZED_ITEMTYPE_CRAFTED_ABILITY_SCRIPT_PRIMARY,
            SPECIALIZED_ITEMTYPE_CRAFTED_ABILITY_SCRIPT_SECONDARY,
            SPECIALIZED_ITEMTYPE_CRAFTED_ABILITY_SCRIPT_TERTIARY
        )
        or MatchesDefinedConstant(linkSpecializedType,
            SPECIALIZED_ITEMTYPE_CRAFTED_ABILITY_SCRIPT_PRIMARY,
            SPECIALIZED_ITEMTYPE_CRAFTED_ABILITY_SCRIPT_SECONDARY,
            SPECIALIZED_ITEMTYPE_CRAFTED_ABILITY_SCRIPT_TERTIARY
        )
end

local function IsGameplayProtectedItem(bagId, slotIndex, itemLink)
    local itemType = GetItemType(bagId, slotIndex)
    local specializedType = GetItemSpecializedType and GetItemSpecializedType(bagId, slotIndex)
        or (GetItemLinkSpecializedItemType and GetItemLinkSpecializedItemType(itemLink))

    if KitKind(bagId, slotIndex) then return true, "repair kit" end
    if MatchesDefinedConstant(itemType,
        ITEMTYPE_REPAIR_KIT,
        ITEMTYPE_GROUP_REPAIR_KIT,
        ITEMTYPE_SIEGE,
        ITEMTYPE_MASTER_WRIT,
        ITEMTYPE_TREASURE_MAP
    ) then return true, "gameplay item" end

    if MatchesDefinedConstant(specializedType,
        SPECIALIZED_ITEMTYPE_TROPHY_SURVEY_REPORT,
        SPECIALIZED_ITEMTYPE_TROPHY_TREASURE_MAP,
        SPECIALIZED_ITEMTYPE_TROPHY_KEY_FRAGMENT,
        SPECIALIZED_ITEMTYPE_TROPHY_MUSEUM_PIECE,
        SPECIALIZED_ITEMTYPE_TROPHY_SCROLL,
        SPECIALIZED_ITEMTYPE_TROPHY_MATERIAL_UPGRADER,
        SPECIALIZED_ITEMTYPE_TROPHY_KEY,
        SPECIALIZED_ITEMTYPE_TROPHY_COLLECTIBLE_FRAGMENT,
        SPECIALIZED_ITEMTYPE_TROPHY_UPGRADE_FRAGMENT,
        SPECIALIZED_ITEMTYPE_TROPHY_DUNGEON_BUFF_INGREDIENT,
        SPECIALIZED_ITEMTYPE_TROPHY_TRIBUTE_CLUE,
        SPECIALIZED_ITEMTYPE_REPAIR_KIT_GROUP,
        SPECIALIZED_ITEMTYPE_REPAIR_KIT_CROWN,
        SPECIALIZED_ITEMTYPE_GROUP_REPAIR_KIT
    ) then return true, "gameplay item" end

    if itemType == ITEMTYPE_LOCKPICK then return true, "stock controlled lockpicks" end
    if itemType == ITEMTYPE_SOUL_GEM then return true, "stock controlled soul gems" end
    return false, nil
end

-- Resolve the exact item research line, then query this character's knowledge.
-- The generic Can Research inventory flag is not proof that the trait is unknown.
local function IsResearchableEquipment(bagId, slotIndex)
    local itemType = GetItemType(bagId, slotIndex)
    if itemType ~= ITEMTYPE_ARMOR and itemType ~= ITEMTYPE_WEAPON then return false end
    if GetItemActorCategory(bagId, slotIndex) == GAMEPLAY_ACTOR_CATEGORY_COMPANION then return false end
    local trait = GetItemTrait(bagId, slotIndex)
    if not trait or trait == ITEM_TRAIT_TYPE_NONE or INTRICATE_TRAITS[trait] or ORNATE_TRAITS[trait] then return false end
    if GetItemTraitInformation then
        local ok, status = pcall(GetItemTraitInformation, bagId, slotIndex)
        if ok and ((ITEM_TRAIT_INFORMATION_RETRAITED and status == ITEM_TRAIT_INFORMATION_RETRAITED)
            or (ITEM_TRAIT_INFORMATION_RECONSTRUCTED and status == ITEM_TRAIT_INFORMATION_RECONSTRUCTED)) then return false end
    end
    if GetRearchLineInfoFromRetraitItem and GetNumSmithingResearchLines and GetSmithingResearchLineInfo and GetSmithingResearchLineTraitInfo then
        -- ESO spells this API Re arch (GetRearch...), not GetResearch....
        local ok, craft, itemLineName = pcall(GetRearchLineInfoFromRetraitItem, bagId, slotIndex)
        if ok and craft and type(itemLineName) == "string" and itemLineName ~= "" then
            local countOK, lineCount = pcall(GetNumSmithingResearchLines, craft)
            if countOK and type(lineCount) == "number" then
                for lineIndex = 1, lineCount do
                    local lineOK, lineName, _, traitCount = pcall(GetSmithingResearchLineInfo, craft, lineIndex)
                    if lineOK and lineName == itemLineName and type(traitCount) == "number" then
                        for traitIndex = 1, traitCount do
                            local traitOK, lineTrait, _, known = pcall(GetSmithingResearchLineTraitInfo, craft, lineIndex, traitIndex)
                            if traitOK and lineTrait == trait then
                                if known == true then return false, "trait already known by this character" end
                                if known == false then return true, "trait unknown to this character" end
                                return nil, "character research knowledge unavailable"
                            end
                        end
                        return nil, "item trait not found on its research line"
                    end
                end
            end
        end
    end
    -- A positive knowledge result is useful even if line resolution is absent.
    -- A false result alone cannot establish whether this item has a valid line.
    if IsItemTraitKnownForRetraitResult then
        local ok, known = pcall(IsItemTraitKnownForRetraitResult, bagId, slotIndex, trait)
        if ok and known == true then return false, "trait already known by this character" end
    end
    return nil, "character research knowledge unavailable"
end

-- Item Keep overrides are saved in the active account/character profile.
local inventoryReviewItems = {}
IsInventoryReviewItem = function(bagId, slotIndex)
    local id = Id64ToString(GetItemUniqueId(bagId, slotIndex))
    local rules = RagsToRiches.SV.itemRules or {}
    return inventoryReviewItems[id] == true or (rules.keptItems and rules.keptItems[id] == true)
end

local function IsProtectedItem(bagId, slotIndex, allowStolen)
    local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT)
    local cfg = RagsToRiches.SV.protection or {}
    if itemLink == "" then return true, "empty" end
    if IsInventoryReviewItem(bagId, slotIndex) then return true, "inventory review" end
    if IsItemPlayerLocked(bagId, slotIndex) then return true, "locked" end
    if not allowStolen and IsItemStolen(bagId, slotIndex) then return true, "stolen: fence only" end
    local mythic = ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE and GetItemDisplayQuality(bagId, slotIndex) == ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE
    if mythic and cfg.mythic ~= false then return true, "protected mythic" end
    if cfg.reconstructed ~= false and IsItemReconstructed and IsItemReconstructed(bagId, slotIndex) then return true, "protected reconstructed" end
    if cfg.crafted ~= false and IsItemLinkCrafted(itemLink) then return true, "protected crafted" end
    if IsTripot(bagId, slotIndex) then return true, "tripot" end
    -- Fence utilities have their own laundering rules; clean stock has its own reserves.
    local itemType = GetItemType(bagId, slotIndex)
    local fenceUtility = allowStolen and MatchesDefinedConstant(itemType, ITEMTYPE_TOOL, ITEMTYPE_SOUL_GEM, ITEMTYPE_LOCKPICK, ITEMTYPE_REPAIR_KIT, ITEMTYPE_GROUP_REPAIR_KIT)
    if not fenceUtility then
        local protected, reason = IsGameplayProtectedItem(bagId, slotIndex, itemLink)
        if protected then return true, reason end
    end
    return false, nil
end

local function NormalizePolicyAction(value, fallback)
    if type(value) == "table" then value = value.data or value.name or value.value or value.index end
    if type(value) == "number" then value = ({ "Keep", "Deconstruct", "Sell", "Follow" })[value] end
    if type(value) == "string" and tonumber(value) then value = ({ "Keep", "Deconstruct", "Sell", "Follow" })[tonumber(value)] end
    if value == "Keep" or value == "Deconstruct" or value == "Sell" or value == "Follow" then return value end
    return fallback or "Keep"
end

local bindingAttempts = {}
local bindingFailures = {}
local bindingResumed = {}
local bindingOutcomeReasons = {}
local RefreshBoundItem
local ResumeItemProcessing
local merchantSessionOpen = false
local activeDeconstructionSource
local function GetUncollectedStatus(bagId, slotIndex)
    -- Query actual sticker-book knowledge by item ID, independently of the UI
    -- marker refresh. AutoBind uses this same public collection API pair.
    if IsItemLinkSetCollectionPiece and GetItemLinkItemId and IsItemSetCollectionPieceUnlocked then
        local link = GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT)
        local pieceOK, isPiece = pcall(IsItemLinkSetCollectionPiece, link)
        if pieceOK and isPiece == false then return false end
        if pieceOK and isPiece == true then
            local idOK, pieceId = pcall(GetItemLinkItemId, link)
            if idOK and type(pieceId) == "number" and pieceId > 0 then
                local knownOK, unlocked = pcall(IsItemSetCollectionPieceUnlocked, pieceId)
                if knownOK and type(unlocked) == "boolean" then return not unlocked end
            end
        end
    end
    if not IsItemLockedSetPiece then return nil end
    local ok, missing = pcall(IsItemLockedSetPiece, bagId, slotIndex)
    if not ok or type(missing) ~= "boolean" then return nil end
    return missing
end

local function ApplyCollectionPolicy(bagId, slotIndex, allowBind)
    local missing = GetUncollectedStatus(bagId, slotIndex)
    if missing == nil then return "Keep", "collection status unavailable" end
    if not missing then return nil end
    local policy = RagsToRiches.SV.itemRules or {}
    if policy.uncollectedAction ~= "Bind" then return "Keep", "uncollected set piece" end
    if IsItemStolen(bagId, slotIndex) then return "Keep", "uncollected: launder before binding" end
    local id = Id64ToString(GetItemUniqueId(bagId, slotIndex))
    if bindingFailures[id] then return "Keep", bindingFailures[id] end
    if not allowBind then return "Keep", bindingAttempts[id] and "binding requested; collection not confirmed" or "uncollected: auto-bind not yet requested" end
    if not bindingAttempts[id] then
        bindingAttempts[id] = true
        if not IsItemBound or not IsItemBound(bagId, slotIndex) then
            local ok = BindItem and pcall(BindItem, bagId, slotIndex)
            if not ok then
                bindingFailures[id] = "binding request failed"
                chat(string.format("%s - bind failed; kept.", GetItemLink(bagId, slotIndex)))
                return "Keep", bindingFailures[id]
            end
            debugChat("Binding requested for " .. GetItemLink(bagId, slotIndex) .. "; checking the result.")
        end
        for _, delay in ipairs({ 250, 750, 1500, 3000 }) do
            local isFinalCheck = delay == 3000
            zo_callLater(function()
                if not RagsToRiches.SV.enabled or Id64ToString(GetItemUniqueId(bagId, slotIndex)) ~= id then return end
                if RefreshBoundItem then RefreshBoundItem(bagId, slotIndex) end
                if isFinalCheck and GetUncollectedStatus(bagId, slotIndex) ~= false and not bindingFailures[id] then
                    bindingFailures[id] = "binding/collection could not be confirmed"
                    chat(string.format("%s - bind unconfirmed; kept.", GetItemLink(bagId, slotIndex)))
                end
            end, delay)
        end
    end
    return "Keep", "binding requested; collection not confirmed"
end

local function IsKnownLearnableItem(bagId, slotIndex, itemLink, itemType)
    -- Prefer the dedicated knowledge APIs when the client exposes them.
    if itemType == ITEMTYPE_RECIPE and IsItemLinkRecipeKnown then
        return IsItemLinkRecipeKnown(itemLink)
    end
    if itemType == ITEMTYPE_RACIAL_STYLE_MOTIF and IsItemLinkBookKnown then
        return IsItemLinkBookKnown(itemLink)
    end

    -- Conservative fallback: only treat a supported learnable category as known
    -- when ESO no longer reports that inventory item as usable to learn.
    return not CanItemBeUsedToLearn(bagId, slotIndex)
end

local FURNISHING_RECIPE_SPECIALIZED_TYPES = {}
local function AddDefinedSpecializedType(constant)
    if constant ~= nil then FURNISHING_RECIPE_SPECIALIZED_TYPES[constant] = true end
end

-- ESO exposes furnishing plans as ITEMTYPE_RECIPE, so use the dedicated API
-- where available and retain specialized-type guards for client compatibility.
AddDefinedSpecializedType(SPECIALIZED_ITEMTYPE_RECIPE_ALCHEMY_FORMULA_FURNISHING)
AddDefinedSpecializedType(SPECIALIZED_ITEMTYPE_RECIPE_BLACKSMITHING_DIAGRAM_FURNISHING)
AddDefinedSpecializedType(SPECIALIZED_ITEMTYPE_RECIPE_CLOTHIER_PATTERN_FURNISHING)
AddDefinedSpecializedType(SPECIALIZED_ITEMTYPE_RECIPE_ENCHANTING_SCHEMATIC_FURNISHING)
AddDefinedSpecializedType(SPECIALIZED_ITEMTYPE_RECIPE_JEWELRYCRAFTING_SKETCH_FURNISHING)
AddDefinedSpecializedType(SPECIALIZED_ITEMTYPE_RECIPE_PROVISIONING_DESIGN_FURNISHING)
AddDefinedSpecializedType(SPECIALIZED_ITEMTYPE_RECIPE_WOODWORKING_BLUEPRINT_FURNISHING)

local function IsFurnishingPlan(itemLink, specializedType)
    if IsItemLinkFurnitureRecipe then
        return IsItemLinkFurnitureRecipe(itemLink)
    end
    return FURNISHING_RECIPE_SPECIALIZED_TYPES[specializedType] == true
end

local function IsMotifOrStyle(bagId, slotIndex, itemType)
    if itemType == ITEMTYPE_RACIAL_STYLE_MOTIF then return true end
    local specialized = GetItemSpecializedType and GetItemSpecializedType(bagId, slotIndex)
    return MatchesDefinedConstant(specialized, SPECIALIZED_ITEMTYPE_COLLECTIBLE_STYLE_PAGE, SPECIALIZED_ITEMTYPE_CONTAINER_STYLE_PAGE)
end

local function IsSetEquipment(itemLink)
    -- GetItemLinkSetInfo is the preferred test because non-collection set items
    -- still belong to a set. If the API is unavailable, fail safe and treat the
    -- item as set equipment so RagsToRiches will not sell it automatically.
    if GetItemLinkSetInfo then
        local hasSet = select(1, GetItemLinkSetInfo(itemLink, false))
        if type(hasSet) == "boolean" then
            return hasSet
        end
    end
    if IsItemLinkSetCollectionPiece then
        return IsItemLinkSetCollectionPiece(itemLink)
    end
    return true
end

-- A terminal action is shared by all destinations; junk never overrides it.
local function GetPriorityDecision(bagId, slotIndex, allowBind, allowStolen)
    local protected, reason = IsProtectedItem(bagId, slotIndex, allowStolen)
    if protected then return "Keep", reason end
    local itemType = GetItemType(bagId, slotIndex)
    local isGear = itemType == ITEMTYPE_ARMOR or itemType == ITEMTYPE_WEAPON
    local legendary = IsProtectedLegendary(bagId, slotIndex)
    -- Keep legendary gear out of collection binding and equipment disposal.
    if legendary and isGear then return "Keep", "protected legendary" end
    local action, collectionReason = ApplyCollectionPolicy(bagId, slotIndex, allowBind)
    if action then return action, collectionReason end
    local researchable, researchReason = IsResearchableEquipment(bagId, slotIndex)
    if researchable == nil and isGear then return "Keep", researchReason or "character research knowledge unavailable" end
    local rules = RagsToRiches.SV.itemRules or {}
    if researchable then
        action = NormalizePolicyAction(rules.researchAction, "Keep")
        if action ~= "Follow" then return action, "trait unknown to this character: " .. action end
    end
    if not isGear and CanItemBeUsedToLearn(bagId, slotIndex) then
        local key = "unknownOtherAction"
        local link = GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT)
        if IsMotifOrStyle(bagId, slotIndex, itemType) then key = "unknownMotifAction"
        elseif itemType == ITEMTYPE_RECIPE then key = IsFurnishingPlan(link, GetItemSpecializedType and GetItemSpecializedType(bagId, slotIndex)) and "unknownPlanAction" or "unknownRecipeAction" end
        action = NormalizePolicyAction(rules[key], "Keep")
        if action ~= "Follow" then return action, "not learned: " .. action end
    end
    if not legendary then
        local trait = GetItemTrait(bagId, slotIndex)
        if INTRICATE_TRAITS[trait] then return GetIntricateAction(), "intricate policy" end
        if ORNATE_TRAITS[trait] then return NormalizePolicyAction(rules.ornateAction, "Sell"), "ornate policy" end
    end
    if IsScribingScriptItem(bagId, slotIndex, nil, itemType) then
        local merchant = RagsToRiches.SV.merchant or {}
        return merchant.sellScripts == true and "Sell" or "Keep", "scribing scripts policy (unknown policy runs first)"
    end
    if legendary then return "Keep", "protected legendary" end
    return nil, researchReason
end

local function GetItemDecision(bagId, slotIndex, allowBind, allowStolen)
    local action, reason = GetPriorityDecision(bagId, slotIndex, allowBind, allowStolen)
    if action then return action, reason end
    local cfg = RagsToRiches.SV.merchant or {}
    local rules = RagsToRiches.SV.itemRules or {}
    local itemType = GetItemType(bagId, slotIndex)
    local link = GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT)
    local quality = tonumber(GetItemFunctionalQuality(bagId, slotIndex)) or 0
    local lowQuality = quality >= 1 and quality <= 3
    if itemType == ITEMTYPE_RECIPE or IsMotifOrStyle(bagId, slotIndex, itemType) then
        if not IsKnownLearnableItem(bagId, slotIndex, link, itemType) then return "Keep", "unknown document with no sale decision" end
        local sell = cfg.knownMotifs == true
        if itemType == ITEMTYPE_RECIPE then
            if IsFurnishingPlan(link, GetItemSpecializedType and GetItemSpecializedType(bagId, slotIndex)) then sell = cfg.knownFurnishingPlans == true else sell = cfg.knownRecipes == true end
        end
        return lowQuality and sell and "Sell" or "Keep", "known document policy (white/green/blue only)"
    end
    if GetItemActorCategory(bagId, slotIndex) == GAMEPLAY_ACTOR_CATEGORY_COMPANION then return cfg.companionGear == true and quality >= 2 and quality <= 3 and "Sell" or "Keep", "companion equipment policy" end
    local category, categoryLabel = GetEquipmentCategory(bagId, slotIndex, itemType)
    if category then
        if quality < 1 or quality > (tonumber(rules.maxEquipmentQuality) or 4) then return "Keep", "outside equipment quality filter" end
        local nonSetAction = NormalizePolicyAction(rules.nonSetAction, "Follow")
        if nonSetAction ~= "Follow" and lowQuality and (itemType == ITEMTYPE_ARMOR or itemType == ITEMTYPE_WEAPON) and not IsSetEquipment(link) then return nonSetAction, "white/green/blue non-set equipment policy" .. (reason and ("; " .. reason) or "") end
        return GetEquipmentCategoryAction(category), categoryLabel .. " category policy" .. (reason and ("; " .. reason) or "")
    end
    local id = Id64ToString(GetItemUniqueId(bagId, slotIndex))
    if cfg.sellJunk == true and IsItemJunk(bagId, slotIndex) and not (rules.saleMarks and rules.saleMarks[id]) then return "Sell", "other junk (first rules still apply)" end
    if cfg.prioritySell == true and IsItemPrioritySell and IsItemPrioritySell(bagId, slotIndex) then return "Sell", "ESO priority-sell item" end
    if cfg.vendorTrash ~= false and (IsItemLinkVendorTrash(link) or MatchesDefinedConstant(itemType, ITEMTYPE_TRASH, ITEMTYPE_TREASURE)) then return "Sell", "vendor trash/treasure" end
    if cfg.basicPotions == true and MatchesDefinedConstant(itemType, ITEMTYPE_POTION, ITEMTYPE_POISON) then return "Sell", "basic potion/poison" end
    if cfg.whiteItems == true and quality == 1 then return "Sell", "other white-quality item" end
    return "Keep", "unmatched item"
end

local function IsSafeMerchantItem(bagId, slotIndex, allowBind)
    local action, reason = GetItemDecision(bagId, slotIndex, allowBind)
    return action == "Sell", reason
end

local function GetFilledSoulGemExcessForSale()
    local cfg = RagsToRiches.SV.stock and RagsToRiches.SV.stock.soulGems
    if not cfg or not cfg.enabled or cfg.sellExcess == false then return 0 end

    local stackSize = math.max(1, tonumber(cfg.stackSize) or 200)
    local carryStacks = math.max(1, tonumber(cfg.characterStacks) or 2)
    local bankStacks = math.max(0, tonumber(cfg.bankStacks) or 5)
    local _, carried = FindItemSlots(BAG_BACKPACK, function(bagId, slotIndex)
        return IsFilledSoulGem(bagId, slotIndex)
    end)

    local bankTotal = 0
    for _, bankBag in ipairs({ BAG_BANK, BAG_SUBSCRIBER_BANK }) do
        if bankBag then
            local _, count = FindItemSlots(bankBag, function(bagId, slotIndex)
                return IsFilledSoulGem(bagId, slotIndex)
            end)
            bankTotal = bankTotal + count
        end
    end

    local allowed = (carryStacks + bankStacks) * stackSize
    return math.max(0, math.floor(((carried + bankTotal) - allowed) / stackSize) * stackSize)
end

local function SellFilledSoulGemExcess()
    local cfg = RagsToRiches.SV.stock and RagsToRiches.SV.stock.soulGems
    if not cfg or cfg.sellExcess == false then return 0, 0 end
    local stackSize = math.max(1, tonumber(cfg.stackSize) or 200)
    local remaining = GetFilledSoulGemExcessForSale()
    local soldStacks, soldItems = 0, 0

    if remaining < stackSize then return 0, 0 end

    for slotIndex = GetBagSize(BAG_BACKPACK) - 1, 0, -1 do
        if remaining < stackSize then break end
        local _, stack = GetItemInfo(BAG_BACKPACK, slotIndex)
        if stack == stackSize and IsFilledSoulGem(BAG_BACKPACK, slotIndex) and not IsItemStolen(BAG_BACKPACK, slotIndex) and not IsItemPlayerLocked(BAG_BACKPACK, slotIndex) and not IsInventoryReviewItem(BAG_BACKPACK, slotIndex) then
            local sellPrice = GetItemSellValueWithBonuses and GetItemSellValueWithBonuses(BAG_BACKPACK, slotIndex)
                or GetItemSellValue(BAG_BACKPACK, slotIndex)
            if (tonumber(sellPrice) or 0) > 0 then
                RequestItemSale(BAG_BACKPACK, slotIndex, stackSize, "merchant")
                soldStacks = soldStacks + 1
                soldItems = soldItems + stackSize
                remaining = remaining - stackSize
            end
        end
    end
    return soldStacks, soldItems
end

-- Only review-worthy intentions are normal output; routine junk stays diagnostic.
local function NotifyItemIntention(bag, slot, action, reason)
    local link = GetItemLink(bag, slot)
    local itemType = GetItemType(bag, slot)
    local script = IsScribingScriptItem(bag, slot, link, itemType)
    local quality = tonumber(GetItemFunctionalQuality(bag, slot)) or 0
    local important = script or IsSetEquipment(link)
        or (itemType == ITEMTYPE_RECIPE and quality >= (ITEM_FUNCTIONAL_QUALITY_ARCANE or 3))
    local outcome = action
    if action == "marked as junk for merchant sale" or action == "marked as junk" then outcome = "marked as junk"
    elseif action == "reserved for deconstruction" then outcome = "marked for decon"
    elseif action == "kept" and reason and reason:find("trait unknown to this character", 1, true) then outcome = "kept for research" end
    if important then chat(string.format("%s - %s.", link, outcome)) end
    debugChat(string.format("%s: %s (%s).", link, outcome, reason or "configured rule"))
end

local function ReportBindingOutcome(bagId, slotIndex, action, reason)
    local id = Id64ToString(GetItemUniqueId(bagId, slotIndex))
    if bindingAttempts[id] ~= true or GetUncollectedStatus(bagId, slotIndex) ~= false or reason == "binding requested; collection not confirmed" then return false end
    bindingAttempts[id] = "confirmed"
    bindingOutcomeReasons[id] = reason
    bindingFailures[id] = nil
    local prefix = IsItemBound and IsItemBound(bagId, slotIndex) and "Bound" or "Collected"
    local destination
    if action == "Sell" then
        destination = IsItemJunk(bagId, slotIndex) and RagsToRiches.SV.merchant.enabled and "marked as junk" or "kept for sale"
    elseif action == "Deconstruct" then
        destination = "marked for decon"
    elseif reason and reason:find("trait unknown to this character", 1, true) then
        destination = "kept for research"
    else
        destination = "kept"
    end
    chat(string.format("%s - %s - %s.", GetItemLink(bagId, slotIndex), prefix, destination))
    debugChat(string.format("%s: %s (%s).", GetItemLink(bagId, slotIndex), destination, reason or "configured rule"))
    return true
end

local function ApplyInventoryDecision(bagId, slotIndex, allowBind)
    local action, reason = GetItemDecision(bagId, slotIndex, allowBind)
    local id = Id64ToString(GetItemUniqueId(bagId, slotIndex))
    local rules = RagsToRiches.SV.itemRules
    rules.saleMarks = rules.saleMarks or {}
    local managedJunk = rules.saleMarks
    local shouldMark = action == "Sell" and RagsToRiches.SV.merchant.enabled and not IsItemStolen(bagId, slotIndex)
    local marked = false
    if shouldMark and CanItemBeMarkedAsJunk(bagId, slotIndex) and not IsItemJunk(bagId, slotIndex) then
        managedJunk[id] = true
        SetItemIsJunk(bagId, slotIndex, true)
        marked = IsItemJunk(bagId, slotIndex) == true
    elseif not shouldMark and managedJunk[id] then
        managedJunk[id] = nil
        if IsItemJunk(bagId, slotIndex) and CanItemBeMarkedAsJunk(bagId, slotIndex) then SetItemIsJunk(bagId, slotIndex, false) end
    end
    local reported = ReportBindingOutcome(bagId, slotIndex, action, reason)
    if marked and not reported then NotifyItemIntention(bagId, slotIndex, "marked as junk for merchant sale", reason) end
    return marked
end

local function ClassifyMerchantItems()
    local marked = 0
    for slotIndex = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local _, stack = GetItemInfo(BAG_BACKPACK, slotIndex)
        if stack and stack > 0 and not IsItemStolen(BAG_BACKPACK, slotIndex) then
            if ApplyInventoryDecision(BAG_BACKPACK, slotIndex, true) then marked = marked + 1 end
        end
    end
    return marked
end

RefreshBoundItem = function(bagId, slotIndex)
    local _, count = GetItemInfo(bagId, slotIndex)
    if not count or count <= 0 then return end
    ApplyInventoryDecision(bagId, slotIndex, false)
    local id = Id64ToString(GetItemUniqueId(bagId, slotIndex))
    if bindingAttempts[id] == "confirmed" and not bindingResumed[id] then
        bindingResumed[id] = true
        if ResumeItemProcessing then ResumeItemProcessing() end
    end
end

local policyRefreshPending = false
local function RefreshItemPolicies()
    if policyRefreshPending then return end
    policyRefreshPending = true
    zo_callLater(function()
        policyRefreshPending = false
        if RagsToRiches.SV.enabled then ClassifyMerchantItems() end
    end, 200)
end

-- Gamepad deliberately omits ESO's native junk actions. Restore unmarking
-- in the backpack without altering native locking or other menu actions.
local researchIconHookInstalled = false
local function PreserveResearchStatusIcon(control, data)
    if not RagsToRiches or not RagsToRiches.SV or not RagsToRiches.SV.enabled then return end
    local indicator = control and control.statusIndicator
    if not indicator or not data then return end
    local bagId, slotIndex = data.bagId or data.bag, data.slotIndex or data.index
    if type(bagId) ~= "number" or type(slotIndex) ~= "number" or not GetItemTraitInformation then return end
    local ok, information = pcall(GetItemTraitInformation, bagId, slotIndex)
    if not ok or information ~= ITEM_TRAIT_INFORMATION_CAN_BE_RESEARCHED then return end
    local texture = ZO_GetPlatformTraitInformationIcon(information)
    if data.overrideStatusIndicatorIcons then
        for _, icon in ipairs(data.overrideStatusIndicatorIcons) do
            if icon.iconTexture == texture then return end
        end
    elseif data.traitInformation == information and not data.ignoreTraitInformation then
        return -- Native setup already added this icon.
    end
    -- Append to native equipped/selection/lock/Armory markers; never replace them
    -- or change the inventory's shared trait information / item research state.
    indicator:AddIcon(texture, nil, GetString("SI_ITEMTRAITINFORMATION", information))
    indicator:Show()
end

local function InstallResearchStatusIcons()
    if researchIconHookInstalled or not SecurePostHook or not ZO_SharedGamepadEntry_OnSetup then return end
    SecurePostHook(_G, "ZO_SharedGamepadEntry_OnSetup", PreserveResearchStatusIcon)
    researchIconHookInstalled = true
end

local inventoryReviewHookInstalled = false
local function InstallInventoryReviewActions()
    local scene = GAMEPAD_INVENTORY_ROOT_SCENE
    if inventoryReviewHookInstalled or not scene or not ZO_InventorySlot_DiscoverSlotActionsFromActionList or not SecurePostHook or not ZO_CreateStringId then return end
    ZO_CreateStringId("SI_RTR_KEEP_ITEM", "Keep Item (Undo RTR)")
    ZO_CreateStringId("SI_RTR_RESUME_ITEM", "Use RTR Rules")
    -- Post-hook only: native equip/use callbacks retain their trusted origin.
    SecurePostHook(_G, "ZO_InventorySlot_DiscoverSlotActionsFromActionList", function(inventorySlot, slotActions)
        if not RagsToRiches.SV.enabled or not scene:IsShowing() then return end
        local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(inventorySlot)
        if bagId ~= BAG_BACKPACK or slotIndex == nil or IsItemPlayerLocked(bagId, slotIndex) then return end
        local _, count = GetItemInfo(bagId, slotIndex)
        if not count or count <= 0 then return end
        local itemId = Id64ToString(GetItemUniqueId(bagId, slotIndex))
        local kept = IsInventoryReviewItem(bagId, slotIndex)
        slotActions:AddSlotAction(kept and SI_RTR_RESUME_ITEM or SI_RTR_KEEP_ITEM, function()
            if not RagsToRiches.SV.enabled or itemId ~= Id64ToString(GetItemUniqueId(bagId, slotIndex)) then return end
            local rules = RagsToRiches.SV.itemRules
            if kept then
                inventoryReviewItems[itemId] = nil
                rules.keptItems[itemId] = nil
                chat(GetItemLink(bagId, slotIndex) .. " - using RTR rules.")
                RefreshItemPolicies()
            else
                inventoryReviewItems[itemId] = true
                rules.keptItems[itemId] = true
                if rules.saleMarks then rules.saleMarks[itemId] = nil end
                if IsItemJunk(bagId, slotIndex) and CanItemBeMarkedAsJunk(bagId, slotIndex) then SetItemIsJunk(bagId, slotIndex, false) end
                local panels = {
                    SMITHING_GAMEPAD and SMITHING_GAMEPAD.deconstructionPanel or false,
                    UNIVERSAL_DECONSTRUCTION_GAMEPAD and UNIVERSAL_DECONSTRUCTION_GAMEPAD.deconstructionPanel or false,
                }
                for _, panel in ipairs(panels) do
                    if panel and panel.extractionSlot and panel.RemoveItemFromCraft and panel.extractionSlot:ContainsBagAndSlot(bagId, slotIndex) then
                        panel:RemoveItemFromCraft(bagId, slotIndex)
                    end
                end
                chat(GetItemLink(bagId, slotIndex) .. " - kept.")
            end
        end, "secondary")
    end)
    inventoryReviewHookInstalled = true
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState ~= SCENE_HIDDEN then return end
        if RagsToRiches.SV.enabled and RagsToRiches.SV.merchant.enabled then ClassifyMerchantItems() end
    end)
end

local function CountSellableJunk()
    local count, value = 0, 0
    if not SHARED_INVENTORY or not SHARED_INVENTORY.GenerateFullSlotData then
        return count, value
    end

    local inventoryData = SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_BACKPACK)
    for _, data in pairs(inventoryData or {}) do
        local stolen = data.stolen
        if stolen == nil and data.slotIndex ~= nil then
            stolen = IsItemStolen(BAG_BACKPACK, data.slotIndex)
        end
        if not stolen and data.isJunk == true then
            local stack = tonumber(data.stackCount) or 1
            local price = tonumber(data.sellPrice) or 0
            if price > 0 then
                count = count + stack
                value = value + (price * stack)
            end
        end
    end
    return count, value
end

local function ProcessMerchant()
    if merchantBusy or not RagsToRiches.SV.enabled or not RagsToRiches.SV.merchant.enabled then return end
    merchantBusy = true
    zo_callLater(function()
        if not merchantSessionOpen or not RagsToRiches.SV.enabled or not RagsToRiches.SV.merchant.enabled then merchantBusy = false return end
        local soldStacks, soldItems = SellFilledSoulGemExcess()
        if soldItems > 0 then
            debugChat(string.format("Sold %d excess filled soul gems in %d full stack%s.", soldItems, soldStacks, soldStacks == 1 and "" or "s"))
        end
        for slotIndex = GetBagSize(BAG_BACKPACK) - 1, 0, -1 do
            local _, stack = GetItemInfo(BAG_BACKPACK, slotIndex)
            if stack and stack > 0 and not IsItemStolen(BAG_BACKPACK, slotIndex) then
                local sell, reason = IsSafeMerchantItem(BAG_BACKPACK, slotIndex, true)
                local sellPrice = GetItemSellValueWithBonuses and GetItemSellValueWithBonuses(BAG_BACKPACK, slotIndex)
                    or GetItemSellValue(BAG_BACKPACK, slotIndex)
                if sell and (tonumber(sellPrice) or 0) > 0 then
                    RequestItemSale(BAG_BACKPACK, slotIndex, stack, "merchant")
                    soldStacks = soldStacks + 1
                    soldItems = soldItems + stack
                    debugChat(string.format("Sold %s x%d (%s).", GetItemLink(BAG_BACKPACK, slotIndex), stack, reason))
                end
            end
        end
        debugChat(string.format("Merchant workflow sent %d stack%s / %d item%s for sale.", soldStacks, soldStacks == 1 and "" or "s", soldItems, soldItems == 1 and "" or "s"))
        merchantBusy = false
    end, 350)
end

local function GetFenceRemaining()
    local sellTotal, sellUsed = GetFenceSellTransactionInfo()
    local launderTotal, launderUsed = GetFenceLaunderTransactionInfo()
    return math.max(0, sellTotal - sellUsed), math.max(0, launderTotal - launderUsed)
end

local function IsStolenContainer(bagId, slotIndex)
    if not IsItemStolen(bagId, slotIndex) then return false end
    return GetItemType(bagId, slotIndex) == ITEMTYPE_CONTAINER
end

local function IsUtilityItemForLaundering(bagId, slotIndex)
    local itemType = GetItemType(bagId, slotIndex)
    local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT)
    local specializedType = GetItemSpecializedType and GetItemSpecializedType(bagId, slotIndex)
        or (GetItemLinkSpecializedItemType and GetItemLinkSpecializedItemType(itemLink))

    -- Useful stolen supplies should be cleaned and kept, never dumped at a fence.
    -- Lockpicks are deliberately excluded: the dedicated lockpick economy rule
    -- always sends eligible stolen lockpicks to the fence sale path.
    if MatchesDefinedConstant(itemType,
        ITEMTYPE_TOOL,
        ITEMTYPE_SOUL_GEM,
        ITEMTYPE_REPAIR_KIT,
        ITEMTYPE_GROUP_REPAIR_KIT
    ) then
        return true
    end

    return MatchesDefinedConstant(specializedType,
        SPECIALIZED_ITEMTYPE_TOOL,
        SPECIALIZED_ITEMTYPE_REPAIR_KIT_GROUP,
        SPECIALIZED_ITEMTYPE_REPAIR_KIT_CROWN,
        SPECIALIZED_ITEMTYPE_GROUP_REPAIR_KIT
    )
end

local function IsPurpleOrGoldFurnishing(bagId, slotIndex)
    local itemType = GetItemType(bagId, slotIndex)
    local link = GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT)
    local specializedType = GetItemSpecializedType and GetItemSpecializedType(bagId, slotIndex)
        or (GetItemLinkSpecializedItemType and GetItemLinkSpecializedItemType(link))
    local quality = tonumber(GetItemFunctionalQuality(bagId, slotIndex)) or 0
    local purpleQuality = tonumber(ITEM_FUNCTIONAL_QUALITY_ARTIFACT)
        or tonumber(ITEM_QUALITY_ARTIFACT) or 4

    if quality < purpleQuality then return false end

    -- Purple/gold furnishing plans and placed-furnishing inventory items are
    -- always preserved by laundering. This applies even when the plan is
    -- already known so it can still be sold to another player afterwards.
    if itemType == ITEMTYPE_RECIPE and IsFurnishingPlan(link, specializedType) then
        return true
    end
    return MatchesDefinedConstant(itemType, ITEMTYPE_FURNISHING)
end


local function GetFenceSelectionKey(bagId, slotIndex)
    if GetItemUniqueId and Id64ToString then
        local itemId = GetItemUniqueId(bagId, slotIndex)
        if itemId then
            local key = Id64ToString(itemId)
            if key and key ~= "0" then return key end
        end
    end
    return string.format("%s:%s:%s", tostring(bagId), tostring(slotIndex), GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT) or "")
end

local QUESTS_WITH_STOLEN_TURNINS = {
    ["the covetous countess"] = true,
    ["a matter of leisure"] = true,
    ["a matter of respect"] = true,
    ["a matter of tributes"] = true,
    ["glitter and gleam"] = true,
}

local function IsKnownStolenTurninQuest(questName)
    if type(questName) ~= "string" then return false end
    local normalized = zo_strlower(questName:gsub("%^.*", ""))
    return QUESTS_WITH_STOLEN_TURNINS[normalized] == true
end

local function IsNeededByJournalQuest(bagId, slotIndex)
    if not RagsToRiches.SV.fence.launderQuestItems then return false, nil end
    if not GetNumJournalQuests or not GetJournalQuestName
        or not GetJournalQuestNumSteps or not GetJournalQuestNumConditions
        or not GetJournalQuestConditionInfo
        or not DoesItemFulfillJournalQuestCondition then
        return false, nil
    end

    for questIndex = 1, GetNumJournalQuests() do
        local questName = GetJournalQuestName(questIndex)
        local knownQuest = IsKnownStolenTurninQuest(questName)
        local stepCount = GetJournalQuestNumSteps(questIndex) or 0

        for stepIndex = 1, stepCount do
            local conditionCount = GetJournalQuestNumConditions(questIndex, stepIndex) or 0
            for conditionIndex = 1, conditionCount do
                local _, _, _, _, isComplete, _, _, conditionType =
                    GetJournalQuestConditionInfo(questIndex, stepIndex, conditionIndex, false)
                local launderCondition = QUEST_CONDITION_TYPE_SELL_LAUNDER_ITEM ~= nil
                    and conditionType == QUEST_CONDITION_TYPE_SELL_LAUNDER_ITEM

                if not isComplete and (knownQuest or launderCondition) then
                    local ok, fulfils = pcall(
                        DoesItemFulfillJournalQuestCondition,
                        bagId,
                        slotIndex,
                        questIndex,
                        stepIndex,
                        conditionIndex
                    )
                    if ok and fulfils == true then return true, questName end
                end
            end
        end
    end
    return false, nil
end

local function GetFenceRecommendedAction(bagId, slotIndex)
    local _, stack = GetItemInfo(bagId, slotIndex)
    if not stack or stack <= 0 then return nil, "empty" end
    if not IsItemStolen(bagId, slotIndex) then return nil, "not stolen" end
    if IsItemPlayerLocked(bagId, slotIndex) then return nil, "locked" end
    if IsStolenContainer(bagId, slotIndex) then return nil, "container" end
    local decision, decisionReason = GetPriorityDecision(bagId, slotIndex, false, true)
    if decisionReason == "uncollected: launder before binding" or decisionReason == "uncollected: awaiting auto-bind" then
        return "launder", "prepare uncollected piece for auto-bind"
    end
    if not decision and IsPurpleOrGoldFurnishing(bagId, slotIndex) then return "launder", "purple/gold furnishing" end
    local itemType = GetItemType(bagId, slotIndex)
    if not decision and (GetEquipmentCategory(bagId, slotIndex, itemType) or itemType == ITEMTYPE_RECIPE or IsMotifOrStyle(bagId, slotIndex, itemType)) then
        decision, decisionReason = GetItemDecision(bagId, slotIndex, false, true)
    end
    if decision == "Keep" then return nil, decisionReason end
    if decision == "Sell" then return "sell", decisionReason end
    if decision == "Deconstruct" then return "launder", "reserved for deconstruction after laundering" end

    -- Quest demand wins over the ordinary tradeable/non-tradeable fence rules.
    -- Every journal entry is scanned, not only the currently tracked quest.
    local neededForQuest, questName = IsNeededByJournalQuest(bagId, slotIndex)
    if neededForQuest then
        return "launder", "needed by quest: " .. tostring(questName or "journal quest")
    end

    -- Lockpicks have their own economy rule and must be decided before the
    -- generic tradeable-item laundering rule. Keep disables all handling; Sell
    -- and Notify always sell stolen lockpicks rather than laundering them.
    if GetItemType(bagId, slotIndex) == ITEMTYPE_LOCKPICK then
        local lockAction = GetLockpickAction()
        if lockAction == "Sell" or lockAction == "Notify" then
            return "sell", "stolen lockpick economy"
        end
        return nil, "lockpicks set to keep"
    end

    local utilityItem = IsUtilityItemForLaundering(bagId, slotIndex)
    local protectedFurnishing = IsPurpleOrGoldFurnishing(bagId, slotIndex)
    if utilityItem or protectedFurnishing then
        return "launder", utilityItem and "utility item" or "purple/gold furnishing"
    end

    local tradeable = IsItemSellableOnTradingHouse(bagId, slotIndex)
    if tradeable and RagsToRiches.SV.fence.launderTradeable then
        return "launder", "tradeable stolen item"
    end
    if not tradeable and RagsToRiches.SV.fence.sellNonTradeable then
        return "sell", "non-tradeable stolen item"
    end
    return nil, "no fence rule"
end

local function ClearFencePreviewSelections()
    -- Fence preview is selected-by-default. We only persist explicit exclusions
    -- made by the player during the current fence visit. This avoids racing the
    -- gamepad fence list build: any recommended row is selected as soon as ESO
    -- renders it, even if the EVENT_OPEN_FENCE callback fired before the list
    -- finished refreshing.
    fencePreviewSelections.sell = {}
    fencePreviewSelections.launder = {}
    fencePreviewDeselections.sell = {}
    fencePreviewDeselections.launder = {}
end

local function IsFencePreviewSelected(action, bagId, slotIndex)
    if not (RagsToRiches and RagsToRiches.SV and RagsToRiches.SV.fence.previewOnly) then return false end
    local recommendedAction = GetFenceRecommendedAction(bagId, slotIndex)
    if recommendedAction ~= action then return false end
    local key = GetFenceSelectionKey(bagId, slotIndex)
    return not (fencePreviewDeselections[action] and fencePreviewDeselections[action][key] == true)
end

local function GetFencePreviewSelectionCount(action)
    local count = 0
    for slotIndex = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if IsFencePreviewSelected(action, BAG_BACKPACK, slotIndex) then
            count = count + 1
        end
    end
    return count
end

local function BuildFencePreviewSelections()
    ClearFencePreviewSelections()
    -- No one-shot population is required. Recommended items are implicitly
    -- selected unless the player explicitly deselects them. Count them here
    -- only for the startup summary.
    local sellCount, launderCount = 0, 0
    for slotIndex = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local action = GetFenceRecommendedAction(BAG_BACKPACK, slotIndex)
        if action == "sell" then
            sellCount = sellCount + 1
        elseif action == "launder" then
            launderCount = launderCount + 1
        end
    end
    return sellCount, launderCount
end

local function RefreshFencePreviewUI()
    if FENCE_SELL_GAMEPAD and FENCE_SELL_GAMEPAD.Refresh then FENCE_SELL_GAMEPAD:Refresh() end
    if FENCE_LAUNDER_GAMEPAD and FENCE_LAUNDER_GAMEPAD.Refresh then FENCE_LAUNDER_GAMEPAD:Refresh() end
end

local function ToggleFencePreviewSelection(component, action)
    if not component or not component.list then return end
    local data = component.list:GetTargetData()
    if not data then return end
    local bagId, slotIndex = data.bagId, data.slotIndex
    if ZO_Inventory_GetBagAndIndex then bagId, slotIndex = ZO_Inventory_GetBagAndIndex(data) end
    if bagId == nil or slotIndex == nil then return end

    local recommendedAction = GetFenceRecommendedAction(bagId, slotIndex)
    if recommendedAction ~= action then
        local warning
        if recommendedAction == "sell" and action == "launder" then
            warning = "This item is recommended for selling and cannot be selected for laundering."
        elseif recommendedAction == "launder" and action == "sell" then
            warning = "This item is recommended for laundering and cannot be selected for sale."
        else
            warning = "This item is not recommended for this fence action."
        end
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.NEGATIVE_CLICK, warning)
        return
    end

    local key = GetFenceSelectionKey(bagId, slotIndex)
    if IsFencePreviewSelected(action, bagId, slotIndex) then
        fencePreviewDeselections[action][key] = true
    else
        fencePreviewDeselections[action][key] = nil
    end
    component:Refresh()
    KEYBIND_STRIP:UpdateKeybindButtonGroup(component.keybindStripDescriptor)
end

local function ProcessFencePreviewSelections(action)
    if not RagsToRiches.SV.enabled or not RagsToRiches.SV.fence.enabled or not RagsToRiches.SV.fence.previewOnly then return end
    local sellRemaining, launderRemaining = GetFenceRemaining()
    local remaining = action == "sell" and sellRemaining or launderRemaining
    local processed = 0

    for slotIndex = GetBagSize(BAG_BACKPACK) - 1, 0, -1 do
        if remaining <= 0 then break end
        local _, stack = GetItemInfo(BAG_BACKPACK, slotIndex)
        if stack and stack > 0 then
            local key = GetFenceSelectionKey(BAG_BACKPACK, slotIndex)
            if IsFencePreviewSelected(action, BAG_BACKPACK, slotIndex) then
                local recommendedAction = GetFenceRecommendedAction(BAG_BACKPACK, slotIndex)
                if recommendedAction == action then
                    local quantity = math.min(stack, remaining)
                    if action == "sell" then RequestItemSale(BAG_BACKPACK, slotIndex, quantity, "fence") else RequestItemLaunder(BAG_BACKPACK, slotIndex, quantity) end
                    processed = processed + quantity
                    remaining = remaining - quantity
                end
                -- The inventory mutation removes or changes this row anyway;
                -- clear any stale exclusion keyed to the old stack identity.
                fencePreviewDeselections[action][key] = nil
            end
        end
    end

    debugChat(string.format("Fence preview confirmed: %s %d selected item%s.", action == "sell" and "sold" or "laundered", processed, processed == 1 and "" or "s"))
    zo_callLater(RefreshFencePreviewUI, 250)
end

local function UpdateFencePreviewSelectionVisual(component, control, data, action)
    if not component or not control or not data then return end

    local bagId, slotIndex = data.bagId, data.slotIndex
    if ZO_Inventory_GetBagAndIndex then bagId, slotIndex = ZO_Inventory_GetBagAndIndex(data) end
    local selectedForPreview = RagsToRiches and RagsToRiches.SV and RagsToRiches.SV.fence.previewOnly
        and bagId ~= nil and slotIndex ~= nil and IsFencePreviewSelected(action, bagId, slotIndex)

    -- The fence list recycles row controls while scrolling, so use ESO's own
    -- Price currency control as the selection marker instead of injecting a
    -- separate texture/label that can be clipped by the row template.
    -- Native SetupEntry has already restored the normal white currency icon on
    -- every rebuild. For a selected recommendation, render the same currency
    -- again with iconInheritColor enabled; the gold amount colour then also
    -- colours the coin icon. Deselected rows remain in ESO's normal styling.
    if selectedForPreview then
        local priceControl = control:GetNamedChild("Price")
        if priceControl and priceControl.currencyArgs and priceControl.currencyArgs[1] then
            local currencyData = priceControl.currencyArgs[1]
            if currencyData.isUsed and currencyData.type and currencyData.amount ~= nil then
                ZO_CurrencyControl_SetSimpleCurrency(
                    priceControl,
                    currencyData.type,
                    currencyData.amount,
                    component:GetCurrencyOptions(),
                    CURRENCY_SHOW_ALL,
                    currencyData.notEnough,
                    { iconInheritColor = true }
                )
            end
        end
    end
end

local function AddFencePreviewKeybinds(component, action)
    if not component or component.rtrFencePreviewInstalled then return end
    component.rtrFencePreviewInstalled = true

    ZO_PostHook(component, "SetupEntry", function(_, control, data)
        UpdateFencePreviewSelectionVisual(component, control, data, action)
    end)

    -- ESO's fence keybind strip does not automatically re-evaluate addon keybind
    -- names when the highlighted row changes. Refresh it here so Triangle always
    -- reflects the selection flag on the item currently under the cursor.
    ZO_PostHook(component, "OnSelectedItemChanged", function()
        if RagsToRiches.SV.fence.previewOnly == true and not component.confirmationMode then
            KEYBIND_STRIP:UpdateKeybindButtonGroup(component.keybindStripDescriptor)
        end
    end)

    table.insert(component.keybindStripDescriptor, {
        keybind = "UI_SHORTCUT_TERTIARY",
        name = function()
            local data = component.list and component.list:GetTargetData()
            if not data then return "Select Item" end
            local bagId, slotIndex = data.bagId, data.slotIndex
            if ZO_Inventory_GetBagAndIndex then bagId, slotIndex = ZO_Inventory_GetBagAndIndex(data) end
            if bagId ~= nil and slotIndex ~= nil and IsFencePreviewSelected(action, bagId, slotIndex) then
                return "Deselect Item"
            end
            return "Select Item"
        end,
        callback = function() ToggleFencePreviewSelection(component, action) end,
        visible = function() return RagsToRiches.SV.fence.previewOnly == true and not component.confirmationMode end,
    })

    table.insert(component.keybindStripDescriptor, {
        keybind = "UI_SHORTCUT_SECONDARY",
        name = function()
            local count = GetFencePreviewSelectionCount(action)
            if action == "sell" then
                return string.format("Sell Selected (%d)", count)
            end
            return string.format("Launder Selected (%d)", count)
        end,
        callback = function() ProcessFencePreviewSelections(action) end,
        enabled = function() return GetFencePreviewSelectionCount(action) > 0 end,
        visible = function() return RagsToRiches.SV.fence.previewOnly == true and not component.confirmationMode end,
    })
end

local function InstallFencePreviewHooks()
    if fencePreviewHooksInstalled then return end
    if not (FENCE_SELL_GAMEPAD and FENCE_LAUNDER_GAMEPAD) then
        zo_callLater(InstallFencePreviewHooks, 1000)
        return
    end
    fencePreviewHooksInstalled = true
    AddFencePreviewKeybinds(FENCE_SELL_GAMEPAD, "sell")
    AddFencePreviewKeybinds(FENCE_LAUNDER_GAMEPAD, "launder")
end

local function ProcessFenceItems()
    if not RagsToRiches.SV.enabled or not RagsToRiches.SV.fence.enabled then fenceBusy = false return end
    local sellRemaining, launderRemaining = GetFenceRemaining()
    local sold, laundered = 0, 0
    for slotIndex = GetBagSize(BAG_BACKPACK) - 1, 0, -1 do
        local _, stack = GetItemInfo(BAG_BACKPACK, slotIndex)
        if stack and stack > 0 then
            local action, reason = GetFenceRecommendedAction(BAG_BACKPACK, slotIndex)
            if action == "launder" and launderRemaining > 0 then
                local quantity = math.min(stack, launderRemaining)
                RequestItemLaunder(BAG_BACKPACK, slotIndex, quantity)
                launderRemaining = launderRemaining - quantity
                laundered = laundered + quantity
                debugChat(string.format("Laundered %s x%d (%s).", GetItemLink(BAG_BACKPACK, slotIndex), quantity, reason or "fence rule"))
            elseif action == "sell" and sellRemaining > 0 then
                local quantity = math.min(stack, sellRemaining)
                RequestItemSale(BAG_BACKPACK, slotIndex, quantity, "fence")
                sellRemaining = sellRemaining - quantity
                sold = sold + quantity
                debugChat(string.format("Fence-sold %s x%d (%s).", GetItemLink(BAG_BACKPACK, slotIndex), quantity, reason or "fence rule"))
            end
        end
    end
    debugChat(string.format("Fence workflow: sold %d, laundered %d.", sold, laundered))
    fenceBusy = false
end

local function ArmContainerAutoLoot()
    containerLootPending = true
    -- Safety timeout: only loot a window opened immediately after an RTR-opened
    -- container. This prevents ordinary world/corpse/chest loot from being
    -- auto-collected if no container loot window appears.
    zo_callLater(function() containerLootPending = false end, 1500)
end

local function OnContainerLootUpdated()
    if not containerLootPending then return end
    containerLootPending = false
    zo_callLater(function()
        if LootAll then
            LootAll()
            debugChat("Auto-looted contents from opened stolen container.")
        end
    end, 50)
end

local function OpenNextStolenContainer(opened)
    if not RagsToRiches.SV.fence.openStolenContainers then
        ProcessFenceItems()
        return
    end

    -- Opening containers can create new inventory slots and move slot indexes,
    -- so reopen the bag scan after every use instead of caching a list.
    for slotIndex = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local _, stack = GetItemInfo(BAG_BACKPACK, slotIndex)
        if stack and stack > 0 and IsStolenContainer(BAG_BACKPACK, slotIndex) and not IsItemPlayerLocked(BAG_BACKPACK, slotIndex) then
            if GetBackpackFreeSlots() <= 0 then
                debugChat("Stopped opening stolen containers: backpack is full.")
                ProcessFenceItems()
                return
            end
            ArmContainerAutoLoot()
            CallSecureProtected("UseItem", BAG_BACKPACK, slotIndex)
            chat("Opened: " .. GetItemLink(BAG_BACKPACK, slotIndex))
            zo_callLater(function() OpenNextStolenContainer((opened or 0) + 1) end, 500)
            return
        end
    end

    if (opened or 0) > 0 then
        chat(string.format("Opened %d container%s.", opened, opened == 1 and "" or "s"))
    end
    zo_callLater(ProcessFenceItems, 350)
end

local function ProcessFence()
    if fenceBusy or not RagsToRiches.SV.enabled or not RagsToRiches.SV.fence.enabled then return end
    fenceBusy = true

    if RagsToRiches.SV.fence.previewOnly == true then
        zo_callLater(function()
            local sellCount, launderCount = BuildFencePreviewSelections()
            RefreshFencePreviewUI()
            if FENCE_SELL_GAMEPAD then KEYBIND_STRIP:UpdateKeybindButtonGroup(FENCE_SELL_GAMEPAD.keybindStripDescriptor) end
            if FENCE_LAUNDER_GAMEPAD then KEYBIND_STRIP:UpdateKeybindButtonGroup(FENCE_LAUNDER_GAMEPAD.keybindStripDescriptor) end
            debugChat(string.format("Fence preview: %d sale stack%s and %d laundering stack%s selected by default. Gold coin icons show selected recommendations. Deselect anything you want to keep, then use the bulk action on each fence tab.", sellCount, sellCount == 1 and "" or "s", launderCount, launderCount == 1 and "" or "s"))
            fenceBusy = false
        end, 350)
        return
    end

    zo_callLater(function() OpenNextStolenContainer(0) end, 350)
end

local function GetCraftingSkillRank(craftSkill)
    if not craftSkill or not GetCraftingSkillLineIndices or not GetSkillLineInfo then return nil end
    local skillType, skillLineIndex = GetCraftingSkillLineIndices(craftSkill)
    if not skillType or not skillLineIndex then return nil end
    local _, rank = GetSkillLineInfo(skillType, skillLineIndex)
    return tonumber(rank)
end

local function IsSafeDeconstructionItem(bagId, slotIndex, craftSkill)
    local action, reason = GetItemDecision(bagId, slotIndex, true)
    if action ~= "Deconstruct" then return false, reason end
    if not CanItemBeDeconstructed(bagId, slotIndex, craftSkill) then return false, "reserved for deconstruction; not available here" end
    return true, reason
end

local function GetActiveDeconstructionPanel(source)
    if source == "Universal" and UNIVERSAL_DECONSTRUCTION_GAMEPAD then return UNIVERSAL_DECONSTRUCTION_GAMEPAD.deconstructionPanel end
    if source == "Smithing" and SMITHING_GAMEPAD then return SMITHING_GAMEPAD.deconstructionPanel end
    if UNIVERSAL_DECONSTRUCTION_GAMEPAD and UNIVERSAL_DECONSTRUCTION_GAMEPAD_SCENE and UNIVERSAL_DECONSTRUCTION_GAMEPAD_SCENE:IsShowing() then
        return UNIVERSAL_DECONSTRUCTION_GAMEPAD.deconstructionPanel
    end
    if SMITHING_GAMEPAD and SMITHING_GAMEPAD.deconstructionPanel then return SMITHING_GAMEPAD.deconstructionPanel end
    return nil
end

local activeCraftSkill = nil
local atCraftingStation = false
local function ProcessDeconstruction(craftSkill, source)
    if craftBusy or not RagsToRiches.SV.enabled or not RagsToRiches.SV.deconstruct.enabled then return end
    craftBusy = true
    zo_callLater(function()
        if not atCraftingStation or not RagsToRiches.SV.enabled or not RagsToRiches.SV.deconstruct.enabled then craftBusy = false return end
        local rejected = {}

        if RagsToRiches.SV.deconstruct.previewOnly then
            if deconstructionPreviewPrepared then craftBusy = false return end
            local panel = GetActiveDeconstructionPanel(source)
            if not panel or not panel.extractionSlot or not panel.AddItemToCraft then
                if RagsToRiches.SV.debug then debugChat("Deconstruction preview: native selection panel not ready; will retry on the next panel refresh.") end
                craftBusy = false
                return
            end

            local added = 0
            for slotIndex = 0, GetBagSize(BAG_BACKPACK) - 1 do
                if panel.extractionSlot:GetNumItems() >= MAX_ITEM_SLOTS_PER_DECONSTRUCTION then break end
                local _, stack = GetItemInfo(BAG_BACKPACK, slotIndex)
                if stack and stack > 0 then
                    local safe, reason = IsSafeDeconstructionItem(BAG_BACKPACK, slotIndex, craftSkill)
                    if safe then
                        if not panel.extractionSlot:ContainsBagAndSlot(BAG_BACKPACK, slotIndex) then
                            panel:AddItemToCraft(BAG_BACKPACK, slotIndex)
                            if panel.extractionSlot:ContainsBagAndSlot(BAG_BACKPACK, slotIndex) then
                                added = added + 1
                                debugChat(string.format("Selected %s for deconstruction preview (%s).", GetItemLink(BAG_BACKPACK, slotIndex), reason or "safe equipment"))
                            else
                                rejected["native selection rejected"] = (rejected["native selection rejected"] or 0) + 1
                            end
                        end
                    else
                        reason = reason or "not eligible"
                        rejected[reason] = (rejected[reason] or 0) + 1
                    end
                end
            end

            deconstructionPreviewPrepared = true
            if added > 0 then
                debugChat(string.format("Deconstruction preview: pre-selected %d safe item%s. Review or deselect items, then use ESO's normal hold-Square confirmation.", added, added == 1 and "" or "s"))
            elseif RagsToRiches.SV.debug then
                debugChat("Deconstruction preview: no additional safe equipment found to pre-select.")
            end
        else
            PrepareDeconstructMessage()
            local queued = 0
            for slotIndex = 0, GetBagSize(BAG_BACKPACK) - 1 do
                if queued >= MAX_ITEM_SLOTS_PER_DECONSTRUCTION then break end
                local _, stack = GetItemInfo(BAG_BACKPACK, slotIndex)
                if stack and stack > 0 then
                    local safe, reason = IsSafeDeconstructionItem(BAG_BACKPACK, slotIndex, craftSkill)
                    if safe then
                        if AddItemToDeconstructMessage(BAG_BACKPACK, slotIndex, 1) then
                            queued = queued + 1
                            debugChat(string.format("Queued %s for deconstruction (%s).", GetItemLink(BAG_BACKPACK, slotIndex), reason or "safe equipment"))
                        else
                            rejected["queue rejected"] = (rejected["queue rejected"] or 0) + 1
                        end
                    else
                        reason = reason or "not eligible"
                        rejected[reason] = (rejected[reason] or 0) + 1
                    end
                end
            end
            if queued > 0 then
                pendingDeconstruction = queued
                SendDeconstructMessage()
                debugChat(string.format("Sent %d safe equipment item%s for deconstruction.", queued, queued == 1 and "" or "s"))
            elseif RagsToRiches.SV.debug then
                debugChat("No safe equipment found for deconstruction.")
            end
        end

        if RagsToRiches.SV.debug then
            local parts = {}
            for reason, count in pairs(rejected) do table.insert(parts, string.format("%s=%d", reason, count)) end
            table.sort(parts)
            if #parts > 0 then debugChat("Deconstruction rejected: " .. table.concat(parts, ", ")) end
        end
        craftBusy = false
    end, 500)
end

local deconstructionHooksInstalled = false

local function TryOpenStolenContainerFromInventory(slotIndex)
    if stolenContainerBusy then return end
    if not RagsToRiches or not RagsToRiches.SV or not RagsToRiches.SV.enabled then return end
    if not RagsToRiches.SV.fence or not RagsToRiches.SV.fence.openStolenContainers then return end
    if RagsToRiches.SV.fence.previewOnly == true then return end

    local _, stack = GetItemInfo(BAG_BACKPACK, slotIndex)
    if not stack or stack <= 0 or not IsStolenContainer(BAG_BACKPACK, slotIndex) then return end
    if IsItemPlayerLocked(BAG_BACKPACK, slotIndex) or GetBackpackFreeSlots() <= 0 then return end
    stolenContainerBusy = true
    zo_callLater(function()
        local _, currentStack = GetItemInfo(BAG_BACKPACK, slotIndex)
        if currentStack and currentStack > 0 and IsStolenContainer(BAG_BACKPACK, slotIndex) and not IsItemPlayerLocked(BAG_BACKPACK, slotIndex) then
            ArmContainerAutoLoot()
            CallSecureProtected("UseItem", BAG_BACKPACK, slotIndex)
            chat("Opened: " .. GetItemLink(BAG_BACKPACK, slotIndex))
        end
        zo_callLater(function() stolenContainerBusy = false end, 500)
    end, 250)
end

local lootIntentions = {}
local function OnInventorySlotUpdate(_, bagId, slotIndex)
    if bagId ~= BAG_BACKPACK then return end
    zo_callLater(CheckBackpackSpace, 100)
    TryOpenStolenContainerFromInventory(slotIndex)
    if not RagsToRiches or not RagsToRiches.SV or not RagsToRiches.SV.enabled then return end
    local expectedId = Id64ToString(GetItemUniqueId(bagId, slotIndex))
    zo_callLater(function()
        if not RagsToRiches.SV.enabled or Id64ToString(GetItemUniqueId(bagId, slotIndex)) ~= expectedId then return end
        local _, stack = GetItemInfo(bagId, slotIndex)
        if not stack or stack <= 0 or IsItemStolen(bagId, slotIndex) then return end
        ApplyInventoryDecision(bagId, slotIndex, true)
        local action, reason = GetItemDecision(bagId, slotIndex, false)
        if lootIntentions[expectedId] ~= reason then
            lootIntentions[expectedId] = reason
            if action ~= "Sell" and bindingAttempts[expectedId] ~= true and not bindingFailures[expectedId] and bindingOutcomeReasons[expectedId] ~= reason then NotifyItemIntention(bagId, slotIndex, action == "Deconstruct" and "reserved for deconstruction" or "kept", reason) end
        end
    end, 100)
end

local function RequestPanelDeconstruction(source)
    activeDeconstructionSource = source
    if not atCraftingStation or craftBusy then return end
    if RagsToRiches.SV.debug then debugChat(source .. " deconstruction panel detected.") end
    zo_callLater(function()
        if atCraftingStation then ProcessDeconstruction(activeCraftSkill, source) end
    end, (GetLatency and GetLatency() or 0) + 150)
end

local function InstallDeconstructionHooks()
    if deconstructionHooksInstalled then return end
    deconstructionHooksInstalled = true

    if ZO_IsConsoleOrGameCoreUI and ZO_IsConsoleOrGameCoreUI() then
        if UNIVERSAL_DECONSTRUCTION_GAMEPAD and UNIVERSAL_DECONSTRUCTION_GAMEPAD.deconstructionPanel then
            ZO_PostHook(UNIVERSAL_DECONSTRUCTION_GAMEPAD.deconstructionPanel, "RefreshFilter", function()
                RequestPanelDeconstruction("Universal")
            end)
        end
        if SMITHING_GAMEPAD and SMITHING_GAMEPAD.deconstructionPanel then
            ZO_PostHook(SMITHING_GAMEPAD.deconstructionPanel, "RefreshTooltip", function()
                RequestPanelDeconstruction("Smithing")
            end)
        end
    else
        if UNIVERSAL_DECONSTRUCTION and UNIVERSAL_DECONSTRUCTION.deconstructionPanel then
            ZO_PostHook(UNIVERSAL_DECONSTRUCTION.deconstructionPanel, "RefreshAccessibleCraftingTypeFilters", function()
                RequestPanelDeconstruction("Universal")
            end)
        end
        if SMITHING and SMITHING.deconstructionPanel and SMITHING.deconstructionPanel.inventory then
            ZO_PostHook(SMITHING.deconstructionPanel.inventory, "PerformFullRefresh", function()
                RequestPanelDeconstruction("Smithing")
            end)
        end
    end
end

local function OnCraftingStation(_, craftSkill, _, craftMode)
    atCraftingStation = true
    deconstructionPreviewPrepared = false
    if craftMode == CRAFTING_INTERACTION_MODE_UNIVERSAL_DECONSTRUCTION or craftSkill == CRAFTING_TYPE_INVALID then
        activeCraftSkill = nil
    else
        activeCraftSkill = craftSkill
    end
    if RagsToRiches.SV.debug then debugChat("Crafting interaction detected; waiting for deconstruction panel.") end
end

local function OnEndCraftingStation()
    atCraftingStation = false
    activeCraftSkill = nil
    activeDeconstructionSource = nil
    craftBusy = false
    deconstructionPreviewPrepared = false
end

ResumeItemProcessing = function()
    if not RagsToRiches.SV.enabled then return end
    if merchantSessionOpen then ProcessMerchant() end
    if atCraftingStation and activeDeconstructionSource and not RagsToRiches.SV.deconstruct.previewOnly then
        ProcessDeconstruction(activeCraftSkill, activeDeconstructionSource)
    end
end

--------------------------------------------------------------
-- Settings scope
--------------------------------------------------------------
local SETTINGS_SCOPE_ACCOUNT = "Account-wide"
local SETTINGS_SCOPE_CHARACTER = "Per Character"

local function NormalizeSettingsScope(value)
    if type(value) == "table" then
        value = value.data or value.name or value.value
    end
    if type(value) == "number" then
        return value == 2 and SETTINGS_SCOPE_CHARACTER or SETTINGS_SCOPE_ACCOUNT
    end
    local lowered = string.lower(tostring(value or ""))
    if string.find(lowered, "character", 1, true) then
        return SETTINGS_SCOPE_CHARACTER
    end
    return SETTINGS_SCOPE_ACCOUNT
end

local function ApplyActiveSettingsScope()
    local scope = NormalizeSettingsScope(RagsToRiches.ScopeSV and RagsToRiches.ScopeSV.settingsScope)
    if RagsToRiches.ScopeSV then
        RagsToRiches.ScopeSV.settingsScope = scope
    end
    if scope == SETTINGS_SCOPE_CHARACTER and RagsToRiches.CharacterSV then
        RagsToRiches.SV = RagsToRiches.CharacterSV
    else
        RagsToRiches.SV = RagsToRiches.AccountSV
    end
    return scope
end

local function GetActiveSettingsScope()
    return NormalizeSettingsScope(RagsToRiches.ScopeSV and RagsToRiches.ScopeSV.settingsScope)
end

--------------------------------------------------------------
-- Settings menu (LibHarvensAddonSettings)
--------------------------------------------------------------
--------------------------------------------------------------
-- Worn equipment. Group kits never enter the direct use path.
--------------------------------------------------------------
do
    local armour = { EQUIP_SLOT_HEAD, EQUIP_SLOT_CHEST, EQUIP_SLOT_SHOULDERS,
        EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST, EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET,
        EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_OFF }
    local weapons = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND,
        EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF }

    local function Damaged(limit)
        local result = {}
        for _, slot in ipairs(armour) do
            if GetItemType(BAG_WORN, slot) == ITEMTYPE_ARMOR and DoesItemHaveDurability(BAG_WORN, slot) then
                local value = GetItemCondition(BAG_WORN, slot)
                if value <= limit then result[#result + 1] = { slot = slot, value = value } end
            end
        end
        table.sort(result, function(a, b) return a.value < b.value end)
        return result
    end

    function Gear.Merchant()
        local sv = RagsToRiches.SV
        if not sv.enabled or not sv.gear.merchant or not CanStoreRepair() then return end
        local cost = GetRepairAllCost()
        if cost > 0 and cost <= GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) then
            RepairAll()
        end
    end

    local function FindKit(piece, multi)
        local best, gain, tier, crown
        for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
            local kind = KitKind(BAG_BACKPACK, slot)
            if kind == "crown" and multi and RagsToRiches.SV.gear.multi
                and CallSecureProtected and AvailableSupply(BAG_BACKPACK, slot) then
                local usable, quickslotOnly = IsItemUsable(BAG_BACKPACK, slot)
                if usable and not quickslotOnly then crown = slot end
            elseif kind == "standard" and AvailableSupply(BAG_BACKPACK, slot) then
                -- Some kit variants may expose a direct Use action. Never infer
                -- the number of affected pieces from colour, level or name.
                if multi and RagsToRiches.SV.gear.direct and CallSecureProtected then
                    local usable, quickslotOnly = IsItemUsable(BAG_BACKPACK, slot)
                    if usable and not quickslotOnly then return slot, true end
                end
                local amount = math.min(100 - piece.value,
                    GetAmountRepairKitWouldRepairItem(BAG_WORN, piece.slot, BAG_BACKPACK, slot))
                local level = GetRepairKitTier(BAG_BACKPACK, slot)
                if amount > 0 and (not best or amount > gain or (amount == gain and level < tier)) then
                    best, gain, tier = slot, amount, level
                end
            end
        end
        if crown then return crown, true end
        return best, false
    end

    local function FindGem(weapon)
        for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
            if IsFilledSoulGem(BAG_BACKPACK, slot) and AvailableSupply(BAG_BACKPACK, slot)
                and not IsItemFromCrownStore(BAG_BACKPACK, slot) and not IsItemFromCrownCrate(BAG_BACKPACK, slot)
                and GetAmountSoulGemWouldChargeItem(BAG_WORN, weapon, BAG_BACKPACK, slot) > 0 then
                return slot
            end
        end
    end

    -- Re-read live slots after each action. A missing server update must
    -- never cause a second spend on an unchanged piece.
    local pending, scheduled
    local function Schedule()
        if scheduled then return end
        scheduled = true
        zo_callLater(function()
            scheduled = false
            Gear.Check()
        end, 1000)
    end

    function Gear.Check()
        local sv = RagsToRiches.SV
        local cfg = sv.gear
        if not sv.enabled or not (cfg.repair or cfg.charge) or bankSessionRunning or merchantSessionOpen
            or fenceBusy or atCraftingStation or IsUnitDead("player") or IsUnitInCombat("player") then return end
        if pending then
            if GetItemUniqueId(BAG_WORN, pending.slot) == pending.id
                and pending.read(BAG_WORN, pending.slot) == pending.value
                and GetFrameTimeMilliseconds() - pending.started < 15000 then return end
            pending = nil
        end
        if cfg.repair then
            local pieces = Damaged(cfg.condition)
            for _, piece in ipairs(pieces) do
                local kit, direct = FindKit(piece, #pieces >= 2)
                if kit then
                    pending = { slot = piece.slot, id = GetItemUniqueId(BAG_WORN, piece.slot),
                        read = GetItemCondition, value = piece.value, started = GetFrameTimeMilliseconds() }
                    if direct then
                        CallSecureProtected("UseItem", BAG_BACKPACK, kit)
                    else
                        RepairItemWithRepairKit(BAG_WORN, piece.slot, BAG_BACKPACK, kit)
                    end
                    Schedule()
                    return
                end
            end
        end
        if cfg.charge then
            for _, slot in ipairs(weapons) do
                if IsItemChargeable(BAG_WORN, slot) then
                    local value, maximum = GetChargeInfoForItem(BAG_WORN, slot)
                    if maximum > 0 and value * 100 <= maximum * cfg.energy then
                        local gem = FindGem(slot)
                        if gem then
                            pending = { slot = slot, id = GetItemUniqueId(BAG_WORN, slot),
                                read = GetChargeInfoForItem, value = value, started = GetFrameTimeMilliseconds() }
                            ChargeItemWithSoulGem(BAG_WORN, slot, BAG_BACKPACK, gem)
                            Schedule()
                            return
                        end
                    end
                end
            end
        end
    end

    function Gear.Start()
        local function Resume()
            pending = nil
            Schedule()
        end
        EM:RegisterForEvent("RTR_Gear", EVENT_PLAYER_ACTIVATED, Resume)
        EM:RegisterForEvent("RTR_Gear", EVENT_PLAYER_ALIVE, Schedule)
        EM:RegisterForEvent("RTR_Gear", EVENT_PLAYER_COMBAT_STATE, function(_, combat)
            if not combat then Schedule() end
        end)
        EM:RegisterForEvent("RTR_Gear", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_, bag, slot)
            if bag == BAG_WORN or (bag == BAG_BACKPACK and
                (IsFilledSoulGem(bag, slot) or KitKind(bag, slot))) then Schedule() end
        end)
        EM:RegisterForEvent("RTR_Gear", EVENT_CLOSE_BANK, Schedule)
        EM:RegisterForEvent("RTR_Gear", EVENT_CLOSE_STORE, Schedule)
        EM:RegisterForEvent("RTR_Gear", EVENT_END_CRAFTING_STATION_INTERACT, Schedule)
        EM:RegisterForEvent("RTR_Gear", EVENT_ITEM_REPAIR_FAILURE, function() pending = nil end)
        EM:RegisterForEvent("RTR_Gear", EVENT_SOUL_GEM_ITEM_CHARGE_FAILURE, function() pending = nil end)
    end

    function Gear.Settings(lib, add)
        local function toggle(key, label, tooltip, default)
            add({ type = lib.ST_CHECKBOX, label = label, tooltip = tooltip, default = default or false,
                getFunction = function() return RagsToRiches.SV.gear[key] end,
                setFunction = function(v) RagsToRiches.SV.gear[key] = v Schedule() end })
        end
        local function number(key, label, default, maximum, tooltip)
            add({ type = lib.ST_EDIT, label = label, tooltip = tooltip, default = tostring(default),
                getFunction = function() return tostring(RagsToRiches.SV.gear[key]) end,
                setFunction = function(v)
                    if tonumber(v) then
                        RagsToRiches.SV.gear[key] = math.max(0, math.min(maximum, math.floor(tonumber(v))))
                        Schedule()
                    end
                end })
        end
        add({ type = lib.ST_SECTION, label = "Repair Kit Stock (at account bank)" })
        toggle("manage", "Balance Repair Kits", "Enable this and Stock Control, then reopen the account bank. Withdraw shortages and bank surplus by individual kit. No purchases or excess sales.")
        local tip = "Carried target, 0 to 9999. Zero banks all eligible kits. Leave a free slot at the destination."
        number("standard", "Standard Kits to Carry", 20, 9999, tip)
        number("crown", "Crown Kits to Carry", 2, 9999, tip)
        number("group", "Impresario Group Kits to Carry", 2, 9999, "Manual use only. " .. tip)
        add({ type = lib.ST_SECTION, label = "Equipment Maintenance" })
        toggle("merchant", "Repair All at Merchants", "Spend carried gold on ESO Repair All, including eligible backpack gear. Requires the full price. Independent of automatic sales.")
        toggle("repair", "Use Standard Repair Kits", "Repair worn armour outside combat. Prefer the lowest tier giving the best repair. Group kits are always manual.")
        number("condition", "Repair at or Below (%)", 20, 99, "Remaining armour condition, 0 to 99. Zero means broken.")
        add({ type = lib.ST_BUTTON, label = "Check Repair Kit Stock", buttonText = "Check Kits",
            tooltip = "Show carried and last account-bank counts, targets and balancing status. Use Chat or Both for the full report. Bank counts reset on reload.",
            clickHandler = function()
                Gear.Report()
                local seen, found = {}, false
                for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
                    local kind = KitKind(BAG_BACKPACK, slot)
                    if kind then
                        local id = GetItemId(BAG_BACKPACK, slot)
                        if not seen[id] then
                            seen[id], found = true, true
                            local usable, quickslotOnly = IsItemUsable(BAG_BACKPACK, slot)
                            if kind == "standard" then
                                kind = usable and not quickslotOnly and "standard, direct use available" or "standard, targeted only now"
                            end
                            chat(string.format("%s (%d) - %s", GetItemName(BAG_BACKPACK, slot), id,
                                kind == "group" and "group, manual only" or kind))
                        end
                    end
                end
                if not found then chat("No repair kits in backpack.") end
            end })
        toggle("direct", "Prefer Direct Equipment Kit Use", "For two or more low pieces, try a directly usable standard kit before Crown. Recheck worn armour after one use. Turn off to use standard kits on individual pieces only.", true)
        toggle("multi", "Allow Crown Kits for Two or More", "Requires standard repairs enabled. After directly usable standard kits, prefer one Crown kit over individual repairs. ESO controls the full repair effect.")
        toggle("charge", "Recharge Equipped Weapons", "Use ordinary filled soul gems on either weapon bar outside combat. Excludes Crown Store and crate gems.")
        number("energy", "Recharge at or Below (%)", 10, 99, "Remaining enchantment charge, 0 to 99. Zero means empty.")
    end
end


local function CreateSettings()
    if not LibHarvensAddonSettings then return end
    local LHAS = LibHarvensAddonSettings

    local settings = LHAS:AddAddon("Rags To Riches", {allowDefaults=true, allowRefresh=true})
    if not settings then return end

    -- Console LHAS compares entry data, whereas PC LHAS selects by label.
    -- Canonical saved values (e.g. Bind/Follow) can differ from visible names.
    local function AddSetting(params)
        if params.type == LHAS.ST_DROPDOWN then
            local getValue = params.getFunction
            local function GetItems()
                return type(params.items) == "function" and params.items() or params.items
            end
            local function FindItem(value)
                local items = GetItems()
                if type(value) == "table" then value = value.data or value.name or value.value or value.index end
                for _, item in ipairs(items) do
                    if value == item.data or value == item.name then return item end
                end
                if type(value) == "number" then return items[value] end
            end
            local defaultItem = FindItem(params.default) or GetItems()[1]
            -- ResetToDefaults in LHAS uses the displayed name to find its entry.
            params.default = defaultItem.name
            params.getFunction = function()
                local item = FindItem(getValue()) or defaultItem
                if ZO_IsConsoleOrGameCoreUI and ZO_IsConsoleOrGameCoreUI() then return item end
                return item.name
            end
        end
        settings:AddSetting(params)
    end

    -- Console LHAS keeps settings after a normal ST_SECTION inside that
    -- section until another section resets it.  A section with subMenu=false
    -- acts as a top-level visual divider without opening an options page.
    local function AddCategoryHeader(label)
        AddSetting({
            type = LHAS.ST_SECTION,
            subMenu = false,
            label = "|cFFD700-- " .. label .. " --|r",
        })
    end

    local bankTargetTooltip = "This value is the amount your character will always keep after interacting with a bank."

    AddCategoryHeader("MAIN SETTINGS")

    ----------------------------------------------------------
    -- Settings scope (first choice)
    ----------------------------------------------------------
    AddSetting({
        type = LHAS.ST_DROPDOWN,
        label = "Settings Scope",
        tooltip = "Account-wide shares one RagsToRiches configuration across every character. Per Character gives each character its own independent configuration. Switching scope does not overwrite the other profile.",
        items = {
            { name = SETTINGS_SCOPE_ACCOUNT, data = SETTINGS_SCOPE_ACCOUNT },
            { name = SETTINGS_SCOPE_CHARACTER, data = SETTINGS_SCOPE_CHARACTER },
        },
        getFunction = function() return GetActiveSettingsScope() end,
        setFunction = function(controlOrValue, itemName, itemData)
            local selected = NormalizeSettingsScope(itemData or itemName or controlOrValue)
            RagsToRiches.ScopeSV.settingsScope = selected
            ApplyActiveSettingsScope()
            inventoryReviewItems = {}
            RefreshItemPolicies()
            debugChat("Settings scope set to " .. selected .. ".")
        end,
        -- Keep Reset to Defaults on the currently selected profile.
        default = GetActiveSettingsScope(),
    })

    ----------------------------------------------------------
    -- Core toggles
    ----------------------------------------------------------
    AddSetting({
        type = LHAS.ST_CHECKBOX,
        label = "Enable RagsToRiches",
        getFunction = function() return RagsToRiches.SV.enabled end,
        setFunction = function(v) RagsToRiches.SV.enabled = v end,
        default = true,
    })

    AddSetting({
        type = LHAS.ST_DROPDOWN,
        label = "Message Output",
        tooltip = "Choose where RagsToRiches status and enabled debug messages appear. Top Right queues native ESO alerts one at a time, waiting for active alerts to finish. Backpack warnings keep their separate settings.",
        items = {
            { name = "Chat", data = "Chat" },
            { name = "Top Right", data = "Top Right" },
            { name = "Both", data = "Both" },
            { name = "None", data = "None" },
        },
        getFunction = function() return ParseMessageOutput(RagsToRiches.SV.messageOutput) or "Chat" end,
        setFunction = function(controlOrValue, itemName, itemData)
            local selected = ParseMessageOutput(itemData) or ParseMessageOutput(itemName) or ParseMessageOutput(controlOrValue)
            if selected then
                RagsToRiches.SV.messageOutput = selected
                debugChat("Message output set to " .. selected .. ".")
            end
        end,
        default = "Chat",
    })

    local function AddChoice(label, group, key, choices, defaultValue, tooltip)
        local items = {}
        for _, value in ipairs(choices) do items[#items + 1] = { name = value == "Follow" and "Follow normal rules" or (value == "Bind" and "Auto-bind, then continue" or value), data = value } end
        local function ParseChoice(value)
            if type(value) == "table" then value = value.data or value.value or value.name or value.index end
            if type(value) == "number" or (type(value) == "string" and tonumber(value)) then value = choices[tonumber(value)] end
            for _, item in ipairs(items) do if value == item.data or value == item.name then return item.data end end
        end
        AddSetting({ type = LHAS.ST_DROPDOWN, label = label, tooltip = tooltip,
            items = items, default = defaultValue,
            getFunction = function() return ParseChoice(RagsToRiches.SV[group][key]) or defaultValue end,
            setFunction = function(controlOrValue, itemName, itemData)
                local value = ParseChoice(itemData) or ParseChoice(itemName) or ParseChoice(controlOrValue)
                if value then RagsToRiches.SV[group][key] = value RefreshItemPolicies() end
            end,
        })
    end
    local function AddProtection(label, key, tooltip)
        AddSetting({ type = LHAS.ST_CHECKBOX, label = label, tooltip = tooltip, default = true,
            getFunction = function() return RagsToRiches.SV.protection[key] ~= false end,
            setFunction = function(value) RagsToRiches.SV.protection[key] = value RefreshItemPolicies() end,
        })
    end
    local actions = { "Keep", "Deconstruct", "Sell", "Follow" }
    local equipmentActions = { "Keep", "Deconstruct", "Sell" }
    local documentActions = { "Keep", "Sell", "Follow" }

    AddCategoryHeader("ITEM DECISIONS - RUNS FIRST")
    AddSetting({ type = LHAS.ST_SECTION, label = "1. Safety Protections" })
    AddSetting({ type = LHAS.ST_LABEL, label = "Safety > Collection > Research/Learning > Item rules > Keep.", tooltip = "Keep stops all automatic disposal. Sell and Deconstruct reserve the item for that destination; a disabled destination leaves it waiting. Locked items and saved item Keeps always stop processing. Script and explicit unknown-item rules can take priority over Legendary protection for their items." })
    AddProtection("Protect Mythic Items", "mythic")
    AddProtection("Protect Legendary Items", "legendary", "Keeps legendary gear before collection and equipment rules. For other legendary items, explicit unknown-item and scribing script rules take priority.")
    AddProtection("Protect Crafted Items", "crafted")
    AddProtection("Protect Reconstructed Items", "reconstructed")
    AddSetting({ type = LHAS.ST_LABEL, label = "Gameplay supplies and documents are protected", tooltip = "Always keeps tri-stat potions, maps, surveys, master writs, keys/fragments and other protected gameplay documents/supplies. Clean lockpicks and soul gems use Stock Control. Fence utilities use laundering rules. Locked items are never auto-bound." })
    AddSetting({ type = LHAS.ST_SECTION, label = "2. Set Collection" })
    AddChoice("Uncollected Set Pieces", "itemRules", "uncollectedAction", { "Keep", "Bind" }, "Keep", "Uses ESO's Not Collected icon status. Auto-bind requests binding once per item per session, holds it until collection is confirmed, then continues to Research and later rules. Failed/unconfirmed binding keeps the item. Stolen pieces are laundered first. Binding is permanent and removes tradeability.")
    AddSetting({ type = LHAS.ST_SECTION, label = "3. Research and Learning" })
    AddChoice("Researchable Equipment", "itemRules", "researchAction", actions, "Keep", "Checks whether THIS character knows the exact trait on this weapon, armour or jewellery research line. Known traits continue to equipment rules; only unknown traits use this choice. Collection runs first. Keep saves unknown traits for research; Sell/Deconstruct explicitly choose disposal; Follow continues to later rules.")
    AddChoice("Unknown Motifs / Styles", "itemRules", "unknownMotifAction", documentActions, "Keep", "Uses ESO's Not Learned status. Keep overrides junk and merchant/fence sale rules. Sell is an explicit choice to sell an unknown item.")
    AddChoice("Unknown Recipes", "itemRules", "unknownRecipeAction", documentActions, "Keep", "Unknown provisioning recipes. Known copies use the Merchant settings. Follow leaves unknown recipes kept unless another supported rule applies.")
    AddChoice("Unknown Furnishing Plans", "itemRules", "unknownPlanAction", documentActions, "Keep", "Unknown furnishing plans use the same Not Learned status as ESO's icon. Known copies use the Merchant settings.")
    AddChoice("Unknown Other Learnable Items", "itemRules", "unknownOtherAction", documentActions, "Keep", "Other Not Learned items, including unknown scribing scripts. Keep takes priority over the Merchant script-sale option.")
    AddSetting({ type = LHAS.ST_SECTION, label = "4. Intricate and Ornate" })
    AddChoice("Intricate Equipment", "deconstruct", "intricateAction", equipmentActions, "Keep", "Runs after collection and research. Its explicit action overrides equipment categories and junk.")
    AddChoice("Ornate Equipment", "itemRules", "ornateAction", equipmentActions, "Sell", "Runs after collection and research. Its explicit action overrides equipment categories and junk.")
    AddCategoryHeader("GENERAL EQUIPMENT")
    AddSetting({ type = LHAS.ST_SECTION, label = "5. Equipment Defaults" })
    AddChoice("White/Green/Blue Non-Set Equipment", "itemRules", "nonSetAction", actions, "Follow", "Optional specific rule before the four category defaults. Follow uses the category choice. First rules still win; higher quality uses the category choice.")
    AddChoice("Weapons", "deconstruct", "weaponAction", equipmentActions, "Deconstruct", "Default for weapons after all earlier rules. Keep cannot be overridden by junk.")
    AddChoice("Armour", "deconstruct", "armorAction", equipmentActions, "Deconstruct", "Default for armour after all earlier rules.")
    AddChoice("Jewellery", "deconstruct", "jewelryAction", equipmentActions, "Deconstruct", "Default for jewellery after all earlier rules.")
    AddChoice("Glyphs / Enchantments", "deconstruct", "enchantAction", equipmentActions, "Deconstruct", "Default for glyphs after all earlier rules.")
    AddSetting({ type = LHAS.ST_EDIT, label = "General Equipment Maximum Quality (1-5)", tooltip = "1 White, 2 Green, 3 Blue, 4 Purple, 5 Gold. Applies to general equipment rules, after Runs First policies. Legendary/Mythic protection still wins.", default = "4",
        getFunction = function() return tostring(RagsToRiches.SV.itemRules.maxEquipmentQuality) end,
        setFunction = function(value) RagsToRiches.SV.itemRules.maxEquipmentQuality = math.max(1, math.min(5, math.floor(tonumber(value) or 4))) RefreshItemPolicies() end,
    })
    AddSetting({ type = LHAS.ST_LABEL, label = "6. Unmatched items are kept" })

    AddCategoryHeader("COMMERCE")
    AddSetting({ type = LHAS.ST_SECTION, label = "Merchant" })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Enable Merchant Automation", getFunction = function() return RagsToRiches.SV.merchant.enabled end, setFunction = function(v) RagsToRiches.SV.merchant.enabled = v RefreshItemPolicies() end, default = true })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Mark Vendor-Only Items as Junk", getFunction = function() return RagsToRiches.SV.merchant.vendorTrash end, setFunction = function(v) RagsToRiches.SV.merchant.vendorTrash = v RefreshItemPolicies() end, default = true })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Sell Scribing Scripts", tooltip = "Applies to scripts at any quality, after safety and unknown-item rules. Unknown scripts are kept unless Unknown Other Learnable Items allows sale or follows normal rules.", getFunction = function() return RagsToRiches.SV.merchant.sellScripts == true end, setFunction = function(v) RagsToRiches.SV.merchant.sellScripts = v == true RefreshItemPolicies() end, default = false })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Sell Green/Blue Companion Equipment", getFunction = function() return RagsToRiches.SV.merchant.companionGear end, setFunction = function(v) RagsToRiches.SV.merchant.companionGear = v RefreshItemPolicies() end, default = false })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Sell ESO Priority-Sell Items", tooltip = "Automatically sells items ESO explicitly marks with the merchant-purpose flag used for 'Sell to a merchant for gold.' Existing RagsToRiches protection rules still run first.", getFunction = function() return RagsToRiches.SV.merchant.prioritySell end, setFunction = function(v) RagsToRiches.SV.merchant.prioritySell = v RefreshItemPolicies() end, default = false })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Sell Known White/Green/Blue Recipes", getFunction = function() return RagsToRiches.SV.merchant.knownRecipes end, setFunction = function(v) RagsToRiches.SV.merchant.knownRecipes = v RefreshItemPolicies() end, default = false })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Sell Known White/Green/Blue Motifs/Styles", getFunction = function() return RagsToRiches.SV.merchant.knownMotifs end, setFunction = function(v) RagsToRiches.SV.merchant.knownMotifs = v RefreshItemPolicies() end, default = false })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Sell Known White/Green/Blue Furnishing Plans", getFunction = function() return RagsToRiches.SV.merchant.knownFurnishingPlans end, setFunction = function(v) RagsToRiches.SV.merchant.knownFurnishingPlans = v RefreshItemPolicies() end, default = false })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Sell Other Junk When Merchant Opens", getFunction = function() return RagsToRiches.SV.merchant.sellJunk end, setFunction = function(v) RagsToRiches.SV.merchant.sellJunk = v RefreshItemPolicies() end, default = true })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Sell Basic Potions / Poisons", tooltip = "Tri-stat potions remain protected. Runs First policies always apply.", default = true, getFunction = function() return RagsToRiches.SV.merchant.basicPotions end, setFunction = function(v) RagsToRiches.SV.merchant.basicPotions = v RefreshItemPolicies() end })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Sell Other White-Quality Items", tooltip = "Only other items that have no earlier decision. Equipment, documents, scripts and protected supplies keep their own policies.", default = true, getFunction = function() return RagsToRiches.SV.merchant.whiteItems end, setFunction = function(v) RagsToRiches.SV.merchant.whiteItems = v RefreshItemPolicies() end })
    AddSetting({ type = LHAS.ST_SECTION, label = "Fence" })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Enable Fence Automation", getFunction = function() return RagsToRiches.SV.fence.enabled end, setFunction = function(v) RagsToRiches.SV.fence.enabled = v end, default = true })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Fence Preview Only", tooltip = "When enabled, RagsToRiches marks recommended items in the fence Sell and Launder tabs instead of processing them automatically. Deselect anything you want to keep, then use the bulk action on that tab. Stolen containers are not auto-opened in preview mode.", getFunction = function() return RagsToRiches.SV.fence.previewOnly == true end, setFunction = function(v) RagsToRiches.SV.fence.previewOnly = v == true end, default = false })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Open Stolen Containers Before Fence Processing", tooltip = "Opens stolen reward/container boxes first, then processes the stolen contents for laundering or sale. Stops if the backpack is full. Disabled while Fence Preview Only is active.", getFunction = function() return RagsToRiches.SV.fence.openStolenContainers == true end, setFunction = function(v) RagsToRiches.SV.fence.openStolenContainers = v end, default = false })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Prevent Accidental Theft Unless Hidden", tooltip = "Blocks interactions with owned objects while you are visible or detected. Owned interactions are allowed while Hidden or in a stealth state. Does not change ESO's protected game settings.", getFunction = function() return RagsToRiches.SV.fence.preventAccidentalTheftUnlessHidden == true end, setFunction = function(v) RagsToRiches.SV.fence.preventAccidentalTheftUnlessHidden = v == true end, default = false })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Launder Items Needed by Journal Quests", tooltip = "When enabled, stolen items that ESO reports as fulfilling The Covetous Countess or a supported Blackfeather Court item quest are laundered before ordinary fence rules. Every quest in the journal is checked, not only the currently tracked quest.", getFunction = function() return RagsToRiches.SV.fence.launderQuestItems ~= false end, setFunction = function(v) RagsToRiches.SV.fence.launderQuestItems = v ~= false end, default = true })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Launder Tradeable Stolen Items", getFunction = function() return RagsToRiches.SV.fence.launderTradeable end, setFunction = function(v) RagsToRiches.SV.fence.launderTradeable = v end, default = true })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Sell Non-Tradeable Stolen Items", getFunction = function() return RagsToRiches.SV.fence.sellNonTradeable end, setFunction = function(v) RagsToRiches.SV.fence.sellNonTradeable = v end, default = true })

    AddSetting({ type = LHAS.ST_SECTION, label = "RagPicker / Deconstruction" })
    AddSetting({ type = LHAS.ST_LABEL, label = "Uses the shared item decisions above. Reserved items wait for the correct destination." })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Enable Safe Equipment Deconstruction", getFunction = function() return RagsToRiches.SV.deconstruct.enabled end, setFunction = function(v) RagsToRiches.SV.deconstruct.enabled = v end, default = true })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Preview Only (pre-select for review)", tooltip = "Pre-selects shared recommendations in ESO's native deconstruction list. Review/deselect, then use ESO's normal hold-Square confirmation. Auto-binding, if enabled, still occurs before disposal and is permanent.", getFunction = function() return RagsToRiches.SV.deconstruct.previewOnly end, setFunction = function(v) RagsToRiches.SV.deconstruct.previewOnly = v end, default = false })
    AddCategoryHeader("BANKING")

    ----------------------------------------------------------
    -- GOLD
    ----------------------------------------------------------
    AddSetting({ type = LHAS.ST_SECTION, label = "Gold" })

    AddSetting({
        type = LHAS.ST_CHECKBOX,
        label = "Manage Gold",
        getFunction = function() return RagsToRiches.SV.gold.enabled end,
        setFunction = function(v) RagsToRiches.SV.gold.enabled = v end,
        default = true,
    })

    AddSetting({
        type = LHAS.ST_EDIT,
        label = "Gold Target",
        tooltip = bankTargetTooltip,
        getFunction = function() return tostring(RagsToRiches.SV.gold.target) end,
        setFunction = function(v) RagsToRiches.SV.gold.target = tonumber(v) or 0 end,
        default = "5000",
    })

    ----------------------------------------------------------
    -- ALLIANCE POINTS
    ----------------------------------------------------------
    AddSetting({ type = LHAS.ST_SECTION, label = "Alliance Points" })

    AddSetting({
        type = LHAS.ST_CHECKBOX,
        label = "Manage AP",
        getFunction = function() return RagsToRiches.SV.ap.enabled end,
        setFunction = function(v) RagsToRiches.SV.ap.enabled = v end,
        default = false,
    })

    AddSetting({
        type = LHAS.ST_EDIT,
        label = "AP Target",
        tooltip = bankTargetTooltip,
        getFunction = function() return tostring(RagsToRiches.SV.ap.target) end,
        setFunction = function(v) RagsToRiches.SV.ap.target = tonumber(v) or 0 end,
        default = "50000",
    })

    ----------------------------------------------------------
    -- TEL VAR STONES
    ----------------------------------------------------------
    AddSetting({ type = LHAS.ST_SECTION, label = "Tel Var Stones" })

    AddSetting({
        type = LHAS.ST_CHECKBOX,
        label = "Manage Tel Var",
        getFunction = function() return RagsToRiches.SV.telvar.enabled end,
        setFunction = function(v) RagsToRiches.SV.telvar.enabled = v end,
        default = false,
    })

    AddSetting({
        type = LHAS.ST_EDIT,
        label = "Tel Var Target (IC only)",
        tooltip = bankTargetTooltip,
        getFunction = function() return tostring(RagsToRiches.SV.telvar.target) end,
        setFunction = function(v) RagsToRiches.SV.telvar.target = tonumber(v) or 0 end,
        default = "0",
    })

    ----------------------------------------------------------
    -- WRIT VOUCHERS
    ----------------------------------------------------------
    AddSetting({ type = LHAS.ST_SECTION, label = "Writ Vouchers" })

    AddSetting({
        type = LHAS.ST_CHECKBOX,
        label = "Manage Writ Vouchers",
        getFunction = function() return RagsToRiches.SV.writs.enabled end,
        setFunction = function(v) RagsToRiches.SV.writs.enabled = v end,
        default = false,
    })

    AddSetting({
        type = LHAS.ST_EDIT,
        label = "Writ Target",
        tooltip = bankTargetTooltip,
        getFunction = function() return tostring(RagsToRiches.SV.writs.target) end,
        setFunction = function(v) RagsToRiches.SV.writs.target = tonumber(v) or 0 end,
        default = "0",
    })


    ----------------------------------------------------------
    -- Stock Control
    ----------------------------------------------------------
    AddSetting({ type = LHAS.ST_SECTION, label = "Stock Control (at account bank)" })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Enable Stock Control", getFunction = function() return RagsToRiches.SV.stock.enabled end, setFunction = function(v) RagsToRiches.SV.stock.enabled = v end, default = true })
    AddSetting({
        type = LHAS.ST_DROPDOWN,
        label = "Lockpick Action",
        tooltip = "Keep touches no lockpicks. Sell manages clean working stock (withdraw 200 below 50 and deposits complete stacks above 399) and always sells stolen lockpicks at fences. Notify does the same and warns when clean banked stock exceeds your reserve. Clean lockpicks are never sold to merchants or laundered.",
        items = {
            { name = "Keep", data = "Keep" },
            { name = "Sell", data = "Sell" },
            { name = "Notify", data = "Notify" },
        },
        getFunction = function() return GetLockpickAction() end,
        setFunction = function(controlOrValue, itemName, itemData)
            RagsToRiches.SV.stock.lockpicks.action = NormalizeLockpickAction(itemData or itemName or controlOrValue)
        end,
        default = "Notify",
    })
    AddSetting({
        type = LHAS.ST_EDIT,
        label = "Clean Lockpick Bank Reserve Stacks",
        tooltip = "Each stack contains 200 lockpicks. In Notify mode, complete clean stacks above this bank reserve trigger guild-store advice. Lockpicks can commonly be listed for 2–8 gold each; RagsToRiches never auto-sells clean lockpicks.",
        getFunction = function() return tostring(RagsToRiches.SV.stock.lockpicks.bankStacks or 20) end,
        setFunction = function(v) RagsToRiches.SV.stock.lockpicks.bankStacks = math.max(0, math.floor(tonumber(v) or 20)) end,
        default = "20",
    })
    AddSetting({ type = LHAS.ST_EDIT, label = "Filled Soul Gem Character Stacks", getFunction = function() return tostring(RagsToRiches.SV.stock.soulGems.characterStacks or 2) end, setFunction = function(v) RagsToRiches.SV.stock.soulGems.characterStacks = math.max(1, math.floor(tonumber(v) or 2)) end, default = "2" })
    AddSetting({ type = LHAS.ST_EDIT, label = "Filled Soul Gem Bank Stacks", getFunction = function() return tostring(RagsToRiches.SV.stock.soulGems.bankStacks or 5) end, setFunction = function(v) RagsToRiches.SV.stock.soulGems.bankStacks = math.max(0, math.floor(tonumber(v) or 5)) end, default = "5" })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Sell Complete Soul Gem Stacks Above Both Reserves", getFunction = function() return RagsToRiches.SV.stock.soulGems.sellExcess ~= false end, setFunction = function(v) RagsToRiches.SV.stock.soulGems.sellExcess = v end, default = true })

    Gear.Settings(LHAS, AddSetting)
    AddCategoryHeader("BACKPACK AND REVIEW")
    AddSetting({ type = LHAS.ST_SECTION, label = "Review Item Decisions" })
    AddSetting({ type = LHAS.ST_BUTTON, label = "Scan Inventory", buttonText = "Scan Inventory Now", tooltip = "Applies active policies to the backpack, including auto-binding when enabled, and marks merchant candidates as junk. No items are sold or deconstructed. Enable Debug Messages to see each decision and reason.", clickHandler = function()
        if not RagsToRiches.SV.enabled then return end
        local marked = ClassifyMerchantItems()
        for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
            local _, count = GetItemInfo(BAG_BACKPACK, slot)
            if count and count > 0 then
                local action, reason = GetItemDecision(BAG_BACKPACK, slot, false, IsItemStolen(BAG_BACKPACK, slot))
                debugChat(string.format("%s: %s (%s)", GetItemLink(BAG_BACKPACK, slot), action, reason))
            end
        end
        chat(string.format("Scan done - %d stacks marked as junk.", marked))
    end })
    AddSetting({ type = LHAS.ST_LABEL, label = "Keep Item (Undo RTR) saves your item choice", tooltip = "Inventory Actions: Keep Item (Undo RTR) cancels junk/sale/decon intent and saves Keep across inventory close and reload. Use RTR Rules releases that item; Clear Saved Item Keeps releases all overrides. Binding and completed sale/deconstruction cannot be reversed. Native locks stay unchanged." })
    AddSetting({ type = LHAS.ST_BUTTON, label = "Clear Saved Item Keeps", buttonText = "Clear Saved Item Keeps", clickHandler = function() RagsToRiches.SV.itemRules.keptItems = {} inventoryReviewItems = {} RefreshItemPolicies() end })
    AddSetting({ type = LHAS.ST_SECTION, label = "Backpack Warning" })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Enable Backpack Warning", getFunction = function() return RagsToRiches.SV.backpack.enabled end, setFunction = function(v) RagsToRiches.SV.backpack.enabled = v CheckBackpackSpace(true) end, default = true })
    AddSetting({ type = LHAS.ST_EDIT, label = "Warn At Spaces Remaining", getFunction = function() return tostring(RagsToRiches.SV.backpack.threshold) end, setFunction = function(v) RagsToRiches.SV.backpack.threshold = math.max(0, tonumber(v) or 10) CheckBackpackSpace(true) end, default = "10" })
    AddSetting({ type = LHAS.ST_EDIT, label = "Repeat Every X Spaces", getFunction = function() return tostring(RagsToRiches.SV.backpack.repeatStep) end, setFunction = function(v) RagsToRiches.SV.backpack.repeatStep = math.max(1, tonumber(v) or 5) end, default = "5" })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Play Warning Sound", getFunction = function() return RagsToRiches.SV.backpack.sound end, setFunction = function(v) RagsToRiches.SV.backpack.sound = v end, default = true })

    AddCategoryHeader("DIAGNOSTICS")
    AddSetting({ type = LHAS.ST_SECTION, label = "RagsToRiches 1.7.2" })
    AddSetting({ type = LHAS.ST_CHECKBOX, label = "Debug Messages", tooltip = "Shows item decisions, their winning rule, binding requests and rejected actions.", getFunction = function() return RagsToRiches.SV.debug end, setFunction = function(v) RagsToRiches.SV.debug = v end, default = false })
    ----------------------------------------------------------
    -- SugaComa signature and contact
    ----------------------------------------------------------
    AddSetting({
        type = LHAS.ST_SECTION,
        subMenu = false,
        label = "|cFFD700Built on tea, toast and ADHD – tested live on PS5.|r\n" ..
                "|cB427D3Su|c546D6Aga|c889764Co|cDA34CDma|r",
    })
    AddSetting({
        type = LHAS.ST_LABEL,
        label = "Contact",
        tooltip = "Found an error or need to contact me about Rags To Riches?\n\nPlayStation User / PSN: SugaComa\nEmail: eso.addons@rik-sprint.co.uk or use the contact form at www.rik-sprint.co.uk/contact",
    })
end

--------------------------------------------------------------
-- Initialisation
--------------------------------------------------------------
local function OnLoaded(_, name)
    if name ~= ADDON_NAME then return end

    local defaults = {
        schemaVersion = 161,
        gear = { merchant = false, repair = false, multi = false, charge = false,
                 condition = 20, energy = 10, manage = false, standard = 20, crown = 2, group = 2, direct = true },
        itemRules = { researchAction = "Keep", uncollectedAction = "Keep", ornateAction = "Sell", nonSetAction = "Follow", unknownMotifAction = "Keep", unknownRecipeAction = "Keep", unknownPlanAction = "Keep", unknownOtherAction = "Keep", maxEquipmentQuality = 4, keptItems = {}, saleMarks = {} },
        enabled = true,
        debug = false,
        messageOutput = "Chat",
        gold   = { enabled = true,  target = 5000  },
        ap     = { enabled = false, target = 50000 },
        telvar = { enabled = false, target = 0     },
        writs  = { enabled = false, target = 0     },
        backpack = { enabled = true, threshold = 10, repeatStep = 5, sound = true },
        protection = { mythic = true, legendary = true, researchable = true, crafted = true, reconstructed = true, uncollectedSet = true, unknownLearnable = true },
        merchant = { enabled = true, ornate = true, vendorTrash = true, sellScripts = false, companionGear = false, prioritySell = false, nonSetEquipment = false, knownRecipes = false, knownMotifs = false, knownFurnishingPlans = false, sellJunk = true, basicPotions = true, whiteItems = true },
        stock = {
            enabled = true,
            lockpicks = { enabled = true, action = "Notify", low = 50, carryMax = 399, bankStacks = 20, stackSize = 200 },
            soulGems = { enabled = true, low = 50, characterStacks = 2, bankStacks = 5, stackSize = 200, sellExcess = true },
        },
        fence = { enabled = true, previewOnly = false, openStolenContainers = false, preventAccidentalTheftUnlessHidden = false, launderQuestItems = true, launderTradeable = true, sellNonTradeable = true },
        deconstruct = {
            enabled = true,
            previewOnly = false,
            armor = true,
            weapons = true,
            jewelry = true,
            intricateAction = "Keep",
            weaponAction = "Deconstruct",
            armorAction = "Deconstruct",
            enchantAction = "Deconstruct",
            jewelryAction = "Deconstruct",
        },
    }

    RagsToRiches = RagsToRiches or {}

    -- The scope selector itself is always account-wide so the addon knows which
    -- profile to activate before any feature reads its settings. Existing users
    -- remain on the account-wide profile by default.
    RagsToRiches.ScopeSV = ZO_SavedVars:NewAccountWide("RagsToRiches_ScopeSV", 1, nil, { settingsScope = SETTINGS_SCOPE_ACCOUNT })
    RagsToRiches.AccountSV = ZO_SavedVars:NewAccountWide("RagsToRiches_SV", 3, nil, defaults)
    RagsToRiches.CharacterSV = ZO_SavedVars:NewCharacterIdSettings("RagsToRiches_CharacterSV", 3, nil, defaults)

    local function MigrateSettingsProfile(sv)
        if not sv then return end
        -- Initialise both saved profiles without resetting an existing choice.
        sv.messageOutput = ParseMessageOutput(sv.messageOutput) or "Chat"
        if not sv.schemaVersion or sv.schemaVersion < 139 then
            sv.deconstruct = sv.deconstruct or defaults.deconstruct
            if sv.deconstruct.enabled == nil then sv.deconstruct.enabled = true end
            if sv.deconstruct.previewOnly == nil then sv.deconstruct.previewOnly = false end
            sv.stock = sv.stock or defaults.stock
            sv.protection = sv.protection or defaults.protection
            if sv.protection.researchable == nil then sv.protection.researchable = false end
            if sv.protection.uncollectedSet == nil then sv.protection.uncollectedSet = false end
            sv.stock.soulGems = sv.stock.soulGems or defaults.stock.soulGems
            local oldReserve = tonumber(sv.stock.soulGems.reserve)
            if sv.stock.soulGems.characterStacks == nil then
                sv.stock.soulGems.characterStacks = oldReserve and math.max(1, math.floor(oldReserve / 200)) or 2
            end
            if sv.stock.soulGems.bankStacks == nil then sv.stock.soulGems.bankStacks = 5 end
            if sv.stock.soulGems.sellExcess == nil then sv.stock.soulGems.sellExcess = true end
            sv.merchant = sv.merchant or defaults.merchant
            if sv.merchant.companionGear == nil then sv.merchant.companionGear = false end
            if sv.merchant.prioritySell == nil then
                -- Preserve an existing opt-in to the old trophy rule; otherwise stay safely off.
                sv.merchant.prioritySell = sv.merchant.achievementTrophies == true
            end
            -- The old known-script toggle is intentionally not promoted to Sell All Scripts.
            -- The new option starts safely disabled because it can also sell unknown scripts.
            if sv.merchant.sellScripts == nil then sv.merchant.sellScripts = false end
            sv.deconstruct = sv.deconstruct or defaults.deconstruct
            if sv.deconstruct.intricateAction == nil then sv.deconstruct.intricateAction = "Keep" end
            sv.deconstruct.intricateAction = NormalizeIntricateAction(sv.deconstruct.intricateAction)
            sv.fence = sv.fence or defaults.fence
            if sv.fence.previewOnly == nil then sv.fence.previewOnly = false end
            if sv.fence.openStolenContainers == nil then sv.fence.openStolenContainers = false end
            if sv.fence.preventAccidentalTheftUnlessHidden == nil then sv.fence.preventAccidentalTheftUnlessHidden = false end
            if sv.merchant.nonSetEquipment == nil then sv.merchant.nonSetEquipment = false end
            if sv.merchant.knownRecipes == nil then sv.merchant.knownRecipes = false end
            if sv.merchant.knownMotifs == nil then sv.merchant.knownMotifs = false end
            if sv.merchant.knownFurnishingPlans == nil then sv.merchant.knownFurnishingPlans = false end
            sv.schemaVersion = 139
        end

        if not sv.schemaVersion or sv.schemaVersion < 140 then
            sv.stock = sv.stock or defaults.stock
            sv.stock.lockpicks = sv.stock.lockpicks or defaults.stock.lockpicks
            local lockRule = sv.stock.lockpicks
            if lockRule.enabled == nil then lockRule.enabled = true end
            if lockRule.action == nil then lockRule.action = "Notify" end
            lockRule.action = NormalizeLockpickAction(lockRule.action)
            if lockRule.low == nil then lockRule.low = 50 end
            if lockRule.carryMax == nil then lockRule.carryMax = 399 end
            if lockRule.bankStacks == nil then lockRule.bankStacks = 20 end
            if lockRule.stackSize == nil then lockRule.stackSize = 200 end
            sv.schemaVersion = 140
        end

        if not sv.schemaVersion or sv.schemaVersion < 141 then
            sv.deconstruct = sv.deconstruct or defaults.deconstruct
            local deconstruct = sv.deconstruct

            if deconstruct.weaponAction == nil then
                deconstruct.weaponAction = deconstruct.weapons == false and "Keep" or "Deconstruct"
            end
            if deconstruct.armorAction == nil then
                deconstruct.armorAction = deconstruct.armor == false and "Keep" or "Deconstruct"
            end
            if deconstruct.enchantAction == nil then
                -- Glyphs previously followed the armour include switch.
                deconstruct.enchantAction = deconstruct.armor == false and "Keep" or "Deconstruct"
            end
            if deconstruct.jewelryAction == nil then
                deconstruct.jewelryAction = deconstruct.jewelry == false and "Keep" or "Deconstruct"
            end

            deconstruct.weaponAction = NormalizeCategoryAction(deconstruct.weaponAction, "Keep")
            deconstruct.armorAction = NormalizeCategoryAction(deconstruct.armorAction, "Keep")
            deconstruct.enchantAction = NormalizeCategoryAction(deconstruct.enchantAction, "Keep")
            deconstruct.jewelryAction = NormalizeCategoryAction(deconstruct.jewelryAction, "Keep")

            sv.fence = sv.fence or defaults.fence
            if sv.fence.launderQuestItems == nil then sv.fence.launderQuestItems = true end
            sv.schemaVersion = 141
        end
        if not sv.schemaVersion or sv.schemaVersion < 161 then
            sv.itemRules = sv.itemRules or {}
            local rules = sv.itemRules
            -- Schema 161 deliberately restores research safety on upgrade. The old
            -- false default is not evidence of an explicit disposal choice.
            rules.researchAction = "Keep"
            rules.uncollectedAction = sv.protection.uncollectedSet == true and "Keep" or "Bind"
            rules.ornateAction = sv.merchant.ornate == false and "Keep" or "Sell"
            rules.nonSetAction = sv.merchant.nonSetEquipment == true and "Sell" or "Follow"
            rules.unknownMotifAction = "Keep"
            rules.unknownRecipeAction = "Keep"
            rules.unknownPlanAction = "Keep"
            rules.unknownOtherAction = "Keep"
            rules.maxEquipmentQuality = 4
            rules.keptItems = rules.keptItems or {}
            rules.saleMarks = rules.saleMarks or {}
            if sv.protection.reconstructed == nil then sv.protection.reconstructed = true end
            -- These switches were displayed but ignored before 1.6.3. Keep
            -- their actual protective behaviour during the upgrade.
            sv.protection.mythic = true
            sv.protection.legendary = true
            sv.protection.crafted = true
            sv.merchant.basicPotions = true
            sv.merchant.whiteItems = true
            sv.schemaVersion = 161
        end

    end

    MigrateSettingsProfile(RagsToRiches.AccountSV)
    MigrateSettingsProfile(RagsToRiches.CharacterSV)
    ApplyActiveSettingsScope()
    zo_callLater(RefreshItemPolicies, 1500)

    EM:RegisterForEvent("RTR_BankOpen",  EVENT_OPEN_BANK,  OnBankOpened)
    EM:RegisterForEvent("RTR_BankClose", EVENT_CLOSE_BANK, OnBankClosed)
    EM:RegisterForEvent("RTR_DeconCompleted", EVENT_CRAFT_COMPLETED, function()
        if pendingDeconstruction > 0 then
            chat(string.format("Deconned %d.", pendingDeconstruction))
            pendingDeconstruction = 0
        end
    end)
    EM:RegisterForEvent("RTR_DeconFailed", EVENT_CRAFT_FAILED, function()
        pendingDeconstruction = 0
        debugChat("Crafting action failed; no deconstruction success summary issued.")
    end)
    EM:RegisterForEvent("RTR_SummaryStore", EVENT_OPEN_STORE, function() saleLocation = "merchant" end)
    EM:RegisterForEvent("RTR_SummaryFence", EVENT_OPEN_FENCE, function() saleLocation = "fence" end)
    EM:RegisterForEvent("RTR_SaleReceipt", EVENT_SELL_RECEIPT, OnSaleReceipt)
    EM:RegisterForEvent("RTR_LaunderResult", EVENT_ITEM_LAUNDER_RESULT, OnLaunderResult)
    EM:RegisterForEvent("RTR_Inventory", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnInventorySlotUpdate)
    EM:RegisterForEvent("RTR_Collection", EVENT_ITEM_SET_COLLECTION_UPDATED, function()
        zo_callLater(function()
            if not RagsToRiches.SV.enabled then return end
            for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
                RefreshBoundItem(BAG_BACKPACK, slot)
            end
        end, 200)
    end)
    EM:RegisterForEvent("RTR_ContainerLoot", EVENT_LOOT_UPDATED, OnContainerLootUpdated)
    EM:RegisterForEvent("RTR_Store", EVENT_OPEN_STORE, function() merchantSessionOpen = true Gear.Merchant() ProcessMerchant() end)
    EM:RegisterForEvent("RTR_StoreClose", EVENT_CLOSE_STORE, function() merchantSessionOpen = false end)
    EM:RegisterForEvent("RTR_Fence", EVENT_OPEN_FENCE, ProcessFence)
    EM:RegisterForEvent("RTR_Crafting", EVENT_CRAFTING_STATION_INTERACT, OnCraftingStation)
    EM:RegisterForEvent("RTR_CraftingEnd", EVENT_END_CRAFTING_STATION_INTERACT, OnEndCraftingStation)
    zo_callLater(InstallDeconstructionHooks, 1000)
    zo_callLater(InstallInventoryReviewActions, 1000)
    zo_callLater(InstallResearchStatusIcons, 1000)
    zo_callLater(InstallFencePreviewHooks, 1000)

    Gear.Start()
    CreateSettings()
    InstallAccidentalTheftProtection()
    zo_callLater(function() CheckBackpackSpace(false) end, 1000)

    debugChat("RagsToRiches loaded.")
end

EM:RegisterForEvent("RTR_Loaded", EVENT_ADD_ON_LOADED, OnLoaded)
