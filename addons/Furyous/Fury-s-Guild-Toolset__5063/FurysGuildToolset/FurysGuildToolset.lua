-- Fury's Guild Toolset: core namespace, module registry, saved variables and lifecycle.
-- Each feature lives in Modules/<Name>.lua and registers itself with GT:RegisterModule.

FurysGuildToolset = {}
local GT = FurysGuildToolset

GT.name = "FurysGuildToolset"
GT.displayName = "Fury's Guild Toolset"
GT.version = "2026.12.23.09"
GT.website = "https://www.esoui.com/downloads/info5063.html"
GT.savedVarsVersion = 1

GT.modules = {}
GT.moduleOrder = {}

-- A module is a table that may implement any of:
--   module.defaults                 table merged into saved variables under sv.modules[id]
--   module:Initialize(sv)           called on EVENT_ADD_ON_LOADED with the module's own saved table
--   module:OnPlayerActivated()      called once, the first time the player enters the world
--   module:GetHistoryCategories()   list of GUILD_HISTORY_EVENT_CATEGORY_* this module wants streamed
--   module:OnHistoryEvent(guildId, category, info, isLive)
--   module:OnHistoryCaughtUp(category)   every guild has delivered its backlog for this category
--   module:BuildSettings(options)   append LibAddonMenu controls to the options table
function GT:RegisterModule(id, module)
    assert(not self.modules[id], "FurysGuildToolset module registered twice: " .. tostring(id))
    module.id = id
    self.modules[id] = module
    table.insert(self.moduleOrder, id)
    return module
end

function GT:GetModule(id)
    return self.modules[id]
end

function GT:ForEachModule(methodName, ...)
    for _, id in ipairs(self.moduleOrder) do
        local module = self.modules[id]
        local fn = module[methodName]
        if fn then fn(module, ...) end
    end
end

-- The "Guilds to get alerts from" setting. 1.34.47: history is read and logged only for the
-- ticked guilds (Core/History.lua WantsGuild).
-- Installs from 1.3.0 on start with no guild ticked (alertGuildsOptIn); older installs keep
-- every guild ticked unless they unticked it (alertsDisabledGuilds).
function GT:IsAlertGuild(guildId)
    if not self.sv then return true end
    if self.sv.alertGuildsOptIn then return self.sv.alertGuilds[guildId] == true end
    return not self.sv.alertsDisabledGuilds[guildId]
end

function GT:AnyAlertGuild()
    for _, guildId in ipairs(self.Util.GetGuildIds()) do
        if self:IsAlertGuild(guildId) then return true end
    end
    return false
end

-- The line a report tab shows while its feature is off, or nil when it's on.
-- perGuild: the feature also needs a guild ticked under Guilds to get alerts from.
function GT:FeatureOffText(on, what, perGuild)
    if perGuild and not self:AnyAlertGuild() then
        return GetString(SI_FURYSGUILDTOOLSET_NO_GUILD_IS_TICKED_TO_GET)
    end
    if not on then return string.format(GetString(SI_FURYSGUILDTOOLSET_FEATURE_IS_TURNED_OFF_CLICK_SET_UP), what) end
    return nil
end

function GT:SetAlertGuild(guildId, on)
    if self.sv.alertGuildsOptIn then
        self.sv.alertGuilds[guildId] = on or nil
    else
        self.sv.alertsDisabledGuilds[guildId] = (not on) or nil
    end
    if on then self.History:CheckGuilds() end   -- 1.34.47: a guild just ticked gets its history readers right away
end

-- 1.3.0: everything that can be turned off starts turned off on a new install (Albert). These
-- settings used to start on. An install from before 1.3.0 that never saved one of them gets
-- the old value (on) written in once, so nothing changes for people who already use the addon.
local OLD_ON_DEFAULTS = {
    bank = { "enabled", "goldEnabled", "openWindowOnLogin", "autoDemoteNote", "blacklistOnKick" },   -- goldEnabled: read once by BankWatch 1.32.3
    auto = { "bigNotice", "alertWindow" },
    capacity = { "enabled" },
    log = { "enabled" },
    hoppers = { "enabled", "autoWatchlist", "alertOnWatchlistJoin", "openWindowOnLogin" },
    members = { "inactiveEnabled", "alertOnLogin" },
    trader = { "enabled" },
}

