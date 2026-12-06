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
    for _, moduleName in ipairs({ "StoreUtils", "Item", "Store", "QueryUtils", "Query", "CaptureUtils", "Capture", "TooltipUtils", "Tooltip", "BrowseUtils", "Browse", "ListingUtils", "Listing", "DealsUtils", "Deals", "ScanUtils", "GoneUtils", "Gone", "SearchUtils", "Scan", "Search", "Progress", "MarketUtils", "Market", "ListedUtils", "Listed", "FinderUtils", "Finder", "Settings" }) do
        if not GSL[moduleName] then
            table.insert(d.initErrors, "module missing: " .. moduleName)
        end
    end
    if #d.initErrors == 0 then
        GSL.SafeCall("StoreInitialize", GSL.Store.Initialize)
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
        local sales, items, bytes = GSL.Store.Totals()
        local scans, listings, scanBytes = GSL.Scan.Totals()
        GSL.Log("loaded v%s on %s: %d sale(s) of %d item(s) kept, about %.2f MB; %d trader scan(s) with %d listing(s), about %.2f MB; %s; listing: %s; deals: %s; scan: %s; %s; %s", GSL.version,
            GSL.Store.WorldName(), sales, items, bytes / (1024 * 1024), scans, listings, scanBytes / (1024 * 1024),
            GSL.Tooltip.StateText(), GSL.Listing.StateText(), GSL.Deals.StateText(), GSL.Scan.StateText(), GSL.Listed.StateText(), GSL.MemText())
    end
    for _, err in ipairs(d.initErrors) do
        GSL.Log("  initError: %s", err)
    end
    -- A broken install should be visible even with the log off.
    if #d.initErrors > 0 then
        GSL.Chat(GSL.Fmt("v%s loaded with %d init error(s); /gsl status for details", GSL.version, #d.initErrors))
    end
end

EVENT_MANAGER:RegisterForEvent(GSL.name .. "_Loaded", EVENT_ADD_ON_LOADED, function(_event, addonName)
    if addonName == GSL.name then
        EVENT_MANAGER:UnregisterForEvent(GSL.name .. "_Loaded", EVENT_ADD_ON_LOADED)
        Initialize()
    end
end)
