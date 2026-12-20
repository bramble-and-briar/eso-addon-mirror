-- FurnishingCatalog.lua: root namespace, state, chat and the pcall wrappers.
-- First Lua file in the manifest so every later file can use these.
FurnishingCatalog = {
    name = "FurnishingCatalog",
    displayName = "Furnishing Catalog",
    version = "2.0.1",
    savedVarsName = "FurnishingCatalogSavedVars",
    savedVarsVersion = 2,
    state = {
        savedVars = {
            -- How the item list is sectioned (FurnishingCatalog.BrowseUtils.GROUP_MODES).
            groupMode = "name",
            -- The tooltip beside the list shows the furnishing's plan where it has one (right
            -- stick click switches to the furnishing's own tooltip).
            showPlan = true,
            -- The catalog, kept across sessions (see FurnishingCatalogTypes.lua).
            ---@type FurnishingCatalogCache|nil
            catalog = nil,
            -- The tail check: the furnishings past the built-in list on this client version.
            ---@type FurnishingCatalogTail|nil
            tail = nil,
            -- A full scan (/furn scan) that is not finished yet.
            ---@type FurnishingCatalogScanProgress|nil
            scanProgress = nil,
            -- Present only while a pass is being stepped (ScanActions): found at load, it means
            -- the UI was torn down mid-pass.
            scanMarker = nil,
            -- The shopping lists as 1.8.1 and earlier kept them (ShoppingUtils). The lists live in
            -- the Shopping List add-on now; nothing writes this any more, and it is kept until a
            -- later version lets it go (ARCHITECTURE.md, Data).
            ---@type FurnishingCatalogShoppingStore|nil
            shopping = nil,
            -- What of the lists above has moved into the Shopping List add-on, per megaserver
            -- (GetWorldName), per list (ShoppingUtils.NameKey): the item ids moved, found there or
            -- let go: { ["NA Megaserver"] = { bedroom = { [90600] = true } } }. true where the build
            -- of 2026-12-11 (694d3e5) moved them all: nothing moves there again.
            ---@type table<string, table<string, table<integer, boolean>>|true>|nil
            shoppingMoved = nil,
        },
    },
    diagnostics = {
        initialized = false,
        initErrors = {},
        errors = {},
        counters = {},
    },
}

local FC = FurnishingCatalog

---string.format that never throws: falls back to joining the arguments with spaces.
---@param fmt string
---@return string
local function Fmt(fmt, ...)
    local n = select("#", ...)
    if n == 0 then
        return tostring(fmt)
    end
    local ok, s = pcall(string.format, fmt, ...)
    if ok then
        return s
    end
    local parts = { tostring(fmt) }
    for i = 1, n do
        parts[#parts + 1] = tostring((select(i, ...)))
    end
    return table.concat(parts, " ")
end
FC.Fmt = Fmt

---The memory pool the console shares between all add-ons, in MB (nil where the client has none).
---@return number|nil used
---@return number|nil capacity
function FC.PoolMb()
    local getUsed = rawget(_G, "GetTotalUserAddOnMemoryPoolUsageMB")
    local getCapacity = rawget(_G, "GetTotalUserAddOnMemoryPoolCapacityMB")
    if type(getUsed) ~= "function" then
        return nil, nil
    end
    local okUsed, used = pcall(getUsed)
    local okCapacity, capacity = pcall(getCapacity or tostring)
    return okUsed and tonumber(used) or nil, okCapacity and tonumber(capacity) or nil
end

---User-facing chat line (command replies). Always shown.
---@param line string
function FC.Chat(line)
    if CHAT_ROUTER then
        CHAT_ROUTER:AddSystemMessage(Fmt("[%s] %s", FC.displayName, line))
    end
end

---LibConsoleLogger, when it is installed and switched on (an optional add-on: the player's own
---log, which he exports to read).
---@return table|nil
local function Logger()
    local lib = rawget(_G, "LibConsoleLogger")
    if type(lib) ~= "table" or type(lib.For) ~= "function" then
        return nil
    end
    if type(lib.IsEnabled) == "function" then
        local ok, enabled = pcall(lib.IsEnabled, lib)
        if not ok or not enabled then
            return nil
        end
    end
    local ok, logger = pcall(lib.For, lib, FC.name)
    return ok and type(logger) == "table" and logger or nil
end

---@return boolean
function FC.HasLogger()
    return Logger() ~= nil
end

---A line in LibConsoleLogger's buffer, never in chat. Nothing without the library.
---@param line string
---@return boolean logged
function FC.Log(line)
    local logger = Logger()
    if not logger or type(logger.Buffer) ~= "function" then
        return false
    end
    local ok, buffered = pcall(logger.Buffer, logger, line)
    return ok and buffered ~= false
end

---Bump a named counter.
---@param key string
---@param by integer|nil
function FC.Count(key, by)
    local counters = FC.diagnostics.counters
    counters[key] = (counters[key] or 0) + (by or 1)
end

local function RecordError(label, err)
    local msg = Fmt("%s: %s", label, tostring(err))
    local errors = FC.diagnostics.errors
    if #errors < 30 then
        errors[#errors + 1] = msg
    end
end

---Run fn under pcall; remember any error. Returns ok plus fn's results.
---@param label string
---@param fn function
function FC.SafeCall(label, fn, ...)
    local results = { pcall(fn, ...) }
    if not results[1] then
        RecordError(label, results[2])
    end
    return unpack(results)
end

---Wrap a callback so an error in our code can never abort the game's own call chain
---(a throw inside a scene or list callback leaves the scene stuck and the keybinds dead).
---@param label string
---@param fn function
---@return function
function FC.Guard(label, fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then
            RecordError(label, err)
        end
    end
end
