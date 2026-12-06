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
-- Back stops a scan; leaving the trader, a page that does not come however often it is asked for
-- (DealsActions) and add-on memory running short stop it too. What was read is kept either way
-- (ScanUtils.Keeps says against which older scan). A scan is built beside the one kept and takes
-- its place at the end, so a UI reload mid-scan keeps the old one.
--
-- A scan stopped early is taken up again where it stopped: for RESUME_S the button reads Resume
-- Scan at that trader and asks for the page that was due, whatever page the list is on, adding to
-- what was read. It is the scan in hand (this UI load) or, after a reload or a restart of the
-- game, the scan kept where that one stopped early. Listings sold or posted in between move the
-- pages by as much, so a resumed scan can hold a listing twice or miss one near the seam.
--
-- A whole scan that takes the place of an earlier one is first compared with it, and what it no
-- longer holds is kept (GoneActions): that is all that tells of a sale in a store whose history
-- the game does not give. A scan that stopped early cannot be compared (what it lacks may be on
-- the pages it did not read), so it carries the scan it took the place of (record.base) until it
-- is whole, or until a later scan of the store is.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local Store = GSL.Store
local QueryUtils = GSL.QueryUtils
local Deals = GSL.Deals
local ScanUtils = GSL.ScanUtils
local GoneUtils = GSL.GoneUtils
local Gone = GSL.Gone

local Scan = {}

-- Add-on memory, all add-ons together, where a scan stops and does not begin: the game switches
-- every add-on off at 90 (it names 100), so this is the room left for whatever else then loads.
local POOL_STOP_MB = 85
local COLLECT_EVERY_PAGES = 10  -- at that mark a collection is run before the scan stops, this often at most
local LOG_EVERY_PAGES = 25
local LIVE_DEALS_A_PAGE = 2     -- deals of a page said one by one as a scan passes them; the rest of the page as a count
-- The deals a scan under way has passed are kept until it ends, for the Market table up over it
-- (Scan.Live). A store of a few thousand listings holds tens of deals; past this many the rest
-- wait for the scan's end, when the Market is read from the scan kept.
local LIVE_KEPT = 300
local OPEN_MARKET_MS = 250      -- after a scan begins, the market's table goes up over the trader
local FORGET_CONFIRM_S = 10
local RESUME_S = 30 * 60        -- a scan stopped early is taken up again for this long; after it, a scan begins at the first page
local STATUS_SCANS = 5          -- scans the Status row names; the scans' table has every one

