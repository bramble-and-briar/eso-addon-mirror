-- LibGuildWeekStats - weekly report
-- Summarizes the raw data of a trader week into a report.

local lib = LibGuildWeekStats
local internal = lib.internal

local WEEK = lib.SECONDS_PER_WEEK


local function SortedTop(members, valueField, limit, exclude)
    local list = {}
    for name, entry in pairs(members) do
        if not (exclude and exclude[zo_strlower(name)]) then
            list[#list + 1] = { name = name, value = entry[valueField] or 0, count = entry.c or 0, tax = entry.t }
        end
    end
    table.sort(list, function(a, b) return a.value > b.value end)
    if limit and #list > limit then
        for i = #list, limit + 1, -1 do list[i] = nil end
    end
    return list
end

local function CountKeys(tbl)
    local n = 0
    for _ in pairs(tbl or {}) do n = n + 1 end
    return n
end

local function FindKey(tbl, wantedName)
    local wanted = internal.NormalizeKey(wantedName)
    if not wanted then return nil end
    for name, value in pairs(tbl) do
        if internal.NormalizeKey(name) == wanted then return name, value end
    end
    return nil
end

--- Result of the bids of a week: which trader was won and what it cost.
--- Refunds for lost bids arrive at the trader flip, i.e. in the following week.
local function ComputeBidResult(bidWeek, refundWeek, bidWeekStart)
    local result = {
        bidTotal = 0, refundTotal = 0, cost = 0, kioskName = nil, bids = {},
        pending = GetTimeStamp() < bidWeekStart + WEEK,
        hasData = bidWeek ~= nil,
    }
    if not bidWeek then return result end

    local refunds = refundWeek and refundWeek.kiosk.refunds or {}
    result.bidTotal = bidWeek.kiosk.bidTotal
    result.refundTotal = refundWeek and refundWeek.kiosk.refundTotal or 0

    local bestNet = 0
    for name, amount in pairs(bidWeek.kiosk.bids) do
        local _, refunded = FindKey(refunds, name)
        local net = amount - (refunded or 0)
        result.bids[#result.bids + 1] = { name = name, amount = amount, refunded = refunded or 0 }
        if net > bestNet then
            bestNet = net
            result.kioskName = name
        end
    end
    -- total cost = bids - refunds (robust in case names do not match exactly)
    result.cost = math.max(0, result.bidTotal - result.refundTotal)
    if result.cost == 0 then result.kioskName = nil end
    return result
end

local function FirstKey(tbl)
    for key in pairs(tbl or {}) do return key end
    return nil
end

--- Trader the guild had in the week of weekStart, including its cost.
local function ComputeTraderForWeek(guildData, weekStart)
    local week = internal.GetWeekData(guildData, weekStart, false)
    local prevWeek = internal.GetWeekData(guildData, weekStart - WEEK, false)
    local bidResult = ComputeBidResult(prevWeek, week, weekStart - WEEK)

    local key = lib:GetWeekKey(weekStart)
    local trader = {
        name = guildData.kioskByWeek[key],
        cost = nil,
        bidCost = bidResult.cost,
        purchaseCost = week and week.kiosk.purchaseTotal or 0,
        bidResult = bidResult,
    }

    if not trader.name then
        trader.name = bidResult.kioskName or (week and FirstKey(week.kiosk.purchases))
    end

    local collectStart = guildData.collectStart or math.huge
    local bidDataComplete = (weekStart - WEEK) >= collectStart
    if bidDataComplete or bidResult.cost > 0 or trader.purchaseCost > 0 then
        trader.cost = bidResult.cost + trader.purchaseCost
    end
    trader.isKnown = trader.cost ~= nil
    if trader.name then
        trader.fullName = trader.name
        trader.location, trader.locationSource = lib:GetKioskLocation(trader.name)
        trader.name = lib:SplitKioskName(trader.name)
    end
    return trader
end

--- Builds the report of a week.
--- @param guildId integer
--- @param weekStart integer any timestamp inside the wanted week
--- @param options table|nil { topCount = 5, excludeDonors = { ["@name"] = true }, excludeSellers = {...} }
--- @param callback fun(report: table)|nil called with the finished report (the report is also returned)
function lib:BuildWeekReport(guildId, weekStart, options, callback)
    options = options or {}
    local topCount = options.topCount or 5
    local excludeDonors = options.excludeDonors
    -- create it so that an (empty) report can be built even before the first read
    local guildData = internal.GetGuildData(guildId, true)

    local key, startTime, endTime = self:GetWeekKey(weekStart)
    local now = GetTimeStamp()
    local report = {
        guildId = guildId,
        guildName = GetGuildName(guildId),
        weekKey = key,
        startTime = startTime,
        endTime = endTime,
        isRunning = now < endTime,
        hasData = false,
        isComplete = false,
    }

    if not guildData then
        guildData = { weeks = {}, kioskByWeek = {}, bankSnapshots = {}, lastEventId = {} }
    end

    local week = internal.GetWeekData(guildData, startTime, false)
    local prevWeek = internal.GetWeekData(guildData, startTime - WEEK, false)
    report.hasData = week ~= nil
    report.isComplete = guildData.collectStart ~= nil and startTime >= guildData.collectStart

    -- sales and tax
    local sales = week and week.sales or { count = 0, volume = 0, tax = 0, items = 0, sellers = {}, itemsSold = {} }
    report.sales = {
        count = sales.count,
        volume = sales.volume,
        tax = sales.tax,
        items = sales.items,
        sellerCount = CountKeys(sales.sellers),
        buyerCount = sales.buyerCount or CountKeys(sales.buyers),
        topSellers = SortedTop(sales.sellers, "v", topCount, options.excludeSellers),
        topItems = {},
        previousVolume = prevWeek and prevWeek.sales.volume or nil,
        previousTax = prevWeek and prevWeek.sales.tax or nil,
    }
    local items = {}
    for link, entry in pairs(sales.itemsSold or {}) do
        items[#items + 1] = { link = link, value = entry.v, quantity = entry.q, count = entry.c }
    end
    table.sort(items, function(a, b) return a.value > b.value end)
    for i = 1, math.min(topCount, #items) do report.sales.topItems[i] = items[i] end

    -- sales by item category
    local categories = {}
    local previousCategories = prevWeek and prevWeek.sales.categories or {}
    local totalVolume = sales.volume > 0 and sales.volume or 1
    for mainKey, main in pairs(sales.categories or {}) do
        local subs = {}
        for subKey, sub in pairs(main.sub or {}) do
            subs[#subs + 1] = {
                key = subKey,
                label = lib:GetSubCategoryLabel(subKey),
                count = sub.c, quantity = sub.q, value = sub.v,
                share = sub.v / (main.v > 0 and main.v or 1) * 100,
            }
        end
        table.sort(subs, function(a, b) return a.value > b.value end)
        local previous = previousCategories[mainKey]
        categories[#categories + 1] = {
            key = mainKey,
            label = lib:GetCategoryLabel(mainKey),
            sortIndex = lib:GetCategorySortIndex(mainKey),
            count = main.c, quantity = main.q, value = main.v,
            share = main.v / totalVolume * 100,
            previousValue = previous and previous.v or nil,
            subCategories = subs,
        }
    end
    table.sort(categories, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        return a.sortIndex < b.sortIndex
    end)
    report.sales.categories = categories

    -- donations
    local donations = week and week.donations or { total = 0, count = 0, members = {} }
    local donationTotal, donorCount = 0, 0
    for name, entry in pairs(donations.members) do
        if not (excludeDonors and excludeDonors[zo_strlower(name)]) then
            donationTotal = donationTotal + entry.v
            donorCount = donorCount + 1
        end
    end
    report.donations = {
        total = donationTotal,
        rawTotal = donations.total,
        count = donations.count,
        donorCount = donorCount,
        topDonors = SortedTop(donations.members, "v", topCount, excludeDonors),
        previousTotal = prevWeek and prevWeek.donations.total or nil,
    }
    local withdrawals = week and week.withdrawals or { total = 0, count = 0, members = {} }
    report.withdrawals = { total = withdrawals.total, count = withdrawals.count }
    report.heraldry = week and week.heraldry or 0

    -- traders: this week's one (cost from last week's bids) and the new one (this week's bids)
    report.trader = ComputeTraderForWeek(guildData, startTime)
    if report.isRunning then
        local nextWeekBids = ComputeBidResult(week, nil, startTime)
        report.newTrader = {
            pending = true,
            name = nextWeekBids.kioskName,
            cost = nextWeekBids.bidTotal,
            bidResult = nextWeekBids,
        }
        if report.newTrader.name then
            report.newTrader.fullName = report.newTrader.name
            report.newTrader.location, report.newTrader.locationSource = lib:GetKioskLocation(report.newTrader.name)
            report.newTrader.name = lib:SplitKioskName(report.newTrader.name)
        end
    else
        report.newTrader = ComputeTraderForWeek(guildData, startTime + WEEK)
        report.newTrader.pending = false
    end

    -- balance of the week: tax + donations - trader cost of this week
    report.balance = report.sales.tax + report.donations.total - (report.trader.cost or 0)

    -- guild bank: total value from the latest bank scan (taken when opening the guild bank)
    report.bankSnapshot = self:GetLatestBankSnapshot(guildId)
    report.bankSnapshotAtWeekEnd = self:GetBankSnapshotBefore(guildId, endTime)
    report.priceSourceReady = self:IsMasterMerchantReady()

    if callback then callback(report) end

    return report
end
