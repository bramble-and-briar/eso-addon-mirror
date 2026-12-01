-- LibGuildWeekStats - guild history collection via LibHistoire
-- Categories: trader (sales), banked currency (donations, bids, refunds)

local lib = LibGuildWeekStats
local internal = lib.internal

local processors = {} -- [guildId][category] = processor
internal.processors = processors

local function AddMember(tbl, name, amount)
    local entry = tbl[name]
    if not entry then
        entry = { c = 0, v = 0 }
        tbl[name] = entry
    end
    entry.c = entry.c + 1
    entry.v = entry.v + amount
end

local function AddAmount(tbl, key, amount)
    tbl[key] = (tbl[key] or 0) + amount
end

---------------------------------------------------------------------------
-- Event processing
---------------------------------------------------------------------------

local function HandleTraderEvent(guildData, event)
    if event:GetEventType() ~= GUILD_HISTORY_TRADER_EVENT_ITEM_SOLD then return end
    local week = internal.GetWeekData(guildData, event:GetEventTimestampS(), true)
    if not week then return end

    local info = event:GetEventInfo()
    local price = info.price or 0
    local quantity = info.quantity or 1
    local tax = info.tax or 0
    if tax <= 0 then
        tax = zo_floor(price * 0.035) -- guild share, same as Master Merchant
    end

    local sales = week.sales
    sales.count = sales.count + 1
    sales.volume = sales.volume + price
    sales.tax = sales.tax + tax
    sales.items = sales.items + quantity

    local seller = internal.DecorateName(info.sellerDisplayName)
    local entry = sales.sellers[seller]
    if not entry then
        entry = { c = 0, v = 0, t = 0 }
        sales.sellers[seller] = entry
    end
    entry.c = entry.c + 1
    entry.v = entry.v + price
    entry.t = entry.t + tax

    if sales.buyers then
        sales.buyers[internal.DecorateName(info.buyerDisplayName)] = true
    end

    if info.itemLink and info.itemLink ~= "" then
        internal.AddSaleToCategories(sales, info.itemLink, quantity, price)
    end

    if info.itemLink and info.itemLink ~= "" and not week.compacted then
        local item = sales.itemsSold[info.itemLink]
        if not item then
            item = { c = 0, q = 0, v = 0 }
            sales.itemsSold[info.itemLink] = item
        end
        item.c = item.c + 1
        item.q = item.q + quantity
        item.v = item.v + price
    end
end

local function HandleCurrencyEvent(guildData, event)
    local info = event:GetEventInfo()
    if info.currencyType and info.currencyType ~= CURT_MONEY then return end
    local eventType = event:GetEventType()

    -- single bids are kept longer than the weekly statistics
    if eventType == GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_BID
        or eventType == GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_BID_REFUND
        or eventType == GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_PURCHASED then
        internal.RecordBidEvent(guildData, event, info)
    end

    local week = internal.GetWeekData(guildData, event:GetEventTimestampS(), true)
    if not week then return end

    local amount = info.amount or 0
    local kiosk = week.kiosk

    if eventType == GUILD_HISTORY_BANKED_CURRENCY_EVENT_DEPOSITED then
        week.donations.total = week.donations.total + amount
        week.donations.count = week.donations.count + 1
        AddMember(week.donations.members, internal.DecorateName(info.displayName), amount)
    elseif eventType == GUILD_HISTORY_BANKED_CURRENCY_EVENT_WITHDRAWN then
        week.withdrawals.total = week.withdrawals.total + amount
        week.withdrawals.count = week.withdrawals.count + 1
        AddMember(week.withdrawals.members, internal.DecorateName(info.displayName), amount)
    elseif eventType == GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_BID then
        AddAmount(kiosk.bids, internal.NormalizeName(info.kioskName) or "?", amount)
        kiosk.bidTotal = kiosk.bidTotal + amount
    elseif eventType == GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_BID_REFUND then
        AddAmount(kiosk.refunds, internal.NormalizeName(info.kioskName) or "?", amount)
        kiosk.refundTotal = kiosk.refundTotal + amount
    elseif eventType == GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_PURCHASED then
        AddAmount(kiosk.purchases, internal.NormalizeName(info.kioskName) or "?", amount)
        kiosk.purchaseTotal = kiosk.purchaseTotal + amount
    elseif eventType == GUILD_HISTORY_BANKED_CURRENCY_EVENT_HERALDRY_EDITED then
        week.heraldry = (week.heraldry or 0) + amount
    end
end

local CATEGORY_HANDLERS = {}
local CATEGORIES = {}

local function SetupCategories()
    if #CATEGORIES > 0 then return end
    CATEGORY_HANDLERS[GUILD_HISTORY_EVENT_CATEGORY_TRADER] = HandleTraderEvent
    CATEGORY_HANDLERS[GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY] = HandleCurrencyEvent
    CATEGORIES[1] = GUILD_HISTORY_EVENT_CATEGORY_TRADER
    CATEGORIES[2] = GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY
