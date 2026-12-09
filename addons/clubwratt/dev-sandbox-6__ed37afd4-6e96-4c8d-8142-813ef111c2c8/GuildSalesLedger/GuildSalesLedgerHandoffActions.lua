-- GuildSalesLedgerHandoffActions.lua: from a row of the Market at a guild trader to that trader's
-- own listing of the row's item, ready for the game's own Buy.
--
-- The user, 2026-12-06, about 21:40: "There needs to be some sort of handoff when I'm at a
-- trader. If I'm performing a scan or just finished performing a scan, there needs to be a way
-- for me to select an item. It searches the guild trader and shows me the guild trader listing
-- so that I can buy the item."
--
-- Through 0.49.0 one button on a row of the Market table while it was up inside a trader's scene (the third face
-- button pressed: Search Trader; "At <guild>" on a row of another trader's listing). The button is gone (James,
-- 2026-12-07, of 0.49.0: "I do think you should remove the regular triangle press because we're not going to need that
-- anymore. Also, it sometimes shows the wrong trader name and stuff like that, like we're not even at the kiosk, so
-- remove the regular triangle press for now."): the row's Buy (the same button held, BuyActions) begins this search
-- itself for a listing whose id no page of the visit showed (Handoff.Begin with its onShown), and the shortlist begins
-- it at the trader that holds a marked item. The search is the game's own Search From Item, the button a trader's
-- results have themselves (tradinghouse_browseresults_gamepad.lua:385-399, tradinghouse_gamepad.lua
-- :623-628): TRADING_HOUSE_SEARCH:LoadSearchItem(link), which puts the item's exact name into the
-- trader's filters, then TRADING_HOUSE_GAMEPAD:EnterBrowseResults(), the Browse tab's own Search.
-- Nothing here buys, lists or cancels: the trader's results come up with the cursor on the
-- listing, and Buy is the game's button under the player's thumb.
--
-- The order of things, each a `handoff:` line in the log:
--   1. a scan turning the trader's pages is stopped first, as Back out of the table stops it
--      (Scan.Stop: what it read is kept, and the trader's own Resume Scan takes it up later);
--   2. the trader is asked nothing until it can answer at once: the game's search sends a request
--      only where CanPerformSearch() holds (no answer awaited, no cooldown, no name being matched:
--      tradinghouse_shared.lua:529-558) and otherwise queues it and locks the trader's screen, so
--      the handoff waits for that word itself, the table still up (Back there gives the handoff up);
--   3. the table steps aside (Table.StepAside: no scene; its fragment stays in the trader's scene
--      and its rows are held, as for the preview at a trader) and the search is sent;
--   4. the page comes: the listing is looked for by its item, price for one and stack (and its
--      seller where the row names one), the cursor is put on it and its row framed as a deal's is
--      (Deals asks IsFound as it sets a row up);
--   5. Back on the trader's results returns to the Market on the row it left (Table.StepBack);
--      a search that brings nothing, is refused or is not answered returns there at once.
--
-- No scene is shown, pushed or swapped by any of it: at a trader that ends the visit
-- (ARCHITECTURE.md, "Why the table over the trader failed").
-- From the game's source and run offline only; not seen on a console.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local HandoffUtils = GSL.HandoffUtils

local Handoff = {}

local WAIT_MS = 100             -- between two looks at whether the trader can take a search
local MAX_WAIT_MS = 15000       -- a trader that cannot take one within this is left alone
local ANSWER_MS = 20000         -- a search sent and not answered within this is given up
local SETTLE_MS = 50            -- after a page arrives: the results list has taken it in by then
local BACK_MS = 20              -- after the results were left: the game's Back has finished by then
local SEEK_MS = 150             -- between two looks at whether the Market, up again, has read its rows
local SEEK_TRIES = 200
local PREVIEW_SCENE = "tradingHousePreview_Gamepad"    -- the game's own preview of a listing (tradinghouse_browseresults_gamepad.lua:494)
Handoff.BACK_NAME = "Back to Market"

-- The handoff under way, nil between two: { key, name, link, each, stack, seller, traderId,
--   origin ("table": from a row of the Market, to which Back returns; else the word of who asked),
--   phase ("waiting": for the trader; "searching": sent; "shown": the trader's results are up),
--   startedMs, sentMs, loaded (the item is in the trader's filters), found (the listing, as the
--   results list holds it), gone (it is known to be no longer listed), verdict (what was said of
--   a listing not found), onEnd (told once how it ended, and what would have been said),
--   onShown (told once the trader's results are up; who gives one says the words himself),
--   live (the scan's deals, Scan.Live, as the search was sent) }
local run = nil
local missing = nil     -- why the button is not offered, as last logged
local listening = false -- Initialize heard the trader's search: without it a search would never be seen to end
local tickDue = false   -- a look at the trader is due (one timer at a time, whatever began it)
local backEntry, backWas = nil, nil     -- the trader's results' own Back entry while it reads Back to Market, and its name of before
local seekKey, seekTries = nil, 0       -- the item whose row the Market, up again, is to put its cursor on

local function Alert(text)
    local alert = rawget(_G, "ZO_Alert")
    if alert and rawget(_G, "UI_ALERT_CATEGORY_ALERT") then
        alert(UI_ALERT_CATEGORY_ALERT, nil, text)
    end
end

---The game's pieces a handoff stands on, looked for each time.
---@return table|nil search TRADING_HOUSE_SEARCH
---@return table|nil trader TRADING_HOUSE_GAMEPAD
---@return table|nil results the trader's results list
---@return string|nil why one is missing
local function Parts()
    local search, trader, results = rawget(_G, "TRADING_HOUSE_SEARCH"), rawget(_G, "TRADING_HOUSE_GAMEPAD"), rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS")
    local why = nil
    if type(search) ~= "table" or type(search.LoadSearchItem) ~= "function" or type(search.CanPerformSearch) ~= "function" or type(search.GetSearchState) ~= "function" then
        why = "the game's trader search or its search by an item is not there"
    elseif type(search.features) ~= "table" then
        why = "the trader's search has no filters to load an item into"
    elseif type(trader) ~= "table" or type(trader.EnterBrowseResults) ~= "function" then
        why = "the trader screen's Search is not there"
    elseif type(results) ~= "table" or type(results.IsActive) ~= "function" or type(results.searchResultItemDataList) ~= "table" then
        why = "the trader's results list is not as expected"
    elseif type(rawget(_G, "zo_callLater")) ~= "function" then
        why = "the game's timer is not there"
    end
    if why then
        return nil, nil, nil, why
    end
    return search, trader, results, nil
end

---@return boolean the game has what a handoff needs; where not, the log says why, once per reason
function Handoff.Ready()
    local _search, _trader, _results, why = Parts()
    if not why and not listening then
        why = "the handoff's listeners on the trader's search are not set up"
    end
    if why then
        if missing ~= why then
            missing = why
            GSL.Log("handoff: not offered: %s", why)
        end
        return false
    end
    missing = nil
    return true
end

---The listing of the row the table's cursor is on: a row of the Market stands for its
---representative listing, a row of listings is one. Values, not a table: asked at every move of
---the cursor (the button's name and whether it shows).
---@param screen table the table's screen
---@return string|nil key the item; nil where the row is no listing
---@return string|nil name
---@return integer|nil traderId the guild whose trader holds it
---@return number|nil each its price for one
---@return integer|nil stack
---@return string|nil seller where the row names one
function Handoff.ListingOf(screen)
    local entry = screen and screen:GetSelectedData()
    local row = entry and entry.row
    if type(row) ~= "table" or not entry.key then
        return nil
    end
    local kind = screen.kind
    if kind == "trade" then
        if not (row.rep and row.repAt) then
            return nil
        end
        return entry.key, entry.name, row.repAt, row.rep, row.repStack or 1, nil
    end
    if kind == "itemListings" or kind == "listings" or kind == "deals" then
        local price, stack = tonumber(row.price), math.max(1, tonumber(row.stack) or 1)
        if not (price and row.trader) or row.gone then
            return nil
        end
        local sellerOf = screen.ctx and screen.ctx.sellerName
        local ok, seller = false, nil
        if type(sellerOf) == "function" then
            ok, seller = pcall(sellerOf, row)
        end
        return entry.key, entry.name, row.trader, price / stack, stack, ok and seller ~= "" and seller or nil
    end
    return nil
end

---@return boolean the game's own preview of a listing is up, or coming up: the trader's scene hides for it and comes back
local function InGamePreview()
    local current, next = SCENE_MANAGER:GetCurrentScene(), type(SCENE_MANAGER.GetNextScene) == "function" and SCENE_MANAGER:GetNextScene() or nil
    return (current ~= nil and current:GetName() == PREVIEW_SCENE) or (next ~= nil and next:GetName() == PREVIEW_SCENE)
end

---The way back's name on the trader's results while a handoff is under way: one function for
---the table's handoff and the shortlist's. From the table Back returns to the Market; the
---shortlist's results are the trader's own, and Back is the game's.
---@return string|nil nil: the game's own name
function Handoff.BackName()
    if run and run.phase == "shown" and run.origin == "table" then
        return Handoff.BACK_NAME
    end
    return nil
end

local function NameOfBack()
    local name = Handoff.BackName()
    if name then
        return name
    end
    if type(backWas) == "function" then
        return backWas()
    end
    return backWas
end

---The trader's results' own Back entry worded as BackName says, for the time of the handoff;
---its own name again after. (The game's entry and its callback stay the game's: the name alone.)
local function WordBack(on)
    local results = rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS")
    local group = type(results) == "table" and results.keybindStripDescriptor or nil
    if type(group) ~= "table" then
        return
    end
    if on and not backEntry then
        for index = 1, #group do
            if type(group[index]) == "table" and group[index].keybind == "UI_SHORTCUT_NEGATIVE" then
                backEntry, backWas = group[index], group[index].name
                backEntry.name = NameOfBack
                break
            end
        end
        if not backEntry then
            GSL.Log("handoff: the trader's results have no Back entry to word %s", Handoff.BACK_NAME)
        end
    elseif not on and backEntry then
        backEntry.name = backWas
        backEntry, backWas = nil, nil
    end
    if KEYBIND_STRIP.HasKeybindButtonGroup and KEYBIND_STRIP:HasKeybindButtonGroup(group) then
        GSL.SafeCall("HandoffBackName", KEYBIND_STRIP.UpdateKeybindButtonGroup, KEYBIND_STRIP, group)
    end
end

---The Market, up again inside the trader, puts its cursor on an item's row once its rows are read.
Handoff.Seek = GSL.Guard("HandoffSeek", function()
    local key = seekKey
    local screen = GSL.Table.GetScreen()
    if not (key and screen and GSL.Table.IsOverTrader() and not GSL.Table.IsAside()) then
        seekKey = nil
        return
    end
    seekTries = seekTries + 1
    if (screen.job or screen.quiet or not screen.kind) and seekTries < SEEK_TRIES then
        zo_callLater(Handoff.Seek, SEEK_MS)
        return
    end
    seekKey = nil
    local rows, found = ZO_ScrollList_GetDataList(screen.list), nil
    for index = 1, #rows do
        if rows[index].data and rows[index].data.key == key then
            found = rows[index].data
            break
        end
    end
    if found and screen:GetSelectedData() ~= found then
        pcall(ZO_ScrollList_SelectDataAndScrollIntoView, screen.list, found, nil, true)
        GSL.SafeCall("HandoffSeekButtons", screen.UpdateKeybinds, screen)
    end
    GSL.Log("handoff: the Market is up again with %d row(s): %s", #rows, found and "the cursor is on the item's row" or "the item's row is not among them")
end)

---The found listing's frame goes with the handoff: the trader's rows drawn again.
local function Unframe(ended)
    local results = rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS")
    if ended.found and type(results) == "table" and type(results.RefreshVisible) == "function" then
        GSL.SafeCall("HandoffRedraw", results.RefreshVisible, results)
    end
end

---End the handoff under way.
---@param outcome string for the log
---@param back boolean|nil the table comes back from standing aside, on the row it left
---@param said string|nil for the player
local function Finish(outcome, back, said)
    local ended = run
    run = nil
    if not ended then
        return
    end
    local returned = ""
    GSL.SafeCall("HandoffBackNameOff", WordBack, false)
    if ended.origin == "table" and back and not GSL.Table.IsOverTrader() then
        -- The table left with the trader's scene while it stood aside (the game's own preview of
        -- a listing hides that scene and shows it again): it goes up again as it went up at
        -- first, on the Market, read from the scans as they now are, the cursor to the item's row.
        local _search, trader, results = Parts()
        if trader and results and not results:IsActive() and type(trader.ActivateBrowseResults) == "function" then
            pcall(trader.ActivateBrowseResults, trader)
        end
        local ok, opened, why = GSL.SafeCall("HandoffReopen", GSL.Table.OpenAtTrader, nil)
        if ok and opened then
            seekKey, seekTries = ended.key, 0
            zo_callLater(Handoff.Seek, SEEK_MS)
            returned = "; the Market is up again (it had left with the trader's scene)"
        else
            returned = GSL.Fmt("; the Market did NOT go up again (%s)", tostring(ok and why or opened))
        end
    elseif ended.origin == "table" and GSL.Table.IsAside() then
        if back then
            local ok, stepped, why = GSL.SafeCall("HandoffStepBack", GSL.Table.StepBack)
            returned = (ok and stepped) and "; the Market is back on its row" or GSL.Fmt("; the Market did NOT come back (%s)", tostring(ok and why or stepped))
            -- The row's own listing bought, or found gone, or the scan's deals other than they were (a deal of the
            -- scan stopped for it bought: Scan.Live): the rows it held are of the scans as they were. Read anew under
            -- the rows on show, as after a scan's end (the user, 2026-12-06 about 22:58: "The deal was still there, so
            -- it didn't record me actually buying it").
            local dealsChanged = GSL.Scan.Live() ~= ended.live
            if ok and stepped and (ended.bought or ended.gone or dealsChanged) then
                local read = select(2, GSL.SafeCall("HandoffReread", GSL.Table.Reread))
                returned = returned .. GSL.Fmt("; %s: the Market is %s", ended.bought and "its listing was bought" or (ended.gone and "its listing was found gone" or "the scan's deals changed"),
                    read and "read anew under its rows" or "NOT read anew")
            end
            -- Back on the item's row, whatever moved the cursor while the trader was searched: the handoff holds its item by key.
            if ok and stepped and (Handoff.ListingOf(GSL.Table.GetScreen())) ~= ended.key then
                seekKey, seekTries = ended.key, 0
                Handoff.Seek()
            end
        else
            -- The player has gone on at the trader's own screen: the table leaves it for good.
            GSL.SafeCall("HandoffTableOff", GSL.Table.CloseAtTrader)
            returned = "; the table is off the trader's screen"
        end
    end
    GSL.Log("handoff: ended: %s, %d ms after the press%s", outcome, GetGameTimeMilliseconds() - ended.startedMs, returned)
    if said and not ended.onEnd then
        Alert("Guild Sales Ledger: " .. said)
    end
    Unframe(ended)
    if ended.onEnd then
        GSL.SafeCall("HandoffOnEnd", ended.onEnd, outcome, ended, said)
    end
end

---@param trader table TRADING_HOUSE_GAMEPAD
---@return boolean the trader's screen is the one on show, on its Browse tab
local function BrowseUp(trader)
    local scene, browse = rawget(_G, "TRADING_HOUSE_GAMEPAD_SCENE"), rawget(_G, "ZO_TRADING_HOUSE_MODE_BROWSE")
    if not (type(scene) == "table" and scene:IsShowing() and SCENE_MANAGER:GetCurrentScene() == scene) then
        return false
    end
    return type(trader.GetCurrentMode) ~= "function" or browse == nil or trader:GetCurrentMode() == browse
end

---@return boolean a handoff from the table may go on: the table is still up inside the trader, as it was at the press
local function TableStillUp()
    return GSL.Table.IsOverTrader() and not GSL.Table.IsAside()
end

---Send the search: the table aside, the item in the filters, the trader's own Search.
local function Send(current)
    local search, trader = Parts()
    if not search then
        Finish("a piece of the game's went missing", true)
        return
    end
    if current.origin == "table" then
        local ok, aside, why = GSL.SafeCall("HandoffStepAside", GSL.Table.StepAside)
        if not (ok and aside) then
            Finish(GSL.Fmt("the table could not step aside (%s)", tostring(ok and why or aside)), false)
            return
        end
    end
    current.phase, current.sentMs = "searching", GetGameTimeMilliseconds()
    current.live = GSL.Scan.Live()     -- (the scan's deals as the Market had them: changed by Back, the Market is read anew)
    GSL.Count("handoffSearches")
    GSL.Log("handoff: searching the trader for %s (%s), %d ms after the press", current.name, current.key, current.sentMs - current.startedMs)
    local ok, err = pcall(trader.EnterBrowseResults, trader)
    if not ok then
        Finish("the trader's Search threw: " .. tostring(err), true, "the trader's search could not be run.")
        return
    end
    -- No word at all (the game then says nothing either): given up, the Market back.
    zo_callLater(Handoff.AnswerDue, ANSWER_MS)
end

---Twenty seconds after a search was sent (a timer of an earlier handoff's finds this one younger and leaves it).
Handoff.AnswerDue = GSL.Guard("HandoffAnswer", function()
    local current = run
    if current and current.phase == "searching" and GetGameTimeMilliseconds() - current.sentMs >= ANSWER_MS then
        Finish("the trader did not answer the search", true, GSL.Fmt("the trader did not answer the search for %s.", current.name))
    end
end)

---One look at whether the trader can take the search now; again a moment later where it cannot.
local function Wait(current)
    if run ~= current or current.phase ~= "waiting" then
        return
    end
    local search = Parts()
    if not search then
        Finish("a piece of the game's went missing", false)
        return
    end
    if current.origin == "table" and not TableStillUp() then
        Finish("given up: the table was left before the trader could take the search", false)
        return
    end
    -- (The handoff holds its item by its key, not by the row the cursor is on: the scan stopped for it ends, and the
    -- Market is read anew under its rows meanwhile, which can move the cursor. James, 2026-12-07: "I clicked on the
    -- triangle to search the trader, and then I don't know, the UI kind of broke"; his log: "handoff: ended: given up:
    -- the cursor left the item's row before the trader could take the search, 309 ms after the press". Back returns to
    -- the item's row: Finish.)
    -- One that is not the table's own never runs under the table.
    if current.origin ~= "table" and GSL.Table.IsOverTrader() then
        Finish("given up: the Market went up over the trader before the search was sent", false)
        return
    end
    -- Nor from another tab of the trader's, or with its screen gone: the trader's Search is the Browse tab's.
    local _search, trader = Parts()
    if current.origin ~= "table" and not (trader and BrowseUp(trader)) then
        Finish("given up: the trader's Browse tab was left before the search was sent", false)
        return
    end
    -- One of the buy list's begun over the trader's results (the box before it was over them): Back on them before the
    -- search goes out ends it, and the buy list's round with it (`leftResults`, ShortlistActions' OnEnd), as Back on a
    -- box does (release gate S3: the search went out all the same).
    if current.origin ~= "table" then
        local _s, _t, results = Parts()
        local active = results ~= nil and results:IsActive() == true
        if current.overResults == nil then
            current.overResults = active
        elseif current.overResults and not active then
            current.leftResults = true
            Finish("given up: Back on the trader's results before the search was sent", false)
            return
        end
    end
    -- Never over a scan or a page turning that began meanwhile (the player's own Scan Trader).
    if GSL.Scan.IsScanning() or GSL.Deals.IsTurning() then
        Finish("given up: a scan began before the search was sent", false)
        return
    end
    local ok, can = pcall(search.CanPerformSearch, search)
    if ok and can then
        if not current.loaded then
            -- The item into the trader's filters only now, with the search about to go: a handoff
            -- given up before this leaves the trader's filters as the player had them.
            current.loaded = true
            local loaded, err = pcall(search.LoadSearchItem, search, current.link)
            if not loaded then
                Finish("the item could not be put into the trader's filters: " .. tostring(err), false, "the trader's search could not be set.")
                return
            end
            ok, can = pcall(search.CanPerformSearch, search)      -- (the game matches the name first: a moment)
        end
        if ok and can then
            Send(current)
            return
        end
    end
    if GetGameTimeMilliseconds() - current.startedMs >= MAX_WAIT_MS then
        Finish("given up: the trader could not take a search within 15 s", false, GSL.Fmt("the trader is not taking a search now: %s was not searched for.", current.name))
        return
    end
    if not current.said then
        current.said = true
        GSL.Log("handoff: waiting until the trader can take a search (cooldown, an answer awaited or a name being matched)")
    end
    if not tickDue then
        tickDue = true
        zo_callLater(Handoff.Tick, WAIT_MS)
    end
end

---The next look at the trader (one function for every look: a wait makes no closure a tick).
Handoff.Tick = GSL.Guard("HandoffWait", function()
    tickDue = false
    if run and run.phase == "waiting" then
        Wait(run)
    end
end)

---Begin a handoff: search the trader that is open for one listing.
---@param target table { key, name, each, stack, seller, traderId }
---@param origin string "table": from a row of the Market, to which Back returns; else who asked
---@param onEnd (fun(outcome: string, ended: table, said: string|nil))|nil
---@param onShown (fun(shown: table))|nil
---@return boolean begun
---@return string|nil why not
function Handoff.Begin(target, origin, onEnd, onShown)
    if run then
        return false, "a search is under way already"
    end
    if not Handoff.Ready() then
        return false, missing
    end
    -- (0.50.0: the Market up over the Sell tab is for looking; a search would bring results up under another tab.)
    local looking = GSL.Table.OverTab and GSL.Table.LOOKING_TABS and GSL.Table.LOOKING_TABS[GSL.Table.OverTab() or ""]
    if looking then
        return false, "the Market is up over the trader's " .. looking .. " tab: the trader is searched from its Browse tab"
    end
    local scanning, turning = GSL.Scan.IsScanning(), GSL.Deals.IsTurning()
    if origin ~= "table" and (scanning or turning) then
        return false, "the trader's pages are being turned (a scan, a reading or Find Deals)"
    end
    local link = target.key and StoreUtils.LinkOfKey(target.key) or nil
    if not link then
        return false, "the row has no item"
    end
    run = { key = target.key, name = tostring(target.name or ""), link = link, each = target.each, stack = target.stack or 1, seller = target.seller, traderId = target.traderId,
        origin = origin, phase = "waiting", startedMs = GetGameTimeMilliseconds(), onEnd = onEnd, onShown = onShown }
    GSL.Count("handoffs")
    GSL.Log("handoff: begun from %s: %s (%s), listed at %s%s", tostring(origin), HandoffUtils.ListingWords(run.name, run.stack, run.each), run.key,
        tostring(GSL.Finder.TraderName(run.traderId)), run.seller and (" by " .. tostring(run.seller)) or "")
    -- A scan turning the trader's pages under the table: stopped first, as Back out of the table
    -- stops it, its deals kept (Scan.Live) and one short line said of it (Scan.Stop's `short`).
    -- The page it had asked for is awaited by the wait below, like any answer.
    -- So is a reading of a search's pages, and any other turning of them (Find Deals).
    if scanning or turning then
        GSL.Log("handoff: the %s under the table is stopped first, where it stands%s", scanning and "scan" or "turning of the trader's pages",
            scanning and ": Resume Scan at the trader takes it up" or "")
        GSL.SafeCall("HandoffStopsScan", GSL.Scan.Stop, true)
        if GSL.Deals.IsTurning() then
            GSL.SafeCall("HandoffStopsTurning", GSL.Deals.StopTurning, "stopped")
        end
    end
    -- A page the scan had asked for and the game still holds back (the cooldown) would go out
    -- ahead of this search, as a search of the whole store, and cost the trader's next cooldown:
    -- it is given up as the game's own Back gives it up (CancelPendingSearch,
    -- tradinghouse_browseresults_gamepad.lua:408-411). Under the table only: at the trader's
    -- own screen a request held back is the player's own.
    local search = rawget(_G, "TRADING_HOUSE_SEARCH")
    if origin == "table" and type(search) == "table" and search.waitingToSearch and type(search.CancelPendingSearch) == "function" then
        GSL.SafeCall("HandoffCancelsQueued", search.CancelPendingSearch, search)
        GSL.Log("handoff: a page asked for under the table and not yet sent to the trader is given up")
    end
    Wait(run)
    return true, nil
end

---@param itemData table|nil a listing as the trader's results list holds it
---@return boolean it is the listing the handoff under way looked for and found (Deals frames its row)
function Handoff.IsFound(itemData)
    return run ~= nil and itemData ~= nil and run.found == itemData
end

---@return boolean the search the trader ran has a price or level range set by the player: the
---game's search by an item leaves both as they were (tradinghousefeatures_shared.lua:216-218,
---293-295), and either can hide the listing looked for
local function Ranged(current)
    local Search = GSL.Search
    local ok, ranged = pcall(function() return Search ~= nil and Search.Ranged ~= nil and Search.Ranged(GSL.Scan.TraderGuild()) end)
    return ok and ranged == true
end

---Look for the listing on the page the results list holds; the cursor on it where it is there.
local function Locate(current)
    if run ~= current then
        return
    end
    local search, _trader, results = Parts()
    if not search then
        Finish("a piece of the game's went missing", true)
        return
    end
    local first = current.phase == "searching"
    current.phase, current.found = "shown", nil
    local listings, ofItem = 0, 0
    for _slot, itemData in pairs(results.searchResultItemDataList) do
        listings = listings + 1
        local key = type(itemData.itemLink) == "string" and StoreUtils.KeyOfLink(itemData.itemLink) or nil
        if key == current.key then
            ofItem = ofItem + 1
        end
        if not current.found and HandoffUtils.Same(key, itemData.purchasePrice, itemData.stackCount, itemData.sellerName, current.key, current.each, current.stack, current.seller) then
            current.found = itemData
        end
    end
    local more = type(search.HasNextPage) == "function" and search:HasNextPage() == true
    local page = type(search.GetPage) == "function" and (tonumber(search:GetPage()) or 0) + 1 or 1
    local words = HandoffUtils.ListingWords(current.name, current.stack, current.each)
    WordBack(true)
    if current.found then
        local selected = results.list ~= nil and pcall(ZO_ScrollList_SelectDataAndScrollIntoView, results.list, current.found, nil, true)
        if type(results.RefreshVisible) == "function" then
            GSL.SafeCall("HandoffRedraw", results.RefreshVisible, results)
        end
        GSL.Count("handoffFound")
        GSL.Log("handoff: found on page %d: %s, slot %s, by %s; the cursor %s; %d listing(s) on the page, %d of the item", page, words, tostring(current.found.slotIndex),
            tostring(current.found.sellerName), selected and "is on it" or "could NOT be put on it", listings, ofItem)
        if first and current.onShown then
            GSL.SafeCall("HandoffOnShown", current.onShown, current)
        elseif first then
            Alert(GSL.Fmt("Guild Sales Ledger: %s: the cursor is on it. Back returns to the Market.", words))
        end
        return
    end
    local ranged = Ranged(current)
    GSL.Log("handoff: not on page %d: %s; %d listing(s) on the page, %d of the item, %s%s", page, words, listings, ofItem, more and "more pages follow" or "no page follows",
        ranged and "; the trader's search has a price or level range set" or "")
    if first then
        -- Gone only where the search was for the item alone and this is all of it.
        current.gone = not more and not ranged
        local what = more and "is not on this page" or (ranged and "is not among the results: a price or level range set at this trader may hide it" or "is no longer listed here: bought or taken down")
        current.verdict = GSL.Fmt("%s %s (%d other listing(s) of it here).", words, what, ofItem)
        if current.onShown then
            GSL.SafeCall("HandoffOnShown", current.onShown, current)
        else
            Alert(GSL.Fmt("Guild Sales Ledger: %s%s", current.verdict, current.origin == "table" and " Back returns to the Market." or ""))
        end
    end
end

---The search's own "OnSearchStateChanged".
local function OnSearchState(searchState, searchOutcome)
    local current = run
    if not current or current.phase == "waiting" then
        return
    end
    if searchState ~= TRADING_HOUSE_SEARCH_STATE_COMPLETE then
        return
    end
    if searchOutcome == TRADING_HOUSE_SEARCH_OUTCOME_HAS_RESULTS then
        -- A moment later: the results list has taken the page in by then (and, the player
        -- having turned a page of this search, the listing is looked for on that page too).
        zo_callLater(GSL.Guard("HandoffLocate", function() Locate(current) end), SETTLE_MS)
    elseif current.phase == "searching" then
        -- No results: the item gone from this trader, or hidden by a range the player set; any
        -- other outcome is a search the game did not run (no item matched the name: it ends
        -- at once, tradinghouse_shared.lua:500-507), which says nothing of the listing.
        local none = searchOutcome == TRADING_HOUSE_SEARCH_OUTCOME_NO_RESULTS
        local ranged = none and Ranged(current)
        current.gone = none and not ranged
        local words = HandoffUtils.ListingWords(current.name, current.stack, current.each)
        local outcome, said
        if not none then
            outcome = GSL.Fmt("the trader's search was not run (outcome %s)", tostring(searchOutcome))
            said = GSL.Fmt("the trader's search could not be run for %s: the game matched no item to that name.", current.name)
        elseif ranged then
            outcome = "the trader's search found none of the item, with a price or level range set"
            said = GSL.Fmt("the trader's search found no %s: a price or level range set at this trader may hide it.", current.name)
        else
            outcome = "the trader lists none of the item"
            said = GSL.Fmt("%s is no longer listed here: bought or taken down.", words)
        end
        -- Not inside the search's own callback: the trader's screen is still to unlock itself.
        zo_callLater(GSL.Guard("HandoffNothing", function()
            if run == current then
                Finish(outcome, true, said)
            end
        end), SETTLE_MS)
    end
end

---The search's own "OnResponseReceived": a search the trader refused.
local function OnResponse(responseType, result)
    local current = run
    if not current or current.phase ~= "searching" or responseType ~= TRADING_HOUSE_RESULT_SEARCH_PENDING or result == TRADING_HOUSE_RESULT_SUCCESS then
        return
    end
    zo_callLater(GSL.Guard("HandoffRefused", function()
        if run == current and current.phase == "searching" then
            Finish(GSL.Fmt("the trader refused the search (result %s)", tostring(result)), true, GSL.Fmt("the trader refused the search for %s. Try again in a moment.", current.name))
        end
    end), SETTLE_MS)
end

---The trader's results list was made inactive (Deals' hook on its Deactivate tells): with a
---handoff's results up that is the player's Back, a search of his own, or a tab of the trader's.
function Handoff.OnResultsDeactivated()
    local current = run
    if not current or current.phase ~= "shown" then
        return
    end
    -- A moment later: the game's Back hands the cursor to the Browse tab's filters after this,
    -- and a search of the player's own asks for its page after this.
    zo_callLater(GSL.Guard("HandoffLeft", function()
        if run ~= current or current.phase ~= "shown" then
            return
        end
        local search, trader, results = Parts()
        if not search then
            Finish("a piece of the game's went missing", false)
            return
        end
        if results:IsActive() then
            return      -- active again already: nothing was left
        end
        if InGamePreview() then
            return      -- the game's own preview of a listing: the results come back with the trader's scene
        end
        if search:GetSearchState() == TRADING_HOUSE_SEARCH_STATE_WAITING or search.waitingToSearch then
            GSL.Log("handoff: the player searches on at the trader: Back from its results returns to the Market")
            return
        end
        local scene = rawget(_G, "TRADING_HOUSE_GAMEPAD_SCENE")
        local browse = rawget(_G, "ZO_TRADING_HOUSE_MODE_BROWSE")
        local onBrowse = type(trader.GetCurrentMode) ~= "function" or browse == nil or trader:GetCurrentMode() == browse
        local up = type(scene) == "table" and scene:IsShowing() and results.control ~= nil and not results.control:IsHidden()
        if current.origin == "table" and onBrowse and up then
            Finish("Back from the trader's results", true)
        else
            Finish(current.origin == "table" and "the trader's Browse tab was left" or "the trader's results were left", false)
        end
    end), BACK_MS)
end

---The trader was left, or its scene began to hide (the trader closing, the game's own preview
---of a listing, Create Listing): the handoff is over, and the table leaves with the scene.
local function OnTraderGone(why)
    if run then
        local ended = run
        run = nil
        GSL.SafeCall("HandoffBackNameOff", WordBack, false)
        GSL.Log("handoff: ended: %s, in phase %s", why, tostring(ended.phase))
        Unframe(ended)
        if ended.onEnd then
            GSL.SafeCall("HandoffOnEnd", ended.onEnd, why, ended, nil)
        end
    end
end

---A moment after the trader's scene is up again from the game's preview. The game's own way
---back makes the results active (tradinghouse_browseresults_gamepad.lua:363-366, 438-452); a
---preview that closed itself (the last listing of the page bought from inside it: :552-556)
---does not, and with the results not active there is no Back to return by. The handoff then
---ends as Back would end it (review-faults.md, finding 2).
Handoff.AfterPreview = GSL.Guard("HandoffAfterPreview", function()
    local current = run
    local search, trader, results = Parts()
    if not (current and current.phase == "shown" and search and BrowseUp(trader)) or results:IsActive() then
        return
    end
    if search:GetSearchState() == TRADING_HOUSE_SEARCH_STATE_WAITING or search.waitingToSearch then
        return
    end
    Finish("back from the game's preview with the trader's results not active (the page bought out)", current.origin == "table")
end)

---@return boolean a handoff from the table is under way: the trader's results are a step of the Market's, to which Back returns
function Handoff.Returning()
    return run ~= nil and run.origin == "table"
end

---@return string|nil phase of the handoff under way: "waiting", "searching", "shown"; nil with none
---@return table|nil the handoff under way (tests, the shortlist)
function Handoff.Phase()
    return run and run.phase or nil, run
end

---End the handoff under way as the player's Back from the trader's results ends it: the Market is back on the row it
---left, read anew where its listing was bought or found gone (the buy from a row, once its purchase is done with).
---@param why string
function Handoff.Back(why)
    if run and run.origin == "table" then
        Finish(why, true)
    end
end

---End the handoff under way without a word (the shortlist, on the player's press for the next).
---@param why string
function Handoff.Drop(why)
    if run then
        Finish(why, false)
    end
end

---Hear the trader's search and its leaving. Once, when the add-on is set up.
function Handoff.Initialize()
    local search = rawget(_G, "TRADING_HOUSE_SEARCH")
    if type(search) ~= "table" or type(search.RegisterCallback) ~= "function" then
        GSL.Log("handoff: not set up: the game's trader search is not there")
        return false
    end
    search:RegisterCallback("OnSearchStateChanged", GSL.Guard("HandoffSearchState", OnSearchState))
    search:RegisterCallback("OnResponseReceived", GSL.Guard("HandoffResponse", OnResponse))
    listening = true
    -- The scan's own word of a purchase (Scan.Bought: the listing, its price, its trader).
    GSL.Scan.Listen(GSL.Guard("HandoffScan", function(event, data)
        local current = run
        if event == "bought" and current and current.phase == "shown" and type(data) == "table" and data.key == current.key and data.guildId == current.traderId
            and HandoffUtils.Same(data.key, data.price, data.stack, nil, current.key, current.each, current.stack, nil) then
            current.bought = true
            GSL.Log("handoff: the listing looked for was bought: %s", HandoffUtils.ListingWords(current.name, current.stack, current.each))
        end
    end))
    if rawget(_G, "EVENT_CLOSE_TRADING_HOUSE") then
        EVENT_MANAGER:RegisterForEvent(GSL.name .. "_Handoff", EVENT_CLOSE_TRADING_HOUSE, GSL.Guard("HandoffClose", function() OnTraderGone("the trader was left") end))
    end
    local scene = rawget(_G, "TRADING_HOUSE_GAMEPAD_SCENE")
    if type(scene) == "table" and type(scene.RegisterCallback) == "function" then
        scene:RegisterCallback("StateChange", GSL.Guard("HandoffScene", function(_oldState, newState)
            if newState == SCENE_SHOWN and run and run.previewed then
                run.previewed = nil
                zo_callLater(Handoff.AfterPreview, 300)
            end
            if newState == SCENE_HIDING then
                -- The game's own preview of a listing is a scene of the trading house's own, and
                -- the visit goes on under it (the user, 2026-12-06 about 22:58: "used the
                -- furnishing previewer, and then backed out of that, it didn't back to the market
                -- table like I would have expected"): the handoff outlives it.
                if run and run.phase == "shown" and InGamePreview() then
                    run.previewed = true
                    GSL.Log("handoff: the game's own preview of a listing: the handoff goes on under it; Back on the trader's results still returns to the Market")
                    return
                end
                OnTraderGone("the trader's scene began to hide")
            end
        end))
    end
    -- The preview left for anything but the trader's screen: the visit's end is the handoff's.
    if type(SCENE_MANAGER.RegisterCallback) == "function" then
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", GSL.Guard("HandoffPreviewScene", function(changed, _oldState, newState)
            if run and run.previewed and newState == SCENE_HIDDEN and changed and changed:GetName() == PREVIEW_SCENE then
                local next = type(SCENE_MANAGER.GetNextScene) == "function" and SCENE_MANAGER:GetNextScene() or nil
                if scene == nil or (next ~= scene and SCENE_MANAGER:GetCurrentScene() ~= scene) then
                    OnTraderGone("the game's preview was left for another screen")
                end
            end
        end))
    end
    return true
end

GSL.Handoff = Handoff

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("HandoffActions")
end
