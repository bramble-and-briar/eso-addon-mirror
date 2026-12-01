-- LibGuildWeekStats - Core
-- Namespace, trader week calculation, saved data layout and callbacks.

local LIB_NAME = "LibGuildWeekStats"
if _G[LIB_NAME] then return end

local lib = {
    name = LIB_NAME,
    version = 110,
}
_G[LIB_NAME] = lib

local internal = {}
lib.internal = internal

local SECONDS_PER_DAY = 86400
local SECONDS_PER_WEEK = 7 * SECONDS_PER_DAY
lib.SECONDS_PER_WEEK = SECONDS_PER_WEEK

-- Tuesday, 2024-01-02 14:00 UTC - only used if GetGuildKioskCycleTimes() returns nothing
local FALLBACK_WEEK_ANCHOR = 1704204000

---------------------------------------------------------------------------
-- Logging
---------------------------------------------------------------------------
if LibDebugLogger then
    internal.logger = LibDebugLogger(LIB_NAME)
end

function internal.Debug(...)
    if internal.logger then internal.logger:Debug(...) end
end

function internal.Info(...)
    if internal.logger then internal.logger:Info(...) end
end

function internal.Warn(...)
    if internal.logger then internal.logger:Warn(...) end
end

---------------------------------------------------------------------------
-- Callbacks
---------------------------------------------------------------------------
lib.callback = {
    -- (guildId) data of a guild changed (throttled, at most once per second and guild)
    DATA_UPDATED = "LibGuildWeekStats_DataUpdated",
    -- (guildId, snapshot) a new guild bank snapshot was taken
    BANK_SNAPSHOT = "LibGuildWeekStats_BankSnapshot",
    -- (guildId, isEnabled) data collection for a guild was switched on or off
    GUILD_ENABLED_CHANGED = "LibGuildWeekStats_GuildEnabledChanged",
    -- () saved variables are loaded, the library is ready to use
    READY = "LibGuildWeekStats_Ready",
}

local callbackObject = ZO_CallbackObject:New()

function lib:RegisterCallback(name, callback, ...)
    callbackObject:RegisterCallback(name, callback, ...)
end

function lib:UnregisterCallback(name, callback, ...)
    callbackObject:UnregisterCallback(name, callback, ...)
end

function internal.FireCallbacks(...)
    callbackObject:FireCallbacks(...)
end

function lib:IsReady()
    return internal.isReady == true
end

---------------------------------------------------------------------------
-- General helpers
---------------------------------------------------------------------------

-- Strips gender/grammar markers ("^m" etc.) and normalizes names
function internal.NormalizeName(name)
    if not name or name == "" then return nil end
    return zo_strformat("<<1>>", name)
end

function internal.NormalizeKey(name)
    local n = internal.NormalizeName(name)
    return n and zo_strlower(n) or nil
end

function internal.DecorateName(name)
    if not name or name == "" then return "?" end
    if name:sub(1, 1) == "@" then return name end
    return DecorateDisplayName(name)
end

---------------------------------------------------------------------------
-- Trader weeks
---------------------------------------------------------------------------

-- Returns a point in time at which a trader flip happens or happened.
function lib:GetWeekAnchor()
    local _, nextFlip = GetGuildKioskCycleTimes()
    if nextFlip and nextFlip > 0 then
        return nextFlip
    end
    return FALLBACK_WEEK_ANCHOR
end

--- Returns start (inclusive) and end (exclusive) of the trader week containing timestamp.
function lib:GetWeekRange(timestamp)
    timestamp = timestamp or GetTimeStamp()
    local anchor = self:GetWeekAnchor()
    local n = math.floor((timestamp - anchor) / SECONDS_PER_WEEK)
    local startTime = anchor + n * SECONDS_PER_WEEK
    return startTime, startTime + SECONDS_PER_WEEK
end

