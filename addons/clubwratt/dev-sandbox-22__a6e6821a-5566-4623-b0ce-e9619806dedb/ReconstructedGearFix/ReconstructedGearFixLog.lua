-- ReconstructedGearFixLog.lua: lines for LibConsoleLogger where it is installed, and the guard around handlers
local Log = {}

---Buffer one line. Without the library, or with its logging off, nothing happens.
---@param text string
function Log.Line(text)
    local library = rawget(_G, "LibConsoleLogger")
    if library then
        pcall(function() library:For(ReconstructedGearFix.name):Buffer(text) end)
    end
end

local reported = {}

---The function made safe to hand to the game: a throw ends here, logged once per label and UI load.
---@param label string
---@param fn function
---@return function
function Log.Guard(label, fn)
    return function(...)
        local ok, problem = pcall(fn, ...)
        if not ok and not reported[label] then
            reported[label] = true
            Log.Line(string.format("ERROR in %s: %s", label, tostring(problem)))
        end
    end
end

ReconstructedGearFix.Log = Log