end

---------------------------------------------------------------------------
-- Update notification (throttled)
---------------------------------------------------------------------------
local pendingUpdates = {}

local function ScheduleUpdate(guildId)
    if pendingUpdates[guildId] then return end
    pendingUpdates[guildId] = true
    zo_callLater(function()
        pendingUpdates[guildId] = nil
        internal.FireCallbacks(lib.callback.DATA_UPDATED, guildId)
    end, 1000)
end
internal.ScheduleUpdate = ScheduleUpdate

---------------------------------------------------------------------------
-- Processors
---------------------------------------------------------------------------

local function StartProcessor(guildId, category)
    local guildData = internal.GetGuildData(guildId, true)
    local handler = CATEGORY_HANDLERS[category]
    if not guildData or not handler then return end

    local processor = LibHistoire:CreateGuildHistoryProcessor(guildId, category, lib.name)
    if not processor then
        internal.Warn("No cache for guild", guildId, "category", category)
        return
    end

    local key = tostring(category)
    local lastEventId = guildData.lastEventId[key]

    local function Process(event)
        local ok, err = pcall(handler, guildData, event)
        if not ok then
            internal.Warn("Error while processing an event", err)
        end
        ScheduleUpdate(guildId)
    end

    processor:SetNextEventCallback(function(event)
        local eventId = event:GetEventId()
        if lastEventId and eventId <= lastEventId then return end
        Process(event)
        lastEventId = eventId
        guildData.lastEventId[key] = eventId
    end)

    -- events that were inserted into a gap of the cache later on
    processor:SetMissedEventCallback(Process)

    processor:SetOnStopCallback(function(reason)
        internal.Debug("Processor stopped", guildId, category, reason)
    end)

    if lastEventId then
        processor:SetAfterEventId(lastEventId)
    else
        if category == GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY then
            -- read everything LibHistoire has, so the permanent bid log gets as much history as possible
            -- (bank gold only, few events)
            processor:SetAfterEventTime(0)
        else
            processor:SetAfterEventTime(internal.GetRetentionStart() - 1)
        end
    end

    if processor:Start() then
        processors[guildId] = processors[guildId] or {}
        processors[guildId][category] = processor
        internal.Debug("Processor started", guildId, category, lastEventId)
    end
end

function internal.StartGuild(guildId)
    if not internal.isReady or not internal.historyReady then return end
    SetupCategories()
    local guildData = internal.GetGuildData(guildId, true)
    if not guildData then return end

    if not guildData.collectStart then
        -- On the first start all data within the retention period can be read from the LibHistoire cache.
        -- It is only complete as far as LibHistoire has linked the history.
        guildData.collectStart = internal.GetRetentionStart()
    end

    internal.PruneGuildData(guildData)
    internal.RecordCurrentKiosk(guildId)

    for _, category in ipairs(CATEGORIES) do
        local running = processors[guildId] and processors[guildId][category]
        if not running or not running:IsRunning() then
            StartProcessor(guildId, category)
        end
    end
end

function internal.StopGuild(guildId)
    local list = processors[guildId]
    if not list then return end
    for category, processor in pairs(list) do
        if processor:IsRunning() then processor:Stop() end
        list[category] = nil
    end
    processors[guildId] = nil
end

function internal.StartAllGuilds()
    for i = 1, GetNumGuilds() do
        local guildId = GetGuildId(i)
        if lib:IsGuildEnabled(guildId) then
            internal.StartGuild(guildId)
        else
            internal.StopGuild(guildId)
        end
    end
end

--- Status of a guild cache (whether LibHistoire has the history without gaps)
--- @return table { [category] = { linked = bool|nil, processing = bool|nil, pending = number } }
function lib:GetGuildCollectionStatus(guildId)
    SetupCategories()
    local status = {}
    for _, category in ipairs(CATEGORIES) do
        local entry = {}
        if internal.historyReady then
            entry.linked = LibHistoire:IsCategoryLinked(guildId, category)
            entry.processing = LibHistoire:IsCategoryProcessing(guildId, category)
        end
        local processor = processors[guildId] and processors[guildId][category]
        if processor then
            entry.running = processor:IsRunning()
            entry.pending = processor:GetPendingEventMetrics()
        end
        status[category] = entry
    end
    return status
end

--- Discards the weekly statistics of a guild and reads the LibHistoire cache again.
--- The permanent bid log, the trader of each week and the bank snapshots are kept, because
--- LibHistoire may no longer have the older history. Bids read again are deduplicated by event id.
function lib:ResetGuildData(guildId)
    internal.StopGuild(guildId)
    local data = internal.GetGuildData(guildId, true)
    if not data then return end
    data.weeks = {}
    data.lastEventId = {}
    data.collectStart = nil
    if lib:IsGuildEnabled(guildId) then
        internal.StartGuild(guildId)
    end
    ScheduleUpdate(guildId)
end
