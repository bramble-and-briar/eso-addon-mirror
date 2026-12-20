-- FurnitureFinderLite.lua: root namespace, state, logging and the pcall wrappers.
-- First Lua file in the manifest so every later file can use these.
FurnitureFinderLite = {
    name = "FurnitureFinderLite",
    displayName = "Furniture Finder Lite",
    version = "1.1.0",
    savedVarsName = "FurnitureFinderLiteSavedVars",
    savedVarsVersion = 1,
    state = {
        savedVars = {
            -- Source lines in furnishing tooltips.
            enabled = true,
        },
    },
    diagnostics = {
        initialized = false,
        initErrors = {},
        errors = {},
        counters = {},
    },
}
local FFL = FurnitureFinderLite

---@param fmt string
---@return string
local function Fmt(fmt, ...)
    if select("#", ...) == 0 then
        return tostring(fmt)
    end
    local ok, text = pcall(string.format, fmt, ...)
    return ok and text or tostring(fmt)
end
FFL.Fmt = Fmt

---The memory pool the console shares between all add-ons, as text for a diagnostic line.
---@return string
function FFL.MemText()
    local getUsed = rawget(_G, "GetTotalUserAddOnMemoryPoolUsageMB")
    local getCapacity = rawget(_G, "GetTotalUserAddOnMemoryPoolCapacityMB")
    local okUsed, used = pcall(getUsed or error)
    local okCapacity, capacity = pcall(getCapacity or error)
    return Fmt("add-on pool %s/%s MB", okUsed and tonumber(used) and string.format("%.2f", used) or "?", okCapacity and tostring(capacity) or "?")
end

-- Pool use before this add-on's data file has loaded (Main compares at the end of load).
FFL.diagnostics.memAtFileStart = FFL.MemText()

---User-facing chat line (command replies). Always shown.
---@param line string
function FFL.Chat(line)
    if CHAT_ROUTER then
        CHAT_ROUTER:AddSystemMessage(Fmt("[%s] %s", FFL.displayName, line))
    end
end

---Bump a named counter (dumped by /ffl status).
---@param key string
function FFL.Count(key)
    local counters = FFL.diagnostics.counters
    counters[key] = (counters[key] or 0) + 1
end

local function RecordError(label, err)
    local message = Fmt("%s: %s", label, tostring(err))
    local errors = FFL.diagnostics.errors
    if #errors < 30 then
        errors[#errors + 1] = message
    end
end

---Run fn under pcall; remember any error (/ffl lists the last of them). Returns ok plus fn's results.
---@param label string
---@param fn function
function FFL.SafeCall(label, fn, ...)
    local results = { pcall(fn, ...) }
    if not results[1] then
        RecordError(label, results[2])
    end
    return unpack(results)
end

---Wrap a callback so an error in our code can never abort the game's own call chain (a throw
---inside a tooltip layout leaves the tooltip half built).
---@param label string
---@param fn function
---@return function
function FFL.Guard(label, fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then
            RecordError(label, err)
        end
    end
end
