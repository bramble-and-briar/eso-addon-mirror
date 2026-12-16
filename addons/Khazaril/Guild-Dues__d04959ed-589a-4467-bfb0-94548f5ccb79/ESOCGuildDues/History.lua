-- Guild Dues: reads gold deposits from the guild bank's history (officers need "view gold" rights).
-- Deposits are kept in saved data, so payments made ahead still count after the game's list moves on.

local DU = ESOC_GuildDues
local History = {}
DU.History = History

local EVENT_NAME = "ESOCGuildDuesHistory"
local LOOKBACK_DAYS = { week = 42, month = 100, year = 400 }
local KEEP_DAYS = { week = 400, month = 400, year = 800 }
local TIMEOUT_MS = 60000

local loading = {}   -- guildId -> { request, callbacks, done }
History.loaded = {}  -- guildId -> true once read completely this session

function History.CanRead(guildId)
    return DU.Safe(DoesPlayerHaveGuildPermission, guildId, GUILD_PERMISSION_BANK_VIEW_DEPOSIT_HISTORY) == true
end

-- Whether this guild's bank deposits can be counted as dues (my rank can see them).
function History.Counted(guildId)
    return History.CanRead(guildId)
end

-- Copies every gold deposit the game has for the time range into saved data.
local function readEvents(guildId, newest, oldest)
    local guild = DU.Guild(guildId)
    local category = GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY
    local first, last = DU.Safe(GetGuildHistoryEventIndicesForTimeRange, guildId, category, newest, oldest)
    if not first then
        first, last = 1, DU.Safe(GetNumGuildHistoryEvents, guildId, category) or 0
    end
    local added = 0
    for index = first, last do
        local eventId, t, redacted, eventType, name, currency, amount = DU.Safe(GetGuildHistoryBankedCurrencyEventInfo, guildId, index)
        if eventId and not redacted and eventType == GUILD_HISTORY_BANKED_CURRENCY_EVENT_DEPOSITED
            and currency == CURT_MONEY and name and name ~= "" and (amount or 0) > 0 then
            local key = tostring(eventId)
            if not guild.deposits[key] then
                guild.deposits[key] = { t = t, name = name, amount = amount }
                added = added + 1
            end
        end
    end
    return added
end

local function prune(guild, period)
    local cutoff = DU.Now() - (KEEP_DAYS[period] or 400) * 86400
    for key, d in pairs(guild.deposits) do
        if d.t < cutoff then guild.deposits[key] = nil end
    end
end

local function finish(guildId, ok, message)
    local job = loading[guildId]
    if not job then return end
    loading[guildId] = nil
    if job.request then DU.Safe(DestroyGuildHistoryRequest, job.request) end
    if ok then
        local amount, period = DU.Rules.For(guildId)
        local guild = DU.Guild(guildId)
        readEvents(guildId, job.newest, job.oldest)
        prune(guild, period or "week")
        History.loaded[guildId] = true
    end
    if not next(loading) then EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_GUILD_HISTORY_CATEGORY_UPDATED) end
    for _, callback in ipairs(job.callbacks) do pcall(callback, ok, message) end
end

local function askMore(guildId)
    local job = loading[guildId]
    if not job then return end
    if DU.Safe(IsGuildHistoryRequestComplete, job.request) then
        finish(guildId, true)
        return
    end
    DU.Safe(RequestMoreGuildHistoryEvents, job.request, true)
end

local function onUpdated(_, guildId, category)
    if category ~= GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY then return end
    if loading[guildId] then zo_callLater(function() askMore(guildId) end, 200) end
end

-- Loads the bank's gold history for the dues period and calls back(ok, message).
function History.Load(guildId, callback)
    if not History.CanRead(guildId) then
        if callback then callback(false, "your rank can't see the guild bank's gold history") end
        return
    end
    if loading[guildId] then
        table.insert(loading[guildId].callbacks, callback)
        return
    end
    local _, period = DU.Rules.For(guildId)
    local newest = DU.Now()
    local oldest = newest - (LOOKBACK_DAYS[period or "week"] or 42) * 86400
    local request = DU.Safe(CreateGuildHistoryRequest, guildId, GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY, newest, oldest)
    local job = { request = request, callbacks = { callback }, newest = newest, oldest = oldest }
    loading[guildId] = job
    if not request or request == 0 then
        -- Couldn't ask the server; read whatever the game already has
        finish(guildId, true)
        return
    end
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_GUILD_HISTORY_CATEGORY_UPDATED, onUpdated)
    zo_callLater(function()
        if loading[guildId] == job then finish(guildId, false, "the guild bank history didn't finish loading") end
    end, TIMEOUT_MS)
    askMore(guildId)
end

function History.IsLoading(guildId)
    return loading[guildId] ~= nil
end
