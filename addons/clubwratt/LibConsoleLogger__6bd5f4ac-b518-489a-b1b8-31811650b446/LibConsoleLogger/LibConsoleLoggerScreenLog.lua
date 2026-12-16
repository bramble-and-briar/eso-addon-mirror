-- LibConsoleLoggerScreenLog.lua: the newest lines on the screen, over everything the game draws
--
-- A crash of the game takes the lines since the last save with it: the buffer lives in the saved variables, and
-- a game that goes down writes none. A recording of the game keeps what the screen showed up to its last frame.
-- So with this on, the lines are drawn in a corner as they are logged, and the recording of a crash ends on the
-- last thing any add-on logged. The owner, 2026-12-12: "you could display a terminal of logs on screen at all
-- times, such that I can turn on game recording, and when it crashes I can know what the latest thing happening
-- was by looking at the video".
--
--   ScreenLog.PLACES          the choices of the settings row, in order: { key, label }; key "" is off
--   ScreenLog.Get() -> key    where it shows (saved); "" is off
--   ScreenLog.Set(key)        chooses where, saves it, and shows or hides at once
--   ScreenLog.Apply()         shows or hides as saved: once the saved variables are in (Main.lua)
--   ScreenLog.Add(line)       one line as the buffer took it (WebExport.BufferD): drawn at once, in the frame
--                             it was logged in, where it shows under the selected scope
--
-- A line is drawn with the game's clock in front ("1285.3 [MyAddon] ..."), cut to MAX_BYTES. Above the lines
-- one header, written four times a second: the wall clock, the game's clock, the scene on show and the add-ons'
-- memory. A header that stands still in a recording is the frame the game stopped at. The lines already in the
-- buffer as it is switched on (or as the UI loads with it on) are drawn first, grey and without a clock.
--
-- Off, it costs one lookup a line. On: one string a line, four a second for the header.
--
-- The library is called from inside other add-ons' code, so a throw here would end their call with it (and a
-- console shows no error). Everything that draws therefore runs guarded: where a draw throws, the log on screen
-- switches itself off until the next UI load and one line in the buffer says why. The buffer is untouched by it.

LibConsoleLogger = LibConsoleLogger or {}

local Utils = LibConsoleLogger.Utils

local ScreenLog = {}
LibConsoleLogger.ScreenLog = ScreenLog

local UPDATE_NAME = "LibConsoleLoggerScreenLog"
local HEADER_MS = 250       -- the header is written this often
local MAX_BYTES = 220       -- a line is cut to this: about two rows of the box
local EARLIER = 10          -- lines of the buffer drawn as it is switched on
local INSET = 16            -- from the screen's corner
local GREY = 0.6

-- Where it may show. The anchors are the game's own globals, read as a place is applied.
ScreenLog.PLACES = {
    { key = "", label = "Off" },
    { key = "topleft", label = "Top left", point = "TOPLEFT", x = 1, y = 1 },
    { key = "topright", label = "Top right", point = "TOPRIGHT", x = -1, y = 1 },
    { key = "bottomleft", label = "Bottom left", point = "BOTTOMLEFT", x = 1, y = -1 },
    { key = "bottomright", label = "Bottom right", point = "BOTTOMRIGHT", x = -1, y = -1 },
}

local control, header, lines = nil, nil, nil
local shown = false
local broken = false        -- a draw threw in this UI load: it stays off

---@param key any
---@return table|nil place The place of that key, nil for off or a key that names none
local function Place(key)
    for i = 2, #ScreenLog.PLACES do
        if ScreenLog.PLACES[i].key == key then
            return ScreenLog.PLACES[i]
        end
    end
    return nil
end

---@return number seconds
local function GameClock()
    return GetGameTimeMilliseconds and GetGameTimeMilliseconds() / 1000 or 0
end

---@return string
local function SceneName()
    local manager = rawget(_G, "SCENE_MANAGER")
    local scene = manager and manager.GetCurrentScene and manager:GetCurrentScene()
    return scene and scene.GetName and scene:GetName() or "none"