--- Stable key of a week (UTC date of the week start, e.g. "2026-11-24").
--- Robust against small shifts of the flip time (daylight saving time).
function lib:GetWeekKey(timestamp)
    local startTime, endTime = self:GetWeekRange(timestamp)
    return os.date("!%Y-%m-%d", startTime), startTime, endTime
end

--- Week start relative to the current week (0 = running week, -1 = last week, ...)
function lib:GetWeekStartByOffset(offset)
    local startTime = self:GetWeekRange(GetTimeStamp())
    return startTime + (offset or 0) * SECONDS_PER_WEEK
end

function lib:GetCurrentWeekStart()
    return (self:GetWeekRange(GetTimeStamp()))
end

---------------------------------------------------------------------------
-- Storage
---------------------------------------------------------------------------
internal.DEFAULTS = {
    dataVersion = 1,
    settings = {
        retentionWeeks = 10,
    },
    servers = {},
    -- manually maintained trader locations: [normalized name] = "location"
    kioskLocations = {},
    -- locations found via AwesomeGuildStore: [language][normalized NPC name] = "location"
    kioskLocationCache = {},
}

local function ApplyDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if target[key] == nil then
            if type(value) == "table" then
                target[key] = {}
                ApplyDefaults(target[key], value)
            else
                target[key] = value
            end
        elseif type(value) == "table" and type(target[key]) == "table" then
            ApplyDefaults(target[key], value)
        end
    end
end
internal.ApplyDefaults = ApplyDefaults

function internal.GetServerData()
    local world = GetWorldName()
    local servers = internal.sv.servers
    if not servers[world] then
        servers[world] = {}
    end
    return servers[world]
end

local function NewGuildData(guildId)
    return {
        name = GetGuildName(guildId),
        enabled = nil, -- nil = automatic (guild leadership with trader privilege)
        collectStart = nil, -- complete data is available from this point on
        lastEventId = {},
        weeks = {},
        kioskByWeek = {},
        bankSnapshots = {},
    }
end

function internal.GetGuildData(guildId, create)
    if not internal.sv or not guildId or guildId == 0 then return nil end
    local server = internal.GetServerData()
    local data = server[guildId]
    if not data and create then
        data = NewGuildData(guildId)
        server[guildId] = data
    end
    if data then
        local name = GetGuildName(guildId)
        if name and name ~= "" then data.name = name end
        data.lastEventId = data.lastEventId or {}
        data.weeks = data.weeks or {}
        data.kioskByWeek = data.kioskByWeek or {}
        data.bankSnapshots = data.bankSnapshots or {}
    end
    return data
end

local function NewWeekData(startTime)
    return {
        start = startTime,
        finish = startTime + SECONDS_PER_WEEK,
        sales = { count = 0, volume = 0, tax = 0, items = 0, sellers = {}, buyers = {}, itemsSold = {} },
        donations = { total = 0, count = 0, members = {} },
        withdrawals = { total = 0, count = 0, members = {} },
        kiosk = { bids = {}, refunds = {}, purchases = {}, bidTotal = 0, refundTotal = 0, purchaseTotal = 0 },
        heraldry = 0,
    }
end

function lib:GetRetentionWeeks()
    return internal.sv and internal.sv.settings.retentionWeeks or internal.DEFAULTS.settings.retentionWeeks
end

function lib:SetRetentionWeeks(weeks)
    weeks = zo_clamp(math.floor(tonumber(weeks) or 10), 3, 52)
    internal.sv.settings.retentionWeeks = weeks
end

function internal.GetRetentionStart()
    return lib:GetCurrentWeekStart() - (lib:GetRetentionWeeks() - 1) * SECONDS_PER_WEEK
end

function internal.GetWeekData(guildData, timestamp, create)
    local key, startTime = lib:GetWeekKey(timestamp)
    local week = guildData.weeks[key]
    if not week and create then
        if startTime < internal.GetRetentionStart() then return nil, key end
        week = NewWeekData(startTime)
        guildData.weeks[key] = week
    end
    return week, key
end

local MAX_ITEMS_IN_FINISHED_WEEK = 25

