-- ShoppingListSearchActions.lua: the searches the player starts at a guild trader from the
-- Shopping Lists picker (ShoppingListTraderActions.lua): one entry (Search), every entry of a list
-- in turn, each through every page of its search (Search List), or an item's counterpart until
-- found (Search Plan on a furnishing, Search Furnishing on a furnishing plan). Never by itself.
-- An entry is an item, searched by its exact name and nothing else, or a saved search (words, a
-- category and its filters, in the game's own form), loaded whole as the game's Search History
-- loads one (TRADING_HOUSE_SEARCH:LoadSearchTable); every listing a saved search shows is a find.
-- Search List goes on to the list's end whatever it finds: each page stays on show through the
-- trader's ~3 s between requests, and every add-on watching the trader's results sees every page.
-- Stopped short, it keeps its place for that list at that trader (the guild), for the UI load:
-- Search List on the same list there again resumes at the item it stopped on.
--
-- Each item in turn: the Browse tab's filters are reset (the game's own Reset Search) and the
-- item's exact name is loaded into the gamepad name search (the game's own feature, the half of
-- "Search From Item" that sets the name), then the Browse tab's own Search runs
-- (TRADING_HOUSE_GAMEPAD:EnterBrowseResults). Later pages are asked for by number through the
-- same search object (targetPage, useLastExecutedSearchFilters, DoSearch), so the add-on never
-- sends a request itself: every add-on that watches the trader's results sees every page. Why
-- this route, and the source lines that show it, are in ARCHITECTURE.md.
--
-- Every request waits in this file until the game's search can send it at once
-- (TRADING_HOUSE_SEARCH:CanPerformSearch: no cooldown, no name match pending, no answer awaited).
-- The game's own DoSearch would hold it back as well, but the trader screen locks every button,
-- Back included, from the moment a search is asked for until its answer: asked early, the screen
-- would stay locked through each ~3 s cooldown and the player could never stop the run.
--
-- A page that does not come is asked for again, up to MAX_TRIES: a refusal (the search's
-- "OnResponseReceived" with a result that is not success), a timeout ("OnResponseTimeout"), and no
-- word at all (this file's own watch, ANSWER_WAIT_MS). Never inside the search's own callbacks:
-- the next request is asked for from a zo_callLater, since the trader screen's own listeners on
-- the same callback are still to run.
local SL = ShoppingList
local StoreUtils = SL.StoreUtils
local Search = {}

local WATCH_NAME = "ShoppingListSearchWatch"
local READY_NAME = "ShoppingListSearchReady"
local EVENT_NAMESPACE = "ShoppingListSearch"
local WATCH_MS = 1000           -- how often the watch looks for a request with no word
local READY_POLL_MS = 100       -- how often a request waiting for the game's search looks again
local ANSWER_WAIT_MS = 15000    -- a request with no word for this long is asked again (a page takes about 3 s)
local ASK_GAP_MS = 200          -- from a page taken to the next request: out of the search's callback
local RETRY_MS = 3000           -- after a refusal, times the tries so far: the game allows a request about every 3 s
local MAX_TRIES = 3             -- requests for one page before its entry is given up
local MAX_PAGES = 20            -- pages for one item: 2,000 listings of one name is past any shopper's need
-- The trader's category of furnishing plans, every subcategory: the game names it by its special
-- ingredient type (tradinghousecategories_shared.lua:724-726, 1502; its "all" subcategory :281-284).
local PLAN_CATEGORY_FORMAT = "ConsumableRecipe%d"
local ALL_SUBCATEGORIES = "AllSubcategories"

-- The search under way: { mode, listId, listName, guildId, entries, index, current, setting,
-- entering, ready, found, foundCount }. mode: "pick", one item chosen in the picker, done once
-- its first page is on show; "list", every item of a list, every page of each, to the list's end;
-- "seek", an item's counterpart, page by page until found (found: the link of the listing that
-- ended it). An entry with planOf (a furnishing's item id) seeks that furnishing's plan.
local run = nil
-- Where a Search List stopped short, by list id and then the trader's guild id: { entry, index,
-- foundCount }. Kept for the UI load (not saved): the same list searched again at the same trader
-- resumes there; another trader's place is its own.
local paused = {}
-- The Browse search as this file last set it (CreateSearchTable after the load): the prompt offers
-- to save only a search the player set up himself, not one of its own searches still standing.
local lastSet = nil

