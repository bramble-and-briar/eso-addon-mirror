local addonName = "SheatheTimer"
local sampleIntervalMs = 200
local settings
local drawnSince
local wieldUnavailable

local function ResetTimer()
    drawnSince = nil
end

local function CheckWeapons()
    if IsUnitInCombat("player") or IsUnitDead("player") or IsMounted()
        or ArePlayerWeaponsSheathed() then
        ResetTimer()
        return
    end

    local now = GetFrameTimeMilliseconds()
    drawnSince = drawnSince or now
    if now - drawnSince >= settings.seconds * 1000 then
        ResetTimer()
        local ok = pcall(TogglePlayerWield)
        if not ok then
            wieldUnavailable = true
            EVENT_MANAGER:UnregisterForUpdate(addonName)
            d("Sheathe Timer: ESO blocked automatic weapon sheathing on this client.")
        end
    end
end

local function UpdatePolling()
    ResetTimer()
    EVENT_MANAGER:UnregisterForUpdate(addonName)
    if settings.enabled and not wieldUnavailable then
        EVENT_MANAGER:RegisterForUpdate(addonName, sampleIntervalMs, CheckWeapons)
    end
end

local function Configure(input)
    if wieldUnavailable then
        d("Sheathe Timer: automatic weapon sheathing is unavailable on this client.")
        return
    end

    input = (input or ""):match("^%s*(.-)%s*$"):lower()
    if input == "" then
        local state = settings.enabled and "on" or "off"
        d(string.format("Sheathe Timer is %s (%d seconds). Use /sheathetimer 1-120, on, or off.", state, settings.seconds))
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
        ResetTimer()
        EVENT_MANAGER:UnregisterForUpdate(addonName)
    end)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_PLAYER_COMBAT_STATE, ResetTimer)
end)
