-- GuildSalesLedgerCaptureActions.lua: reading the guilds' trader history into the ledger.
--
-- Two parts. Reading: whenever the game says a guild's trader history changed (the player paged
-- through it, the game pushed new sales, a request of this add-on was answered), whatever the
-- game holds and the ledger has not read is read, a slice every 100 ms, newest first. Fetching:
-- the game is asked for each guild's recent history, one guild and one request at a time, the way
-- the History screen's "Show More" asks; the answers arrive as history changes and are read by
-- the first part. (Fetch history, a switch, and Fetch back, a slider, through 0.37.3, are fixed:
-- on, and GSL.Fixed.fetchDays back at most. The lean pass, 2026-12-07; the owner: "the stuff that
-- I'm using should just be the default for now unless I ask for it to be configurable".)
--
-- Nothing runs in the first 20 s after entering the world, when every add-on is at work, and
-- nothing is read while add-on memory is short: a sale of an item the game has not been asked
-- about in this run costs memory that is not given back (ItemActions).
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local Item = GSL.Item
local Store = GSL.Store
local CaptureUtils = GSL.CaptureUtils
local Query = GSL.Query

local Capture = {}

local UPDATE_NAME = GSL.name .. "_Capture"
local SLICE_INTERVAL_MS = 100
local SLICE_BUDGET_MS = 3
local SLICE_MAX_EVENTS = 100
local SETTLE_MS = 20000
local POOL_WAIT_MB = 80       -- add-on memory, all add-ons together, from which reading waits: the game switches them off at 90
-- Entering the world starts a fetch only this long after the last one, UI loads and runs of the
-- game between included (the time is kept with the ledger): the game holds 30 days of a guild's
-- history, so nothing is lost by asking seldom, and what it holds already is read at every arrival.
local FETCH_EVERY_S = 3 * 3600
local FETCH_WAIT_MS = 90000   -- a request without an answer for this long is given up
local FETCH_MAX_ASKS = 400    -- requests per guild per fetch
local FETCH_MAX_IDLE = 5      -- "nothing to wait for" answers in a row before a guild is left
local FETCH_ASK_GAP_MS = 500

local REQUEST_FUNCTIONS = { "CreateGuildHistoryRequest", "RequestMoreGuildHistoryEvents", "IsGuildHistoryRequestComplete", "DestroyGuildHistoryRequest" }

local category = nil      -- GUILD_HISTORY_EVENT_CATEGORY_TRADER
local me = ""             -- the player's account, as CaptureUtils.Account writes one
local dirty = {}          -- guild id -> true: its history may hold something unread
local passes = {}         -- guild id -> { seen, stored, slices, startedMs } while a guild is being read
local stepping = false
local waiting = false     -- reading waits for add-on memory
local readyAtMs = nil     -- game clock from which slices may run; nil before the world is entered
local settledOnce = false

local fetch = { queue = {}, current = nil, lastStartedS = 0, state = "not started" }
local fetchTally = {}     -- guild id -> what a fetch of it brought, until its one line is logged

local function NowMs()
    return GetGameTimeMilliseconds()
end

---The player's guilds, each with a record in the ledger.
---@return integer[] guild ids
local function CurrentGuilds()
    local ids = {}
    for index = 1, GetNumGuilds() do
        local guildId = GetGuildId(index)
        if guildId and guildId ~= 0 then
            Store.Guild(guildId, GetGuildName(guildId))
            ids[#ids + 1] = guildId
        end
    end
    return ids
end

-- ---------------------------------------------------------------- reading

---Read one slice of a guild's unread history.
---@param guildId integer
---@return boolean finished nothing unread is left
local function ReadSlice(guildId)
    local numEvents = GetNumGuildHistoryEvents(guildId, category) or 0
    if numEvents <= 0 then
        return true
    end
    local function IdAt(position)
        return GetGuildHistoryEventId(guildId, category, position)
    end
    local numRanges = 0
    if type(rawget(_G, "GetNumGuildHistoryEventRanges")) == "function" and type(rawget(_G, "GetGuildHistoryEventRangeInfo")) == "function" then
        numRanges = GetNumGuildHistoryEventRanges(guildId, category) or 0
    end
    local held, fromGame = CaptureUtils.HeldRanges(numRanges, function(index)
        local _newestTime, _oldestTime, newestId, oldestId = GetGuildHistoryEventRangeInfo(guildId, category, index)
        return newestId, oldestId
    end, numEvents, IdAt)
    local pass = passes[guildId]
    if not pass then
        Store.Guild(guildId, GetGuildName(guildId))
        pass = { seen = 0, stored = 0, slices = 0, startedMs = NowMs(), numEvents = numEvents, numRanges = #held, fromGame = fromGame }
        passes[guildId] = pass
    end
    local lo, hi = CaptureUtils.NextStretch(held, Store.Ranges(guildId))
    if not lo then
        return true
    end

    local position = CaptureUtils.FirstAtOrBelow(numEvents, IdAt, hi)
    local deadlineMs = NowMs() + SLICE_BUDGET_MS
    -- As far back as the sales' lines are kept (90 days: StoreUtils.KEEP_DAYS); the Keep setting
    -- is no longer read (the storage rework: what is older than 3 days is folded into lines).
    local cutoff = GetTimeStamp() - StoreUtils.KEEP_DAYS * 86400
    local foldBefore = GetTimeStamp() - StoreUtils.SINGLE_DAYS * 86400
    local records, times = {}, {}
    local old = 0       -- sales older than 3 days: folded into their lines soon after (Query.FoldSoon), not left single until the daily pass
    local lastId, seen, wholeStretch = nil, 0, false
    while true do
        if position > numEvents then
            wholeStretch = true
            break
        end
        local eventId, time, _redacted, _eventType, seller, buyer, link, quantity, price = GetGuildHistoryTraderEventInfo(guildId, position)
        if not eventId or eventId <= 0 then
            GSL.Count("unreadableEvents")
            break
        end
        if eventId < lo then
            wholeStretch = true
            break
        end
        local key, itemId = StoreUtils.KeyOfLink(link)
        -- What the player bought himself in a guild of his is no sale to price by: he buys what
        -- is under the price, so it would pull every average down (three sold at 100,000 and one
        -- bought at 40,000 read as 85,000) and count toward how fast the item sells. Left out
        -- since 0.20.1 (the user, 2026-12-05: "I don't know if the price should be considered as
        -- a legitimate sale. Probably not"); the ones kept before that age out with Keep.
        if key and me ~= "" and buyer ~= nil and CaptureUtils.Account(buyer) == me then
            GSL.Count("ownPurchasesLeftOut")
            key = nil
            -- Still no sale in the ledger; but his purchase, into his journal of his own trades (gsl-trades, card 4): by its
            -- event id, so one read again is taken once, and one caught live at the trader is that one (TradesActions).
            if GSL.Trades and (quantity or 0) > 0 and (price or 0) > 0 and (time or 0) >= GetTimeStamp() - GSL.TradesUtils.KEEP_DAYS * 86400 then
                GSL.SafeCall("TradesOwnPurchase", GSL.Trades.HistoryPurchase, guildId, eventId, link, quantity, price, time)
            end
        end
        if key and (quantity or 0) > 0 and (price or 0) > 0 and (time or 0) >= cutoff then
            -- An item the ledger holds under the link's own key is that item, and the game is not
            -- asked. Any other is new or a set piece in one of its traits: the game says which.
            local item = Store.FindItem(key, itemId)
            if not item then
                key, itemId = Item.KeyOfLink(link)
                item = Store.FindItem(key, itemId)
            end
            if not item then
                item = Store.AddItem(key, GetItemLinkDisplayQuality(link) or 0, Item.NameOfLink(link))
            end
            local flag = (me ~= "" and CaptureUtils.Account(seller) == me) and 1 or 0
            local listedAt, fair = nil, nil
            if flag == 1 and GSL.Listed then
                -- The player's own sale: the listing it was is gone from that guild's store. When that listing was put
                -- up and the Fair Price it was posted with, where it was one kept, go with the sale into the journal.
                local ok
                ok, listedAt, fair = GSL.SafeCall("ListedOwnSale", GSL.Listed.OnOwnSale, guildId, key, quantity, price, time)
                if not ok then
                    listedAt, fair = nil, nil       -- (SafeCall answers false and the error: no figure of it)
                end
            end
            if flag == 1 and GSL.Trades then
                -- And into his journal of his own trades, by its event id: a sale read again is taken once there.
                -- Named from the ledger's item list (no lookup by link).
                local _key, quality, name = Store.Item(item)
                GSL.SafeCall("TradesOwnSale", GSL.Trades.OwnSale, guildId, eventId, key, quantity, price, time, quality, name, fair, listedAt)
            end
            -- Written in the packed form (the storage rework), and counted as it reads back.
            local record, said = StoreUtils.EncodePackedSale(item, quantity, price, time, flag)
            if said then
                GSL.Log("a sale of %s in guild %s: its %s is past what a sale holds: %s", tostring(key), tostring(guildId), said, record and "kept at the limit" or "refused")
            end
            if record then
                records[#records + 1] = record
                times[#times + 1] = StoreUtils.SaleMinute(time)
                StoreUtils.EachSale(record, Query.OnSaleAdded)
                if time < foldBefore then
                    old = old + 1
                end
            end
        end
        lastId = eventId
        seen = seen + 1
        position = position + 1
        if seen >= SLICE_MAX_EVENTS or NowMs() >= deadlineMs then
            break
        end
    end

    Store.AppendSales(guildId, records, times)
    if old > 0 then
        Query.FoldSoon()
    end
    if wholeStretch then
        Store.AddRange(guildId, lo, hi)
    elseif lastId then
        Store.AddRange(guildId, lastId, hi)
    end
    pass.seen, pass.stored, pass.slices = pass.seen + seen, pass.stored + #records, pass.slices + 1
    -- A slice that read nothing and closed nothing would come back forever.
    return seen == 0 and not wholeStretch
end

---One line for a whole fetch of a guild, once the fetch has ended and its last answer is read.
local function LogFetch(guildId)
    local tally = fetchTally[guildId]
    fetchTally[guildId] = nil
    local record = Store.Record(guildId)
    GSL.Log("fetch %s: %s after %d request(s), %d s; the game holds %d event(s) (%d before) in %s range(s)%s; %d event(s) read, %d sale(s) kept; ledger %d sale(s)",
        record and record.name or tostring(guildId), tally.ended, tally.asks, tally.seconds, GetNumGuildHistoryEvents(guildId, category) or 0, tally.before,
        tostring(tally.numRanges or "?"), tally.fromGame == false and " (it names none: taken as one)" or "", tally.seen, tally.stored, record and record.n or 0)
end

local function FinishPass(guildId)
    local pass = passes[guildId]
    passes[guildId] = nil
    Query.RefreshStatsIfOld()
    local tally = fetchTally[guildId]
    if tally then
        -- Readings during a fetch are summed into the fetch's line.
        if pass then
            tally.seen, tally.stored = tally.seen + pass.seen, tally.stored + pass.stored
            tally.numRanges, tally.fromGame = pass.numRanges, pass.fromGame
        end
        if tally.ended then
            LogFetch(guildId)
        end
        return
    end
    if not pass then
        return
    end
    local record = Store.Record(guildId)
    if pass.seen > 0 then
        GSL.Log("read %s: %d event(s) read, %d sale(s) kept, %d slice(s), %d ms; the game holds %d event(s) in %d range(s)%s; ledger %d sale(s)",
            record and record.name or tostring(guildId), pass.seen, pass.stored, pass.slices, NowMs() - pass.startedMs, pass.numEvents, pass.numRanges,
            pass.fromGame and "" or " (it names no ranges: taken as one)", record and record.n or 0)
    end
end

local function Step()
    if not readyAtMs or NowMs() < readyAtMs then
        return
    end
    local guildId = next(dirty)
    if not guildId then
        EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
        stepping = false
        Capture.WentIdle()
        return
    end
    local used = GSL.PoolMb()
    if used and used >= POOL_WAIT_MB then
        if not waiting then
            waiting = true
            GSL.Log("reading waits: add-on memory is at %d MB", math.floor(used))
        end
        return
    end
    waiting = false
    local ok, finished = GSL.SafeCall("ReadSlice", ReadSlice, guildId)
    if not ok or finished then
        dirty[guildId] = nil
        FinishPass(guildId)
    end
end

---A guild's history may hold something the ledger has not read.
---@param guildId integer
function Capture.MarkDirty(guildId)
    dirty[guildId] = true
    if not stepping then
        stepping = true
        EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, SLICE_INTERVAL_MS, GSL.Guard("CaptureStep", Step))
    end
end

-- ---------------------------------------------------------------- fetching

---@return boolean supported the game's history requests can be made from an add-on here
---@return string|nil reason
local function RequestSupport()
    local isPrivate, isProtected = rawget(_G, "IsPrivateFunction"), rawget(_G, "IsProtectedFunction")
    for _, name in ipairs(REQUEST_FUNCTIONS) do
        -- Asked before the function is touched: indexing a private function is itself an error.
        if type(isPrivate) == "function" and isPrivate(name) then
            return false, name .. " is private"
        end
        if type(isProtected) == "function" and isProtected(name) then
            return false, name .. " is protected"
        end
        if type(rawget(_G, name)) ~= "function" then
            return false, name .. " is missing"
        end
    end
    return true, nil
end

local FetchNext, Ask

local function EndCurrent(text)
    local current = fetch.current
    if not current then
        return
    end
    fetch.current = nil
    local guildId = current.guildId
    local tally = fetchTally[guildId]
    if tally then
        tally.ended, tally.asks, tally.seconds, tally.before = text, current.asks, math.floor((NowMs() - current.startedMs) / 1000), current.before
        if not dirty[guildId] and not passes[guildId] then
            LogFetch(guildId)
        end
    end
    GSL.SafeCall("DestroyRequest", DestroyGuildHistoryRequest, current.requestId)
    FetchNext()
end

local function QueueAsk(current, delayMs)
    if current.askQueued then
        return
    end
    current.askQueued = true
    zo_callLater(GSL.Guard("FetchAsk", function()
        current.askQueued = false
        if fetch.current == current then
            Ask()
        end
    end), delayMs)
end

Ask = function()
    local current = fetch.current
    if not current then
        return
    end
    if IsGuildHistoryRequestComplete(current.requestId) then
        return EndCurrent("complete")
    end
    if current.asks >= FETCH_MAX_ASKS then
        return EndCurrent("stopped at the request limit")
    end
    current.asks = current.asks + 1
    local asks = current.asks
    local QUEUE_IF_ON_COOLDOWN = true
    local readyState = RequestMoreGuildHistoryEvents(current.requestId, QUEUE_IF_ON_COOLDOWN)
    if readyState == GUILD_HISTORY_DATA_READY_STATE_INVALID_REQUEST then
        return EndCurrent("the game refused the request")
    end
    if readyState == GUILD_HISTORY_DATA_READY_STATE_READY then
        -- Nothing to wait for: look again shortly, a few times.
        current.idle = current.idle + 1
        if current.idle >= FETCH_MAX_IDLE then
            return EndCurrent("nothing more came")
        end
        return QueueAsk(current, 2 * FETCH_ASK_GAP_MS)
    end
    -- Sent, or queued behind the game's cooldown: the answer arrives as a history change.
    zo_callLater(GSL.Guard("FetchWait", function()
        if fetch.current == current and current.asks == asks then
            EndCurrent("no answer")
        end
    end), FETCH_WAIT_MS)
end

FetchNext = function()
    local guildId = table.remove(fetch.queue, 1)
    if not guildId then
        fetch.state = "last fetch finished"
        Capture.WentIdle()
        return
    end
    local now = GetTimeStamp()
    local oldest = now - GSL.Fixed.fetchDays * 86400
    local newestHeld = Store.NewestTime(guildId)
    if newestHeld and newestHeld > oldest then
        oldest = newestHeld
    end
    local requestId = CreateGuildHistoryRequest(guildId, category, now, oldest)
    if not requestId or requestId == 0 then
        GSL.Log("fetch guild %s: the game gave no request", tostring(guildId))
        return FetchNext()
    end
    fetch.current = { guildId = guildId, requestId = requestId, asks = 0, idle = 0, startedMs = NowMs(), before = GetNumGuildHistoryEvents(guildId, category) or 0 }
    fetchTally[guildId] = { seen = 0, stored = 0 }
    fetch.state = "fetching"
    Ask()
end

---Ask the game for every guild's recent trader history.
---@param reason string
---@return boolean started
function Capture.StartFetch(reason)
    if fetch.current or #fetch.queue > 0 then
        return false
    end
    local supported, why = RequestSupport()
    if not supported then
        fetch.state = "this client does not let an add-on ask for history (" .. tostring(why) .. "): page through Guild > History > Sales and it is read"
        GSL.Log("fetch not started: %s", fetch.state)
        return false
    end
    fetch.lastStartedS = GetTimeStamp()
    Store.SetFetchedAt(fetch.lastStartedS)
    fetch.queue = CurrentGuilds()
    GSL.Log("fetch started (%s): %d guild(s), %s back at most", reason, #fetch.queue, GSL.QueryUtils.Span(GSL.Fixed.fetchDays * 86400))
    FetchNext()
    return true
end

-- ---------------------------------------------------------------- events

local function OnHistoryUpdated(_event, guildId, eventCategory)
    if eventCategory ~= category then
        return
    end
    GSL.Count("historyUpdates")
    Capture.MarkDirty(guildId)
    local current = fetch.current
    if current and current.guildId == guildId then
        current.idle = 0
        QueueAsk(current, FETCH_ASK_GAP_MS)
    end
end

---The arrival is over: read what the game holds, and fetch where it is time.
local function OnSettled()
    local guildIds = CurrentGuilds()
    if not settledOnce then
        settledOnce = true
        Query.Upkeep()
        -- Not where they were read already this UI load (the Market, opened at once, reads them first).
        Query.RefreshStatsIfOld("UI load")
    end
    for _, guildId in ipairs(guildIds) do
        Capture.MarkDirty(guildId)
    end
    local sinceS = GetTimeStamp() - math.max(fetch.lastStartedS, Store.FetchedAt())
    if sinceS >= FETCH_EVERY_S then
        Capture.StartFetch("entered the world")
    else
        GSL.Log("no fetch on entering the world: the last one was %s, the next is due %s after it", GSL.QueryUtils.Ago(sinceS), GSL.QueryUtils.Span(FETCH_EVERY_S))
    end
end

local function OnPlayerActivated()
    readyAtMs = NowMs() + SETTLE_MS
    zo_callLater(GSL.Guard("CaptureSettled", OnSettled), SETTLE_MS)
end

---@return boolean idle the arrival has settled, no guild's history waits to be read and no fetch is under way
function Capture.Idle()
    return settledOnce and readyAtMs ~= nil and NowMs() >= readyAtMs and next(dirty) == nil and fetch.current == nil and #fetch.queue == 0
end

---Nothing is left to read or fetch: the journal's backfill (BackfillActions), which walks only then, is told.
function Capture.WentIdle()
    if GSL.Backfill and Capture.Idle() then
        GSL.SafeCall("BackfillKick", GSL.Backfill.Kick)
    end
end

---Read what the game holds now and, where an add-on may, ask it for more (the settings button).
function Capture.Now()
    readyAtMs = readyAtMs and math.min(readyAtMs, NowMs()) or NowMs()
    for _, guildId in ipairs(CurrentGuilds()) do
        Capture.MarkDirty(guildId)
    end
    Capture.StartFetch("asked")
end

---@return string what fetching is doing
function Capture.StateText()
    local current = fetch.current
    if current then
        local record = Store.Record(current.guildId)
        return GSL.Fmt("fetching %s (request %d), %d guild(s) to go", record and record.name or tostring(current.guildId), current.asks, #fetch.queue)
    end
    return fetch.state
end

---Register for the game's events, once the saved variables are loaded.
---@return boolean ready
function Capture.Initialize()
    category = rawget(_G, "GUILD_HISTORY_EVENT_CATEGORY_TRADER")
    local historyEvent = rawget(_G, "EVENT_GUILD_HISTORY_CATEGORY_UPDATED")
    if not category or not historyEvent or type(rawget(_G, "GetGuildHistoryTraderEventInfo")) ~= "function" then
        fetch.state = "this client has no guild history for add-ons"
        return false
    end
    me = CaptureUtils.Account(GetDisplayName())
    EVENT_MANAGER:RegisterForEvent(GSL.name .. "_History", historyEvent, GSL.Guard("HistoryUpdated", OnHistoryUpdated))
    EVENT_MANAGER:RegisterForEvent(GSL.name .. "_CaptureActivated", EVENT_PLAYER_ACTIVATED, GSL.Guard("CaptureActivated", OnPlayerActivated))
    return true
end

GSL.Capture = Capture

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("CaptureActions")
end
