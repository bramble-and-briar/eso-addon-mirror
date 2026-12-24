-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- DailyTracker: Low-overhead multi-account ESO daily & mail expiration tracker.
-- Strictly self-contained; only interacts with other addons via documented public APIs.

if LibExtendedJournal then
    LibExtendedJournal.Used = true
end

DailyTracker = DailyTracker or {}
local DT = DailyTracker

DT.name = "DailyTracker"
DT.displayName = "DailyTracker"
DT.version = "1.1.3"

-- Keybind label
ZO_CreateStringId("SI_BINDING_NAME_DAILYTRACKER_TOGGLE", "Toggle DailyTracker")

-- Runtime identity (populated at load)
DT.account = GetDisplayName()
DT.charId = GetCurrentCharacterId()
DT.charName = ""

local function RefreshLiveCharName()
    local liveName = zo_strformat("<<1>>", GetUnitName("player"))
    if liveName ~= "" then
        DT.charName = liveName
    end
end
RefreshLiveCharName()

function DT.NormalizeServerName(rawServer)
    if type(rawServer) ~= "string" or rawServer == "" then return "" end
    local lower = rawServer:lower()
    if lower == "pts" or lower:find("pts", 1, true) then
        return "PTS"
    elseif lower == "eu" or lower:find("^eu%s") or lower:find("%-eu$") or lower:find("eu megaserver", 1, true) then
        return "EU"
    elseif lower == "na" or lower:find("^na%s") or lower:find("na megaserver", 1, true)
        or lower:find("^xb1live") or lower:find("^ps4live") or lower:find("^ps5live")
        or lower:find("live$")
    then
        return "NA"
    end
    return rawServer
end

local worldName = GetWorldName()
local normWorld = DT.NormalizeServerName(worldName)
if normWorld == "EU" or normWorld == "PTS" then
    DT.server = normWorld
else
    DT.server = "NA"
end

local initialized = false
local playerActivatedOnce = false

local DEACTIVATE_THROTTLE_SECONDS = 120
local pendingSessionEnd = false
local pendingDailyReset = false
local HandleSlash

function DT.SafeLower(str)
    if type(str) ~= "string" or str == "" then return "" end
    if zo_strlower then
        return zo_strlower(str)
    end
    return str:lower()
end

function DT.IsGamepadMode()
    return (IsInGamepadPreferredMode and IsInGamepadPreferredMode()) == true
end

function DT.IsConsoleUI()
    return (ZO_IsConsoleOrGameCoreUI and ZO_IsConsoleOrGameCoreUI()) == true
end

function DT.RefreshUI()
    if DT.UI and DT.UI.RefreshIfVisible then
        DT.UI.RefreshIfVisible()
    end
end

function DT.Msg(text)
    if CHAT_ROUTER then
        CHAT_ROUTER:AddSystemMessage(string.format("|c88CCFF[DailyTracker]|r %s", tostring(text)))
    elseif d then
        d(string.format("[DailyTracker] %s", tostring(text)))
    end
end

local function OnPlayerActivated()
    pendingSessionEnd = false
    RefreshLiveCharName()

    if not playerActivatedOnce then
        playerActivatedOnce = true
        pendingDailyReset = false
        if DT.DataStore and DT.DataStore.PruneDeletedCharacters then
            DT.DataStore.PruneDeletedCharacters(DT.server, DT.account)
        end
        if DT.Trackers then
            DT.Trackers.SnapshotAll("login")
            DT.Trackers.RegisterMinimalEvents()
        end

        DT.RefreshUI()
    elseif pendingDailyReset then
        pendingDailyReset = false
        if DT.Trackers and DT.Trackers.SnapshotAll then
            DT.Trackers.SnapshotAll("reset")
        end
        DT.RefreshUI()
    end

    -- Ultra-lightweight load-screen checks: register zone-scoped listeners ONLY while inside
    -- Dragonguard Sanctum or the account's own Primary Home (unregistered everywhere else).
    if DT.Trackers and DT.Trackers.UpdateDragonguardZoneListener then
        DT.Trackers.UpdateDragonguardZoneListener()
    end
    if DT.Trackers and DT.Trackers.UpdatePrimaryHomeStationListener then
        DT.Trackers.UpdatePrimaryHomeStationListener()
    end
end

local function OnPlayerDeactivated()
    if not initialized or not playerActivatedOnce then return end
    if GetUnitName("player") == "" then return end

    if not pendingSessionEnd then
        local charRec = DT.DataStore and DT.DataStore.GetCharacterRecord(DT.server, DT.account, DT.charId, false)
        local lastSnap = (charRec and charRec.lastSeen) or 0
        if (GetTimeStamp() - lastSnap) < DEACTIVATE_THROTTLE_SECONDS then
            return
        end
    end

    if DT.Trackers then
        DT.Trackers.SnapshotAll("logout")
    end
end

local function MarkPendingSessionEnd()
    pendingSessionEnd = true
end

local function ClearPendingSessionEnd()
    pendingSessionEnd = false
end

