-- GuildSalesLedger.lua: root namespace, state, logging and the pcall wrappers.
-- First Lua file in the manifest so every later file can use these.
GuildSalesLedger = {
    name = "GuildSalesLedger",
    displayName = "Guild Sales Ledger",
    version = "0.30.0",
    savedVarsName = "GuildSalesLedgerSavedVars",
    savedVarsVersion = 1,
    state = {
        ---@type GuildSalesLedgerSavedVars
        savedVars = {
            -- Sales older than this many days are dropped. The game hands over 30 days of a guild's
            -- history; what is older stays only because the ledger kept it, and costs add-on
            -- memory to keep, so more than 30 is the player's to choose.
            keepDays = 30,
            -- The ledger's lines in item tooltips. Their first row covers this many days; a row
            -- for 30 days and, where Keep is longer, one for everything kept follow where they
            -- hold more.
            tooltip = true,
            tooltipDays = 7,
            -- The ledger's screen as a table across the screen with the item's tooltip beside it
            -- (TableActions); off: the narrow list it was before (BrowseActions).
            wideScreen = true,
            -- The ledger's average beside TSC Price Fetcher's, where that add-on is installed.
            compareTsc = true,
            -- On the guild trader's Create Listing screen: the price for one and how it lies
            -- against the averages, and buttons that move it a gold for one.
            listing = true,
            -- A listing starts this many percent under a base instead of at the game's or TSC's
            -- price: what the item goes for now (listListed: the cheapest listing of another seller
            -- at the store, or what a crowd of listings over every trader asks), else the lower of
            -- TSC Price Fetcher's average and the guilds' own (MarketUtils).
            listStart = true,
            listPercent = 3,
            listListed = true,
            -- A listing begins at the Quick Sell (the lowest out there); off: at the Fair Price
            -- (what the item goes for). The third button on the Create Listing screen sets it.
            listQuick = false,
            -- While a guild store is open, an item's tooltip says which of the player's guilds
            -- hold a listing of it and which do not.
            listedTooltip = true,
            -- On a guild trader's search results: listings that would leave at least this many
            -- thousand gold, bought and sold on at the average, are marked and can be jumped to.
            deals = true,
            dealGoldK = 10,
            -- A fast seller: an item the guilds sold this many times in the Days counted (0: none
            -- is). A listing of one is a deal from this many thousand gold already.
            fastSales = 20,
            quickGoldK = 3,
            -- When a scan of a trader ends, say what deals that store holds.
            dealAlert = true,
            -- Step through Deals, Listings and the market by price band, which the one Market table took the place of.
            oldViews = false,
            -- A scan of a trader puts the Market table up inside the trader's screen while its pages turn.
            scanMarket = true,
            -- The Market table shows only what a scan this many hours old or newer holds; 0: everything.
            seenHours = 0,
            -- At a trader's rows: the Where Listed button (the item's listings over every scan) is
            -- there; Scan Trader is the third face button pressed and Where Listed the same button
            -- held, or the other way round.
            traderLedger = true,
            traderSwap = false,
            -- A deal is one only on an item that sells at least this fast (DealsUtils.Tier; 0: any item).
            dealPace = 1,
            -- A search at a trader is read against the scan kept of that trader: what is gone leaves it, what is new joins it.
            searchScans = true,
            -- A bar along the top edge of the screen while a trader is scanned.
            scanBar = true,
            -- On a guild trader's search results: a button that reads the whole search, page by
            -- page, and keeps every listing.
            scan = true,
            -- Ask the game for the guilds' recent trader history instead of waiting for the
            -- player to page through it, this many days back at most.
            autoFetch = true,
            fetchDays = 7,
            -- One line per capture, fetch and upkeep step to LibConsoleLogger (never to chat).
            log = true,
            -- Also every slice read and every request made. Fills the log fast.
            debug = false,
        },
    },
    diagnostics = {
        initialized = false,
        initErrors = {},
        errors = {},
        counters = {},
    },
}