-- Before ZO_SavedVars fills in the defaults: is there saved data for this account and
-- megaserver, and which of the old "on" settings did it never save?
local function ReadOldInstall()
    local byWorld = FuryGMT_SV and FuryGMT_SV[GetWorldName()]
    local byAccount = byWorld and byWorld[GetDisplayName()]
    local saved = byAccount and byAccount["$AccountWide"]
    if not saved then return nil end
    if saved.defaultsOff ~= nil then return nil end   -- already set up by 1.3.0 or later
    local missing = {}
    local modules = saved.modules or {}
    for id, keys in pairs(OLD_ON_DEFAULTS) do
        for _, key in ipairs(keys) do
            if not modules[id] or modules[id][key] == nil then missing[#missing + 1] = { id, key } end
        end
    end
    return missing
end

local function SetUpDefaults(oldMissing)
    local sv = GT.sv
    if sv.defaultsOff ~= nil then return end
    if oldMissing then
        sv.defaultsOff = false   -- installed before 1.3.0: keep what they had
        for _, entry in ipairs(oldMissing) do sv.modules[entry[1]][entry[2]] = true end
    else
        sv.defaultsOff = true    -- new install: every feature starts turned off
        sv.alertGuildsOptIn = true
        sv.walkthroughPending = true   -- 1.34.82: the Start here walkthrough opens with the window, once
    end
end

-- Per-guild settings. A module lists the settings that can differ between guilds in
-- module.guildKeys; each guild keeps its own copy in module.sv.guilds[guildId]. A guild
-- starts from the module's own values (the settings everyone had before 0.4.25), and a
-- setting added in a later version is filled in the same way.
function GT:GuildSettings(module, guildId)
    local sv = module.sv
    local g = sv.guilds[guildId]
    if not g then
        g = {}
        sv.guilds[guildId] = g
    end
    module.guildFilled = module.guildFilled or {}
    if not module.guildFilled[guildId] then
        for _, key in ipairs(module.guildKeys) do
            if g[key] == nil then g[key] = sv[key] end
        end
        module.guildFilled[guildId] = true
    end
    return g
end

-- The largest value of a per-guild setting over every guild that has its own settings (for
-- pruning, which runs at load before the guild list is ready).
function GT:MaxGuildSetting(module, key)
    local best = module.sv[key]
    for _, g in pairs(module.sv.guilds) do
        if g[key] then best = math.max(best, g[key]) end
    end
    return best
end

-- Copies every per-guild setting (all modules) from one guild to another. Per-rank rules
-- stay as they are, since two guilds rarely have the same ranks.
function GT:CopyGuildSettings(fromGuildId, toGuildId)
    for _, id in ipairs(self.moduleOrder) do
        local module = self.modules[id]
        if module.guildKeys then
            local from, to = self:GuildSettings(module, fromGuildId), self:GuildSettings(module, toGuildId)
            for _, key in ipairs(module.guildKeys) do to[key] = from[key] end
        end
    end
end

local function BuildDefaults()
    local defaults = {
        historyCursor = {},
        mailQueue = {},      -- [processorKey] = last processed eventId
        firstRunLookbackDays = 30,
        alertsDisabledGuilds = {},   -- [guildId] = true: no alerts, cases or auto actions for that guild (installs before 1.3.0)
        alertGuilds = {},            -- [guildId] = true: alerts on for that guild (installs from 1.3.0, see alertGuildsOptIn)
        modules = {},
    }
    for _, id in ipairs(GT.moduleOrder) do
        local module = GT.modules[id]
        defaults.modules[id] = module.defaults or {}
        if module.guildKeys then defaults.modules[id].guilds = {} end   -- [guildId] = that guild's settings
    end
    return defaults
end

-- 2026.12.13.13 (ESOUI review): EVENT_PLAYER_ACTIVATED is registered once this addon has loaded.
local OnPlayerActivated

local function OnAddOnLoaded(_, addonName)
    if addonName ~= GT.name then return end
    EVENT_MANAGER:UnregisterForEvent(GT.name, EVENT_ADD_ON_LOADED)

    -- Account-wide, but split per megaserver because guild ids differ between NA and EU.
    local oldMissing = ReadOldInstall()
    GT.sv = ZO_SavedVars:NewAccountWide("FuryGMT_SV", GT.savedVarsVersion, nil, BuildDefaults(), GetWorldName())
    GT.Theme.UseSaved(GT.sv)   -- keeps the "Command Center isn't installed" panel's choice (LibFury)
    SetUpDefaults(oldMissing)

    for _, id in ipairs(GT.moduleOrder) do
        local module = GT.modules[id]
        if module.Initialize then module:Initialize(GT.sv.modules[id]) end
    end

    -- 1.34.47: the hole filler (1.34.7) is gone; guild history comes from LibHistoire only.
    -- Drop its setting, its numbers and its log from the saved file.
    for _, key in ipairs({ "holeFill", "holeLog", "holeFillStartMinutes", "holeFillMinGapHours", "holeFillLookBackDays",
        "holeFillPauseMinutes", "holeFillMaxPerSession", "holeFillStuckMinutes" }) do
        GT.sv[key] = nil
    end
    GT.sv.mailQueue = nil -- v0.2.3: automatic mail removed; drop anything left queued
    GT.Actions.WatchMailbox()
    GT.Report:Initialize()
    GT.RegisterSlashCommands()
    EVENT_MANAGER:RegisterForEvent(GT.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(GT.name, EVENT_PLAYER_ACTIVATED)
    GT.Settings:Build()
    if GT.sv.defaultsOff then
        GT.Theme.Welcome(GT.sv, "welcomeShown", GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_STARTS_TURNED_OFF_TYPE_FGT))
    end
    GT:ForEachModule("OnPlayerActivated")
    -- 2026.12.22.13: guild history is read once the History log is, so nothing is counted twice.
    GT.EventLog:WhenReady(function() GT.History:Start() end)
end

-- Rebuilds bank alerts and the hopper report from the History log using the current
-- settings. Instant, no reload. Handled alerts are cleared too, so you see exactly what
-- the current settings flag.
function GT:Rescan()
    local log = self:GetModule("log")
    -- 2026.12.23.04 (full review A4): a rescan rebuilds from the History log. With the log
    -- turned off it rebuilt from nothing (or from an old log) and wiped every bank alert.
    if not (log and log.sv and log.sv.enabled) then
        GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_RESCAN_NEEDS_THE_HISTORY_LOG))
        return
    end
    -- 2026.12.22.13: right after a login the History log may still be being read
    if log and not log.ready then
        log:WhenReady(function() GT:Rescan() end)
        return
    end
    local entries = log and log.entries or {}
    local bank, hoppers = self:GetModule("bank"), self:GetModule("hoppers")
    local bankCount = bank and bank.sv and bank:RebuildFromLog(entries) or 0
    local hopperCount = hoppers and hoppers.sv and hoppers:RebuildFromLog(entries) or 0
    local rescanned = bankCount == 1 and (hopperCount == 1 and SI_FURYSGUILDTOOLSET_RESCANNED_LOGGED_EVENTS_1_ALERT_1_HOPPER or SI_FURYSGUILDTOOLSET_RESCANNED_LOGGED_EVENTS_1_ALERT_N_HOPPERS)
        or (hopperCount == 1 and SI_FURYSGUILDTOOLSET_RESCANNED_LOGGED_EVENTS_N_ALERTS_1_HOPPER or SI_FURYSGUILDTOOLSET_RESCANNED_LOGGED_EVENTS_N_ALERTS_N_HOPPERS)
    GT.Util.Print(GetString(rescanned), #entries, bankCount, hopperCount)
    if bankCount > 0 then GT.Report:Show("bank") elseif hopperCount > 0 then GT.Report:Show("watchlist") end
    GT.Report:RefreshIfShown()
end

-- Full reset: forgets the History log too and downloads/replays the look-back period.
-- Asks with a Confirm / Cancel pop-up first (1.31.0, Albert: nothing reloads without asking).
function GT:FullReset()
    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_FULL_RESET),
        GetString(SI_FURYSGUILDTOOLSET_FORGET_THE_HISTORY_LOG_BANK_ALERTS),
        function() GT:DoFullReset() end)
