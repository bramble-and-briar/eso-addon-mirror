-- ShoppingListSearchActions.lua: Search List, the active list searched at a guild trader.
--
-- Each entry in turn: the Browse tab's filters are reset (the game's own Reset Search) and the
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
local SearchUtils = SL.SearchUtils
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
local MAX_PAGES = 20            -- pages for one entry: 2,000 listings of one name is past any shopper's need
Search.SUMMARY_DIALOG = "SHOPPING_LIST_SUMMARY"

local run = nil   -- the search under way: { listId, entries, index, results, guildId, guildName, current, setting, entering, ready }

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

local function ShowSummary(summary)
    SL.Chat(summary.lines[1])
    for index = 2, #summary.lines do
        SL.Chat("  " .. summary.lines[index])
    end
    -- The dialog only over the trader's screen: with the trader closed, chat holds the summary.
    local scene = SCENE_MANAGER:GetScene("gamepad_trading_house")
    if scene and scene:IsShowing() and ESO_Dialogs[Search.SUMMARY_DIALOG] then
        ZO_Dialogs_ShowGamepadDialog(Search.SUMMARY_DIALOG, nil, { mainTextParams = { summary.text } })
    end
end

---End the search under way.
---@param stopReason string|nil nil when every entry was searched
local function Finish(stopReason)
    local ended = run
    if not ended then
        return
    end
    if stopReason then
        CancelHeldRequest()
    end
    run = nil
    EVENT_MANAGER:UnregisterForUpdate(WATCH_NAME)
    EVENT_MANAGER:UnregisterForUpdate(READY_NAME)
    ClearPending()
    local summary = SearchUtils.Summarize(ended.results, ended, stopReason)
    SL.Log("search: %s", summary.lines[1])
    SL.Fire(SL.EVENT_SEARCH_FINISHED, summary)
    SL.SafeCall("ShowSummary", ShowSummary, summary)
    if SL.Trader and SL.Trader.Refresh then
        SL.Trader.Refresh()
    end
end

local NextEntry -- defined below; EndEntry moves on to it