---The name an item is listed under at a trader, in lower case: every listing a name search
---finds carries the name searched for.
---@param itemLink string
---@return string
local function TraderName(itemLink)
    return string.lower(GetItemLinkTradingHouseItemSearchName(itemLink) or "")
end

---The item's name for the player.
local function NameOf(itemLink)
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(itemLink))
end

---What an entry is called for the player: a saved search's label, else its item's name.
local function EntryName(entry)
    return entry.query and tostring(entry.label) or NameOf(entry.itemLink)
end

local function GameSearch() return rawget(_G, "TRADING_HOUSE_SEARCH") end
local function TradingHouse() return rawget(_G, "TRADING_HOUSE_GAMEPAD") end
local function BrowseTab() return rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE") end

---@return table|nil the search's name search feature, there only while a trader is open
local function NameFeature()
    local search = GameSearch()
    return search and search.features and search.features.nameSearchFeature or nil
end

---Leave the game's search as the player's next search expects it: no page pending, fresh filters.
---A page asked for and held back leaves both in the search object (seen with Guild Sales Ledger).
local function ClearPending()
    local search = GameSearch()
    if search and search.targetPage ~= nil then
        search.targetPage = nil
        search.useLastExecutedSearchFilters = false
    end
end

---Give up a request the search still holds back. Its CancelPendingSearch sets the search's state
---to none, which this file otherwise reads as the player's Back: run.setting marks it as ours.
local function CancelHeldRequest()
    local search = GameSearch()
    if search and search.waitingToSearch then
        if run then run.setting = true end
        SL.SafeCall("CancelPendingSearch", search.CancelPendingSearch, search)
        if run then run.setting = false end
    end
end

