-- LibGuildWeekStats - guild bank snapshot
-- When the guild bank is opened, the total value of all stored items is calculated.

local lib = LibGuildWeekStats
local internal = lib.internal

local snapshotRunning = false
local snapshotCounter = 0

--- Takes a snapshot of the currently opened guild bank (asynchronous).
--- callback(guildId, snapshot) is called when done.
function lib:TakeBankSnapshot(callback)
    if snapshotRunning then return false end
    local guildId = GetSelectedGuildBankId()
    if not guildId or guildId == 0 then return false end
    if not self:IsGuildEnabled(guildId) then return false end

    local slots = {}
    local slotIndex = ZO_GetNextBagSlotIndex(BAG_GUILDBANK)
    while slotIndex do
        local itemLink = GetItemLink(BAG_GUILDBANK, slotIndex)
        if itemLink and itemLink ~= "" then
            local _, stack = GetItemInfo(BAG_GUILDBANK, slotIndex)
            slots[#slots + 1] = { link = itemLink, qty = stack or 1 }
        end
        slotIndex = ZO_GetNextBagSlotIndex(BAG_GUILDBANK, slotIndex)
    end

    snapshotRunning = true
    snapshotCounter = snapshotCounter + 1
    local snapshot = {
        time = GetTimeStamp(),
        stacks = #slots,
        items = 0,
        value = 0,
        unpriced = 0,
        gold = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_GUILD_BANK),
        sources = {},
    }

    local task = LibAsync:Create(lib.name .. "BankSnapshot" .. snapshotCounter)
    task:For(1, #slots):Do(function(i)
        local slot = slots[i]
        local price, source = lib:GetItemPrice(slot.link)
        snapshot.items = snapshot.items + slot.qty
        snapshot.value = snapshot.value + price * slot.qty
        if price <= 0 then snapshot.unpriced = snapshot.unpriced + 1 end
        snapshot.sources[source] = (snapshot.sources[source] or 0) + 1
    end):Then(function()
        snapshotRunning = false
        snapshot.value = zo_floor(snapshot.value)
        local data = internal.GetGuildData(guildId, true)
        table.insert(data.bankSnapshots, snapshot)
        internal.PruneGuildData(data)
        internal.FireCallbacks(lib.callback.BANK_SNAPSHOT, guildId, snapshot)
        if callback then callback(guildId, snapshot) end
    end)
    return true
end

--- Latest guild bank snapshot of a guild (or nil)
function lib:GetLatestBankSnapshot(guildId)
    local data = internal.GetGuildData(guildId, false)
    if not data or #data.bankSnapshots == 0 then return nil end
    return data.bankSnapshots[#data.bankSnapshots]
end

--- Latest snapshot before a point in time (e.g. the end of a week)
function lib:GetBankSnapshotBefore(guildId, timestamp)
    local data = internal.GetGuildData(guildId, false)
    if not data then return nil end
    local best
    for _, snapshot in ipairs(data.bankSnapshots) do
        if snapshot.time < timestamp and (not best or snapshot.time > best.time) then
            best = snapshot
        end
    end
    return best
end

function internal.InitializeBankSnapshots()
    EVENT_MANAGER:RegisterForEvent(lib.name .. "Bank", EVENT_GUILD_BANK_ITEMS_READY, function()
        if internal.autoBankSnapshot == false then return end
        -- wait a moment until all slots are filled
        zo_callLater(function() lib:TakeBankSnapshot() end, 1500)
    end)
end

--- Turns the automatic snapshot when opening the guild bank on or off (default: on)
function lib:SetAutoBankSnapshot(enabled)
    internal.autoBankSnapshot = enabled ~= false
end
