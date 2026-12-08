-- GuildSalesLedgerSettingsActions.lua: the add-on's page in the Add-Ons menu (LibHarvensAddonSettings).
--
-- Typing a slash command on a console means opening the chat keyboard, so everything a command
-- does has a row here: open the Market and the scans, read history now, export the log, forget.
-- The Status row also says which trader scans are kept. Two settings are left on it, Preview at a
-- trader and Scan on arrival (ScanActions): every other is fixed in the code (GSL.Fixed).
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
    local function Check(label, key, tooltip)
        Add({ type = LAS.ST_CHECKBOX, label = label, tooltip = tooltip, getFunction = function() return S()[key] == true end,
            setFunction = function(value) S()[key] = value and true or false end })
    end
    local function Button(label, buttonText, tooltip, onClick)
        Add({ type = LAS.ST_BUTTON, label = label, buttonText = buttonText, tooltip = tooltip, clickHandler = GSL.Guard("Settings " .. label, onClick) })
    end

    -- The page (the lean pass, 2026-12-07): its buttons, and the one setting the owner turned. The
    -- owner, 2026-12-07: "There are also tons of settings that I don't even mess with. I think we
    -- have to stay with the happy path there, and the stuff that I'm using should just be the
    -- default for now unless I ask for it to be configurable." Through 0.37.3 the page had 29
    -- settings under six headings (Tooltips, Listing, Deals, Trader Scans, History, Log); the 27 he
    -- never changed are fixed at what his console uses (GSL.Fixed, GuildSalesLedger.lua), Quick Sell
    -- is set by the Create Listing screen's third button alone, and the headings went with their rows.
    --
    -- One way in (the user, 2026-12-06: "In settings just have one page: just the market ... have
    -- it open with whatever filters you had last ... Scans is useful so keep that"). Through
    -- 0.27.0: Ledger, Deals, Market, Listings and Scans. (From gsl-ux, 2026-12-07, the word in the
    -- search box is no longer among those filters: every opening has an empty box; ARCHITECTURE.md,
    -- "The Market's views, one rule", has the words that supersede.)
    local Fixed = GSL.Fixed
    Button("MARKET", "Open", WithScans(string.format("Every item in your trader scans, a row an item: how many are listed, the price of its most profitable listing over what it goes for, the profit and %% of buying that listing and selling it on, how fast it sells and when it was last seen. It opens with the ticks, prices, categories and order you left it with. The ticks at the top narrow it to Deals, Fast Sellers and Scalp Candidates; the search box finds an item by name. On a row: where the item is listed, and its sales. It reads the scans kept, as old as each scan (Scan Trader, at a guild trader or in your own guild's store at a banker); nothing is sent to a trader. A deal is a listing that would leave %s gold or more, bought and sold on, after the listing fee and the trader's cut: %s on a fast seller, an item your guilds sold %d times or more in %d days.",
        -- (The one formatter of gold, as the Market it describes writes the same margins: gsl-same, 2026-12-07; through 0.39.0 "5,000 gold", "3,000".)
        QueryUtils.Gold(Fixed.dealGoldK * 1000), QueryUtils.Gold(Fixed.quickGoldK * 1000), Fixed.fastSales, Fixed.tooltipDays)),
        function() GSL.Browse.Open(true, "market") end)
    Button("SCANS", "Open", WithScans("The trader scans themselves, a row a trader: how many listings, pages, items and sellers, when it was scanned, whether it holds the whole store or stopped early (and at which page Resume Scan would take it up), and what it takes of add-on memory. Ordered by any column; View Listings shows what a scan holds."),
        function() GSL.Browse.Open(true, "scans") end)
    Button("STATUS", "Read Now", Settings.StatusText, function()
        Capture.Now()
        Alert("Guild Sales Ledger: reading your guilds' trader history.")
    end)
    -- (The row Guild sales in tooltips stood here, fixed on now. Its words were of 2026-12-06, part D:
    -- how often it sells in one line, in place of the guilds' sales; the user, 2026-12-06: "just say how
    -- often it sells in one line", which the tooltip still does: TooltipActions.)
    -- The Ledger's own copy of TSC's averages, and TSC's version (TscActions; the lean-memory plan,
    -- P3). The user, 2026-12-06: "there can be a button in the settings that will pop open a web
    -- view, which displays the latest published version. As a user, I can tell if we're not on the
    -- latest version pretty easily, without having to go through the game's dialogues".
    -- (Through 0.37.3 a second row, TSC VERSION > Check Now, asked the game's own add-on catalog
    -- where add-on code may: a console keeps the catalog private, so the row was never there.)
    Button("TSC PRICES", "Latest Version", GSL.Tsc.SettingsText, function() GSL.Tsc.OpenPage() end)
    -- (Deals after a scan went in gsl-quiet with the alerts it switched (the owner, 2026-12-06 about
    -- 23:20: "We can probably get rid of those alerts at the top of the screen"); what a scan's store holds is on
    -- Status.)
    -- Preview at a trader (the design of 2026-12-06): off by default, so that with it off the
    -- Market at a trader is as it was through 0.33.0, with no Preview there. The owner turned it on.
    Check("Preview at a trader", "previewAtTrader", "With the Market table up inside a guild trader's screen, Preview (the left stick's click, as elsewhere) on a row the game can show in 3D shows it there, in the trader's own scene: no screen is opened over the trader, so the visit goes on. Back returns to the table on the same row. Not while a scan turns the trader's pages. Needs Preview Anywhere, as Preview does everywhere. Off: no Preview at a trader.")
    -- Scan on arrival (ScanActions, ArriveAtTrader; the plan of 2026-12-07, chunk 3): on by default. James,
    -- 2026-12-07: "when I click on a trader, I think we want to open our own market and start a scan automatically".
    Add({ type = LAS.ST_CHECKBOX, label = "Scan on arrival",
        tooltip = "On: talking to a guild trader of a guild you are not in puts the Market up over the trader and scans the store by itself, newest first, the Market saying when that trader was last scanned (Never scanned, Last scanned 12 min ago). Back leaves the Market and the scan for the trader's own screen, on the page the scan was reading. Filters left on the Browse tab are cleared first, as its Reset Search does. Not at a banker, nor at a trader of your own guilds; and where add-on memory is too full for a scan, the Market says so instead. Off: a scan begins only on Scan Trader.",
        getFunction = function() return S().autoScan ~= false end,
        setFunction = function(value) S().autoScan = value and true or false end })
    Button("FORGET TRADER SCANS", "Forget", "Drop every trader scan of this megaserver. Press twice.", function() Alert(Scan.ForgetPressed()) end)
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
