-- GuildSalesLedgerBuyActions.lua: buying a listing from the add-on's own Market at a guild trader.
--
-- James, 2026-12-07: "Yeah, let's build the buy from market functionality. I think we might need to
-- mess with some of the keybinds a little bit, but I'm not sure." The plan's settled decision 5: every
-- purchase on a button press with a confirmation; no unattended buys.
--
-- What the game allows (the buy probe's console run, 2026-12-07): a listing of the trader James
-- stands at is bought by its unique id from any page, SetPendingItemPurchaseByItemUniqueId(id, price);
-- another trader's is refused ("Could not find specified item."). James: "it does work within the
-- same trader ... if it's a totally different trader, then you can't buy something from a different
-- trader." So the button shows only on a row whose listing is at the trader open.
--
-- The unique ids: scans do not keep them, so each page the trader's search brings this visit (a
-- search, a scan, a page turned) leaves its listings' ids here, in memory only, for the trader open
-- alone, MAX_KEPT at most; never saved, let go when the trader is left or another store's pages come.
-- A row whose listing no page of this visit showed is bought all the same (0.49.0; James, 2026-12-07, of 0.48.0:
-- "Holding triangle does nothing. There's no keybind and no buy prompt or anything."; its log: no `buy:` line, the
-- scan had read one page of the store): the press searches the trader for it, the game's own Search From Item
-- (HandoffActions), the page it comes on leaves its id, and the confirmation shows over the trader's results.
-- Done with, the Market is back on its row (Fetch, Settle).
--
-- The button (Buy.KEYBIND, the third face button held, Triangle / Y) sits among the table's row
-- buttons (TableActions asks Buy.RowButtons). It opens a confirmation dialog, never a scene (a scene
-- over a trader ends the visit on the console): item, stack, price, seller and trader. Only its Buy
-- asks the game, in one press: ClearPendingItemPurchase(), SetPendingItemPurchaseByItemUniqueId(id,
-- price), ConfirmPendingItemPurchase(), so nothing can set another pending purchase between the set
-- and the send. The answer: EVENT_TRADING_HOUSE_RESPONSE_RECEIVED for the purchase, an
-- EVENT_TRADING_HOUSE_ERROR while the trader awaits it, the trader left, or no word in ANSWER_WAIT_MS
-- (an answer after that is still heard). Anything but success clears the pending purchase and says
-- "Nothing was bought" in an alert; the game's own alert says its words beside it.
--
-- The game's answers are named from RESULT_NAMES, a fixed list of the game's constants, each read by
-- its name: on the console the probe's walk of every global threw at a protected function
-- ("Attempt to access a private function 'UnbindAllKeysFromAction' from insecure code"), and the
-- answer went unheard.
--
-- A purchase the game confirms is booked as one made with the game's own Buy, once: the trader
-- screen's own path books a listing that leaves the page it holds (DealsActions, OnPurchased; seen by
-- the count of purchases booked rising), and otherwise it is booked here: Scan.Bought (out of the
-- scans and so out of the Market, into the gone listings and the Trades journal) and Market.Bought,
-- under the guild of the trader it was listed at (the trader may be left before the booking).
local GSL = GuildSalesLedger
local QueryUtils = GSL.QueryUtils
local StoreUtils = GSL.StoreUtils
local ScanUtils = GSL.ScanUtils
local HandoffUtils = GSL.HandoffUtils

local Buy = {}

Buy.KEYBIND = "UI_SHORTCUT_QUINARY"
Buy.CONFIRM = "GUILD_SALES_LEDGER_BUY_CONFIRM"
Buy.MAX_KEPT = 10000            -- listings' ids kept of the trader open (a store in the field: 4,900 to 6,400)
local ANSWER_WAIT_MS = 10000    -- from the confirmation to giving up on an answer; and on the trader's search coming free
local FREE_LOOK_MS = 250        -- how often the trader's search is looked at while a purchase or the scan's going on waits for it
local BOOK_AFTER_MS = 200       -- from the answer to the booking: the trader screen's own path has run by then
-- A box the add-on puts up by itself (the next listing of a row's run, each box of the arrival round) takes Buy only this
-- long after it is shown: a second press meant for the box before it (a double tap) or for the trader's screen would
-- otherwise buy a listing never read, since the game's gamepad dialog has no input delay of its own (release gate R1:
-- the next box was up 140 ms after Buy). Back works at once; a box he raised by holding the button takes Buy at once.
local BY_ITSELF_HOLD_MS = 500
local SLOTS = 5                 -- a listing kept: its stack, price, seller, unique id and when it runs out, in a row of five

-- The trader's answers (ESOUIDocumentation.txt, TradingHouseResult), read each by its name.
local RESULT_NAMES = {
    "TRADING_HOUSE_RESULT_AWAITING_INITIAL_STATUS", "TRADING_HOUSE_RESULT_CANCEL_SALE_PENDING", "TRADING_HOUSE_RESULT_CANT_AFFORD_BUYPRICE",
    "TRADING_HOUSE_RESULT_CANT_AFFORD_POST_FEE", "TRADING_HOUSE_RESULT_CANT_BUY_YOUR_OWN_POSTS", "TRADING_HOUSE_RESULT_CANT_POST_BOUND",
    "TRADING_HOUSE_RESULT_CANT_POST_FROM_THAT_BAG", "TRADING_HOUSE_RESULT_CANT_POST_LOCKED", "TRADING_HOUSE_RESULT_CANT_POST_STOLEN",
    "TRADING_HOUSE_RESULT_CANT_SELL_FOR_FREE", "TRADING_HOUSE_RESULT_CANT_SELL_FOR_OVER_MAX_AMOUNT", "TRADING_HOUSE_RESULT_CANT_SWITCH_GUILDS_WHILE_AWAITING_RESPONSE",
    "TRADING_HOUSE_RESULT_GUILD_TOO_SMALL", "TRADING_HOUSE_RESULT_INVALID_GUILD_ID", "TRADING_HOUSE_RESULT_ITEM_NOT_FOUND",
    "TRADING_HOUSE_RESULT_LISTINGS_PENDING", "TRADING_HOUSE_RESULT_NAME_MATCH_PENDING", "TRADING_HOUSE_RESULT_NOT_A_MEMBER",
    "TRADING_HOUSE_RESULT_NOT_IN_A_GUILD", "TRADING_HOUSE_RESULT_NOT_OPEN", "TRADING_HOUSE_RESULT_NO_NAME_SEARCH_DATA",
    "TRADING_HOUSE_RESULT_NO_PERMISSION", "TRADING_HOUSE_RESULT_POST_PENDING", "TRADING_HOUSE_RESULT_PURCHASE_PENDING",
    "TRADING_HOUSE_RESULT_QUEUED_POST", "TRADING_HOUSE_RESULT_SEARCH_PENDING", "TRADING_HOUSE_RESULT_SEARCH_RATE_EXCEEDED",
    "TRADING_HOUSE_RESULT_SUCCESS", "TRADING_HOUSE_RESULT_TOO_MANY_POSTS",
}
-- Why nothing was bought, in plain words, for the refusals a purchase meets; any other answer by its name.
local PLAIN = {
    TRADING_HOUSE_RESULT_ITEM_NOT_FOUND = "the listing is no longer there (bought or taken down)",
    TRADING_HOUSE_RESULT_CANT_AFFORD_BUYPRICE = "not enough gold",
    TRADING_HOUSE_RESULT_CANT_BUY_YOUR_OWN_POSTS = "it is your own listing",
    TRADING_HOUSE_RESULT_NOT_OPEN = "the trader is not open",
    TRADING_HOUSE_RESULT_PURCHASE_PENDING = "another purchase is still out",
    TRADING_HOUSE_RESULT_SEARCH_PENDING = "the trader is busy with a search",
}

