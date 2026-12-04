-- BrightGuard
-- Author: Animosity
-- Version: 1.3.0
--
-- Fixes the PS5 bug where login resets brightness to dark default (gamma 100).
--
-- Technical background (PS5 console only):
--   - The game stores your calibration value in a saved setting.
--   - At login, it pre-sets CVar GAMMA_ADJUSTMENT to 100 on purpose via state manager.
--   - ApplySettings makes the engine use the stored value again.
--   - BUT: during startup the game may call ApplySettings destructively before we can restore.
--
-- This addon (v1.3.0):
--   - Immediately attempts to restore after player activated event.
--   - If it fails ("unchanged"), polls at 5s, 10s intervals for up to 30s total.
--   - Stops if ApplySettings returns "overwrote" — you must re-save in Calibrate Brightness.
--   - Provides an in-game panel (/brightguard) showing Saved vs Live + Restore button.

if BRIGHTGUARD then return end

local addon = { name = "BrightGuard", }

-- Display name from manifest Title line.
local DISPLAY_NAME = "BrightGuard 1.3.0"

local AUTHOR = "Animosity"
local SLASH = "/brightguard"
local CVAR = "GAMMA_ADJUSTMENT"
local APPLY = "ApplySettings"

-- Immediate restore attempt after player activated event.
-- If it fails ("unchanged"), we poll at increasing intervals for up to 30s total.
local POLL_INTERVALS_MS = { 5000, 10000 }
local MAX_POLL_ATTEMPTS = #POLL_INTERVALS_MS + 1
local MAX_AUTOMATIC_CALLS = 5

-- Total window after first failed attempt before giving up on auto-restore.
local TOTAL_WINDOW_MS = 30000

-- Tolerance for "equal" comparison (CVar is a string like "100.000000").
local TOLERANCE = 0.5

-- Log entries to keep.
local LOG_LIMIT = 60

---------------------------------------------------------------------------
-- Output helpers
---------------------------------------------------------------------------

local function Say(text)
    if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
        CHAT_ROUTER:AddSystemMessage(text)
    elseif CHAT_SYSTEM and CHAT_SYSTEM.AddMessage then
        CHAT_SYSTEM:AddMessage(text)
    else
        d(text)
    end
end

local function Line(text, ...)
    if select("#", ...) > 0 then
        local ok, formatted = pcall(string.format, text, ...)
        Say(ok and formatted or text)
    else
        Say(text)
    end
end

addon.Line = Line

local function NowMs()
    return GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0
end

local loadedAtMs = NowMs()
addon.log = {}

