local Bank = {}
LeoTrainer.bank = Bank

local depositQueue = {}
local depositedCount = 0
local isDepositing = false
local bankOpen = false
local pendingMove = nil
local lastBankActivity = 0
local depositGeneration = 0
local EVENT_NAMESPACE = "LeoTrainerBank"

local IDLE_POLL_MS = 150
local IDLE_QUIET_MS = 500
local MOVE_DELAY_MS = 120
local MOVE_TIMEOUT_MS = 800
local MAX_RETRIES = 3

local function FindNextFreeBankSlot()
    local bankSlot = FindFirstEmptySlotInBag(BAG_BANK)
    if bankSlot then
        return BAG_BANK, bankSlot
    end

    if IsESOPlusSubscriber() then
        local subSlot = FindFirstEmptySlotInBag(BAG_SUBSCRIBER_BANK)
        if subSlot then
            return BAG_SUBSCRIBER_BANK, subSlot
        end
    end

    return nil, nil
end

local IDLE_BAGS = { BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_BACKPACK }
local BANK_BAGS = { BAG_BANK, BAG_SUBSCRIBER_BANK }

local function StopIdleWait()
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAMESPACE .. "IdlePoll")
    for _, bagId in ipairs(IDLE_BAGS) do
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAMESPACE .. "IdleWatch_" .. bagId, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    end
end

local function StopDepositQueue()
    depositGeneration = depositGeneration + 1
    StopIdleWait()
    if depositedCount > 0 then
        local label = depositedCount == 1 and "item" or "items"
        LeoTrainer.log("Deposited " .. depositedCount .. " " .. label .. ".")
        depositedCount = 0
    end
    depositQueue = {}
    pendingMove = nil
    isDepositing = false
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAMESPACE .. "DepositTick")
    for _, bagId in ipairs(BANK_BAGS) do
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAMESPACE .. "_" .. bagId, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    end
end

local function isSameBackpackItem(entry)
    if GetItemId(entry.sourceBag, entry.sourceSlot) == 0 then
        return false
    end
    if entry.uid and LeoTrainer.GetItemUniqueIdString then
        return LeoTrainer.GetItemUniqueIdString(entry.sourceBag, entry.sourceSlot) == entry.uid
    end
    return true
end

local ProcessNextDeposit

local function OnDepositTimeout()
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAMESPACE .. "DepositTick")
    if not isDepositing or not pendingMove or not bankOpen then return end

    local entry = pendingMove.entry
    pendingMove = nil

    -- If the same item is still in the backpack slot, ESO dropped or rate-limited the move; retry it
    if isSameBackpackItem(entry) and (entry.retries or 0) < MAX_RETRIES then
        entry.retries = (entry.retries or 0) + 1
        table.insert(depositQueue, 1, entry)
    end

    local gen = depositGeneration
    zo_callLater(function() ProcessNextDeposit(gen) end, 150)
end

local function OnBankSlotUpdated(_, bagId, slotId)
    if not isDepositing or not pendingMove then return end
    if bagId ~= pendingMove.destBag or slotId ~= pendingMove.destSlot then
        return
    end

    local entry = pendingMove.entry
    pendingMove = nil
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAMESPACE .. "DepositTick")

    if entry.uid and LeoTrainer.data and LeoTrainer.data.reservations and LeoTrainer.data.reservations[entry.uid] then
        LeoTrainer.data.reservations[entry.uid].inBank = true
    end

    depositedCount = depositedCount + 1

    local gen = depositGeneration
    zo_callLater(function() ProcessNextDeposit(gen) end, MOVE_DELAY_MS)
end