end

local function SwitchOff()
    if shown then
        shown = false
        EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
    end
    control:SetHidden(true)
end

---Runs what draws; a throw switches the log on screen off for this UI load and is written to the buffer.
---@param what string
---@param fn function
local function Guarded(what, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        broken = true
        pcall(SwitchOff)
        LibConsoleLogger.WebExport.BufferD(string.format(
            "[%s] the log on screen is switched off until the next UI load: %s failed: %s", LibConsoleLogger.name, what, tostring(err)))
    end
end

local function DrawHeader()
    local pool = rawget(_G, "GetTotalUserAddOnMemoryPoolUsageMB")
    header:SetText(string.format("%s | game clock %.1f s | scene %s | add-on memory %s%s",
        Utils.WallClock(GetTimeStamp and GetTimeStamp() or 0), GameClock(), SceneName(),
        pool and string.format("%.1f MB", pool()) or "not given",
        LibConsoleLogger:IsEnabled() and "" or " | LOGGING IS OFF: nothing new is drawn"))
end

local function WriteHeader()
    Guarded("its header", DrawHeader)
end

---@return string scope
---@return boolean includeErrors
local function Selected()
    local scope = LibConsoleLogger:GetScope()
    return scope, scope ~= "" and LibConsoleLogger:IsIncludingErrors()
end

local function DrawLine(line)
    local scope, includeErrors = Selected()
    if scope ~= "" and not LibConsoleLogger.WebExport.InScope(line, scope, includeErrors) then
        return
    end
    lines:AddMessage(string.format("%.1f %s", GameClock(), Utils.Head(line, MAX_BYTES)), 1, 1, 1)
end

function ScreenLog.Add(line)
    if shown then
        Guarded("a line", DrawLine, line)
    end
end

-- The buffer's newest lines under the selected scope, grey: what was logged before it showed.
local function DrawEarlier()
    lines:Clear()
    local scope, includeErrors = Selected()
    local kept = LibConsoleLogger.WebExport.BufferGetLines(scope, includeErrors)
    for i = math.max(1, #kept - EARLIER + 1), #kept do
        lines:AddMessage(Utils.Head(kept[i], MAX_BYTES), GREY, GREY, GREY)
    end
end

---@return string key
function ScreenLog.Get()
    if LibConsoleLogger:_EnsureSavedVars() and LibConsoleLogger.savedVars ~= nil then
        local key = LibConsoleLogger.savedVars.screenLog
        return Place(key) and key or ""
    end
    return ""
end

local function Show(place)
    local point = _G[place.point]
    control:ClearAnchors()
    control:SetAnchor(point, GuiRoot, point, place.x * INSET, place.y * INSET)
    control:SetHidden(false)
    if not shown then
        shown = true
        DrawEarlier()
        EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, HEADER_MS, WriteHeader)
    end
    DrawHeader()
end

function ScreenLog.Apply()
    if not control then
        return
    end
    local place = Place(ScreenLog.Get())
    if place and not broken then
        Guarded("its showing", Show, place)
    else
        Guarded("its hiding", SwitchOff)
    end
end

---@param key string
function ScreenLog.Set(key)
    if LibConsoleLogger:_EnsureSavedVars() and LibConsoleLogger.savedVars ~= nil then
        LibConsoleLogger.savedVars.screenLog = Place(key) and key or ""
    end
    ScreenLog.Apply()
end

---@param self any The top-level control (LibConsoleLoggerScreenLog.xml)
function LibConsoleLoggerScreenLog_OnInitialized(self)
    header = self:GetNamedChild("Header")
    lines = self:GetNamedChild("Lines")
    lines:SetLineFade(0, 0)     -- a line stays until newer ones push it out, as the gamepad chat's pinned window
    control = self              -- (last: with a part missing above, there is no control and it never shows)
end
