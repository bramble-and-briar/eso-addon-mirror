-- GuildSalesLedger.lua: root namespace, state, logging and the pcall wrappers.
-- First Lua file in the manifest so every later file can use these.
GuildSalesLedger = {
    name = "GuildSalesLedger",
    displayName = "Guild Sales Ledger",
    version = "0.53.1",
    savedVarsName = "GuildSalesLedgerSavedVars",
    savedVarsVersion = 1,
    state = {
        ---@type GuildSalesLedgerSavedVars
        savedVars = {
            -- The defaults a new install is given. Three are settings a player has. Every other
            -- setting is fixed in the code (GSL.Fixed, below) and has no default: a key of one
            -- saved through 0.37.3 stays in the saved data, read by nothing.
            --
            -- Preview on a row of the Market table while it is up inside a guild trader's screen:
            -- the game's own 3D preview in the trader's scene, no screen opened over it (the
            -- design of 2026-12-06; off until seen on a console). The settings page's one switch.
            previewAtTrader = false,
            -- Scan on arrival: talking to a guild trader of a guild the player is not in puts the
            -- Market up and begins the trader's scan by itself (ScanActions, ArriveAtTrader). On.
            autoScan = true,
            -- A listing begins at the Quick Sell (the lowest out there); off: at the Fair Price
            -- (what the item goes for). The third button on the Create Listing screen sets it.
            listQuick = false,
            -- (The fixed settings have no default here: every reader reads GSL.Fixed. The last
            -- five, tooltip, oldViews, scanMarket, log and debug, left this table with their last
            -- readers of the saved data, TableActions and GoneActions: gsl-close, 2026-12-07;
            -- tooltipDays and wideScreen with gsl-same. A key a player saved stays in his saved
            -- data, read by nothing.)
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

-- The settings that are fixed (the lean pass, 2026-12-07). The owner, 2026-12-07: "There are also
-- tons of settings that I don't even mess with. I think we have to stay with the happy path there,
-- and the stuff that I'm using should just be the default for now unless I ask for it to be
-- configurable." Each was a row on the settings page through 0.37.3 and stood, in every line of his
-- log, at the value here: so each left the page, and its readers read this table, the one place
-- such a value is kept, and never the saved data (a key he saved stays where it is, read by
-- nothing). A switch fixed on has no entry: its guard went, and the branch that could no longer
-- run with it (Guild sales in tooltips, Compare with TSC, Price for one when listing, Start price,
-- Cheapest listing first, Where it is listed, Deals at traders, Scan progress bar, Market in the
-- main menu, Market button on items, Scan Trader button, View Listings at a trader with Scan
-- Trader on the press and View Listings on the hold, Fetch history). One is fixed off and has
-- none either: the Detail log (GSL.Debug writes nothing). The switches that have an entry are
-- those the checks still turn, for a store scanned on the trader's own screen, a scan no search
-- changes, the old views' code that stays, the row's own words without the tooltip's lines, and
-- the log's two checks of a rescan; a reader takes each as it stands when it runs.
-- To make one a setting again: a default in state.savedVars above, a row in SettingsActions, and
-- its readers back on the saved key.
GSL.Fixed = {
    -- Deal from: a listing is a deal from this many thousand gold of margin. 5 is what his console
    -- uses (the key reached him at 0.3.0 with 5; the default became 10 at 0.8.1, which a saved key
    -- never sees: every `finder: N deal(s) of 5000 gold or more` line of his log).
    dealGoldK = 5,
    -- Deals: sells at least: a deal is one only on an item with two or more sales known in four
    -- weeks (DealsUtils.Tier's 1).
    dealPace = 1,
    -- Fast seller from: an item the guilds sold this many times in the Days counted.
    fastSales = 20,
    -- Fast deal from: a listing of a fast seller is a deal from this many thousand gold.
    quickGoldK = 3,
    -- Days counted: the days the guilds' sales are counted over.
    tooltipDays = 7,
    -- Where add-on memory is short: the add-on pool (every add-on's together) within 14 MB of the 90 the game switches
    -- the add-ons off at. From here the collector's pacing takes its small margin and a pair of collections follows
    -- heavy work whatever it made (QueryActions: a collection is a frame of 50 to 90 ms on the console, so under this
    -- mark the pacing collects only for a real rise).
    poolShortMb = 76,
    -- Percent under: how far under its base a listing starts.
    listPercent = 3,
    -- The Create Listing screen's bumpers: a press moves the price this share of the listing's Fair Price, then to the
    -- nearest price for one ending in 9 (ListingUtils.Bump: the next one that way where the share is too small to reach
    -- another), for one item as for a stack. James, 2026-12-08 about 00:40: "When we are selling something and creating
    -- a listing, the L1 and R1 buttons should only adjust by 1% at a time, and they should use the number 9 rounding
    -- that we have, even if the item is not a stack." 5 through 0.50.1, as TSC Price Fetcher's own bumpers default to.
    listBumpPercent = 1,
    -- Fetch back: how many days back a fetch of the guilds' history reaches at most.
    fetchDays = 7,
    -- Wide screen: the Market as a table across the screen (the narrow list of before stays as
    -- what is shown where the table cannot be made).
    wideScreen = true,
    -- Market during a scan: the Market table is up inside the trader's screen while a scan turns
    -- its pages, and the scan's pages are judged for deals.
    scanMarket = true,
    -- Searches update scans: a search at a trader is read against the scan kept of that trader.
    searchScans = true,
    -- (gsl-close, 2026-12-07: the last three readers of a fixed setting's saved key read these.)
    -- Old views: Deals, Listings and the market by price band stepped through, in place of the one
    -- table. Off; the old views' code stays, and its checks turn this.
    oldViews = false,
    -- Guild sales in tooltips: the ledger's lines are in an item's tooltip, so the words beside a
    -- row of the table leave them out.
    tooltip = true,
    -- Log: the two checks a rescan writes of the player's own guild (GoneActions) read the
    -- guild's sales for their lines.
    log = true,
}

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

---The whole Lua heap, in MB: the game's own UI and every add-on (the pool is the add-ons' share).
---@return number 0 where the client does not say
function GSL.HeapMb()
    local ok, kb = pcall(collectgarbage, "count")
    return ok and tonumber(kb) and kb / 1024 or 0
end

---User-facing chat line (command replies). Always shown.
---@param line string
function GSL.Chat(line)
    if CHAT_ROUTER then
        CHAT_ROUTER:AddSystemMessage(Fmt("[%s] %s", GSL.displayName, line))
    end
end

---One line per step (a capture pass, a fetch, upkeep) to LibConsoleLogger, never to chat. The Log
---switch is fixed on (the lean pass, 2026-12-07): through 0.37.3 a line was written only while the
---saved Log or Detail log switch was on.
function GSL.Log(fmt, ...)
    local logger = GetLogger()
    if logger then
        logger:Buffer(Fmt(fmt, ...))
    end
end

---The Detail log (every slice and request) reads off (the lean pass, 2026-12-07: never on in the
---owner's log; its switch left the page): this writes nothing. It stays, empty, for its one caller,
---DailyActions' "daily pass: slice", which the tests read by putting a function of their own here to
---count the pass's slices (test/run.lua, the daily pass and the writ drop). Through 0.37.3 it wrote
---"debug <line>" while the saved Detail log switch was on.
function GSL.Debug()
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
