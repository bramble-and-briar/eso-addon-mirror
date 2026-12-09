-- GuildSalesLedgerScanActions.lua: a guild trader's listings, read whole and kept.
--
-- Scan Trader (the third face button on a trader's search results) reads the search the results
-- list holds from its first page to its last and keeps every listing: the item, the stack, the
-- price, when it runs out and who listed it. A search with nothing set is the whole store; the
-- player's own guilds or not makes no difference. Its pages are asked for newest first (NewestFirst),
-- whatever order the player's search is in; his order is the search's again at the end, its results left on the page
-- the scan last read (DealsActions, EndTurning); the bars are green over the listings new since the scan kept, gold on
-- from the first listing seen before (Scan.Progress' green).
--
-- The pages are turned by DealsActions' page turning, which is the game's own paging with the
-- game's cooldown: nothing here sends a request, and the results list shows each page as it
-- comes. A page is read off the list's own data, with no call per listing but one for the page
-- (that the list holds the page the game does).
--
-- Back stops a scan; leaving the trader, a page that does not come however often it is asked for
-- (DealsActions) and add-on memory running short stop it too. What was read is kept either way
-- (ScanUtils.Keeps says against which older scan; one read newest first, stopped early and not kept
-- tops the older scan up with what that one lacks: TopUp). A scan is built beside the one kept and takes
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
-- A scan reads the store newest first: the most time left first, a listing running 30 days
-- (ListedUtils.DURATION_S), so the listings put up since the trader's last scan kept come first
-- (the owner, 2026-12-07: "I think we want to scan based on the age of the listing so that we get
-- the new listings first"). One pass to the last page in that order: what sold is found by
-- comparing the whole store with the scan before, whatever the order. A scan read so is marked
-- `order = ORDER_NEWEST` while it can be taken up again: one stopped early in the trader's own
-- order (before this) is not taken up, since its pages would follow on in another order.
local ORDER_NEWEST = "newest"
local DURATION_S = GSL.ListedUtils.DURATION_S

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
local pauseFor = nil            -- a purchase waiting for the scan under way to stop between pages (Scan.Pause): fn(paused)
local PAUSED = "paused for a purchase"
local pauseWhy = nil            -- what the scan waits on (Scan.Pause's `why`), for the pause's line
-- The listings bought during a scan (Scan.Bought) are kept on its run by their price and unique id (run.bought:
-- { [price] = { [id as text] = true } }, run.boughtN of them, at most BOUGHT_KEPT): a page that scan reads after the
-- purchase that still holds one (a server slow to drop it, the whole store searched for again) does not bring it back
-- (TakePage). In memory only, with the run: let go when the scan ends; the next scan reads what the trader says.
local BOUGHT_KEPT = 100
local endSilent = false         -- the end under way says nothing on screen (Scan.EndPaused: whoever ended it has said why)
local PAUSED_END = "stopped while paused for a purchase"     -- the outcome of a pause ended as a stop (Scan.EndPaused)
-- The ids bought during a scan that ended while paused, for the rest of the visit at that trader (gate N1): a scan taken
-- up there after it (Resume Scan) skips them as the paused one did; let go when the trader is left or a scan there begins
-- from the first page. Memory only, never saved. { guildId, visit, bought, boughtN } as the run had them; nil: none.
local boughtHeld = nil
-- Searches of the trader requested other than by the page reader's own asks (the player's, a reset, the add-on's own new
-- search of the store or of an item), counted this UI load: part of the search's token (SearchToken), so a search made
-- under a scan's reader is seen at its next page and at its end.
local searchEpoch = 0
-- The last of those searches, for the line of a scan the search changed under (Changed): { ms (the game's clock), over (the
-- Market was up over the trader: not a press of the player's at the trader's own screen), same (a page or an order of
-- the same search, the game's "same filters") }. Memory only; nil: none this UI load.
local lastSearch = nil
-- A scan stopped early whose resume took no page (Finish: the page due no longer exists, or came back empty), by its
-- guild: it is not taken up again (Resumable), so the next scan there begins at the first page and no press or arrival
-- loops on it (the re-check's F2). Memory only: a UI reload lets it be tried once more, and that try ends it again.
local spent = {}
local stopShort = false         -- the scan under way is stopped for a search at the trader from a row of the Market: one short line of it (Scan.Stop(true))
local forgetArmedAt = nil
-- Whoever keeps something worked out from the scans (FinderActions' readings) is told when they
-- change: fn("changed", { guildId, why, places, dropped }) when the scans are forgotten (why 4), one taken up again
-- grows where it lies (why 1, with the scans `dropped` for room on the way; why 2 as it is read from page 1 into the
-- kept record) or the daily pass drops some items of a scan (why 3, `places` the items' places),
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

---The scan of a trader stopped early lately: the one stopped early in this UI load, else the one kept.
---@param guildId integer
---@param now integer
---@return GuildSalesLedgerTrader|nil
local function StoppedEarly(guildId, now)
    -- (Paused for a purchase: it has no age, Scan.EndPaused ends it.)
    if stopped and stopped.run and stopped.guildId == guildId then
        return stopped.record
    end
    local record = stopped and stopped.guildId == guildId and stopped.record or Store.Traders()[guildId]
    -- Only a scan in the packed form is taken up again: one stopped early in today's form (before
    -- the update) is not written into, and a scan of that store begins at the first page.
    if ScanUtils.Valid(record) and ScanUtils.IsPacked(record) and record.done == false and (record.pages or 0) > 0 and now - record.at <= RESUME_S then
        return record
    end
    return nil
end

---The scan of a trader that can be taken up again: one stopped early lately, read newest first
---(ORDER_NEWEST), so the pages that follow are asked for in the order the scan began with.
---@param guildId integer
---@param now integer
---@return GuildSalesLedgerTrader|nil
local function Resumable(guildId, now)
    local record = StoppedEarly(guildId, now)
    return record and record.order == ORDER_NEWEST and spent[guildId] ~= record and record or nil
end

---@return table|nil { field, ascending } the order a scan asks its pages in: the most time left first; nil where the game names no such order
local function NewestFirst()
    local field = rawget(_G, "TRADING_HOUSE_SORT_EXPIRY_TIME")
    return field ~= nil and { field = field, ascending = false } or nil     -- (ascending false: ZO_SORT_ORDER_DOWN)
end

---Where a scan read newest first meets the first listing that is not new: one line, of how many
---were, on how many pages and in how long (the owner, 2026-12-07: "for the new items being
---scanned, the bar should be green, and then the bar should change to a gold color for the
---remainder of the progress bar"; Scan.Progress' green).
---@param record GuildSalesLedgerTrader the scan under way
---@param onThisPage boolean a new listing of the page in hand came before it
---@param now integer
local function FreshEnded(record, onThisPage, now)
    record.seen = true
    GSL.Log("scan %s: %d new listing(s) on %d page(s) in %d s; from there on, listings up before the scan kept of %s", ScanUtils.Name(record, run.guildId), record.fresh or 0,
        record.pages + (onThisPage and 1 or 0), math.floor((GetGameTimeMilliseconds() - (run.startedMs or GetGameTimeMilliseconds())) / 1000), QueryUtils.Ago(math.max(0, now - (record.since or now))))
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

---A listing bought, or found gone by a search (Scan.Went, Scan.WentApart), leaves the deals a scan passed, the scan's under
---way or the one stopped early: a new list without it, so the Market's rows take them in afresh (TableActions' WeaveRows
---reads a list that is another from its first). A deal that is no longer there is no deal, and Resume Scan carries none.
---@param guildId integer
---@param key string
---@param stack integer
---@param price integer
---@param seller string the seller's name as the scan keeps it; "": not known
---@return boolean dropped
local function DropLive(guildId, key, stack, price, seller)
    for _, holder in ipairs({ run or false, stopped or false }) do
        local live = holder and holder.live
        if live and live.guildId == guildId then
            for at, one in ipairs(live.listings) do
                if one.key == key and one.stack == stack and one.price == price and (seller == "" or (one.seller or "") == seller) then
                    local listings = {}
                    for index, other in ipairs(live.listings) do
                        if index ~= at then
                            listings[#listings + 1] = other
                        end
                    end
                    holder.live = { guildId = live.guildId, record = live.record, listings = listings, more = live.more }
                    return true
                end
            end
        end
    end
    return false
end

---@param id any a listing's unique id as the game gives it (an id64)
---@return string
local function IdKey(id)
    local toText = rawget(_G, "Id64ToString")
    if type(toText) == "function" then
        local ok, text = pcall(toText, id)
        if ok and text then
            return tostring(text)
        end
    end
    return tostring(id)
end

---@param itemData table a search result
---@return boolean the player bought this very listing during the scan under way (by its price, then its unique id: no
---string is made for a listing at a price nothing was bought at)
local function BoughtBefore(itemData)
    local ids = run and run.bought and run.bought[tonumber(itemData.purchasePrice) or -1]
    return ids ~= nil and itemData.itemUniqueId ~= nil and ids[IdKey(itemData.itemUniqueId)] == true
end

---@return table|nil the run under way, or the one paused for a purchase (Finish): what the bar, the Scans' row and the
---Market's deals stand for while it waits
local function Current()
    return run or (stopped and stopped.run) or nil
end

-- The search a scan reads, as a token (gate R1): the visit to the trader (its opening's number), the guild whose store
-- is open, and the filters of the search in hand (SearchActions; none: the whole store). Taken as a scan begins
-- (Toggle) and again at each page of a scan that went on after a pause (TakePage) and at its end (Finish): a scan read
-- whole is one search from its first page to its last, and a partial of another search is never kept as whole.
---@param guildId integer the scan's
---@return string
local function SearchToken(guildId)
    local filtered = GSL.Search and GSL.Search.Filtered and GSL.Search.Filtered(guildId) or nil
    return GSL.Fmt("visit %d, store %s, search %d, %s", Scan.Visit and Scan.Visit() or 0, tostring(TraderGuild()), searchEpoch, filtered and ("filters " .. tostring(filtered)) or "the whole store")
end

---What made the search another under a scan, for its line (the re-check's F4): the searches not its own since it began,
---and where the last was made.
---@param ended table the run (its `epoch` and `token` as taken when it began)
---@param now string the token now
---@return string
local function Changed(ended, now)
    local last, where = lastSearch, "none this UI load"
    if last then
        where = GSL.Fmt("%s, %s, %s", last.over and "with the Market up over the trader (the add-on's own search of an item or of the store again, or another add-on's)"
            or "at the trader's own screen (the player's own, or another add-on's)", last.same and "a page or an order of the same search" or "a new search",
            QueryUtils.Ago(math.floor(math.max(0, GetGameTimeMilliseconds() - last.ms) / 1000)))
    end
    return GSL.Fmt("%d search(es) not the scan's own since it began, the last %s; now %s, it began on %s", searchEpoch - (ended.epoch or searchEpoch), where, now, tostring(ended.token))
end

---What differs from the search a held run was reading, where it is not to go on over the search in hand (gate R1: it
---goes on only onto the same guild's store, the add-on's own whole-store search, the Market's table up over the trader,
---the trader's screen the one it began at); nil where it is the same.
---@param held table the run held (`stopped.run`)
---@return string|nil
local function Differs(held)
    local guildId = TraderGuild()
    if guildId ~= held.guildId then
        return guildId and "another guild's store is open" or "no trader's store is open"
    end
    if held.visit ~= nil and Scan.Visit and Scan.Visit() ~= held.visit then
        return "the trader was left and opened again"
    end
    local filtered = GSL.Search and GSL.Search.Filtered and GSL.Search.Filtered(guildId) or nil
    if filtered then
        return GSL.Fmt("the trader's search has filters set (%s), not the whole store", tostring(filtered))
    end
    if not (GSL.Table and GSL.Table.IsOverTrader and GSL.Table.IsOverTrader()) then
        return "the Market is not up over the trader: the trader's own screen and search are the player's"
    end
    return nil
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
    local after, heapAfter, ms, collections = pair and pair.poolAfter, pair and pair.heapAfter, pair and pair.ms, pair and pair.collections or 0
    if not pair and GSL.Query.TidyWorth(poolBegun, pool) then
        local startedMs = GetGameTimeMilliseconds()
        -- Twice: the console's collector leaves much standing after one (Finder.NoRoom). Through
        -- the queue's Query.Collect, so the collector's pacing counts them.
        GSL.Query.Collect(2)
        GSL.Count("collections", 2)
        after, heapAfter, ms, collections = GSL.PoolMb() or pool, GSL.HeapMb(), GetGameTimeMilliseconds() - startedMs, 2
    end
    -- (No pair where the pool rose too little over the scan to be worth its two long frames: Query.TidyWorth.)
    after, heapAfter, ms = after or pool, heapAfter or heap, ms or 0
    -- (The clause "since the scan began at" and what it measures stay as they were: the owner's logs are compared by it.
    -- The paced figures after it are its pages': read after each page, up to the last; the putting right after the scan has its own closing line. The review of the collector's pacing, F4.)
    local paced = pacedOf[name]
    pacedOf[name] = nil
    GSL.Log("scan %s: settled: add-on pool %.2f MB, Lua heap %.1f MB; %s; %+.2f MB since the scan began at %.2f%s",
        name, pool, heap, collections > 0 and string.format("%.2f and %.1f after two collections of %d ms together", after, heapAfter, ms) or "no collection after it, the pool having risen little",
        after - poolBegun, poolBegun, paced and ("; over its pages: " .. GSL.Query.PacedText(paced)) or "")
    if GSL.Finder and GSL.Finder.LogHeld then
        -- (Guarded, as beside the table's leaving: a throw in the count must not lose the line a minute on, asked for below.)
        GSL.SafeCall("ScanHeld", GSL.Finder.LogHeld)
    end
    zo_callLater(GSL.Guard("ScanSettled", function()
        GSL.Log("scan %s: a minute on: add-on pool %.2f MB, Lua heap %.1f MB, no collection between", name, GSL.PoolMb() or 0, GSL.HeapMb())
    end), SETTLED_LATER_MS)
end

---@param name string a seller's name
---@return integer|nil its place among the sellers of the scan under way; nil where it has not met the name (GoneUtils.RunPage)
local function SellerOf(name)
    return run and run.sellerIndex[name] or nil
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
    -- A scan reads on only while the search is the one it began on (gate R1, widened to every run): the token taken as
    -- it began against the one now, at each page before the page is taken.
    if run.token ~= nil then
        local token = SearchToken(run.guildId)
        if token ~= run.token then
            run.unproven = GSL.Fmt("the search changed under the scan at page %d: %s", run.nextPage + 1, Changed(run, token))
            return "stopped: " .. run.unproven
        end
    end
    local pageNumber = search:GetPage()
    if pageNumber ~= run.nextPage then
        run.unproven = GSL.Fmt("its pages came out of order: page %d came where page %d was due", pageNumber + 1, run.nextPage + 1)
        return "stopped: " .. run.unproven
    end
    -- The page read before a pause, read again after a purchase off a page already read (gate S4: the trader drops the
    -- listing bought and every listing after it moves up a place, so the first of the next page now ends this one): only
    -- the listings this page did not hold before are taken (by unique id), and the page is not counted twice.
    local reread = run.reread
    if reread and reread.page ~= pageNumber then
        reread = nil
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
    -- (Read again, a page judges only the listings it did not hold before: those it held were judged the first time.)
    local picked = (bound or (reread and judging)) and {} or nil
    -- Read again, the page's listings up to the last it held before are all the scan's already: new listings put up
    -- meanwhile push every page down a place each, so ahead of those it held stand the last of the page before it (the
    -- re-check's F5). Only those after the last it held are taken; on a page holding none it held, none (the listings
    -- that arrived filled it from the pages before).
    local heldTo = 0
    if reread then
        heldTo = onPage
        for slot = onPage, 1, -1 do
            local itemData = type(list) == "table" and list[slot] or nil
            if type(itemData) == "table" and itemData.itemUniqueId ~= nil and reread.ids[IdKey(itemData.itemUniqueId)] == true then
                heldTo = slot
                break
            end
        end
    end
    for slot = 1, onPage do
        local itemData = type(list) == "table" and list[slot] or nil
        if itemData then
            if held == 0 and not ListIsCurrent(itemData) then
                return nil, true
            end
            held = held + 1
            -- (A listing bought this UI load is not read back: BoughtBefore.)
            local listing, expiry, item = nil, nil, nil
            local gone = BoughtBefore(itemData)
            local seen = reread ~= nil and (slot <= heldTo or (itemData.itemUniqueId ~= nil and reread.ids[IdKey(itemData.itemUniqueId)] == true))
            if not gone and not seen then
                listing, expiry, item = Encode(itemData, now)
            end
            if listing then
                records[#records + 1], times[#times + 1] = listing, expiry
                -- New: listed after the scan kept was taken (no scan kept: every listing is). Read
                -- newest first, the first that is not new ends them (FreshEnded).
                if not record.seen then
                    if record.since == nil or now + math.floor(tonumber(itemData.timeRemaining) or 0) - DURATION_S > record.since then
                        record.fresh = (record.fresh or 0) + 1
                    else
                        FreshEnded(record, #records > 1, now)
                    end
                end
                if picked and (not bound or bound(item, tonumber(itemData.stackCount) or 1, tonumber(itemData.purchasePrice) or 0)) then
                    picked[itemData] = true
                    run.judged = (run.judged or 0) + 1
                elseif picked then
                    run.passed = (run.passed or 0) + 1
                end
            elseif seen then
                run.rereadSeen = (run.rereadSeen or 0) + 1
            elseif gone then
                run.boughtSkipped = (run.boughtSkipped or 0) + 1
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
    if reread then
        GSL.Log("scan %s: page %d read again after the purchase: %d listing(s) it held before left as read, %d it did not hold taken in (moved up a place by the listing bought)%s",
            record.name, pageNumber + 1, run.rereadSeen or 0, #records, heldTo > 0 and heldTo < onPage and GSL.Fmt("; slots 1 to %d the scan's already, those after them new to it", heldTo)
                or (heldTo == onPage and #records == 0 and onPage > 0) and "; every slot up to its last the scan's already (listings put up meanwhile push the pages down)" or "")
        run.rereadSeen = nil
    else
        record.pages = record.pages + 1
        -- (What its end is judged by, Unproven: the pages it took in unbroken order, and the game's own word on the page just
        -- taken, read with it: whether a page follows it. The re-check's F1: an answer with no listing is never a page taken,
        -- DealsActions' AfterPage, so only this word can say a page was the store's last.)
        run.taken, run.lastHeld, run.highest, run.saidLast = (run.taken or 0) + 1, onPage, pageNumber, not search:HasNextPage()
        run.mostHeld = math.max(run.mostHeld or 0, onPage)
    end
    -- What went from the scan before, as far as this page reads (gsl-livescan: GoneUtils.RunPage, provisional; the
    -- comparison at the end, Gone.Compare, has the last word). Its own call: a throw there loses no page.
    if run.gone and not GSL.SafeCall("ScanLiveGone", GoneUtils.RunPage, run.gone, records, record.t0, SellerOf) then
        run.gone.broken = true      -- (once thrown, no further page is compared: the words say so, the end compares)
    end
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
    if reread then
        -- (Read again: on after the page that was due, or the scan's end where that one was the last: NextPage.)
        run.reread = nil
        run.nextPage = run.rereadBack and run.rereadBack.next or pageNumber + 1
    else
        run.nextPage = pageNumber + 1
        if run.reread and run.reread.after == pageNumber then
            -- The page due read: the page before it is asked for again now, then the scan goes on after this one.
            run.rereadBack = { next = pageNumber + 1, more = search:HasNextPage() }
            run.nextPage = run.reread.page
        end
    end
    if record.pages % LOG_EVERY_PAGES == 0 and not reread then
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
    -- A purchase waits (Scan.Pause): the scan stops here, its page taken and the next not yet asked for.
    -- (Not with a page to read again still due: the pause comes a page later, gate S4.)
    if pauseFor and search:HasNextPage() and not run.reread and not run.rereadBack then
        return PAUSED
    end
    return nil
end

---The reader's NextPage (DealsActions' TurnPage): the page to ask for after the page in hand, where it is not the next
---one: the page read again after a purchase off a page already read (gate S4), and after it the page after the one due,
---or false where that one was the last; nil otherwise.
---@param inHand integer the page in hand
---@return integer|boolean|nil
local function NextPage(inHand)
    if not run then
        return nil
    end
    if run.reread and run.rereadBack then
        return run.reread.page
    end
    local back = run.rereadBack
    if back and inHand ~= back.next - 1 then
        run.rereadBack = nil
        return back.more and back.next or false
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

-- ---------------------------------------------------------------- a scan stopped early tops up the scan kept (gsl-topup)
-- James, 2026-12-08 about 13:15: "Just sent you more logs of a guild that I scanned (ctrl alt defeated), where I only
-- scanned for new listings while the gold bar was up. As soon as it started showing green, I just canceled out of it.
-- When I checked our scans, there was no record of that partial scan happening." His log of 0.54.0 (console.log
-- L27313-27356): the scan read 200 listings on 2 pages, 144 of them new against the scan kept of 14 h ago (L27330), and
-- ended "not kept" (L27335). ScanUtils.Keeps keeps a scan stopped early in the place of the scan kept only where it holds
-- at least as many listings; through 0.54.0 nothing else took what it read, held only as the scan to take up again
-- (`stopped`, this UI load's memory). Now a scan read newest first that stopped early and is not kept adds to the scan
-- kept every listing it read that the scan kept does not hold, wherever it stopped: matched as a search's results are
-- (SearchUtils.Compare: the item, the stack, the price, the seller, and here the end within the hour,
-- GoneUtils.TOLERANCE_S) and added as a search adds them (Scan.Add, which tells the Market and its store "added", a
-- listing at a time). A listing the scan kept holds stays as it is, and none leaves it: the pages read do not say what is
-- missing. Its own time stays (when the store was last read whole); `topAt` beside it says when its new listings were
-- read (ScanUtils.TopUpText). Nothing is compared (Gone.Compare): that is a whole scan's, and its window does not move.
-- Resume Scan takes the scan stopped early up as ever; run to the last page it takes the scan kept's place, holding its
-- own listings once. In steps on the add-on's queue, a frame's share each: the scan kept may hold thousands of listings.
local TOPUP_PART = 1000         -- listings of the scan stopped early matched at a time, about (their rows are tables meanwhile)
local TOPUP_ADD = 8             -- listings added at a time (each told to the Market and its store: Scan.Add; review R2: 25 took up to 13 ms)
local TOPUP_RESTARTS = 5        -- a part begun again this often, the scans changing under it, and the top-up ends there
local NO_FILTERS = { choices = {} }
local refreshFooter = nil       -- the trader's footer drawn again (InitializeFooter)

---One step of a top-up: a block of either scan read, or a few listings added, until the frame's share is used.
---@param job table TopUp's
---@param deadlineMs integer
---@return boolean finished
local function TopUpStep(job, deadlineMs)
    local record, kept, guildId = job.record, job.kept, job.guildId
    local function Over(why)
        if job.added > 0 then
            kept.topAt = job.at     -- (what it added was read then: review N2)
        end
        if why and job.added > 0 then
            GSL.Log("scan %s (%d): its top-up ended early: %s; %d listing(s) added to the scan kept by then", ScanUtils.Name(record, guildId), guildId, why, job.added)
        elseif why then
            GSL.Log("scan %s (%d): its top-up ended early: %s; nothing added", ScanUtils.Name(record, guildId), guildId, why)
        end
        return true
    end
    if Store.Traders()[guildId] ~= kept or not ScanUtils.Valid(kept) then
        return Over("the scan kept of the trader is another now")
    end
    if run and run.record == record then
        -- Its end tops the scan kept up, or takes its place (Finish): what this one added is held there already.
        return Over(job.added > 0 and "the scan stopped early was taken up again, its end does the rest" or nil)
    end
    if (kept.n or 0) ~= job.keptN or (record.n or 0) ~= job.readN then
        -- A search, a purchase or the daily pass changed either scan meanwhile: this part is matched again from the
        -- scans as they are (what was added is held by the scan kept by now).
        job.restarts = job.restarts + 1
        if job.restarts > TOPUP_RESTARTS then
            return Over("either scan kept changing under it")
        end
        job.keptN, job.readN, job.phase = kept.n or 0, record.n or 0, "names"
        job.rows, job.byItem, job.byKey, job.present = nil, nil, nil, nil
    end
    local R, dict = StoreUtils.ReadDigits, Store.Dict()
    while GetGameTimeMilliseconds() < deadlineMs do
        local phase = job.phase
        if phase == "names" then
            -- The scan kept's sellers by name, as a search reads them (Scan.IndexOf), and the scan stopped early's by place.
            job.sellerIndex, job.names = {}, {}
            ScanUtils.EachSeller(kept, function(place, name) job.sellerIndex[name] = place end)
            ScanUtils.EachSeller(record, function(place, name) job.names[place] = name end)
            -- Parts by the item's place, so an item's listings are matched together: about TOPUP_PART listings a part,
            -- worked out once (a restart keeps them, so no item falls between two parts). (Review R2: a count of every
            -- item read and a sort of them was one unit of up to 17 console-ms for 6,000 listings read.)
            job.nParts = job.nParts or math.max(1, math.ceil((record.n or 0) / TOPUP_PART))
            job.phase, job.b = "rows", 1
        elseif phase == "rows" then
            if job.b == 1 and not job.rows then
                job.rows, job.byItem, job.byKey, job.keyOf, job.present = {}, {}, {}, {}, {}
            end
            local part, block = job.p - 1, record.blocks[job.b]
            if block then
                StoreUtils.EachSale(block, function(item, stack, price, expiry, seller)
                    if item % job.nParts ~= part then
                        return
                    end
                    local key = job.keyOf[item]
                    if key == nil then
                        key = StoreUtils.KeyOfItem(dict[item] or "") or false
                        job.keyOf[item] = key
                    end
                    if not key then
                        job.unnamed = (job.unnamed or 0) + 1
                        return
                    end
                    local sellerName = seller > 0 and job.names[seller] or nil
                    local row = { item = item, key = key, text = dict[item], stack = stack, price = price, expiry = expiry, sellerName = sellerName,
                        seller = sellerName and (job.sellerIndex[sellerName] or -1) or 0 }
                    -- By the item's key, at every place the scan kept may name it by (one key is held under a text for
                    -- each quality and name it was met with: Scan.ItemPlaces, as Scan.Bought and Scan.Went look it up;
                    -- review S2: by place alone, a listing named under another text was added twice).
                    local list = job.byKey[key]
                    if not list then
                        list = {}
                        job.byKey[key] = list
                        job.byItem[item] = list
                        for _, place in ipairs(Scan.ItemPlaces(kept, key)) do
                            job.byItem[place] = list
                        end
                    end
                    list[#list + 1] = row
                    job.rows[#job.rows + 1] = row
                end, record.t0)
                job.b = job.b + 1
            else
                job.phase, job.b = "match", 1
            end
        elseif phase == "match" then
            local block = kept.blocks[job.b]
            if block then
                -- One block at a time, through the search's own matching (rows marked `used` where the scan kept holds them).
                job.one[1] = block
                GSL.SearchUtils.Compare(job.one, job.byItem, nil, NO_FILTERS, job.at, nil, kept.t0, GoneUtils.TOLERANCE_S)
                for q = 1, #block - 14, 15 do
                    local item = R(block, q, 3)
                    if job.byItem[item] then
                        job.present[item] = true
                    end
                end
                job.b = job.b + 1
            else
                local used = 0
                for _, row in ipairs(job.rows) do
                    used = used + (row.used and 1 or 0)
                end
                job.partHeld = used - (job.partAdded or 0)
                job.phase, job.r = "add", 1
            end
        elseif phase == "add" then
            local slice = {}
            while job.rows[job.r] and #slice < TOPUP_ADD do
                local row = job.rows[job.r]
                if not row.used then
                    -- Under its own place (Scan.Add's row.item); a place the scan kept does not name yet is one item more there.
                    if not job.present[row.item] and not job.named[row.item] then
                        row.newPlace, job.named[row.item] = true, true
                    end
                    slice[#slice + 1] = row
                end
                job.r = job.r + 1
            end
            if #slice > 0 then
                -- Its time first, saved with the first listings added (Scan.Add asks for a save): a top-up ended at any
                -- point (a UI reload, an error in a step, its job ended early) leaves what it added counted as new by
                -- the next whole scan (GoneUtils' Compare; second review G-S1).
                kept.topAt = job.at
                local added = Scan.Add(guildId, slice, job.itemIndex, job.sellerIndex, "addedByTopUp")
                job.added, job.partAdded = job.added + added, (job.partAdded or 0) + added
                job.keptN = kept.n or 0
            end
            if not job.rows[job.r] then
                job.held = job.held + job.partHeld
                job.p, job.partAdded, job.rows, job.byItem, job.byKey, job.present = job.p + 1, nil, nil, nil, nil, nil
                job.phase, job.b = job.p <= job.nParts and "rows" or "done", 1
            end
        else
            kept.topAt = job.at
            AskSave()
            local now = GetTimeStamp()
            GSL.Log("scan %s (%d): topped up: %d listing(s) it read added to the scan kept of %s, %d held there already; it stopped before page %d, %d page(s) read%s%s; the scan kept holds %s",
                ScanUtils.Name(record, guildId), guildId, job.added, QueryUtils.Ago(math.max(0, now - (kept.at or now))), job.held, job.page, job.page - 1,
                job.restarts > 0 and GSL.Fmt("; matched again %d time(s), the scans changing meanwhile", job.restarts) or "",
                (job.unnamed or 0) > 0 and GSL.Fmt("; %d of no item named, left out", job.unnamed) or "", ScanUtils.Size(kept))
            GSL.Count("traderScansToppedUp")
            if lastEnd and lastEnd == job.lastEnd then
                lastEnd.text = lastEnd.text .. GSL.Fmt(" %d listing(s) it read were new to the scan kept and are added to it; it held %d already.", job.added, job.held)
            end
            if refreshFooter then
                refreshFooter()
            end
            return true
        end
    end
    return false
end

---A scan read newest first, stopped early and not kept: what it read that the scan kept lacks goes into the scan kept,
---in steps on the add-on's queue (TopUpStep).
---@param guildId integer
---@param record GuildSalesLedgerTrader the scan stopped early
---@param kept GuildSalesLedgerTrader the scan kept of its trader
---@param at integer when it stopped: the top-up's time
---@param ended table lastEnd as the scan's end set it: its words grow by the top-up's
local function TopUp(guildId, record, kept, at, ended)
    GSL.Query.Enqueue({ label = "a scan's top-up", Step = TopUpStep, guildId = guildId, record = record, kept = kept, at = at, lastEnd = ended,
        page = (record.pages or 0) + 1, added = 0, held = 0, restarts = 0, p = 1, phase = "names", keptN = kept.n or 0, readN = record.n or 0, one = {},
        itemIndex = {}, named = {} })
end

---What the turning's last answer was (Finish keeps it on the run as `answer`, from DealsActions' turning: the page last
---asked, the game's outcome where the end came on an answer with no page in it, and whether the game said a page follows).
---@param answer table|nil
---@return string
local function AnswerText(answer)
    if not answer then
        return "the trader's search was gone at its end"
    end
    if answer.outcome == TRADING_HOUSE_SEARCH_OUTCOME_ALL_RESULTS_PURCHASED then
        return "a purchase emptied the page in hand (the game's \"all results purchased\"), which says nothing of the pages after it"
    end
    if answer.outcome == TRADING_HOUSE_SEARCH_OUTCOME_NO_RESULTS then
        return GSL.Fmt("page %d came back with nothing in it, the game saying %s", answer.page + 1, answer.more and "more follow" or "no page follows")
    end
    return GSL.Fmt("the game said no page follows page %d", answer.page + 1)
end

---The reader's OnEnd: the scan takes the place of the one kept, or not, and the player is told.
-- THE RULE (the one place it lives; the re-check of gsl-buyscan, F1). A scan is the whole store, kept as whole and
-- compared as whole, only on positive evidence that it read the whole of the add-on's own whole-store search (James,
-- 2026-12-08: "I think we just want to fix the underlying problem so it doesn't happen again", of a reading of about two
-- pages kept in place of a whole scan of 5,515 listings and compared with it). All of:
--   1. the search's token (SearchToken: the visit, the guild's store, the searches made other than by the reader's own
--      asks, the player's filters) the same as when it began, at every page (TakePage) and here at its end;
--   2. its pages taken in unbroken order from the page it began at (TakePage refuses any other);
--   3. the last page it TOOK said itself that no page follows it: the game's HasNextPage, read as that page was taken
--      (TakePage's `saidLast`). An answer with no listing in it is never a page taken (DealsActions' AfterPage and
--      OnSearchState end the turning on it): a page asked for that comes back empty after a page that said more follow,
--      or a page in hand a purchase emptied, ends a scan stopped early, whatever else holds.
-- Only a store that is truly empty is whole with no page taken: the scan began at the first page, its own search's
-- answer to it held no listing and said no page follows, and the token (1) says the search was its own, unfiltered and
-- unchanged. A scan taken up from one stopped early (Toggle's `resumed`) can claim only its own pages read so: those
-- before it are of an earlier search.
---@param ended table the run
---@param guildId integer
---@return string|nil why it is not shown whole; nil where it is
local function Unproven(ended, guildId)
    if ended.unproven then
        return ended.unproven
    end
    local now = SearchToken(guildId)
    if ended.token ~= nil and now ~= ended.token then
        return GSL.Fmt("the search changed under the scan after page %d: %s", (ended.highest or ended.firstPage) + 1, Changed(ended, now))
    end
    -- (The search read as the whole store on positive evidence, SearchActions' Search.Whole: never because its filters
    -- could not be read or were of a kind not known here. The re-check's F3.)
    local whole, notWhole = false, "the add-on's reading of searches is not loaded"
    if GSL.Search and GSL.Search.Whole then
        whole, notWhole = GSL.Search.Whole(guildId)
    end
    if not whole then
        return GSL.Fmt("the search it read is not known to be the whole store: %s (%s)", tostring(notWhole), now)
    end
    local taken, highest, answer = ended.taken or 0, ended.highest, ended.answer
    if taken < 1 or highest == nil then
        if ended.firstPage == 0 and answer and answer.outcome == TRADING_HOUSE_SEARCH_OUTCOME_NO_RESULTS and answer.page == 0 and not answer.more then
            return nil      -- (an empty store: see above)
        end
        if ended.firstPage > 0 then
            return GSL.Fmt("the resume took no page: %s", AnswerText(answer))
        end
        return GSL.Fmt("it took no page: %s", AnswerText(answer))
    end
    if highest + 1 - ended.firstPage ~= taken then
        return GSL.Fmt("its pages were not read in unbroken order (%d page(s) taken between page %d and page %d)", taken, ended.firstPage + 1, highest + 1)
    end
    if ended.saidLast ~= true then
        local held = ended.lastHeld or 0
        return GSL.Fmt("the last page taken, page %d, held %d listing(s)%s and the game said more follow; then %s", highest + 1, held,
            (held > 0 and held >= (ended.mostHeld or 0)) and ", a full page (as many as the fullest page of this scan)," or "", AnswerText(answer))
    end
    return nil
end

---The line of a scan the rule found whole (Unproven): its evidence, so a log shows the rule holding too (the re-check's F4).
---@param ended table the run
---@return string
local function WholeText(ended)
    if (ended.taken or 0) == 0 then
        return GSL.Fmt("whole: an empty store: page 1 of its own search came back with no listing and the game said no page follows; its own search, unchanged (%s)", tostring(ended.token))
    end
    return GSL.Fmt("whole: pages %d to %d taken in unbroken order, the last, page %d (%d listing(s)), said no page follows; its own search, unchanged (%s)%s", ended.firstPage + 1,
        ended.highest + 1, ended.highest + 1, ended.lastHeld or 0, tostring(ended.token), ended.firstPage > 0 and "; the pages before them read before it was taken up" or "")
end

---@param turning table DealsActions' turning
---@param outcome string what ended it
---@param _quiet boolean
---@param complete boolean the last page was read
local function Finish(turning, outcome, _quiet, complete)
    local ended = run
    run = nil
    local waiting = pauseFor
    pauseFor = nil
    if not ended then
        return
    end
    if ended.mem and ended.mem.paced then
        -- No longer under way for the collector's pacing: the next work begun with nothing else
        -- under way takes the heap as it begins (the review of the collector's pacing, F2). Every
        -- end comes here (DealsActions' EndTurning), first, before anything that could throw.
        ended.mem.paced.ended = true
    end
    local silent = endSilent
    endSilent = false
    if outcome == PAUSED then
        -- A purchase pauses the scan: the page turning ends, and nothing else does (James, 2026-12-08 about 17:55: "If I
        -- buy something, it should pause the scan, should let me buy it, and then the progress bar should just continue.
        -- I think right now it's rebuilding the table, and it's showing the blue bar, but I think it's fine to continue
        -- from where it left off."). Through 0.54.6 a pause ran the whole end below: the half read stamped `at = now`,
        -- kept where no scan of the trader was (his log of 0.54.3: THE PURPLE GANG), and "changed" or "replaced" and
        -- "scanned" told, so the Market's price list was let go and built anew (the blue bar, 11 to 13 s, three times) and
        -- its rows laid out afresh. Now the run is held as it stands (`stopped.run`): nothing is kept, stamped, told or
        -- settled; Scan.Resume goes on with this same run from the page reached (GoOn), and a pause that will not go on
        -- ends as a stop (Scan.EndPaused).
        local record = ended.record
        ended.turnedMs = (ended.turnedMs or 0) + math.max(0, GetGameTimeMilliseconds() - (turning.startedMs or GetGameTimeMilliseconds()))
        -- The unique ids of the page just read, for a page read again after a purchase off a page already read (gate S4:
        -- GoOn, TakePage's `reread`). One short string a listing of one page, held with the run while it is paused.
        local results, search = Results(), Search()
        local list = results and results.searchResultItemDataList
        local ids = {}
        if type(list) == "table" and search then
            for slot = 1, search:GetNumItemsOnPage() do
                local itemData = list[slot]
                if type(itemData) == "table" and itemData.itemUniqueId ~= nil then
                    ids[IdKey(itemData.itemUniqueId)] = true
                end
            end
        end
        ended.lastPageIds = ids
        ended.shifted = nil
        stopped = { guildId = ended.guildId, record = record, live = ended.live, run = ended, order = turning.order, pausedMs = GetGameTimeMilliseconds() }
        stopShort = false
        GSL.Log("scan %s (%d): paused for a purchase at page %d, %s read so far (%s); nothing kept, stamped or told until it goes on or ends; %s",
            ScanUtils.Name(record, ended.guildId), ended.guildId, record.pages + 1, ScanUtils.Size(record), tostring(pauseWhy or "a purchase"), GSL.MemText())
        pauseWhy = nil
        if waiting then
            GSL.SafeCall("ScanPaused", waiting, true)
        end
        return
    end
    pauseWhy = nil
    local record, guildId, now = ended.record, ended.guildId, GetTimeStamp()
    -- A scan taken up again that read no further page is as old as it was.
    if record.pages > ended.firstPage or record.at == 0 then
        record.at = now
    end
    -- Whole only on positive evidence (Unproven, the one place the rule lives): else it ends as a scan stopped early,
    -- never done, never compared as whole, never kept in place of a larger whole scan, and it tops no scan up. Every end
    -- the reader calls complete comes here (DealsActions: TurnPage's last page, and an answer with no page in it), and so
    -- does every stop the rule's evidence made (TakePage's `unproven`): one line each, of the evidence that failed or held.
    if complete == true then
        local search = Search()
        ended.answer = search and { outcome = turning.answer, page = turning.wanted or 0, more = search:HasNextPage() } or nil
    end
    local why = (complete == true or ended.unproven ~= nil) and Unproven(ended, guildId) or nil
    record.done = complete == true and why == nil
    if why then
        ended.unproven = why
        outcome = "stopped: not the whole store: " .. why
        GSL.Log("scan %s (%d): ends as a scan stopped early, not as the whole store: %s", ScanUtils.Name(record, guildId), guildId, why)
    elseif record.done then
        GSL.Log("scan %s (%d): %s", ScanUtils.Name(record, guildId), guildId, WholeText(ended))
    end
    -- A resume that took no page (the page due no longer exists, or came back empty: the re-check's F2) ends the resume:
    -- the scan stopped early stays as it was (not stamped above, its seams as they were), and is not taken up again
    -- (`spent`, Resumable): the next scan here, a press or an arrival, begins at the first page.
    if complete == true and ended.firstPage > 0 and (ended.taken or 0) == 0 then
        spent[guildId] = record
        if ended.was then
            record.by, record.seams = ended.was.by, ended.was.seams
        end
        GSL.Log("scan %s (%d): the resume at page %d took no page: the scan stopped early stays as it was, %s, and is not taken up again; the next scan here begins at page 1",
            ScanUtils.Name(record, guildId), guildId, ended.firstPage + 1, ScanUtils.Size(record))
    end
    if record.done then
        -- (What a scan under way keeps of its order and its new listings serves a taking up again: a whole scan needs none of it.)
        record.order, record.since, record.fresh, record.seen = nil, nil, nil, nil
    end
    -- Stopped early with something read: it can be taken up again (Resumable), the deals its pages held with it (Scan.Live).
    stopped = (not record.done and record.pages > 0) and { guildId = guildId, record = record, live = ended.live } or nil
    -- A stop for something done from a row of the Market puts one short line on screen at most, never the scan's long
    -- word (James, 2026-12-07, of a purchase during a scan: "I immediately bought it and then just resumed"). A purchase
    -- (Scan.Pause) takes the scan up again by itself: nothing of the stop, one line as it goes on (Scan.Resume). A search
    -- at the trader (Scan.Stop(true)): one line of where Resume Scan takes it up.
    local goingOn = outcome == PAUSED and stopped ~= nil
    local short = stopShort and stopped ~= nil
    stopShort = false
    -- The purchase that waited for the scan (Scan.Pause), told as soon as it can be taken up again: whether it stopped
    -- for the purchase, or ended otherwise.
    if waiting then
        GSL.SafeCall("ScanPaused", waiting, outcome == PAUSED and stopped ~= nil)
    end
    local traders = Store.Traders()
    local old = traders[guildId]
    if not ScanUtils.Valid(old) then
        old = nil
    end
    local kept = ScanUtils.Keeps(record, old)
    -- Read newest first, stopped early and not kept: it tops the scan kept up (TopUp, above). Not where the Market stopped
    -- it for something done from a row (a purchase, `goingOn`: it goes on by itself; a search at the trader, `short`: the
    -- handoff is under way over the Market's rows, and its listings go in with the scan's next end). Nor where a pause
    -- ended as a stop (PAUSED_END, gate R1): a reading that was held is kept apart as a scan stopped early, for Resume
    -- Scan, and the whole scan kept stands as it was.
    local topUp = not kept and not goingOn and not short and outcome ~= PAUSED_END and not ended.unproven and old ~= nil and old ~= record and record.order == ORDER_NEWEST and (record.n or 0) > 0
        and ScanUtils.IsPacked(old) and ScanUtils.IsPacked(record)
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
            -- Named in the log, a line each (field: James's scan of Five Finger Discounts went for room and no line named it).
            GSL.Log("scan %s: dropped to make room: %s (%d), scanned %s", ScanUtils.Name(record, guildId), droppedNames[#droppedNames], otherId,
                traders[otherId].at and QueryUtils.Ago(math.max(0, now - traders[otherId].at)) or "at a time not kept")
            -- When it was scanned stays known (the trader's footer: never `never` for a trader that was scanned).
            Store.SetScanDropped(otherId, traders[otherId].at)
            traders[otherId] = nil
        end
        AskSave()
        if old == record then
            -- Taken up again, the scan kept grew where it lay: what it was before is not to be had. (Which trader, and the
            -- scans dropped for room on the way: the maintained Market store marks their items, verify-4 FOR THE BUILDER 3.)
            Tell("changed", { guildId = guildId, why = 1, dropped = dropped })
        else
            -- One scan took another's place (or came new): what was worked out from the scans is
            -- put right for the items of those that left and came, not read anew.
            Tell("replaced", { guildId = guildId, old = old, dropped = dropped, base = comparison and base or nil })
        end
    end
    -- The traders here, read again as the scan ends (gsl-scansview): its line after the scan's own word, counting this scan.
    local hereOk, hereNow = GSL.SafeCall("ScanHere", Scan.ReadHere, now)
    local hereLine = hereOk and type(hereNow) == "table" and hereNow.line or nil
    -- A scan not kept changed nothing of what is kept: nothing is told.
    local name = ScanUtils.Name(record, guildId)
    local text = GSL.Fmt("%s: %s; %s.", name, outcome, ScanUtils.KeptText(record, old, kept, now, topUp))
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
        ScanUtils.Size(record), ScanUtils.ItemCount(record), ScanUtils.SellerCount(record), ended.skipped, math.floor(((ended.turnedMs or 0) + GetGameTimeMilliseconds() - turning.startedMs) / 1000),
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
    if (ended.boughtSkipped or 0) > 0 then
        GSL.Log("scan %s: %d listing(s) bought during this scan: skipped where a page still held them", name, ended.boughtSkipped)
    end
    if (ended.said or 0) > 0 then
        GSL.Log("scan %s: %d listing(s) had a value past what the packed form holds (the first: its %s): kept at the limit, or left out where the item could not be named", name, ended.said, tostring(ended.saidField))
    end
    pacedOf[name] = ended.mem and ended.mem.paced     -- (for its settled line: Scan.Settle)
    -- An alert is gone in seconds: the Status row and /gsl status keep how the last scan ended.
    lastEnd = { text = text, at = now }
    if topUp then
        TopUp(guildId, record, old, now, lastEnd)
    end
    -- Told whoever stopped it: that the listings read are kept is the news. A stop for a row of the Market: one short line at most.
    if goingOn then
        GSL.Log("scan %s: it goes on by itself once the purchase is answered: nothing said on screen of the stop", name)
        lastEnd.text = text .. GSL.Fmt(" It goes on at page %d.", record.pages + 1)
    elseif short then
        lastEnd.text = text .. GSL.Fmt(" Resume Scan takes it up at page %d for the next %d minutes.", record.pages + 1, RESUME_S / 60)
        Alert(GSL.Fmt("Guild Sales Ledger: scan stopped at page %d: Resume Scan takes it up.", record.pages + 1))
    else
        if stopped then
            text = text .. GSL.Fmt(" Resume Scan takes it up at page %d for the next %d minutes.", record.pages + 1, RESUME_S / 60)
        end
        -- (Not where whoever ended it has said why on screen: Scan.EndPaused's `silent`.)
        if not silent then
            Alert("Guild Sales Ledger: " .. text)
            if hereLine then
                Alert("Guild Sales Ledger: " .. hereLine)
            end
        end
    end
    if hereLine then
        GSL.Log("scan %s: here: %s", name, hereLine)
    end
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
    NextPage = NextPage,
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

---The scan paused for a purchase (Finish's PAUSED) goes on: the same run, from the page it reached, its bar, its deals
---and what went so far as they stood; nothing is told (the Scans' row, the footer and the bar stood for it while it was
---paused: Current), so the Market's price list, its rows, their order and the cursor stand. The time it stood paused is not counted in its
---estimate of the time left.
---@param by string what takes it up, for the log
---@return boolean going on
local function GoOn(by)
    local held = stopped
    local again = held.run
    local record, guildId = again.record, again.guildId
    -- Only onto the search it was reading (gate R1; James, 2026-12-08, of a kept scan replaced by a partial and compared
    -- with it: "It's definitely some sort of corrupt scan"). Asked here, at the going on, whoever calls it (Scan.Resume,
    -- Toggle, Buy's Carry, the scan on arrival); where it differs, the pause ends as a stop and what was read is kept as a
    -- scan stopped early (Scan.EndPaused): never done, never compared as whole, never in place of a larger whole scan.
    local differs = Differs(again)
    if differs then
        GSL.Log("scan %s (%d): does not go on at page %d after the pause (%s): %s; the pause ends as a stop", ScanUtils.Name(record, guildId), guildId, again.nextPage + 1, tostring(by), differs)
        Scan.EndPaused(differs, false)
        return false
    end
    local nowMs = GetGameTimeMilliseconds()
    stopped = nil
    run = again
    again.live = held.live
    again.startedMs = (again.startedMs or nowMs) + math.max(0, nowMs - (held.pausedMs or nowMs))
    if again.mem then
        again.mem.paced = { scan = true }
        GSL.Query.PaceCollector(again.mem.paced)
    end
    -- A purchase off a page this scan had read (gate S4): the trader drops the listing and every listing after it moves up
    -- a place, so the first listing of the page due now ends the page read last. The scan goes on at the page due, as
    -- ever; then the page read last is asked for again and only what it did not hold is taken (TakePage's `reread`,
    -- NextPage), and it goes on after the page due.
    local from = again.nextPage
    local reread = ((again.shifted or 0) > 0 and again.lastPageIds and from >= 1) and { page = from - 1, after = from, ids = again.lastPageIds } or nil
    again.reread = reread
    if not Deals.TurnPages(reader, from, held.order) then
        if again.mem then
            again.mem.paced.ended = true
        end
        again.reread = nil
        run, stopped = nil, held
        GSL.Log("scan %s (%d): does not go on at page %d: the trader's results are not there to turn (%s); it stays paused", ScanUtils.Name(record, guildId), guildId,
            again.nextPage + 1, tostring(by))
        return false
    end
    held.run = nil
    again.wentOn = true
    -- (Its search checked above, the same query: where it was made again meanwhile, the add-on's own whole-store search
    -- after a search of the item's (BuyActions' WholeStore), the token is taken anew here, and from here on it holds.)
    if again.token ~= SearchToken(guildId) then
        GSL.Log("scan %s (%d): its search was made again while it was paused (%s, was %s): the same query; read on from here", ScanUtils.Name(record, guildId), guildId, SearchToken(guildId), tostring(again.token))
        again.token, again.epoch = SearchToken(guildId), searchEpoch
    end
    again.shifted, again.lastPageIds = nil, nil
    GSL.Count("traderScansResumed")
    GSL.Log("scan %s (%d): goes on at page %d after the pause, %s read before (%s); the same run, nothing kept, stamped or told at the pause%s; %s",
        ScanUtils.Name(record, guildId), guildId, from + 1, ScanUtils.Size(record), tostring(by),
        reread and GSL.Fmt("; page %d to be read again after it, a listing bought off a page already read having moved the rest up a place", from) or "", GSL.MemText())
    -- (Nothing told, "begun" neither: the Scans' row, the footer and the bar stood for it while paused, Current.)
    if run then
        Alert(GSL.Fmt("Guild Sales Ledger: the scan goes on at page %d.", again.nextPage + 1))
    end
    return true
end

---The Scan Trader button: begin a scan of the search the results list holds; pressed during one, stop it.
---@param by string|nil what began it, for the log (the scan on arrival); anything else (a keybind's or a timer's own argument) is the button
---@param goingOn boolean|nil (Scan.Resume) the scan stopped for something done from the Market goes on: one short line on screen
local function Toggle(by, goingOn)
    -- With the Ledger button on the same face button held, the log is to say which of the two a
    -- press or a hold set off, and when (the user, 2026-12-05: "the triggering was not correct").
    -- The scan on arrival says it is that, not a button (plan.md chunk 3's open item: through 0.46.0 it said
    -- "the Scan Trader button" though nothing was pressed, and a press of his read the same).
    GSL.Log("scan: %s at %d ms (%s)", type(by) == "string" and by or "the Scan Trader button", GetGameTimeMilliseconds(), (run or reading) and "stops it" or "begins")
    if run or reading then
        Deals.StopTurning("stopped")
        return
    end
    if Deals.IsTurning() then
        GSL.Log("scan: none begins: the add-on is turning the trader's pages already")
        return
    end
    -- A scan paused for a purchase at this trader goes on (the same run); paused at another, it ends as a stop first.
    if stopped and stopped.run then
        if stopped.guildId == TraderGuild() then
            if GoOn(type(by) == "string" and by or "the Scan Trader button") or (stopped and stopped.run) then
                return
            end
            -- (Not onto the search in hand: GoOn ended the pause as a stop, and the press goes on as any press does.)
        else
            Scan.EndPaused("another trader's scan begins", true)
        end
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
    local order = NewestFirst()
    local early = StoppedEarly(guildId, GetTimeStamp())
    if early and early.order ~= ORDER_NEWEST then
        GSL.Log("scan %s (%d): the scan stopped early at page %d was read in the trader's own order, not newest first: it is not taken up, and this scan begins at the first page",
            ScanUtils.Name(early, guildId), guildId, early.pages + 1)
    end
    local resumed = Resumable(guildId, GetTimeStamp())
    if resumed then
        local itemIndex, sellerIndex = IndexOf(resumed)
        local was = { by = resumed.by, seams = resumed.seams }      -- (as it stood: a resume that takes no page leaves it so, Finish)
        resumed.by = nil        -- it grows again: what it takes is worked out anew when it ends
        resumed.seams = (resumed.seams or 0) + 1
        run = { guildId = guildId, record = resumed, itemIndex = itemIndex, sellerIndex = sellerIndex, newSellers = {}, nextPage = resumed.pages, firstPage = resumed.pages, skipped = 0,
            expected = ScanUtils.Valid(resumed.base) and resumed.base.n or nil, goneWhy = "resumed", was = was }
        -- The deals its pages held before it stopped go on with it (James, 2026-12-07: "I tried to go back to resume the
        -- scan, and then the item was missing"; his log: taken up at page 11, the Market then held "1 row(s) of 1
        -- deal(s) passed", the deals of pages 1-10 gone). Kept in memory with the scan stopped (Finish), never saved.
        run.live = stopped and stopped.record == resumed and stopped.live or nil
        -- The ids bought in this scan before it ended while paused, at this visit (gate N1): still skipped.
        if boughtHeld and boughtHeld.guildId == guildId and boughtHeld.visit == Scan.Visit() then
            run.bought, run.boughtN = boughtHeld.bought, boughtHeld.boughtN
        end
        boughtHeld = nil
        GSL.Count("traderScansResumed")
        GSL.Log("scan %s (%d) taken up at page %d, %s read before, %d deal(s) of its pages carried; %s", ScanUtils.Name(resumed, guildId), guildId, resumed.pages + 1, ScanUtils.Size(resumed),
            run.live and #run.live.listings or 0, GSL.MemText())
        if goingOn == true then
            Alert(GSL.Fmt("Guild Sales Ledger: the scan goes on at page %d.", resumed.pages + 1))
        else
            Alert(GSL.Fmt("Guild Sales Ledger: taking the scan of %s up at page %d (%s read before). Back stops it and keeps what was read.", ScanUtils.Name(resumed, guildId),
                resumed.pages + 1, ScanUtils.Size(resumed)))
        end
    else
        -- How big the store was when it was last read whole: what the progress bar goes by.
        local old = Store.Traders()[guildId]
        local expected = nil
        if ScanUtils.Valid(old) then
            expected = old.done and old.n or (ScanUtils.Valid(old.base) and old.base.n or nil)
        end
        run = { guildId = guildId, record = ScanUtils.NewRecord(name, GetTimeStamp()), itemIndex = {}, sellerIndex = {}, newSellers = {}, nextPage = 0, firstPage = 0, skipped = 0, expected = expected }
        boughtHeld = nil        -- (a scan from the first page reads what the trader says: gate N1)
        spent[guildId] = nil
        -- What went from the scan before is worked out page by page as well (gsl-livescan; James, 2026-12-07: "It would
        -- be cool to see sales within the guild, like inferred sales or cancellations"): against the scan Finish
        -- compares with, the one kept or the one it carries; none kept, nothing to compare with.
        -- Its one rule, ends falling page by page, holds only for a scan read newest first (livescan review S2):
        -- read in another order, nothing is listed as gone until the end, and the row says why.
        local before = ScanUtils.Valid(old) and (ScanUtils.Valid(old.base) and old.base or old) or nil
        if before and order then
            local ok, running, why = GSL.SafeCall("ScanLiveGoneBegin", GoneUtils.Running, before)
            run.gone, run.goneWhy = ok and running or nil, ok and why or "broken"
        else
            run.goneWhy = before and "order" or "first"
        end
        -- Read newest first, and new against the scan kept: listed after it was taken (none kept: every listing is new).
        run.record.order = order and ORDER_NEWEST or nil
        -- ("Taken" is when that scan began, its t0: read newest first, a listing put up after its first page
        -- went in ahead of it and was never seen. Its end, `at`, only where no beginning is known.)
        run.record.since = ScanUtils.Valid(old) and ((old.t0 or 0) > 0 and old.t0 or (old.at or 0) > 0 and old.at) or nil
        run.record.fresh = 0
        GSL.Count("traderScans")
        GSL.Log("scan %s (%d) begun; %s", ScanUtils.Name(run.record, guildId), guildId, GSL.MemText())
        Alert(GSL.Fmt("Guild Sales Ledger: scanning %s from the first page. Back stops it and keeps what was read.", ScanUtils.Name(run.record, guildId)))
    end
    run.startedMs = GetGameTimeMilliseconds()
    -- The search this scan reads (gate R1): the visit and its token, against which a pause goes on (GoOn) and a scan that
    -- went on after one is called whole (TakePage, Finish).
    run.visit, run.token, run.epoch = Scan.Visit(), SearchToken(guildId), searchEpoch
    run.poolBegun = (GSL.PoolMb())
    -- What the scan's listings are new against, said as it begins (field, 0.43.1: at Five Finger Discounts the
    -- bar stayed green the whole scan, no scan of that trader being kept, and nothing said why).
    local since = run.record.since
    if since then
        local kept = Store.Traders()[guildId]
        local keptAt = ScanUtils.Valid(kept) and kept ~= run.record and kept.at or since
        GSL.Log("scan %s: new against the scan kept of %s (began %s)", ScanUtils.Name(run.record, guildId), QueryUtils.Ago(math.max(0, GetTimeStamp() - keptAt)), ScanUtils.UtcText(since))
    else
        GSL.Log("scan %s: no scan of this trader kept: every listing is new, the bar all green", ScanUtils.Name(run.record, guildId))
    end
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
    if not Deals.TurnPages(reader, run.firstPage, order) then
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
        Tell("changed", { guildId = guildId, why = 2 })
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

-- ---------------------------------------------------------------- Scan Trader with no search up
-- On the trader's Browse tab (its filters, before any search): the owner, 2026-12-07, presses
-- Scan Trader after "a blank search, which is just sorted by cheapest first"; the plan asks the
-- scan to start whether or not he searched first. The button there makes that search itself, the
-- Browse tab's own Search (EnterBrowseResults: his filters, his order), and the scan begins from
-- its results once they are up, as a press on them would. Only with nothing set: a scan is of the
-- whole store, and a search with filters is read with Read Search instead. The left stick: the
-- third face button there is the game's Guild where the player has more than one store to pick
-- (ZO_GamepadTradingHouse_BaseList:AddGuildChangeKeybindDescriptor), and the stick is free.
local BROWSE_KEY = "UI_SHORTCUT_LEFT_STICK"
local BROWSE_WAIT_MS = 30000    -- a search made for a scan that has not come by then begins none
local browseAsked = nil         -- when Scan Trader on the Browse tab made its search (game ms); nil: none awaited
local browseThen = nil          -- what follows that search: Toggle (a scan), or the Market alone (ArrivalMarket, below)
local browseDue = nil           -- that search has come and what follows it is a moment away (OnBrowseSearch): its token; nil: nothing due

---@return string|nil the filters set on the Browse tab, in words; nil: nothing set
local function BrowseFilters()
    if GSL.Search then
        return GSL.Search.FiltersSet()
    end
    return "filters not read"
end

---The Browse tab's filters back to nothing set, by the tab's own Reset Search: the button the game puts on that tab
---(ZO_GamepadTradingHouse_Browse:ResetSearch, tradinghouse_browse_gamepad.lua:103-109 and 375-384: every search
---feature to its default, the tab's list rebuilt, the search's data reset and a request held back given up). Under
---pcall; read again after.
---@return boolean cleared nothing is set now
---@return string|nil why not
local function ClearBrowseFilters()
    local browse = rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE")
    if type(browse) ~= "table" or type(browse.ResetSearch) ~= "function" then
        return false, "the game's Browse tab is not there"
    end
    local ok, err = pcall(browse.ResetSearch, browse)
    if not ok then
        return false, "its Reset Search failed: " .. tostring(err)
    end
    local still = BrowseFilters()
    if still then
        return false, "they read as set still (" .. tostring(still) .. ")"
    end
    return true, nil
end

---Make the Browse tab's own Search (his filters, his order), and once its results are up, `thenWhat`.
---@param thenWhat function
---@param say fun(askedMs: integer) the log's line of it, said before the search is asked for
---@return boolean asked
local function BrowseSearch(thenWhat, say)
    local tradingHouse = rawget(_G, "TRADING_HOUSE_GAMEPAD")
    if type(tradingHouse) ~= "table" or type(tradingHouse.EnterBrowseResults) ~= "function" then
        return false
    end
    browseAsked, browseThen = GetGameTimeMilliseconds(), thenWhat
    say(browseAsked)
    tradingHouse:EnterBrowseResults()
    return true
end

local function ScanFromBrowse()
    if run or reading or Deals.IsTurning() or browseAsked then
        return
    end
    local filters = BrowseFilters()
    if filters then
        Alert(GSL.Fmt("Guild Sales Ledger: the Browse tab has filters set (%s): a scan is of the whole store. Reset Search for a scan, or Search and then Read Search.", filters))
        return
    end
    BrowseSearch(Toggle, function(askedMs)
        GSL.Log("scan: Scan Trader on the Browse tab at %d ms: your search with nothing set is made first, the scan begins from its results", askedMs)
    end)
end

---The search's own "OnSearchStateChanged": the search Scan Trader made on the Browse tab has come.
local function OnBrowseSearch(searchState, outcome)
    if not browseAsked or searchState == TRADING_HOUSE_SEARCH_STATE_WAITING then
        return
    end
    local asked, thenWhat = browseAsked, browseThen or Toggle
    browseAsked, browseThen = nil, nil
    if searchState ~= TRADING_HOUSE_SEARCH_STATE_COMPLETE or outcome ~= TRADING_HOUSE_SEARCH_OUTCOME_HAS_RESULTS or GetGameTimeMilliseconds() - asked > BROWSE_WAIT_MS then
        GSL.Log("scan: the search Scan Trader made on the Browse tab came to nothing (state %s, outcome %s): no scan", tostring(searchState), tostring(outcome))
        return
    end
    -- A moment on: the trader's screen puts its results up on the same word. This listener, tied to the search at the
    -- add-on's load, runs before the game's own (tied at the first trader opened, tradinghouse_gamepad.lua:522), so
    -- what follows waits until the results list has been filled.
    -- (Dropped meanwhile, Scan.DropArrival or the trader left: the token is no longer this one, and nothing follows.)
    local due = {}
    browseDue = due
    zo_callLater(GSL.Guard("ScanToggle", function()
        if browseDue ~= due then
            return
        end
        browseDue = nil
        thenWhat()
    end), 100)
end

-- The game makes the Browse tab's object at the first trader opened in a UI load, not as the UI loads
-- (ZO_GamepadTradingHouse:OpenTradingHouse -> PerformDeferredInitialization -> InitializeLists,
-- tradinghouse_gamepad.lua:484-499, 19-31); the search object is there from the start (tradinghouse_shared.lua:582).
-- So the search's word is heard from the add-on's load, and Scan Trader goes on the Browse tab as the trader's screen
-- first shows. (Field, 0.46.0: tied together and tried at load only, every load line said "no Browse tab to put Scan
-- Trader on", and the scan on arrival's search came with nothing to hear it: James, 2026-12-07, "it seems like our
-- addon is automatically submitting the empty search, which is good, but it's not actually starting the scan, and
-- it's not actually opening up our market page either"; console.log 20437-20441.)
local browseButton = nil        -- what became of Scan Trader on the Browse tab once tried with the tab there; nil: not yet

---Scan Trader on the Browse tab's own keybind group, once, as on the results list (Deals.AddButtons).
---@return string|nil what became of it; nil: the game has not made the Browse tab yet
local function AddBrowseButton()
    local browse = rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE")
    local group = type(browse) == "table" and browse.keybindStripDescriptor or nil
    if type(group) ~= "table" then
        return nil
    end
    for _, descriptor in ipairs(group) do
        if descriptor.keybind == BROWSE_KEY then
            return BROWSE_KEY .. " is taken on the Browse tab"
        end
    end
    local onStrip = KEYBIND_STRIP.HasKeybindButtonGroup and KEYBIND_STRIP:HasKeybindButtonGroup(group)
    if onStrip then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(group)
    end
    group[#group + 1] = { name = "Scan Trader", keybind = BROWSE_KEY, alignment = KEYBIND_STRIP_ALIGN_LEFT, callback = GSL.Guard("ScanFromBrowse", ScanFromBrowse),
        visible = function() return browseAsked == nil and not (run or reading or Deals.IsTurning()) and not (GSL.Handoff ~= nil and GSL.Handoff.Returning()) end }
    if onStrip then
        KEYBIND_STRIP:AddKeybindButtonGroup(group)
    end
    return "Scan Trader put on the Browse tab (" .. BROWSE_KEY .. ")"
end

---Hear the search from the add-on's load; put Scan Trader on the Browse tab as the trader's screen shows, once the
---game has made that tab.
---@return string what became of it, for the state line
local function InitializeBrowse()
    local search, scene = Search(), rawget(_G, "TRADING_HOUSE_GAMEPAD_SCENE")
    if not search then
        return "no trader's search to hear: no Scan Trader on the Browse tab, no scan on arrival"
    end
    search:RegisterCallback("OnSearchStateChanged", GSL.Guard("ScanBrowseSearch", OnBrowseSearch))
    browseButton = AddBrowseButton()
    if browseButton then
        return browseButton
    end
    if not (scene and scene.RegisterCallback) then
        return "no trader's scene: no Scan Trader on the Browse tab"
    end
    scene:RegisterCallback("StateChange", GSL.Guard("ScanBrowseButton", function(_oldState, newState)
        if newState == SCENE_SHOWING and not browseButton then
            browseButton = AddBrowseButton()
            if browseButton then
                GSL.Log("scan: %s, its tab made by the game at the first trader opened", browseButton)
            end
        end
    end))
    return "Scan Trader on the Browse tab when the first trader opens"
end

-- ---------------------------------------------------------------- Scan on arrival
-- James, 2026-12-07: "when I click on a trader, I think we want to open our own market and start a scan
-- automatically"; "I think it's fine to rescan even if we scanned it recently, as long as it's clear that we
-- already scanned it recently"; "Maybe, if it is our own guild, then we don't automatically start a scan for
-- now." Talking to a trader of a guild he is not in makes the Browse tab's own Search (his filters, his order)
-- and scans the store from its results, as Scan Trader on the Browse tab does: newest first, the Market up over
-- it; the trader's footer says when it was last scanned (LAST SCANNED ..., scanning now), and the arrival's log
-- line says it too. Back out of the Market stops the
-- scan and leaves the trader's own results on the page the scan was reading, his order the search's again
-- (Table.BackAtTrader, DealsActions' EndTurning). A guild he is a member of begins nothing: a banker's store lists his guilds' stores only, and a
-- kiosk of his own guild is his; the game asks the same of the store open to say "not a guild member" on its
-- Listings and Sell tabs (IsPlayerInGuild(GetSelectedTradingHouseGuildId()): tradinghouse_listings_gamepad.lua:
-- 120-122, tradinghouse_sell_gamepad.lua:53-59). The setting Scan on arrival (on by default) turns it off.
-- With add-on memory where Scan Trader begins no scan, none begins: the Market goes up over his search alone,
-- and the log alone says why (nothing stands under the Market's strip of tabs: gsl-tidy). Filters left on the Browse tab are cleared first, as its Reset Search clears them, so the scan is of the whole
-- store (gsl-ux, 2026-12-08; through 0.50.1 none began, an alert said why).
-- When: the game's own listener of EVENT_OPEN_TRADING_HOUSE shows the trader's scene (tradinghouse_shared.lua:
-- 84-91), and the store's guild is selected as it begins to show (tradinghouse_gamepad.lua:529-531). Whether
-- that listener runs before this add-on's, and whether the scene is shown by then, is the game's to say: so the
-- store's opening is followed until its scene is shown (SCENE_SHOWN), for ARRIVAL_SHOWN_MS at most, and the scan
-- on arrival begins ARRIVAL_DELAY_MS on, the Browse tab up by then. One a visit: the scene shown again in the
-- same visit (back from a screen over it) begins nothing.
local ARRIVAL_SHOWN_MS = 3000
local ARRIVAL_DELAY_MS = 250
local ARRIVAL_POLL_MS = 100
local openedMs = nil            -- when the guild store was opened, until its scene is shown (game ms); nil: no visit awaits it
local visit = 0                 -- the guild store's openings, counted: a visit's own number, carried to its scan on arrival
local visitOpen = false         -- a guild store is open (EVENT_OPEN_TRADING_HOUSE until EVENT_CLOSE_TRADING_HOUSE)

---@return integer the guild store's openings this UI load, counted: the visit under way's own number (a scan's search
---is of one visit: SearchToken, gate R1)
function Scan.Visit()
    return visit
end

---@return table when the trader was last scanned: { at (nil: never), early (it stopped before the last page), dropped (its scan is kept no longer) }
local function LastScanned(guildId)
    local record = Scan.Record(guildId)
    if record and record.at then
        return { at = record.at, early = not record.done, record = record }
    end
    local droppedAt = Store.ScanDroppedAt(guildId)
    return { at = droppedAt, dropped = droppedAt ~= nil }
end

---@return string "Last scanned 12 min ago" (", stopped early"); with no scan kept, what the bar's green is then:
---"Never scanned here: every listing is new", "Last scanned 3 d ago, no longer kept: every listing is new"
local function LastScannedWords(last, now)
    if not last.at then
        return "Never scanned here: every listing is new"
    end
    local ago = "Last scanned " .. QueryUtils.Ago(math.max(0, now - last.at))
    if last.dropped then
        return ago .. ", no longer kept: every listing is new"
    end
    return ago .. (last.early and ", stopped early" or "") .. (last.record and ScanUtils.TopUpText(last.record, now) or "")
end

---The Market alone over his search's results: no scan on arrival (add-on memory; the log says why).
local function ArrivalMarket()
    if not (GSL.Table and GSL.Table.OpenAtTrader) or GSL.Table.IsShowing() then
        return
    end
    local ok, opened, why = GSL.SafeCall("ArrivalMarketOpen", GSL.Table.OpenAtTrader, nil)
    if not (ok and opened) then
        GSL.Log("scan on arrival: the Market did not go up: %s", tostring(ok and why or opened))
    end
end

---The scan on arrival's own beginning, once his search's results are up: the Market first (up already over the
---Browse tab since 0.50.0, ArriveAtTrader; else over the results now), then a scan under it as
---Scan Trader's, said as the arrival's. (0.49.0. Through 0.48.0 the scan began first, read its first page, and the
---Market went up a quarter of a second on, as after a press: the trader's own page of results stood there meanwhile,
---console.log L22136-22140. James, 2026-12-07: "when I click on a trader, I think we want to open our own market and
---start a scan automatically". No press began this, so there is none to let run out.)
---It only begins: a scan already under way (his Scan Trader pressed in the moment since the results came) runs on,
---where the switch would have stopped it (autostart review, nit 2).
local function ArrivalScan()
    if run or reading then
        GSL.Log("scan on arrival: a scan is under way already (begun by a press): it runs on")
        return
    end
    if GSL.Fixed.scanMarket and GSL.Fixed.wideScreen then
        ArrivalMarket()
    end
    Toggle("the scan on arrival, no button pressed,")
end

---The trader's scene is up on a visit's first showing: begin the scan on arrival, or say why none begins.
---@param visitId integer the visit it is of: one closed meanwhile (or another begun) begins nothing
local function ArriveAtTrader(visitId)
    local scene = rawget(_G, "TRADING_HOUSE_GAMEPAD_SCENE")
    if visitId ~= visit or not visitOpen or not (scene and scene:IsShowing()) then
        GSL.Log("scan on arrival: the trader was left before its scan on arrival: no scan")
        return
    end
    local guildId, name = TraderGuild()
    if not guildId then
        GSL.Log("scan on arrival: the game names no guild for this store: no scan by itself")
        return
    end
    -- The buy list's confirmations for the listings on it here first, one after another; then this again (its scan).
    if GSL.Shortlist and GSL.Shortlist.First(guildId, function() ArriveAtTrader(visitId) end) then return end
    local label = GSL.Fmt("%s (%d)", name ~= "" and name or ("Guild " .. guildId), guildId)
    local function No(why)
        GSL.Log("scan on arrival: %s: no scan by itself: %s", label, why)
    end
    if GSL.state.savedVars.autoScan == false then
        return No("Scan on arrival is off in the settings")
    end
    local count, inGuild = rawget(_G, "GetNumTradingHouseGuilds"), rawget(_G, "IsPlayerInGuild")
    local stores = type(count) == "function" and count() or 0
    local member = type(inGuild) == "function" and inGuild(guildId) or OwnGuilds()[guildId] == true
    if member then
        return No(GSL.Fmt("you are a member of this guild (%d guild store(s) here)", stores))
    end
    if run or reading or Deals.IsTurning() or browseAsked or (GSL.Handoff ~= nil and GSL.Handoff.Returning()) then
        return No("a scan or a search of the add-on's is under way")
    end
    -- (He may have moved on in the moment since the screen came up: another tab, or a Search of his own.)
    local tradingHouse, search = rawget(_G, "TRADING_HOUSE_GAMEPAD"), Search()
    if type(tradingHouse) == "table" and type(tradingHouse.GetCurrentMode) == "function" and tradingHouse:GetCurrentMode() ~= ZO_TRADING_HOUSE_MODE_BROWSE then
        return No("the Browse tab is not the one up")
    end
    local results = Results()
    if (results and results:IsActive()) or (search and (search.waitingToSearch or search:GetSearchState() == TRADING_HOUSE_SEARCH_STATE_WAITING)) then
        return No("a search is up already, or asked for")
    end
    -- Filters left on the Browse tab (a name, a category, a quality: the last visit's search, or one a Market row handed
    -- over) are cleared before the scan, as the tab's own Reset Search clears them (gsl-ux; James, 2026-12-08 about
    -- 00:40: "Also, if I open a trader and there's a search query already in it, it should clear that out before
    -- starting the scan, because I sometimes get an error that there are already filters set and everything."; his log
    -- of 0.50.0, console.log L24312, "no scan by itself: the Browse tab has filters set (name \"Jejota\", category
    -- TradeMaterial3, Quality 3)"). Through 0.50.1 no scan began, and an alert said so.
    local filters = BrowseFilters()
    if filters then
        local cleared, why = ClearBrowseFilters()
        if not cleared then
            Alert(GSL.Fmt("Guild Sales Ledger: no scan on arrival: the Browse tab has filters set (%s), and they could not be cleared. Reset Search, then Scan Trader.", filters))
            return No(GSL.Fmt("the Browse tab has filters set (%s), not cleared: %s", filters, why))
        end
        GSL.Log("scan on arrival: %s: the Browse tab's filters (%s) cleared, as its Reset Search does, for a scan of the whole store", label, filters)
    end
    local last = LastScanned(guildId)
    local waiting = Scan.WaitText()
    -- The Market first, over the Browse tab, and the Browse tab's search made under it (0.50.0; James, 2026-12-07, of
    -- 0.49.0: "when I talked to a trader, it still performed the preliminary search while I was looking at the trader
    -- and not our market page."; through 0.49.0 the Market went up once that search's results had come). Where it
    -- does not go up there, it goes up over the results as before (ArrivalMarket again, from ArrivalScan).
    if GSL.Fixed.scanMarket and GSL.Fixed.wideScreen then
        ArrivalMarket()
    end
    if waiting then
        BrowseSearch(ArrivalMarket, function()
            No(GSL.Fmt("add-on memory is at %d MB; your search is made, the Market up over it; %s", math.floor(GSL.PoolMb() or 0), waiting))
        end)
        return
    end
    GSL.Count("arrivalScans")
    BrowseSearch(ArrivalScan, function()
        GSL.Log("scan on arrival: %s is a trader of a guild you are not in (%d guild store(s) here): its scan begins by itself; %s", label, stores, LastScannedWords(last, GetTimeStamp()))
    end)
end

---Follow the visit's store, opened at `openedAt`, until the trader's scene is shown, then begin the scan on arrival.
local function AwaitScene(visitId, openedAt)
    if visitId ~= visit or not visitOpen or openedMs ~= openedAt then
        return          -- the store was closed, or opened again
    end
    local scene = rawget(_G, "TRADING_HOUSE_GAMEPAD_SCENE")
    if scene and scene:GetState() == SCENE_SHOWN then
        openedMs = nil
        zo_callLater(GSL.Guard("ArriveAtTrader", function() ArriveAtTrader(visitId) end), ARRIVAL_DELAY_MS)
    elseif GetGameTimeMilliseconds() - openedAt < ARRIVAL_SHOWN_MS then
        zo_callLater(GSL.Guard("ArrivalAwait", function() AwaitScene(visitId, openedAt) end), ARRIVAL_POLL_MS)
    else
        openedMs = nil
        GSL.Log("scan on arrival: the trader's screen was not up %d ms after the guild store opened: no scan by itself", ARRIVAL_SHOWN_MS)
    end
end

local function InitializeArrival()
    local opened, closed = rawget(_G, "EVENT_OPEN_TRADING_HOUSE"), rawget(_G, "EVENT_CLOSE_TRADING_HOUSE")
    if not (rawget(_G, "TRADING_HOUSE_GAMEPAD_SCENE") and opened and closed) then
        return "no scan on arrival: no trader's scene or store events"
    end
    EVENT_MANAGER:RegisterForEvent(GSL.name .. "_ArrivalOpen", opened, GSL.Guard("ArrivalOpen", function()
        visit, visitOpen, openedMs = visit + 1, true, GetGameTimeMilliseconds()
        AwaitScene(visit, openedMs)
    end))
    -- The visit over: nothing of it carries to the next, its search for a scan included (a search the Browse
    -- tab's Scan Trader or the scan on arrival made, its results never come: the next store's Search is his own).
    EVENT_MANAGER:RegisterForEvent(GSL.name .. "_ArrivalClose", closed, GSL.Guard("ArrivalClose", function()
        visitOpen, openedMs, browseAsked, browseThen, browseDue = false, nil, nil, nil, nil
        -- A scan paused for a purchase never lies unkept when the trader is left: ended as a stop (Scan.EndPaused).
        if stopped and stopped.run then
            GSL.SafeCall("ScanEndPaused", Scan.EndPaused, "the trader was left", true)
        end
        boughtHeld = nil        -- (the ids bought go with the visit: gate N1)
    end))
    -- A search of the player's own at the trader's screen while a scan is paused for a purchase (gate S1): the pause ends
    -- as a stop, as Back ends it; the trader's screen and its search are his. (The add-on's own searches while paused, the
    -- listing's and the whole store's again, BuyActions, are made with the Market up over the trader, aside or not.)
    local search = rawget(_G, "TRADING_HOUSE_SEARCH")
    if type(search) == "table" and type(search.RegisterCallback) == "function" then
        search:RegisterCallback("OnSearchRequested", GSL.Guard("ScanHeldSearch", function()
            if not (Deals.OwnRequest and Deals.OwnRequest()) then
                searchEpoch = searchEpoch + 1
                lastSearch = { ms = GetGameTimeMilliseconds(), over = GSL.Table ~= nil and GSL.Table.IsOverTrader ~= nil and GSL.Table.IsOverTrader() == true,
                    same = search.useLastExecutedSearchFilters == true }
            end
            if stopped and stopped.run and not run and not (GSL.Table and GSL.Table.IsOverTrader and GSL.Table.IsOverTrader()) then
                Scan.EndPaused("a search of the player's own at the trader's screen", false)
            end
        end))
    end
    return "scan on arrival"
end

---Back out of the Market while the search the scan on arrival made is still out, or in the moment between its answer
---and the scan's beginning (TableActions, Table.BackAtTrader): nothing follows that search, whose results are his own
---search's. As Back stops a scan under way.
---@return boolean dropped a search was out for a scan, or its scan a moment away
function Scan.DropArrival()
    if not (browseAsked or browseDue) then
        return false
    end
    GSL.Log(browseAsked and "scan on arrival: Back out of the Market before its search was answered: no scan follows it"
        or "scan on arrival: Back out of the Market before its scan began: no scan follows")
    browseAsked, browseThen, browseDue = nil, nil, nil
    return true
end

---Stop the scan, or the reading of a search, under way: what was read is kept, as on Stop Scan at the trader.
---Called by Back out of the Market table at a trader (TableActions, Table.BackAtTrader; the table's own Stop Scan button through 0.31.0),
---and by a search at the trader from a row of the Market (HandoffActions): `short`, the stop is one short line on screen (Finish).
---@param short boolean|nil one short line of the stop, not the scan's whole word
function Scan.Stop(short)
    if run or reading then
        stopShort = short == true and run ~= nil
        GSL.Log("scan: stopped from the Market table at %d ms", GetGameTimeMilliseconds())
        Deals.StopTurning("stopped")
    elseif stopped and stopped.run then
        -- Paused for a purchase: stopped as Back stops one under way, what it read kept.
        Scan.EndPaused("stopped from the Market table", false)
    end
end

---A purchase from the Market at the trader waits for the scan under way (BuyActions; James, 2026-12-07: "While the
---scan was happening, I saw a deal that was incredibly good ... I immediately bought it and then just resumed"). The
---scan stops after the page it is reading is taken, before the next is asked for, so no page request is out; it ends as
---one stopped early does, what it read kept, and Scan.Resume takes it up at the page that was due. Its last page read,
---it ends as ever. fn(paused) once it has ended: true where it stopped for this, false where it ended otherwise.
---(From gsl-buyscan the pause ends the page turning only, Finish's PAUSED: what it read is kept at its real end.)
---@param fn fun(paused: boolean)
---@param why string|nil what waits, for the pause's line
---@return boolean waiting false where no scan is under way (fn is not called)
function Scan.Pause(fn, why)
    if not run then
        return false
    end
    pauseFor, pauseWhy = fn, why
    return true
end

---@return boolean a scan stands paused for a purchase (Finish's PAUSED): Scan.Resume goes on with it, Scan.EndPaused ends it
function Scan.IsPaused()
    return stopped ~= nil and stopped.run ~= nil
end

---A scan paused for a purchase that will not go on (the purchase given up with the trader's pages someone else's or its
---search the item's, the trader left, Back out of the Market) ends now as a stop ends: what it read is kept as Back keeps
---a scan under way (Finish: kept in place of the scan kept, or topping it up), Resume Scan takes it up at the page it
---reached. One line in the log says what was kept.
---@param why string for the log
---@param silent boolean|nil nothing on screen: whoever ends it has said why
---@return boolean ended a scan was paused
function Scan.EndPaused(why, silent)
    local held = stopped
    if run or not (held and held.run) then
        return false
    end
    local ended = held.run
    held.run = nil
    ended.live = held.live
    run = ended
    endSilent = silent == true
    -- The ids it bought stay out of a scan taken up after it at this visit (gate N1; Toggle).
    boughtHeld = { guildId = ended.guildId, visit = ended.visit, bought = ended.bought or {}, boughtN = ended.boughtN or 0 }
    local name, guildId, record = ScanUtils.Name(ended.record, ended.guildId), ended.guildId, ended.record
    Finish({ startedMs = GetGameTimeMilliseconds() }, PAUSED_END, false, false)
    endSilent = false
    local kept = Store.Traders()[guildId] == record
    GSL.Log("scan %s (%d): ended while paused (%s): %s %s; Resume Scan takes it up at page %d", name, guildId, tostring(why), ScanUtils.Size(record),
        kept and "kept as the trader's scan" or "kept apart as a scan stopped early, the scan kept standing as it was", (record.pages or 0) + 1)
    return true
end

---Take the scan stopped early at the trader open up again where it stopped, as Resume Scan does, where nothing turns
---the trader's pages. The trader's results are to be up (Deals.TurnPages). Whoever calls this stopped it for something done
---from the Market (a purchase, a search at the trader): its going on is one short line on screen.
---@param by string what takes it up, for the log
---@return boolean taken up
function Scan.Resume(by)
    local guildId = TraderGuild()
    if run or reading or Deals.IsTurning() or not guildId then
        return false
    end
    if stopped and stopped.run then
        -- Paused for a purchase (Finish's PAUSED): the same run goes on (GoOn). At another guild's store: ended as a stop.
        if stopped.guildId ~= guildId then
            Scan.EndPaused("another guild's store is open", true)
            return false
        end
        return GoOn(by)
    end
    if not Resumable(guildId, GetTimeStamp()) then
        return false
    end
    Toggle(by, true)
    return run ~= nil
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
        GSL.Log("scan of %s dropped: older than %s", type(record) == "table" and tostring(record.name) or tostring(guildId), QueryUtils.Span(ScanUtils.MAX_AGE_S))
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
        Tell("changed", { guildId = guildId, why = 3, places = places })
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

---When a trader was last scanned, the one fact its footer and its row on the Scans read (ScanUtils.LastScannedText): the
---scan kept, else when its scan dropped for room had ended (Store.ScanDroppedAt), else never.
---@param guildId integer
---@param scanning boolean a scan of the trader is under way (", scanning now" after it)
---@param now integer
---@return string
local function LastScannedText(guildId, scanning, now)
    local record = Scan.Record(guildId)
    local droppedAt = not (record and record.at) and Store.ScanDroppedAt(guildId) or nil
    return ScanUtils.LastScannedText(record, droppedAt, scanning, now)
end

-- ---------------------------------------------------------------- when the trader open was last scanned
-- Beside the game's own "GUILD <name>" in the corner of a trader's screen (the user, 2026-12-05:
-- "When I open up a trader, I want to know when the last time I scanned it is. You could display
-- it down in the corner where it says guild and then the guild name"): two labels of the
-- ledger's in the game's footer control, laid out as its own pair is (zo_guildnamefooter_gamepad.xml),
-- to the left of it. The footer is the guild bank's and the kiosk's too: the labels have text
-- only while the trader's scene shows.
local footer = nil      -- { header, value, here }; false where they could not be made
local hereDue = false   -- a trader's screen begins to show: the traders here are read again (gsl-scansview)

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
            -- The line of the traders here (gsl-scansview: Scan.HereLine), in the header's words' font, BELOW the guild's
            -- name (gsl-scans2; James, 2026-12-08 about 17:49: "That text needs to be below the other stuff. Right now, it's
            -- sitting above it, and it's kind of cut off by the footer border."). The game's footer
            -- (zo_guildnamefooter_gamepad.xml) stands 61 above the screen's bottom (ZO_GAMEPAD_PLAYER_INVENTORY_FOOTER_
            -- SCREEN_EDGE_OFFSET_Y, zo_playerinventoryfooter_gamepad.lua:2), its GuildName (font 42, about 50 high) at its
            -- bottom right, inside the keybind strip's band of 125 (ZO_KEYBIND_STRIP_GAMEPAD_VISUAL_HEIGHT, keybindstrip.lua:35):
            -- over the name the line crossed the band's top edge, about 111 + 34 up; under it, it takes 61 to about 27 up,
            -- inside the band and the screen. Right-aligned under the name, one line, at most 900 wide, a long one ending in
            -- an ellipsis. Through 0.54.4 it hung over the GUILD label (BOTTOMRIGHT to its TOPRIGHT, -6). Not seen on a console.
            local hereLabel = manager:CreateControl(GSL.name .. "HereLine", host, CT_LABEL)
            hereLabel:SetFont("ZoFontGamepad27")
            hereLabel:SetColor(ZO_NORMAL_TEXT:UnpackRGB())
            local nameLabel = host:GetNamedChild("GuildName") or gameLabel
            hereLabel:SetAnchor(TOPRIGHT, nameLabel, BOTTOMRIGHT, 0, 2)
            local function Try(method, ...)
                local fn = hereLabel[method]
                if type(fn) == "function" then
                    pcall(fn, hereLabel, ...)
                end
            end
            Try("SetWidth", 900)
            Try("SetHorizontalAlignment", rawget(_G, "TEXT_ALIGN_RIGHT") or 2)
            Try("SetMaxLineCount", 1)
            if rawget(_G, "TEXT_WRAP_MODE_ELLIPSIS") then
                Try("SetWrapMode", TEXT_WRAP_MODE_ELLIPSIS)
            end
            footer = { header = header, value = value, here = hereLabel }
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
        footer.here:SetText("")
        return
    end
    footer.header:SetText("LAST SCANNED")
    -- The traders here: read again as a trader's screen begins to show (hereDue), else as last read (a scan's end reads
    -- them again itself): one line, nothing where none is on record (James, 2026-12-08: "I need to know which of the
    -- traders around me are not full-scanned").
    -- (The first of a load waits a few frames for the memos they are read by, Place.Warm: the release gate's S1.)
    if hereDue and GSL.Place.Warm(refreshFooter) then
        hereDue = false
        GSL.SafeCall("ScanHere", Scan.ReadHere, GetTimeStamp())
    end
    footer.here:SetText(Scan.HereLine() or "")
    -- (A scan that stopped before the store's last page says so: the rest of the store is not in it.)
    -- (A trader whose scan was dropped for room says when it was scanned and that its scan is kept no
    -- longer: the user, 2026-12-06 about 21:52, met `never` at two traders he had scanned the day before.)
    -- (While its scan runs: the scan kept, and "scanning now" after it. Through 0.46.0 it read "now"; James, 2026-12-07:
    -- "The last scanned says "now" while the scan is running": the scan kept stands until the scan ends. gsl-livescan.)
    -- (Paused for a purchase it is the scan under way still: Current.)
    local current = Current()
    footer.value:SetText(LastScannedText(guildId, current ~= nil and current.guildId == guildId, GetTimeStamp()))
end

---@return string|nil what the trader's footer says of its last scan, for a look at it (tests)
function Scan.FooterText()
    return footer and footer.value:GetText() ~= "" and (footer.header:GetText() .. " " .. footer.value:GetText()) or nil
end

---@return string|nil the line of the traders here in the trader's footer, for a look at it (tests)
function Scan.FooterHereText()
    return footer and footer.here:GetText() ~= "" and footer.here:GetText() or nil
end

local function InitializeFooter()
    local tradingHouse, scene = rawget(_G, "TRADING_HOUSE_GAMEPAD"), rawget(_G, "TRADING_HOUSE_GAMEPAD_SCENE")
    if not (type(tradingHouse) == "table" and type(tradingHouse.RefreshGuildNameFooter) == "function" and scene) then
        return
    end
    local refresh = GSL.Guard("ScanFooter", RefreshFooter)
    refreshFooter = refresh       -- (a top-up's end: TopUpStep)
    -- The game sets the guild's name as its scene begins to show and when the guild is changed.
    SecurePostHook(tradingHouse, "RefreshGuildNameFooter", GSL.Metered("ScanFooter", function()
        hereDue = true      -- (a trader opens, or its guild is changed: where he stands is read again, once)
        refresh()
    end))
    scene:RegisterCallback("StateChange", GSL.Metered("ScanSceneFooter", function(_oldState, newState)
        if newState == SCENE_HIDDEN then
            refresh()
        end
    end))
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
    state = GSL.Fmt("button %s on the trader's search results; %s; %s", table.concat(added, ", "), InitializeBrowse(), InitializeArrival())
    return true
end

---The scan of a trader stopped early in this UI load where it is not the scan kept (a fuller one
---was kept in its place): Resume Scan takes it up with the pages it read, and when it ends it is
---kept, so a listing that leaves the scan kept leaves this one too, or it comes back with it (the
---owner, 2026-12-07: Columbine bought from the Market while the scan of The Unprecedented stood
---stopped at page 5 for the search was in the Market again once the scan, taken up, had ended).
---@param guildId integer
---@param kept GuildSalesLedgerTrader|nil the scan kept of that trader
---@return GuildSalesLedgerTrader|nil
local function StoppedApart(guildId, kept)
    local held = stopped and stopped.guildId == guildId and stopped.record or nil
    if held and held ~= kept and ScanUtils.Valid(held) then
        return held
    end
    return nil
end

---The scan of a trader stopped early in this UI load where it is not the scan kept (StoppedApart),
---for a search to read its results against as well (SearchActions).
---@param guildId integer
---@return GuildSalesLedgerTrader|nil
function Scan.StoppedApart(guildId)
    return StoppedApart(guildId, Scan.Record(guildId))
end

---The player bought a listing at the trader that is open: it is for sale no longer, so it leaves
---the scan kept of that trader, and with it the deals, the listings and the market. It is not
---made a sale in the ledger: what is bought as a deal went for less than the thing goes for, and
---the averages deals are judged by would sink with every one bought.
---It is kept with the listings that went (GoneActions), as the one whose cause is known.
---@param itemData table the listing as the results list held it
---@param boughtGuildId integer|nil the guild of the trader it was listed at, where not the trader open (a purchase from the Market, BuyActions: the trader may be left before it is booked)
---@param boughtGuildName string|nil
function Scan.Bought(itemData, boughtGuildId, boughtGuildName)
    local guildId, guildName = TraderGuild()
    if boughtGuildId then
        guildId, guildName = boughtGuildId, tostring(boughtGuildName or "")
    end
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
    -- Bought during a scan of this trader (under way or paused): its unique id noted on the scan's run, so a page it
    -- reads after this does not bring it back (BoughtBefore).
    local current = Current()
    -- (Ended while paused before the purchase was answered: its ids stay with the visit, gate N1.)
    local ids = current and current.guildId == guildId and current or (boughtHeld and boughtHeld.guildId == guildId and boughtHeld.visit == Scan.Visit() and boughtHeld) or nil
    if ids and itemData.itemUniqueId ~= nil and price and (ids.boughtN or 0) < BOUGHT_KEPT then
        ids.bought = ids.bought or {}
        local atPrice = ids.bought[price] or {}
        ids.bought[price] = atPrice
        atPrice[IdKey(itemData.itemUniqueId)] = true
        ids.boughtN = (ids.boughtN or 0) + 1
    end
    -- Whether this scan had read it (gate S4): bought off a page it read, the listings after it move up a place.
    local fromRun = false
    local outcome = "no scan is kept of this trader"
    if record then
        outcome = "it is not in the scan"
        local taken = TakeOut(record)
        if taken then
            fromRun = current ~= nil and current.guildId == guildId and current.record == record
            outcome = GSL.Fmt("taken out of the scan, %s left", ScanUtils.Size(record))
            -- One listing less: what was worked out from the scans drops that one row, and is not read again.
            Tell("bought", taken)
        end
        -- Out of the scan it is to be compared with as well: there it would count as gone a second time.
        if ScanUtils.Valid(record.base) then
            TakeOut(record.base)
        end
    end
    -- And out of the scan stopped early that Resume Scan takes up (StoppedApart).
    local apart = guildId and StoppedApart(guildId, record) or nil
    if apart then
        -- (Paused for this purchase, it is the scan under way still: it goes on at that page, Finish's PAUSED.)
        local held = stopped and stopped.run and stopped.record == apart
        local out = TakeOut(apart)
        fromRun = fromRun or (out ~= nil and current ~= nil and current.record == apart)
        outcome = outcome .. (out and "; and out of the scan " or "; not in the scan ") .. (held and "paused for it, going on at page " or "stopped early, to be taken up at page ")
            .. tostring((apart.pages or 0) + 1)
    end
    if fromRun then
        current.shifted = (current.shifted or 0) + 1
        outcome = outcome .. "; off a page it had read: the page read last is read again as it goes on"
    end
    if guildId and key and stack and price and stack >= 1 and not itemData.isGuildSpecificItem then
        -- And out of the deals a scan passed there, under way or stopped early (Scan.Live): a deal bought is no deal.
        if DropLive(guildId, key, math.floor(stack), math.floor(price), sellerName) then
            outcome = outcome .. "; out of the scan's deals"
        end
        Gone.Bought(guildId, guildName, key, math.floor(stack), math.floor(price), tonumber(itemData.timeRemaining))
        -- And into the player's journal of his own trades, under the same conditions (TradesActions; keyed there
        -- by Item.KeyOfLink, as his sales and listings are): the game keeps no history of what he bought.
        if GSL.Trades then
            GSL.SafeCall("TradesBought", GSL.Trades.Bought, guildId, guildName, itemData.itemLink, math.floor(stack), math.floor(price))
        end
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
    -- And out of the deals a scan passed there (Scan.Live), as a listing bought leaves them.
    DropLive(guildId, key, listing.stack, listing.price, ScanUtils.SellerName(record, listing.seller) or "")
    local base = record.base
    if ScanUtils.Valid(base) then
        local seller = ScanUtils.SellerPlace(base, ScanUtils.SellerName(record, listing.seller))
        for _, item in ipairs(Scan.ItemPlaces(base, key)) do
            if ScanUtils.Remove(base, item, listing.stack, listing.price, seller) then
                break
            end
        end
    end
    -- And out of the scan stopped early that Resume Scan takes up (StoppedApart).
    local apart = StoppedApart(guildId, record)
    if apart then
        local seller = ScanUtils.SellerPlace(apart, ScanUtils.SellerName(record, listing.seller))
        for _, item in ipairs(Scan.ItemPlaces(apart, key)) do
            if ScanUtils.Remove(apart, item, listing.stack, listing.price, seller) then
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

---A search found a listing gone that only the scan stopped early holds (StoppedApart; it was posted
---after the scan kept was read, SearchActions JudgeApart): it leaves that scan, and is kept with the
---listings that went as Scan.Went keeps one, over the window since the scan stopped early read it
---(the owner, 2026-12-07, of a survey report at 400 gone this way: "probably [track it], at least
---that it went missing").
---@param guildId integer
---@param listing table { item, stack, price, expiry, seller } as the scan stopped early holds it
---@param cheaperStayed boolean a cheaper listing of the item is among the results
---@param reposted boolean its seller has the item among the results in a listing that is new
---@return boolean taken out
function Scan.WentApart(guildId, listing, cheaperStayed, reposted)
    local apart = StoppedApart(guildId, Scan.Record(guildId))
    local key = apart and StoreUtils.KeyOfItem(ScanUtils.ItemsOf(apart)[listing.item])
    local sellerName = ScanUtils.SellerName(apart, listing.seller) or ""
    if not key or not ScanUtils.Remove(apart, listing.item, listing.stack, listing.price, listing.seller) then
        return false
    end
    -- And out of the deals a scan passed there (Scan.Live), as a listing bought leaves them.
    DropLive(guildId, key, listing.stack, listing.price, sellerName)
    local now = GetTimeStamp()
    Gone.Went(guildId, apart.name, key, listing.stack, listing.price, listing.expiry - now, now - (apart.at or now), cheaperStayed, reposted)
    GSL.Count("goneBySearchApart")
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
---@param counter string|nil what the listings added are counted as (GSL.Count): "addedBySearch" where nil; a scan's top-up's, "addedByTopUp"
---@return integer added
---(A top-up's row is a scan's own listing: it carries its item's place in the one item list, `item`, and `newPlace` where the
---scan added to does not name that place yet; a scan in the packed form only.)
function Scan.Add(guildId, rows, itemIndex, sellerIndex, counter)
    local record = Scan.Record(guildId)
    if not record or #rows == 0 then
        return 0
    end
    local records, times = {}, {}
    local now, me = GetTimeStamp(), GetDisplayName()
    -- A scan in the packed form takes them in that form; one in today's form (saved before 0.34.0,
    -- never converted) in its own, so each record stays whole in one form.
    local packed, newSellers = ScanUtils.IsPacked(record), {}
    for _, row in ipairs(rows) do
        if row.sellerName ~= me then
            Scan.Found(record, row.key, row.price / math.max(1, row.stack), now)
        end
        local item = row.item or itemIndex[row.key]
        if row.item and row.newPlace then
            record.ni = (record.ni or 0) + 1       -- (a top-up's row, under its own place: one the scan did not name)
        end
        if not item then
            local text = row.text or StoreUtils.ItemText(row.key, row.quality, row.name)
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
    GSL.Count(counter or "addedBySearch", #records)
    AskSave()
    return #records
end

---@return table|nil how far the scan under way is: { name, read, expected (listings the store held when last read whole; nil: never), fraction (nil with no expected), shown (how far the bars are: the fraction, or ScanUtils.Creep with none), green (how far of that is green: the listings new since the scan kept; shown itself until the first listing seen before), marketDue (the Market is about to go up over it), secondsLeft, text (ScanUtils.EstimateText) }
function Scan.Progress()
    -- (Paused for a purchase, Current: the bar stands where it reached, and says so. James, 2026-12-08: "and then the
    -- progress bar should just continue.")
    local run = Current()
    if not run then
        return nil
    end
    local paused = stopped ~= nil and run == stopped.run
    local record = run.record
    local fraction, secondsLeft = ScanUtils.Estimate(record.n, run.expected, record.pages - run.firstPage, GetGameTimeMilliseconds() - (run.startedMs or GetGameTimeMilliseconds()))
    local shown = fraction or ScanUtils.Creep(record.n, run.typical or ScanUtils.TYPICAL_LISTINGS)
    -- Green as far as the new listings reach (as far as the bar is, until the first listing seen before: FreshEnded).
    local green = shown
    if record.seen then
        local fresh = record.fresh or 0
        green = math.min(shown, ScanUtils.Estimate(fresh, run.expected, 0, 0) or ScanUtils.Creep(fresh, run.typical or ScanUtils.TYPICAL_LISTINGS))
    end
    return { name = ScanUtils.Name(record, run.guildId), read = record.n, expected = run.expected, fraction = fraction, secondsLeft = secondsLeft,
        shown = shown, green = green, marketDue = run.marketDue == true, paused = paused,
        text = paused and "paused" or ScanUtils.EstimateText(run.expected, fraction, secondsLeft) }
end

---@return string|nil what a scan under way has read so far ("Kiosk Kings: 1,200 listing(s) on 12 page(s)"); nil where none runs
function Scan.RunText()
    local run = Current()
    if not run then
        return nil
    end
    local estimate = Scan.Progress().text
    return GSL.Fmt("%s: %s%s", ScanUtils.Name(run.record, run.guildId), ScanUtils.Size(run.record), estimate ~= "" and (", " .. estimate) or "")
end

---The deals a scan passed, as they stand now: a listing whose time ran out leaves them, as one bought or found gone does
---(DropLive: a new list, so the Market's rows take them in afresh). (The r3 review's open question: a scan stopped on a
---store's last pages, newest first, holds the listings that end soonest, and its deals were carried for 30 minutes
---whether or not they had run out.)
---@param holder table run or stopped
---@param now integer
---@return table live
local function LiveNow(holder, now)
    local live = holder.live
    for _, one in ipairs(live.listings) do
        if one.expiry < now then
            local listings = {}
            for _, other in ipairs(live.listings) do
                if other.expiry >= now then
                    listings[#listings + 1] = other
                end
            end
            holder.live = { guildId = live.guildId, record = live.record, listings = listings, more = live.more }
            return holder.live
        end
    end
    return live
end

---The deals the scan under way has passed so far, each as its page was judged (Deals.JudgePage):
---the Market table up over the scan shows them among its rows before the scan has ended and
---its listings are any scan's. A scan stopped early keeps them while it can be taken up again (Resumable), and at its
---trader they stand for it as they stood for it running; taken up again, it goes on with them (Toggle). A listing whose
---time ran out is no longer among them (LiveNow).
---@return table|nil { guildId, record (the scan's own, for its name and place), listings: { key, text (the item as the scan keeps it), stack, price, seller: string|nil, expiry, margin, tier, fast, at, page }[], more (deals past the number kept) }; nil where no scan runs or it has passed none
function Scan.Live()
    local now = GetTimeStamp()
    if run then
        return run.live and LiveNow(run, now)
    end
    if stopped and stopped.live and TraderGuild() == stopped.guildId and (stopped.run ~= nil or Resumable(stopped.guildId, now) == stopped.record) then
        return LiveNow(stopped, now)
    end
    return nil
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

---What the scan under way has found gone from the scan before so far, page by page (gsl-livescan): provisional, the
---scan's own, let go when it ends, when the comparison of the whole store (Gone.Compare) takes its place.
---@return table|nil { guildId, list: GoneUtils.RunningList's, more (goings past those named), why (GoneUtils.RUN_WHY's key where none runs), words (GoneUtils.RunningWords) }; nil where no scan runs
function Scan.LiveGone()
    local run = Current()       -- (paused for a purchase: its row stays the scan under way's, what went so far with it)
    if not run then
        return nil
    end
    local running = run.gone
    local list = GoneUtils.RunningList(running)
    return { guildId = run.guildId, list = list, more = running and running.more or 0, why = (not running and run.goneWhy) or (running.broken and "broken") or nil,
        words = GoneUtils.RunningWords(running, run.goneWhy, list) }
end

---The scan under way's one row as the Scans show it (Scan.Rows' first): its own figures so far, the time of the scan
---kept before it, what went so far (`live`), and when its trader was last scanned as the footer says it. Made alone at
---each page of the scan (TableActions' Screen:RefreshLiveRow; livescan review S1: the whole Scans were read again).
---@param now integer
---@param own table|nil OwnGuilds(), where the caller has it
---@return table|nil the row (Scan.Rows' shape, `live` set); nil where no scan runs
function Scan.LiveRow(now, own)
    local run = Current()
    local live = run and Scan.LiveGone()
    if not live then
        return nil
    end
    own = own or OwnGuilds()
    local kept = Scan.Record(run.guildId)
    local record = ScanUtils.LiveRecord(run.record, kept and kept.at or nil)
    local traffic, est, busy, rank, of = Gone.Traffic(run.guildId)
    -- How far it is, for the first lines of its tooltip (gsl-scans2: the State column's words through 0.54.4): the page it
    -- is on, of the pages the scan kept read where that one read the store whole, the listings read, the new ones so far.
    local progress = { page = (record.pages or 0) + 1, ofPages = kept and kept.done and (kept.pages or 0) > 0 and kept.pages or nil, read = record.n or 0,
        fresh = run.record.fresh or 0, resumed = run.goneWhy == "resumed", topUp = run.record.order ~= nil and kept ~= nil }
    return { guildId = run.guildId, name = ScanUtils.Name(record, run.guildId) .. (own[run.guildId] and " (yours)" or ""), record = record, kept = kept, progress = progress,
        where = GSL.Place.Short(run.guildId, now, record.name), own = own[run.guildId] == true, bytes = ScanUtils.Bytes(record), live = live,
        -- (When it was last scanned, as its footer says it: the one fact, LastScannedText; livescan review N3.)
        lastScanned = LastScannedText(run.guildId, false, now),
        standWords = GSL.Place.WeekWords(run.guildId, now, record.name),
        traffic = traffic, trafficWords = GoneUtils.TrafficWords(traffic, est, busy, rank, of) }
end

---The scans kept as the scans' table shows them, the newest first; the scan under way first of all, its trader's one
---row (gsl-livescan; James, 2026-12-07: "when I tab over to scans, the current guild is not at the top, that's kind of
---like a discrepancy"): its own figures so far, the time of the scan kept before it, and what went so far (`live`).
---@param now integer
---@return table[] { guildId, name, record, own: a guild of the player's, resumePage: integer|nil, bytes, traffic: number|nil (Gone.Traffic: listings sold a day there), trafficWords: string|nil, live: Scan.LiveGone's on the scan under way's row }
function Scan.Rows(now)
    local own, traders, rows = OwnGuilds(), Store.Traders(), {}
    local liveRow = Scan.LiveRow(now, own)
    local live = liveRow and liveRow.live
    rows[1] = liveRow
    for _, guildId in ipairs(Scan.GuildIds()) do
        local record = traders[guildId]
        rows[#rows + 1] = {
            guildId = guildId,
            name = ScanUtils.Name(record, guildId) .. (own[guildId] and " (yours)" or ""),
            record = record,
            -- Where it stands this week: its city, else Smart Trader's place (Place.Short; gsl-scans2: no kiosk's name). Asked
            -- now: no place is kept with a scan.
            where = GSL.Place.Short(guildId, now, record.name),
            own = own[guildId] == true,
            -- Only where the scan kept is the one a press would take up (not one in hand beside it).
            resumePage = Resumable(guildId, now) == record and record.pages + 1 or nil,
            bytes = ScanUtils.Bytes(record),
            compared = Gone.LastComparison(guildId),
            -- Where its trader stands this trader week, where on record (gsl-scansview: the row's words, Place.ThisWeek).
            standWords = GSL.Place.WeekWords(guildId, now, record.name),
        }
        -- (gsl-demand part 3, 2026-12-07: the trader's traffic, Gone.Traffic: the figure for a column to sort by, and its words for the text beside the row.)
        local row = rows[#rows]
        local traffic, est, busy, rank, of = Gone.Traffic(guildId)
        row.traffic, row.trafficWords = traffic, GoneUtils.TrafficWords(traffic, est, busy, rank, of)
    end
    -- The scan under way stands for its trader: the row of the scan kept goes.
    for index = #rows, 2, -1 do
        if live and rows[index].guildId == live.guildId then
            table.remove(rows, index)
        end
    end
    return rows
end

-- ---------------------------------------------------------------- the traders here, and every trader this week (gsl-scans2)
-- James, 2026-12-08 about 17:36, on 0.54.3's Scans tab: "The scans that are pinned to the top look really bad. They
-- should be identical to the ones that are not here. They're just put in the top section for convenience's sake." ...
-- "I mostly mean the same district." ... "It would be good to know, in the scans list, pretty much all the smart
-- traders' information: where traders are and whether or not we scan them, but they shouldn't be pinned to the top."
-- So the Scans are one kind of row (Scan.Rows' shape; a trader of no scan kept the same with no record): the list below
-- holds every scan kept and every guild whose trader is on record this trader week (Place.WeekTraders); the pinned
-- group above it is the rows of the traders of the city he stands in (Place.PlayerCity, Place.InCity), as a queue
-- (ScanUtils.QueueOrder), the scan under way above them all. Read when the Scans are read, when a scan ends and when a
-- trader opens; what is drawn reads what was read then.
local here = nil        -- the traders here as last read (Scan.ReadHere)

---Read where the player stands, the traders on record this week, and those of his city.
---@param now integer
---@param scanRows table[]|nil Scan.Rows' rows, where the caller has them (the Scans); nil at a trader's footer and a scan's
---end, where the line alone is wanted: then only the city's traders are made rows, each with its scan kept, and `below` is empty
---@param say boolean|nil write the line of what was read (the Scans opened)
---@return table { player (Place.PlayerCity's), rows (the pinned, in the queue's order, the scan under way not among them), live (the scan under way's row|nil), below (every row of the list), today, counted, line|nil, heading|nil, why|nil }
function Scan.ReadHere(now, scanRows, say)
    local Place = GSL.Place
    local light = scanRows == nil
    scanRows = scanRows or {}
    local player = Place.PlayerCity()
    -- (Part 6, the gate's N2: the light reading lists his place's traders alone, no table made of the others.)
    local week, counts = Place.WeekTraders(now, light and player or nil)
    local own = OwnGuilds()
    local byGuild, below, live = {}, {}, nil
    for index = 1, #scanRows do
        local row = scanRows[index]
        byGuild[row.guildId] = row
        below[index] = row
        if row.live then
            live = row
        end
    end
    local inCity, inZone, kept, never, byName = 0, 0, #below, 0, 0
    local rows, cityRows = {}, {}
    for index = 1, #week do
        local one = week[index]
        local row = byGuild[one.guildId]
        local pinned, named = Place.InCity(one, player)
        if light then
            if pinned then
                local record = Scan.Record(one.guildId)
                local name = record and ScanUtils.Name(record, one.guildId) or one.name or Place.GuildName(one.guildId)
                row = { guildId = one.guildId, name = (name or ScanUtils.PlaceName(one.city, one.zone)) .. (own[one.guildId] and " (yours)" or ""),
                    unnamed = name == nil or nil, own = own[one.guildId] == true, record = record, live = run and run.guildId == one.guildId or nil }
                if row.live then
                    row.kept = record
                end
            else
                row = {}
            end
        elseif not row then
            -- A trader on record this week of no scan kept: a row of the list below, its figures blank (part 7).
            local name = one.name
            if not name then
                local gone = Gone.Record(one.guildId)
                name = (gone and type(gone.name) == "string" and gone.name ~= "" and gone.name) or Place.GuildName(one.guildId)
            end
            -- (The gate's S1: a guild whose name is not known is shown by its place, its id in its tooltip alone.)
            local unnamed = name == nil
            name = name or ScanUtils.PlaceName(one.city, one.zone)
            local mine = own[one.guildId] == true
            -- (Its words of where it stands are made once a stand, Place.WeekWords' memo: no text made a row.)
            row = { guildId = one.guildId, name = mine and (name .. " (yours)") or name, own = mine, where = one.city or one.zone,
                standWords = Place.WeekWords(one.guildId, now, one.name), unnamed = unnamed or nil }
            if unnamed then
                row.neverWords = ScanUtils.UnnamedWords(one.guildId, row.standWords)
            end
            byGuild[one.guildId] = row
            below[#below + 1] = row
            never = never + 1
        end
        if Place.InZoneOf(one, player) then
            inZone = inZone + 1
        end
        if named then
            byName = byName + 1         -- (the gate's R1: of no map, it cannot be told from the city's refuge: left out)
        end
        if pinned then
            inCity = inCity + 1
            row.city, row.zone = one.city, one.zone
            cityRows[#cityRows + 1] = row
        end
    end
    for index = 1, #cityRows do
        local row = cityRows[index]
        -- (The gate's R1: the add-on never scans a guild of his by itself, so its trader is counted, and can be Next, only
        -- where he scanned it whole today himself: ScanUtils.RowCounted.)
        row.counted = ScanUtils.RowCounted(row, now)
    end
    ScanUtils.QueueOrder(cityRows, now)
    for index = 1, #cityRows do
        if not cityRows[index].live then
            rows[#rows + 1] = cityRows[index]     -- (the scan under way stands above them all: not again among them)
        end
    end
    if player.how == "the place's exact name" and inCity == 0 and byName == 0 then
        -- (No trader's map on record in his zone is named so: the place is not told by its name. The gate's R2.)
        player.how, player.why = "not told", string.format("not told: no map of a trader on record in the zone is named exactly %s", tostring(player.city))
        player.city, player.cityKey = nil, nil
    end
    local line, today, counted, aside = ScanUtils.HereLine(player.city, cityRows, now)
    local why = nil
    if #cityRows == 0 then
        why = player.why or (byName > 0 and string.format("%d trader(s) in %s of no map (a saved stand, or Smart Trader's answer of no pin) cannot be told from its refuge",
            byName, tostring(player.city))) or string.format("no trader on record this week in %s (%d stand(s) on record: %d of this week, %d of last week; Smart Trader's answers of this week: %d)",
            tostring(player.city), counts.stands, counts.thisWeek, counts.lastWeek, counts.smart)
        line = nil
    end
    here = { player = player, rows = rows, live = live, below = below, today = today, counted = counted, line = line, why = why,
        heading = #rows > 0 and string.format("Here: %s: %d of %d scanned whole today%s", tostring(player.city), today, counted, aside) or nil }
    if say then
        local start, how = Place.WeekStart(now)
        -- (The gate's R3: Smart Trader's own week beside the game's, both said where they differ.)
        local smartStart = counts.smartWeekStart
        local clocks = ""
        if smartStart and smartStart ~= start and Place.Answers() then
            clocks = string.format("; Smart Trader's week began %s: the two clocks differ by %s", ScanUtils.UtcText(smartStart), GSL.QueryUtils.Span(math.abs(smartStart - start)))
        end
        local place = player.city and string.format("place %s by %s (map %s)", player.city, player.how, tostring(player.mapId or "none"))
            or ("place " .. tostring(player.why or "not told"))
        GSL.Log("scans: here: zone %s (id %s, parent %s, index %s), map %s %s (type %s, zone index %s, his: %s), the zone's map %s, subzone %s, location %s%s; %s; the trader week began %s by %s%s; %d Smart Trader answer(s) of last week left out%s; in %s on record: %d by the map's id, %d by the name alone; %s; %d left out: of no map, it cannot be told from a refuge; %d in the zone; %d counted, %d scanned whole today; the list: %d row(s), %d scan(s) kept, %d never scanned; stands kept: %d of this week, %d of last week%s",
            tostring(player.zone), tostring(player.zoneId), tostring(player.parentZoneId), tostring(player.zoneIndex),
            tostring(player.map), tostring(player.mapName), tostring(player.mapType), tostring(player.mapZoneIndex), player.his and "yes" or "no",
            tostring(player.zoneMap or "none"), player.subzone ~= nil and player.subzone ~= "" and player.subzone or "none", tostring(player.location),
            player.house and (", house " .. tostring(player.house)) or "", place,
            ScanUtils.UtcText(start), how, clocks, counts.smartLastWeek, counts.held and string.format(" (%d answer(s) held from before a Smart Trader callback)", counts.held) or "",
            tostring(player.city or "no place"), inCity, byName,
            (#rows > 0 and string.format("%d pinned", #rows) or ("pinned none: " .. tostring(why))) .. (live and ", the scan under way pinned above them" or ""),
            byName, inZone, counted, today, #below, kept, never, counts.thisWeek, counts.lastWeek,
            Place.Answers() and "" or "; Smart Trader is not installed, or is older than its API: the stands kept alone")
    end
    return here
end

---@return string|nil the line of the traders here as last read (Scan.ReadHere); nil where none is on record there
function Scan.HereLine()
    return here and here.line or nil
end

---@return integer scans kept
---@return integer listings
---@return integer bytes what they cost in memory, roughly
---@return integer strings the saved strings they hold (their lists' lengths; a scan's base not counted)
function Scan.Totals()
    local scans, listings, bytes, strings = 0, 0, 0, 0
    for _, guildId in ipairs(Scan.GuildIds()) do
        local record = Store.Traders()[guildId]
        scans = scans + 1
        listings = listings + record.n
        bytes = bytes + ScanUtils.Bytes(record)
        strings = strings + (type(record.sellers) == "table" and #record.sellers or 0) + (type(record.blocks) == "table" and #record.blocks or 0)
            + (record.v ~= 2 and type(record.items) == "table" and #record.items or 0)
    end
    return scans, listings, bytes, strings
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
        Tell("changed", { why = 4 })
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

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("ScanActions")
end
