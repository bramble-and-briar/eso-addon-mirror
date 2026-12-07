-- Each package carries this file so the add-ons can run independently.
if GeurtsESOBeastLog then return end

local log = {}
GeurtsESOBeastLog = log

local capacity = 500
local displayLimit = 12
local histories = {}
local writeOrder = setmetatable({}, {__mode = "k"})
local writeSequence = 0
local mirror

local function IsRingIndex(index)
    return type(index) == "number" and index >= 1 and index <= capacity and index % 1 == 0
end

function log.For(addon, feature)
    local logger, lastSample = {}, {}
    local prefix = addon .. "/" .. feature

    function logger.Event(event, ...)
        local history = histories[addon]
        if not history then return end
        local parts = {prefix, event}
        for index = 1, select("#", ...) do
            local value = select(index, ...)
            local kind = type(value)
            if kind == "boolean" or kind == "number" or kind == "string" then
                parts[#parts + 1] = tostring(value)
            end
        end
        local message = table.concat(parts, " ")
        local entry = {
            time = GetTimeStamp(),
            elapsed = GetGameTimeMilliseconds(),
            message = message,
        }
        writeSequence = writeSequence + 1
        writeOrder[entry] = writeSequence
        history.entries[history.next] = entry
        history.next = history.next % capacity + 1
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

local function StartDiagnostics(addon, savedVariable)
    local trace = log.For(addon, "Diagnostics")
    local namespace = "GeurtsESOBeastDiagnostics"
    local packageName = savedVariable:gsub("VerboseLog$", "")
    local lastSample = GetFrameTimeMilliseconds()
    local lastActive, lastLoading, lastZone

    local function PlayerZone()
        local zoneIndex = GetUnitZoneIndex("player")
        return zoneIndex and zoneIndex > 0 and GetZoneId(zoneIndex) or 0
    end

    local function Capture(event, ...)
        trace.Event(event, "zone", PlayerZone(), "active", IsPlayerActivated(),
            "loading", SCENE_MANAGER.isLoadingScreenShown == true, "dead", IsUnitDead("player"),
            "combat", IsUnitInCombat("player"), "fps", math.floor(GetFramerate() + 0.5), "ping", GetLatency(), ...)
    end

    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_PREPARE_FOR_JUMP, function(_, destination, _description, _texture, displayType)
        Capture("prepare-for-jump", "destination", destination, "display-type", displayType)
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_PLAYER_ACTIVATED, function(_, initial)
        Capture("player-activated", "initial", initial)
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_PLAYER_DEACTIVATED, function()
        Capture("player-deactivated")
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_JUMP_FAILED, function(_, reason)
        Capture("jump-failed", "reason", reason)
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_ZONE_CHANGED, function(_, zoneName, subZoneName, newSubzone, zoneId, subZoneId)
        Capture("zone-changed", "reported-zone", zoneId, zoneName, "subzone", subZoneId, subZoneName,
            "subzone-only", newSubzone)
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_LINKED_WORLD_POSITION_CHANGED, function()
        Capture("linked-world-position-changed")
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_START_FAST_TRAVEL_INTERACTION, function(_, nodeIndex)
        Capture("fast-travel-opened", "node", nodeIndex)
    end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_CLIENT_INTERACT_RESULT, function(_, result)
        -- Interaction targets may be other players. Keep the action and result only.
        Capture("interact-result", "result", result, "interaction-type", GetInteractionType(),
            "crosshair-action", (GetGameCameraInteractableActionInfo()))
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
    if EVENT_LUA_ERROR then
        EVENT_MANAGER:RegisterForEvent(namespace, EVENT_LUA_ERROR, function(_, message, errorCode)
            local origin = type(message) == "string" and message:match("user:/AddOns/([^/]+)/")
            if origin ~= "GeurtsWoodlandHUD" and origin ~= "GeurtsESOBeastMinimap" and origin ~= "GeurtsBuildSnapshot" then
                return
            end
            Capture("lua-error", "addon", origin, "code", errorCode, message:match("^[^\r\n]*"):sub(1, 240))
        end)
    end

    -- The scene flag and activation state can change without a prepare-for-jump event.
    EVENT_MANAGER:RegisterForUpdate(namespace, 250, function()
        local active, loading, zone = IsPlayerActivated(), SCENE_MANAGER.isLoadingScreenShown == true, PlayerZone()
        local now = GetFrameTimeMilliseconds()
        if active ~= lastActive or loading ~= lastLoading or zone ~= lastZone then
            lastActive, lastLoading, lastZone = active, loading, zone
            lastSample = now
            Capture("world-state-changed")
        elseif now - lastSample >= (loading and 2000 or 15000) then
            lastSample = now
            Capture("heartbeat")
        end
    end)
    Capture("diagnostics-start", "package", packageName, "client", GetESOVersionString(), "api", GetAPIVersion())
end

function log.Attach(addon, savedVariable)
    local history = _G[savedVariable]
    if type(history) ~= "table" or history.capacity ~= capacity or type(history.entries) ~= "table"
        or not IsRingIndex(history.next) then
        history = {capacity = capacity, next = 1, entries = {}}
        _G[savedVariable] = history
    end
    for index in pairs(history.entries) do
        if not IsRingIndex(index) then history.entries[index] = nil end
    end
    histories[addon] = history

    if not mirror and LibDebugLogger and LibDebugLogger.Create then
        mirror = LibDebugLogger:Create("ESOBeast")
        if mirror.SetMinLevelOverride then mirror:SetMinLevelOverride(LibDebugLogger.LOG_LEVEL_DEBUG) end
        if mirror.SetLogTracesOverride then mirror:SetLogTracesOverride(false) end
    end
    if not diagnosticsStarted then
        diagnosticsStarted = true
        StartDiagnostics(addon, savedVariable)
    end
end

local function Advance(cursor)
    local history = cursor.history
    for offset = cursor.offset + 1, capacity do
        local index = (history.next - offset - 1) % capacity + 1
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
    return left.addon < right.addon
end

SLASH_COMMANDS["/esobeastlog"] = function(argument)
    local limit = math.max(1, math.min(50, math.floor(tonumber(argument) or displayLimit)))
    local cursors, recent = {}, {}
    for addon, history in pairs(histories) do
        local cursor = {addon = addon, history = history, offset = 0}
        Advance(cursor)
        cursors[#cursors + 1] = cursor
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
