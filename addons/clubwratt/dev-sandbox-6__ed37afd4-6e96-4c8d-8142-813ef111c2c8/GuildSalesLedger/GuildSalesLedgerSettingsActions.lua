-- GuildSalesLedgerSettingsActions.lua: the add-on's page in the Add-Ons menu (LibHarvensAddonSettings).
--
-- Typing a slash command on a console means opening the chat keyboard, so everything a command
-- does has a row here: open the ledger, read history now, the settings, the log, forget.
-- The Status row also says which trader scans are kept.
local GSL = GuildSalesLedger
local Store = GSL.Store
local Query = GSL.Query
local QueryUtils = GSL.QueryUtils
local Capture = GSL.Capture
local Scan = GSL.Scan

local Settings = {}

local FORGET_CONFIRM_S = 10

local state = "not set up yet"
local forgetArmedAt = nil

local function S()
    return GSL.state.savedVars
end

local function Alert(text)
    if rawget(_G, "ZO_Alert") and rawget(_G, "UI_ALERT_CATEGORY_ALERT") then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, text)
    end
    GSL.Chat(text)
end

---A heading in a row's words: the deals' gold.
---@param text string
---@return string
local function Head(text)
    return "|cFFD640" .. text .. "|r"
end

---What the ledger holds and what fetching is doing, for the Status row and /gsl status: the sales
---of the player's guilds (read from the game's history, nothing to scan) and the trader scans
---(what stores had for sale, read by Scan Trader), each under its heading.
---@return string
function Settings.StatusText()
    local sales, items, bytes = Store.Totals()
    local now = GetTimeStamp()
    local lines = {
        Head("YOUR GUILDS' SALES") .. " (read from the game's history by itself)",
        string.format("%s sale(s) of %s item(s) kept, about %.1f MB of add-on memory.", QueryUtils.Number(sales), QueryUtils.Number(items), bytes / (1024 * 1024)),
        "History: " .. Capture.StateText() .. ".",
    }
    for _, guildId in ipairs(Store.GuildIds()) do
        local record = Store.Record(guildId)
        if record and (record.n or 0) > 0 then
            local newest = Store.NewestTime(guildId)
            lines[#lines + 1] = string.format("%s: %s sale(s), newest %s.", record.name ~= "" and record.name or tostring(guildId), QueryUtils.Number(record.n),
                newest and QueryUtils.Ago(now - newest) or "unknown")
        end
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = Head("TRADER SCANS") .. " (what stores had for sale, read by Scan Trader)"
    local scanDeals = GSL.Finder.LastScanDeals(now)
    if scanDeals then
        lines[#lines + 1] = scanDeals
    end
    for _, line in ipairs(Scan.StatusLines(now)) do
        lines[#lines + 1] = line
    end
    return table.concat(lines, "\n")
end

---A row's words with how many scans there are to read under them, and where add-on memory keeps one from being made.
---@param words string
---@return fun(): string
local function WithScans(words)
    return function()
        local scans, listings = Scan.Totals()
        local parts = { words }
        if scans == 0 then
            parts[#parts + 1] = Head("No trader scan is kept yet.") .. " At a guild trader: Search with nothing set, then Scan Trader."
        else
            parts[#parts + 1] = Head(string.format("%d trader scan(s) kept", scans)) .. string.format(", %s listing(s). Scans > Open lists them.", QueryUtils.Number(listings))
        end
        local waiting = Scan.WaitText()
        if waiting then
            parts[#parts + 1] = waiting
        end
        return table.concat(parts, "\n\n")
    end
end

---Forget every sale, on the second press within a few seconds.
local function ForgetPressed()
    local now = GetTimeStamp()
    if forgetArmedAt and now - forgetArmedAt <= FORGET_CONFIRM_S then
        forgetArmedAt = nil
        Store.Forget()
        -- The listings seen to go are history as sales are: forgotten with them.
        GSL.Gone.Forget()
        Query.RebuildStats("forgotten")
        GSL.Log("ledger forgotten on request")
        Alert("Guild Sales Ledger: every sale forgotten.")
        return
    end
    forgetArmedAt = now
    Alert(string.format("Guild Sales Ledger: press Forget again within %d seconds to drop every sale.", FORGET_CONFIRM_S))
end

---Add the page, once the saved variables are loaded.
---@return boolean added
function Settings.Initialize()
    local LAS = rawget(_G, "LibHarvensAddonSettings")
    if type(LAS) ~= "table" or not LAS.AddAddon then
        state = "LibHarvensAddonSettings not installed: no page (/gsl opens the Market)"
        return false
    end
    local panel = LAS:AddAddon(GSL.displayName)
    if not panel then
        state = "LibHarvensAddonSettings gave no page"
        return false
    end
    panel.author, panel.version = "clubwratt", "v" .. tostring(GSL.version)
    local function Add(row)
        panel:AddSetting(row)
    end
    local function Check(label, key, tooltip, onChange)
        Add({ type = LAS.ST_CHECKBOX, label = label, tooltip = tooltip, getFunction = function() return S()[key] == true end,
            setFunction = function(value)
                S()[key] = value and true or false
                if onChange then
                    onChange()
                end
            end })
    end
    -- `unit` is a plain string: the library takes its length before it would call a function.
    local function Slider(label, key, min, max, tooltip, onChange, unit)
        Add({ type = LAS.ST_SLIDER, label = label, tooltip = tooltip, min = min, max = max, step = 1, format = "%d", unit = unit or " d",
            getFunction = function() return tonumber(S()[key]) or min end,
            setFunction = function(value)
                S()[key] = math.floor(tonumber(value) or min)
                if onChange then
                    onChange()
                end
            end })
    end
    local function Button(label, buttonText, tooltip, onClick)
        Add({ type = LAS.ST_BUTTON, label = label, buttonText = buttonText, tooltip = tooltip, clickHandler = GSL.Guard("Settings " .. label, onClick) })
    end

    -- One way in (the user, 2026-12-06: "In settings just have one page: just the market ... have
    -- it open with whatever filters you had last ... Scans is useful so keep that"). Through
    -- 0.27.0: Ledger, Deals, Market, Listings and Scans.
    Button("MARKET", "Open", WithScans("Every item in your trader scans, a row an item: how many are listed, the lowest price over what it goes for, the profit and % of buying the cheapest and selling it on, how fast it sells and when it was last seen. It opens with the ticks, prices, categories and order you left it with. The ticks at the top narrow it to Deals, Fast Sellers and Scalp Candidates; the search box finds an item by name. On a row: where the item is listed, and its sales. It reads the scans kept, as old as each scan (Scan Trader, at a guild trader or in your own guild's store at a banker); nothing is sent to a trader. Deal from, below, sets the margin."),
        function() GSL.Browse.Open(true, "market") end)
    Button("SCANS", "Open", WithScans("The trader scans themselves, a row a trader: how many listings, pages, items and sellers, when it was scanned, whether it holds the whole store or stopped early (and at which page Resume Scan would take it up), and what it takes of add-on memory. Ordered by any column; Its Listings shows what a scan holds. On the wide screen only."),
        function() GSL.Browse.Open(true, "scans") end)
    Check("Searches update scans", "searchScans", "Every search you make at a trader whose scan is kept is read against that scan, with the filters the search had: a listing the scan holds that should be among the results and is not was bought or taken down, so it leaves the scan (and Deals and the Market) and is kept as a listing that went; a result the scan does not hold joins it. With filters set, the scan button reads Read Search and turns the search's pages for that. Nothing is called gone where the filters cannot be judged (a level range) or the pages read do not reach. Off: only whole scans change what is kept.")
    Check("Scan progress bar", "scanBar", "A thin bar along the top edge of the screen while a trader is scanned, as far as the scan is, going by what the store held when it was last read whole. Faint and full width at a trader never read whole. Not shown while the Market table is up: that has a bar of its own under its header, whatever this is set to (gold for a scan under it, blue for its own reading).")
    Check("Old views", "oldViews", "The wide screen has one Market table, and the scans beside it. On: the shoulders step through the views of before in its place: what your guilds' traders sold (Items, Sales) and the three views the Market took the place of (Deals, Listings, Market by price band). With it on, Market above opens the Market by price band.")
    Check("Wide screen", "wideScreen", "The screens above as a table across the screen: a dozen rows with a column for each figure, ordered by any column, and the item's own tooltip beside it. With the Preview Anywhere add-on installed, L3 on a row previews the item in 3D (a furnishing, or what a plan makes). Off: the narrow list of before, one figure a row, should the table not show as it ought to.")
    Button("STATUS", "Read Now", Settings.StatusText, function()
        Capture.Now()
        Alert("Guild Sales Ledger: reading your guilds' trader history.")
    end)

    Add({ type = LAS.ST_SECTION, label = "TOOLTIPS" })
    Check("Guild sales in tooltips", "tooltip", "Under an item's name, wherever the game shows an item (bags, vendors, traders, crafting): its Fair Price (and what a stack of it goes for), what your trader scans list of it (the lowest price, when and where that was seen, how many listings), and your guilds' sales: the latest, the Days counted, 30 days, and everything kept where that holds more. TSC Price Fetcher's own lines are left out where these are written: its average is in the Fair Price.")
    Slider("Days counted", "tooltipDays", 1, 30, "The days the first tooltip row counts. Listing prices and deals go by the average of these days.", function() Query.RebuildStats("setting") end)
    Check("Compare with TSC", "compareTsc", "Beside an item on the ledger's own Sales screens, say how far your guilds' average lies above or below TSC Price Fetcher's. Needs the add-on TSC Price Fetcher.")

    Add({ type = LAS.ST_SECTION, label = "LISTING" })
    Check("Price for one when listing", "listing", "On a guild trader's Create Listing screen: the listing's price for one under Profit, how it lies against TSC Price Fetcher's average and your guilds' own, and buttons (stick clicks) that move the price for one a gold down or up.")
    Check("Start price", "listStart", "A listing starts at the percentage below under a base, taking the place of TSC's Auto List Average (which need not be switched off). There are two bases, and the third face button on the Create Listing screen goes from the one to the other: the Fair Price (what the item goes for) and the Quick Sell (the lowest out there).")
    Check("Quick Sell", "listQuick", "Which start price a listing begins at. Off: the Fair Price, under what the item goes for: the lower of TSC Price Fetcher's average and your guilds' own (your guilds' from three sales), or the third-cheapest listing where three or more in your scans lie under that. On: the Quick Sell, under the cheapest listing of another seller at any trader you scanned or searched. The third face button on the Create Listing screen picks the other one, and this setting follows it.")
    Check("Cheapest listing first", "listListed", "The start prices are read from what is listed as well as from what sold: the search results you looked at in the last two hours and the trader scans of the last seven days. A listing under half the average is taken for a bargain that will be gone and skipped; one above the average counts only while it has been up less than a day and lies no more than half above it. Off: both start prices are the average, less the percentage.")
    Check("Where it is listed", "listedTooltip", "While a guild store is open, an item's tooltip says which of your guilds hold a listing of it (how many, and the cheapest for one) and which do not, with how long ago it sold there. Your listings in a guild are known once you have opened its Listings tab; a guild not opened yet reads \"not read\". What you list, cancel and sell after that is followed.")
    Slider("Percent under", "listPercent", 0, GSL.ListingUtils.MAX_PERCENT, "How far under its base a listing starts. A price for one of 100 or more is rounded down to a whole number.", nil, " %")

    Add({ type = LAS.ST_SECTION, label = "DEALS" })
    Check("Deals at traders", "deals", "On a guild trader's search results: a listing that would leave gold when bought and sold on at the average is framed in gold, has its prices in gold and, after the name, its margin and what that is of the price (+16k 32%); the tooltip says the margin against TSC Price Fetcher's average and your guilds' own, Next Deal jumps between the marked ones and Find Deals turns the pages until one shows. Margins are after the listing fee and the trader's cut.")
    Slider("Deal from", "dealGoldK", 1, 200, "The margin, in thousands of gold, a listing has to leave to count as a deal, at a trader and on the Deals list (which puts the best return on the price first). Where both averages are known the lower margin counts.", nil, "k gold")
    Slider("Deals: sells at least", "dealPace", 0, 4, "A listing is a deal only on an item known to sell this fast, and deals are put in order by it: the fastest sellers first, and among those the highest return. 0: any item, known to sell or not. 1: two or more sales in four weeks. 2: in two weeks. 3: in a week. 4: in a day. A sale is one in your guilds' history or a listing a rescan or a search found gone with time left. Applies to the trader's rows, the scan's alerts and Market alike.", nil, "")
    Slider("Fast seller from", "fastSales", 0, 200, "An item your guilds sold this many times or more in the Days counted is a fast seller: tempering alloys, platings, waxes, style stones. A listing of one is a deal from the smaller margin below, since it is sold again within the day and, a material, waits in your craft bag without taking a place. Tick Fast Sellers in the Deals dropdown to see those alone. 0: no item is one.", nil, " sales")
    Slider("Fast deal from", "quickGoldK", 1, 50, "The margin, in thousands of gold, a listing of a fast seller has to leave to count as a deal.", nil, "k gold")
    Check("Deals after a scan", "dealAlert", "When a scan of a trader has read the whole store, an alert says how many deals that store holds and names the best three, fast sellers first. Status keeps the last one.")

    Add({ type = LAS.ST_SECTION, label = "TRADER SCANS" })
    Check("Scan Trader button", "scan", "On a guild trader's search results: Scan Trader (the third face button) reads the search from its first page to its last and keeps every listing: item, stack, price, time left and seller. Search with nothing set to take the whole store; any guild's trader will do, and your own guilds' stores at a banker. It turns the pages at the game's own pace, so a large store takes minutes. Back stops it and keeps what was read. A page that does not come is asked for again, four times; a scan that stops early is taken up where it stopped: for 30 minutes the button at that trader reads Resume Scan (search again with nothing set first), and Status says how the last scan ended. The scans of as many traders are kept as fit 16 MB of add-on memory (a full store of 15,000 listings takes about 1.2); over that the oldest goes, one of your own guilds' last. Deals and Listings, at the top, read them. A scan does not begin, and stops with what it has, while add-on memory is at 85 MB or more (the game switches every add-on off at 90): close the game and start it again first, since a UI reload leaves the memory standing. Status says what is kept.")
    Check("Market during a scan", "scanMarket", "While Scan Trader turns a store's pages, the Market table is up in place of the trader's screen, with every button it has anywhere: Where Listed, View Sales, the filters. It opens with Deals ticked and nothing else (the ticks you left the Market with are kept for everywhere else), and a deal on a page the scan has just read comes in as a row at once. The trader stays open underneath and the scan runs on; the line under the title says how far it is, the third face button stops it, and Back gives the trader's screen back with the scan still running. Needs Wide screen. Off: a scan stays on the trader's own screen.")
    Check("Where Listed at a trader", "traderLedger", "On a guild trader's search results: Where Listed (the third face button held: Triangle or Y) opens every listing of the row's item in your scans, cheapest first, in the ledger's table in place of the trader's screen: trader, price, age of the scan, the profit where one is a deal, and View Sales for what your guilds sold of it. Back gives the trader's results back with the cursor on the row. The same as hold Square on a row of the ledger's own tables. Takes effect at the next UI load.")
    Check("Swap Scan and Where Listed", "traderSwap", "At a trader, Scan Trader is the third face button pressed and Where Listed the same button held. On: the other way round (for another add-on that uses the press). Takes effect at the next UI load.")
    Button("FORGET TRADER SCANS", "Forget", "Drop every trader scan of this megaserver. Press twice.", function() Alert(Scan.ForgetPressed()) end)

    Add({ type = LAS.ST_SECTION, label = "HISTORY" })
    Check("Fetch history", "autoFetch", "Ask the game for your guilds' recent trader history when you enter the world, at most every 3 hours (UI reloads and restarts of the game do not ask sooner; Status > Read Now asks at once). The game holds 30 days of it, so nothing is lost in between. Off: only what you page through under Guild > History > Sales is read.")
    Slider("Fetch back", "fetchDays", 1, 30, "How far back a fetch reaches at most. After the first one a fetch only asks for what is newer than the ledger's newest sale.")
    Slider("Keep", "keepDays", 7, 365, "Sales older than this are dropped at the next UI load. The game hands over 30 days of history; above 30 the ledger keeps what the game has dropped, and the tooltip gains a row for everything kept. That costs add-on memory, about a megabyte for every 25,000 sales and as much again for the tooltip's figures (Status says how much is in use), and the game switches every add-on off when all of them together reach 90 MB: raise it only where there is room.",
        function() Query.RebuildStats("setting") end)

    Add({ type = LAS.ST_SECTION, label = "LOG" })
    Check("Log", "log", "One line per reading, fetch and upkeep step to LibConsoleLogger (never to chat).")
    Check("Detail log", "debug", "Also every slice read and every request made. Fills the log fast.")
    Button("EXPORT LOG", "Export", "Send the buffered log to the LibConsoleLogger receiver.", function() GSL.Export() end)
    Button("FORGET ALL SALES", "Forget", "Drop every sale and item of this megaserver from the ledger, and every listing seen to go from a trader. Press twice.", ForgetPressed)

    state = "page added"
    return true
end

---@return string
function Settings.StateText()
    return state
end

GSL.Settings = Settings
