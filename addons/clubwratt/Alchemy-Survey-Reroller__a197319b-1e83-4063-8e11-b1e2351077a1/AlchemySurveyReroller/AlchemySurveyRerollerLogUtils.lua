-- AlchemySurveyRerollerLogUtils.lua: logging through LibConsoleLogger when present; a do-nothing shim otherwise
--   Log    chat and the library's buffer: answers to a command
--   Event  the buffer only, while the Event log setting is on: what happened at a survey site, one line per event,
--          each with the game clock in seconds
--   Debug  the buffer only, while the Detection log setting is on: every pin, located position and name read
local LogUtils = {}

local function Noop() end
local logger = LibConsoleLogger and LibConsoleLogger.For and LibConsoleLogger:For("AlchemySurveyReroller") or { Log = Noop, Buffer = Noop }

local function Settings()
    local s = AlchemySurveyReroller.state
    return s and s.savedVars.settings
end

function LogUtils.Log(fmt, ...)
    logger:Log(select("#", ...) > 0 and string.format(fmt, ...) or fmt)
end

function LogUtils.Event(fmt, ...)
    local s = Settings()
    if not (s and s.log) then return end
    logger:Buffer(string.format("t=%.1f " .. fmt, GetFrameTimeMilliseconds() / 1000, ...))
end

function LogUtils.Debug(fmt, ...)
    local s = Settings()
    if not (s and s.debug) then return end
    logger:Buffer(string.format("t=%.1f debug " .. fmt, GetFrameTimeMilliseconds() / 1000, ...))
end

---Push everything buffered to the configured receiver.
function LogUtils.Export()
    if not (LibConsoleLogger and LibConsoleLogger.Export) then d(string.format("[%s] LibConsoleLogger not loaded", AlchemySurveyReroller.displayName)); return end
    local ok, reason = LibConsoleLogger:Export()
    d(string.format("[%s] export %s%s", AlchemySurveyReroller.displayName, ok and "started" or "FAILED", reason and (": " .. reason) or ""))
end

AlchemySurveyReroller.LogUtils = LogUtils
