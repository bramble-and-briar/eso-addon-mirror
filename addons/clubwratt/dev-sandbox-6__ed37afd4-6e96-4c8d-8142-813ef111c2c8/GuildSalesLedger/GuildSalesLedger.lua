-- GuildSalesLedger.lua: root namespace, state, logging and the pcall wrappers.
-- First Lua file in the manifest so every later file can use these.
GuildSalesLedger = {
    name = "GuildSalesLedger",
    displayName = "Guild Sales Ledger",
    version = "0.56.8",
    savedVarsName = "GuildSalesLedgerSavedVars",
    savedVarsVersion = 1,
    state = {
        ---@type GuildSalesLedgerSavedVars
        savedVars = {
            -- The defaults a new install is given. Five are settings a player has. Every other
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
            -- The gold frame (DealsUtils.GoldFrame; gsl-settings, 2026-12-08): a row of the Market framed in gold, beyond
            -- being a deal of confidence 70+ that sells within a week, leaves at least this many thousand gold and at least
            -- this percent of its price. James, 2026-12-08 about 22:35: "I need the ability in settings to set the threshold
            -- for the profit amount and percent for when we determine that it's a super deal and it's outlined in gold".
            -- 3 (GSL.Fixed.quickGoldK, below: the smallest margin any deal has, a fast seller's) and 0 frame every row
            -- framed before them and no other. Set within their ranges where written: the row, and the load (Settings).
            frameGoldK = 3,
            framePercent = 0,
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
GSL.RecordError = RecordError       -- (the maintained Market store's own guard records through it: MarketStore.SetAside)

-- Whose memory it is: the meter (gsl-mem, 2026-12-08). James, 2026-12-08: "I'm also curious if you can explain to me
-- where the memory is going: how do we have that many megabytes?" and "I don't understand how it's possible that the
-- add-on can just keep growing in size like that". His log of 0.55.0 could not say: the pool rose 8 MB in 20 s on the
-- HUD with no job of the add-on's on record (console.log L31122-31126), and a job's line covers its own steps only.
-- Nothing else runs while this add-on's code runs, so the add-on pool and the Lua heap read as its code is entered from
-- the game (an event, a callback, a hook, a frame's update: GSL.Guard, GSL.SafeCall and GSL.Metered are those doors)
-- and read again as it returns are that entry's own, whatever it called on the way: the game's functions and the base
-- UI's code it ran included. Summed by the door's label, and written by MemoryActions' trace beside what the pool did
-- over the same stretch: the difference is what came from outside this add-on's code.
-- * Only the outermost door counts: a door entered inside another (a callback the game makes while this add-on's code
--   calls it) is that entry's.
-- * A forced collection is counted to a label of its own and taken off the entry it ran in (GSL.MeterAside), so an
--   entry's figure is what its code made, not what a collection inside it freed.
-- * Numbers in tables keyed by the labels, which are the code's own (a few hundred at most): nothing is made per call.
-- * A client with no pool figure counts nothing.
local meter = {
    depth = 0,
    atPool = nil, atHeap = 0, atMs = 0,             -- read as the outermost door was entered
    asidePool = 0, asideHeap = 0, asideMs = 0,      -- what GSL.MeterAside counted inside it
    pool = {}, heap = {}, ms = {}, calls = {},      -- by label, since the trace last folded them (MemoryActions)
}
GSL.meter = meter

---@return number|nil the add-on pool, MB; nil where the client has none. Nothing made.
local function PoolNow()
    local read = rawget(_G, "GetTotalUserAddOnMemoryPoolUsageMB")
    if type(read) ~= "function" then
        return nil
    end
    local ok, used = pcall(read)
    return ok and tonumber(used) or nil
end

---Count to a label: MB of pool, MB of heap, ms, one call.
local function MeterAdd(label, pool, heap, ms)
    meter.pool[label] = (meter.pool[label] or 0) + pool
    meter.heap[label] = (meter.heap[label] or 0) + heap
    meter.ms[label] = (meter.ms[label] or 0) + ms
    meter.calls[label] = (meter.calls[label] or 0) + 1
end

---This add-on's code is entered. Every MeterEnter has its MeterLeave, whatever the code between them does.
function GSL.MeterEnter()
    local depth = meter.depth + 1
    meter.depth = depth
    if depth == 1 then
        meter.atPool, meter.atHeap, meter.atMs = PoolNow(), GSL.HeapMb(), GetGameTimeMilliseconds()
        meter.asidePool, meter.asideHeap, meter.asideMs = 0, 0, 0
    end
end

---This add-on's code returns: the outermost door counts what the pool, the heap and the clock did since its MeterEnter.
---@param label string the door's label
function GSL.MeterLeave(label)
    local depth = meter.depth - 1
    meter.depth = depth > 0 and depth or 0
    if depth > 0 then
        return
    end
    local atPool = meter.atPool
    local pool = atPool and PoolNow()
    if pool then
        MeterAdd(label, pool - atPool - meter.asidePool, GSL.HeapMb() - meter.atHeap - meter.asideHeap, GetGameTimeMilliseconds() - meter.atMs - meter.asideMs)
    end
end

---Count something measured by its caller to a label of its own, and take it off the entry it ran in (a forced
---collection, the collector's steps: QueryActions).
---@param label string
---@param pool number MB the add-on pool changed by
---@param heap number MB the Lua heap changed by
---@param ms number
function GSL.MeterAside(label, pool, heap, ms)
    MeterAdd(label, pool, heap, ms)
    if meter.depth > 0 then
        meter.asidePool, meter.asideHeap, meter.asideMs = meter.asidePool + pool, meter.asideHeap + heap, meter.asideMs + ms
    end
end

---SafeCall's return: the door left, an error recorded, and pcall's results passed on as they are (no table made).
local function SafeReturn(label, ok, ...)
    GSL.MeterLeave(label)
    if not ok then
        RecordError(label, (...))
    end
    return ok, ...
end

---Run fn under pcall; log and remember any error. Returns ok plus fn's results.
---@param label string
---@param fn function
function GSL.SafeCall(label, fn, ...)
    GSL.MeterEnter()
    return SafeReturn(label, pcall(fn, ...))
end

---Wrap a callback so an error in this add-on can never abort the game's own call chain
---(a throw inside a scene, list or tooltip callback leaves the screen stuck).
---@param label string
---@param fn function
---@return function
function GSL.Guard(label, fn)
    return function(...)
        GSL.MeterEnter()
        local ok, err = pcall(fn, ...)
        GSL.MeterLeave(label)
        if not ok then
            RecordError(label, err)
        end
    end
end

---Wrap a function the game calls that is registered as it is, with no guard of its own (a frame's update whose parts
---guard themselves): the meter's door around it, and an error of its own passed on to the game as before.
---@param label string
---@param fn function
---@return function
function GSL.Metered(label, fn)
    return function(...)
        GSL.MeterEnter()
        local ok, err = pcall(fn, ...)
        GSL.MeterLeave(label)
        if not ok then
            error(err, 0)
        end
    end
end

-- What this add-on's code costs to hold (gsl-mem, 2026-12-08): the pool read as each of its files ends, for one line at
-- load (MemoryActions). Its files run one after another with nothing between them, so the pool's change from one
-- file's end to the next is that file's functions and what it makes at file scope. 0.55.0's log has two readings, 59
-- files apart, and other add-ons' files between them.
local fileMarks = { names = {}, pool = {}, heap = {}, first = PoolNow(), firstHeap = GSL.HeapMb() }
GSL.fileMarks = fileMarks

---A file of the add-on's has run to its end (its last line).
---@param name string the file's name without the add-on's
function GSL.FileRan(name)
    local marks = GSL.fileMarks
    if marks then
        local at = #marks.names + 1
        marks.names[at], marks.pool[at], marks.heap[at] = name, PoolNow() or 0, GSL.HeapMb()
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

GSL.FileRan("Root")
