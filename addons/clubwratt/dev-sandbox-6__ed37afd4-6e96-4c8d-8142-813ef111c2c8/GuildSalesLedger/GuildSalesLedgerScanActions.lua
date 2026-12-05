-- GuildSalesLedgerScanActions.lua: a guild trader's listings, read whole and kept.
--
-- Scan Trader (the third face button on a trader's search results) reads the search the results
-- list holds from its first page to its last and keeps every listing: the item, the stack, the
-- price, when it runs out and who listed it. A search with nothing set is the whole store; the
-- player's own guilds or not makes no difference.
--
-- The pages are turned by DealsActions' page turning, which is the game's own paging with the
-- game's cooldown: nothing here sends a request, and the results list shows each page as it
-- comes. A page is read off the list's own data, with no call per listing but one for the page
-- (that the list holds the page the game does).
--
-- Back stops a scan; leaving the trader, a trader that does not answer and add-on memory running
-- short stop it too. What was read is kept either way (ScanUtils.Keeps says against which older
-- scan). A scan is built beside the one kept and takes its place at the end, so a UI reload
-- mid-scan keeps the old one.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local Store = GSL.Store
local QueryUtils = GSL.QueryUtils
local Deals = GSL.Deals
local ScanUtils = GSL.ScanUtils

local Scan = {}

local POOL_STOP_MB = 80         -- add-on memory, all add-ons together: the game switches them off at 90
local LOG_EVERY_PAGES = 25
local FORGET_CONFIRM_S = 10

local state = "not set up yet"
local run = nil                 -- the scan under way: { guildId, record, itemIndex, sellerIndex, nextPage, skipped }
local forgetArmedAt = nil

local function S()
    return GSL.state.savedVars
end

local function Results()
    local results = rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS")
    return type(results) == "table" and results or nil
end

local function Search()
    local search = rawget(_G, "TRADING_HOUSE_SEARCH")
    return type(search) == "table" and search or nil
end

local function Alert(text)
    if rawget(_G, "ZO_Alert") and rawget(_G, "UI_ALERT_CATEGORY_ALERT") then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, text)
    end
end

---@return integer|nil guildId the guild whose store is open; nil where the game names none
---@return string name
local function TraderGuild()
    local details = rawget(_G, "GetCurrentTradingHouseGuildDetails")
    if type(details) ~= "function" then
        return nil, ""
    end
    local ok, guildId, name = pcall(details)
    if not ok or type(guildId) ~= "number" or guildId <= 0 then
        return nil, ""
    end
    return guildId, tostring(name or "")
end

---The console writes saved variables with its own save data; the game's autosave is asked for one.
local function AskSave()
    local autoSaving = rawget(_G, "AUTO_SAVING")
    if type(autoSaving) == "table" and type(autoSaving.MarkDirty) == "function" then
        pcall(autoSaving.MarkDirty, autoSaving)
    end
end

---@param itemData table a search result as the game's list holds it
---@return string name as its row shows it
local function ItemName(itemData)
    local formatted = rawget(_G, "ZO_TradingHouse_GetItemDataFormattedName")
    if type(formatted) == "function" then
        local ok, name = pcall(formatted, itemData)
        if ok and type(name) == "string" and name ~= "" then
            return name
        end
    end
    return tostring(itemData.name or "")
end

---A listing as text, its item and seller added to the scan's lists where they are new.
---@param itemData table
---@param now integer seconds since 1970
---@return string|nil listing nil where this is no listing to keep
---@return integer|nil expiry
local function Encode(itemData, now)
    if itemData.isGuildSpecificItem then
        return nil, nil
    end
    -- The link's own key, read off its text: a store has thousands of items, and asking the game
    -- which of them are set pieces would cost memory it does not give back. MarketActions finds a
    -- piece's listings in a scan by name when one is asked about.
    local key = StoreUtils.KeyOfLink(itemData.itemLink)
    local stack, price = tonumber(itemData.stackCount), tonumber(itemData.purchasePrice)
    if not key or not stack or not price or stack < 1 or price < 0 then
        return nil, nil
    end
    local record = run.record
    local item = run.itemIndex[key]
    if not item then
        item = #record.items + 1
        record.items[item] = StoreUtils.ItemText(key, itemData.displayQuality, ItemName(itemData))
        run.itemIndex[key] = item
    end
    local seller = 0
    local sellerName = ScanUtils.SellerText(itemData.sellerName)
    if sellerName then
        seller = run.sellerIndex[sellerName]
        if not seller then
            seller = #record.sellers + 1
            record.sellers[seller] = sellerName
            run.sellerIndex[sellerName] = seller
        end
    end
    local expiry = now + math.max(0, math.floor(tonumber(itemData.timeRemaining) or 0))
    return StoreUtils.EncodeSale(item, math.floor(stack), math.floor(price), expiry, seller), expiry
end