---What the player is told as a run ends, by why it ended.
---@param ended table the run
---@param outcome string "found", "none", "done", "picked", "no name", "failed", or why it was stopped
local function Tell(ended, outcome)
    local entry = ended.entries[ended.index]
    if outcome == "found" then
        SL.Alert(SL.Fmt("found here: %s", ended.found and NameOf(ended.found) or EntryName(entry)))
    elseif outcome == "none" or (outcome == "done" and ended.foundCount == 0) then
        SL.Alert(SL.Fmt("%s: none here", tostring(ended.listName)))
    elseif outcome == "done" then
        SL.Alert(SL.Fmt("%s: searched all %d, %d here", tostring(ended.listName), #ended.entries, ended.foundCount))
    elseif ended.mode == "list" and outcome ~= "another search was asked for" then
        -- Its place is kept (Keep, below): told so, whatever stopped it.
        SL.Alert(SL.Fmt("search stopped at %d of %d: Search List resumes it here", ended.index, #ended.entries))
    elseif outcome == "no name" then
        SL.Alert(SL.Fmt("%s cannot be searched by name", EntryName(entry)))
    elseif outcome == "failed" then
        SL.Alert("the trader did not answer")
    elseif outcome ~= "picked" and outcome ~= "the trader was closed" then
        -- Back, L3, another search: why is in the log.
        SL.Alert("search stopped")
    end
end

---A Search List's place as it ends: kept where it stopped short, let go where it ran its course.
---@param ended table the run
---@param stopped boolean
local function Keep(ended, stopped)
    if ended.mode ~= "list" or not ended.listId then
        return
    end
    local entry = ended.entries[ended.index]
    local byGuild = paused[ended.listId] or {}
    paused[ended.listId] = byGuild
    if stopped and entry then
        byGuild[ended.guildId] = { entry = entry, index = ended.index, foundCount = ended.foundCount }
    else
        byGuild[ended.guildId] = nil
    end
end

---End the search under way.
---@param outcome string "found", "none", "done" or "picked" when it ran its course; else why it stopped
local function Finish(outcome)
    local ended = run
    if not ended then
        return
    end
    local stopped = outcome ~= "found" and outcome ~= "none" and outcome ~= "done" and outcome ~= "picked"
    if stopped then
        CancelHeldRequest()
    end
    Keep(ended, stopped)
    run = nil
    EVENT_MANAGER:UnregisterForUpdate(WATCH_NAME)
    EVENT_MANAGER:UnregisterForUpdate(READY_NAME)
    ClearPending()
    SL.SafeCall("Tell", Tell, ended, outcome)
    if SL.Trader and SL.Trader.Refresh then
        SL.Trader.Refresh()
    end
end

local NextEntry -- defined below; EndEntry moves on to it

---One item is done (every page read, or given up): the next item, from a zo_callLater; a single
---item chosen in the picker ends the run.
---@param status string "searched", "no name" or "failed"
local function EndEntry(status)
    local tally = run and run.current
    if not tally then
        return
    end
    run.current = nil
    if run.mode == "pick" then
        Finish(status == "searched" and "picked" or status)
        return
    end
    local current = run
    zo_callLater(SL.Guard("SearchNextEntry", function()
        if run == current then
            NextEntry()
        end
    end), ASK_GAP_MS)
end

---Run send once the game's search can send a request at once, for the entry under way: now, or
---from a poll every READY_POLL_MS. One request waits at a time; a newer one takes its place.
---@param tally table the entry the request is for
---@param send function
local function WhenReady(tally, send)
    local function TrySend()
        if not (run and run.current == tally and run.ready == send) then
            -- The entry ended, the run ended, or a newer request took this one's place.
            if not (run and run.ready) then
                EVENT_MANAGER:UnregisterForUpdate(READY_NAME)
            end
            return false
        end
        local search = GameSearch()
        if not (search and search.features and search:CanPerformSearch()) then
            return false
        end
        run.ready = nil
        EVENT_MANAGER:UnregisterForUpdate(READY_NAME)
        local ok, err = pcall(send)
        if not ok then
            Finish(SL.Fmt("error: %s", tostring(err)))
        end
        return true
    end
    run.ready = send
    if not TrySend() then
        -- The game keeps the first handler registered under a name: an older poll goes first.
        EVENT_MANAGER:UnregisterForUpdate(READY_NAME)
        EVENT_MANAGER:RegisterForUpdate(READY_NAME, READY_POLL_MS, SL.Guard("SearchReady", TrySend))
    end
end

---Set the Browse tab to the entry's search: the item's exact name and nothing else; for a plan
---sought (entry.planOf) the furnishing's name, not exact, since a plan's name holds it, in the
---furnishing plans' category; for a saved search, the search whole.
---@param entry table
---@return boolean named false when the search would list the whole store: an item with no name a
---trader searches by, or a saved search with no words and no category
local function SetNameOnly(entry)
    local itemLink = entry.itemLink
    local feature = NameFeature()
    local browse = BrowseTab()
    run.setting = true
    if browse and browse.ResetSearch then
        -- The game's own Reset Search (the Browse tab's right stick): every feature to its default.
        browse:ResetSearch()
    else
        for _, other in pairs(GameSearch().features) do
            other:ResetSearch()
        end
    end
    if entry.query then
        -- ZO_TradingHouseSearch:LoadSearchTable (tradinghouse_shared.lua:338-342): every feature
        -- loads its part, as the game's Search History does (gamepad/tradinghousesearchhistory_gamepad.lua:38).
        -- Words not in exact delimiters start the client's name match; DoSearch waits for it.
        GameSearch():LoadSearchTable(entry.query)
        run.setting = false
        lastSet = GameSearch():CreateSearchTable()
        return StoreUtils.Narrows(entry.query)
    elseif entry.planOf then
        local planCategory = string.format(PLAN_CATEGORY_FORMAT, PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING)
        GameSearch().features.searchCategoryFeature:SelectCategory(planCategory, ALL_SUBCATEGORIES)
        feature:SetSearchText(GetItemLinkTradingHouseItemSearchName(itemLink) or "")
    else
        -- ZO_TradingHouseNameSearchFeature_Shared:LoadFromItem: the item's trader name in the exact
        -- name delimiters. Setting it starts the client's name match; DoSearch waits for that.
        feature:LoadFromItem(itemLink)
    end
    run.setting = false
    lastSet = GameSearch():CreateSearchTable()
    -- An item with no trader name leaves the name empty, and a search with an empty name lists the
    -- whole store: never sent.
    return feature:GetSearchText() ~= ""
end

---Ask for an entry's first page, the way the Browse tab's Search button does. Two waits: for the
---trader's cooldown before the filters change (Reset Search empties the results the player is
---looking at), then for the name match the new name starts, so the game sends at once.
local function AskFirstPage()
    local tally = run.current
    tally.wanted = 0
    tally.asks = tally.asks + 1
    -- The watch counts from here: a request that cannot go out for ANSWER_WAIT_MS is asked again.
    tally.askedMs = GetGameTimeMilliseconds()
    WhenReady(tally, function()
        if not SetNameOnly(tally.entry) then
            EndEntry("no name")
            return
        end
        WhenReady(tally, function()
            tally.askedMs = GetGameTimeMilliseconds()
            -- EnterBrowseResults takes the results list down while the search runs; that is not
            -- the player's Back (Search.OnResultsLeft).
            run.entering = true
            local ok, err = pcall(TradingHouse().EnterBrowseResults, TradingHouse())
            if run then
                run.entering = false
            end
            if not ok then
                error(err)
            end
        end)
    end)
end

---Ask for a later page of the entry's search, by number, with the filters that search ran with.
---The page number goes into the game's search only when it is sent, so nothing waits there.
---@param pageIndex integer the first page is 0
local function AskPage(pageIndex)
    local tally = run.current
    tally.wanted = pageIndex
    tally.asks = tally.asks + 1
    tally.askedMs = GetGameTimeMilliseconds()
    WhenReady(tally, function()
        local search = GameSearch()
        tally.askedMs = GetGameTimeMilliseconds()
        search.targetPage = pageIndex
        search.useLastExecutedSearchFilters = true
        search:DoSearch()
    end)
end

---The page wanted did not come: ask again after waitMs, or give the entry up.
---@param reason string
---@param waitMs integer|nil
local function Again(reason, waitMs)
    local tally = run and run.current
    if not tally then
        return
    end
    tally.tries = tally.tries + 1
    if tally.tries >= MAX_TRIES then
        run.ready = nil
        EVENT_MANAGER:UnregisterForUpdate(READY_NAME)
        CancelHeldRequest()
        ClearPending()
        EndEntry("failed")
        return
    end
    tally.askedMs = GetGameTimeMilliseconds()   -- the watch counts from here: the wait and the answer fall inside it
    local asks = tally.asks
    zo_callLater(SL.Guard("SearchAskAgain", function()
        if run and run.current == tally and tally.asks == asks then
            -- The first page is asked for afresh, filters and all: a first request that never went
            -- out leaves the last executed filters those of the entry before.
            if tally.wanted == 0 then
                AskFirstPage()
            else
                AskPage(tally.wanted)
            end
        end
    end), math.max(waitMs or 0, ASK_GAP_MS))
end

---Whether a listing answers the entry's search, and whether it is the item sought. A name search
---finds only listings of the name searched; a search for a plan finds only furnishing plans, and
---the plan sought is the one whose result is the entry's furnishing. A saved search's every
---listing is its own and a find: its words match names the add-on cannot read back, so a late
---answer of another entry is not told apart there (ARCHITECTURE.md, "Late answers").
---@return boolean ours, boolean found
local function Judge(entry, wanted, itemLink)
    if entry.query then
        return true, true
    elseif entry.planOf then
        local made = GetItemLinkRecipeResultItemLink(itemLink) or ""
        return made ~= "", made ~= "" and GetItemLinkItemId(made) == entry.planOf
    end
    return TraderName(itemLink) == wanted, StoreUtils.Matches(entry, itemLink)
end

---A page has arrived. Search: it ends the run. Search Plan or Furnishing: the item found ends it.
---Search List: an item found is told once, and the item's next page or the next item follows.
local function TakePage()
    local tally = run.current
    local search = GameSearch()
    local linkStyle = rawget(_G, "LINK_STYLE_DEFAULT")
    local wanted = tally.entry.query and "" or TraderName(tally.entry.itemLink)
    local listed, ours, found = false, false, nil
    for slot = 1, search:GetNumItemsOnPage() do
        local _icon, name, _quality, stack = GetTradingHouseSearchResultItemInfo(slot)
        if name ~= "" and stack and stack > 0 then
            local itemLink = GetTradingHouseSearchResultItemLink(slot, linkStyle)
            local isOurs, isFound = Judge(tally.entry, wanted, itemLink)
            listed = true
            ours = ours or isOurs
            found = found or (isFound and itemLink or nil)
        end
    end
    -- A request given up as unanswered can still be answered late, and the game takes that answer
    -- for the request now out (its IsWaitingForResponseType looks only at the kind of request).
    -- Every listing of a name search carries the name searched for, so a page with listings and
    -- none of that name is the answer to an earlier item: asked again. A late page that is empty
    -- cannot be told apart from this item's own empty answer (ARCHITECTURE.md, "Late answers").
    if listed and not ours then
        Again("came with another item's listings")
        return
    end
    tally.pages = tally.pages + 1
    tally.tries, tally.askedMs = 0, nil
    if run.mode == "list" and found and not tally.found then
        tally.found = true
        run.foundCount = run.foundCount + 1
        SL.Alert(SL.Fmt("found here: %s (%d of %d)", tally.entry.query and EntryName(tally.entry) or NameOf(found), run.index, #run.entries))
    end
    if run.mode == "pick" or (run.mode == "seek" and found) then
        -- The page stays on show: the item found, or the one item the player chose.
        run.current = nil
        run.found = found
        Finish(run.mode == "seek" and "found" or "picked")
    elseif not search:HasNextPage() or tally.pages >= MAX_PAGES then
        EndEntry("searched")
    else
        -- A name search shows every item of that name: this item may be on a later page.
        local nextPage = search:GetPage() + 1
        zo_callLater(SL.Guard("SearchNextPage", function()
            if run and run.current == tally then
                AskPage(nextPage)
            end
        end), ASK_GAP_MS)
    end
end

NextEntry = function()
    run.index = run.index + 1
    local entry = run.entries[run.index]
    if not entry then
        Finish(run.mode == "list" and "done" or "none")
        return
    end
    run.current = { entry = entry, wanted = 0, pages = 0, tries = 0, asks = 0, askedMs = nil }
    AskFirstPage()
end

-- ---------------------------------------------------------------- the search's own callbacks

---The search's "OnSearchStateChanged". The game's results list registered its listener at UI
---load, before any add-on, so by now it has taken the page in.
local function OnSearchState(searchState, searchOutcome)
    if not run or run.setting or not run.current then
        return
    end
    local tally = run.current
    if searchState == TRADING_HOUSE_SEARCH_STATE_NONE then
        -- The search was given up: the player's Back with a request held back, or the guild changed.
        Finish("the search was given up")
    elseif searchState == TRADING_HOUSE_SEARCH_STATE_COMPLETE then
        if searchOutcome == TRADING_HOUSE_SEARCH_OUTCOME_HAS_RESULTS or searchOutcome == TRADING_HOUSE_SEARCH_OUTCOME_NO_RESULTS then
            local page = GameSearch():GetPage()
            if page ~= tally.wanted then
                -- The answer to an earlier request (one given up as unanswered, say).
                Again(SL.Fmt("was due and page %d came", page + 1))
                return
            end
            TakePage()
        elseif searchOutcome == TRADING_HOUSE_SEARCH_OUTCOME_NAME_SEARCH_TOO_SHORT or searchOutcome == TRADING_HOUSE_SEARCH_OUTCOME_NO_NAME_MATCHES then
            -- The game's DoSearch found the name matches no item and sent no request.
            EndEntry("no name")
        end
        -- TRADING_HOUSE_SEARCH_OUTCOME_ALL_RESULTS_PURCHASED: the player's own purchase; nothing to do.
    end
end

---The search's "OnResponseReceived": a search request answered with anything but success.
local function OnResponse(responseType, result)
    if not (run and run.current) or responseType ~= TRADING_HOUSE_RESULT_SEARCH_PENDING or result == TRADING_HOUSE_RESULT_SUCCESS then
        return
    end
    Again(SL.Fmt("was refused (result %s)", tostring(result)), RETRY_MS * (run.current.tries + 1))
end

---The search's "OnResponseTimeout": the game's own word that no answer came.
local function OnTimeout()
    if run and run.current then
        Again("timed out")
    end
end

---Every second while a search runs: a request with no word for ANSWER_WAIT_MS. The game has no
---word for that case, and its search would wait for ever.
local function Watch()
    local tally = run and run.current
    if not tally or not tally.askedMs or GetGameTimeMilliseconds() - tally.askedMs < ANSWER_WAIT_MS then
        return
    end
    -- What holds a request back in the game's search, put right where it stands for no reason
    -- (the same two fields Guild Sales Ledger's page turner clears).
    local search = GameSearch()
    local remaining = GetTradingHouseCooldownRemaining and GetTradingHouseCooldownRemaining() or 0
    if search.hasSearchCooldown and remaining == 0 then
        search.hasSearchCooldown = false
    end
    if search.awaitingResponseType ~= nil and not search.awaitingResponseTimedOut then
        search.awaitingResponseTimedOut = true
    end
    Again(SL.Fmt("had no answer in %d s", ANSWER_WAIT_MS / 1000))
end

-- ---------------------------------------------------------------- the add-on's own (not the API)

---Whether a search can start now, and why not.
---@return boolean canStart
---@return string|nil reason
local function CanStart()
    local search = GameSearch()
    if not (search and search.IsAtTradingHouse and search:IsAtTradingHouse()) then
        return false, "not at a guild trader"
    end
    local tradingHouse = TradingHouse()
    if not (NameFeature() and tradingHouse and tradingHouse.EnterBrowseResults) then
        return false, "the trader's search is not there"
    end
    if tradingHouse.IsInSearchMode and not tradingHouse:IsInSearchMode() then
        return false, "open the trader's Browse tab"
    end
    return true, nil
end

---Start a run over entries (the list's own entry tables, copied into a new array: an add or
---remove meanwhile changes the next run, not this one).
---@param mode string "pick", "list" or "seek"
---@param from table|nil a Search List's start: { listId, index (the first entry searched), foundCount }
local function Start(entries, mode, listName, from)
    if run then
        Finish("another search was asked for")
    end
    local canStart, reason = CanStart()
    if not canStart or #entries == 0 then
        reason = reason or "the list is empty"
        SL.Alert(SL.Fmt("no search: %s", reason))
        return false, reason
    end
    run = { mode = mode, listName = listName, entries = entries, index = from and from.index - 1 or 0,
        listId = from and from.listId, guildId = GetSelectedTradingHouseGuildId(), foundCount = from and from.foundCount or 0,
        current = nil, setting = false, entering = false }
    EVENT_MANAGER:RegisterForUpdate(WATCH_NAME, WATCH_MS, SL.Guard("SearchWatch", Watch))
    local ok, err = pcall(NextEntry)
    if not ok then
        Finish(SL.Fmt("error: %s", tostring(err)))
        error(err)
    end
    if SL.Trader and SL.Trader.Refresh then
        SL.Trader.Refresh()
    end
    return true, nil
end

---Search the open guild trader for one item of a list, by its exact name. Never buys.
---@param entry table the list's entry
---@return boolean started
function Search.Pick(entry)
    return Start({ entry }, "pick", nil)
end

---Where a Search List of this list stopped short at the open trader: the entry it stopped on, by
---its place in the list as the list stands now. nil where none stopped here, or its entry is gone
---and its place is past the list's end.
---@param listId integer
---@param entries table the list's entries
---@return integer|nil index, table|nil held
local function PausedAt(listId, entries)
    local held = paused[listId] and paused[listId][GetSelectedTradingHouseGuildId()]
    if not held then
        return nil, nil
    end
    for index, entry in ipairs(entries) do
        if entry == held.entry then
            return index, held
        end
    end
    -- Its entry was taken off the list meanwhile: the entry now in its place.
    if held.index <= #entries then
        return held.index, held
    end
    return nil, nil
end

---Search the open guild trader for every item of a list in turn, every page of each, to the
---list's end; where a Search List of it stopped short at this trader, from the item it stopped on.
---@param listId integer
---@return boolean started
function Search.List(listId)
    local list = SL.Store.List(listId)
    local entries = {}
    for index, entry in ipairs(list and list.entries or entries) do
        entries[index] = entry
    end
    local at, held = PausedAt(listId, entries)
    local from = { listId = listId, index = at or 1, foundCount = held and held.foundCount or 0 }
    return Start(entries, "list", list and list.name, from)
end

---Where a Search List of this list would resume at the open trader, and of how many.
---@param listId integer
---@return integer|nil index, integer|nil total
function Search.Resumable(listId)
    local list = SL.Store.List(listId)
    local entries = list and list.entries or {}
    local at = list and PausedAt(listId, entries)
    if at then
        return at, #entries
    end
    return nil, nil
end

---What an item's counterpart at a trader is: "plan" for a furnishing (whether it has one is
---known only by searching), "furnishing" for a furnishing plan, nil for any other item and for a
---saved search (no link).
---@param itemLink string|nil
---@return string|nil
function Search.CounterpartOf(itemLink)
    if type(itemLink) ~= "string" then
        return nil
    elseif IsItemLinkFurnitureRecipe(itemLink) then
        return "furnishing"
    elseif IsItemLinkPlaceableFurniture(itemLink) then
        return "plan"
    end
    return nil
end

---Search the open guild trader for an item's counterpart, page by page until found: a
---furnishing's plan (its name in the furnishing plans' category, the listing whose result is this
---furnishing), or a plan's furnishing (its exact name). Never buys.
---@param itemLink string a furnishing or a furnishing plan
---@return boolean started
function Search.Counterpart(itemLink)
    local kind = Search.CounterpartOf(itemLink)
    local sought, label
    if kind == "plan" then
        sought, label = { itemLink = itemLink, planOf = GetItemLinkItemId(itemLink) }, SL.Fmt("plan for %s", NameOf(itemLink))
    elseif kind == "furnishing" then
        local made = GetItemLinkRecipeResultItemLink(itemLink)
        local itemId, quality = StoreUtils.ItemOf(made)
        sought, label = { itemLink = made, itemId = itemId, quality = quality }, NameOf(made)
    else
        return false, "no counterpart"
    end
    return Start({ sought }, "seek", label)
end

---Whether a search is the one this file last set on the Browse tab (an item's, a plan's, a saved one).
---@param searchTable table
---@return boolean
function Search.IsOwn(searchTable)
    return lastSet ~= nil and StoreUtils.SameSearch(lastSet, searchTable)
end

---@return boolean a search is under way
function Search.IsRunning()
    return run ~= nil
end

---How far Search List has got: the item under way and how many there are; nil for none.
---@return integer|nil index, integer|nil total
function Search.Progress()
    if run and run.mode == "list" then
        return run.index, #run.entries
    end
    return nil, nil
end

---Stop the search under way, at once.
---@param reason string
function Search.Stop(reason)
    Finish(reason)
end

---The results list was taken down (its Deactivate): the player's Back, unless the add-on's own
---Search did it.
function Search.OnResultsLeft()
    if run and not run.entering and not run.setting then
        Finish("the results were left")
    end
end

function Search.Initialize()
    local search = GameSearch()
    if not (search and search.RegisterCallback) then
        return
    end
    -- Registered at add-on load, so after the game's own listeners (the results list, the trader
    -- screen): when these run, the game has taken the page in.
    search:RegisterCallback("OnSearchStateChanged", SL.Guard("OnSearchStateChanged", OnSearchState))
    search:RegisterCallback("OnResponseReceived", SL.Guard("OnResponseReceived", OnResponse))
    search:RegisterCallback("OnResponseTimeout", SL.Guard("OnResponseTimeout", OnTimeout))
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_CLOSE_TRADING_HOUSE, SL.Guard("OnCloseTrader", function()
        Finish("the trader was closed")
    end))
end

SL.Search = Search
