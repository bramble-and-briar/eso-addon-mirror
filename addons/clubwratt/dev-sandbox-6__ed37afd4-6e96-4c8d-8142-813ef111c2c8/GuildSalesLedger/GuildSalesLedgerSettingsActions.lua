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

---What the ledger holds and what fetching is doing, for the Status row and /gsl status.
---@return string
function Settings.StatusText()
    local sales, items, bytes = Store.Totals()
    local now = GetTimeStamp()
    local lines = {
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
    for _, line in ipairs(Scan.StatusLines(now)) do
        lines[#lines + 1] = line
    end
    return table.concat(lines, "\n")
end

---Forget every sale, on the second press within a few seconds.
local function ForgetPressed()
    local now = GetTimeStamp()
    if forgetArmedAt and now - forgetArmedAt <= FORGET_CONFIRM_S then
        forgetArmedAt = nil
        Store.Forget()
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
        state = "LibHarvensAddonSettings not installed: no page (/gsl opens the ledger)"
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

    Button("LEDGER", "Open", "Browse what your guilds' traders sold: one row per item or per sale, in the order you pick, for a period, for one guild or all, with a name search.",
        function() GSL.Browse.Open(true) end)
    Button("STATUS", "Read Now", Settings.StatusText, function()
        Capture.Now()
        Alert("Guild Sales Ledger: reading your guilds' trader history.")
    end)

    Add({ type = LAS.ST_SECTION, label = "TOOLTIPS" })
    Check("Guild sales in tooltips", "tooltip", "Under an item's name: how often it sold in your guilds, the average and range for one, and when it last sold.")
    Slider("Days counted", "tooltipDays", 1, 30, "The days of sales the tooltip lines count.", function() Query.RebuildStats("setting") end)
    Check("Compare with TSC", "compareTsc", "Say how far your guilds' average lies above or below TSC Price Fetcher's. Needs the add-on TSC Price Fetcher.")

    Add({ type = LAS.ST_SECTION, label = "LISTING" })
    Check("Price for one when listing", "listing", "On a guild trader's Create Listing screen: the listing's price for one under Profit, how it lies against TSC Price Fetcher's average and your guilds' own, and buttons (stick clicks) that move the price for one a gold down or up.")
    Check("Start price", "listStart", "A listing starts at the percentage below under a base, taking the place of TSC's Auto List Average (which need not be switched off). The base is the cheapest listing of another seller the ledger has seen, where Cheapest listing first is on and it has seen one; else the lower of TSC Price Fetcher's average and your guilds' own.")
    Check("Cheapest listing first", "listListed", "The start price goes under the cheapest listing of the item by another seller: from the search results you looked at in the last two hours, and from trader scans of the last seven days, this guild's store first. A listing under half the average is taken for a bargain that will be gone and skipped; where even the cheapest lies more than half above the average, the average is used. Off: always the average.")
    Check("Where it is listed", "listedTooltip", "While a guild store is open, an item's tooltip says which of your guilds hold a listing of it (how many, and the cheapest for one) and which do not, with how long ago it sold there. Your listings in a guild are known once you have opened its Listings tab; a guild not opened yet reads \"not read\". What you list, cancel and sell after that is followed.")
    Slider("Percent under", "listPercent", 0, GSL.ListingUtils.MAX_PERCENT, "How far under its base a listing starts. A price for one of 100 or more is rounded down to a whole number.", nil, " %")

    Add({ type = LAS.ST_SECTION, label = "DEALS" })
    Check("Deals at traders", "deals", "On a guild trader's search results: a listing that would leave gold when bought and sold on at the average is marked with that margin, the tooltip says the margin against TSC Price Fetcher's average and your guilds' own, Next Deal jumps between the marked ones and Find Deals turns the pages until one shows. Margins are after the listing fee and the trader's cut.")
    Slider("Deal from", "dealGoldK", 1, 200, "The margin, in thousands of gold, a listing has to leave to count as a deal. Where both averages are known the lower margin counts.", nil, "k gold")

    Add({ type = LAS.ST_SECTION, label = "TRADER SCANS" })
    Check("Scan Trader button", "scan", "On a guild trader's search results: Scan Trader (the third face button) reads the search from its first page to its last and keeps every listing: item, stack, price, time left and seller. Search with nothing set to take the whole store; any guild's trader will do. It turns the pages at the game's own pace, so a large store takes minutes. Back stops it and keeps what was read. Status says what is kept.")
    Button("FORGET TRADER SCANS", "Forget", "Drop every trader scan of this megaserver. Press twice.", function() Alert(Scan.ForgetPressed()) end)

    Add({ type = LAS.ST_SECTION, label = "HISTORY" })
    Check("Fetch history", "autoFetch", "Ask the game for your guilds' recent trader history after you enter the world, at most every 15 minutes. Off: only what you page through under Guild > History > Sales is read.")
    Slider("Fetch back", "fetchDays", 1, 30, "How far back a fetch reaches at most. After the first one a fetch only asks for what is newer than the ledger's newest sale.")
    Slider("Keep", "keepDays", 7, 90, "Sales older than this are dropped at the next UI load. More days take more add-on memory: Status says how much is in use.")

    Add({ type = LAS.ST_SECTION, label = "LOG" })
    Check("Log", "log", "One line per reading, fetch and upkeep step to LibConsoleLogger (never to chat).")
    Check("Detail log", "debug", "Also every slice read and every request made. Fills the log fast.")
    Button("EXPORT LOG", "Export", "Send the buffered log to the LibConsoleLogger receiver.", function() GSL.Export() end)
    Button("FORGET ALL SALES", "Forget", "Drop every sale and item of this megaserver from the ledger. Press twice.", ForgetPressed)

    state = "page added"
    return true
end

---@return string
function Settings.StateText()
    return state
end

GSL.Settings = Settings
