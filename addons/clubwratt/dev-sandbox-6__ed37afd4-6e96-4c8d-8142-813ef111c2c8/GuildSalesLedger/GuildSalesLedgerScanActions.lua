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
Scan.POOL_STOP_MB = POOL_STOP_MB     -- the daily pass begins no slice within its cost of it (DailyActions)
local COLLECT_EVERY_PAGES = 10  -- at that mark a collection is run before the scan stops, this often at most
local LOG_EVERY_PAGES = 25
-- The deals a scan under way has passed are kept until it ends, for the Market table up over it
-- (Scan.Live). A store of a few thousand listings holds tens of deals; past this many the rest
-- wait for the scan's end, when the Market is read from the scan kept.
local LIVE_KEPT = 300
local OPEN_MARKET_MS = 250      -- after a scan begins, the market's table goes up over the trader
local FORGET_CONFIRM_S = 10
local RESUME_S = 30 * 60        -- a scan stopped early is taken up again for this long; after it, a scan begins at the first page
local STATUS_SCANS = 5          -- scans the Status row names; the scans' table has every one
local STATUS_BUSIEST = 5        -- and the busiest traders it ranks (gsl-demand part 3)

local state = "not set up yet"
local run = nil                 -- the scan under way: { guildId, record, itemIndex, sellerIndex, nextPage, firstPage, skipped, each, collectedAt, expected, startedMs }
local reading = nil             -- a search with filters set being read to its last page (SearchActions keeps what it says): { guildId, name }
local stopped = nil             -- the scan of this UI load that stopped early: { guildId, record }
-- (The key checks stood here from 0.36.5 through 0.37.3 (the owner, 2026-12-07: "wouldnt want to have
-- to wipe all data again"; the key audit's console checks 2 and 3): while a scan read its pages, two
-- listings whose links gave one key under two names, and a link with field 13, 14 or 15 other than
-- 0, were each logged and counted on the scan's end line. His log answered both checks (179 lines
-- by 0.37.2), so they went in the lean pass, 2026-12-07, with the names a scan held for them. The
-- owner, 2026-12-06: "We're definitely, at the end of this, going to need to make a pass to remove
-- migration code and also remove superfluous console logs that we have.")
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
-- fn("converted", { guildId, old, new, remap }) when the conversion wrote a scan in the packed form
-- (remap: the old item list's positions -> places of the one item list; the listings, their order
-- and their sellers' places are the same).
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
---@return integer|nil item its item's place in the scan's item list
local function Encode(itemData, now)
    if itemData.isGuildSpecificItem then
        return nil, nil
    end
    -- The link's own key, read off its text: a store has thousands of items, and asking the game
    -- which of them are set pieces would cost memory it does not give back. MarketActions finds a
    -- piece's listings in a scan by name when one is asked about.
    local key, itemId = StoreUtils.KeyOfLink(itemData.itemLink)
    local stack, price = tonumber(itemData.stackCount), tonumber(itemData.purchasePrice)
    if not key or not stack or not price or stack < 1 or price < 0 then
        return nil, nil
    end
    local record = run.record
    -- The packed form (the storage rework): the item is named by its place in the one item list,
    -- a new one added there as the scan meets it; the seller by its place among the scan's own,
    -- a new one packed into its text when the page is (FlushSellers).
    local item = run.itemIndex[key]
    if not item then
        item = Store.Place(StoreUtils.ItemText(key, itemData.displayQuality, ItemName(itemData)), itemId)
        run.itemIndex[key] = item
        record.ni = (record.ni or 0) + 1
    end
    local seller = 0
    local sellerName = ScanUtils.SellerText(itemData.sellerName)
    if sellerName then
        seller = run.sellerIndex[sellerName]
        if not seller then
            seller = (record.ns or 0) + 1
            record.ns = seller
            run.sellerIndex[sellerName] = seller
            run.newSellers[#run.newSellers + 1] = ScanUtils.PackName(sellerName)
        end
    end
    local expiry = now + math.max(0, math.floor(tonumber(itemData.timeRemaining) or 0))
    local listing, ending, said = StoreUtils.EncodeListing(item, math.floor(stack), math.floor(price), expiry, seller, record.t0)
    if said then
        -- A value past its field's limit is kept at the limit, or the listing refused: said once a scan, counted.
        run.said = (run.said or 0) + 1
        run.saidField = run.saidField or said
    end
    return listing, ending, item
end

---The sellers a page met for the first time go into the scan's packed text, so the record is
---whole after every page (a scan stopped, a UI reload).
local function FlushSellers()
    if #run.newSellers > 0 then
        ScanUtils.AppendSellers(run.record.sellers, run.newSellers)
        run.newSellers = {}
    end
end

---The scan of a trader that can be taken up again: the one stopped early in this UI load, else the one kept.
---@param guildId integer
---@param now integer
---@return GuildSalesLedgerTrader|nil
local function Resumable(guildId, now)
    local record = stopped and stopped.guildId == guildId and stopped.record or Store.Traders()[guildId]
    -- Only a scan in the packed form is taken up again: one stopped early in today's form (before
    -- the update) is not written into, and a scan of that store begins at the first page.
    if ScanUtils.Valid(record) and ScanUtils.IsPacked(record) and record.done == false and (record.pages or 0) > 0 and now - record.at <= RESUME_S then
        return record
    end
    return nil
end

---@param record GuildSalesLedgerTrader
---@return table<string, integer> itemIndex an item's key -> its place in the scan's item list
---@return table<string, integer> sellerIndex
local function IndexOf(record)
    local itemIndex, sellerIndex = {}, {}
    ScanUtils.EachItem(record, function(position, text)
        local key = StoreUtils.KeyOfItem(text)
        if key then
            itemIndex[key] = position
        end
    end)
    ScanUtils.EachSeller(record, function(position, name)
        sellerIndex[name] = position
    end)
    return itemIndex, sellerIndex
end
Scan.IndexOf = IndexOf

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
            live.listings[#live.listings + 1] = { key = key, text = ScanUtils.ItemsOf(run.record)[item], stack = tonumber(data.stackCount) or 1, price = tonumber(data.purchasePrice) or 0,
                seller = ScanUtils.SellerText(data.sellerName), expiry = now + math.max(0, math.floor(tonumber(data.timeRemaining) or 0)),
                margin = deal.margin, tier = deal.tier or 0, fast = deal.fast == true, at = now, page = page }
        end
    end
end

-- Where each megabyte of one scan goes, for the log (0.31.2; the user, 2026-12-06: "after a scan,
-- as I mentioned before, the memory usage is definitely going way, way up. Something is
-- definitely not being released. It goes up by about, I don't know, maybe 10 or 15 MB. Even when
-- I exit the trader, it's not going back down again"). His logs of 0.31.0 had +2.0 to +2.3 MB
-- over the pages of two scans in four and nothing to say whether a page's own work made it or
-- what ran between two pages. So the add-on pool is read four times a page (it is the game's
-- figure: no item is asked about) and summed by part in run.mem: { pages, judged, read (a page
-- taken apart and packed), judge (its would-be deals judged and kept), tell (the listeners told,
-- the table's rows among them), between (from one page's end to the next one's beginning), most
-- and mostPage (the largest single rise between two pages), last, heap (the Lua heap as the scan
-- began) }. Written with the line every LOG_EVERY_PAGES pages and at the scan's end. With the
-- collector's pacing (QueryActions' Query.PaceCollector; the user, 2026-12-06: "I think our main
-- priority is going to be the memory usage") run.mem.paced holds the paced figures of the scan's
-- pages, read after every page (the 25-page line's are up to the page before it), and both lines
-- end with them (Query.PacedText).
---@param name string the scan's
---@param mem table|nil run.mem
local function MemLog(name, mem)
    if not mem then
        return
    end
    GSL.Log("scan %s: its memory by part: reading %d page(s) %+.2f MB, judging %d listing(s) %+.2f MB, telling the table %+.2f MB, between pages %+.2f MB (the largest rise %+.2f MB before page %d); the Lua heap %+.1f MB; %s",
        name, mem.pages, mem.read, mem.judged, mem.judge, mem.tell, mem.between, mem.most, mem.mostPage, GSL.HeapMb() - mem.heap, GSL.Query.PacedText(mem.paced))
end

local SETTLED_LATER_MS = 60000
-- The paced figures of a scan that has ended, by its name, until its settled line takes them (Scan.Settle).
local pacedOf = {}

---A scan has ended and what follows it has run: what two collections give back, for the log, and
---the pool a minute on (0.31.2; the same words of the user's). At most one pair of collections
---after one scan: where the index is held, the pair is the one its putting right ends with
---(QueryActions' Tidy, `pair`: FinderActions hands its figures over) and none runs here; where
---no index is held nothing is put right, and the pair runs here. Then the count of what the
---add-on holds (Finder.LogHeld).
---@param name string the scan's
---@param poolBegun number|nil the add-on pool as the scan began
---@param pair table|nil { pool, heap, poolAfter, heapAfter, ms }: two collections just run, and the figures around them
function Scan.Settle(name, poolBegun, pair)
    local pool, heap = pair and pair.pool or (GSL.PoolMb()), pair and pair.heap or GSL.HeapMb()
    if not (pool and poolBegun) then
        pacedOf[name] = nil     -- (its figures go with the line they were kept for: the review of the collector's pacing, F6)
        return
    end
    local after, heapAfter, ms = pair and pair.poolAfter, pair and pair.heapAfter, pair and pair.ms
    if not pair then
        local startedMs = GetGameTimeMilliseconds()
        -- Twice: the console's collector leaves much standing after one (Finder.NoRoom). Through
        -- the queue's Query.Collect, so the collector's pacing counts them.
        GSL.Query.Collect(2)
        GSL.Count("collections", 2)
        after, heapAfter, ms = GSL.PoolMb() or pool, GSL.HeapMb(), GetGameTimeMilliseconds() - startedMs
    end
    -- (The clause "since the scan began at" and what it measures stay as they were: the owner's logs are compared by it.
    -- The paced figures after it are its pages': read after each page, up to the last; the putting right after the scan has its own closing line. The review of the collector's pacing, F4.)
    local paced = pacedOf[name]
    pacedOf[name] = nil
    GSL.Log("scan %s: settled: add-on pool %.2f MB, Lua heap %.1f MB; %.2f and %.1f after two collections of %d ms together; %+.2f MB since the scan began at %.2f%s",
        name, pool, heap, after, heapAfter, ms, after - poolBegun, poolBegun, paced and ("; over its pages: " .. GSL.Query.PacedText(paced)) or "")
    if GSL.Finder and GSL.Finder.LogHeld then
        -- (Guarded, as beside the table's leaving: a throw in the count must not lose the line a minute on, asked for below.)
        GSL.SafeCall("ScanHeld", GSL.Finder.LogHeld)
    end
    zo_callLater(GSL.Guard("ScanSettled", function()
        GSL.Log("scan %s: a minute on: add-on pool %.2f MB, Lua heap %.1f MB, no collection between", name, GSL.PoolMb() or 0, GSL.HeapMb())
    end), SETTLED_LATER_MS)
end

---The reader's OnPage: keep the page the results list holds.
---@return string|nil an outcome that ends the scan
---@return boolean|nil notYet the results list has not taken the page in: nothing was read
local function TakePage()
    local results, search = Results(), Search()
    -- The add-on pool as the page is taken up, and below after each part of it (run.mem, MemLog).
    local mem, pool0, judgedBefore = run.mem, (GSL.PoolMb()), run.judged or 0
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
    -- The rows that may be deals, by the index's bound: only they are judged in full below
    -- (Finder.PageBound: judging a listing asks the game about its item, at a cost in add-on
    -- memory that is not given back). No bound yet (the guilds' totals not read): every row.
    -- (On with the Market during a scan alone, gsl-quiet: the setting Deals after a scan
    -- went with its alerts; a saved one is never read. Market during a scan is itself fixed on:
    -- GSL.Fixed.scanMarket, the lean pass, 2026-12-07.)
    local judging = GSL.Fixed.scanMarket
    if judging and run.bound == nil and GSL.Finder and GSL.Finder.PageBound then
        run.bound = GSL.Finder.PageBound(record)
    end
    local bound = judging and run.bound or nil
    local picked = bound and {} or nil
    for slot = 1, onPage do
        local itemData = type(list) == "table" and list[slot] or nil
        if itemData then
            if held == 0 and not ListIsCurrent(itemData) then
                return nil, true
            end
            held = held + 1
            local listing, expiry, item = Encode(itemData, now)
            if listing then
                records[#records + 1], times[#times + 1] = listing, expiry
                if picked and bound(item, tonumber(itemData.stackCount) or 1, tonumber(itemData.purchasePrice) or 0) then
                    picked[itemData] = true
                    run.judged = (run.judged or 0) + 1
                elseif picked then
                    run.passed = (run.passed or 0) + 1
                end
            else
                run.skipped = run.skipped + 1
            end
        end
    end
    if onPage > 0 and held == 0 then
        return nil, true
    end
    StoreUtils.Pack(record.blocks, record.bn, record.bo, records, times)
    FlushSellers()
    record.n = record.n + #records
    record.pages = record.pages + 1
    local pool1 = GSL.PoolMb()
    -- A deal on this page, judged as a trader's rows are, is kept for the Market table up over the
    -- scan to take in as rows (the user, 2026-12-06: "every page, ultimately, if it has deals,
    -- should be feeding deals into that table"). Through 0.35.2 each was also said as it passed,
    -- two alerts a page (the user, 2026-12-05: "those should be coming in one at a time"); the
    -- owner, 2026-12-06 about 23:20, superseded that: "as we're scanning and I get notifications
    -- about deals in the corner of my screen, I don't think those should show at all ... I have it
    -- sorted by [Seen], so if it's a new candidate and it's a deal, it'll show up there whenever
    -- it's ready. We can probably get rid of those alerts at the top of the screen." (gsl-quiet)
    local deals = nil
    if type(list) == "table" and judging then
        deals = Deals.JudgePage(list, picked)
        run.deals = (run.deals or 0) + #deals
        KeepLive(deals, now, record.pages)
    end
    local pool2 = GSL.PoolMb()
    Tell("page", { guildId = run.guildId, page = record.pages, deals = deals and #deals or 0 })
    local pool3 = GSL.PoolMb()
    if mem and pool0 and pool1 and pool2 and pool3 then
        mem.pages, mem.judged = mem.pages + 1, mem.judged + (picked and (run.judged or 0) - judgedBefore or (judging and #records or 0))
        mem.read, mem.judge, mem.tell = mem.read + (pool1 - pool0), mem.judge + (pool2 - pool1), mem.tell + (pool3 - pool2)
        if mem.last then
            local between = pool0 - mem.last
            mem.between = mem.between + between
            if between > mem.most then
                mem.most, mem.mostPage = between, record.pages
            end
        end
        mem.last = pool3
    end
    run.nextPage = pageNumber + 1
    if record.pages % LOG_EVERY_PAGES == 0 then
        GSL.Log("scan %s: %s, %d item(s), %d seller(s) so far; %s", record.name, ScanUtils.Size(record), ScanUtils.ItemCount(record), ScanUtils.SellerCount(record), GSL.MemText())
        MemLog(record.name, mem)
    end
    local used = GSL.PoolMb()
    if used and used >= POOL_STOP_MB then
        -- Much of what a hundred pages leave is garbage the collector has not come for: one
        -- collection (50 to 90 ms on the console), then the figure again.
        if not run.collectedAt or record.pages - run.collectedAt >= COLLECT_EVERY_PAGES then
            run.collectedAt = record.pages
            GSL.Query.Collect(1)     -- (through the queue's, so the collector's pacing counts it)
            local before = used
            used = GSL.PoolMb() or used
            GSL.Log("scan %s: add-on memory at %.1f MB on page %d, %.1f after a collection", record.name, before, record.pages, used)
        end
        if used >= POOL_STOP_MB then
            return GSL.Fmt("stopped: add-on memory is at %d MB", math.floor(used))
        end
    end
    -- The page's work done (and outside the loop over its listings): the collector's pacing, one
    -- state with the queue's jobs (QueryActions' Query.PaceCollector; the user, 2026-12-06: "I
    -- think our main priority is going to be the memory usage").
    if mem and mem.paced then
        GSL.Query.PaceCollector(mem.paced)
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
    if ended.mem and ended.mem.paced then
        -- No longer under way for the collector's pacing: the next work begun with nothing else
        -- under way takes the heap as it begins (the review of the collector's pacing, F2). Every
        -- end comes here (DealsActions' EndTurning), first, before anything that could throw.
        ended.mem.paced.ended = true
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
        -- (This trader's scan is kept: what was noted of an earlier one dropped for room is done with.)
        Store.SetScanDropped(guildId, nil)
        -- Where its trader stands this trader week, as Smart Trader answers it, noted beside the scans
        -- where it differs from the last noted (Place.NoteStand; the user, 2026-12-06 about 22:00).
        GSL.SafeCall("NoteStand", GSL.Place.NoteStand, guildId, record.name, now)
        for _, otherId in ipairs(ScanUtils.Overflow(traders, guildId, OwnGuilds(), ScanUtils.MAX_BYTES, ScanUtils.Bytes)) do
            droppedNames[#droppedNames + 1] = ScanUtils.Name(traders[otherId], otherId)
            dropped[#dropped + 1] = { guildId = otherId, record = traders[otherId] }
            -- When it was scanned stays known (the trader's footer: never `never` for a trader that was scanned).
            Store.SetScanDropped(otherId, traders[otherId].at)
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
        -- (gsl-demand part 3, 2026-12-07: and the trader's traffic after it, Gone.ComparedWords; through 0.37.2 GoneUtils.Sentence(comparison) alone.)
        text = text .. " " .. Gone.ComparedWords(guildId, comparison)
    end
    if #droppedNames > 0 then
        local scans, _listings, bytes = Scan.Totals()
        text = text .. GSL.Fmt(" To make room the scan of %s was dropped: %d scan(s) are kept, about %.1f of the %d MB they may take.", table.concat(droppedNames, ", "), scans,
            bytes / (1024 * 1024), ScanUtils.MAX_BYTES / (1024 * 1024))
    end
    GSL.Log("scan %s (%d): %s; %s, %d item(s), %d seller(s), %d skipped, %d s, about %.2f MB, %s%s; %s", name, guildId, outcome,
        ScanUtils.Size(record), ScanUtils.ItemCount(record), ScanUtils.SellerCount(record), ended.skipped, math.floor((GetGameTimeMilliseconds() - turning.startedMs) / 1000),
        ScanUtils.Bytes(record) / (1024 * 1024), kept and "kept" or "not kept", ended.firstPage > 0 and GSL.Fmt(", taken up at page %d", ended.firstPage + 1) or "", GSL.MemText())
    -- What each part of the scan takes, and what the scan asked the game: the listings judged in full for deals, of those picked
    -- over by the index's bound; none picked over: every listing was judged. (Through 0.37.3 the line began with where the
    -- store's prices for one lie, `prices for one: N listing(s) under 1,000 gold, ...`, counted a listing: gone in the lean
    -- pass, 2026-12-07. The rest stays: the memory figures are read beside the crash under study.)
    GSL.Log("scan %s: items %.2f MB, sellers %.2f MB, listings %.2f MB; %d dropped to make room; scans kept %d, %.2f of %d MB; %d of %d listing(s) picked over were judged in full for deals; the add-on pool was at %s MB when it began",
        name, (ScanUtils.IsPacked(record) and 0 or StoreUtils.BytesOf(record.items)) / (1024 * 1024), StoreUtils.BytesOf(record.sellers) / (1024 * 1024),
        (StoreUtils.BytesOf(record.blocks) + 32 * #record.blocks) / (1024 * 1024), #droppedNames, (Scan.Totals()), select(3, Scan.Totals()) / (1024 * 1024), ScanUtils.MAX_BYTES / (1024 * 1024),
        ended.judged or 0, (ended.judged or 0) + (ended.passed or 0), ended.poolBegun and string.format("%.2f", ended.poolBegun) or "?")
    MemLog(name, ended.mem)
    if (ended.said or 0) > 0 then
        GSL.Log("scan %s: %d listing(s) had a value past what the packed form holds (the first: its %s): kept at the limit, or left out where the item could not be named", name, ended.said, tostring(ended.saidField))
    end
    pacedOf[name] = ended.mem and ended.mem.paced     -- (for its settled line: Scan.Settle)
    -- An alert is gone in seconds: the Status row and /gsl status keep how the last scan ended.
    lastEnd = { text = text, at = now }
    -- Told whoever stopped it: that the listings read are kept is the news.
    if stopped then
        text = text .. GSL.Fmt(" Resume Scan takes it up at page %d for the next %d minutes.", record.pages + 1, RESUME_S / 60)
    end
    Alert("Guild Sales Ledger: " .. text)
    -- After the scan's own word: whoever has something to say of the store just read (its deals).
    local scanned = { guildId = guildId, name = name, kept = kept, done = record.done, poolBegun = ended.poolBegun }
    Tell("scanned", scanned)
    -- (Whoever puts something right for this scan first says so, `settles`, and calls Scan.Settle when that has ended: FinderActions.)
    if not scanned.settles then
        Scan.Settle(name, ended.poolBegun)
    end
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
        if not Scan.Record(guildId) or not GSL.Fixed.searchScans then
            Alert(GSL.Fmt("Guild Sales Ledger: this search has filters set (%s), so it is not the whole store. Clear them and search again to scan %s: %s.",
                filtered, name ~= "" and name or "this trader", Scan.Record(guildId) and "and a search is not read against the scan kept either"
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
        run = { guildId = guildId, record = resumed, itemIndex = itemIndex, sellerIndex = sellerIndex, newSellers = {}, nextPage = resumed.pages, firstPage = resumed.pages, skipped = 0,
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
        run = { guildId = guildId, record = ScanUtils.NewRecord(name, GetTimeStamp()), itemIndex = {}, sellerIndex = {}, newSellers = {}, nextPage = 0, firstPage = 0, skipped = 0, expected = expected }
        GSL.Count("traderScans")
        GSL.Log("scan %s (%d) begun; %s", ScanUtils.Name(run.record, guildId), guildId, GSL.MemText())
        Alert(GSL.Fmt("Guild Sales Ledger: scanning %s from the first page. Back stops it and keeps what was read.", ScanUtils.Name(run.record, guildId)))
    end
    run.startedMs = GetGameTimeMilliseconds()
    run.poolBegun = (GSL.PoolMb())
    if not run.expected then
        -- No size to go by (a trader never read to its last page, and the game says no total):
        -- the bars creep by what the stores read whole usually hold, their median
        -- (ScanUtils.Creep). 0.31.1; the user, 2026-12-06: "the progress bar is literally not
        -- even working right now. I can see the numbers updating, but the progress bar somehow
        -- got removed or broken. It's also a random brown-yellow color instead of the gold color
        -- that it's always been. Maybe that's just the background." Through 0.31.0 the fill
        -- stood see-through over the black track at its whole width, and never moved.
        local sizes = {}
        for _, kept in pairs(Store.Traders()) do
            if ScanUtils.Valid(kept) and kept.done and (kept.n or 0) > 0 then
                sizes[#sizes + 1] = kept.n
            end
        end
        table.sort(sizes)
        -- (No less than ScanUtils.TYPICAL_LEAST: one small store kept whole is no yardstick.)
        run.typical = math.max(ScanUtils.TYPICAL_LEAST, sizes[math.ceil(#sizes / 2)] or ScanUtils.TYPICAL_LISTINGS)
    end
    -- The Market goes up over the scan a moment from now (below): until then the bar along the
    -- screen's edge stays down (ProgressActions). 0.31.1; the user, 2026-12-06: "I see the one
    -- at the top of the page show and disappear": in 0.30.0 and 0.31.0 the first page, read
    -- here and now, brought it up, and the second, with the Market up by then, took it away.
    -- (Whether it goes up is said once, here: the call below that puts it up is the one that
    -- says it is due no longer.)
    local marketDue = GSL.Fixed.scanMarket and GSL.Fixed.wideScreen and GSL.Table ~= nil and GSL.Table.OpenAtTrader ~= nil
    run.marketDue = marketDue
    run.mem = { pages = 0, judged = 0, read = 0, judge = 0, tell = 0, between = 0, most = 0, mostPage = 0, heap = GSL.HeapMb(), paced = { scan = true } }
    GSL.Query.PaceCollector(run.mem.paced)     -- (its beginning: the heap and the pool as the scan begins)
    if not Deals.TurnPages(reader, run.firstPage) then
        run.mem.paced.ended = true     -- (no longer under way for the collector's pacing)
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
    -- The Market table goes up inside the trader's screen while the pages turn (Market during
    -- a scan, fixed on: GSL.Fixed.scanMarket): a scan is minutes with nothing to do at the trader's own screen
    -- (the user, 2026-12-05: "while the scan is running, it would be extremely useful to see and
    -- be able to operate the deals in the market listing pages"). A moment later, so the press
    -- that began the scan has run out first.
    -- 0.18.0 showed a scene of its own for this, which on the console ended the visit and had
    -- the UI reloaded; it was switched off in 0.19.1. Since 0.22.0 no scene is shown: the table
    -- is put into the trader's own (TableActions, "inside a guild trader's scene"). A new key,
    -- so the switch-off of the old one does not stand for this.
    if marketDue then
        zo_callLater(GSL.Guard("ScanMarket", function()
            if run then
                run.marketDue = false
            end
            if run and not GSL.Table.IsShowing() then
                -- (Under a call of its own: an opening that throws must not take the bar's
                -- turn below with it. Review, 2026-12-06.)
                local ok, opened, why = GSL.SafeCall("ScanMarketOpen", GSL.Table.OpenAtTrader, nil)
                if not (ok and opened) then
                    GSL.Log("scan: the Market table did not go up during the scan: %s", tostring(ok and why or opened))
                end
            end
            -- A Market that did not go up leaves the edge bar the one bar there is: at once, not at the next page.
            if GSL.Progress and GSL.Progress.Refresh then
                GSL.Progress.Refresh()
            end
        end), OPEN_MARKET_MS)
    end
end

---Stop the scan, or the reading of a search, under way: what was read is kept, as on Stop Scan at the trader.
---Called by Back out of the Market table at a trader (TableActions, Table.BackAtTrader; the table's own Stop Scan button through 0.31.0).
function Scan.Stop()
    if run or reading then
        GSL.Log("scan: stopped from the Market table at %d ms", GetGameTimeMilliseconds())
        Deals.StopTurning("stopped")
    end
end

local function CanScan()
    -- (Not while the Market stands aside for a search of its row's item, HandoffActions: the
    -- trader's results are then a step of the Market's, and Back to Market is the way on.)
    -- (The Scan Trader button, a switch through 0.37.3, is fixed on: the lean pass, 2026-12-07.)
    return (run ~= nil or reading ~= nil or not Deals.IsTurning()) and not (GSL.Handoff ~= nil and GSL.Handoff.Returning())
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

---Drop the scans too old to hold a listing still for sale: the daily pass's first slice
---(DailyActions). Through 0.32.0 at every load (Scan.Initialize); the pass is the one way now.
---@return integer scans dropped
function Scan.DropOutdated()
    local traders, dropped = Store.Traders(), 0
    for _, guildId in ipairs(ScanUtils.Outdated(traders, GetTimeStamp())) do
        local record = traders[guildId]
        GSL.Log("scan of %s dropped: older than %d days", type(record) == "table" and tostring(record.name) or tostring(guildId), ScanUtils.MAX_AGE_S / 86400)
        traders[guildId] = nil
        dropped = dropped + 1
    end
    return dropped
end

---CLEANUP PASS (cleanup-pass material, with the drop of master writs saved before 0.34.0 in
---DailyActions): a trader's scan, and the base a stopped-early scan carries, written again
---without the listings whose item's place `places` names (ScanUtils.Shed, the writer that sheds
---run-out listings), its size sealed anew, and the Market's index told the scans changed.
---@param guildId integer
---@param places table<integer, any> places of the one item list
---@return integer listings dropped
function Scan.DropItems(guildId, places)
    local record = Store.Traders()[guildId]
    if not (ScanUtils.Valid(record) and ScanUtils.IsPacked(record)) then
        return 0
    end
    local _, dropped = ScanUtils.Shed(record, nil, places)
    local base = record.base
    if ScanUtils.Valid(base) and ScanUtils.IsPacked(base) then
        local _, fromBase = ScanUtils.Shed(base, nil, places)
        dropped = dropped + fromBase
    end
    if dropped > 0 then
        ScanUtils.Seal(record)
        Tell("changed")
    end
    return dropped
end

---The two buttons the add-on has on a trader's rows: Scan Trader, the third face button pressed,
---and View Listings (an item's card), the same button held. Fixed so in the lean pass, 2026-12-07
---(the owner: "There are also tons of settings that I don't even mess with ... the stuff that I'm
---using should just be the default for now unless I ask for it to be configurable"), as his
---console had them in every session. That supersedes, for now, the two settings of 0.21.0 to
---0.37.3, View Listings at a trader and Swap Scan and View Listings, made for the user's words of
---2026-12-05: "that should be configurable ... what button is used for scanning and what button
---is used for searching our guild trader ledger stuff. Some other add-ons, I think, use Triangle
---as well". To give the choice back: the two saved keys (traderSwap, traderLedger) read here.
---Read once a UI load: the buttons are put on the game's list when the add-on loads.
---@return table { scan: string, ledger: string }
function Scan.TraderKeybinds()
    return { scan = "UI_SHORTCUT_TERTIARY", ledger = "UI_SHORTCUT_QUINARY" }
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
        if not footer then
            GSL.Log("scan: the trader's footer: the labels for when it was last scanned were not made")
        end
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
    -- (A trader whose scan was dropped for room says when it was scanned and that its scan is kept no
    -- longer: the user, 2026-12-06 about 21:52, met `never` at two traders he had scanned the day before.)
    local droppedAt = not (record and record.at) and Store.ScanDroppedAt(guildId) or nil
    footer.value:SetText(run and run.guildId == guildId and "now"
        or (record and record.at) and (QueryUtils.Ago(math.max(0, GetTimeStamp() - record.at)) .. (record.done and "" or ", stopped early"))
        or droppedAt and (QueryUtils.Ago(math.max(0, GetTimeStamp() - droppedAt)) .. ", no longer kept") or "never")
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
        if not (key and stack and price) then
            return nil
        end
        local seller = ScanUtils.SellerPlace(scan, sellerName)
        -- (Every place the key is held at: the first alone may be a text no listing names, Scan.ItemPlaces.)
        for _, item in ipairs(Scan.ItemPlaces(scan, key)) do
            if ScanUtils.Remove(scan, item, math.floor(stack), math.floor(price), seller) then
                return { guildId = guildId, item = item, key = key, stack = math.floor(stack), price = math.floor(price), seller = seller }
            end
        end
        return nil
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
    local key = record and StoreUtils.KeyOfItem(ScanUtils.ItemsOf(record)[listing.item])
    if not key or not ScanUtils.Remove(record, listing.item, listing.stack, listing.price, listing.seller) then
        return false
    end
    Tell("went", { guildId = guildId, item = listing.item, key = key, stack = listing.stack, price = listing.price, seller = listing.seller })
    local base = record.base
    if ScanUtils.Valid(base) then
        local seller = ScanUtils.SellerPlace(base, ScanUtils.SellerName(record, listing.seller))
        for _, item in ipairs(Scan.ItemPlaces(base, key)) do
            if ScanUtils.Remove(base, item, listing.stack, listing.price, seller) then
                break
            end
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
    -- A scan in the packed form takes them in that form; one still in today's form (not yet
    -- converted) in its own, so each record stays whole in one form.
    local packed, newSellers = ScanUtils.IsPacked(record), {}
    for _, row in ipairs(rows) do
        if row.sellerName ~= me then
            Scan.Found(record, row.key, row.price / math.max(1, row.stack), now)
        end
        local item = itemIndex[row.key]
        if not item then
            local text = StoreUtils.ItemText(row.key, row.quality, row.name)
            if packed then
                item = Store.Place(text, StoreUtils.ItemNumbers(text) or 0)
                record.ni = (record.ni or 0) + 1
            else
                item = #record.items + 1
                record.items[item] = text
            end
            itemIndex[row.key] = item
        end
        local seller = 0
        if row.sellerName then
            seller = sellerIndex[row.sellerName]
            if not seller then
                if packed then
                    seller = (record.ns or 0) + 1
                    record.ns = seller
                    newSellers[#newSellers + 1] = ScanUtils.PackName(row.sellerName)
                else
                    seller = #record.sellers + 1
                    record.sellers[seller] = row.sellerName
                end
                sellerIndex[row.sellerName] = seller
            end
        end
        local listing, ending = nil, row.expiry
        if packed then
            listing, ending = StoreUtils.EncodeListing(item, row.stack, row.price, row.expiry, seller, record.t0)
        else
            listing = StoreUtils.EncodeSale(item, row.stack, row.price, row.expiry, seller)
        end
        records[#records + 1], times[#times + 1] = listing, ending
        Tell("added", { guildId = guildId, item = item, stack = row.stack, price = row.price, expiry = ending, own = row.sellerName ~= nil and row.sellerName == GetDisplayName() })     -- (expiry: the index keeps when its cheapest runs out, for the Market's Age; after 0.33.3. The end as the scan keeps it: to the minute in the packed form)
    end
    StoreUtils.Pack(record.blocks, record.bn, record.bo, records, times)
    ScanUtils.AppendSellers(record.sellers, newSellers)
    record.n = record.n + #records
    ScanUtils.Seal(record)
    GSL.Count("addedBySearch", #records)
    AskSave()
    return #records
end

---@return table|nil how far the scan under way is: { name, read, expected (listings the store held when last read whole; nil: never), fraction (nil with no expected), shown (how far the bars are: the fraction, or ScanUtils.Creep with none), marketDue (the Market is about to go up over it), secondsLeft, text (ScanUtils.EstimateText) }
function Scan.Progress()
    if not run then
        return nil
    end
    local record = run.record
    local fraction, secondsLeft = ScanUtils.Estimate(record.n, run.expected, record.pages - run.firstPage, GetGameTimeMilliseconds() - (run.startedMs or GetGameTimeMilliseconds()))
    return { name = ScanUtils.Name(record, run.guildId), read = record.n, expected = run.expected, fraction = fraction, secondsLeft = secondsLeft,
        shown = fraction or ScanUtils.Creep(record.n, run.typical or ScanUtils.TYPICAL_LISTINGS), marketDue = run.marketDue == true,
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

---@param record GuildSalesLedgerTrader
---@return string[] the item list its listings name items by (ScanUtils.ItemsOf)
function Scan.ItemsOf(record)
    return ScanUtils.ItemsOf(record)
end

---@param record GuildSalesLedgerTrader
---@param name string|nil
---@return integer the name's place among the scan's sellers; 0: not among them (ScanUtils.SellerPlace)
function Scan.SellerPlace(record, name)
    return ScanUtils.SellerPlace(record, name)
end

---@param record GuildSalesLedgerTrader
---@param place integer
---@return string|nil the seller at that place (ScanUtils.SellerName)
function Scan.SellerName(record, place)
    return ScanUtils.SellerName(record, place)
end

---@param record GuildSalesLedgerTrader
---@param key string an item's key
---@return integer[] places where the scan's listings may name an item of that key: its own list's position in today's form; in the packed form every place of the one item list that holds the key
---(One key is held there under a text for each quality and name it was met with, and under
---`key;0;` where a gone listing named it before any scan did: the first place of a key alone can
---be a text no listing of the scan names. Through 2026-12-06 `Scan.ItemPlace`, the first place:
---after a reload a listing bought was then not taken out of its scan; review of 0.34.0, B1.)
function Scan.ItemPlaces(record, key)
    if ScanUtils.IsPacked(record) then
        return Store.PlacesOfKey(key, tonumber(string.match(key, "^(%d+)")) or 0)
    end
    return { GSL.MarketUtils.ItemPosition(record.items, key) }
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
---@return table[] { guildId, name, record, own: a guild of the player's, resumePage: integer|nil, bytes, traffic: number|nil (Gone.Traffic: listings sold a day there), trafficWords: string|nil }
function Scan.Rows(now)
    local own, traders, rows = OwnGuilds(), Store.Traders(), {}
    for _, guildId in ipairs(Scan.GuildIds()) do
        local record = traders[guildId]
        rows[#rows + 1] = {
            guildId = guildId,
            name = ScanUtils.Name(record, guildId) .. (own[guildId] and " (yours)" or ""),
            record = record,
            where = GSL.Place.Of(guildId, record.name),    -- Smart Trader's, asked now: no place is kept with a scan
            own = own[guildId] == true,
            -- Only where the scan kept is the one a press would take up (not one in hand beside it).
            resumePage = Resumable(guildId, now) == record and record.pages + 1 or nil,
            bytes = ScanUtils.Bytes(record),
            compared = Gone.LastComparison(guildId),
        }
        -- (gsl-demand part 3, 2026-12-07: the trader's traffic, Gone.Traffic: the figure for a column to sort by, and its words for the text beside the row.)
        local row = rows[#rows]
        row.traffic = Gone.Traffic(guildId)
        row.trafficWords = GoneUtils.TrafficWords(Gone.Traffic(guildId))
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
    -- (gsl-demand part 3, 2026-12-07. The owner, about 03:30: "Ultimately, we want to determine which cities have the
    -- highest amount of traffic." The busiest traders by the listings sold a day there, each with where it stands
    -- this week where Smart Trader says; "~" before a figure that rests in part on an estimate.)
    local busiest = Gone.Busiest(STATUS_BUSIEST)
    if #busiest > 0 then
        local parts = {}
        for index, one in ipairs(busiest) do
            local where = GSL.Place.Of(one.guildId, one.name)
            parts[index] = string.format("%d. %s%s %s%s", index, one.name, where and (" (" .. where .. ")") or "", one.est and "~" or "", GoneUtils.TrafficNumber(one.perDay))
        end
        lines[#lines + 1] = "Busiest traders, by listings sold a day: " .. table.concat(parts, "; ") .. "."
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
        Store.ForgetScansDropped()     -- (the notes of scans dropped for room go with the scans: the last review of the storage release, N3)
        Store.ForgetStands()           -- (where the traders stood when scanned is scan data too: Place.NoteStand)
        stopped = nil
        Tell("changed")
        GSL.Log("trader scans forgotten on request")
        return "Guild Sales Ledger: every trader scan forgotten."
    end
    forgetArmedAt = now
    return string.format("Guild Sales Ledger: press Forget again within %d seconds to drop every trader scan.", FORGET_CONFIRM_S)
end

---The conversion (ConvertActions) has written a scan kept in today's form again in the packed
---form, or dropped one that would not convert: the new record takes the old one's place, and
---whoever holds a listing by its item's place in the old one is told the new places (`remap`:
---the old list's positions -> places of the one item list; a seller keeps its place).
---@param guildId integer
---@param old GuildSalesLedgerTrader
---@param new GuildSalesLedgerTrader|nil nil: dropped
---@param remap table|nil
function Scan.Replace(guildId, old, new, remap)
    local traders = Store.Traders()
    traders[guildId] = new
    if stopped and stopped.record == old then
        stopped = new and { guildId = guildId, record = new } or nil
    end
    if new then
        Tell("converted", { guildId = guildId, old = old, new = new, remap = remap })
    else
        Tell("changed")
    end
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