local GSL = GuildSalesLedger

-- LibConsoleLogger is optional: without it the lines are dropped.
local scopedLogger
local function GetLogger()
    if scopedLogger == nil then
        local lib = rawget(_G, "LibConsoleLogger")
        if lib and lib.For then
            scopedLogger = lib:For(GSL.name)
        else
            scopedLogger = false
        end
    end
    return scopedLogger or nil
end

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
GSL.Fmt = Fmt

---The memory pool the console shares between all add-ons, in MB (nil where the client has none).
---@return number|nil used
---@return number|nil capacity
function GSL.PoolMb()
    local getUsed = rawget(_G, "GetTotalUserAddOnMemoryPoolUsageMB")
    local getCapacity = rawget(_G, "GetTotalUserAddOnMemoryPoolCapacityMB")
    if type(getUsed) ~= "function" then
        return nil, nil
    end
    local okUsed, used = pcall(getUsed)
    local okCapacity, capacity = pcall(getCapacity or tostring)
    return okUsed and tonumber(used) or nil, okCapacity and tonumber(capacity) or nil
end

---Memory figures for a log line: the add-on pool (all add-ons together) and the whole Lua heap.
---@return string
function GSL.MemText()
    local used, capacity = GSL.PoolMb()
    local okLua, luaKb = pcall(collectgarbage, "count")
    return Fmt("add-on pool %s/%s MB, Lua heap %s MB", used and string.format("%.2f", used) or "?", capacity and tostring(capacity) or "?",
        okLua and string.format("%.1f", luaKb / 1024) or "?")
end

---User-facing chat line (command replies). Always shown.
---@param line string
function GSL.Chat(line)
    if CHAT_ROUTER then
        CHAT_ROUTER:AddSystemMessage(Fmt("[%s] %s", GSL.displayName, line))
    end
end

---One line per step (a capture pass, a fetch, upkeep), while the Log setting is on.
function GSL.Log(fmt, ...)
    local savedVars = GSL.state.savedVars
    if not (savedVars.log or savedVars.debug) then
        return
    end
    local logger = GetLogger()
    if logger then
        logger:Buffer(Fmt(fmt, ...))
    end
end

---Every slice and request, while the Debug setting is on.
function GSL.Debug(fmt, ...)
    if not GSL.state.savedVars.debug then
        return
    end
    local logger = GetLogger()
    if logger then
        logger:Buffer("debug " .. Fmt(fmt, ...))
    end
end

---Bump a named counter (written by /gsl status).
---@param key string
---@param by integer|nil
function GSL.Count(key, by)
    local counters = GSL.diagnostics.counters
    counters[key] = (counters[key] or 0) + (by or 1)
end

local function RecordError(label, err)
    local msg = Fmt("%s: %s", label, tostring(err))
    local errors = GSL.diagnostics.errors
    if #errors < 30 then
        errors[#errors + 1] = msg
    end
    GSL.Log("ERROR %s", msg)
end

---Run fn under pcall; log and remember any error. Returns ok plus fn's results.
---@param label string
---@param fn function
function GSL.SafeCall(label, fn, ...)
    local results = { pcall(fn, ...) }
    if not results[1] then
        RecordError(label, results[2])
    end
    return unpack(results)
end

---Wrap a callback so an error in this add-on can never abort the game's own call chain
---(a throw inside a scene, list or tooltip callback leaves the screen stuck).
---@param label string
---@param fn function
---@return function
function GSL.Guard(label, fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then
            RecordError(label, err)
        end
    end
end

---Ship the buffered log to the LibConsoleLogger receiver.
function GSL.Export()
    local lib = rawget(_G, "LibConsoleLogger")
    if not (lib and lib.Export) then
        GSL.Chat("LibConsoleLogger not installed; nothing to export")
        return
    end
    local ok, reason = lib:Export()
    GSL.Chat(Fmt("export %s%s", ok and "started" or "FAILED", reason and (": " .. tostring(reason)) or ""))
end
