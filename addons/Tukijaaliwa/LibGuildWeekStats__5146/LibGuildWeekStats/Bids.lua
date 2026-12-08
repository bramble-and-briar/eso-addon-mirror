-- LibGuildWeekStats - trader bids
-- Stores every single bid and determines which bids were successful.
--
-- Award rules (per guild and bidding week):
--   1. Bids are evaluated by amount, the highest first.
--   2. On equal amounts the earlier bid wins.
--   3. As soon as a bid succeeds, all following bids are no longer evaluated.
--      Whether they would have succeeded cannot be known.
-- At the trader flip all unsuccessful (lost or not evaluated) bids are refunded.
--
-- The bid log is permanent: LibHistoire only keeps the guild history for a limited time
-- (30 days by default), so every bid, refund and direct hire is copied into our own saved data
-- and never pruned. A few bids per week take very little space.

local lib = LibGuildWeekStats
local internal = lib.internal

local WEEK = lib.SECONDS_PER_WEEK
-- refunds arrive shortly after the flip, so they belong to the bidding week before
local REFUND_LOOKBACK = 6 * 3600
-- how long after the flip we wait for refunds before deciding on a result
local REFUND_GRACE = 3 * 3600

lib.BID_STATUS_WON = "won"               -- successful
lib.BID_STATUS_LOST = "lost"             -- evaluated, but outbid
lib.BID_STATUS_NOT_EVALUATED = "skipped" -- not evaluated because a higher bid won
lib.BID_STATUS_OPEN = "open"             -- bidding is still running
lib.BID_STATUS_PENDING = "pending"       -- flip is over, refunds not read yet
lib.BID_STATUS_UNKNOWN = "unknown"       -- not enough data for a definite result

local function GetBidLogEntry(guildData, timestamp, create)
    guildData.bidLog = guildData.bidLog or {}
    local key, startTime = lib:GetWeekKey(timestamp)
    local entry = guildData.bidLog[key]
    if not entry and create then
        entry = { start = startTime, bids = {}, refunds = {}, purchases = {} }
        guildData.bidLog[key] = entry
    end
    return entry, key
end

local function ContainsId(list, eventId)
    if not eventId then return false end
    for i = 1, #list do
        if list[i].id == eventId then return true end
    end
    return false
end

