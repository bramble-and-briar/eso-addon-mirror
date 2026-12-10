-- Each package carries this file so the add-ons can run independently.
GeurtsESOBeast = GeurtsESOBeast or {}
local beast = GeurtsESOBeast
if beast.log then return end

local log = {}
beast.log = log

local capacity, milestoneCapacity = 500, 48
-- Both rings must fit within the watcher's 512 KiB history limit after ESO escapes messages.
local maxMessageBytes = 384
local milestoneEvents = {
    ["transition-started"] = true,
    ["transition-finished"] = true,
    ["prepare-for-jump"] = true,
    ["jump-failed"] = true,
    ["player-teleported-locally"] = true,
    ["server-disconnected"] = true,
    ["logout-requested"] = true,
    ["logout-confirmed"] = true,
    ["logout-canceled"] = true,
    ["logout-deferred"] = true,
    ["logout-disallowed"] = true,
}
local displayLimit = 12
local histories = {}
local writeOrder = setmetatable({}, {__mode = "k"})
local writeSequence = 0
local mirror

local function IsRingIndex(index, ringCapacity)
    return type(index) == "number" and index >= 1 and index <= ringCapacity and index % 1 == 0
end

local function NormalizeMessage(message, limit)
    limit = limit or maxMessageBytes
    if #message > limit then
        local last = limit - 3
        -- Cut before a partial UTF-8 character.
        while last > 0 do
            local nextByte = string.byte(message, last + 1)
            if nextByte < 128 or nextByte >= 192 then break end
            last = last - 1
        end
        message = message:sub(1, last) .. "..."
    end
    return (message:gsub("[%z\1-\31\127]", " "))
end

