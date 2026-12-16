-- Guild Manager: reads gold deposits from the guild bank's history (needs "view gold" rights).
-- Deposits are kept in saved data, so a raffle's tickets still count after the game's list moves on.

local GM = ESOC_GuildManager
local History = {}
GM.History = History

local EVENT_NAME = "ESOCGuildManagerHistory"
local KEEP_DAYS = 60
local TIMEOUT_MS = 30000
local POLL_MS = 1000

local loading = {}   -- guildId -> { request, callbacks, newest, oldest }
History.loaded = {}  -- guildId -> true once read completely this session

function History.CanRead(guildId)
    return GM.Can(guildId, GUILD_PERMISSION_BANK_VIEW_DEPOSIT_HISTORY)
end

-- Copies every gold deposit the game has for the time range into saved data.
local function readEvents(guildId, newest, oldest)
    local guild = GM.Guild(guildId)
    local category = GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY
    local first, last = GM.Safe(GetGuildHistoryEventIndicesForTimeRange, guildId, category, newest, oldest)
    if not first then
        first, last = 1, GM.Safe(GetNumGuildHistoryEvents, guildId, category) or 0
    end
    local added = 0
    for index = first, last do
        local eventId, t, redacted, eventType, name, currency, amount = GM.Safe(GetGuildHistoryBankedCurrencyEventInfo, guildId, index)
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

local function prune(guild)
    local cutoff = GM.Now() - KEEP_DAYS * 86400
    if guild.raffle and guild.raffle.start then cutoff = math.min(cutoff, guild.raffle.start - 86400) end
    for key, d in pairs(guild.deposits) do
        if d.t < cutoff then guild.deposits[key] = nil end
    end
end

local function finish(guildId, ok, message)
    local job = loading[guildId]
    if not job then return end
    loading[guildId] = nil
    if job.request then GM.Safe(DestroyGuildHistoryRequest, job.request) end
    if ok then
        readEvents(guildId, job.newest, job.oldest)
        prune(GM.Guild(guildId))
        History.loaded[guildId] = true
    end
    if not next(loading) then EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_GUILD_HISTORY_CATEGORY_UPDATED) end
    for _, callback in ipairs(job.callbacks) do if callback then pcall(callback, ok, message) end end
end

-- The game doesn't always send an update event (for example when the data is already on the
-- console, or an add-on request waits behind the game's own), so this checks every second
-- instead of waiting for one. Whatever has arrived is read each time, so tickets show up while
-- older history is still coming in.
local function poll(guildId)
    local job = loading[guildId]
    if not job then return end
    job.polls = job.polls + 1
    readEvents(guildId, job.newest, job.oldest)
    if GM.Safe(IsGuildHistoryRequestComplete, job.request) then
        finish(guildId, true)
        return
    end
    if GetFrameTimeMilliseconds() - job.started >= TIMEOUT_MS then
        finish(guildId, true, "the guild bank history is still coming in; tickets shown so far may be missing some. Open the screen again later to check.")
        return
    end
    local flags = GM.Safe(GetGuildHistoryRequestFlags, job.request) or 0
    local waiting = false
    if type(flags) == "number" and GUILD_HISTORY_REQUEST_FLAG_QUEUED and GUILD_HISTORY_REQUEST_FLAG_RESPONSE_PENDING then
        local function has(flag) return flag and math.floor(flags / flag) % 2 == 1 end
        waiting = has(GUILD_HISTORY_REQUEST_FLAG_QUEUED) or has(GUILD_HISTORY_REQUEST_FLAG_RESPONSE_PENDING)
            or has(GUILD_HISTORY_REQUEST_FLAG_QUEUED_FROM_ADDON)
    end
    if not waiting then GM.Safe(RequestMoreGuildHistoryEvents, job.request, true) end
    if job.onProgress then pcall(job.onProgress) end
    zo_callLater(function() poll(guildId) end, POLL_MS)
end

local function onUpdated(_, guildId, category)
    if category ~= GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY then return end
    local job = loading[guildId]
    if job then readEvents(guildId, job.newest, job.oldest) if job.onProgress then pcall(job.onProgress) end end
end

-- Loads the bank's gold deposits back to 'oldest' (a time) and calls back(ok, message).
-- onProgress (optional) is called whenever more deposits may have arrived.
function History.Load(guildId, oldest, callback, onProgress)
    if not History.CanRead(guildId) then
        if callback then callback(false, "your rank can't see the guild bank's gold history") end
        return
    end
    if loading[guildId] then
        table.insert(loading[guildId].callbacks, callback)
        loading[guildId].onProgress = onProgress or loading[guildId].onProgress
        return
    end
    local newest = GM.Now()
    oldest = math.min(oldest or newest, newest - 86400)
    local request = GM.Safe(CreateGuildHistoryRequest, guildId, GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY, newest, oldest)
    local job = { request = request, callbacks = { callback }, newest = newest, oldest = oldest,
        started = GetFrameTimeMilliseconds(), polls = 0, onProgress = onProgress }
    loading[guildId] = job
    if not request or request == 0 then
        finish(guildId, true)
        return
    end
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_GUILD_HISTORY_CATEGORY_UPDATED, onUpdated)
    poll(guildId)
end

function History.IsLoading(guildId)
    return loading[guildId] ~= nil
end