--- Called by the collector for every bank gold event.
function internal.RecordBidEvent(guildData, event, info)
    local eventType = event:GetEventType()
    local timestamp = event:GetEventTimestampS()
    local eventId = event:GetEventId()
    local record = {
        id = eventId,
        t = timestamp,
        k = internal.NormalizeName(info.kioskName) or "?",
        a = info.amount or 0,
    }

    if eventType == GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_BID then
        local entry = GetBidLogEntry(guildData, timestamp, true)
        if not entry or ContainsId(entry.bids, eventId) then return end
        record.n = internal.DecorateName(info.displayName)
        entry.bids[#entry.bids + 1] = record
    elseif eventType == GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_BID_REFUND then
        local entry = GetBidLogEntry(guildData, timestamp - REFUND_LOOKBACK, true)
        if not entry or ContainsId(entry.refunds, eventId) then return end
        entry.refunds[#entry.refunds + 1] = record
    elseif eventType == GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_PURCHASED then
        -- direct hire in week X = trader for week X, stored with bidding week X-1
        local entry = GetBidLogEntry(guildData, timestamp - WEEK, true)
        if not entry or ContainsId(entry.purchases, eventId) then return end
        record.n = internal.DecorateName(info.displayName)
        entry.purchases[#entry.purchases + 1] = record
    end
end


---------------------------------------------------------------------------
-- Analysis
---------------------------------------------------------------------------

local function BidOrder(a, b)
    if a.amount ~= b.amount then return a.amount > b.amount end
    if a.time ~= b.time then return a.time < b.time end
    return (a.id or 0) < (b.id or 0)
end

-- Assigns every refund to a bid: first same trader and amount,
-- then same trader, then same amount.
local function MatchRefunds(bids, refunds)
    local function TryMatch(refund, sameKiosk, sameAmount)
        local refundKey = internal.NormalizeKey(refund.k)
        for _, bid in ipairs(bids) do
            if not bid.refunded then
                local kioskOk = not sameKiosk or internal.NormalizeKey(bid.kiosk) == refundKey
                local amountOk = not sameAmount or bid.amount == refund.a
                if kioskOk and amountOk then
                    bid.refunded = true
                    return true
                end
            end
        end
        return false
    end
    local unmatched = 0
    for _, refund in ipairs(refunds) do
        if not TryMatch(refund, true, true) and not TryMatch(refund, true, false) and not TryMatch(refund, false, true) then
            unmatched = unmatched + 1
        end
    end
    return unmatched
end

local function KioskMatches(a, b)
    if not a or not b then return false end
    local npcA = lib:SplitKioskName(a)
    local npcB = lib:SplitKioskName(b)
    return internal.NormalizeKey(npcA) == internal.NormalizeKey(npcB)
end

--- Analyzes one bidding week.
local function AnalyzeWeek(guildData, key, entry, now)
    local startTime, endTime = entry.start, entry.start + WEEK
    local traderWeekKey = lib:GetWeekKey(endTime + 3600)
    local week = {
        weekKey = key,
        startTime = startTime,
        endTime = endTime,
        traderWeekKey = traderWeekKey,
        bids = {},
        purchases = {},
        totalBid = 0,
        wonKiosk = nil,
        cost = 0,
        status = nil,
    }

    for _, raw in ipairs(entry.bids) do
        week.bids[#week.bids + 1] = {
            id = raw.id, time = raw.t, kiosk = raw.k, amount = raw.a, bidder = raw.n,
        }
        week.totalBid = week.totalBid + raw.a
    end
    for _, raw in ipairs(entry.purchases) do
        week.purchases[#week.purchases + 1] = { time = raw.t, kiosk = raw.k, amount = raw.a, bidder = raw.n }
    end
    table.sort(week.bids, BidOrder)
    for rank, bid in ipairs(week.bids) do bid.rank = rank end

    local bids = week.bids
    if now < endTime then
        for _, bid in ipairs(bids) do bid.status = lib.BID_STATUS_OPEN end
        week.status = lib.BID_STATUS_OPEN
        return week
    end

    week.unmatchedRefunds = MatchRefunds(bids, entry.refunds)
    local actualTrader = guildData.kioskByWeek and guildData.kioskByWeek[traderWeekKey]
    week.actualTrader = actualTrader

    -- winner = first bid without refund in evaluation order
    local winnerIndex
    local unrefunded = 0
    for i, bid in ipairs(bids) do
        if not bid.refunded then
            unrefunded = unrefunded + 1
            winnerIndex = winnerIndex or i
        end
    end

    -- several bids without refund: refunds are still missing -> decide using the actual trader
    if unrefunded > 1 then
        local matchIndex
        for i, bid in ipairs(bids) do
            if KioskMatches(bid.kiosk, actualTrader) then
                matchIndex = i
                break
            end
        end
        if matchIndex then
            winnerIndex = matchIndex
        elseif now < endTime + REFUND_GRACE then
            for _, bid in ipairs(bids) do bid.status = lib.BID_STATUS_PENDING end
            week.status = lib.BID_STATUS_PENDING
            return week
        else
            for _, bid in ipairs(bids) do
                bid.status = bid.refunded and lib.BID_STATUS_LOST or lib.BID_STATUS_UNKNOWN
            end
            week.status = lib.BID_STATUS_UNKNOWN
            return week
        end
    end

    -- exactly one bid without refund, but it does not match the actual trader:
    -- either refunds are still missing or the history has a gap.
    if winnerIndex and actualTrader and not KioskMatches(bids[winnerIndex].kiosk, actualTrader) and #week.purchases == 0 then
        local status = (now < endTime + REFUND_GRACE) and lib.BID_STATUS_PENDING or lib.BID_STATUS_UNKNOWN
        for _, bid in ipairs(bids) do
            bid.status = bid.refunded and lib.BID_STATUS_LOST or status
        end
        week.status = status
        return week
    elseif winnerIndex and not actualTrader and #entry.refunds == 0 and now < endTime + REFUND_GRACE and #bids > 1 then
        for _, bid in ipairs(bids) do bid.status = lib.BID_STATUS_PENDING end
        week.status = lib.BID_STATUS_PENDING
        return week
    end

    if winnerIndex then
        for i, bid in ipairs(bids) do
            if i < winnerIndex then
                bid.status = lib.BID_STATUS_LOST
            elseif i == winnerIndex then
                bid.status = lib.BID_STATUS_WON
            else
                bid.status = lib.BID_STATUS_NOT_EVALUATED
            end
        end
        local winner = bids[winnerIndex]
        week.wonKiosk = winner.kiosk
        week.cost = winner.amount
        week.status = lib.BID_STATUS_WON
    elseif #bids > 0 then
        for _, bid in ipairs(bids) do bid.status = lib.BID_STATUS_LOST end
        week.status = lib.BID_STATUS_LOST
    end

    if #week.purchases > 0 then
        local purchase = week.purchases[1]
        week.purchasedKiosk = purchase.kiosk
        week.purchaseCost = purchase.amount
    end
    return week
end

local function NewTraderStats(name)
    local npc, place = lib:SplitKioskName(name)
    local location = lib:GetKioskLocation(name)
    return {
        key = internal.NormalizeKey(npc or name),
        name = npc or name,
        fullName = name,
        location = location or place,
        bids = 0, won = 0, lost = 0, notEvaluated = 0, open = 0, unknown = 0,
        -- only bids with a known result say something about the price
        minWon = nil, maxWon = nil, maxLost = nil,
        -- the newest bid with a known result: { amount, status, time, weekStart }
        lastResult = nil,
        lastBidTime = 0,
    }
end

--- Complete bid analysis of a guild over the whole recorded history.
--- @return table { weeks = { ... newest first }, traders = { ... by number of bids }, totals = {...}, firstWeekStart = timestamp|nil }
function lib:GetBidAnalysis(guildId)
    local guildData = internal.GetGuildData(guildId, false)
    local result = { weeks = {}, traders = {}, totals = {
        bids = 0, won = 0, lost = 0, notEvaluated = 0, totalCost = 0, weeksWithBids = 0, weeksWon = 0,
    } }
    if not guildData or not guildData.bidLog then return result end

    local now = GetTimeStamp()
    local traderByKey = {}
    local totals = result.totals

    for key, entry in pairs(guildData.bidLog) do
        if #entry.bids > 0 or #entry.purchases > 0 then
            local week = AnalyzeWeek(guildData, key, entry, now)
            result.weeks[#result.weeks + 1] = week

            if #week.bids > 0 then totals.weeksWithBids = totals.weeksWithBids + 1 end
            if week.status == lib.BID_STATUS_WON then
                totals.weeksWon = totals.weeksWon + 1
                totals.totalCost = totals.totalCost + week.cost
            end

            for _, bid in ipairs(week.bids) do
                local traderKey = internal.NormalizeKey(lib:SplitKioskName(bid.kiosk)) or "?"
                local stats = traderByKey[traderKey]
                if not stats then
                    stats = NewTraderStats(bid.kiosk)
                    traderByKey[traderKey] = stats
                    result.traders[#result.traders + 1] = stats
                end
                stats.bids = stats.bids + 1
                stats.lastBidTime = math.max(stats.lastBidTime, bid.time)
                totals.bids = totals.bids + 1

                if bid.status == lib.BID_STATUS_WON then
                    stats.won = stats.won + 1
                    stats.minWon = stats.minWon and math.min(stats.minWon, bid.amount) or bid.amount
                    stats.maxWon = stats.maxWon and math.max(stats.maxWon, bid.amount) or bid.amount
                    totals.won = totals.won + 1
                elseif bid.status == lib.BID_STATUS_LOST then
                    stats.lost = stats.lost + 1
                    stats.maxLost = stats.maxLost and math.max(stats.maxLost, bid.amount) or bid.amount
                    totals.lost = totals.lost + 1
                elseif bid.status == lib.BID_STATUS_NOT_EVALUATED then
                    stats.notEvaluated = stats.notEvaluated + 1
                    totals.notEvaluated = totals.notEvaluated + 1
                elseif bid.status == lib.BID_STATUS_OPEN or bid.status == lib.BID_STATUS_PENDING then
                    stats.open = stats.open + 1
                else
                    stats.unknown = stats.unknown + 1
                end
                if bid.status == lib.BID_STATUS_WON or bid.status == lib.BID_STATUS_LOST
                    or bid.status == lib.BID_STATUS_NOT_EVALUATED then
                    if not stats.lastResult or bid.time > stats.lastResult.time then
                        stats.lastResult = { amount = bid.amount, status = bid.status, time = bid.time, weekStart = week.startTime }
                    end
                end
            end
        end
    end

    table.sort(result.weeks, function(a, b) return a.startTime > b.startTime end)
    table.sort(result.traders, function(a, b)
        if a.bids ~= b.bids then return a.bids > b.bids end
        return a.lastBidTime > b.lastBidTime
    end)
    local oldest = result.weeks[#result.weeks]
    result.firstWeekStart = oldest and oldest.startTime or nil
    return result
end

--- Bid statistics of a guild for one trader (see GetBidAnalysis, traders), or nil if the guild never bid on it.
--- kioskName may be the full name ("Tar-Shehs in Stormhold") or only the NPC name.
function lib:GetTraderBidStats(guildId, kioskName)
    local key = internal.NormalizeKey((lib:SplitKioskName(kioskName)))
    if not key then return nil end
    for _, stats in ipairs(lib:GetBidAnalysis(guildId).traders) do
        if stats.key == key then return stats end
    end
    return nil
end