function log.For(addon, feature)
    local logger, lastSample = {}, {}
    local prefix = addon .. "/" .. feature
    local isDiagnostics = feature == "Diagnostics"

    function logger.Event(event, ...)
        local history = histories[addon]
        if not history then return end
        if isDiagnostics and milestoneEvents[event] then history = history.milestones end
        local parts = {prefix, event}
        for index = 1, select("#", ...) do
            local value = select(index, ...)
            local kind = type(value)
            if kind == "boolean" or kind == "number" or kind == "string" then
                parts[#parts + 1] = tostring(value)
            end
        end
        local message = NormalizeMessage(table.concat(parts, " "))
        writeSequence = writeSequence + 1
        local entry = {
            time = GetTimeStamp(),
            elapsed = GetGameTimeMilliseconds(),
            sequence = writeSequence,
            message = message,
        }
        writeOrder[entry] = writeSequence
        history.entries[history.next] = entry
        history.next = history.next % history.capacity + 1
        -- LibDebugLogger reserves the Verbose level for its own explicit whitelist.
        if mirror then mirror:Debug("[verbose] %s", message) end
    end

    function logger.Sample(event, ...)
        if not histories[addon] then return end
        local now = GetFrameTimeMilliseconds()
        local previous = lastSample[event]
        if previous and now >= previous and now - previous < 30000 then return end
        lastSample[event] = now
        logger.Event(event, ...)
    end

    return logger
end

local diagnosticsStarted = false
local diagnosticAddons = {
    GeurtsWoodlandHUD = true,
    GeurtsESOBeastMinimap = true,
    GeurtsBuildSnapshot = true,
    GeurtsESOBeastPerformance = true,
}

local function FindErrorFrames(message, firstLine)
    local origin, firstFrame, previous
    local frames = {}
    for addon, file, line in message:sub(1, 8192):gmatch("user:/AddOns/([^/:%c]+)/([^:%c]+):(%d+)") do
        if diagnosticAddons[addon] then
            local key = addon .. "/" .. file .. ":" .. line
            if key ~= previous then
                previous = key
                origin = origin or addon
                firstFrame = firstFrame or NormalizeMessage(file, 90) .. ":" .. line
                frames[#frames + 1] = addon:sub(7) .. "/" .. NormalizeMessage(file, 42) .. ":" .. line
                if #frames == 4 then break end
            end
        end
    end
    if origin then return origin, firstFrame, #frames > 1 and table.concat(frames, " <- ") or nil end
    local addon = firstLine:match("user:/AddOns/([^/]+)/")
    if diagnosticAddons[addon] then return addon, "unknown" end
end

local function ParseLuaError(message)
    if type(message) ~= "string" then return end
    local firstLine = NormalizeMessage(message:match("^[^\r\n]*"), 180)
    local origin, frame, stack = FindErrorFrames(message, firstLine)
    return origin, frame, stack, firstLine
end

local function RecordStartupErrors(trace, maxErrorSignatures)
    -- ESO's error frame receives errors before any of our add-ons can attach their logger.
    local errorFrame = ZO_ERROR_FRAME
    if not errorFrame then return end
    local recorded = 0
    local maxStartupErrorsToRead = 64
    for index = 1, maxStartupErrorsToRead do
        local errorData = errorFrame:GetError(index)
        if not errorData then break end
        local origin, frame, stack, firstLine = ParseLuaError(errorData.errorString)
        if origin then
            local code = errorData.errorCode or "unavailable"
            trace.Event("startup-lua-error", "addon", origin, "code", code,
                "occurrences", errorData.count, "frame", frame, firstLine)
            if stack then trace.Event("startup-lua-error-stack", "code", code, stack) end
            recorded = recorded + 1
            if recorded >= maxErrorSignatures then break end
        end
    end
end

local function StartDiagnostics(addon, packageName)
    local trace = log.For(addon, "Diagnostics")
    local namespace = "GeurtsESOBeastDiagnostics"
    local lastSample = GetFrameTimeMilliseconds()
    local lastActive, lastLoading, lastZone
    local lastKnownZone = 0
    local worldSuspended = false
    local guiProgress = {}
    local transitionId, transition = 0, nil
    local errors, firstErrorAt, suppressedErrors = {}, nil, 0
    local errorWindowMs, maxErrorSignatures = 2000, 16

    local function FlushRepeatedErrors()
        for _, entry in ipairs(errors) do
            if entry.repeats > 0 then
                trace.Event("lua-error-repeated", "addon", entry.addon, "code", entry.code,
                    "additional-occurrences", entry.repeats, "transition", entry.transition, "frame", entry.frame, entry.line)
            end
        end
        if suppressedErrors > 0 then trace.Event("lua-errors-suppressed", "count", suppressedErrors) end
        errors, firstErrorAt, suppressedErrors = {}, nil, 0
    end

    local function FlushExpiredErrors(now)
        if firstErrorAt and (now < firstErrorAt or now - firstErrorAt >= errorWindowMs) then
            FlushRepeatedErrors()
        end
    end

    local function PlayerZone()
        local zoneIndex = GetUnitZoneIndex("player")
        local zone = zoneIndex and zoneIndex > 0 and GetZoneId(zoneIndex) or 0
        if zone > 0 then lastKnownZone = zone end
        return zone
    end

    local function CanReadWorld(active, loading)
        return active and not loading and not worldSuspended
    end

    local function Capture(event, ...)
        local context = transition and string.format("transition %d elapsed-ms %d", transitionId,
            math.max(0, GetGameTimeMilliseconds() - transition.startedAt))
        local active, loading = IsPlayerActivated(), SCENE_MANAGER.isLoadingScreenShown == true
        if CanReadWorld(active, loading) then
            trace.Event(event, context, "zone", PlayerZone(), "active", active, "loading", loading,
                "dead", IsUnitDead("player"), "combat", IsUnitInCombat("player"),
                "fps", math.floor(GetFramerate() + 0.5), "ping", GetLatency(), ...)
        else
            trace.Event(event, context, "last-zone", lastKnownZone, "active", active, "loading", loading,
                "world-suspended", worldSuspended, "fps", math.floor(GetFramerate() + 0.5), "ping", GetLatency(), ...)
        end
    end

    local function StartTransition(source)
        -- A transition event can arrive before ESO updates the scene and activation flags.
        worldSuspended = true
        if transition then
            if source ~= "loading-screen" then transition.activated = nil end
            return
        end
        transitionId = transitionId + 1
        transition = {startedAt = GetGameTimeMilliseconds()}
        guiProgress = {}
        Capture("transition-started", "source", source)
    end

    local function FinishTransition(outcome)
        if not transition then return end
        Capture("transition-finished", "outcome", outcome)
        transition = nil
    end

    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_PREPARE_FOR_JUMP, function(_, destination, _description, _texture, displayType)
        if transition and transition.jumpFailed then FinishTransition("jump-failed-retried") end
        StartTransition("prepare-for-jump")
        Capture("prepare-for-jump", "destination", destination, "display-type", displayType)
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_PLAYER_ACTIVATED, function(_, initial)
        worldSuspended = SCENE_MANAGER.isLoadingScreenShown == true
        Capture("player-activated", "initial", initial)
        if transition then
            transition.activated = true
            if not worldSuspended then
                FinishTransition(transition.jumpFailed and "jump-failed" or "activated")
            end
        end
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_PLAYER_DEACTIVATED, function()
        if firstErrorAt then FlushRepeatedErrors() end
        StartTransition("player-deactivated")
        Capture("player-deactivated")
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_JUMP_FAILED, function(_, reason)
        Capture("jump-failed", "reason", reason)
        -- ESO can report failure before the loading screen or activation state has recovered.
        if transition then transition.jumpFailed = true end
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_DISCONNECTED_FROM_SERVER, function()
        worldSuspended = true
        Capture("server-disconnected")
        FinishTransition("server-disconnected")
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_LOGOUT_DEFERRED, function(_, deferMilliseconds, quitRequested)
        Capture("logout-deferred", "delay-ms", deferMilliseconds, "quit-requested", quitRequested)
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_LOGOUT_DISALLOWED, function(_, quitRequested)
        Capture("logout-disallowed", "quit-requested", quitRequested)
    end)
    local logoutDialogs = {
        LOG_OUT = "confirm", GAMEPAD_LOG_OUT = "confirm", QUIT = "confirm",
        LOGOUT_DEFERRED = "deferred", QUIT_DEFERRED = "deferred", QUIT_PREVENTED = "blocked",
    }
    local function TraceLogoutDialog(event, name, data, gamepad, ...)
        local quitRequested = name:sub(1, 4) == "QUIT"
            or (name == "GAMEPAD_LOG_OUT" and type(data) == "table" and data.quit == true)
        trace.Event(event, "dialog", name, "kind", logoutDialogs[name],
            "quit-requested", quitRequested, "gamepad", gamepad == true, ...)
    end

    if SecurePostHook and ZO_Dialogs_ShowDialog then
        SecurePostHook(_G, "ZO_Dialogs_ShowDialog", function(name, data, _, gamepad)
            if not logoutDialogs[name] then return end
            local shown = ZO_Dialogs_FindDialog(name)
            TraceLogoutDialog("logout-dialog-requested", name, data, gamepad, "displayed", shown ~= nil and shown.data == data)
        end)
    end
    if ZO_PreHook and IsProtectedFunction then
        local function ObserveLogoutAction(name, callback)
            if type(_G[name]) ~= "function" or IsProtectedFunction(name) then return end
            -- Record the request before ESO can destroy the in-game Lua state.
            ZO_PreHook(_G, name, function(...)
                callback(...)
                return false
            end)
        end
        ObserveLogoutAction("Logout", function()
            trace.Event("logout-requested", "quit-requested", false)
        end)
        ObserveLogoutAction("Quit", function()
            trace.Event("logout-requested", "quit-requested", true)
        end)
        ObserveLogoutAction("ConfirmLogout", function(quitRequested, option, initialResult)
            trace.Event("logout-confirmed", "quit-requested", quitRequested, "option", option, "initial-result", initialResult)
        end)
        ObserveLogoutAction("CancelLogout", function()
            trace.Event("logout-canceled")
        end)
        ObserveLogoutAction("ZO_Dialogs_ReleaseDialog", function(nameOrDialog, releasedFromButton, filter)
            -- Do not evaluate another caller's filter ahead of the native dialog manager.
            if filter or (type(nameOrDialog) == "string" and not logoutDialogs[nameOrDialog]) then return end
            local dialog = ZO_Dialogs_FindDialog(nameOrDialog)
            if not dialog or dialog.hiding or not logoutDialogs[dialog.name] then return end
            local expired = logoutDialogs[dialog.name] == "deferred" and type(dialog.data) == "table"
                and dialog.data.timerEffectivelyExpired == true
            TraceLogoutDialog("logout-dialog-release", dialog.name, dialog.data, dialog.isGamepad,
                "button", releasedFromButton == true, "timer-expired", expired)
        end)
    end
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_UPDATE_GUI_LOADING_PROGRESS, function(_, guiName, loaded, total)
        if total <= 0 then return end
        -- Keep progress milestones without tracing every asset loaded.
        local quarter = math.floor(4 * loaded / total)
        if guiProgress[guiName] == quarter then return end
        guiProgress[guiName] = quarter
        Capture("gui-load-progress", "gui", guiName, "loaded", loaded, "total", total)
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_GUI_HIDDEN, function(_, guiName, hidden)
        if guiName == "app" or guiName == "ingame" or guiName == "pregame" then
            Capture("gui-hidden-changed", "gui", guiName, "hidden", hidden)
        end
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_ZONE_CHANGED, function(_, zoneName, subZoneName, newSubzone, zoneId, subZoneId)
        Capture("zone-changed", "reported-zone", zoneId, zoneName, "subzone", subZoneId, subZoneName,
            "subzone-only", newSubzone)
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_LINKED_WORLD_POSITION_CHANGED, function()
        Capture("linked-world-position-changed")
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_PLAYER_TELEPORTED_LOCALLY, function()
        -- A local teleport can leave the loading flags unchanged while position data catches up.
        trace.Event("player-teleported-locally", "last-zone", lastKnownZone,
            "transition", transition and transitionId or 0, "world-suspended", worldSuspended)
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_START_FAST_TRAVEL_INTERACTION, function(_, nodeIndex)
        Capture("fast-travel-opened", "node", nodeIndex)
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_END_FAST_TRAVEL_INTERACTION, function()
        Capture("fast-travel-closed")
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        Capture("combat-state-changed", "in-combat", inCombat)
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_CLIENT_INTERACT_RESULT, function(_, result)
        -- Interaction targets may be other players. Keep the action and result only.
        if CanReadWorld(IsPlayerActivated(), SCENE_MANAGER.isLoadingScreenShown) then
            Capture("interact-result", "result", result, "interaction-type", GetInteractionType(),
                "crosshair-action", (GetGameCameraInteractableActionInfo()))
        else
            Capture("interact-result", "result", result)
        end
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_PLAYER_DEAD, function()
        Capture("player-dead")
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_PLAYER_ALIVE, function()
        Capture("player-alive")
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_START_SOUL_GEM_RESURRECTION, function(_, durationMs)
        Capture("soul-gem-resurrection-started", "duration-ms", durationMs)
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_LUA_ERROR, function(_, message, errorCode)
        local origin, frame, stack, firstLine = ParseLuaError(message)
        if not origin then return end
        local errorTransition = transition and transitionId or 0
        errorCode = errorCode or "unavailable"
        local now = GetFrameTimeMilliseconds()
        FlushExpiredErrors(now)
        firstErrorAt = firstErrorAt or now
        for _, entry in ipairs(errors) do
            if entry.addon == origin and entry.code == errorCode and entry.frame == frame and entry.line == firstLine
                and entry.stack == stack and entry.transition == errorTransition then
                entry.repeats = entry.repeats + 1
                return
            end
        end
        if #errors >= maxErrorSignatures then
            suppressedErrors = suppressedErrors + 1
            return
        end
        errors[#errors + 1] = {addon = origin, code = errorCode, frame = frame, line = firstLine,
            stack = stack, transition = errorTransition, repeats = 0}
        -- Report it without querying world state inside the engine's Lua-error handler.
        trace.Event("lua-error", "addon", origin, "code", errorCode, "transition", errorTransition, "frame", frame, firstLine)
        if stack then trace.Event("lua-error-stack", "code", errorCode, "transition", errorTransition, stack) end
    end)

    -- The scene flag and activation state can change without a prepare-for-jump event.
    EVENT_MANAGER:RegisterForUpdate(namespace, 250, function()
        local active, loading = IsPlayerActivated(), SCENE_MANAGER.isLoadingScreenShown == true
        local now = GetFrameTimeMilliseconds()
        FlushExpiredErrors(now)
        if loading and not lastLoading then StartTransition("loading-screen") end
        local returned = transition and active and not loading and (transition.activated or transition.jumpFailed or lastLoading)
        if returned then worldSuspended = false end
        local zone = CanReadWorld(active, loading) and PlayerZone() or nil
        if active ~= lastActive or loading ~= lastLoading or zone ~= lastZone then
            lastActive, lastLoading, lastZone = active, loading, zone
            lastSample = now
            Capture("world-state-changed")
        elseif (active or loading) and now - lastSample >= (loading and 2000 or 15000) then
            lastSample = now
            Capture("heartbeat")
        end
        if returned then
            local outcome = transition.activated and "activated" or "loading-ended"
            FinishTransition(transition.jumpFailed and "jump-failed" or outcome)
        end
    end)
    Capture("diagnostics-start", "package", packageName, "client", GetESOVersionString(), "api", GetAPIVersion())
    RecordStartupErrors(trace, maxErrorSignatures)
