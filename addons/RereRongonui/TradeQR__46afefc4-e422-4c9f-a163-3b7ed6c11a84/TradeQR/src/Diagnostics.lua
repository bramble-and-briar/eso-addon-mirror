-- "/tradeqr diag": prints the watcher state to chat, so problems can be investigated on console
-- (no PC, no access to SavedVariables or Lua errors there).
local Diagnostics = ZO_InitializingObject:Subclass()

local SECONDS_PER_DAY = 24 * 60 * 60
-- Ages from here on are printed in days.
local DAYS_FORMAT_MIN_SECONDS = 2 * SECONDS_PER_DAY

function Diagnostics:Initialize(saleWatcher, listingWatcher, saleQueue, savedVars, priceHistory, mailCollector)
    self.saleWatcher = saleWatcher
    self.listingWatcher = listingWatcher
    self.saleQueue = saleQueue
    self.savedVars = savedVars
    self.priceHistory = priceHistory
    self.mailCollector = mailCollector
end

function Diagnostics:Print()
    local nowS = GetTimeStamp()
    d(string.format(GetString(TRADEQR_DIAG_HEADER), GetDisplayName(), GetNumGuilds(), self.saleQueue:GetCount(), self:CountSeen(), TradeQR.scanWindowSeconds / SECONDS_PER_DAY))
    local listingStats = self.listingWatcher:GetStats()
    d(string.format(GetString(TRADEQR_DIAG_LISTINGS), listingStats.requested, listingStats.confirmed, listingStats.failed))
    local lastListing = self.listingWatcher:GetLastListing()
    if lastListing then
        local uniqueId = lastListing.itemUniqueId ~= "" and lastListing.itemUniqueId or "-"
        d(string.format(GetString(TRADEQR_DIAG_LAST_LISTING), lastListing.itemLink, uniqueId))
    end
    self:PrintMail()
    for guildIndex = 1, GetNumGuilds() do
        self:PrintGuild(GetGuildId(guildIndex), nowS)
    end
end

function Diagnostics:PrintMail()
    local stats = self.mailCollector:GetStats()
    d(string.format(GetString(TRADEQR_DIAG_MAIL), stats.collected, stats.notFound, stats.failed))
    local search = stats.lastSearch
    if search then
        local gap = search.closestGapS and string.format(GetString(TRADEQR_DIAG_MAIL_GAP), search.closestGapS / 60) or "-"
        d(string.format(GetString(TRADEQR_DIAG_MAIL_LAST), search.net, search.goldMails, tostring(search.closestGold or "-"), gap))
        if search.text then
            d(string.format(GetString(TRADEQR_DIAG_MAIL_TEXT), (string.gsub(search.text, "%s+", " "))))
        end
    end
end

function Diagnostics:CountSeen()
    local count = 0
    for _ in pairs(self.savedVars.seenEventIds) do
        count = count + 1
    end
    return count
end

function Diagnostics:PrintGuild(guildId, nowS)
    local category = GUILD_HISTORY_EVENT_CATEGORY_TRADER
    local stats = self.saleWatcher:GetStats(guildId)
    local requestId = self.saleWatcher:GetRequestId(guildId)

    d(string.format(GetString(TRADEQR_DIAG_GUILD),
        GetGuildName(guildId),
        GetNumGuildHistoryEvents(guildId, category),
        self:YesNo(DoesGuildHistoryEventCategoryHaveUpToDateEvents(guildId, category)),
        tostring(GetOldestGuildHistoryEventIndexForUpToDateEventsWithoutGaps(guildId, category) or "-")))
    d(string.format(GetString(TRADEQR_DIAG_SCAN),
        stats.lastScanEvents or 0, stats.lastScanSold or 0, stats.lastScanMine or 0, stats.lastScanAdded or 0,
        self:Ago(stats.lastScanS, nowS)))
    d(string.format(GetString(TRADEQR_DIAG_REQUEST),
        self:ReadyStateText(stats.lastReadyState),
        requestId and tostring(GetGuildHistoryRequestFlags(requestId)) or "-",
        requestId and self:YesNo(IsGuildHistoryRequestComplete(requestId)) or "-",
        self:Ago(stats.requestCreatedS, nowS),
        stats.updatesReceived,
        tostring(stats.lastUpdateFlags or "-"),
        self:Ago(stats.lastPollS, nowS)))
    local priceSales, oldestPriceSaleS = self.priceHistory:GetGuildDepth(guildId)
    d(string.format(GetString(TRADEQR_DIAG_PRICES), priceSales, self:Ago(oldestPriceSaleS, nowS)))
    if stats.newestSeller then
        d(string.format(GetString(TRADEQR_DIAG_NEWEST_SELLER), stats.newestSeller, self:Ago(stats.newestSellerS, nowS), self:YesNo(self.saleWatcher:IsCurrentAccount(stats.newestSeller))))
    end
end

function Diagnostics:YesNo(value)
    return GetString(value and TRADEQR_DIAG_YES or TRADEQR_DIAG_NO)
end

function Diagnostics:Ago(timestampS, nowS)
    if not timestampS then
        return "-"
    end
    local ageS = nowS - timestampS
    if ageS >= DAYS_FORMAT_MIN_SECONDS then
        return string.format(GetString(TRADEQR_DIAG_DAYS_AGO), ageS / SECONDS_PER_DAY)
    end
    return string.format(GetString(TRADEQR_DIAG_MINUTES_AGO), ageS / 60)
end

function Diagnostics:ReadyStateText(readyState)
    if readyState == GUILD_HISTORY_DATA_READY_STATE_READY then
        return GetString(TRADEQR_DIAG_STATE_READY)
    elseif readyState == GUILD_HISTORY_DATA_READY_STATE_RESPONSE_PENDING then
        return GetString(TRADEQR_DIAG_STATE_PENDING)
    elseif readyState == GUILD_HISTORY_DATA_READY_STATE_ON_COOLDOWN then
        return GetString(TRADEQR_DIAG_STATE_COOLDOWN)
    elseif readyState == GUILD_HISTORY_DATA_READY_STATE_INVALID_REQUEST then
        return GetString(TRADEQR_DIAG_STATE_INVALID)
    end
    return GetString(TRADEQR_DIAG_STATE_NONE)
end

TradeQR.Diagnostics = Diagnostics
