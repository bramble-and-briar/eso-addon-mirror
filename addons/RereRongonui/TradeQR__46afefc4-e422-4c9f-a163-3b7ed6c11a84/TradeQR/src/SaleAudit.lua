-- "/tradeqr audit [n]": compares the own sales still in the game history with what the queue did with them,
-- to find the sales that never got a QR code. Read-only: it changes nothing and sends no request.
-- A sale missing from the list as well is not in the local history cache (yet).
local SaleAudit = ZO_InitializingObject:Subclass()

local STATE_MISSED = 1
local STATE_PENDING = 2
local STATE_DONE = 3

function SaleAudit:Initialize(saleWatcher, saleQueue)
    self.saleWatcher = saleWatcher
    self.saleQueue = saleQueue
    self.stateStringIds = {
        [STATE_MISSED] = TRADEQR_AUDIT_STATE_MISSED,
        [STATE_PENDING] = TRADEQR_AUDIT_STATE_PENDING,
        [STATE_DONE] = TRADEQR_AUDIT_STATE_DONE,
    }
end

function SaleAudit:Print(maxLines)
    local sales, guildLines = {}, {}
    for guildIndex = 1, GetNumGuilds() do
        table.insert(guildLines, self:CollectGuild(GetGuildId(guildIndex), sales))
    end
    -- Never shown first, then the newest.
    table.sort(sales, function(a, b)
        if a.state ~= b.state then
            return a.state < b.state
        end
        return a.timestamp > b.timestamp
    end)

    d(string.format(GetString(TRADEQR_AUDIT_HEADER), TradeQR.auditWindowSeconds / (24 * 60 * 60), #sales,
        self:CountState(sales, STATE_PENDING), self:CountState(sales, STATE_DONE), self:CountState(sales, STATE_MISSED)))
    for _, line in ipairs(guildLines) do
        d(line)
    end
    for index = 1, math.min(#sales, maxLines or TradeQR.auditDefaultLines) do
        d(self:BuildLine(sales[index]))
    end
end

-- Appends the own sales of the guild to the list and returns the summary line of the guild.
function SaleAudit:CollectGuild(guildId, sales)
    local nowS = GetTimeStamp()
    local ownCount, oldestS = 0, nil
    local newestIndex, oldestIndex = GetGuildHistoryEventIndicesForTimeRange(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER, nowS, nowS - TradeQR.auditWindowSeconds)
    if newestIndex then
        for eventIndex = newestIndex, oldestIndex do
            local eventId, timestampS, isRedacted, eventType, seller, _, itemLink, quantity, price = GetGuildHistoryTraderEventInfo(guildId, eventIndex)
            oldestS = timestampS
            if not isRedacted and eventType == GUILD_HISTORY_TRADER_EVENT_ITEM_SOLD and self.saleWatcher:IsCurrentAccount(seller) then
                ownCount = ownCount + 1
                table.insert(sales, {
                    state = self:GetState(string.format("%.0f", eventId)),
                    timestamp = timestampS,
                    guildName = GetGuildName(guildId),
                    itemLink = itemLink,
                    quantity = quantity,
                    price = price,
                })
            end
        end
    end
    local oldestText = oldestS and GetDateStringFromTimestamp(oldestS) or "-"
    return string.format(GetString(TRADEQR_AUDIT_GUILD), GetGuildName(guildId), ownCount, oldestText)
end

function SaleAudit:GetState(eventId)
    if self.saleQueue:IsPending(eventId) then
        return STATE_PENDING
    end
    return self.saleQueue:HasSeen(eventId) and STATE_DONE or STATE_MISSED
end

function SaleAudit:CountState(sales, state)
    local count = 0
    for _, sale in ipairs(sales) do
        if sale.state == state then
            count = count + 1
        end
    end
    return count
end

function SaleAudit:BuildLine(sale)
    return string.format(GetString(TRADEQR_AUDIT_LINE), GetString(self.stateStringIds[sale.state]),
        GetDateStringFromTimestamp(sale.timestamp), sale.itemLink, sale.quantity, ZO_CommaDelimitNumber(sale.price), sale.guildName)
end

TradeQR.SaleAudit = SaleAudit