end

local function TraceLoadedPackage(addon, packageName)
    local manager = GetAddOnManager()
    local version
    for index = 1, manager:GetNumAddOns() do
        if manager:GetAddOnInfo(index) == packageName then
            version = manager:GetAddOnVersion(index)
            break
        end
    end
    log.For(addon, "Diagnostics").Event("package-loaded", "package", packageName,
        "addon-version", version or "unavailable")
end

local function PrepareHistory(history, ringCapacity)
    if history.capacity ~= ringCapacity or type(history.entries) ~= "table"
        or not IsRingIndex(history.next, ringCapacity) then
        history.capacity, history.next, history.entries = ringCapacity, 1, {}
    end
    for index, entry in pairs(history.entries) do
        if not IsRingIndex(index, ringCapacity) or type(entry) ~= "table" or type(entry.message) ~= "string" then
            history.entries[index] = nil
        else
            entry.message = NormalizeMessage(entry.message)
            if type(entry.sequence) ~= "number" or not (entry.sequence >= 1 and entry.sequence < math.huge) then
                entry.sequence = nil
            end
        end
    end
end

function log.Attach(addon, history, packageName)
    PrepareHistory(history, capacity)
    if type(history.milestones) ~= "table" then history.milestones = {} end
    PrepareHistory(history.milestones, milestoneCapacity)
    histories[addon] = history

    if not mirror and LibDebugLogger and LibDebugLogger.Create then
        mirror = LibDebugLogger:Create("ESOBeast")
        if mirror.SetMinLevelOverride then mirror:SetMinLevelOverride(LibDebugLogger.LOG_LEVEL_DEBUG) end
        if mirror.SetLogTracesOverride then mirror:SetLogTracesOverride(false) end
    end
    TraceLoadedPackage(addon, packageName)
    if not diagnosticsStarted then
        diagnosticsStarted = true
        StartDiagnostics(addon, packageName)
    end
