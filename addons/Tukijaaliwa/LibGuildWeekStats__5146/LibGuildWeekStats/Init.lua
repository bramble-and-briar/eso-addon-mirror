-- LibGuildWeekStats - initialization

local lib = LibGuildWeekStats
local internal = lib.internal

-- Raise this whenever the layout of the weekly statistics changes.
local CURRENT_DATA_VERSION = 1

--- Data migration. The weekly statistics are only a derived cache of the LibHistoire data, so on a
--- version change they are simply read again from the LibHistoire cache.
--- Permanent data is always kept: the bid log, the trader of each week, bank snapshots and settings.
function internal.MigrateData(sv)
    if sv.dataVersion ~= CURRENT_DATA_VERSION then
        for _, server in pairs(sv.servers or {}) do
            for _, guildData in pairs(server) do
                if type(guildData) == "table" then
                    guildData.weeks = {}
                    guildData.lastEventId = {}
                    guildData.collectStart = nil
                end
            end
        end
    end
    sv.dataVersion = CURRENT_DATA_VERSION
end

local function OnHistoryReady()
    internal.historyReady = true
    internal.StartAllGuilds()
end

local function RegisterGuildEvents()
    local name = lib.name .. "Guilds"
    local function Restart() zo_callLater(internal.StartAllGuilds, 2000) end
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GUILD_SELF_JOINED_GUILD, Restart)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GUILD_SELF_LEFT_GUILD, function(_, guildId)
        internal.StopGuild(guildId)
    end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GUILD_TRADER_HIRED_UPDATED, function()
        for i = 1, GetNumGuilds() do
            local guildId = GetGuildId(i)
            if lib:IsGuildEnabled(guildId) then
                internal.RecordCurrentKiosk(guildId)
                internal.ScheduleUpdate(guildId)
            end
        end
    end)
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= lib.name then return end
    EVENT_MANAGER:UnregisterForEvent(lib.name, EVENT_ADD_ON_LOADED)

    LibGuildWeekStats_Data = LibGuildWeekStats_Data or {}
    internal.sv = LibGuildWeekStats_Data
    internal.ApplyDefaults(internal.sv, internal.DEFAULTS)
    internal.MigrateData(internal.sv)
    internal.isReady = true

    internal.InitializeBankSnapshots()
    RegisterGuildEvents()

    LibHistoire:OnReady(OnHistoryReady)
    internal.FireCallbacks(lib.callback.READY)
end

EVENT_MANAGER:RegisterForEvent(lib.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