local state = "not set up yet"
local run = nil                 -- the scan under way: { guildId, record, itemIndex, sellerIndex, nextPage, firstPage, skipped, each, collectedAt, expected, startedMs }
local reading = nil             -- a search with filters set being read to its last page (SearchActions keeps what it says): { guildId, name }
local stopped = nil             -- the scan of this UI load that stopped early: { guildId, record }
local lastEnd = nil             -- how the last scan of this UI load ended, for the Status row: { text, at }
local forgetArmedAt = nil
-- Whoever keeps something worked out from the scans (FinderActions' readings) is told when they
-- change: fn("changed") when the scans are forgotten or one taken up again grows where it lies,
-- fn("replaced", { guildId, old, dropped }) when a scan has ended and was kept (old: the record
-- whose place it took, nil where the trader is new; dropped: { guildId, record }[] let go to make room),
-- fn("bought", { guildId, item, key, stack, price, seller }) when one listing was taken out, and
-- fn("scanned", { guildId, name, kept, done }) when a scan has ended and its end has been told,
-- fn("begun", { guildId }) when one has begun, and fn("page", { guildId, page }) when a scan under
-- way has taken a page in (nothing kept changes by either).
-- fn("went", { guildId, item, key, stack, price, seller }) when a search found a listing of a scan
-- gone and fn("added", { guildId, item, stack, price }) when one found a listing the scan lacked:
-- one listing less or more, as with "bought".
local listeners = {}

---@param event string "changed" (the scans kept are other than they were: forgotten, or one grown where it lay), "replaced"
---({ guildId, old: the record that left or nil, dropped: { guildId, record }[] }: a scan ended and was kept), or one of the above
---@param data table|nil
local function Tell(event, data)
    for index, listener in ipairs(listeners) do
        GSL.SafeCall("ScanListener" .. index, listener, event, data)
    end
end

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
Scan.TraderGuild = TraderGuild

---Where the player stands, as the game names it: the place and, where it is another name, its zone.
---A guild's store moves with the week's bids, so this is where the store was when it was scanned.
---@return string|nil "Mournhold, Deshaan"; nil where the game names nothing
local function Whereabouts()
    local function Ask(name)
        local ask = rawget(_G, name)
        local ok, text = pcall(function() return type(ask) == "function" and ask() or nil end)
        return ok and type(text) == "string" and text or ""
    end
    return ScanUtils.Where(Ask("GetPlayerLocationName"), Ask("GetPlayerActiveZoneName"))
end

---@return table<integer, boolean> the guilds the player is a member of
local function OwnGuilds()
    local own = {}
    local count, idOf = rawget(_G, "GetNumGuilds"), rawget(_G, "GetGuildId")
    if type(count) == "function" and type(idOf) == "function" then
        for index = 1, count() do
            own[idOf(index)] = true
        end
    end
    return own
end
Scan.OwnGuilds = OwnGuilds

---@return string|nil a sentence where add-on memory keeps a scan from beginning now
function Scan.WaitText()
    return ScanUtils.WaitText((GSL.PoolMb()), POOL_STOP_MB)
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
Scan.ItemName = ItemName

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
    local forOne = price / stack
    local band = forOne >= 100000 and 4 or forOne >= 10000 and 3 or forOne >= 1000 and 2 or 1
    run.each[band] = run.each[band] + 1
    return StoreUtils.EncodeSale(item, math.floor(stack), math.floor(price), expiry, seller), expiry
end

---The scan of a trader that can be taken up again: the one stopped early in this UI load, else the one kept.
---@param guildId integer
---@param now integer
---@return GuildSalesLedgerTrader|nil
local function Resumable(guildId, now)
    local record = stopped and stopped.guildId == guildId and stopped.record or Store.Traders()[guildId]
    if ScanUtils.Valid(record) and record.done == false and (record.pages or 0) > 0 and now - record.at <= RESUME_S then
        return record
    end
    return nil
end

---@param record GuildSalesLedgerTrader
---@return table<string, integer> itemIndex an item's key -> its place in the scan's item list
---@return table<string, integer> sellerIndex
local function IndexOf(record)
    local itemIndex, sellerIndex = {}, {}
    for position, text in ipairs(record.items) do
        local key = StoreUtils.KeyOfItem(text)
        if key then
            itemIndex[key] = position
        end
    end
    for position, name in ipairs(record.sellers) do
        sellerIndex[name] = position
    end
    return itemIndex, sellerIndex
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
Scan.ListIsCurrent = ListIsCurrent

---The deals of a page just read, kept as the scan under way's own until it ends.
---@param deals table[] Deals.JudgePage's
---@param now integer
---@param page integer the page they are on (the first is 1)
local function KeepLive(deals, now, page)
    local live = run.live
    if not live then
        live = { guildId = run.guildId, record = run.record, listings = {}, more = 0 }
        run.live = live
    end
    for _, deal in ipairs(deals) do
        local data = deal.data
        local key = StoreUtils.KeyOfLink(data.itemLink)
        local item = key and run.itemIndex[key] or nil
        if not item then
            -- (No listing the scan kept: nothing of it to show.)
        elseif #live.listings >= LIVE_KEPT then
            live.more = live.more + 1
        else
            live.listings[#live.listings + 1] = { key = key, text = run.record.items[item], stack = tonumber(data.stackCount) or 1, price = tonumber(data.purchasePrice) or 0,
                seller = ScanUtils.SellerText(data.sellerName), expiry = now + math.max(0, math.floor(tonumber(data.timeRemaining) or 0)),
                margin = deal.margin, tier = deal.tier or 0, fast = deal.fast == true, at = now, page = page }
        end
    end
end

---The reader's OnPage: keep the page the results list holds.
---@return string|nil an outcome that ends the scan
---@return boolean|nil notYet the results list has not taken the page in: nothing was read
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
                return nil, true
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
        return nil, true
    end
    StoreUtils.Pack(record.blocks, record.bn, record.bo, records, times)
    record.n = record.n + #records
    record.pages = record.pages + 1
    -- What the scan passes is said as it passes: a deal on this page, the one that leaves the
    -- most first (the user, 2026-12-05: "those should be coming in one at a time"). Judged as a
    -- trader's rows are; the other listings of the item are weighed when the scan has ended.
    -- And kept, for the Market table up over the scan to take in as rows (the user, 2026-12-06:
    -- "every page, ultimately, if it has deals, should be feeding deals into that table").
    local deals = nil
    if type(list) == "table" and (S().dealAlert == true or S().scanMarket ~= false) then
        deals = Deals.JudgePage(list)
        run.deals = (run.deals or 0) + #deals
        KeepLive(deals, now, record.pages)
    end
    if deals and S().dealAlert == true then
        for index = 1, math.min(#deals, LIVE_DEALS_A_PAGE) do
            local deal = deals[index]
            local data = deal.data
            Alert(GSL.Fmt("Deal, page %d: %s%s for %s, %s (%d%%)%s%s", pageNumber + 1, ItemName(data), (tonumber(data.stackCount) or 1) > 1 and (" x" .. QueryUtils.Number(data.stackCount)) or "",
                QueryUtils.Number(data.purchasePrice), GSL.DealsUtils.Signed(deal.margin), GSL.DealsUtils.Return(deal.margin, data.purchasePrice) or 0,
                (deal.tier or 0) > 0 and (", " .. GSL.DealsUtils.TIER_SAYS[deal.tier]) or "", deal.fast and ", fast" or ""))
        end
        if #deals > LIVE_DEALS_A_PAGE then
            Alert(GSL.Fmt("and %d more deal(s) on page %d", #deals - LIVE_DEALS_A_PAGE, pageNumber + 1))
        end
    end
    Tell("page", { guildId = run.guildId, page = record.pages, deals = deals and #deals or 0 })
    run.nextPage = pageNumber + 1
    if record.pages % LOG_EVERY_PAGES == 0 then
        GSL.Log("scan %s: %s, %d item(s), %d seller(s) so far; %s", record.name, ScanUtils.Size(record), #record.items, #record.sellers, GSL.MemText())
    end
    local used = GSL.PoolMb()
    if used and used >= POOL_STOP_MB then
        -- Much of what a hundred pages leave is garbage the collector has not come for: one
        -- collection (50 to 90 ms on the console), then the figure again.
        if not run.collectedAt or record.pages - run.collectedAt >= COLLECT_EVERY_PAGES then
            run.collectedAt = record.pages
            pcall(collectgarbage, "collect")
            local before = used
            used = GSL.PoolMb() or used
            GSL.Log("scan %s: add-on memory at %.1f MB on page %d, %.1f after a collection", record.name, before, record.pages, used)
        end
        if used >= POOL_STOP_MB then
            return GSL.Fmt("stopped: add-on memory is at %d MB", math.floor(used))
        end
    end
    return nil
end

---The reader's OnWaiting: the empty results list says how far the scan is.
local function ShowProgress()
    local results = Results()
    if run and results and type(results.SetEmptyText) == "function" then
        pcall(results.SetEmptyText, results, ScanUtils.ProgressText(ScanUtils.Name(run.record, run.guildId), run.record, Scan.Progress().text))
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
    -- A scan taken up again that read no further page is as old as it was.
    if record.pages > ended.firstPage or record.at == 0 then
        record.at = now
    end
    record.done = complete == true
    -- Stopped early with something read: it can be taken up again (Resumable).
    stopped = (not record.done and record.pages > 0) and { guildId = guildId, record = record } or nil
    local traders = Store.Traders()
    local old = traders[guildId]
    if not ScanUtils.Valid(old) then
        old = nil
    end
    local kept = ScanUtils.Keeps(record, old)
    -- The scan to compare with: the one this scan carries (it was kept while it stood stopped),
    -- else the one kept, or the one that one carries (it stopped early and was not taken up).
    local base = record.base
    if not ScanUtils.Valid(base) then
        base = (old and old ~= record) and (ScanUtils.Valid(old.base) and old.base or old) or nil
    end
    record.base = nil
    local comparison = nil
    if kept and base then
        if record.done then
            -- Whatever goes wrong in comparing, the scan is kept.
            local ok, result = GSL.SafeCall("GoneCompare", Gone.Compare, guildId, base, record)
            comparison = ok and result or nil
        else
            record.base = base
        end
    end
    ScanUtils.Seal(record)
    local droppedNames, dropped = {}, {}
    if kept then
        traders[guildId] = record
        for _, otherId in ipairs(ScanUtils.Overflow(traders, guildId, ScanUtils.MAX_OTHERS, OwnGuilds(), ScanUtils.MAX_SCANS, ScanUtils.MAX_BYTES, ScanUtils.Bytes)) do
            droppedNames[#droppedNames + 1] = ScanUtils.Name(traders[otherId], otherId)
            dropped[#dropped + 1] = { guildId = otherId, record = traders[otherId] }
            traders[otherId] = nil
        end
        AskSave()
        if old == record then
            -- Taken up again, the scan kept grew where it lay: what it was before is not to be had.
            Tell("changed")
        else
            -- One scan took another's place (or came new): what was worked out from the scans is
            -- put right for the items of those that left and came, not read anew.
            Tell("replaced", { guildId = guildId, old = old, dropped = dropped, base = comparison and base or nil })
        end
    end
    -- A scan not kept changed nothing of what is kept: nothing is told.
    local name = ScanUtils.Name(record, guildId)
    local text = GSL.Fmt("%s: %s; %s.", name, outcome, ScanUtils.KeptText(record, old, kept, now))
    if comparison then
        text = text .. " " .. GoneUtils.Sentence(comparison)
    end
    if #droppedNames > 0 then
        local scans, _listings, bytes = Scan.Totals()
        text = text .. GSL.Fmt(" To make room the scan of %s was dropped: %d scan(s) are kept, about %.1f of the %d MB they may take.", table.concat(droppedNames, ", "), scans,
            bytes / (1024 * 1024), ScanUtils.MAX_BYTES / (1024 * 1024))
    end
    GSL.Log("scan %s (%d): %s; %s, %d item(s), %d seller(s), %d skipped, %d s, about %.2f MB, %s%s; %s", name, guildId, outcome, ScanUtils.Size(record), #record.items,
        #record.sellers, ended.skipped, math.floor((GetGameTimeMilliseconds() - turning.startedMs) / 1000), ScanUtils.Bytes(record) / (1024 * 1024),
        kept and "kept" or "not kept", ended.firstPage > 0 and GSL.Fmt(", taken up at page %d", ended.firstPage + 1) or "", GSL.MemText())
    -- What a store is made of, for sizing what the scans keep: where its listings' prices for one lie, and what each part takes.
    local each = ended.each
    GSL.Log("scan %s: prices for one: %d listing(s) under 1,000 gold, %d from 1,000, %d from 10,000, %d from 100,000; items %.2f MB, sellers %.2f MB, listings %.2f MB; %d dropped to make room; scans kept %d, %.2f of %d MB",
        name, each[1], each[2], each[3], each[4], StoreUtils.BytesOf(record.items) / (1024 * 1024), StoreUtils.BytesOf(record.sellers) / (1024 * 1024),
        (StoreUtils.BytesOf(record.blocks) + 32 * #record.blocks) / (1024 * 1024), #droppedNames, (Scan.Totals()), select(3, Scan.Totals()) / (1024 * 1024), ScanUtils.MAX_BYTES / (1024 * 1024))
    -- An alert is gone in seconds: the Status row and /gsl status keep how the last scan ended.
    lastEnd = { text = text, at = now }
    -- Told whoever stopped it: that the listings read are kept is the news.
    if stopped then
        text = text .. GSL.Fmt(" Resume Scan takes it up at page %d for the next %d minutes.", record.pages + 1, RESUME_S / 60)
    end
    Alert("Guild Sales Ledger: " .. text)
    -- After the scan's own word: whoever has something to say of the store just read (its deals).
    Tell("scanned", { guildId = guildId, name = name, kept = kept, done = record.done })
end

local reader = {
    lastPage = "the last page was read",
    plain = true,
    OnPage = TakePage,
    OnWaiting = ShowProgress,
    OnEnd = Finish,
}

-- The reader of a search with filters set: it keeps nothing itself. SearchActions hears each page
-- as the game takes it in, and says at the end what the pages told.
local searchReader = {
    lastPage = "the last page was read",
    plain = true,
    OnPage = function()
        if reading and TraderGuild() ~= reading.guildId then
            return "stopped: another guild's store was opened"
        end
        return nil
    end,
    OnEnd = function(_turning, outcome)
        local ended = reading
        reading = nil
        if ended then
            local text = GSL.Fmt("%s: %s. %s", ended.name ~= "" and ended.name or "The search", outcome, GSL.Search and GSL.Search.Summary() or "")
            lastEnd = { text = text, at = GetTimeStamp() }
            Alert("Guild Sales Ledger: " .. text)
        end
    end,
}

---The Scan Trader button: begin a scan of the search the results list holds; pressed during one, stop it.
local function Toggle()
    -- With the Ledger button on the same face button held, the log is to say which of the two a
    -- press or a hold set off, and when (the user, 2026-12-05: "the triggering was not correct").
    GSL.Log("scan: the Scan Trader button at %d ms (%s)", GetGameTimeMilliseconds(), (run or reading) and "stops it" or "begins")
    if run or reading then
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
    -- A search with filters set is a part of the store. Kept as a scan it would stand for the
    -- whole store, and the next whole scan would call everything else new (and this one would
    -- have called everything else gone). So its pages are read against the scan kept, by
    -- SearchActions, which hears every page whoever turns it.
    local filtered = GSL.Search and GSL.Search.Filtered(guildId) or nil
    if filtered then
        local search = Search()
        if not Scan.Record(guildId) or S().searchScans == false then
            Alert(GSL.Fmt("Guild Sales Ledger: this search has filters set (%s), so it is not the whole store. Clear them and search again to scan %s: %s.",
                filtered, name ~= "" and name or "this trader", Scan.Record(guildId) and "Searches update scans is off, so a search is not read against the scan kept either"
                    or "a search is read against a scan kept of the trader, and none is kept of this one"))
            return
        end
        if not (search and search:HasNextPage()) then
            Alert(GSL.Fmt("Guild Sales Ledger: this search (%s) has no further page: it is read already. %s", filtered, GSL.Search.Summary()))
            return
        end
        reading = { guildId = guildId, name = name }
        if not Deals.TurnPages(searchReader) then
            reading = nil
            Alert("Guild Sales Ledger: no search results to read.")
            return
        end
        GSL.Count("searchesRead")
        GSL.Log("scan: the search at %s (%d) has filters set (%s): its pages are read against the scan kept, no scan is made of them", name, guildId, filtered)
        Alert(GSL.Fmt("Guild Sales Ledger: reading this search (%s) to its last page, against the scan kept of %s. Back stops it.", filtered, name))
        return
    end
    local used = GSL.PoolMb()
    if used and used >= POOL_STOP_MB then
        Alert(GSL.Fmt("Guild Sales Ledger: add-on memory is at %d MB. Close the game and start it again before a scan: a UI reload leaves the memory standing.", math.floor(used)))
        return
    end
    local resumed = Resumable(guildId, GetTimeStamp())
    if resumed then
        local itemIndex, sellerIndex = IndexOf(resumed)
        resumed.by = nil        -- it grows again: what it takes is worked out anew when it ends
        resumed.seams = (resumed.seams or 0) + 1
        resumed.where = Whereabouts() or resumed.where
        run = { guildId = guildId, record = resumed, itemIndex = itemIndex, sellerIndex = sellerIndex, nextPage = resumed.pages, firstPage = resumed.pages, skipped = 0, each = { 0, 0, 0, 0 },
            expected = ScanUtils.Valid(resumed.base) and resumed.base.n or nil }
        GSL.Count("traderScansResumed")
        GSL.Log("scan %s (%d) taken up at page %d, %s read before; %s", ScanUtils.Name(resumed, guildId), guildId, resumed.pages + 1, ScanUtils.Size(resumed), GSL.MemText())
        Alert(GSL.Fmt("Guild Sales Ledger: taking the scan of %s up at page %d (%s read before). Back stops it and keeps what was read.", ScanUtils.Name(resumed, guildId),
            resumed.pages + 1, ScanUtils.Size(resumed)))
    else
        -- How big the store was when it was last read whole: what the progress bar goes by.
        local old = Store.Traders()[guildId]
        local expected = nil
        if ScanUtils.Valid(old) then
            expected = old.done and old.n or (ScanUtils.Valid(old.base) and old.base.n or nil)
        end
        run = { guildId = guildId, record = ScanUtils.NewRecord(name), itemIndex = {}, sellerIndex = {}, nextPage = 0, firstPage = 0, skipped = 0, each = { 0, 0, 0, 0 }, expected = expected }
        run.record.where = Whereabouts()
        GSL.Count("traderScans")
        GSL.Log("scan %s (%d) begun; %s", ScanUtils.Name(run.record, guildId), guildId, GSL.MemText())
        Alert(GSL.Fmt("Guild Sales Ledger: scanning %s from the first page. Back stops it and keeps what was read.", ScanUtils.Name(run.record, guildId)))
    end
    run.startedMs = GetGameTimeMilliseconds()
    if not Deals.TurnPages(reader, run.firstPage) then
        run = nil
        Alert("Guild Sales Ledger: no search results to scan.")
        return
    end
    -- A scan taken up again grows the scan kept where it lies: what was worked out from the scans
    -- no longer holds. A scan from the first page reads into a record of its own, and the one
    -- kept stands until the scan ends: what was worked out stands with it. Before 0.24.0 it was
    -- let go here "before memory is asked for pages", and the Market that goes up a quarter of a
    -- second later built it anew on top of what the collector had not yet come for: 80.7 to
    -- 88.7 MB and "not read" (the user's logs, 2026-12-05).
    if run and Store.Traders()[guildId] == run.record then
        Tell("changed")
    end
    -- A store of one page is read and ended by now: nothing has begun that is still under way.
    if run then
        Tell("begun", { guildId = guildId })
    end
    -- The Market table goes up inside the trader's screen while the pages turn (the Market
    -- during a scan setting): a scan is minutes with nothing to do at the trader's own screen
    -- (the user, 2026-12-05: "while the scan is running, it would be extremely useful to see and
    -- be able to operate the deals in the market listing pages"). A moment later, so the press
    -- that began the scan has run out first.
    -- 0.18.0 showed a scene of its own for this, which on the console ended the visit and had
    -- the UI reloaded; it was switched off in 0.19.1. Since 0.22.0 no scene is shown: the table
    -- is put into the trader's own (TableActions, "inside a guild trader's scene"). A new key,
    -- so the switch-off of the old one does not stand for this.
    if S().scanMarket ~= false and S().wideScreen ~= false and GSL.Table and GSL.Table.OpenAtTrader then
        zo_callLater(GSL.Guard("ScanMarket", function()
            if run and not GSL.Table.IsShowing() then
                local opened, why = GSL.Table.OpenAtTrader(nil, true)
                if not opened then
                    GSL.Log("scan: the Market table did not go up during the scan: %s", tostring(why))
                end
            end
        end), OPEN_MARKET_MS)
    end
end

---Stop the scan, or the reading of a search, under way: what was read is kept, as on Stop Scan at the trader.
function Scan.Stop()
    if run or reading then
        GSL.Log("scan: stopped from the Market table at %d ms", GetGameTimeMilliseconds())
        Deals.StopTurning("stopped")
    end
end

local function CanScan()
    return S().scan == true and (run ~= nil or reading ~= nil or not Deals.IsTurning())
end

---@return string the button's name: what a press does now
local function ButtonName()
    if run then
        return "Stop Scan"
    end
    if reading then
        return "Stop Reading"
    end
    local guildId = TraderGuild()
    if guildId and GSL.Search and GSL.Search.Filtered(guildId) then
        return "Read Search"
    end
    local resumed = guildId and Resumable(guildId, GetTimeStamp())
    if resumed then
        return GSL.Fmt("Resume Scan (page %d)", resumed.pages + 1)
    end
    return "Scan Trader"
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

---The two buttons the add-on has on a trader's rows: Scan Trader and Ledger (an item's card).
---The third face button pressed and the same button held; which is which, and whether the
---Ledger button is there at all, are settings (the user, 2026-12-05: "that should be
---configurable ... what button is used for scanning and what button is used for searching our
---guild trader ledger stuff. Some other add-ons, I think, use Triangle as well"). Read once a UI
---load: the buttons are put on the game's list when the add-on loads.
---@return table { scan: string, ledger: string|nil }
function Scan.TraderKeybinds()
    local swap = S().traderSwap == true
    return {
        scan = swap and "UI_SHORTCUT_QUINARY" or "UI_SHORTCUT_TERTIARY",
        ledger = S().traderLedger ~= false and (swap and "UI_SHORTCUT_TERTIARY" or "UI_SHORTCUT_QUINARY") or nil,
    }
end

-- ---------------------------------------------------------------- when the trader open was last scanned
-- Beside the game's own "GUILD <name>" in the corner of a trader's screen (the user, 2026-12-05:
-- "When I open up a trader, I want to know when the last time I scanned it is. You could display
-- it down in the corner where it says guild and then the guild name"): two labels of the
-- ledger's in the game's footer control, laid out as its own pair is (zo_guildnamefooter_gamepad.xml),
-- to the left of it. The footer is the guild bank's and the kiosk's too: the labels have text
-- only while the trader's scene shows.
local footer = nil      -- { header, value }; false where they could not be made

local function RefreshFooter()
    local host, scene = rawget(_G, "ZO_Gamepad_GuildNameFooter"), rawget(_G, "TRADING_HOUSE_GAMEPAD_SCENE")
    if not (host and scene) then
        return
    end
    if footer == nil then
        footer = false
        local gameLabel = host:GetNamedChild("GuildNameLabel")
        local manager = rawget(_G, "WINDOW_MANAGER")
        if gameLabel and manager then
            local value = manager:CreateControl(GSL.name .. "LastScanned", host, CT_LABEL)
            value:SetFont("ZoFontGamepad42")
            value:SetAnchor(BOTTOMRIGHT, gameLabel, BOTTOMLEFT, -40, 4)
            local header = manager:CreateControl(GSL.name .. "LastScannedLabel", host, CT_LABEL)
            header:SetFont("ZoFontGamepad27")
            header:SetColor(ZO_NORMAL_TEXT:UnpackRGB())
            header:SetAnchor(BOTTOMRIGHT, value, BOTTOMLEFT, -10, -4)
            footer = { header = header, value = value }
        end
        GSL.Log("scan: the trader's footer: the labels for when it was last scanned %s", footer and "made" or "not made")
    end
    if not footer then
        return
    end
    local guildId = scene:IsShowing() and TraderGuild() or nil
    if not guildId then
        footer.header:SetText("")
        footer.value:SetText("")
        return
    end
    local record = Scan.Record(guildId)
    footer.header:SetText("LAST SCANNED")
    -- (A scan that stopped before the store's last page says so: the rest of the store is not in it.)
    footer.value:SetText(run and run.guildId == guildId and "now"
        or (record and record.at) and (QueryUtils.Ago(math.max(0, GetTimeStamp() - record.at)) .. (record.done and "" or ", stopped early")) or "never")
end

---@return string|nil what the trader's footer says of its last scan, for a look at it (tests)
function Scan.FooterText()
    return footer and footer.value:GetText() ~= "" and (footer.header:GetText() .. " " .. footer.value:GetText()) or nil
end

local function InitializeFooter()
    local tradingHouse, scene = rawget(_G, "TRADING_HOUSE_GAMEPAD"), rawget(_G, "TRADING_HOUSE_GAMEPAD_SCENE")
    if not (type(tradingHouse) == "table" and type(tradingHouse.RefreshGuildNameFooter) == "function" and scene) then
        return
    end
    local refresh = GSL.Guard("ScanFooter", RefreshFooter)
    -- The game sets the guild's name as its scene begins to show and when the guild is changed.
    SecurePostHook(tradingHouse, "RefreshGuildNameFooter", refresh)
    scene:RegisterCallback("StateChange", function(_oldState, newState)
        if newState == SCENE_HIDDEN then
            refresh()
        end
    end)
    Scan.Listen(function(event)
        if event == "scanned" or event == "begun" or event == "changed" then
            refresh()
        end
    end)
end

---Put the button on the results list, once the store and the deals are set up.
---@return boolean added
function Scan.Initialize()
    DropOutdated()
    GSL.SafeCall("ScanFooterInitialize", InitializeFooter)
    local added, skipped = Deals.AddButtons({
        { name = function()
              local ok, name = pcall(ButtonName)
              return ok and name or "Scan Trader"
          end, keybind = Scan.TraderKeybinds().scan, alignment = KEYBIND_STRIP_ALIGN_LEFT, visible = CanScan, callback = GSL.Guard("ScanToggle", Toggle) },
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

---The player bought a listing at the trader that is open: it is for sale no longer, so it leaves
---the scan kept of that trader, and with it the deals, the listings and the market. It is not
---made a sale in the ledger: what is bought as a deal went for less than the thing goes for, and
---the averages deals are judged by would sink with every one bought.
---It is kept with the listings that went (GoneActions), as the one whose cause is known.
---@param itemData table the listing as the results list held it
function Scan.Bought(itemData)
    local guildId, guildName = TraderGuild()
    local record = guildId and Scan.Record(guildId) or nil
    local key = StoreUtils.KeyOfLink(itemData.itemLink)
    local stack, price = tonumber(itemData.stackCount), tonumber(itemData.purchasePrice)
    local sellerName = ScanUtils.SellerText(itemData.sellerName) or ""
    ---@param scan GuildSalesLedgerTrader
    ---@return table|nil taken the listing as the scan held it; nil where it did not
    local function TakeOut(scan)
        local item = key and GSL.MarketUtils.ItemPosition(scan.items, key) or nil
        if not (item and stack and price) then
            return nil
        end
        local seller = GSL.MarketUtils.SellerPosition(scan.sellers, sellerName)
        if not ScanUtils.Remove(scan, item, math.floor(stack), math.floor(price), seller) then
            return nil
        end
        return { guildId = guildId, item = item, key = key, stack = math.floor(stack), price = math.floor(price), seller = seller }
    end
    local outcome = "no scan is kept of this trader"
    if record then
        outcome = "it is not in the scan"
        local taken = TakeOut(record)
        if taken then
            outcome = GSL.Fmt("taken out of the scan, %s left", ScanUtils.Size(record))
            -- One listing less: what was worked out from the scans drops that one row, and is not read again.
            Tell("bought", taken)
        end
        -- Out of the scan it is to be compared with as well: there it would count as gone a second time.
        if ScanUtils.Valid(record.base) then
            TakeOut(record.base)
        end
    end
    if guildId and key and stack and price and stack >= 1 and not itemData.isGuildSpecificItem then
        Gone.Bought(guildId, guildName, key, math.floor(stack), math.floor(price), tonumber(itemData.timeRemaining))
    end
    AskSave()
    GSL.Count("bought")
    GSL.Log("bought x%s %s for %s at %s: %s", tostring(itemData.stackCount), ItemName(itemData), tostring(itemData.purchasePrice), tostring(guildId), outcome)
end

---A search found a listing of the scan kept of a trader gone (SearchActions): it leaves the scan,
---and the scan that one is to be compared with, as a listing bought does, and is kept with the
---listings that went (GoneActions).
---@param guildId integer
---@param listing table { item, stack, price, expiry, seller } as the scan holds it
---@param cheaperStayed boolean a cheaper listing of the item is among the results
---@param reposted boolean its seller has the item among the results in a listing that is new
---@return boolean taken out
function Scan.Went(guildId, listing, cheaperStayed, reposted)
    local record = Scan.Record(guildId)
    local key = record and StoreUtils.KeyOfItem(record.items[listing.item])
    if not key or not ScanUtils.Remove(record, listing.item, listing.stack, listing.price, listing.seller) then
        return false
    end
    Tell("went", { guildId = guildId, item = listing.item, key = key, stack = listing.stack, price = listing.price, seller = listing.seller })
    local base = record.base
    if ScanUtils.Valid(base) then
        local item = GSL.MarketUtils.ItemPosition(base.items, key)
        if item then
            ScanUtils.Remove(base, item, listing.stack, listing.price, GSL.MarketUtils.SellerPosition(base.sellers, record.sellers[listing.seller] or ""))
        end
    end
    local now = GetTimeStamp()
    Gone.Went(guildId, record.name, key, listing.stack, listing.price, listing.expiry - now, now - (record.at or now), cheaperStayed, reposted)
    GSL.Count("goneBySearch")
    AskSave()
    return true
end

-- Sightings this close together are of one visit's pages: the lowest price of them stands.
local FOUND_FRESH_S = 60

---A search showed a listing of an item at a trader: when, and the lowest price for one it showed
---of the item then. So the Market can say when an item's cheapest listing was last seen where
---that was after the trader's scan (the user, 2026-12-06: "Seen should reflect the lowest price
---... Whenever the lowest price was seen"; found in review: a listing a search found two days
---after the scan read as seen two days ago, and the Seen filter left it out). Kept with the
---scan and gone with it: the next scan of the trader is a new record.
---@param record GuildSalesLedgerTrader
---@param key string the item's key
---@param each number the listing's price for one
---@param at integer when (seconds since 1970)
function Scan.Found(record, key, each, at)
    local foundAt, foundLo = record.foundAt, record.foundLo
    if not foundAt or not foundLo then
        foundAt, foundLo = {}, {}
        record.foundAt, record.foundLo = foundAt, foundLo
    end
    local was = foundAt[key]
    if not was or at - was > FOUND_FRESH_S or each <= (foundLo[key] or each) then
        foundAt[key], foundLo[key] = at, each
    end
end

---A search returned listings the scan kept of a trader does not hold (SearchActions): they are
---added to it, the scan staying as old as it is.
---@param guildId integer
---@param rows table[] { key, quality, name, stack, price, sellerName, expiry }
---@param itemIndex table<string, integer> the scan's items by key; an item new to the scan is added to it
---@param sellerIndex table<string, integer> the same for its sellers
---@return integer added
function Scan.Add(guildId, rows, itemIndex, sellerIndex)
    local record = Scan.Record(guildId)
    if not record or #rows == 0 then
        return 0
    end
    local records, times = {}, {}
    local now, me = GetTimeStamp(), GetDisplayName()
    for _, row in ipairs(rows) do
        if row.sellerName ~= me then
            Scan.Found(record, row.key, row.price / math.max(1, row.stack), now)
        end
        local item = itemIndex[row.key]
        if not item then
            item = #record.items + 1
            record.items[item] = StoreUtils.ItemText(row.key, row.quality, row.name)
            itemIndex[row.key] = item
        end
        local seller = 0
        if row.sellerName then
            seller = sellerIndex[row.sellerName]
            if not seller then
                seller = #record.sellers + 1
                record.sellers[seller] = row.sellerName
                sellerIndex[row.sellerName] = seller
            end
        end
        records[#records + 1], times[#times + 1] = StoreUtils.EncodeSale(item, row.stack, row.price, row.expiry, seller), row.expiry
        Tell("added", { guildId = guildId, item = item, stack = row.stack, price = row.price, own = row.sellerName ~= nil and row.sellerName == GetDisplayName() })
    end
    StoreUtils.Pack(record.blocks, record.bn, record.bo, records, times)
    record.n = record.n + #records
    ScanUtils.Seal(record)
    GSL.Count("addedBySearch", #records)
    AskSave()
    return #records
end

---@return table|nil how far the scan under way is: { name, read, expected (listings the store held when last read whole; nil: never), fraction (nil with no expected), secondsLeft, text (ScanUtils.EstimateText) }
function Scan.Progress()
    if not run then
        return nil
    end
    local record = run.record
    local fraction, secondsLeft = ScanUtils.Estimate(record.n, run.expected, record.pages - run.firstPage, GetGameTimeMilliseconds() - (run.startedMs or GetGameTimeMilliseconds()))
    return { name = ScanUtils.Name(record, run.guildId), read = record.n, expected = run.expected, fraction = fraction, secondsLeft = secondsLeft,
        text = ScanUtils.EstimateText(run.expected, fraction, secondsLeft) }
end

---@return string|nil what a scan under way has read so far ("Kiosk Kings: 1,200 listing(s) on 12 page(s)"); nil where none runs
function Scan.RunText()
    if not run then
        return nil
    end
    local estimate = Scan.Progress().text
    return GSL.Fmt("%s: %s%s", ScanUtils.Name(run.record, run.guildId), ScanUtils.Size(run.record), estimate ~= "" and (", " .. estimate) or "")
end

---The deals the scan under way has passed so far, each as its page was judged (Deals.JudgePage):
---the Market table up over the scan shows them among its rows before the scan has ended and
---its listings are any scan's.
---@return table|nil { guildId, record (the scan's own, for its name and place), listings: { key, text (the item as the scan keeps it), stack, price, seller: string|nil, expiry, margin, tier, fast, at, page }[], more (deals past the number kept) }; nil where no scan runs or it has passed none
function Scan.Live()
    return run and run.live or nil
end

---@return boolean a scan is under way
function Scan.IsScanning()
    return run ~= nil
end

---@param guildId integer
---@return integer|nil page the page (the first is 1) a scan of that trader would be taken up at; nil: it would begin at the first
function Scan.ResumePage(guildId)
    local record = Resumable(guildId, GetTimeStamp())
    return record and record.pages + 1 or nil
end

---Let go of the scan stopped early in this UI load: the next scan of its trader begins at the first page,
---unless the scan kept for it stopped early too.
function Scan.DropResume()
    stopped = nil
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

---The scans kept as the scans' table shows them, the newest first.
---@param now integer
---@return table[] { guildId, name, record, own: a guild of the player's, resumePage: integer|nil, bytes }
function Scan.Rows(now)
    local own, traders, rows = OwnGuilds(), Store.Traders(), {}
    for _, guildId in ipairs(Scan.GuildIds()) do
        local record = traders[guildId]
        rows[#rows + 1] = {
            guildId = guildId,
            name = ScanUtils.Name(record, guildId) .. (own[guildId] and " (yours)" or ""),
            record = record,
            where = record.where,
            own = own[guildId] == true,
            -- Only where the scan kept is the one a press would take up (not one in hand beside it).
            resumePage = Resumable(guildId, now) == record and record.pages + 1 or nil,
            bytes = ScanUtils.Bytes(record),
            compared = Gone.LastComparison(guildId),
        }
    end
    return rows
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
    local lines = {}
    if scans == 0 then
        lines[1] = "None kept. At a guild trader: Search with nothing set, then Scan Trader."
    else
        lines[1] = string.format("%d kept, %s listing(s), about %.1f of the %d MB of add-on memory they may take (the oldest goes first).", scans, QueryUtils.Number(listings),
            bytes / (1024 * 1024), ScanUtils.MAX_BYTES / (1024 * 1024))
    end
    if lastEnd then
        lines[#lines + 1] = string.format("Last scan, %s: %s", QueryUtils.Ago(now - lastEnd.at), lastEnd.text)
    end
    -- The newest few; the scans' table (Scans > Open) has every one.
    local ids = Scan.GuildIds()
    for index = 1, math.min(#ids, STATUS_SCANS) do
        local record = Store.Traders()[ids[index]]
        lines[#lines + 1] = string.format("%s: %s.", ScanUtils.Name(record, ids[index]), ScanUtils.Summary(record, now))
    end
    if #ids > STATUS_SCANS then
        lines[#lines + 1] = string.format("And %d older: Scans > Open lists every one.", #ids - STATUS_SCANS)
    end
    lines[#lines + 1] = Gone.StatusLine()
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
        stopped = nil
        Tell("changed")
        GSL.Log("trader scans forgotten on request")
        return "Guild Sales Ledger: every trader scan forgotten."
    end
    forgetArmedAt = now
    return string.format("Guild Sales Ledger: press Forget again within %d seconds to drop every trader scan.", FORGET_CONFIRM_S)
end

---Be told when the scans change (see `listeners`).
---@param listener fun(event: string, data: table|nil)
function Scan.Listen(listener)
    listeners[#listeners + 1] = listener
end

---@return string
function Scan.StateText()
    return state
end

GSL.Scan = Scan