local function OnAddOnLoaded(eventCode, addonName)
    EVENT_MANAGER:UnregisterForEvent(DT.name, EVENT_ADD_ON_LOADED)

    RefreshLiveCharName()

    DT.DataStore.Initialize()
    DT.Settings.Initialize()
    DT.UI.Initialize()

    -- Slash commands (avoid clobbering another addon's /dt if already registered)
    if not SLASH_COMMANDS["/dt"] then
        SLASH_COMMANDS["/dt"] = function(args) HandleSlash(args) end
    end
    SLASH_COMMANDS["/dailytracker"] = function(args) HandleSlash(args) end

    -- Track explicit logout/quit so deactivation always flushes fresh state,
    -- while ordinary zone/wayshrine load screens remain throttled.
    -- (/reloadui skips EVENT_PLAYER_DEACTIVATED and re-snapshots on post-reload activation.)
    ZO_PreHook("Logout", MarkPendingSessionEnd)
    ZO_PreHook("Quit", MarkPendingSessionEnd)
    if CancelLogout then
        ZO_PreHook("CancelLogout", ClearPendingSessionEnd)
    end
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_LOGOUT_DEFERRED, MarkPendingSessionEnd)
    if EVENT_LOGOUT_DISALLOWED then
        EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_LOGOUT_DISALLOWED, ClearPendingSessionEnd)
    end

    -- One-shot login snapshot + guarded/throttled deactivation snapshot
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_PLAYER_DEACTIVATED, OnPlayerDeactivated)

    -- Refresh active character/account state and visible UI shortly after daily server reset
    if DT.ResetTime and DT.ResetTime.RegisterResetCallback then
        DT.ResetTime.RegisterResetCallback(function()
            if not initialized then return end
            if playerActivatedOnce and GetUnitName("player") ~= "" and DT.Trackers and DT.Trackers.SnapshotAll then
                pendingDailyReset = false
                DT.Trackers.SnapshotAll("reset")
            else
                pendingDailyReset = true
            end
            DT.RefreshUI()
        end)
    end

    initialized = true
end

local function PrintSlashHelp()
    DT.Msg("/dt (or /dailytracker) - toggle grid | /dt settings - open addon settings | /dt refresh - snapshot current character | /dt alerts - print account alerts | /dt verifyids - verify catalog quest/achievement IDs | /dt forget <NA|EU|PTS> <@account> - remove stored account | /dt help - show commands")
end

HandleSlash = function(args)
    if not initialized then return end
    local rawTrim = zo_strtrim(args or "")
    local cmd = rawTrim:lower()
    if cmd == "" then
        DT.ToggleUI()
    elseif cmd == "settings" or cmd == "config" or cmd == "options" then
        local opened = false
        if DT.UI and DT.UI.OnSettingsClicked then
            opened = DT.UI.OnSettingsClicked() == true
        elseif DT.Settings and DT.Settings.OpenPanel then
            opened = DT.Settings.OpenPanel() == true
        end
        if not opened then
            DT.Msg("Settings panel is unavailable (ensure LibHarvensAddonSettings or LibAddonMenu-2.0 is enabled).")
        end
    elseif cmd == "refresh" or cmd == "scan" then
        if DT.Trackers then
            DT.Trackers.SnapshotAll("manual")
        end
        if DT.RowBuilder and DT.RowBuilder.InvalidateStickerbookCache then
            DT.RowBuilder.InvalidateStickerbookCache(false)
        end
        DT.RefreshUI()
        DT.Msg("Character snapshot refreshed.")
    elseif cmd == "alerts" then
        if not (DT.RowBuilder and DT.RowBuilder.GetAccountAlerts) then
            DT.Msg("Account alerts are unavailable.")
            return
        end
        local alerts = DT.RowBuilder.GetAccountAlerts()
        if #alerts == 0 then
            DT.Msg("No account mail or login alerts.")
        else
            for _, alert in ipairs(alerts) do
                DT.Msg(alert.text)
            end
        end
    elseif cmd == "verifyids" then
        if DT.Trackers and DT.Trackers.VerifyCatalogIds then
            DT.Trackers.VerifyCatalogIds()
        else
            DT.Msg("Catalog ID verification is unavailable.")
        end
    elseif cmd == "forget" or cmd:sub(1, 7) == "forget " then
        local srvArg, acctArg = rawTrim:match("^[Ff][Oo][Rr][Gg][Ee][Tt]%s+(%S+)%s+(.+)$")
        if acctArg then
            acctArg = zo_strtrim and zo_strtrim(acctArg) or acctArg:match("^%s*(.-)%s*$")
        end
        if not srvArg or not acctArg or acctArg == "" then
            DT.Msg("Usage: /dt forget <NA|EU|PTS> <@account>")
            return
        end
        local server = srvArg:upper()
        local normAcct = DT.DataStore.NormalizeAccountName(acctArg)
        if normAcct == "" then
            DT.Msg("Invalid account name: " .. acctArg)
            return
        end
        if server == DT.server and normAcct == DT.DataStore.NormalizeAccountName(DT.account) then
            DT.Msg(string.format("Cannot forget the currently logged-in account (%s on %s).", normAcct, server))
            return
        end
        if DT.DataStore.DeleteAccount(server, normAcct) then
            if DT.Settings and DT.Settings.RefreshHiddenDropdowns then
                DT.Settings.RefreshHiddenDropdowns()
            end
            DT.RefreshUI()
            DT.Msg(string.format("Removed stored data for %s (%s).", normAcct, server))
        else
            DT.Msg(string.format("No stored data found for %s (%s).", normAcct, server))
        end
    elseif cmd == "help" then
        PrintSlashHelp()
    else
        DT.Msg("Unknown command: " .. cmd)
        PrintSlashHelp()
    end
end

function DT.ToggleUI()
    if not initialized then return end
    if DT.UI and DT.UI.ToggleWindow then
        DT.UI.ToggleWindow()
    end
end

EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
EVENT_MANAGER:AddFilterForEvent(DT.name, EVENT_ADD_ON_LOADED, REGISTER_FILTER_ADDON_NAME, DT.name)