---One entry is done: tell the listeners, then the next entry from a zo_callLater.
---@param status string "searched", "no name" or "failed"
---@param allPagesSeen boolean
local function EndEntry(status, allPagesSeen)
    local tally = run and run.current
    if not tally then
        return
    end
    run.current = nil
    local info = SearchUtils.EntryInfo(tally, status, allPagesSeen, run)
    run.results[#run.results + 1] = info
    SL.Log("search: %s at %s: %s, %d page(s), %d listing(s), every page %s", tostring(info.itemLink), tostring(run.guildName), status, info.pages, info.listings, tostring(info.allPagesSeen))
    -- Listeners get a copy: one that changes it changes nothing in the summary.
    local copy = {}
    for k, v in pairs(info) do copy[k] = v end
    SL.Fire(SL.EVENT_ENTRY_SEARCHED, copy)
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

---Set the Browse tab to the item's exact name and nothing else.
---@param itemLink string
---@return boolean named false when the item has no name a trader searches by
local function SetNameOnly(itemLink)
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
    -- ZO_TradingHouseNameSearchFeature_Shared:LoadFromItem: the item's trader name in the exact
    -- name delimiters. Setting it starts the client's name match; DoSearch waits for that.
    feature:LoadFromItem(itemLink)
    run.setting = false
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
        if not SetNameOnly(tally.entry.itemLink) then
            EndEntry("no name", false)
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
    SL.Log("search: page %d of %s %s (try %d of %d)", tally.wanted + 1, tostring(tally.entry.itemLink), reason, tally.tries, MAX_TRIES)
    if tally.tries >= MAX_TRIES then
        run.ready = nil
        EVENT_MANAGER:UnregisterForUpdate(READY_NAME)
        CancelHeldRequest()
        ClearPending()
        EndEntry("failed", false)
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

---A page has arrived: count the entry's listings on it, then the next page or the next entry.
local function TakePage()
    local tally = run.current
    local search = GameSearch()
    local linkStyle = rawget(_G, "LINK_STYLE_DEFAULT")
    local rows = {}
    for slot = 1, search:GetNumItemsOnPage() do
        local _icon, name, _quality, stack, seller, _timeLeft, price = GetTradingHouseSearchResultItemInfo(slot)
        if name ~= "" and stack and stack > 0 then
            rows[#rows + 1] = { link = GetTradingHouseSearchResultItemLink(slot, linkStyle), price = price, stack = stack, seller = seller }
        end
    end
    -- A request given up as unanswered can still be answered late, and the game takes that answer
    -- for the request now out (its IsWaitingForResponseType looks only at the kind of request).
    -- Every listing of a name search carries the name searched for, so a page with listings and
    -- none of that name is the answer to an earlier entry: asked again. A late page that is empty
    -- cannot be told apart from this entry's own empty answer (ARCHITECTURE.md, "Late answers").
    if #rows > 0 then
        local wanted = SearchUtils.TraderName(tally.entry.itemLink)
        local ours = false
        for _, row in ipairs(rows) do
            if SearchUtils.TraderName(row.link) == wanted then
                ours = true
                break
            end
        end
        if not ours then
            Again("came with another item's listings")
            return
        end
    end
    for _, row in ipairs(rows) do
        SearchUtils.Count(tally, StoreUtils.KeyOf(row.link), row.price, row.stack, row.seller)
    end
    tally.pages = tally.pages + 1
    tally.tries, tally.askedMs = 0, nil
    if not search:HasNextPage() then
        EndEntry("searched", true)
    elseif tally.pages >= MAX_PAGES then
        EndEntry("searched", false)
    else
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
        Finish(nil)
        return
    end
    run.current = SearchUtils.NewTally(entry)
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
            EndEntry("no name", false)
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

-- ---------------------------------------------------------------- public

---Whether Search List can start now, and why not.
---@return boolean canStart
---@return string|nil reason
function Search.CanStart()
    if run then
        return false, "a search is under way"
    end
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
    local list = SL.Store.ActiveList()
    if not list or #list.entries == 0 then
        return false, "the active list is empty"
    end
    return true, nil
end

---Search the open guild trader for every entry of the active list, in order. Never buys.
---@return boolean started
---@return string|nil reason why not
function SL.SearchActiveList()
    local canStart, reason = Search.CanStart()
    if not canStart then
        SL.Log("search: not started: %s", tostring(reason))
        return false, reason
    end
    local list = SL.Store.ActiveList()
    local guildId, guildName = GetCurrentTradingHouseGuildDetails()
    -- A copy of the entries: an add or remove during the search changes the next search, not this one.
    local entries = {}
    for index, entry in ipairs(list.entries) do
        entries[index] = entry
    end
    run = { listId = list.id, entries = entries, index = 0, results = {}, total = #entries, guildId = guildId, guildName = guildName,
        current = nil, setting = false, entering = false }
    SL.Log("search: list %d (%d entries) at %s (%s)", list.id, #entries, tostring(guildName), tostring(guildId))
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

---@return boolean a Search List is under way
function SL.IsSearching()
    return run ~= nil
end

---Stop the search under way. The entries searched so far are in the summary.
function SL.StopSearch()
    Finish("stopped by the player")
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
        SL.Log("search: the trader's search object is not there")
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
    if rawget(_G, "ZO_Dialogs_RegisterCustomDialog") and rawget(_G, "GAMEPAD_DIALOGS") then
        ZO_Dialogs_RegisterCustomDialog(Search.SUMMARY_DIALOG, {
            canQueue = true,
            gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
            title = { text = SL.displayName },
            mainText = { text = "<<1>>" },
            buttons = { { keybind = "DIALOG_NEGATIVE", text = SI_DIALOG_CANCEL } },
        })
    end
end

SL.Search = Search