end

local function Advance(cursor)
    local history = cursor.history
    for offset = cursor.offset + 1, history.capacity do
        local index = (history.next - offset - 1) % history.capacity + 1
        local entry = history.entries[index]
        if type(entry) == "table" and type(entry.time) == "number" and type(entry.elapsed) == "number"
            and type(entry.message) == "string" then
            cursor.offset, cursor.entry = offset, entry
            return
        end
    end
    cursor.entry = nil
end

local function IsNewer(left, right)
    local leftEntry, rightEntry = left.entry, right.entry
    local leftOrder, rightOrder = writeOrder[leftEntry] or 0, writeOrder[rightEntry] or 0
    if leftOrder ~= rightOrder then return leftOrder > rightOrder end
    if leftEntry.time ~= rightEntry.time then return leftEntry.time > rightEntry.time end
    if leftEntry.elapsed ~= rightEntry.elapsed then return leftEntry.elapsed > rightEntry.elapsed end
    -- Saved entries can share both timestamps after their in-memory write order is gone.
    local leftSequence, rightSequence = leftEntry.sequence or 0, rightEntry.sequence or 0
    if leftSequence ~= rightSequence then return leftSequence > rightSequence end
    return left.addon < right.addon
end

function log.ShowRecent(argument)
    local limit = math.max(1, math.min(50, math.floor(tonumber(argument) or displayLimit)))
    local cursors, recent = {}, {}
    for addon, history in pairs(histories) do
        for _, ring in ipairs({history, history.milestones}) do
            local cursor = {addon = addon, history = ring, offset = 0}
            Advance(cursor)
            cursors[#cursors + 1] = cursor
        end
    end
    -- Each ring is already ordered by insertion. Merge only the entries chat will show.
    for index = 1, limit do
        local newest
        for _, cursor in ipairs(cursors) do
            if cursor.entry and (not newest or IsNewer(cursor, newest)) then newest = cursor end
        end
        if not newest then break end
        recent[index] = newest.entry
        Advance(newest)
    end
    for index = #recent, 1, -1 do d(recent[index].message) end
end
