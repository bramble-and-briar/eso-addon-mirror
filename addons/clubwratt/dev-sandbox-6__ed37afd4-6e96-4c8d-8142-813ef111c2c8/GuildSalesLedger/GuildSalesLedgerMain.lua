-- GuildSalesLedgerMain.lua: slash commands and load sequence.
local GSL = GuildSalesLedger

local function Status()
    local d = GSL.diagnostics
    GSL.Chat(GSL.Fmt("v%s on %s; %s", GSL.version, GSL.Store and GSL.Store.WorldName() or "?", GSL.MemText()))
    if GSL.Settings then
        for line in string.gmatch(GSL.Settings.StatusText(), "[^\n]+") do
            GSL.Chat(line)
        end
    end
    GSL.Chat(GSL.Fmt("items: %s", GSL.Item and GSL.Item.StateText() or "module missing"))
    GSL.Chat(GSL.Fmt("answers: %s", GSL.Answers and GSL.Answers.StateText() or "module missing"))
    GSL.Chat(GSL.Fmt("tsc: %s", GSL.Tsc and GSL.Tsc.StateText() or "module missing"))
    GSL.Chat(GSL.Fmt("tooltips: %s", GSL.Tooltip and GSL.Tooltip.StateText() or "module missing"))
    GSL.Chat(GSL.Fmt("listing: %s", GSL.Listing and GSL.Listing.StateText() or "module missing"))
    GSL.Chat(GSL.Fmt("deals: %s", GSL.Deals and GSL.Deals.StateText() or "module missing"))
    GSL.Chat(GSL.Fmt("scan: %s", GSL.Scan and GSL.Scan.StateText() or "module missing"))
    GSL.Chat(GSL.Fmt("searches: %s", GSL.Search and GSL.Search.StateText() or "module missing"))
    GSL.Chat(GSL.Fmt("settings: %s", GSL.Settings and GSL.Settings.StateText() or "module missing"))
    local counters = {}
    for key, value in pairs(d.counters) do
        counters[#counters + 1] = key .. "=" .. tostring(value)
    end
    table.sort(counters)
    GSL.Chat(GSL.Fmt("counters: %s", #counters > 0 and table.concat(counters, " ") or "none"))
    local creationError = GSL.Browse and GSL.Browse.GetCreationError()
    if creationError then
        GSL.Chat("screen error: " .. creationError)
    end
    GSL.Chat(GSL.Fmt("%d init error(s), %d runtime error(s)", #d.initErrors, #d.errors))
    for _, err in ipairs(d.initErrors) do
        GSL.Chat("  init: " .. err)
    end
    for index = math.max(1, #d.errors - 4), #d.errors do
        GSL.Chat("  error: " .. d.errors[index])
    end
end

local function Help()
    GSL.Chat("/gsl (open the Market: every item in your trader scans; also Guild Sales Ledger in the main menu's Add-Ons list) | scans (the trader scans kept, a row a trader) | read (read your guilds' trader history now) | status | export (send the log)")
end

-- Registered at file scope so "/gsl status" answers even if Initialize never runs.
local function HandleCommand(args)
    local command = string.lower(string.match(args or "", "^%s*(%S*)") or "")
    if command == "" or command == "open" then
        if not GSL.Browse then
            GSL.Chat("ledger screen module missing (file load failed); /gsl status")
            return
        end
        GSL.SafeCall("Open", GSL.Browse.Open)
    elseif command == "deals" or command == "find" or command == "market" or command == "scans" then
        if not GSL.Browse then
            GSL.Chat("ledger screen module missing (file load failed); /gsl status")
            return
        end
        GSL.SafeCall("Open", GSL.Browse.Open, false, command == "find" and "listings" or command)
    elseif command == "read" then
        if GSL.Capture then
            GSL.SafeCall("ReadNow", GSL.Capture.Now)
            GSL.Chat("reading your guilds' trader history")
        end
    elseif command == "status" then
        GSL.SafeCall("Status", Status)
    elseif command == "export" then
        GSL.Export()
    else
        Help()
    end
end

SLASH_COMMANDS["/gsl"] = HandleCommand
SLASH_COMMANDS["/guildsalesledger"] = HandleCommand

local function Initialize()
    local d = GSL.diagnostics
    if d.initialized then
        return
    end
    d.initialized = true

    local okSV, savedVars = pcall(ZO_SavedVars.NewAccountWide, ZO_SavedVars, GSL.savedVarsName, GSL.savedVarsVersion, nil, GSL.state.savedVars)
    if okSV then
        GSL.state.savedVars = savedVars
    else
        table.insert(d.initErrors, "savedVars: " .. tostring(savedVars))
    end
    for _, moduleName in ipairs({ "StoreUtils", "AnswersUtils", "Answers", "Item", "Store", "TradesUtils", "Trades", "QueryUtils", "Query", "CaptureUtils", "Capture", "Backfill", "TooltipUtils", "Tooltip", "BrowseUtils", "Browse", "ListingUtils", "Listing", "DealsUtils", "Deals", "ScanUtils", "GoneUtils", "Gone", "SearchUtils", "Scan", "Search", "Progress", "MarketUtils", "Market", "ListedUtils", "MatchUtils", "Listed", "FinderUtils", "TscUtils", "Tsc", "Finder", "Settings", "Daily" }) do
        if not GSL[moduleName] then
            table.insert(d.initErrors, "module missing: " .. moduleName)
        end
    end
    if #d.initErrors == 0 then
        -- Where the add-on pool goes (MemoryActions): the trace begun, the code line written. A module of its own that
        -- nothing else needs: without its file the add-on runs on.
        if GSL.Memory then
            GSL.SafeCall("MemoryInitialize", GSL.Memory.Initialize)
        end
        GSL.SafeCall("StoreInitialize", GSL.Store.Initialize)
        -- The maintained Market store, read from the saved variables and its line written (MarketStoreActions).
        if GSL.MarketStore then
            GSL.MarketStore.Call("Initialize", GSL.MarketStore.Initialize)
        end
        -- The journal of the player's own trades, begun (and salvaged into) where there is none: before the capture,
        -- since a single sale folded loses the flag that says it was his (TradesActions).
        GSL.SafeCall("TradesInitialize", GSL.Trades.Initialize)
        GSL.SafeCall("CaptureInitialize", GSL.Capture.Initialize)
        GSL.SafeCall("TooltipInitialize", GSL.Tooltip.Initialize)
        GSL.SafeCall("ListingInitialize", GSL.Listing.Initialize)
        GSL.SafeCall("DealsInitialize", GSL.Deals.Initialize)
        GSL.SafeCall("ScanInitialize", GSL.Scan.Initialize)
        GSL.SafeCall("TableWatchTrader", GSL.Table.WatchTrader)
        GSL.SafeCall("CardInitialize", GSL.Card.Initialize)
        GSL.SafeCall("SearchInitialize", GSL.Search.Initialize)
        GSL.SafeCall("ProgressInitialize", GSL.Progress.Initialize)
        GSL.SafeCall("ListedInitialize", GSL.Listed.Initialize)
        GSL.SafeCall("SettingsInitialize", GSL.Settings.Initialize)
        -- The ways into the Market from the game's own screens (2026-12-06), each a module of its
        -- own and none of them needed by the rest: one that did not load is said in the log, and
        -- the add-on runs on without it.
        for _, part in ipairs({ { "Menu", "market menu" }, { "Handoff", "handoff" }, { "Lookup", "lookup" }, { "Shortlist", "shortlist" }, { "Buy", "buy" }, { "Dialogs", "dialogs" } }) do
            local module = GSL[part[1]]
            if type(module) == "table" and type(module.Initialize) == "function" then
                GSL.SafeCall(part[1] .. "Initialize", module.Initialize)
            else
                GSL.Log("%s: not set up: its file did not load", part[2])
            end
        end
        local sales, items, bytes, blocks = GSL.Store.Totals()
        local scans, listings, scanBytes, scanStrings = GSL.Scan.Totals()
        GSL.Log("loaded v%s on %s: %d sale(s) of %d item(s) kept, about %.2f MB; %d trader scan(s) with %d listing(s), about %.2f MB; %s; listing: %s; deals: %s; scan: %s; %s; %s", GSL.version,
            GSL.Store.WorldName(), sales, items, bytes / (1024 * 1024), scans, listings, scanBytes / (1024 * 1024),
            GSL.Tooltip.StateText(), GSL.Listing.StateText(), GSL.Deals.StateText(), GSL.Scan.StateText(), GSL.Listed.StateText(), GSL.MemText())
        -- The saved figures for the save line (gsl-save A3; LookupActions, Lookup.SavedAtLoad): these, the Market store's
        -- (its load line's) and the gone records' (Gone.Totals), read once here; the add-on manager's disk figures.
        if GSL.Lookup and type(GSL.Lookup.SavedAtLoad) == "function" then
            GSL.SafeCall("LookupSavedAtLoad", function()
                local _records, goneBytes, _cmp, _traders, _lines, goneStrings = GSL.Gone.Totals()
                local store = GSL.MarketStore and GSL.MarketStore.loadedText
                local getManager = rawget(_G, "GetAddOnManager")
                local okManager, manager = pcall(getManager or tostring)
                GSL.Lookup.SavedAtLoad({
                    sales = { bytes, items + (blocks or 0) },
                    scans = { scanBytes, scanStrings },
                    store = type(store) == "table" and { store.bytes, store.strings } or nil,
                    gone = { goneBytes, goneStrings },
                }, type(getManager) == "function" and okManager and manager or nil)
            end)
        end
        -- What the game said of items in earlier UI loads (AnswersActions): looked at here once, so a store
        -- of another version, of the form or of the game, is dropped at load and said.
        GSL.SafeCall("AnswersState", function() GSL.Log("answers: %s", GSL.Answers.StateText()) end)
        -- The copy of TSC's averages as it stands (TscActions). (Through 0.37.3 a second line, "catalog:
        -- ...", said at every load what add-on code may read of the game's add-on catalog: settled,
        -- private on a console, and gone with the in-game check it was for; the lean pass, 2026-12-07.)
        GSL.SafeCall("TscState", function()
            GSL.Log("TSC copy: %s", GSL.Tsc.StateText())
        end)
    end
    for _, err in ipairs(d.initErrors) do
        GSL.Log("  initError: %s", err)
    end
    -- A broken install should be visible even with the log off.
    if #d.initErrors > 0 then
        GSL.Chat(GSL.Fmt("v%s loaded with %d init error(s); /gsl status for details", GSL.version, #d.initErrors))
    end
end

-- The arrival's memory, for the log (0.31.2): the add-on pool and the Lua heap as the world is
-- entered and 5 and 20 s on, when every add-on has done its work on arrival. His logs had 25 MB
-- arrive between this add-on's load line and the first scan, with nothing to say whose (the
-- user, 2026-12-06: "after a scan ... the memory usage is definitely going way, way up").
-- The first entry of a UI load only: a zone change is no arrival of the add-ons.
local ARRIVAL_S = { 0, 5, 20 }
local function Arrival(seconds)
    GSL.Log("arrival: add-on pool %.2f MB, Lua heap %.1f MB, %d s after the world was entered", GSL.PoolMb() or 0, GSL.HeapMb(), seconds)
end
if rawget(_G, "EVENT_PLAYER_ACTIVATED") then
    EVENT_MANAGER:RegisterForEvent(GSL.name .. "_Arrival", EVENT_PLAYER_ACTIVATED, GSL.Guard("Arrival", function()
        EVENT_MANAGER:UnregisterForEvent(GSL.name .. "_Arrival", EVENT_PLAYER_ACTIVATED)
        -- The records of a form saved before 0.34.0 counted and said, and the daily pass looked at 30 s from here (DailyActions).
        if GSL.Daily then
            GSL.SafeCall("DailyArrived", GSL.Daily.Arrived)
        end
        -- The copy of TSC's averages is looked at 30 s from here (TscActions).
        if GSL.Tsc then
            GSL.SafeCall("TscArrived", GSL.Tsc.Arrived)
        end
        for _, seconds in ipairs(ARRIVAL_S) do
            if seconds == 0 then
                Arrival(0)
            else
                zo_callLater(GSL.Guard("ArrivalLater", function() Arrival(seconds) end), seconds * 1000)
            end
        end
    end))
end

-- DIAGNOSTIC (crash-0227), to remove once the cause is settled. One line as the UI goes (the
-- player deactivated: a loading screen, a UI reload, one the game forces included): the add-on
-- pool read at that moment, the scene on show, and where a Market opening outside a trader is
-- under way, how long since it began, the highest pool its jobs read since and the jobs under
-- way. The forced UI reload of 2026-12-07 02:27 came in the second the Market's own scene was
-- pushed over the inventory, with the last pool on record older than that moment, so whether
-- memory spilled over or the push itself ended the UI is not known (the user, 2026-12-07: "it
-- looks like it crashed when I tried to open the market from the tooltip of the item. Hopefully
-- that's in the logs too, but I don't know."). Its saved write reaches the disk: Error Catcher's
-- own deactivation note, "left Elden Root", is on the record of that very reload. Nothing runs
-- between two such moments: no timer, no table per frame (QueryActions, Query.marketOpenedMs).
local function UiGoes()
    local scene = SCENE_MANAGER and SCENE_MANAGER:GetCurrentScene()
    local sceneName = scene and scene.GetName and scene:GetName() or "no scene"
    local Query = GSL.Query
    local opening = "no Market opening outside a trader under way"
    if Query and Query.marketOpenedMs then
        opening = GSL.Fmt("the Market opened outside a trader %.1f s before: the highest pool its jobs read since: %s; jobs under way: %s",
            (GetGameTimeMilliseconds() - Query.marketOpenedMs) / 1000,
            Query.marketPoolHighestMb and string.format("%.2f MB", Query.marketPoolHighestMb) or "none read", Query.LabelsText())
    end
    GSL.Log("the UI goes (player deactivated): %s, scene %s; %s", GSL.MemText(), sceneName, opening)
    -- (The maintained Market store's marks saved as the game writes the saved variables, and the session's rise.)
    if GSL.MarketStore then
        GSL.MarketStore.Call("UiGoes", GSL.MarketStore.UiGoes)
    end
    -- (And what the add-on's own jobs changed the pool by inside their steps over this UI load: gsl-memfirst.)
    local own = Query and Query.OwnPoolText and Query.OwnPoolText()
    if own then
        GSL.Log("memory as the UI goes: the add-on's jobs inside their own steps since the UI loaded: %s", own)
    end
    -- (And the trace's last stretch and the UI load by door: MemoryActions.)
    if GSL.Memory then
        GSL.SafeCall("MemoryUiGoes", GSL.Memory.UiGoes)
    end
end
if rawget(_G, "EVENT_PLAYER_DEACTIVATED") then
    EVENT_MANAGER:RegisterForEvent(GSL.name .. "_UiGoes", EVENT_PLAYER_DEACTIVATED, GSL.Guard("UiGoes", UiGoes))
end

EVENT_MANAGER:RegisterForEvent(GSL.name .. "_Loaded", EVENT_ADD_ON_LOADED, GSL.Metered("Loaded", function(_event, addonName)
    if addonName == GSL.name then
        EVENT_MANAGER:UnregisterForEvent(GSL.name .. "_Loaded", EVENT_ADD_ON_LOADED)
        Initialize()
    end
end))

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("Main")
end