-- The ids of the trader open: { guildId, n (listings kept), byKey = { [item key] = { stack, price, seller, id, expiry, ... } } }
local here = nil
local attempt = nil     -- the purchase asked of the game, until its answer: { listing, calls, notes, phase, countBefore }
local late = nil        -- the attempt whose answer was given up on, until that answer comes, the game's own Buy sends one, or the trader is left; a new purchase is held while it stands
local holding = nil     -- the listing pressed for while the scan under way stops between pages for it (Scan.Pause)
local confirming = nil  -- the listing the confirmation shows, until its Buy or Cancel
local carry = false     -- the scan stopped for a purchase: taken up again once the purchase is done with (Carry)
local fetched = nil     -- the listing the trader is searched for because no id of it is kept (Fetch), until its purchase is done with: Handoff.Begin's target
-- From the confirmation of a purchase made with a scan paused for it to the scan's going on: what of the Market changed
-- under it, for one line a purchase (Carry). { changed (the scans' "changed" heard), index (Finder.IndexToken then),
-- rows (the Market's rows' reading token then) }; nil: none watched. (gsl-buyscan: each is to read 0, the pause ending
-- the page turning only.)
local watch = nil
-- The scan's bar stands through a purchase's answer and the quiet re-reading of the Market after it (gate S2; James,
-- 2026-12-08: "If I buy something, it should pause the scan, should let me buy it, and then the progress bar should just
-- continue"): when the answer of success came with a scan's bar showing (a scan under way or paused), until the
-- readings that follow it have ended and the scan has gone on (Buy.HoldsScanBar, asked by the Market's bar). Game ms of
-- that answer; nil: no bar held.
local barHeld = nil
local BAR_HOLD_MS = 30000
local wholeDue = false  -- that search was made with a scan paused for it: the whole store is searched for again before the scan goes on (Carry)
local saidWhy = nil     -- why Buy is not offered on the row under the cursor, as last logged (Offered)
local saidCount = 0     -- such lines this trader visit, at most WHY_SAID
local WHY_SAID = 10
local resultNames = nil
-- How the purchase last done with ended, for Settle's word to whoever waits on it: "bought", "back" (Cancel or closed),
-- "gold" (not enough), "gone" (the listing no longer there), else nil.
local ended = nil
-- Who waits on the purchase under way being done with (Buy.Offer: the buy list at a trader's opening), called once with
-- `ended`'s word.
local onDone = nil
-- A row of the Market standing for several listings of its item at the trader open, bought one after another (Buy.Pressed):
-- { key, name, bought }, until he stops, the gold runs out or none is left; nil with none.
local rowRun = nil

local function Alert(text)
    local alert = rawget(_G, "ZO_Alert")
    if alert and rawget(_G, "UI_ALERT_CATEGORY_ALERT") then
        alert(UI_ALERT_CATEGORY_ALERT, nil, "Guild Sales Ledger: " .. text)
    end
end

---@param value any a trader's answer
---@return string|nil the constant's name
local function NameKey(value)
    if not resultNames then
        resultNames = {}
        for _, name in ipairs(RESULT_NAMES) do
            local number = rawget(_G, name)
            if number ~= nil and resultNames[number] == nil then
                resultNames[number] = name
            end
        end
    end
    return resultNames[value]
end

---@param value any
---@return string "TRADING_HOUSE_RESULT_SUCCESS (0)"
local function NameOf(value)
    return GSL.Fmt("%s (%s)", NameKey(value) or "unnamed", tostring(value))
end

---@param value any
---@return string why nothing was bought, in plain words
local function PlainOf(value)
    local name = NameKey(value)
    return name and PLAIN[name] or GSL.Fmt("the trader refused it (%s)", NameOf(value))
end

local function IdText(id)
    local toString = rawget(_G, "Id64ToString")
    if id ~= nil and type(toString) == "function" then
        local ok, text = pcall(toString, id)
        if ok and text then
            return tostring(text)
        end
    end
    return tostring(id)
end

local function TraderWords(guildId, guildName)
    local ok, label = pcall(GSL.Finder.TraderLabel, guildId)
    if ok and type(label) == "string" and label ~= "" and label ~= ("Guild " .. tostring(guildId)) then
        return label
    end
    return guildName ~= nil and guildName ~= "" and guildName or ("Guild " .. tostring(guildId))
end

---@param listing table
---@return string "Rosin at 450 (200) from @Seller"
local function ListingWords(listing)
    return GSL.Fmt("%s from %s", HandoffUtils.ListingWords(listing.name, listing.stack, listing.price / listing.stack), tostring(listing.seller))
end

---The table's buttons asked again (one shown or not as a purchase begins or ends).
local function RefreshButtons()
    local Table = GSL.Table
    local screen = Table and Table.GetScreen and Table.GetScreen() or nil
    if screen and Table.IsShowing() then
        GSL.SafeCall("BuyButtons", screen.UpdateKeybinds, screen)
    end
end

-- ---------------------------------------------------------------- the ids of the trader open

---@param list table a key's row of fives
---@return integer|nil the place of the listing's five
local function PlaceOf(list, stack, price, seller)
    for at = 1, #list, SLOTS do
        if list[at] == stack and list[at + 1] == price and list[at + 2] == seller then
            return at
        end
    end
    return nil
end

---@param key string
---@param stack integer
---@param price integer
---@param seller string
local function Forget(key, stack, price, seller)
    local list = here and here.byKey[key]
    local at = list and PlaceOf(list, stack, price, seller)
    if not at then
        return
    end
    for _ = 1, SLOTS do
        table.remove(list, at)
    end
    if #list == 0 then
        here.byKey[key] = nil
    end
    here.n = here.n - 1
end

---The page the trader's search holds now: its listings' ids kept (not the player's own).
local function Capture()
    local guildId = GSL.Scan.TraderGuild()
    if not guildId then
        return
    end
    if not here or here.guildId ~= guildId then
        here = { guildId = guildId, n = 0, byKey = {} }
    end
    local count = tonumber((GetTradingHouseSearchResultsInfo())) or 0
    local me, now = GetDisplayName(), GetTimeStamp()
    local byKey = here.byKey
    for slot = 1, count do
        local _icon, name, _quality, stack, seller, left, price, _currency, id = GetTradingHouseSearchResultItemInfo(slot)
        stack, price = tonumber(stack), tonumber(price)
        if name ~= nil and name ~= "" and stack and stack > 0 and price and price > 0 and id ~= nil and type(seller) == "string" and seller ~= "" and seller ~= me then
            local key = StoreUtils.KeyOfLink(GetTradingHouseSearchResultItemLink(slot, LINK_STYLE_DEFAULT))
            if key then
                local list = byKey[key]
                local at = list and PlaceOf(list, stack, price, seller)
                if at then
                    list[at + 3], list[at + 4] = id, now + math.floor(tonumber(left) or 0)
                elseif here.n < Buy.MAX_KEPT then
                    if not list then
                        list = {}
                        byKey[key] = list
                    end
                    local n = #list
                    list[n + 1], list[n + 2], list[n + 3], list[n + 4], list[n + 5] = stack, price, seller, id, now + math.floor(tonumber(left) or 0)
                    here.n = here.n + 1
                end
            end
        end
    end
end

---@return integer listings whose ids are kept
---@return integer traders they are of (0 or 1)
function Buy.Kept()
    return here and here.n or 0, here and 1 or 0
end

---Every id let go (the trader left).
function Buy.LetGo()
    here = nil
end

---The scans let a listing of the trader open go (bought at the game's own Buy, or found gone by a search): its id too.
---@param event string
---@param data table|nil { guildId, key, stack, price, seller (its place in the scan) }
local function OnScans(event, data)
    if watch and event == "changed" then
        watch.changed = watch.changed + 1
    elseif watch and event == "bought" then
        watch.bought = watch.bought + 1      -- (its item's group is marked in the Market store: the one mark a purchase makes)
    end
    if (event ~= "bought" and event ~= "went") or type(data) ~= "table" or not here or data.guildId ~= here.guildId then
        return
    end
    local record = GSL.Scan.Record(data.guildId)
    local seller = record and data.seller and ScanUtils.SellerName(record, data.seller) or nil
    local list = data.key and here.byKey[data.key]
    if not (list and seller) then
        return
    end
    for at = 1, #list, SLOTS do
        if list[at] == data.stack and list[at + 1] == data.price and ScanUtils.SellerText(list[at + 2]) == seller then
            Forget(data.key, list[at], list[at + 1], list[at + 2])
            return
        end
    end
end

-- ---------------------------------------------------------------- the row's listing

---The id kept of a listing of the trader open, by what a row of the Market says of it.
---@param key string|nil the item
---@param traderId integer|nil the guild whose trader holds it
---@param each number|nil its price for one
---@param stack integer|nil
---@param seller string|nil where the row names one
---@return table|nil list the key's fives, where the listing is at the trader open and its id is kept
---@return integer|nil at its place there
local function Kept(key, traderId, each, stack, seller)
    if not key or not here or traderId ~= here.guildId or traderId ~= GSL.Scan.TraderGuild() then
        return nil, nil
    end
    local list = here.byKey[key]
    if not list then
        return nil, nil
    end
    for at = 1, #list, SLOTS do
        if HandoffUtils.Same(key, list[at + 1], list[at], ScanUtils.SellerText(list[at + 2]), key, each, stack, seller) then
            return list, at
        end
    end
    return nil, nil
end

---@return boolean the confirmation dialog is registered
local function DialogReady()
    return type(rawget(_G, "ESO_Dialogs")) == "table" and ESO_Dialogs[Buy.CONFIRM] ~= nil and rawget(_G, "ZO_Dialogs_ShowGamepadDialog") ~= nil
end

---@return boolean the trader's pages are free: no scan, reading or Find Deals turns them (a purchase would go out among their requests)
local function PagesFree()
    local Deals = GSL.Deals
    return not GSL.Scan.IsScanning() and not (Deals.IsTurning and Deals.IsTurning())
end

---@return boolean the trader's search has nothing out: no request sent and unanswered, none held back for the cooldown,
---no answer awaited (the game's own test before it sends one, ZO_TradingHouseSearch:CanDoCommonOperation)
local function SearchFree()
    local search = rawget(_G, "TRADING_HOUSE_SEARCH")
    return type(search) == "table" and search:GetSearchState() ~= TRADING_HOUSE_SEARCH_STATE_WAITING and not search.waitingToSearch
        and (search.awaitingResponseType == nil or search.awaitingResponseTimedOut == true)
end

---Why the button does not show on the row the cursor is on; nil where it shows. Fixed words, no string made: asked at
---every move of the cursor.
---@param screen table
---@return string|nil why "" where there is nothing to say (the Market is not up over a trader)
local function WhyNot(screen)
    if not GSL.Table.IsOverTrader() or GSL.Table.IsAside() then
        return ""
    end
    local looking = GSL.Table.LOOKING_TABS[GSL.Table.OverTab() or ""]
    if looking then
        return "the Market is up over the trader's " .. looking .. " tab: Buy is offered on the Market up over its Browse tab"
    end
    if attempt or holding or confirming or fetched then
        return ""       -- (a purchase is under way: its own lines say so)
    end
    if not DialogReady() then
        return "the confirmation dialog is not there"
    end
    if not (PagesFree() or GSL.Scan.IsScanning()) then
        return "the trader's pages are being turned (Find Deals, or a search's reading)"
    end
    local key, _name, traderId, each, stack, seller = GSL.Handoff.ListingOf(screen)
    if not key then
        return ""       -- (no listing under the cursor: a row of another kind, or the rows being read)
    end
    if traderId ~= GSL.Scan.TraderGuild() then
        return "the row's listing is at another trader"
    end
    if not Kept(key, traderId, each, stack, seller) and not GSL.Handoff.Ready() then
        return "no id of the listing is kept and the trader cannot be searched for it"
    end
    return nil
end

---@param screen table
---@return boolean the button shows on the row the cursor is on: its listing is at the trader open, with the trader's
---pages free or turned by a scan (which stops for the purchase: Buy.Pressed). Where it does not show, the log says why,
---when the reason changes and at most WHY_SAID times a trader visit (0.48.0's log had no word of it).
local function Offered(screen)
    local why = WhyNot(screen)
    if why ~= saidWhy then
        saidWhy = why
        if why and why ~= "" and saidCount < WHY_SAID then
            saidCount = saidCount + 1
            GSL.Log("buy: not offered on the row under the cursor: %s", why)
        end
    end
    return why == nil
end

---The trader's search made of the whole store again, as it was while the scan ran: a listing with no id kept was
---searched for by its item (Fetch), which left the item's name in the trader's filters, and a scan is of the whole store
---(ScanActions' Toggle begins none on a search with filters). The Browse tab's filters go back to nothing set by the
---game's own resetting of them (ZO_GamepadTradingHouse_Browse:ResetFilterValuesToDefaults,
---tradinghouse_browse_gamepad.lua:343-347: nothing was set before, or no scan would have run), and its search is
---made again (ZO_TradingHouseSearch:DoSearch), under the Market. Each under pcall: where either is not there or
---fails, or the filters read as set still, nothing is searched and the scan stays stopped.
---@return boolean asked
local function WholeStore()
    local browse, search = rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE"), rawget(_G, "TRADING_HOUSE_SEARCH")
    if type(browse) ~= "table" or type(browse.ResetFilterValuesToDefaults) ~= "function" or type(search) ~= "table" or type(search.DoSearch) ~= "function" then
        GSL.Log("buy: the whole store is not searched for again: the game's Browse tab or its search is not there")
        return false
    end
    local reset, why = pcall(browse.ResetFilterValuesToDefaults, browse)
    local set = reset and GSL.Search.FiltersSet() or nil
    if not reset or set then
        GSL.Log("buy: the whole store is not searched for again: %s", reset and ("the trader's filters read as set still (" .. tostring(set) .. ")") or ("resetting the trader's filters failed: " .. tostring(why)))
        return false
    end
    local sent, err = pcall(search.DoSearch, search)
    GSL.Log("buy: the trader's filters are back to nothing set, and the whole store is searched for again%s", sent and "" or (": FAILED: " .. tostring(err)))
    return sent
end

---The scan that stopped for a purchase is taken up again at the page that was due, once the purchase is done with (its
---answer, a refusal, no answer, Cancel, or not asked) and the trader's search is free (a page the scan asked for may be
---out). Under the Market the trader's results are lent for the moment it takes, by
---the table's own stepping aside and back (TableActions), so the scan's pages turn under the Market as before.
---Where the trader was searched for the listing first (Fetch), its search is the item's: with the Market back over it,
---the whole store is searched for again first (WholeStore), and the scan goes on from that search's results.
local function Carry()
    if not carry or attempt or holding or confirming or fetched then
        return
    end
    local waited, asked = 0, false
    local function Go()
        if not carry or attempt or holding or confirming or fetched then
            return      -- (another purchase began meanwhile: its end carries the scan on)
        end
        -- Ended meanwhile (Back out of the Market, the trader left, a search of his own at the trader's screen, gate S1):
        -- nothing is held to go on, and a scan stopped early is taken up only by Resume Scan.
        if not (GSL.Scan.IsPaused and GSL.Scan.IsPaused()) then
            carry, wholeDue, watch = false, false, nil
            GSL.Log("buy: the scan paused for the purchase ended meanwhile: nothing is taken up (Resume Scan at the trader takes it up)")
            return
        end
        local Table = GSL.Table
        local guildId = GSL.Scan.TraderGuild()
        if GSL.Scan.IsScanning() or (GSL.Deals.IsTurning and GSL.Deals.IsTurning()) or guildId == nil or Table.IsAside() then
            local said = wholeDue and guildId ~= nil and not GSL.Scan.IsScanning()
            carry, wholeDue, watch = false, false, nil
            GSL.Log("buy: the scan paused for the purchase is not taken up here: %s", guildId == nil and "the trader was left" or "the trader's pages are someone else's now")
            -- (Paused, it will not go on: ended as a stop, what it read kept. Silent: the trader left, or said below.)
            GSL.SafeCall("BuyEndPaused", GSL.Scan.EndPaused, guildId == nil and "the trader was left" or "the trader's pages are someone else's now", true)
            if said then
                Alert("The scan stopped for the purchase: Reset Search and Search at the trader, then Resume Scan.")
            end
            return
        end
        if not SearchFree() then
            waited = waited + FREE_LOOK_MS
            if waited <= ANSWER_WAIT_MS then
                zo_callLater(GSL.Guard("BuyCarry", Go), FREE_LOOK_MS)
                return
            end
            carry, wholeDue, watch = false, false, nil
            GSL.Log("buy: the scan paused for the purchase is not taken up: the trader's search stayed busy %d s", ANSWER_WAIT_MS / 1000)
            GSL.SafeCall("BuyEndPaused", GSL.Scan.EndPaused, "the trader's search stayed busy", true)
            Alert("The trader stayed busy: Resume Scan at the trader takes the scan up.")
            return
        end
        if wholeDue and (not asked or GSL.Search.Filtered(guildId)) then
            -- The search in hand is the item's (taken as that until the whole store has been asked for, whatever the
            -- reading of its filters says: a scan is never taken up over a part of the store). Asked for once, with the
            -- Market over the trader (at the trader's own results the search on show is the player's to keep); then
            -- waited for as a busy search is.
            if not asked and Table.IsOverTrader() and WholeStore() then
                asked, waited = true, 0
                zo_callLater(GSL.Guard("BuyCarry", Go), FREE_LOOK_MS)
                return
            end
            carry, wholeDue, watch = false, false, nil
            GSL.Log("buy: the scan paused for the purchase is not taken up: the trader's search is the item's still (Reset Search and Search at the trader, then Resume Scan)")
            GSL.SafeCall("BuyEndPaused", GSL.Scan.EndPaused, "the trader's search is the item's", true)
            Alert("The scan stopped for the purchase: Reset Search and Search at the trader, then Resume Scan.")
            return
        end
        carry, wholeDue = false, false
        local aside = Table.IsOverTrader() and select(2, GSL.SafeCall("BuyCarryAside", Table.StepAside)) == true
        local _, begun = GSL.SafeCall("BuyCarryResume", GSL.Scan.Resume, "the scan taken up again after a purchase")
        if aside then
            GSL.SafeCall("BuyCarryBack", Table.StepBack)
        end
        GSL.Log("buy: the scan paused for the purchase %s", begun and "goes on" or "was not taken up (Resume Scan at the trader takes it up)")
        local watched = watch
        watch = nil
        if begun and watched then
            -- His next export says whether anything of the Market moved under the purchase, as 0.55.0 works (gate S3): the
            -- scans' "changed", the Market store's groups marked (pending, and written by its rounds), the quiet readings of
            -- the Market's rows, and their laying out afresh (TakeQuietly does it where the rows' token moved). Each should
            -- read 0 but the bought item's own group (where it was in the scan kept) and the purchase's one quiet reading.
            local screen = Table.GetScreen and Table.GetScreen() or nil
            local rows = screen and screen.result and screen.result.summary and screen.result.summary.token or nil
            local MS = GSL.MarketStore
            local marked = ((MS and MS.Marks and MS.Marks() or 0) - watched.marks) + ((MS and MS.Written and MS.Written() or 0) - watched.written)
            GSL.Log("buy: between the confirmation and the scan's going on: %d \"changed\" heard, %d group(s) of the store marked beyond the bought item's own (%d of its own), %d quiet reading(s) of the Market's rows, %d re-layout(s) of the Market's rows",
                watched.changed, math.max(0, marked - watched.bought), math.min(marked, watched.bought), (GSL.diagnostics.counters.tableReadQuietly or 0) - watched.quiet,
                (watched.rows ~= nil and rows ~= watched.rows) and 1 or 0)
        elseif not begun then
            GSL.SafeCall("BuyEndPaused", GSL.Scan.EndPaused, "it could not go on", true)
        end
    end
    zo_callLater(GSL.Guard("BuyCarry", Go), FREE_LOOK_MS)
end

---A purchase is done with (bought, refused, unanswered, cancelled or never asked): where the trader was searched for
---its listing (Fetch) and its results are still up for it, they give way to the Market again, on the row it left
---(Handoff.Back); and a scan paused for the purchase goes on (Carry).
local Confirm, NextOfRow

local function Settle()
    local target = fetched
    fetched = nil
    if target and GSL.Handoff.Returning() then
        GSL.SafeCall("BuyBackToMarket", GSL.Handoff.Back, "the purchase is done with")
    end
    local word, waiter = ended, onDone
    ended, onDone = nil, nil
    if rowRun and NextOfRow(word) then
        return
    end
    Carry()
    if waiter then
        GSL.SafeCall("BuyDone", waiter, word)
    end
end

-- ---------------------------------------------------------------- the purchase and the game's answer

---The attempt ends: its one line, and the pending purchase cleared where it did not go through.
---@param outcome string the answer, in the log's words
---@param clear boolean ClearPendingItemPurchase() first
---@param alert string|nil words for the player
local function End(outcome, clear, alert)
    local current = attempt
    if not current then
        return
    end
    attempt = nil
    if clear then
        local ok, err = pcall(ClearPendingItemPurchase)
        current.calls[#current.calls + 1] = ok and "ClearPendingItemPurchase()" or GSL.Fmt("ClearPendingItemPurchase() threw: %s", tostring(err))
    end
    local listing = current.listing
    GSL.Log("buy: %s%s at %s (%s): %s: %s%s", current.late and GSL.Fmt("late answer, after the %d s wait: ", ANSWER_WAIT_MS / 1000) or "", ListingWords(listing),
        TraderWords(listing.guildId, listing.guildName), tostring(listing.guildId), table.concat(current.calls, " then "), outcome,
        #current.notes > 0 and ("; " .. table.concat(current.notes, "; ")) or "")
    if alert then
        Alert(alert)
    end
    RefreshButtons()
    Settle()
end

---A moment after the answer of success: booked by the trader screen's own path, or here.
local function Book(current, answer)
    local listing = current.listing
    -- (Before the purchase is booked: its "bought" marks the item's group, and the Market on screen begins that round.)
    barHeld = GSL.Scan.Progress and GSL.Scan.Progress() ~= nil and GetGameTimeMilliseconds() or nil
    local booked
    if (GSL.diagnostics.counters.bought or 0) > current.countBefore then
        booked = "booked by the trader screen's own path"
    else
        local itemData = { itemLink = StoreUtils.LinkOfKey(listing.key), name = listing.name, stackCount = listing.stack, purchasePrice = listing.price,
            sellerName = listing.seller, timeRemaining = math.max(0, listing.expiry - GetTimeStamp()), itemUniqueId = listing.id }
        GSL.Scan.Bought(itemData, listing.guildId, listing.guildName)
        if GSL.Market and GSL.Market.Bought then
            GSL.Market.Bought(itemData, listing.guildId)
        end
        booked = "booked here"
    end
    if here and here.guildId == listing.guildId then
        Forget(listing.key, listing.stack, listing.price, listing.seller)
    end
    GSL.Count("buyBought")
    ended = "bought"
    attempt = current
    local viaResults = fetched ~= nil      -- (bought over the trader's results: the way back to the Market reads it anew, HandoffActions' Finish)
    End(answer .. "; " .. booked, false, GSL.Fmt("Bought %s.", ListingWords(listing)))
    -- The rows on show are of the scans as they were: read anew under them, as after a scan's end (Table.Reread).
    if GSL.Table.IsOverTrader() and not viaResults then
        GSL.SafeCall("BuyReread", GSL.Table.Reread)
    end
end

---@param how string the answer, in the log's words
---@param value any the answer's value
---Whether the Market's bar shows the scan's own bar over a quiet reading under way (TableActions' Screen:RefreshBar): yes
---from a purchase's answer of success with a scan's bar showing, while the readings after it run or the scan has not
---yet gone on; let go at the first ask with neither, or after BAR_HOLD_MS. A full reading of the Market's, or one begun
---otherwise, keeps its blue bar (asked only with no full reading under way).
---@param busy boolean a quiet reading or the price list's work is under way
---@return boolean
function Buy.HoldsScanBar(busy)
    if not barHeld then
        return false
    end
    if GetGameTimeMilliseconds() - barHeld > BAR_HOLD_MS or not (busy or carry or attempt) then
        barHeld = nil
        return false
    end
    return true
end

local function Refused(how, value)
    -- A listing the game no longer finds: its id names nothing any longer.
    local listing = attempt.listing
    if NameKey(value) == "TRADING_HOUSE_RESULT_ITEM_NOT_FOUND" and here and here.guildId == listing.guildId then
        Forget(listing.key, listing.stack, listing.price, listing.seller)
    end
    GSL.Count("buyRefused")
    ended = (NameKey(value) == "TRADING_HOUSE_RESULT_CANT_AFFORD_BUYPRICE" and "gold") or (NameKey(value) == "TRADING_HOUSE_RESULT_ITEM_NOT_FOUND" and "gone") or nil
    End(how .. "; the pending purchase cleared", true, GSL.Fmt("Nothing was bought: %s.", PlainOf(value)))
end

---EVENT_TRADING_HOUSE_RESPONSE_RECEIVED: the answer to the purchase; or, after the wait was given up, the answer that
---came late (the purchase may have gone through all the same: booked and said).
local function OnResponse(_eventCode, responseType, result)
    if responseType ~= TRADING_HOUSE_RESULT_PURCHASE_PENDING then
        return
    end
    local current = attempt
    if not current and late then
        current, late = late, nil
        current.phase = "confirmed"
        attempt = current
    end
    if not current or current.phase ~= "confirmed" then
        return
    end
    local answer = GSL.Fmt("answer %s, %s", NameOf(responseType), NameOf(result))
    if result == TRADING_HOUSE_RESULT_SUCCESS then
        current.phase = "booking"
        zo_callLater(GSL.Guard("BuyBook", function()
            if attempt == current then
                attempt = nil
                Book(current, answer)
            end
        end), BOOK_AFTER_MS)
    else
        Refused(answer, result)
    end
end

---EVENT_TRADING_HOUSE_ERROR while the purchase is out: its refusal, unless the trader's search awaits another request,
---whose error it then is (noted on the line).
local function OnTraderError(_eventCode, errorCode)
    local current = attempt
    if not current or current.phase ~= "confirmed" then
        return
    end
    local how = GSL.Fmt("EVENT_TRADING_HOUSE_ERROR %s", NameOf(errorCode))
    local search = rawget(_G, "TRADING_HOUSE_SEARCH")
    local awaited = type(search) == "table" and search.awaitingResponseType or nil
    if awaited ~= nil and awaited ~= TRADING_HOUSE_RESULT_PURCHASE_PENDING then
        current.notes[#current.notes + 1] = GSL.Fmt("%s came while the trader awaited %s", how, NameOf(awaited))
        return
    end
    Refused("answer " .. how, errorCode)
end

---EVENT_TRADING_HOUSE_AWAITING_RESPONSE: a purchase sent that is not this one (the game's own Buy) means a late answer
---from now on is that purchase's: the hold ends, and the strip is asked again so its greyed "Buy: Awaiting Last Answer"
---goes (r3 review N1: through 0.48.0's buy round the hold ended here with no refresh, the only such path).
local function OnAwaiting(_eventCode, responseType)
    if responseType == TRADING_HOUSE_RESULT_PURCHASE_PENDING and not (attempt and attempt.phase == "confirmed") and late then
        late = nil
        RefreshButtons()
    end
end

---@param listing table
---@return boolean still the trader open, its pages free, and the listing still kept (a search may have found it gone meanwhile)
local function StillThere(listing)
    local list = here and here.guildId == listing.guildId and here.byKey[listing.key]
    local at = list and PlaceOf(list, listing.stack, listing.price, listing.seller)
    return GSL.Scan.TraderGuild() == listing.guildId and at ~= nil and PagesFree()
end

---@param listing table
local function NotAsked(listing)
    GSL.Log("buy: not asked: %s at %s is not to be bought now (the trader left, the listing gone, or its pages turning)", ListingWords(listing), tostring(listing.guildId))
    Alert("Nothing was bought: the trader or the listing changed under the confirmation.")
    RefreshButtons()
    Settle()
end

---The purchase sent, once the trader's search has nothing out: a pending purchase left over cleared, the listing set by
---its unique id and price, and the purchase sent, in the one go. Never among the trader's other requests: a scan's
---page, the one it asked for last included (its answer would be heard as the purchase's, and
---the game's search would drop the page's).
---@param current table the attempt
---@param waited integer ms waited for the search so far
local function Send(current, waited)
    if attempt ~= current then
        return
    end
    if not SearchFree() then
        if waited < ANSWER_WAIT_MS then
            zo_callLater(GSL.Guard("BuySend", function() Send(current, waited + FREE_LOOK_MS) end), FREE_LOOK_MS)
            return
        end
        End(GSL.Fmt("not sent: the trader's search stayed busy %d s", ANSWER_WAIT_MS / 1000), false, "Nothing was bought: the trader stayed busy with a search.")
        return
    end
    local listing = current.listing
    if waited > 0 and not StillThere(listing) then
        attempt = nil
        NotAsked(listing)
        return
    end
    if waited > 0 then
        current.notes[#current.notes + 1] = GSL.Fmt("sent once the trader's search was free, after %d ms", waited)
    end
    current.phase = "set"
    local cleared, clearErr = pcall(ClearPendingItemPurchase)
    current.calls[1] = cleared and "ClearPendingItemPurchase()" or GSL.Fmt("ClearPendingItemPurchase() threw: %s", tostring(clearErr))
    local ok, err = pcall(SetPendingItemPurchaseByItemUniqueId, listing.id, listing.price)
    current.calls[2] = GSL.Fmt("SetPendingItemPurchaseByItemUniqueId(%s, %s)", IdText(listing.id), tostring(listing.price)) .. (ok and "" or GSL.Fmt(" threw: %s", tostring(err)))
    if not ok then
        End("not sent; the pending purchase cleared", true, "Nothing was bought: the game would not take the purchase from the add-on.")
        return
    end
    current.countBefore = GSL.diagnostics.counters.bought or 0
    current.phase = "confirmed"
    local sent, sendErr = pcall(ConfirmPendingItemPurchase)
    current.calls[3] = "ConfirmPendingItemPurchase()" .. (sent and "" or GSL.Fmt(" threw: %s", tostring(sendErr)))
    if not sent then
        End("not sent; the pending purchase cleared", true, "Nothing was bought: the game would not take the purchase from the add-on.")
        return
    end
    GSL.Count("buySent")
    zo_callLater(GSL.Guard("BuyWait", function()
        if attempt == current and current.phase == "confirmed" then
            -- The game's search holds every request back while it awaits an answer (CanDoCommonOperation): none in the
            -- wait is taken as the game takes a timeout, and what holds the search back is put right, as the page
            -- turning does for a page (DealsActions' Watch), so the trader can be asked again (a scan taken up again).
            local search = rawget(_G, "TRADING_HOUSE_SEARCH")
            if type(search) == "table" and search.awaitingResponseType == TRADING_HOUSE_RESULT_PURCHASE_PENDING then
                search.awaitingResponseTimedOut = true
            end
            -- An answer may still come: it is said and, a success, booked (OnResponse). Till it comes or the trader is
            -- left, a new purchase is held (`late`: Run and Buy.Pressed refuse while it stands): the game's answer names no listing, so that late one would be heard as
            -- the new purchase's (the buy review's should-fix 2). Set before End, whose RefreshButtons shows the hold.
            late = current
            ended = "late"      -- (a row's run and the arrival round end on it: nothing more is offered this visit)
            End(GSL.Fmt("no answer in %d s; the pending purchase cleared", ANSWER_WAIT_MS / 1000), true,
                GSL.Fmt("No word from the trader in %d seconds. Check your inventory and mail before buying it again.", ANSWER_WAIT_MS / 1000))
            current.late = true
        end
    end), ANSWER_WAIT_MS)
end

---The confirmation's Buy. Held while the purchase before it may still be answered late (`late`, below): that answer would be
---heard as this one's.
---@param listing table
local function Run(listing)
    confirming = nil
    if attempt then
        return
    end
    if late then
        GSL.Log("buy: held, not asked: %s: the purchase before it may still be answered (%s)", ListingWords(listing), ListingWords(late.listing))
        Alert("Nothing was bought: the last purchase's answer has not come yet.")
        RefreshButtons()
        Settle()
        return
    end
    if not StillThere(listing) then
        NotAsked(listing)
        return
    end
    local current = { listing = listing, calls = {}, notes = {}, phase = "waiting" }
    attempt = current
    RefreshButtons()
    Send(current, 0)
end

-- ---------------------------------------------------------------- the button and the confirmation

---Whether the confirmation's Buy takes a press now (its `enabled`, asked by the game's strip at each press,
---zo_keybindstrip.lua:668-673): a box up by itself only once BY_ITSELF_HOLD_MS have passed since it was shown.
---@param dialog table|nil
---@return boolean
local function Armed(dialog)
    local at = dialog and dialog.data and dialog.data.armAt
    return at == nil or GetGameTimeMilliseconds() >= at
end

---The strip of the box up asked again once its Buy takes a press, so it shows lit (one function, no closure a box).
local RefreshArmed = GSL.Guard("BuyArmed", function()
    local find, refresh = rawget(_G, "ZO_Dialogs_FindDialog"), rawget(_G, "ZO_GenericGamepadDialog_RefreshKeybinds")
    local dialog = type(find) == "function" and find(Buy.CONFIRM) or nil
    if dialog and type(refresh) == "function" then
        refresh(dialog)
    end
end)

---The confirmation of a listing: a dialog, never a scene.
---@param listing table
---@param byItself boolean|nil put up by the add-on, not by a press of his (its Buy held a moment: BY_ITSELF_HOLD_MS)
function Confirm(listing, byItself)
    local guildId, guildName = listing.guildId, listing.guildName
    local lines = {
        GSL.Fmt("Item: %s", listing.name),
        GSL.Fmt("Stack: %s", QueryUtils.Number(listing.stack)),
        GSL.Fmt("Price: %s gold%s", QueryUtils.Number(listing.price), listing.stack > 1 and GSL.Fmt(" (%s each)", QueryUtils.Gold(listing.price / listing.stack)) or ""),
        GSL.Fmt("Seller: %s", tostring(listing.seller)),
        GSL.Fmt("Trader: %s", TraderWords(guildId, guildName)),
    }
    confirming = listing
    if not watch and GSL.Scan.IsPaused and GSL.Scan.IsPaused() then
        local screen = GSL.Table.GetScreen and GSL.Table.GetScreen() or nil
        local MS = GSL.MarketStore
        watch = { changed = 0, bought = 0, marks = MS and MS.Marks and MS.Marks() or 0, written = MS and MS.Written and MS.Written() or 0,
            quiet = GSL.diagnostics.counters.tableReadQuietly or 0, rows = screen and screen.result and screen.result.summary and screen.result.summary.token or nil }
    end
    ZO_Dialogs_ShowGamepadDialog(Buy.CONFIRM, { listing = listing, text = table.concat(lines, "\n"), armAt = byItself and (GetGameTimeMilliseconds() + BY_ITSELF_HOLD_MS) or nil })
    if byItself then
        zo_callLater(RefreshArmed, BY_ITSELF_HOLD_MS)
    end
    GSL.Log("buy confirmation: %s at %s (%s)%s", ListingWords(listing), TraderWords(guildId, guildName), tostring(guildId),
        byItself and GSL.Fmt(", up by itself: Buy takes a press after %d ms", BY_ITSELF_HOLD_MS) or "")
end

local Fetch

---The scan under way has ended for the listing pressed for (Scan.Pause): its confirmation, where the Market is still up
---over the same trader; the scan taken up again after, where it stopped for this.
---A listing with no id kept (Pressed): the trader is searched for it now, and the scan goes on from the whole store's
---search once its purchase is done with (Carry's WholeStore).
---@param paused boolean
local function OnPaused(paused)
    local listing = holding
    holding = nil
    carry = carry or paused == true
    if not listing then
        return
    end
    local Table = GSL.Table
    if listing.fetch then
        if GSL.Scan.TraderGuild() == listing.traderId and Table.IsOverTrader() and not Table.IsAside() then
            GSL.Log("buy: the scan %s for a listing with no id kept", paused and "paused between pages" or "ended")
            Fetch(listing)
        else
            GSL.Log("buy: the trader is not searched for %s: the Market or the trader was left while the scan stopped", HandoffUtils.ListingWords(listing.name, listing.stack, listing.each))
            RefreshButtons()
            Carry()
        end
        return
    end
    if GSL.Scan.TraderGuild() == listing.guildId and Table.IsOverTrader() and not Table.IsAside() and DialogReady() then
        GSL.Log("buy: the scan %s for %s", paused and "paused between pages" or "ended", ListingWords(listing))
        Confirm(listing)
    else
        GSL.Log("buy: no confirmation for %s: the Market or the trader was left while the scan stopped", ListingWords(listing))
        RefreshButtons()
        Carry()
    end
end

---A listing to confirm and buy, off the ids kept.
---@param key string
---@param name string|nil
---@param list table Kept's
---@param at integer
---@return table listing
local function ListingAt(key, name, list, at)
    local guildId, guildName = GSL.Scan.TraderGuild()
    return { key = key, name = tostring(name or ""), stack = list[at], price = list[at + 1], seller = list[at + 2], id = list[at + 3], expiry = list[at + 4],
        guildId = guildId, guildName = guildName }
end

---The trader's search has brought the page of a listing searched for (Fetch): its id is kept now, and its confirmation
---shows over the trader's results. Not on the page (bought or taken down since its scan, or more of the item than a
---page holds): said, and the Market is back.
---@param target table Fetch's
---@param shown table the handoff under way (HandoffActions: found, verdict)
local function OnFetched(target, shown)
    if fetched ~= target then
        return
    end
    local words = HandoffUtils.ListingWords(target.name, target.stack, target.each)
    if not shown.found then
        GSL.Log("buy: not on the page the trader showed: %s", tostring(shown.verdict or words))
        Alert("Nothing was bought: " .. tostring(shown.verdict or (words .. " is not on the trader's page.")))
        RefreshButtons()
        Settle()
        return
    end
    Capture()       -- (the page's ids: this hearing of the trader's search may come before Buy's own)
    local list, at = Kept(target.key, target.traderId, target.each, target.stack, target.seller)
    if not (list and DialogReady()) then
        GSL.Log("buy: %s is on the trader's page and no id of it could be kept (a listing of your own, or %d kept already)", words, Buy.MAX_KEPT)
        Alert("Nothing was bought: the listing could not be read off the trader's page.")
        RefreshButtons()
        Settle()
        return
    end
    GSL.Log("buy: the trader's page has %s: its id is kept", words)
    Confirm(ListingAt(target.key, target.name, list, at))
end

---The row's listing has no id kept, no page of this visit having shown it: the trader is searched for it as Search
---Trader searches (Handoff.Begin: a scan under the table stopped first, the table aside, the game's own search from the
---item), and what follows is OnFetched's. A search that ends before its page comes (refused, unanswered, the trader
---left) ends the purchase with its words.
---@param target table { key, name, each, stack, seller, traderId }
function Fetch(target)
    fetched = target
    -- A scan paused for a purchase waits to go on, for this press or for the purchase before it (its going on a moment
    -- away): this search leaves the item in the trader's filters, so the whole store is searched for again first (Carry).
    wholeDue = wholeDue or carry
    GSL.Count("buyFetches")
    GSL.Log("buy: no id is kept of %s: the trader is searched for it first", HandoffUtils.ListingWords(target.name, target.stack, target.each))
    local begun, why = GSL.Handoff.Begin(target, "table", function(outcome, _ended, said)
        if fetched == target then
            fetched = nil
            GSL.Log("buy: the search for the listing ended with no purchase: %s", tostring(outcome))
            if said then
                Alert("Nothing was bought: " .. said)
            end
            RefreshButtons()
            Carry()
        end
    end, function(shown) OnFetched(target, shown) end)
    if not begun then
        fetched = nil
        GSL.Log("buy: the trader is not searched: %s", tostring(why))
        Alert("Nothing was bought: the trader cannot be searched now.")
        Carry()
    end
    RefreshButtons()
end

---@param key string
---@return integer how many listings of the item the ids kept hold at the trader open
---@return integer|nil at the place of the cheapest for one among them
local function KeptOfItem(key)
    local list = here and here.byKey[key]
    if not list then
        return 0, nil
    end
    local best, bestEach = nil, nil
    for at = 1, #list, SLOTS do
        local each = list[at + 1] / list[at]
        if not bestEach or each < bestEach then
            best, bestEach = at, each
        end
    end
    return #list / SLOTS, best
end

---@param key string
---@param traderId integer the trader open
---@return integer how many listings of the item the scan kept of that trader lists (0: none kept). Asked once a press,
---on a row that counts more than one listing over all traders: one walk of that trader's scan, one closure.
local function ListedHere(key, traderId)
    local record = traderId and GSL.Scan.Record(traderId)
    if not record then
        return 0
    end
    local places, n = GSL.Scan.ItemPlaces(record, key), 0
    ScanUtils.EachListing(record, function(item)
        for index = 1, #places do
            if places[index] == item then
                n = n + 1
                return
            end
        end
    end)
    return n
end

---A purchase of a row's run done with (Settle): the next listing of its item at the trader open, its confirmation up at
---once, where the last was bought or found gone; else the run's end, said in one line and one alert (James, 2026-12-08:
---"If I decide not to, if I cancel out of it, the row should be updated to reflect how many are left there"; the row's
---count is the Market's own, read anew after each purchase, Book).
---@param word string|nil how the purchase ended (`ended`)
---@return boolean the next one's confirmation is up
function NextOfRow(word)
    local run = rowRun
    if word == "bought" then
        run.bought = run.bought + 1
    end
    local left, at = KeptOfItem(run.key)
    if (word == "bought" or word == "gone") and at and not late and DialogReady() and here and GSL.Scan.TraderGuild() == here.guildId then
        Confirm(ListingAt(run.key, run.name, here.byKey[run.key], at), true)
        return true
    end
    rowRun = nil
    local why = (word == "back" and "Back") or (word == "gold" and "not enough gold") or (word == "bought" and "none left") or (word == "late" and "no answer from the trader to the purchase") or "the purchase did not go through"
    GSL.Log("buy: %s: %d bought, %d left at this trader (%s)", run.name, run.bought, left, why)
    Alert(GSL.Fmt("%s: %d bought, %d left here.", run.name, run.bought, left))
    return false
end

---A listing of the buy list found on the trader's page as the trader opens (ShortlistActions): its confirmation, and
---`done` told once how it ended ("bought", "back", "gold", "gone", "late" (no answer), or nil).
---@param target table a listing of the buy list { key, name, trader, each, stack }
---@param done fun(word: string|nil)
---@return boolean shown
function Buy.Offer(target, done)
    if attempt or confirming or holding or fetched or late or not DialogReady() then
        return false
    end
    Capture()
    local list, at = Kept(target.key, target.trader, target.each, target.stack, nil)
    if not list then
        return false
    end
    onDone = done
    Confirm(ListingAt(target.key, target.name, list, at), true)
    return true
end

---The button pressed: the confirmation of the row's listing. With a scan turning the trader's pages, the scan stops
---first between two pages (Scan.Pause), and the confirmation shows once it has: a purchase never goes out among the
---scan's page requests. James, 2026-12-07: "While the scan was happening, I saw a deal that was incredibly good ...
---I immediately bought it and then just resumed".
---A row whose listing has no id kept: the trader is searched for it first, then its confirmation (Fetch); a scan under
---way pauses for that too, and goes on after (OnPaused, Carry). Through the first build of 0.49.0 the search went out
---with the scan running, which stopped the scan for good (Handoff.Begin's Scan.Stop): its gate review, required change 1.
---@param screen table
function Buy.Pressed(screen)
    if late or not Offered(screen) then
        return
    end
    local key, name, traderId, each, stack, seller = GSL.Handoff.ListingOf(screen)
    local list, at = Kept(key, traderId, each, stack, seller)
    -- A row of the Market stands for its item: where this trader's scan lists more than one listing of it, each of them
    -- here is offered in turn after a purchase (NextOfRow). Where fewer of its ids are kept than this trader lists, the
    -- trader is searched for the item first (Fetch), whose page leaves the id of every listing of it here. (The row's own
    -- count is of every trader's listings: read as this trader's, a row also listed elsewhere was searched for first with
    -- every id kept. Release gate S1.)
    local data = screen.kind == "trade" and screen:GetSelectedData() or nil
    -- A row of the Buy List tick is the one listing on the list (`single`, Shortlist.Rows): bought alone, no run
    -- (release gate S2: the item's other listings at the trader were offered after it).
    local listed = data and type(data.row) == "table" and not data.row.single and (tonumber(data.row.count) or 0) > 1 and ListedHere(key, traderId) or 0
    -- (Not with a scan under way or paused for a purchase: the scan's own going on after one purchase stays as it was.)
    local scanIdle = PagesFree() and not carry and not (GSL.Scan.IsPaused and GSL.Scan.IsPaused())
    rowRun = (listed > 1 and scanIdle) and { key = key, name = tostring(name or ""), bought = 0 } or nil
    if rowRun then
        GSL.Log("buy: %s: %d listed at this trader in its scan: each offered in turn", rowRun.name, listed)
    end
    if not list or (rowRun and (KeptOfItem(key)) < listed) then
        local target = { key = key, name = name, each = each, stack = stack, seller = seller, traderId = traderId, fetch = true }
        if GSL.Scan.IsScanning() then
            holding = target
            if GSL.Scan.Pause(function(paused) OnPaused(paused) end, "a purchase of " .. HandoffUtils.ListingWords(name, stack, each)) then
                GSL.Log("buy: %s pressed during a scan, no id of it kept: the scan stops after the page it is reading, then the trader is searched for it",
                    HandoffUtils.ListingWords(name, stack, each))
                RefreshButtons()
                return
            end
            holding = nil
        end
        Fetch(target)
        return
    end
    local listing = ListingAt(key, name, list, at)
    if GSL.Scan.IsScanning() then
        holding = listing
        if GSL.Scan.Pause(function(paused) OnPaused(paused) end, "a purchase of " .. ListingWords(listing)) then
            GSL.Log("buy: %s pressed during a scan: the scan stops after the page it is reading", ListingWords(listing))
            RefreshButtons()
            return
        end
        holding = nil
    end
    if PagesFree() then
        Confirm(listing)
    end
end

---What the button does on the row under the cursor: "buy" (its listing is at the trader open, Offered), "add" or
---"remove" (its listing is at another trader, or no trader is open: on or off the buy list, ShortlistActions), nil.
---@param screen table
---@return string|nil
local function ModeOf(screen)
    local ok, offered = pcall(Offered, screen)
    if ok and offered then
        return "buy"
    end
    local Shortlist = GSL.Shortlist
    local listed, on = false, nil
    if Shortlist and Shortlist.OnList then
        listed, on = pcall(Shortlist.OnList, screen)
    end
    if listed and on ~= nil then
        return on and "remove" or "add"
    end
    return nil
end

---The buttons the buy has on a row of the table (TableActions puts them among the rows').
---Made once a screen; asked at every move of the cursor, they make no table and no closure.
---@param screen table
---@return table[] descriptors
function Buy.RowButtons(screen)
    return {
        {
            -- The third face button held (James, 2026-12-07: "I think we might need to mess with some of the keybinds a
            -- little bit"): pressed it does nothing on a row (Search Trader through 0.49.0); X, hold Square and the
            -- shoulders keep what they do. A hold is hard to make by accident, and the dialog asks before any purchase.
            -- While the purchase before may still be answered late, Buy stays, says so, and is not enabled (Run).
            -- On a row whose listing is at another trader it puts the listing on the buy list or takes it off, with no
            -- dialog (James, 2026-12-08: "There doesn't really need to be a confirmation for toggling whether something
            -- is on your buy list").
            name = function()
                local mode = ModeOf(screen)
                if mode == "add" then
                    return "Add to Buy List"
                elseif mode == "remove" then
                    return "Remove from Buy List"
                end
                return late and "Buy: Awaiting Last Answer" or "Buy"
            end,
            keybind = Buy.KEYBIND,
            visible = function()
                return ModeOf(screen) ~= nil
            end,
            enabled = function() return late == nil or ModeOf(screen) ~= "buy" end,
            callback = GSL.Guard("BuyPressed", function()
                local mode = ModeOf(screen)
                if mode == "buy" then
                    Buy.Pressed(screen)
                elseif mode then
                    GSL.Shortlist.Toggle(screen)
                end
            end),
        },
    }
end

local function DialogText(dialog)
    return dialog and dialog.data and dialog.data.text or ""
end

---The confirmation closed with no purchase: its Cancel, or closed without a choice (the Menu/Start button closes every
---dialog, ingamescenemanager.lua:587-588, and the game then runs only its noChoiceCallback, zo_dialog.lua:1001; or only
---its removedFromQueueCallback where it was queued behind another dialog, 1033-1038). Either way nothing is asked of the
---game, Buy is back on the row and a scan paused for it goes on.
---@param data table|nil the dialog's data
---@param how string how it closed, for the log
local function Dismissed(data, how)
    confirming = nil
    ended = "back"
    local listing = data and data.listing
    GSL.Log("buy confirmation: %s, nothing asked of the game: %s", how, listing and ListingWords(listing) or "?")
    RefreshButtons()
    Settle()
end

---The confirmation dialog, the trader's events. Once, when the add-on is set up.
---@return boolean set up
function Buy.Initialize()
    local search = rawget(_G, "TRADING_HOUSE_SEARCH")
    if not (rawget(_G, "ZO_Dialogs_RegisterCustomDialog") and rawget(_G, "GAMEPAD_DIALOGS") and type(search) == "table" and type(search.RegisterCallback) == "function") then
        GSL.Log("buy: not set up: the game's dialogs or the trader's search are not there")
        return false
    end
    ZO_Dialogs_RegisterCustomDialog(Buy.CONFIRM, {
        canQueue = true,
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = "Buy This Listing?" },
        mainText = { text = DialogText },
        buttons = {
            { keybind = "DIALOG_PRIMARY", text = "Buy", enabled = Armed, callback = GSL.Guard("BuyRun", function(dialog)
                if Armed(dialog) then
                    Run(dialog.data.listing)
                else        -- (the strip holds such a press back; one that came through all the same buys nothing)
                    Dismissed(dialog.data, "Buy pressed before the box took a press")
                end
            end) },
            { keybind = "DIALOG_NEGATIVE", text = SI_DIALOG_CANCEL or SI_DIALOG_CLOSE, callback = GSL.Guard("BuyCancel", function(dialog) Dismissed(dialog and dialog.data, "cancelled") end) },
        },
        noChoiceCallback = GSL.Guard("BuyNoChoice", function(dialog) Dismissed(dialog and dialog.data, "closed without a choice") end),
        removedFromQueueCallback = GSL.Guard("BuyUnqueued", function(data) Dismissed(data, "dropped from the dialogs' queue") end),
    })
    search:RegisterCallback("OnSearchStateChanged", GSL.Guard("BuyPage", function(searchState, outcome)
        if searchState == TRADING_HOUSE_SEARCH_STATE_COMPLETE and outcome == TRADING_HOUSE_SEARCH_OUTCOME_HAS_RESULTS then
            Capture()
        end
    end))
    GSL.Scan.Listen(function(event, data) GSL.SafeCall("BuyScans", OnScans, event, data) end)
    local name = GSL.name .. "_Buy"
    EVENT_MANAGER:RegisterForEvent(name, EVENT_TRADING_HOUSE_RESPONSE_RECEIVED, GSL.Guard("BuyResponse", OnResponse))
    if rawget(_G, "EVENT_TRADING_HOUSE_ERROR") then
        EVENT_MANAGER:RegisterForEvent(name, EVENT_TRADING_HOUSE_ERROR, GSL.Guard("BuyError", OnTraderError))
    end
    if rawget(_G, "EVENT_TRADING_HOUSE_AWAITING_RESPONSE") then
        EVENT_MANAGER:RegisterForEvent(name, EVENT_TRADING_HOUSE_AWAITING_RESPONSE, GSL.Guard("BuyAwaiting", OnAwaiting))
    end
    EVENT_MANAGER:RegisterForEvent(name, EVENT_CLOSE_TRADING_HOUSE, GSL.Guard("BuyClose", function()
        late, here, holding, confirming, carry, fetched, wholeDue, saidWhy, saidCount, watch = nil, nil, nil, nil, false, nil, false, nil, 0, nil
        rowRun, onDone = nil, nil
        -- (An answer of success being booked is booked all the same: under the listing's own guild.)
        if attempt and attempt.phase ~= "booking" then
            End(attempt.phase == "waiting" and "the trader was left before it was sent" or "the trader was left before the game answered; the pending purchase cleared",
                attempt.phase ~= "waiting", nil)
        end
    end))
    return true
end

Buy.BY_ITSELF_HOLD_MS = BY_ITSELF_HOLD_MS
GSL.Buy = Buy

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("BuyActions")
end