ProcessNextDeposit = function(gen)
    if not isDepositing or (gen and gen ~= depositGeneration) then
        return
    end

    if not bankOpen then
        StopDepositQueue()
        return
    end

    if pendingMove then return end

    if #depositQueue == 0 then
        StopDepositQueue()
        return
    end

    local destBag, destSlot = FindNextFreeBankSlot()
    if not destBag or not destSlot then
        LeoTrainer.log("Bank is full, stopping auto-deposit.")
        StopDepositQueue()
        return
    end

    local entry = table.remove(depositQueue, 1)
    if not entry then
        return
    end

    if not isSameBackpackItem(entry) then
        ProcessNextDeposit(depositGeneration)
        return
    end

    if (entry.retries or 0) == 0 then
        local itemLink = GetItemLink(entry.sourceBag, entry.sourceSlot, LINK_STYLE_BRACKETS)
        LeoTrainer.log("Depositing " .. itemLink)
    end

    pendingMove = {
        entry = entry,
        destBag = destBag,
        destSlot = destSlot,
    }

    -- Fallback timer in case a move is dropped or rate-limited and never fires a slot update
    EVENT_MANAGER:RegisterForUpdate(EVENT_NAMESPACE .. "DepositTick", MOVE_TIMEOUT_MS, OnDepositTimeout)

    if IsProtectedFunction("RequestMoveItem") then
        CallSecureProtected("RequestMoveItem", entry.sourceBag, entry.sourceSlot, destBag, destSlot, entry.stackCount)
    else
        RequestMoveItem(entry.sourceBag, entry.sourceSlot, destBag, destSlot, entry.stackCount)
    end
end

function Bank.StartDepositQueue(items)
    if not items or #items == 0 then return end

    for _, item in ipairs(items) do
        depositQueue[#depositQueue + 1] = item
    end

    if not isDepositing then
        isDepositing = true
        depositedCount = 0
        for _, bagId in ipairs(BANK_BAGS) do
            local ns = EVENT_NAMESPACE .. "_" .. bagId
            EVENT_MANAGER:RegisterForEvent(ns, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnBankSlotUpdated)
            EVENT_MANAGER:AddFilterForEvent(ns, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, bagId)
            EVENT_MANAGER:AddFilterForEvent(ns, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
        end
        ProcessNextDeposit(depositGeneration)
    end
end

local function ScanAndQueueBackpack()
    if not bankOpen or not LeoTrainer.research then return end

    local items = {}
    local bagSize = GetBagSize(BAG_BACKPACK)

    for slotIndex = 0, bagSize - 1 do
        if GetItemId(BAG_BACKPACK, slotIndex) ~= 0 then
            local uid = LeoTrainer.GetItemUniqueIdString and LeoTrainer.GetItemUniqueIdString(BAG_BACKPACK, slotIndex)
            local isReserved = uid and LeoTrainer.data and LeoTrainer.data.reservations and LeoTrainer.data.reservations[uid] ~= nil
            local itemLink = GetItemLink(BAG_BACKPACK, slotIndex, LINK_STYLE_BRACKETS)
            local craftSkill = LeoTrainer.research.GetResearchData(itemLink)

            if isReserved or (craftSkill and LeoTrainer.research.CanItemBeResearched(BAG_BACKPACK, slotIndex, itemLink, craftSkill)) then
                local _, stackCount = GetItemInfo(BAG_BACKPACK, slotIndex)
                items[#items + 1] = {
                    sourceBag = BAG_BACKPACK,
                    sourceSlot = slotIndex,
                    stackCount = stackCount or 1,
                    itemLink = itemLink,
                    uid = uid,
                }
            end
        end
    end

    if #items > 0 then
        Bank.StartDepositQueue(items)
    end
end

local function OnIdleWatchUpdate()
    lastBankActivity = GetGameTimeMilliseconds()
end

local function WaitForBankIdle()
    StopIdleWait()
    lastBankActivity = GetGameTimeMilliseconds()

    for _, bagId in ipairs(IDLE_BAGS) do
        local ns = EVENT_NAMESPACE .. "IdleWatch_" .. bagId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnIdleWatchUpdate)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, bagId)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
    end

    EVENT_MANAGER:RegisterForUpdate(EVENT_NAMESPACE .. "IdlePoll", IDLE_POLL_MS, function()
        if not bankOpen then
            StopIdleWait()
            return
        end
        if GetGameTimeMilliseconds() - lastBankActivity >= IDLE_QUIET_MS then
            StopIdleWait()
            ScanAndQueueBackpack()
        end
    end)
end

function Bank.OnOpenBank(_, bankBag)
    if bankBag ~= BAG_BANK then
        return
    end

    if not LeoTrainer.settings or not LeoTrainer.settings.bank or not LeoTrainer.settings.bank.autoDeposit then
        return
    end

    bankOpen = true
    WaitForBankIdle()
end

function Bank.OnCloseBank()
    bankOpen = false
    StopDepositQueue()
end

function Bank.Initialize()
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_OPEN_BANK, Bank.OnOpenBank)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_CLOSE_BANK, Bank.OnCloseBank)
end