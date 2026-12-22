-- TravelWheelReadyCheckLog.lua: Test build only. Logs what happens to the
-- screen around a finder ready check: every scene change (with the calls that
-- hid a scene, where the game's Lua gives them), the game's gamepad dialogs
-- showing and hiding, and the finder's status, from the moment a ready check
-- is up until a while after it has gone. The scene changes of the moments
-- before it came are kept and written out when it comes. Nothing here changes
-- anything; it is taken out before a public release.

local TravelWheelReadyCheckLog = {}

local Log = TravelWheel.Log
local Screen = TravelWheel.Screen

-- How long after a ready check has gone the screen is still logged.
local AFTER_MS = 15000
-- How many scene changes from before a ready check are kept for it.
local KEPT = 10

local STATE_WORDS = {
    [SCENE_SHOWING or "showing"] = "showing",
    [SCENE_SHOWN or "shown"] = "shown",
    [SCENE_HIDING or "hiding"] = "hiding",
    [SCENE_HIDDEN or "hidden"] = "hidden",
}

local recent = {}
local lastPendingMs = nil
local announced = false

---A ready check is up or waited on, or one went within AFTER_MS.
---@return boolean
local function Watching()
    if TravelWheel.state == nil then
        return false
    end
    local now = GetFrameTimeMilliseconds()
    if TravelWheel.AcceptActions.ReadyCheckPending() then
        lastPendingMs = now
        return true
    end
    return lastPendingMs ~= nil and now - lastPendingMs < AFTER_MS
end

---The calls that led here, where the game's Lua offers them: the innermost and
---the outermost kept, the middle cut where it is long.
---@return string
local function Trace()
    local debugLib = rawget(_G, "debug")
    if type(debugLib) ~= "table" or type(debugLib.traceback) ~= "function" then
        return "no trace"
    end
    local text = tostring(debugLib.traceback("", 2)):gsub("\n%s*", " < ")
    if #text > 1200 then
        text = text:sub(1, 400) .. " ... " .. text:sub(-800)
    end
    return text
end

---Run fn, never letting it throw into the game's own call.
local function Guard(fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then
            Log("ready check log: a listener failed: " .. tostring(err))
        end
    end
end

local function OnSceneStateChanged(scene, oldState, newState)
    local name = scene and scene.GetName and scene:GetName() or "?"
    local line = string.format("scene %s %s -> %s%s", name,
        STATE_WORDS[oldState] or tostring(oldState), STATE_WORDS[newState] or tostring(newState), Screen())
    if newState == SCENE_HIDING then
        line = line .. " | hidden by: " .. Trace()
    end
    if Watching() then
        Log("around a ready check: " .. line)
    else
        recent[#recent + 1] = string.format("t=%.1f %s", GetFrameTimeMilliseconds() / 1000, line)
        if #recent > KEPT then
            table.remove(recent, 1)
        end
    end
end

---A ready check came: write out the scene changes kept from before it, once.
local function OnReadyCheckUpdated()
    if not HasLFGReadyCheckNotification() then
        announced = false
        return
    end
    if announced then
        return
    end
    announced = true
    Watching()
    Log(string.format("ready check came; the %d scene change(s) before it follow", #recent))
    for _, line in ipairs(recent) do
        Log("before the ready check: " .. line)
    end
    recent = {}
end

function TravelWheelReadyCheckLog.Initialize()
    Log("Loaded v" .. TravelWheel.version .. " (test build: the ready check is logged)")
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", Guard(OnSceneStateChanged))
    CALLBACK_MANAGER:RegisterCallback("OnGamepadDialogShowing", Guard(function()
        if Watching() then
            Log("around a ready check: a gamepad dialog showing" .. Screen() .. " | shown by: " .. Trace())
        end
    end))
    CALLBACK_MANAGER:RegisterCallback("OnGamepadDialogHidden", Guard(function(name)
        if Watching() then
            Log("around a ready check: gamepad dialog " .. tostring(name) .. " hidden" .. Screen())
        end
    end))
    local namespace = TravelWheel.name .. "_ReadyCheckLog"
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_GROUPING_TOOLS_READY_CHECK_UPDATED, Guard(OnReadyCheckUpdated))
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_GROUPING_TOOLS_READY_CHECK_CANCELLED, Guard(function()
        announced = false
    end))
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_ACTIVITY_FINDER_STATUS_UPDATE, Guard(function(_, status)
        if Watching() then
            Log("around a ready check: finder status=" .. tostring(status) .. Screen())
        end
    end))
end

TravelWheel.ReadyCheckLog = TravelWheelReadyCheckLog
