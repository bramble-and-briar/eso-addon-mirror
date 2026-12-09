-- GuildSalesLedgerShortlistActions.lua: the buy list. A listing of the Market put on it to buy later, and its buy
-- confirmation put up by itself when the player next opens the trader that holds it.
--
-- James, 2026-12-08 13:40: "if you're at the trader and you hold triangle, it will attempt to buy. If it's a listing
-- that's not at the current trader and you hold triangle, then it should automatically add it to the shortlist or
-- remove it if it's already on there. There doesn't really need to be a confirmation for toggling whether something is
-- on your buy list. ... The intent is that as soon as you show up to that trader, it just automatically triggers the
-- buy, and the user can confirm it or not." (Through 0.56.3 this was the shortlist: marked through a D-pad Left dialog,
-- and searched for, not bought, at its trader.)
--
-- Saved in its own small part of the saved variables, by megaserver:
-- GuildSalesLedgerSavedVars.shortlist[<world>] is a list of at most ShortlistUtils.MAX listings, each { key, name,
-- trader (the guild's id), guild (its name), each, stack, at }. No other state outlives a use: a row's gold star is
-- read off that list as the row is drawn.
--
-- In the Market: the third face button held on a row whose listing is at another trader (or with no trader open) puts
-- it on the list or takes it off (BuyActions' one button: Buy at the trader that holds it). A listed row has a gold
-- star before its name. The Market's Buy List tick shows the list's listings as its rows (TableActions).
--
-- At a trader: as the trader opens, before the scan on arrival (ScanActions' ArriveAtTrader asks Shortlist.First), each
-- listing on the list there is searched for by the handoff (HandoffActions: the trader's own search, sent when the
-- trader can take one) and, found, its buy confirmation comes up (BuyActions' Buy.Offer), one after another. Bought, it
-- leaves the list (the scan's own word of a purchase: Scan.Bought); Back skips the rest for this visit (they stay on
-- the list); gone, it is said and dropped. Then the trader's results are left and the scan on arrival goes on as
-- before. Nothing is bought without its confirmation's Buy. No scene is shown by any of it.
-- From the game's source and run offline only; not seen on a console.
local GSL = GuildSalesLedger
local ShortlistUtils = GSL.ShortlistUtils

local Shortlist = {}

local STEP_MS = 100         -- from one listing's end to the next one's search (out of the handoff's own call)

local worldName = nil
-- The trader open, nil with none: { guildId, tried (the listings searched for this opening), current (the one searched
-- for now), bought, after (the arrival's going on, until it is called), done }
local visit = nil
local NONE = {}                         -- an empty list, for a megaserver with nothing on it

local function Alert(text)
    local alert = rawget(_G, "ZO_Alert")
    if alert and rawget(_G, "UI_ALERT_CATEGORY_ALERT") then
        alert(UI_ALERT_CATEGORY_ALERT, nil, "Guild Sales Ledger: " .. text)
    end
end

---@return table[]|nil the megaserver's marked listings, where any were ever marked
local function Peek()
    local all = GSL.state.savedVars.shortlist
    return type(all) == "table" and worldName and all[worldName] or nil
end

---@return table[] the megaserver's marked listings (made on the first mark)
local function List()
    local saved = GSL.state.savedVars
    if type(saved.shortlist) ~= "table" then
        saved.shortlist = {}
    end
    if type(saved.shortlist[worldName]) ~= "table" then
        saved.shortlist[worldName] = {}
    end
    return saved.shortlist[worldName]
end

---@return integer how many listings are marked
function Shortlist.Count()
    local list = Peek()
    return list and #list or 0
end

---Where a marked listing's trader stands, as far as known: "Mournhold - Kiosk Kings". The
---guild's name always (saved with the mark); the place by the add-on's one reading of it
---(GSL.Place.Of: Smart Trader's read API where that add-on is installed, behind rawget).
---@param entry table
---@return string
function Shortlist.Place(entry)
    local Place = GSL.Place
    local ok, where = false, nil
    if Place and type(Place.Of) == "function" then
        ok, where = pcall(Place.Of, entry.trader, entry.guild)
    end
    return GSL.ScanUtils.Label(tostring(entry.guild), ok and where or nil)
end

---The Market's rows drawn again (one put on the list or taken off) and its buttons asked again; with the Buy List tick
---on, its rows read again (the list's listings), and the filter row's count made again either way.
local function RedrawTable()
    local screen = GSL.Table and GSL.Table.GetScreen and GSL.Table.GetScreen() or nil
    if screen and GSL.Table.IsShowing() then
        local options = screen.options
        if type(options) == "table" and type(options.kinds) == "table" and GSL.FinderUtils.TickOf(options.kinds, "buylist") == "in" and screen.kind == "trade" then
            GSL.SafeCall("ShortlistReread", screen.Read, screen)
        elseif type(screen.RefreshVisible) == "function" then
            GSL.SafeCall("ShortlistRedraw", screen.RefreshVisible, screen)
        end
        if type(screen.RefreshDropdown) == "function" then
            GSL.SafeCall("ShortlistTick", screen.RefreshDropdown, screen)       -- (the Buy List tick's count)
        end
        GSL.SafeCall("ShortlistButtons", screen.UpdateKeybinds, screen)
    end
end

---The buy list's listings as rows of the Market (the Buy List tick, TableActions), the newest first: each its item's
---row as the Market has it (Finder.ItemRow, read-only), standing for the listing on the list: its trader, price for one,
---stack, when its trader was last scanned, and what it leaves bought at that price. A listing whose item no scan kept
---holds has no row. Up to ShortlistUtils.MAX small tables, made only while the tick is on and the rows are read.
---@return table[] rows
function Shortlist.Rows()
    local rows, list = {}, Peek()
    local Finder, DU = GSL.Finder, GSL.DealsUtils
    for index = list and #list or 0, 1, -1 do
        local entry = list[index]
        local link = GSL.StoreUtils.LinkOfKey(entry.key)
        local text = link and Finder.TextOfLink(link) or nil
        local row = text and Finder.ItemRow(text) or nil
        if row then
            local price, record = entry.each * entry.stack, GSL.Scan.Record(entry.trader)
            row.rep, row.repStack, row.repAt, row.seen = entry.each, entry.stack, entry.trader, record and record.at or entry.at
            row.profit = row.est and DU.Margin(price, entry.stack, row.est, DU.DEFAULT_KEEP_SHARE) or nil
            row.percent = row.profit and DU.Return(row.profit, price) or nil
            row.deal = nil
            row.single = true       -- (the row is the one listing on the list, not its item: Buy buys it alone, Buy.Pressed)
            rows[#rows + 1] = row
        end
    end
    return rows
end

---Take a marked listing off the list.
---@param entry table
---@param why string for the log
---@return boolean removed
local function Remove(entry, why)
    local list = Peek()
    for index = 1, list and #list or 0 do
        if list[index] == entry then
            table.remove(list, index)
            GSL.Count("shortlistUnmarks")
            GSL.Log("buy list: taken off (%s): %s at %s (%s); %d on the list", why, ShortlistUtils.Words(entry), tostring(entry.guild), tostring(entry.trader), #list)
            return true
        end
    end
    return false
end

---The marked listing the row under the table's cursor stands for.
---@param screen table
---@return table|nil entry
---@return string|nil key of the row's listing, nil where the row is no listing
---@return string|nil name
---@return integer|nil traderId
---@return number|nil each
---@return integer|nil stack
local function MarkOf(screen)
    local Handoff = GSL.Handoff
    if not Handoff then
        return nil
    end
    local key, name, traderId, each, stack = Handoff.ListingOf(screen)
    if not key then
        return nil
    end
    local list = Peek()
    local index = list and ShortlistUtils.IndexOf(list, key) or nil
    local entry = index and list[index] or nil
    -- A row that is one listing is marked only where it is the listing marked; a row of the
    -- Market stands for its item.
    if entry and screen.kind ~= "trade" and not ShortlistUtils.IsListing(entry, traderId, each, stack) then
        entry = nil
    end
    return entry, key, name, traderId, each, stack
end

---@param screen table
---@return boolean|nil whether the row's listing is on the buy list; nil where the button does not put it on or take it
---off: no listing under the cursor, the Market stepped aside, or the listing at the trader the Market is up over (Buy's there)
function Shortlist.OnList(screen)
    if GSL.Table.IsAside() then
        return nil
    end
    local entry, key, _name, traderId = MarkOf(screen)
    if not key or (GSL.Table.IsOverTrader() and traderId == GSL.Scan.TraderGuild()) then
        return nil
    end
    return entry ~= nil
end

---The row under the table's cursor put on the buy list, or taken off it. No dialog.
---@param screen table
function Shortlist.Toggle(screen)
    local entry, key, name, traderId, each, stack = MarkOf(screen)
    if not key then
        return
    end
    if entry then
        Remove(entry, "from its row")
    else
        local list = List()
        local marked = { key = key, name = tostring(name or ""), trader = traderId, guild = tostring(GSL.Finder.TraderName(traderId)), each = each, stack = stack, at = GetTimeStamp() }
        local dropped = ShortlistUtils.Add(list, marked, ShortlistUtils.MAX)
        GSL.Count("shortlistMarks")
        GSL.Log("buy list: added: %s at %s (%s); %d on the list%s", ShortlistUtils.Words(marked), marked.guild, tostring(traderId), #list,
            dropped > 0 and GSL.Fmt(", the %d oldest let go (the list holds %d)", dropped, ShortlistUtils.MAX) or "")
    end
    RedrawTable()
end

---A row's name as the Market draws it: with the gold star before it where the row is on the buy list.
---(TableActions asks at every row drawn: a string is made only for a listed row.)
---@param kind string the view
---@param entry table the row's entry
---@return string
function Shortlist.RowName(kind, entry)
    local list = Peek()
    if not list or #list == 0 or not entry.key then
        return entry.name
    end
    local index = ShortlistUtils.IndexOf(list, entry.key)
    if not index then
        return entry.name
    end
    if kind ~= "trade" then
        local row = entry.row
        local stack = type(row) == "table" and math.max(1, tonumber(row.stack) or 1) or nil
        if not (stack and tonumber(row.price) and ShortlistUtils.IsListing(list[index], row.trader, row.price / stack, stack)) then
            return entry.name
        end
    end
    return ShortlistUtils.MARK .. tostring(entry.name)
end

-- ---------------------------------------------------------------- at a trader, as it opens

local Step

---The visit's buys are over: the handoff let go, the trader's results left, and the arrival goes on (its scan).
---@param why string
local function Done(why)
    if not visit or visit.done then
        return
    end
    visit.done, visit.current = true, nil
    GSL.Log("buy list: done here: %d bought (%s); %d on the list", visit.bought, why, Shortlist.Count())
    if GSL.Handoff.Phase() then
        GSL.Handoff.Drop("the buy list is done here")
    end
    local trader, results = rawget(_G, "TRADING_HOUSE_GAMEPAD"), rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS")
    if type(results) == "table" and results:IsActive() and type(trader) == "table" and type(trader.LeaveBrowseResults) == "function" then
        GSL.SafeCall("BuyListLeaveResults", trader.LeaveBrowseResults, trader)
    end
    local after = visit.after
    visit.after = nil
    if after then
        zo_callLater(GSL.Guard("BuyListAfter", after), STEP_MS)
    end
end

---@return boolean the trader's results list is up and active
local function ResultsUp()
    local results = rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS")
    return type(results) == "table" and type(results.IsActive) == "function" and results:IsActive() == true
end

---Back on the trader's results between two boxes: the rest skipped for the visit, as Back on a box (release gate S3).
local function BackOnResults()
    return Done(GSL.Fmt("Back on the trader's results: the rest skipped for this visit, %d left on the list here", (ShortlistUtils.At(Peek() or NONE, visit.guildId, nil))))
end

---The next listing on the list here, a moment on (out of the handoff's or the confirmation's own call).
local NextSoon = GSL.Guard("BuyListNext", function()
    if not visit or visit.done then
        return
    end
    if visit.resultsUp and not ResultsUp() then
        return BackOnResults()
    end
    visit.current = nil
    if GSL.Handoff.Phase() then
        GSL.Handoff.Drop("the buy list moves to its next")
    end
    Step()
end)

---A listing's confirmation done with (Buy.Offer's word): the next, or the visit's buys over.
---@param word string|nil "bought", "back", "gold", "gone", "late", or nil
local function OnBuyDone(word)
    local entry = visit and visit.current or nil
    if not entry then
        return
    end
    if word == "bought" then
        visit.bought = visit.bought + 1
    elseif word == "back" then
        return Done(GSL.Fmt("Back: the rest skipped for this visit, %d left on the list here", (ShortlistUtils.At(Peek() or NONE, visit.guildId, nil))))
    elseif word == "late" then
        -- (No other purchase can be sent while its answer may still come, Buy's `late`: the round ends with the truth.)
        return Done("no answer from the trader to the purchase: nothing more is searched for or offered this visit")
    elseif word == "gold" then
        -- (That one only: the round goes on to the next, a cheaper one included. James's call, release gate S5.)
        GSL.Log("buy list: not enough gold for %s: skipped, it stays on the list", ShortlistUtils.Words(entry))
    elseif word == "gone" then
        Remove(entry, "no longer listed at its trader")
    end
    visit.resultsUp = ResultsUp()       -- (left before the next search: Back on them, NextSoon)
    zo_callLater(NextSoon, STEP_MS)
end

---The handoff's results are up: the listing found is offered (its confirmation), or said gone and dropped.
local function OnShown(shown)
    local entry = visit and visit.current or nil
    if not entry then
        return
    end
    if shown.found and GSL.Buy.Offer(entry, OnBuyDone) then
        return
    end
    if shown.gone then
        Remove(entry, "no longer listed at its trader")
        Alert(GSL.Fmt("%s Taken off the buy list.", tostring(shown.verdict)))
    else
        GSL.Log("buy list: not offered: %s", tostring(shown.found and "found, and its id could not be read off the trader's page" or shown.verdict))
    end
    visit.resultsUp = ResultsUp()
    zo_callLater(NextSoon, STEP_MS)
end

---The handoff ended by itself (not let go by the buy list): the listing gone, or the trader not searched; the next.
local function OnEnd(outcome, ended, said)
    local entry = visit and visit.current or nil
    if not entry then
        return
    end
    if ended.leftResults then
        return BackOnResults()
    end
    if ended.gone and ended.phase ~= "shown" then
        Remove(entry, "no longer listed at its trader")
        Alert(GSL.Fmt("%s Taken off the buy list.", tostring(said or (ShortlistUtils.Words(entry) .. " is no longer listed here."))))
    end
    GSL.Log("buy list: the search ended: %s", tostring(outcome))
    zo_callLater(NextSoon, STEP_MS)
end

---The next listing on the list at this trader searched for; none left: the visit's buys are over.
function Step()
    local count, entry = ShortlistUtils.At(Peek() or NONE, visit.guildId, visit.tried)
    -- One priced above the gold he carries is skipped without asking the trader (no search, no box), said in one line;
    -- it stays on the list.
    local money = rawget(_G, "GetCurrentMoney")
    local carried = type(money) == "function" and tonumber(money()) or nil
    while count > 0 and carried and math.floor(entry.each * entry.stack + 0.5) > carried do
        visit.tried[entry] = true
        GSL.Log("buy list: skipped, more than the %d gold you carry: %s; it stays on the list", carried, ShortlistUtils.Words(entry))
        count, entry = ShortlistUtils.At(Peek() or NONE, visit.guildId, visit.tried)
    end
    if count == 0 then
        return Done("none left to offer here")
    end
    visit.tried[entry] = true
    visit.current, visit.resultsUp = entry, nil
    local begun, why = GSL.Handoff.Begin({ key = entry.key, name = entry.name, each = entry.each, stack = entry.stack, traderId = entry.trader }, "shortlist", OnEnd, OnShown)
    if not begun then
        visit.current = nil
        return Done("the trader cannot be searched: " .. tostring(why))
    end
    GSL.Count("shortlistSearches")
    GSL.Log("buy list: looking for %s here; %d more on the list here", ShortlistUtils.Words(entry), count - 1)
end

---The arrival at a trader (ScanActions' ArriveAtTrader, before its scan): where listings on the list are here, their
---confirmations first, one after another, and `after` (the arrival again) once they are done with.
---@param guildId integer the guild whose store is open
---@param after function the arrival going on
---@return boolean taken: the arrival goes on through `after`
function Shortlist.First(guildId, after)
    local list = Peek()
    if not (list and #list > 0) or (visit and visit.guildId == guildId) then
        return false
    end
    local count = ShortlistUtils.At(list, guildId, nil)
    visit = { guildId = guildId, tried = {}, bought = 0 }
    GSL.Log("buy list: at %s (%s): %d of the %d on the list are listed here", tostring(GSL.Finder.TraderName(guildId)), tostring(guildId), count, #list)
    local Handoff = GSL.Handoff
    local why = nil
    if count == 0 then
        why = nil
    elseif not (Handoff and Handoff.Ready() and GSL.Buy and GSL.Buy.Offer) then
        why = "the handoff to a trader's search is not there"
    elseif GSL.Scan.IsScanning() or GSL.Deals.IsTurning() then
        why = "a scan or a turning of the trader's pages is under way"
    elseif GSL.Search and GSL.Search.Filtered(guildId) then
        why = "a search of your own, with filters set, is on the trader's screen"
    elseif GSL.Table.IsOverTrader() then
        why = "the Market is up over the trader"
    elseif Handoff.Phase() then
        why = "a search of the handoff's is under way"
    end
    if count == 0 or why then
        visit.done = true
        if why then
            GSL.Log("buy list: no confirmation by itself here: %s", why)
        end
        return false
    end
    visit.after = after
    Step()
    return true
end

---The scan's own word of a purchase at the trader open (Scan.Bought: the item, the stack, the price, the guild): where
---it is the listing on the list, it leaves the list.
local function OnScan(event, data)
    local list = Peek()
    if event ~= "bought" or not list or type(data) ~= "table" or not (tonumber(data.stack) and tonumber(data.price)) then
        return
    end
    local index = ShortlistUtils.IndexOf(list, data.key)
    local entry = index and list[index] or nil
    if not (entry and ShortlistUtils.IsListing(entry, data.guildId, data.price / math.max(1, data.stack), data.stack)) then
        return
    end
    Remove(entry, "bought")
    RedrawTable()
end

---@return table|nil the trader's visit as held (tests)
function Shortlist.Visit()
    return visit
end

---The trader's closing, the scan's word of a purchase. Once, when the add-on is set up.
function Shortlist.Initialize()
    local getWorldName = rawget(_G, "GetWorldName")
    worldName = type(getWorldName) == "function" and tostring(getWorldName()) or "?"
    if not (GSL.Handoff and type(rawget(_G, "zo_callLater")) == "function" and rawget(_G, "EVENT_CLOSE_TRADING_HOUSE")) then
        GSL.Log("buy list: no confirmation comes up by itself at a trader: the handoff or the trader's events are not there")
        return false
    end
    EVENT_MANAGER:RegisterForEvent(GSL.name .. "_Shortlist", EVENT_CLOSE_TRADING_HOUSE, GSL.Guard("ShortlistClose", function()
        visit = nil
    end))
    GSL.Scan.Listen(GSL.Guard("ShortlistScan", OnScan))
    return true
end

GSL.Shortlist = Shortlist

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("ShortlistActions")
end