local function Log(text, ...)
    local ok, message = pcall(string.format, text, ...)
    if not ok then message = text end
    local log = addon.log
    log[#log + 1] = string.format("+%.1fs %s", (NowMs() - loadedAtMs) / 1000, message)
    if #log > LOG_LIMIT then table.remove(log, 1) end
end

---------------------------------------------------------------------------
-- Reading the two brightness values
---------------------------------------------------------------------------

local function Same(a, b)
    return a ~= nil and b ~= nil and math.abs(a - b) < TOLERANCE
end

local function Quoted(ok, value)
    if not ok then return "error: " .. tostring(value) end
    return string.format("%q", tostring(value))
end

-- The live CVar the renderer follows.
local function ReadLive()
    if not GetCVar then return nil end
    local ok, raw = pcall(GetCVar, CVAR)
    return ok and tonumber(raw) or nil
end

local function RawLive()
    if not GetCVar then return "n/a" end
    return Quoted(pcall(GetCVar, CVAR))
end

-- Whether the setting API is available.
local function SettingAvailable()
    return GetSetting ~= nil and SETTING_TYPE_GRAPHICS ~= nil
        and GRAPHICS_SETTING_GAMMA_ADJUSTMENT ~= nil
end

-- The saved value from the game's profile.
local function ReadSaved()
    if not SettingAvailable() then return nil end
    local ok, raw = pcall(GetSetting, SETTING_TYPE_GRAPHICS, GRAPHICS_SETTING_GAMMA_ADJUSTMENT)
    return ok and tonumber(raw) or nil
end

local function RawSaved()
    if not SettingAvailable() then return "n/a" end
    return Quoted(pcall(GetSetting, SETTING_TYPE_GRAPHICS, GRAPHICS_SETTING_GAMMA_ADJUSTMENT))
end

---------------------------------------------------------------------------
-- Classifying client functions (protected/private/neither)
---------------------------------------------------------------------------

local function Classify(name)
    if not (IsProtectedFunction and IsPrivateFunction) then return "n/a" end
    local okProtected, protected = pcall(IsProtectedFunction, name)
    local okPrivate, private = pcall(IsPrivateFunction, name)
    if not (okProtected and okPrivate) then return "unreadable" end
    if protected and private then return "protected+private" end
    return protected and "protected" or (private and "private" or "neither")
end

-- Call counter for status display.
addon.calls = 0

local function Invoke(name)
    local class = Classify(name)
    if class == "neither" then
        local fn = _G[name]
        if not fn then return "skipped (not defined)" end
        local ok, err = pcall(fn)
        return ok and "called" or ("ERROR " .. tostring(err))
    elseif class == "protected" and CallSecureProtected then
        local ok, success = pcall(CallSecureProtected, name)
        return ok and ("called through CallSecureProtected, returned " .. tostring(success))
            or ("ERROR " .. tostring(success))
    end
    return "skipped (" .. class .. ")"
end

---------------------------------------------------------------------------
-- Restoring the saved brightness
---------------------------------------------------------------------------

local function Restore(reason, manual)
    -- If halted (earlier call overwrote), stop unless manual.
    if addon.halted and not manual then
        addon.lastResult = "halted"
        Log("%s: not calling %s again, an earlier call overwrote the saved brightness", reason, APPLY)
        return addon.lastResult
    end

    local saved, live = ReadSaved(), ReadLive()
    if saved == nil or live == nil then
        addon.lastResult = "unreadable"
        Log("%s: cannot read values (live %s, saved %s)", reason, RawLive(), RawSaved())
        return addon.lastResult
    end

    -- Already in sync?
    if Same(live, saved) then
        addon.lastResult = "agree"
        Log("%s: live %.2f already matches saved brightness", reason, live)
        return addon.lastResult
    end

    -- Count calls this session.
    addon.calls = (addon.calls or 0) + 1
    if not manual and addon.calls > MAX_AUTOMATIC_CALLS then
        addon.lastResult = "unchanged"
        Log("%s: live %.2f, saved %.2f, but %s already tried %d times this session", reason, live, saved, APPLY, MAX_AUTOMATIC_CALLS)
        return addon.lastResult
    end

    -- Try to restore.
    local outcome = Invoke(APPLY)
    local liveAfter, savedAfter = ReadLive(), ReadSaved()

    -- Check result:
    --   pushed: live now equals saved AND saved didn't change -> success
    --   overwrote: saved changed (game replaced it with 100) -> halt
    --   unchanged: live didn't move to saved, and saved stayed same
    if Same(liveAfter, saved) and (savedAfter == nil or Same(savedAfter, saved)) then
        addon.lastResult = "pushed"
    elseif savedAfter ~= nil and not Same(savedAfter, saved) then
        -- The game overwrote our saved value! Halt.
        addon.lastResult = "overwrote"
        addon.halted = true
    else
        addon.lastResult = "unchanged"
    end

    Log("%s: %s; live %.2f -> %s, saved %.2f -> %s => %s", reason, APPLY, outcome, live, tostring(liveAfter), saved, tostring(savedAfter), addon.lastResult)
    return addon.lastResult
end

-- Same as Restore but respects the login restore toggle.
local function RestoreAtLogin(reason)
    if not addon.account or addon.account.enabled == false then
        addon.lastResult = "off"
        Log("%s: restoring at login is off, game left alone", reason)
        return addon.lastResult
    end
    return Restore(reason, false)
end

local function Failed()
    local result = addon.lastResult
    return result == "unchanged" or result == "overwrote" or result == "unreadable" or result == "halted"
end

---------------------------------------------------------------------------
-- Slash command
---------------------------------------------------------------------------

local function Usage()
    Line(SLASH .. "              show status: saved/live values, last result, log")
    Line(SLASH .. " resync       restore now (bypasses limits)")
    Line(SLASH .. " on | off     toggle auto-restore at login")
end

local function Status()
    local account = addon.account
    local hdr
    if IsSystemUsingHDR then
        local ok, value = pcall(IsSystemUsingHDR)
        hdr = ok and tostring(value) or "unreadable"
    else
        hdr = "n/a"
    end

    Line("|cFF9C27BrightGuard|r")
    Line("  restore at login : %s", (account and account.enabled == false) and "off" or "on")
    Line("  live brightness  : %s   (%s, HDR %s)", RawLive(), CVAR, hdr)
    Line("  saved brightness : %s   (GRAPHICS_SETTING_GAMMA_ADJUSTMENT)", RawSaved())
    Line("  calls this session: %d", addon.calls or 0)
    Line("  client classes     : %s %s", APPLY, Classify(APPLY))
    Line("  last result        : %s", tostring(addon.lastResult))
    if Failed() then
        Line("|cFF4B18Issue:|r %s", addon.lastResult)
        if addon.halted then
            Line("  |cFF4B18Fix:|r Re-calibrate brightness in-game and type %s resync again.", SLASH)
        else
            Line("  type %s for details.", SLASH)
        end
    end

    Line("  log:")
    for _, entry in ipairs(addon.log) do
        Line("    %s", entry)
    end
end

local function Describe(result)
    if result == "pushed" then return "done -- screen now follows your saved brightness"
    elseif result == "agree"   then return "nothing to do -- already at saved brightness"
    elseif result == "overwrote" then
        return "the game overwrote your saved brightness; re-calibrate in-game and try again"
    end
    return "not restored (" .. tostring(result) .. ")"
end

local function RestoreNow(reason)
    addon.calls = 0 -- reset counter on manual restore
    local result = Restore(reason, true)
    Line("%s: %s", DISPLAY_NAME:gsub("1%.[%d]*$", ""), Describe(result))
    if Failed() then
        Line("  type %s for details.", SLASH)
    end
    return result
end

local function OnSlash(text)
    local command = (text or ""):match("^%s*(.-)%s*$"):lower()

    if command == "" or command == "status" then Status(); return end
    if command == "resync" or command == "restore" then RestoreNow("slash resync"); return end
    if command == "on" then
        addon.account.enabled = true
        Log("slash on: auto-restore at login turned on")
        Line("restoring the saved brightness at login is on")
        return
    end
    if command == "off" then
        addon.account.enabled = false
        Log("slash off: auto-restore at login turned off")
        Line("restoring the saved brightness at login is off -- game keeps whatever it loads")
        return
    end
    if tonumber(command) then
        Line("a brightness cannot be set from an add-on on console. Set it in Calibrate Brightness.")
        return
    end
    Usage()
end

---------------------------------------------------------------------------
-- Bootstrap: load-time setup and player activation handler
---------------------------------------------------------------------------

local function OnPlayerActivated()
    -- Only run once per session (true login).
    if addon.activated then return end
    addon.activated = true

    -- If auto-restore is off, skip all of this.
    if RestoreAtLogin("player activated") == "off" then return end

    -- Immediate restore attempt (covers any synchronous game call during load).
    local function TryRestoreNow()
        local result = Restore("immediate post-login")
        if Failed() and Same(ReadLive(), ReadSaved()) then
            Log("immediate failed but live=%s matches saved; polling to wait for game state", RawLive())
            -- Poll at intervals until window expires or success.
            for index, intervalMs in ipairs(POLL_INTERVALS_MS) do
                local isLast = index == #POLL_INTERVALS_MS
                zo_callLater(function() Restore(string.format("poll +%ds (%d/%d)", math.floor(intervalMs/1000), addon.calls or 0, MAX_POLL_ATTEMPTS)) end, intervalMs + (NowMs() - loadedAtMs))
                if isLast and Failed() then
                    -- Window expired without success.
                    addon:ReportFailure()
                    break
                end
            end
        elseif result == "overwrote" or result == "halted" then
            addon:ReportFailure()
        end
    end

    TryRestoreNow()
end

local function OnAddOnLoaded(_, loadedName)
    if loadedName ~= addon.name then return end
    EVENT_MANAGER:UnregisterForEvent(addon.name, EVENT_ADD_ON_LOADED)

    -- Account-wide saved data (toggle for auto-restore at login).
    addon.account = ZO_SavedVars:NewAccountWide("BrightGuard_Data", 1, nil, { enabled = true })

    -- Clear any old brightness value that was never applied.
    if addon.account.gamma then addon.account.gamma = nil end

    SLASH_COMMANDS[SLASH] = OnSlash

    Log("addon loaded: live %s, saved %s", RawLive(), RawSaved())

    EVENT_MANAGER:RegisterForEvent(addon.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

local function ReportFailure()
    if addon.lastResult == "overwrote" or addon.halted then
        Line("|cFF9C27BrightGuard|r: the game overwrote your saved brightness instead. Re-calibrate in-game Calibrate Brightness, then type %s resync.", SLASH)
    else
        Line("|cFF9C27BrightGuard|r: could not restore (%s). Type %s for details.", addon.lastResult, SLASH)
    end
end

addon:ReportFailure = ReportFailure

-- Register the add-on.
local function OnAddOnManager()
    local manager = GetAddOnManager and GetAddOnManager()
    if not manager then return end
    for index = 1, manager:GetNumAddOns() do
        local name, title = manager:GetAddOnInfo(index)
        if name == addon.name then
            OnAddOnLoaded(nil, title)
            break
        end
    end
end

EVENT_MANAGER:RegisterForEvent(addon.name, EVENT_ADD_ON_LOADED, function(_, loadedName)
    OnAddOnManager()
end)
