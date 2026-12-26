local addonName = "SheatheTimer"
local sampleIntervalMs = 200
local settings
local drawnSince
local attempted
local sheathedSince
local lastAttempt
local wieldUnavailable

local function IsPvPZone()
    return (type(IsPlayerInAvAWorld) == "function" and IsPlayerInAvAWorld())
        or (type(IsActiveWorldBattleground) == "function" and IsActiveWorldBattleground())
end

local function IsPvP()
    if IsPvPZone() then
        return true
    end
    local duel = type(GetDuelInfo) == "function" and GetDuelInfo()
    return duel and (duel == DUEL_STATE_COUNTDOWN or duel == DUEL_STATE_DUELING)
end

local function ResetTimer()
    drawnSince = nil
end

local function ResetDrawnPeriod()
    ResetTimer()
    attempted, sheathedSince = nil, nil
end

local function CheckWeapons()
    if IsPvP() then
        ResetDrawnPeriod()
        return
    end
    if IsUnitInCombat("player") or IsUnitDead("player") or IsMounted() then
        ResetTimer()
        sheathedSince = nil
        return
    end

    local now = GetFrameTimeMilliseconds()
    if ArePlayerWeaponsSheathed() then
        ResetTimer()
        if attempted then
            sheathedSince = sheathedSince or now
            if now - sheathedSince >= 600 then
                ResetDrawnPeriod()
            end
        end
        return
    end

    sheathedSince = nil
    if attempted then
        return
    end
    drawnSince = drawnSince or now
    if now - drawnSince >= settings.seconds * 1000 then
        ResetTimer()
        attempted = true
        lastAttempt = now
        local ok, result = pcall(TogglePlayerWield)
        if not ok or result == false then
            d("Sheathe Timer: ESO rejected the last attempt. Waiting for a new draw or combat.")
        end
    end
end

local function UpdatePolling()
    ResetDrawnPeriod()
    EVENT_MANAGER:UnregisterForUpdate(addonName)
    if settings.enabled and not wieldUnavailable and not IsPvPZone() then
        EVENT_MANAGER:RegisterForUpdate(addonName, sampleIntervalMs, CheckWeapons)
    end
end

local function Configure(input)
    if wieldUnavailable then
        d("Sheathe Timer: automatic weapon sheathing is unavailable on this client.")
        return
    end

    input = (input or ""):match("^%s*(.-)%s*$"):lower()
    if input == "" or input == "status" then
        local state = settings.enabled and (IsPvP() and "paused in PvP" or "on") or "off"
        d(string.format("Sheathe Timer 1.0.3 is %s (%d seconds). Use /sheathetimer 1-120, on, or off.", state, settings.seconds))
        if lastAttempt then
            d(string.format("Sheathe Timer: last attempt %.1f seconds ago. %s.",
                math.max(0, GetFrameTimeMilliseconds() - lastAttempt) / 1000,
                attempted and "waiting for a new draw or combat" or "ready for the next draw"))
        end
        return
    end

    if input == "on" or input == "off" then
        settings.enabled = input == "on"
    else
        local seconds = tonumber(input:match("^%d+$") or "")
        if not seconds or seconds < 1 or seconds > 120 then
            d("Sheathe Timer: enter a whole number from 1 to 120, on, or off.")
            return
        end
        settings.seconds = seconds
        settings.enabled = true
    end

    UpdatePolling()
    if settings.enabled then
        d(string.format("Sheathe Timer set to %d seconds.", settings.seconds))
    else
        d("Sheathe Timer disabled.")
    end
end

EVENT_MANAGER:RegisterForEvent(addonName, EVENT_ADD_ON_LOADED, function(_, loadedName)
    if loadedName ~= addonName then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(addonName, EVENT_ADD_ON_LOADED)
    wieldUnavailable = type(ArePlayerWeaponsSheathed) ~= "function"
        or type(TogglePlayerWield) ~= "function"
        or (type(IsProtectedFunction) == "function" and IsProtectedFunction("TogglePlayerWield"))

    settings = ZO_SavedVars:NewAccountWide("SheatheTimerSaved", 1, nil, {
        enabled = true,
        seconds = 5,
    })
    if SLASH_COMMANDS then
        SLASH_COMMANDS["/sheathetimer"] = Configure
    end
    if wieldUnavailable then
        d("Sheathe Timer: automatic weapon sheathing is unavailable on this client.")
    end
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_PLAYER_ACTIVATED, UpdatePolling)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_PLAYER_DEACTIVATED, function()
        ResetDrawnPeriod()
        lastAttempt = nil
        EVENT_MANAGER:UnregisterForUpdate(addonName)
    end)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        if inCombat then
            ResetDrawnPeriod()
        end
    end)
end)
