-- GuildSalesLedgerSearchActions.lua: a search at a guild trader, read against the scan kept of that trader.
--
-- The user, 2026-12-05: "Searches as partial scans definitely need to work if possible. What that
-- means is you pretty much have to read all the filters that are on the Guild Trader when the
-- search happened ... you would be able to do the same thing with our own database, determining
-- which items should have shown up there based on all those filters."
--
-- Whoever makes a search (the player, the hold of the second button on a listing, another
-- add-on's shopping list, Read Search), its pages come through the game's own search object, and
-- this hears them there:
--   OnSearchRequested     a search is asked for. With the filters of the screen (not "the same
--                         filters again": a page turn, a new order), the filters are read: the
--                         game's own table of the search (CreateSearchTable, what it keeps in its
--                         search history).
--   OnAwaitingResponse    the request is out: the names the search text stands for are read (the
--                         game matched the text to item names and sent those), and a page is due.
--   OnSearchStateChanged  the page is in. The results list hears this first and has the page;
--                         its rows are read off it, as a scan reads them.
-- Then the page is read against the scan (SearchUtils): what stayed, what is new (added to the
-- scan), what is gone (taken out of it and kept with the listings that went, marked as found by
-- a search).
--
-- Whether a listing of the scan passes the filters is asked of the game's own tables, the ones
-- its "search for this item" fills the filters from: a category's ContainsItem, a dropdown's
-- GetChoiceIndexFromItem (trait, enchantment, quality...), the item's search name against the
-- names sent. An item of the scan is asked about by a link made from its key.
--
-- Nothing is called gone where that cannot be trusted, and the log says why:
--   - a level range is set (how it reads each kind of item is the trader's to say)
--   - the names the text stands for are not at hand, or a filter is not in the game's tables
--   - a result the trader returned does not pass the filters as read here: then they are read
--     wrongly, and that search calls nothing gone (every page is checked so)
--   - the pages read do not reach (SearchUtils.Coverage); a page read longer ago than
--     PAGE_FRESH_S before the next counts no more, since listings sold in between move the pages
-- A listing sold while the pages of one search are read moves the later ones up by one, and the
-- one that crossed to a page already read is missed: the same seam a scan has.
--
-- A scan under way keeps its own pages (ScanActions): this stands by while one runs. A trader
-- with no scan kept is not read against anything. From the game's source; not seen on a console.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local ScanUtils = GSL.ScanUtils
local SearchUtils = GSL.SearchUtils
local Scan = GSL.Scan

local Search = {}

local PAGE_FRESH_S = 120        -- a pause this long between two pages of one search, and the pages before it are not read together with those after
local LOG_SEARCHES = 100        -- pages of searches logged a UI load; a shopping list's run is a search an item

local state = "not set up yet"
local visit = nil               -- the search whose pages are coming in (see Capture)
local index = nil               -- the scan read against, its items and sellers by key and name: { record, items, sellers }
local apartIndex = nil          -- the same of the scan stopped early that Resume Scan takes up (JudgeApart)
local last = nil                -- what the search in hand has told so far, for Summary: { name, text, cover, noCover, stayed, gone, new, why, scanAt }
local logged = 0

local function TraderSearch()
    local search = rawget(_G, "TRADING_HOUSE_SEARCH")
    return type(search) == "table" and search or nil
end

---@param name string
---@return any the game's global of that name; nil where this client has none
local function Global(name)
    return rawget(_G, name)
end

---@param search table
---@return any sortField
---@return boolean sortUp
---@return string|nil sortKind SearchUtils.Coverage's
local function SortOf(search)
    local field = search.sortField
    local kind = nil
    if field ~= nil and field == Global("TRADING_HOUSE_SORT_SALE_PRICE_PER_UNIT") then
        kind = "unit"
    elseif field ~= nil and field == Global("TRADING_HOUSE_SORT_SALE_PRICE") then
        kind = "total"
    end
    return field, search.sortOrder == Global("ZO_SORT_ORDER_UP"), kind
end

---A search as it is asked for: its filters read, and whether a listing can be judged by them.
---@param search table TRADING_HOUSE_SEARCH
---@param guildId integer
---@param late boolean the search was made before this heard of it: the filters of the screen may not be its own
---@return table visit
local function Capture(search, guildId, late)
    local created = { guildId = guildId, pages = {}, pass = {}, stayed = 0, gone = 0, new = 0, misfits = 0, asked = 0, spec = { choices = {} } }
    created.sortField, created.sortUp, created.sortKind = SortOf(search)
    local ok, searchTable = pcall(search.CreateSearchTable, search)
    if not ok or type(searchTable) ~= "table" then
        created.why = "the game's table of the search could not be read"
    else
        local categories, dropdowns = Global("ZO_TRADING_HOUSE_CATEGORY_KEY_TO_PARAMS"), Global("ZO_TRADING_HOUSE_DROPDOWN_FEATURE_PARAMS")
        local params = type(categories) == "table" and type(searchTable.SearchCategory) == "string" and categories[searchTable.SearchCategory] or nil
        local allItems = searchTable.SearchCategory == nil or (type(params) == "table" and params:IsAllItemsCategory() == true)
        local featureKeys = {}
        if type(params) == "table" and not allItems then
            for _, key in params:FeatureKeyIterator() do
                featureKeys[#featureKeys + 1] = key
            end
        end
        local spec = SearchUtils.Spec(searchTable, Global("ZO_TRADING_HOUSE_FEATURE_TYPES"), featureKeys, allItems)
        created.spec, created.params = spec, params
        if spec.category and type(params) ~= "table" then
            created.why = GSL.Fmt("its category (%s) is not in the game's table", spec.category)
        elseif spec.levels then
            created.why = "a level range is set (how it reads each kind of item is the trader's to say)"
        elseif spec.unknown then
            created.why = GSL.Fmt("a filter of a kind not known here is set (%s)", tostring(spec.unknown))
        else
            for key in pairs(spec.choices) do
                local choice = type(dropdowns) == "table" and dropdowns[key] or nil
                if type(choice) ~= "table" or type(choice.GetChoiceIndexFromItem) ~= "function" then
                    created.why = GSL.Fmt("the filter %s is not in the game's table", key)
                end
            end
        end
        if spec.category and spec.sub and type(params) == "table" then
            created.subIndex = params:GetSubcategoryIndexForKey(spec.sub)
        end
        if spec.name then
            created.words = SearchUtils.Words(spec.name)
        end
    end
    if type(search.ShouldShowGuildSpecificItems) == "function" and search:ShouldShowGuildSpecificItems() then
        created.why = "it shows the guild's own items, not the listings"
    end
    if late then
        created.why = created.why or "its first page was not seen: the filters on the screen may not be its own"
    end
    created.text = SearchUtils.Describe(created.spec)
    -- Only what was read for certain makes a search a filtered one (ScanActions asks before a scan).
    created.filtered = SearchUtils.IsFiltered(created.spec)
    -- The whole store only on positive evidence (ScanActions' rule, the re-check's F3): every filter read, none set.
    created.whole = not created.filtered and created.why == nil
    return created
end

---What the Browse tab's filters are set to now, before any search is made with them (ScanActions'
---Scan Trader there: a scan is of the whole store, so it is made only where nothing is set).
---@return string|nil the filters as words; nil where none is set; "filters not read" where they could not be read
function Search.FiltersSet()
    local search, guildId = TraderSearch(), Scan.TraderGuild()
    if not search or not guildId then
        return "filters not read"
    end
    local ok, created = pcall(Capture, search, guildId, false)
    if not ok or type(created) ~= "table" then
        return "filters not read"
    end
    return created.filtered and created.text or nil
end

---The names the search text stands for: the game matched the text to item names and searches by those.
---@param search table
local function ReadNames(search)
    if not visit or not visit.spec.name or visit.names then
        return
    end
    local feature = type(search.features) == "table" and search.features.nameSearchFeature or nil
    local count, result, most = Global("GetNumMatchTradingHouseItemNamesResults"), Global("GetMatchTradingHouseItemNamesResult"), Global("GetMaxTradingHouseFilterExactTerms")
    if type(feature) ~= "table" or type(feature.GetCompletedItemNameMatchId) ~= "function" or type(count) ~= "function" or type(result) ~= "function" then
        return
    end
    local matchId = feature:GetCompletedItemNameMatchId()
    local found = matchId and count(matchId) or nil
    if not found then
        return
    end
    -- No more names than the game sends (the first so many: IsNameMatchTruncated).
    local sent = found
    if type(most) == "function" and Global("TRADING_HOUSE_FILTER_TYPE_NAME_HASH") ~= nil then
        sent = math.min(found, most(TRADING_HOUSE_FILTER_TYPE_NAME_HASH))
    end
    local names = {}
    for position = 1, sent do
        local name = result(matchId, position)
        names[SearchUtils.NormalName(name)] = true
        visit.nameSample = visit.nameSample or tostring(name)
    end
    visit.names, visit.nameCount = names, sent
end

---@param link string an item link
---@return boolean the item passes the search's filters, its price range apart
local function LinkPasses(link)
    local spec = visit.spec
    if spec.name then
        if not visit.names[SearchUtils.NormalName(GetItemLinkTradingHouseItemSearchName(link))] then
            return false
        end
    end
    if spec.category then
        local contains, sub = visit.params:ContainsItem(link)
        if not contains then
            return false
        end
        -- The first subcategory is "all of them"; any other has to be the item's own.
        if visit.subIndex and visit.subIndex > 1 and sub ~= spec.sub then
            return false
        end
    end
    for key, choice in pairs(spec.choices) do
        if ZO_TRADING_HOUSE_DROPDOWN_FEATURE_PARAMS[key]:GetChoiceIndexFromItem(link) ~= choice then
            return false
        end
    end
    return true
end

---@param record GuildSalesLedgerTrader
---@return table index the scan's items by key and sellers by name, made once a scan and kept in step as listings are added
local function IndexOf(record)
    -- (A scan replaced is another record: read again. ScanUtils.ItemCount, either form.)
    if index and index.record == record and index.count == GSL.ScanUtils.ItemCount(record) then
        return index
    end
    local items, sellers = Scan.IndexOf(record)
    index = { record = record, items = items, sellers = sellers, count = GSL.ScanUtils.ItemCount(record) }
    return index
end

---Whether an item of the scan passes the search's filters, asked once a search.
---@param record GuildSalesLedgerTrader
---@param item integer its place in the scan's item list
---@param cache table|nil what is known of the scan's items so far; visit.pass, the scan kept's, where none is given
---@return boolean
local function Passes(record, item, cache)
    cache = cache or visit.pass
    local known = cache[item]
    if known ~= nil then
        return known
    end
    local passed = false
    local text = GSL.ScanUtils.ItemsOf(record)[item]
    if text and not visit.why then
        if not visit.filtered then
            passed = true
        elseif not visit.words or SearchUtils.NameMayMatch(string.lower(text), visit.words) then
            -- Only a name that holds the text's words is asked about: a name search would
            -- otherwise ask the game about every item of the store.
            local key = StoreUtils.KeyOfItem(text)
            local link = key and StoreUtils.LinkOfKey(key) or nil
            if link then
                visit.asked = visit.asked + 1
                local ok, result = pcall(LinkPasses, link)
                if ok then
                    passed = result == true
                else
                    visit.why = "asking the game's tables about an item failed: " .. tostring(result)
                end
            end
        end
    end
    cache[item] = passed
    return passed
end

---Every result has to pass the filters as read here: one that does not says they are read wrongly.
---@param rows table[] a page's rows
---@param items table<string, integer> the scan's items by key
local function SelfCheck(rows, items)
    local spec = visit.spec
    local checked = {}
    for _, row in ipairs(rows) do
        if (spec.priceMin or spec.priceMax) then
            -- Which price the trader's range goes by, the stack's or the price for one: counted, for the log.
            local forOne = row.price / row.stack
            visit.byStack = (visit.byStack or 0) + (((not spec.priceMin or row.price >= spec.priceMin) and (not spec.priceMax or row.price <= spec.priceMax)) and 1 or 0)
            visit.byOne = (visit.byOne or 0) + (((not spec.priceMin or forOne >= spec.priceMin) and (not spec.priceMax or forOne <= spec.priceMax)) and 1 or 0)
        end
        if visit.filtered and not checked[row.key] and not visit.why then
            checked[row.key] = true
            local ok, passed = pcall(LinkPasses, row.link)
            if ok and passed then
                local item = items[row.key]
                if item then
                    visit.pass[item] = true
                end
            else
                visit.misfits = visit.misfits + 1
                visit.why = GSL.Fmt("a result (%s, search name %s) does not pass the filters as read here%s: they are not read rightly", tostring(row.key),
                    tostring(Global("GetItemLinkTradingHouseItemSearchName") and select(2, pcall(GetItemLinkTradingHouseItemSearchName, row.link))),
                    ok and "" or (" (" .. tostring(passed) .. ")"))
            end
        end
    end
end

---The results read so far against the scan of the trader stopped early that Resume Scan takes up
---(Scan.StoppedApart), where it is not the scan kept: a listing of its pages the results lack
---leaves it, or the scan taken up brings it back once it ends. The scan kept says nothing of a
---listing posted since it was read, so Scan.Went cannot take that one out (the owner, 2026-12-07:
---an Unidentified Jewelry Crafter Survey Report at 400, read by the scan stopped for the search,
---was not among the search's results, and was in the Market again once Resume Scan had ended).
---@param guildId integer
---@param cover table|nil what the results cover (SearchUtils.Coverage)
---@param now integer
---@return integer|nil taken how many left it; nil where no such scan is held or nothing is judged
local function JudgeApart(guildId, cover, now)
    local apart = Scan.StoppedApart(guildId)
    if not apart or not cover or visit.why then
        return nil
    end
    if visit.apart ~= apart then
        visit.apart, visit.passApart = apart, {}
    end
    if not apartIndex or apartIndex.record ~= apart or apartIndex.count ~= GSL.ScanUtils.ItemCount(apart) then
        local items, sellers = Scan.IndexOf(apart)
        apartIndex = { record = apart, items = items, sellers = sellers, count = GSL.ScanUtils.ItemCount(apart) }
    end
    -- Copies of the rows: the scan kept's judging marks the rows themselves (used, known).
    local rowsByItem = {}
    for _, entry in pairs(visit.pages) do
        for _, row in ipairs(entry.rows) do
            local item = apartIndex.items[row.key]
            if item then
                local sellers = apartIndex.sellers
                local list_ = rowsByItem[item]
                if not list_ then
                    list_ = {}
                    rowsByItem[item] = list_
                end
                list_[#list_ + 1] = { stack = row.stack, price = row.price, sellerName = row.sellerName,
                    seller = row.sellerName and (sellers[row.sellerName] or sellers[GSL.ScanUtils.PackName(row.sellerName)] or -1) or 0 }
            end
        end
    end
    local gone = SearchUtils.Compare(apart.blocks, rowsByItem, cover, visit.spec, now, function(item)
        return Passes(apart, item, visit.passApart)
    end, GSL.ScanUtils.IsPacked(apart) and apart.t0 or nil)
    -- Kept with the listings that went as the scan kept's are (TakePage): a cheaper listing of the
    -- item among the results, or its seller's own in a listing this scan does not hold, says it
    -- likely did not sell.
    local taken = 0
    for _, listing in ipairs(gone) do
        local cheaper, reposted = false, false
        local sellerName = GSL.ScanUtils.SellerName(apart, listing.seller)
        for _, row in ipairs(rowsByItem[listing.item] or {}) do
            if row.price / row.stack < listing.price / listing.stack then
                cheaper = true
            end
            if not row.used and sellerName and row.sellerName and (row.sellerName == sellerName or GSL.ScanUtils.PackName(row.sellerName) == sellerName) then
                reposted = true
            end
        end
        if Scan.WentApart(guildId, listing, cheaper, reposted) then
            taken = taken + 1
        end
    end
    return taken
end

---The page the results list has just taken in, read against the scan kept of the trader.
local function TakePage()
    local search = TraderSearch()
    local results = rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS")
    local guildId = Scan.TraderGuild()
    if not search or guildId ~= visit.guildId then
        visit = nil
        return
    end
    local record = Scan.Record(guildId)
    if not record then
        GSL.Count("searchNoScan")
        return
    end
    ReadNames(search)
    if visit.spec.name and not visit.names then
        visit.why = visit.why or "the names its text stands for were not at hand"
    end
    local pageNumber, onPage, more = search:GetPage(), search:GetNumItemsOnPage(), search:HasNextPage()
    local list = type(results) == "table" and results.searchResultItemDataList or nil
    local now = GetTimeStamp()
    local rows, held = {}, 0
    for slot = 1, onPage do
        local itemData = type(list) == "table" and list[slot] or nil
        if itemData then
            if held == 0 and not Scan.ListIsCurrent(itemData) then
                GSL.Count("searchPageStale")
                return
            end
            held = held + 1
            local key = not itemData.isGuildSpecificItem and StoreUtils.KeyOfLink(itemData.itemLink) or nil
            local stack, price = tonumber(itemData.stackCount), tonumber(itemData.purchasePrice)
            if key and stack and price and stack >= 1 and price >= 0 then
                rows[#rows + 1] = { key = key, link = itemData.itemLink, data = itemData, stack = math.floor(stack), price = math.floor(price),
                    sellerName = ScanUtils.SellerText(itemData.sellerName), expiry = now + math.max(0, math.floor(tonumber(itemData.timeRemaining) or 0)) }
            end
        end
    end
    if onPage > 0 and held == 0 then
        GSL.Count("searchPageStale")
        return
    end
    local startedMs = GetGameTimeMilliseconds()
    local held_ = IndexOf(record)
    -- Pages are read together while one follows another within PAGE_FRESH_S: after a longer
    -- pause the pages before it count no more (listings sold in between move the pages).
    local newest = nil
    for _, entry in pairs(visit.pages) do
        if not newest or entry.at > newest then
            newest = entry.at
        end
    end
    if newest and now - newest > PAGE_FRESH_S then
        visit.pages = {}
    end
    visit.pages[pageNumber] = { rows = rows, more = more == true, at = now }
    SelfCheck(rows, held_.items)

    local rowsByItem = {}
    for _, entry in pairs(visit.pages) do
        for _, row in ipairs(entry.rows) do
            row.used = false
            local item = held_.items[row.key]
            if item then
                -- (A packed scan holds a name with a semicolon in it with a comma: ScanUtils.PackName.)
                row.seller = row.sellerName and (held_.sellers[row.sellerName] or held_.sellers[GSL.ScanUtils.PackName(row.sellerName)] or -1) or 0
                local list_ = rowsByItem[item]
                if not list_ then
                    list_ = {}
                    rowsByItem[item] = list_
                end
                list_[#list_ + 1] = row
            end
        end
    end
    local cover, noCover = SearchUtils.Coverage(visit.pages, visit.sortKind, visit.sortUp)
    local passes = nil
    if not visit.why and cover then
        passes = function(item)
            return Passes(record, item)
        end
    end
    local gone, stayed = SearchUtils.Compare(record.blocks, rowsByItem, cover, visit.spec, now, passes, GSL.ScanUtils.IsPacked(record) and record.t0 or nil)
    -- A failure while asking stops the judging: what was called gone before it is let be.
    if visit.why then
        gone = {}
    end
    -- New: a result no listing of the scan answers, and that was not known before (a listing
    -- the player bought since leaves the scan and stays among the rows).
    local fresh = {}
    for _, row in ipairs(rows) do
        if not row.used and not row.known then
            row.known, row.fresh = true, true
            row.quality, row.name = row.data.displayQuality, Scan.ItemName(row.data)
            fresh[#fresh + 1] = row
        end
    end
    local went = 0
    for _, listing in ipairs(gone) do
        local cheaper, reposted = false, false
        local sellerName = GSL.ScanUtils.SellerName(record, listing.seller)
        for _, row in ipairs(rowsByItem[listing.item] or {}) do
            if row.price / row.stack < listing.price / listing.stack then
                cheaper = true
            end
            if row.fresh and sellerName and row.sellerName and (row.sellerName == sellerName or GSL.ScanUtils.PackName(row.sellerName) == sellerName) then
                reposted = true
            end
        end
        if Scan.Went(guildId, listing, cheaper, reposted) then
            went = went + 1
        end
    end
    local apartWent = JudgeApart(guildId, cover, now)
    local added = Scan.Add(guildId, fresh, held_.items, held_.sellers)
    held_.count = GSL.ScanUtils.ItemCount(record)
    -- The listings of the scan this page showed again were seen now (Scan.Found; the new ones
    -- are stamped as they are added). Not the player's own, nor one he bought since.
    do
        local me = GetDisplayName()
        for _, row in ipairs(rows) do
            if row.used and row.sellerName ~= me then
                Scan.Found(record, row.key, row.price / math.max(1, row.stack), now)
            end
        end
    end
    -- The list's own tables are not held on to past the page.
    for _, row in ipairs(rows) do
        row.data, row.link = nil, nil
    end
    visit.stayed, visit.gone, visit.new = stayed, visit.gone + went, visit.new + added
    last = { name = ScanUtils.Name(record, guildId), text = visit.text, cover = cover, noCover = noCover, stayed = stayed, gone = visit.gone, new = visit.new, why = visit.why,
        scanAt = record.at, at = now }
    GSL.Count("searchPages")
    if logged < LOG_SEARCHES then
        logged = logged + 1
        local spec = visit.spec
        GSL.Log("search at %s (%d): %s; page %d%s, %d row(s): %d of the scan's among the results so far, %d new added; %s; %s; %d item(s) asked about, %d ms%s%s%s", last.name, guildId, visit.text,
            pageNumber + 1, more and "" or " (the last)", #rows, stayed, added, SearchUtils.CoverText(cover, noCover),
            visit.why and ("nothing called gone: " .. visit.why) or (GSL.Fmt("%d gone (taken out of the scan of %s)", went, GSL.QueryUtils.Ago(now - (record.at or now)))
                .. (apartWent and GSL.Fmt(", %d out of the scan stopped early", apartWent) or "")),
            visit.asked, GetGameTimeMilliseconds() - startedMs,
            spec.name and GSL.Fmt("; the text stands for %s name(s), the first \"%s\"", tostring(visit.nameCount), tostring(visit.nameSample)) or "",
            (spec.priceMin or spec.priceMax) and GSL.Fmt("; of the rows %d are inside the price range by the stack's price, %d by the price for one", visit.byStack or 0, visit.byOne or 0) or "",
            logged == LOG_SEARCHES and "; no more searches are logged this UI load" or "")
    end
end

local function OnRequested()
    local search = TraderSearch()
    local guildId = Scan.TraderGuild()
    if not search or not guildId then
        visit = nil
        return
    end
    if search.useLastExecutedSearchFilters and visit and visit.guildId == guildId then
        -- The same filters again: a page turn, or another order (whose pages are another run of pages).
        local field, up, kind = SortOf(search)
        if field ~= visit.sortField or up ~= visit.sortUp then
            visit.sortField, visit.sortUp, visit.sortKind, visit.pages = field, up, kind, {}
        end
    else
        -- Another search. The one before it is let go first: were its filters left standing
        -- for this one's pages (reading the new ones threw), its pages would be judged by them.
        local late = search.useLastExecutedSearchFilters == true
        visit, last = nil, nil
        local ok, created = pcall(Capture, search, guildId, late)
        if ok then
            visit = created
        else
            visit = { guildId = guildId, pages = {}, pass = {}, stayed = 0, gone = 0, new = 0, misfits = 0, asked = 0, spec = { choices = {} }, text = "filters not read", filtered = false,
                why = "reading the search's filters failed: " .. tostring(created) }
            visit.sortField, visit.sortUp, visit.sortKind = SortOf(search)
            GSL.Log("search: reading the filters failed: %s", tostring(created))
        end
    end
    -- A page is taken only for a request that went through the game's search object (this
    -- callback): a request sent past it would be read by filters that are not its own.
    visit.requested, visit.expecting = true, false
end

---@param responseType integer
local function OnAwaiting(responseType)
    if visit and visit.requested and responseType == Global("TRADING_HOUSE_RESULT_SEARCH_PENDING") then
        visit.expecting = true
        local search = TraderSearch()
        if search then
            ReadNames(search)
        end
    end
end

---@param searchState integer
---@param outcome integer
local function OnState(searchState, outcome)
    if not visit or not visit.expecting or searchState ~= Global("TRADING_HOUSE_SEARCH_STATE_COMPLETE") then
        return
    end
    if outcome ~= Global("TRADING_HOUSE_SEARCH_OUTCOME_HAS_RESULTS") and outcome ~= Global("TRADING_HOUSE_SEARCH_OUTCOME_NO_RESULTS") then
        return
    end
    visit.expecting, visit.requested = false, false
    -- A scan under way keeps its own pages. (Searches update scans, a switch through 0.37.3, is fixed on:
    -- GSL.Fixed.searchScans, the lean pass, 2026-12-07; off, a search is only known for what it is.)
    if Scan.IsScanning() or not GSL.Fixed.searchScans then
        return
    end
    TakePage()
end

local function OnClose()
    visit, index, apartIndex = nil, nil, nil
end

---Hear the trader's searches. Once, when the add-on is set up.
---@return boolean hooked
function Search.Initialize()
    local search = TraderSearch()
    if not search or type(search.RegisterCallback) ~= "function" or type(search.CreateSearchTable) ~= "function" then
        state = "no trader search to hear on this client"
        return false
    end
    search:RegisterCallback("OnSearchRequested", GSL.Guard("SearchRequested", OnRequested))
    search:RegisterCallback("OnAwaitingResponse", GSL.Guard("SearchAwaiting", OnAwaiting))
    search:RegisterCallback("OnSearchStateChanged", GSL.Guard("SearchState", OnState))
    if rawget(_G, "EVENT_CLOSE_TRADING_HOUSE") then
        EVENT_MANAGER:RegisterForEvent(GSL.name .. "_Search", EVENT_CLOSE_TRADING_HOUSE, GSL.Guard("SearchClose", OnClose))
    end
    state = "a trader's searches are read against the scan kept of it"
    return true
end

---@param guildId integer the trader whose store is open
---@return boolean the search in hand has a price range or a level range set: filters the game's search by an item leaves as the player set them, and which can hide a listing of that item (HandoffActions)
function Search.Ranged(guildId)
    local spec = visit and visit.guildId == guildId and visit.spec or nil
    return type(spec) == "table" and (spec.priceMin ~= nil or spec.priceMax ~= nil or spec.levels == true)
end

---@param guildId integer the trader whose store is open
---@return string|nil the filters of the search in hand, in words, where it has any; nil where it is the whole store (or was not read)
---@param guildId integer
---@return boolean the search in hand at that guild's store was read, as it was asked for, as the whole store: its filters
---read, none set, the listings not the guild's own items (ScanActions' rule: positive evidence, the re-check's F3)
---@return string|nil why not
function Search.Whole(guildId)
    if not (visit and visit.guildId == guildId) then
        return false, "no search of this store was read"
    end
    if visit.whole then
        return true, nil
    end
    return false, visit.filtered and ("filters set: " .. tostring(visit.text)) or tostring(visit.why or "its filters were not read")
end

function Search.Filtered(guildId)
    if visit and visit.guildId == guildId and visit.filtered then
        return visit.text
    end
    return nil
end

---@return string what the search in hand has told so far, for an alert
function Search.Summary()
    if not last then
        return "Nothing was read against a scan."
    end
    local head = GSL.Fmt("Against the scan of %s: %d listing(s) of it among the results, %d new added", GSL.QueryUtils.Ago(GetTimeStamp() - (last.scanAt or GetTimeStamp())), last.stayed, last.new)
    if last.why then
        return GSL.Fmt("%s; nothing called gone (%s).", head, last.why)
    end
    return GSL.Fmt("%s, %d gone (bought or taken down); %s.", head, last.gone, SearchUtils.CoverText(last.cover, last.noCover))
end

---@return string
function Search.StateText()
    return state
end

GSL.Search = Search

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("SearchActions")
end