---@param itemData table a listing the results list holds
---@return boolean the game holds that listing in that place: the list's page is the game's
local function ListIsCurrent(itemData)
    local info = rawget(_G, "GetTradingHouseSearchResultItemInfo")
    if type(info) ~= "function" then
        return true
    end
    local ok, _icon, _name, _quality, stack, seller, _timeRemaining, price = pcall(info, itemData.slotIndex)
    return not ok or (stack == itemData.stackCount and seller == itemData.sellerName and price == itemData.purchasePrice)
end

---The reader's OnPage: keep the page the results list holds.
---@return string|nil an outcome that ends the scan
local function TakePage()
    local results, search = Results(), Search()
    if TraderGuild() ~= run.guildId then
        return "stopped: another guild's store was opened"
    end
    local pageNumber = search:GetPage()
    if pageNumber ~= run.nextPage then
        return GSL.Fmt("stopped: page %d came where page %d was due", pageNumber + 1, run.nextPage + 1)
    end
    local record = run.record
    local now = GetTimeStamp()
    local list = results.searchResultItemDataList
    local onPage = search:GetNumItemsOnPage()
    local records, times, held = {}, {}, 0
    for slot = 1, onPage do
        local itemData = type(list) == "table" and list[slot] or nil
        if itemData then
            if held == 0 and not ListIsCurrent(itemData) then
                return "stopped: the results list holds another page than the game"
            end
            held = held + 1
            local listing, expiry = Encode(itemData, now)
            if listing then
                records[#records + 1], times[#times + 1] = listing, expiry
            else
                run.skipped = run.skipped + 1
            end
        end
    end
    if onPage > 0 and held == 0 then
        return "stopped: the results list holds none of the page"
    end
    StoreUtils.Pack(record.blocks, record.bn, record.bo, records, times)
    record.n = record.n + #records
    record.pages = record.pages + 1
    run.nextPage = pageNumber + 1
    if record.pages % LOG_EVERY_PAGES == 0 then
        GSL.Log("scan %s: %s, %d item(s), %d seller(s) so far; %s", record.name, ScanUtils.Size(record), #record.items, #record.sellers, GSL.MemText())
    end
    local used = GSL.PoolMb()
    if used and used >= POOL_STOP_MB then
        return GSL.Fmt("stopped: add-on memory is at %d MB", math.floor(used))
    end
    return nil
end

---The reader's OnWaiting: the empty results list says how far the scan is.
local function ShowProgress()
    local results = Results()
    if run and results and type(results.SetEmptyText) == "function" then
        pcall(results.SetEmptyText, results, ScanUtils.ProgressText(ScanUtils.Name(run.record, run.guildId), run.record))
    end
end

---The reader's OnEnd: the scan takes the place of the one kept, or not, and the player is told.
---@param turning table DealsActions' turning
---@param outcome string what ended it
---@param _quiet boolean
---@param complete boolean the last page was read
local function Finish(turning, outcome, _quiet, complete)
    local ended = run
    run = nil
    if not ended then
        return
    end
    local record, guildId, now = ended.record, ended.guildId, GetTimeStamp()
    record.at, record.done = now, complete == true
    local traders = Store.Traders()
    local old = traders[guildId]
    if not ScanUtils.Valid(old) then
        old = nil
    end
    local kept = ScanUtils.Keeps(record, old)
    local droppedNames = {}
    if kept then
        traders[guildId] = record
        for _, otherId in ipairs(ScanUtils.Overflow(traders, guildId, ScanUtils.MAX_TRADERS)) do
            droppedNames[#droppedNames + 1] = ScanUtils.Name(traders[otherId], otherId)
            traders[otherId] = nil
        end
        AskSave()
    end
    local name = ScanUtils.Name(record, guildId)
    local text = GSL.Fmt("%s: %s; %s.", name, outcome, ScanUtils.KeptText(record, old, kept, now))
    if #droppedNames > 0 then
        text = text .. GSL.Fmt(" The oldest scan (%s) was dropped: %d are kept.", table.concat(droppedNames, ", "), ScanUtils.MAX_TRADERS)
    end
    GSL.Log("scan %s (%d): %s; %s, %d item(s), %d seller(s), %d skipped, %d s, about %.2f MB, %s; %s", name, guildId, outcome, ScanUtils.Size(record), #record.items,
        #record.sellers, ended.skipped, math.floor((GetGameTimeMilliseconds() - turning.startedMs) / 1000), ScanUtils.Bytes(record) / (1024 * 1024),
        kept and "kept" or "not kept", GSL.MemText())
    -- Told whoever stopped it: that the listings read are kept is the news.
    Alert("Guild Sales Ledger: " .. text)
end

local reader = {
    lastPage = "the last page was read",
    plain = true,
    OnPage = TakePage,
    OnWaiting = ShowProgress,
    OnEnd = Finish,
}

---The Scan Trader button: begin a scan of the search the results list holds; pressed during one, stop it.
local function Toggle()
    if run then
        Deals.StopTurning("stopped")
        return
    end
    if Deals.IsTurning() then
        return
    end
    local guildId, name = TraderGuild()
    if not guildId then
        Alert("Guild Sales Ledger: the game does not name this trader's guild: no scan.")
        return
    end
    local used = GSL.PoolMb()
    if used and used >= POOL_STOP_MB then
        Alert(GSL.Fmt("Guild Sales Ledger: add-on memory is at %d MB. Reload the UI before a scan.", math.floor(used)))
        return
    end
    run = { guildId = guildId, record = ScanUtils.NewRecord(name), itemIndex = {}, sellerIndex = {}, nextPage = 0, skipped = 0 }
    GSL.Count("traderScans")
    GSL.Log("scan %s (%d) begun; %s", ScanUtils.Name(run.record, guildId), guildId, GSL.MemText())
    Alert(GSL.Fmt("Guild Sales Ledger: scanning %s from the first page. Back stops it and keeps what was read.", ScanUtils.Name(run.record, guildId)))
    local FROM_FIRST = true
    if not Deals.TurnPages(reader, FROM_FIRST) then
        run = nil
        Alert("Guild Sales Ledger: no search results to scan.")
    end
end

local function CanScan()
    return S().scan == true and (run ~= nil or not Deals.IsTurning())
end

---Drop the scans too old to hold a listing still for sale.
local function DropOutdated()
    local traders = Store.Traders()
    for _, guildId in ipairs(ScanUtils.Outdated(traders, GetTimeStamp())) do
        local record = traders[guildId]
        GSL.Log("scan of %s dropped: older than %d days", type(record) == "table" and tostring(record.name) or tostring(guildId), ScanUtils.MAX_AGE_S / 86400)
        traders[guildId] = nil
    end
end

---Put the button on the results list, once the store and the deals are set up.
---@return boolean added
function Scan.Initialize()
    DropOutdated()
    local added, skipped = Deals.AddButtons({
        { name = "Scan Trader", keybind = "UI_SHORTCUT_TERTIARY", alignment = KEYBIND_STRIP_ALIGN_LEFT, visible = CanScan, callback = GSL.Guard("ScanToggle", Toggle) },
    })
    if not added then
        state = "the trader's search results are not hooked: no scan"
        return false
    end
    if #added == 0 then
        state = GSL.Fmt("no button: %s is taken already on the trader's search results", table.concat(skipped, ", "))
        return false
    end
    state = GSL.Fmt("button %s on the trader's search results", table.concat(added, ", "))
    return true
end

---@return boolean a scan is under way
function Scan.IsScanning()
    return run ~= nil
end

---@param guildId integer
---@return GuildSalesLedgerTrader|nil the scan kept for a trader
function Scan.Record(guildId)
    local record = Store.Traders()[guildId]
    return ScanUtils.Valid(record) and record or nil
end

---@return integer[] the traders with a scan kept, the newest scan first
function Scan.GuildIds()
    local traders = Store.Traders()
    local ids = {}
    for guildId, record in pairs(traders) do
        if ScanUtils.Valid(record) then
            ids[#ids + 1] = guildId
        end
    end
    table.sort(ids, function(a, b)
        if traders[a].at ~= traders[b].at then
            return traders[a].at > traders[b].at
        end
        return a < b
    end)
    return ids
end

---@return integer scans kept
---@return integer listings
---@return integer bytes what they cost in memory, roughly
function Scan.Totals()
    local scans, listings, bytes = 0, 0, 0
    for _, guildId in ipairs(Scan.GuildIds()) do
        local record = Store.Traders()[guildId]
        scans = scans + 1
        listings = listings + record.n
        bytes = bytes + ScanUtils.Bytes(record)
    end
    return scans, listings, bytes
end

---What is kept, for the Status row and /gsl status.
---@param now integer
---@return string[] lines
function Scan.StatusLines(now)
    local scans, listings, bytes = Scan.Totals()
    if scans == 0 then
        return { "Trader scans: none kept." }
    end
    local lines = { string.format("Trader scans: %d kept, %s listing(s), about %.1f MB of add-on memory.", scans, QueryUtils.Number(listings), bytes / (1024 * 1024)) }
    for _, guildId in ipairs(Scan.GuildIds()) do
        local record = Store.Traders()[guildId]
        lines[#lines + 1] = string.format("Scan of %s: %s.", ScanUtils.Name(record, guildId), ScanUtils.Summary(record, now))
    end
    return lines
end

---Forget every scan of this megaserver, on the second press within a few seconds.
---@return string what to tell the player
function Scan.ForgetPressed()
    local now = GetTimeStamp()
    if forgetArmedAt and now - forgetArmedAt <= FORGET_CONFIRM_S then
        forgetArmedAt = nil
        local traders = Store.Traders()
        for guildId in pairs(traders) do
            traders[guildId] = nil
        end
        GSL.Log("trader scans forgotten on request")
        return "Guild Sales Ledger: every trader scan forgotten."
    end
    forgetArmedAt = now
    return string.format("Guild Sales Ledger: press Forget again within %d seconds to drop every trader scan.", FORGET_CONFIRM_S)
end

---@return string
function Scan.StateText()
    return state
end

GSL.Scan = Scan