local function CompactWeek(week)
    if week.compacted then return end
    -- keep only the top items by sales volume
    local list = {}
    for link, entry in pairs(week.sales.itemsSold) do
        list[#list + 1] = { link = link, entry = entry }
    end
    if #list > MAX_ITEMS_IN_FINISHED_WEEK then
        table.sort(list, function(a, b) return a.entry.v > b.entry.v end)
        local kept = {}
        for i = 1, MAX_ITEMS_IN_FINISHED_WEEK do
            kept[list[i].link] = list[i].entry
        end
        week.sales.itemsSold = kept
    end
    -- reduce the buyer list to a count
    local buyerCount = 0
    for _ in pairs(week.sales.buyers or {}) do buyerCount = buyerCount + 1 end
    week.sales.buyerCount = buyerCount
    week.sales.buyers = nil
    week.compacted = true
end

--- Deletes weekly statistics outside the retention period and compacts finished weeks.
--- The bid log and the trader of each week are permanent and never pruned.
function internal.PruneGuildData(guildData)
    local retentionStart = internal.GetRetentionStart()
    -- finished = week ended more than 2 days ago (wait for late refunds/sales)
    local compactBefore = GetTimeStamp() - 2 * SECONDS_PER_DAY
    for key, week in pairs(guildData.weeks) do
        if week.start < retentionStart then
            guildData.weeks[key] = nil
        elseif week.finish < compactBefore then
            CompactWeek(week)
        end
    end
    local snapshots = guildData.bankSnapshots
    while #snapshots > 20 do
        table.remove(snapshots, 1)
    end
end

---------------------------------------------------------------------------
-- Guild selection
---------------------------------------------------------------------------

function lib:IsGuildAutoEnabled(guildId)
    local isLeader = DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_SET_MOTD)
    local hasStore = DoesGuildHavePrivilege(guildId, GUILD_PRIVILEGE_TRADING_HOUSE)
    return isLeader and hasStore
end

function lib:IsGuildEnabled(guildId)
    local data = internal.GetGuildData(guildId, false)
    if data and data.enabled ~= nil then
        return data.enabled
    end
    return self:IsGuildAutoEnabled(guildId)
end

--- The stored collection setting of a guild: true/false, or nil for automatic
function lib:GetGuildEnabledSetting(guildId)
    local data = internal.GetGuildData(guildId, false)
    if data then return data.enabled end
    return nil
end

--- enabled: true/false, or nil for automatic
function lib:SetGuildEnabled(guildId, enabled)
    local data = internal.GetGuildData(guildId, true)
    if not data then return end
    data.enabled = enabled
    local isEnabled = self:IsGuildEnabled(guildId)
    if isEnabled then
        internal.StartGuild(guildId)
    else
        internal.StopGuild(guildId)
    end
    internal.FireCallbacks(lib.callback.GUILD_ENABLED_CHANGED, guildId, isEnabled)
end

function lib:GetEnabledGuilds()
    local result = {}
    for i = 1, GetNumGuilds() do
        local guildId = GetGuildId(i)
        if self:IsGuildEnabled(guildId) then
            result[#result + 1] = guildId
        end
    end
    return result
end

--- Raw data of a week (read only!). weekStart = any timestamp inside the week.
function lib:GetRawWeekData(guildId, weekStart)
    local data = internal.GetGuildData(guildId, false)
    if not data then return nil end
    return (internal.GetWeekData(data, weekStart, false))
end

--- Point in time from which complete data is available for the guild (or nil)
function lib:GetCollectStart(guildId)
    local data = internal.GetGuildData(guildId, false)
    return data and data.collectStart
end

--- All week starts with data, sorted descending
function lib:GetAvailableWeeks(guildId)
    local data = internal.GetGuildData(guildId, false)
    local list = {}
    if data then
        for _, week in pairs(data.weeks) do
            list[#list + 1] = week.start
        end
    end
    table.sort(list, function(a, b) return a > b end)
    return list
end