end

function GT:DoFullReset()
    GT.sv.historyCursor = {}
    GT.sv.historyBackfillOld = nil
    GT.sv.gapChecked = nil   -- the gap check starts over too, or what it had recovered stays missing
    local modules = GT.sv.modules
    if modules.bank then modules.bank.cases = {}; modules.bank.ledger = {} end
    if modules.hoppers then modules.hoppers.records = {}; modules.hoppers.joins = {} end
    if modules.log then modules.log.packed = {}; modules.log.entries = nil; modules.log.oldLogSince = nil end
    -- 1.34.47: the per-day numbers too, or the sales read again were counted twice.
    -- 2026.12.13.10: the trader weeks and their reading places are kept once for all accounts.
    -- Their places are read again from the look-back period; "details read" stays, as before.
    local shared = FuryGMT_SV[GetWorldName()]["$Shared"]
    if shared and shared.trader then
        shared.trader.weeks, shared.trader.days, shared.trader.cursors = {}, {}, {}
    end
    ReloadUI("ingame")
end

function GT.RegisterSlashCommands()
    local function Slash(arg)
        -- /gt raffle add @Name 3: names keep their capitals, so this goes first.
        local raffleArgs = zo_strtrim(arg or ""):match("^[Rr][Aa][Ff][Ff][Ll][Ee]%s*(.*)$")
        if raffleArgs then
            GT.Raffle:Slash(raffleArgs)
            return
        end
        -- 2026.12.07.01: /gt report @Name opens the Bank report (names keep their capitals).
        local reportArgs = zo_strtrim(arg or ""):match("^[Rr][Ee][Pp][Oo][Rr][Tt]%s*(.*)$")
        if reportArgs then
            GT.BankReport:Open(reportArgs)
            return
        end
        arg = zo_strlower(zo_strtrim(arg or ""))
        if arg == "" or arg == "show" then
            GT.Report:Toggle()
        elseif arg == "start" or arg == "setup" then
            GT:GetModule("setup"):ShowWalkthrough()
        elseif arg == "crier" then
            if GT.Crier and GT.Crier.active then GT.Crier.ToggleMenu() else GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_CRIER_IS_PAUSED_WHILE)) end
        elseif arg == "blacklist" or arg == "hoppers" or arg == "badguys" or arg == "bad" then
            GT.Report:Show("watchlist")   -- 2026.12.11.04: hoppers, watchlist and blacklists are the Bad Guys tab
        elseif arg == "space" then
            GT.Report:Show("bank")   -- 2026.12.11.03: bank space is on the Bank tab now
        elseif arg == "bank" or arg == "watchlist" or arg == "members" or arg == "inactive" then
            GT.Report:Show(arg)
        elseif arg == "trader" or arg == "week" or arg == "weekly" then
            GT.Report:Show("trader")
        elseif arg == "recruit" then
            GT.Report:Show("recruit")
        elseif arg == "guild" or arg == "motd" or arg == "ranks" then
            GT.Report:Show("guild")   -- 2026.12.17.05: the Guild tab
        elseif arg == "events" or arg == "event" then
            GT.Report:Show("events")
        elseif arg == "tour" then
            GT.Recruit:ToggleTour()
        elseif arg == "congrats" then
            GT.Milestones:SayNext()
        elseif arg == "sales" then
            GT.Report:Show("sales")
        elseif arg == "auto" or arg == "actions" then
            GT.Report:Show("auto")
        elseif arg == "history" or arg == "log" then
            GT.Report:Show("log")
        elseif arg == "status" then
            GT.History:PrintStatus()
            local bank = GT:GetModule("bank")
            if bank and bank.sv then bank:PrintStatus() end
            local capacity = GT:GetModule("capacity")
            if capacity and capacity.sv then capacity:PrintStatus() end
        elseif arg == "reset" or arg == "rescan" then
            GT:Rescan()
        elseif arg == "reset full" then
            GT:FullReset()
        elseif arg == "guilds" then
            for _, guildId in ipairs(GT.Util.GetGuildIds()) do
                GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_ALERTS_2), GT.Util.GuildName(guildId), GT:IsAlertGuild(guildId) and (GetString(SI_FURYSGUILDTOOLSET_ON)) or GetString(SI_FURYSGUILDTOOLSET_OFF))
            end
            GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_CHANGE_THIS_IN_GUILD_TOOLSET_SETTINGS))
        elseif arg == "settings" then
            GT.Settings:Open()
        elseif GT.Theme.SlashWord(arg) then
            -- 2026.12.21.10 (one-product review, B2): the same words after every Fury command (LibFury): move, options
        else
            GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_FURY_S_GUILD_TOOLSET_V_COMMANDS), GT.version)
            GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_FGT_OPEN_THE_REPORT_WINDOW))
            GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_FGT_START_OPEN_THE_START_HERE))
            -- No "|" here: ESO treats it as a text-formatting character and hides it.
            GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_FGT_GUILD_FGT_BANK_FGT_BADGUYS))
            GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_FGT_REPORT_NAME_THE_BANK_REPORT))
            GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_FGT_TOUR_START_OR_STOP_THE))
            GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_FGT_CONGRATS_PUT_THE_NEXT_MEMBER))
            GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_FGT_RAFFLE_OPEN_THE_RAFFLE_TAB))
            GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_FGT_CRIER_OR_FCRIER_OPEN_THE))
            GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_FGT_GUILDS_SHOW_WHICH_GUILDS_SEND))
            GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_FGT_RESET_REBUILD_BANK_ALERTS_AND))
            GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_FGT_RESET_FULL_ALSO_WIPE_THE))
            GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_FGT_STATUS_SHOW_WHAT_HISTORY_HAS))
            GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_FGT_SETTINGS_OPEN_THE_SETTINGS_PANEL))
            GT.Theme.SlashHelp("/fgt", "move", "help")
        end
    end
    -- 2026.12.08.01: /furygt is the addon's own command; /gt is only taken when it is free.
    -- 2026.12.13 (Albert, Z1/G3): f names for every slash command. The f name is only set when no other addon has it; the old name keeps working.
    GT.Theme.Slash(Slash, "/furygt", "/fgt", "/gt")
end

EVENT_MANAGER:RegisterForEvent(GT.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
