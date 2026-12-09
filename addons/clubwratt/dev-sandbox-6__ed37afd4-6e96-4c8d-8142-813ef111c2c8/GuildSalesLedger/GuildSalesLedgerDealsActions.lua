-- GuildSalesLedgerDealsActions.lua: a guild trader's search results (gamepad), read for listings
-- worth buying to sell on.
--
-- A deal is a listing that, bought and sold again at the average, leaves at least 5,000 gold
-- (GSL.Fixed.dealGoldK; Deals.Rule, below) after the listing fee and the trader's cut: against TSC Price Fetcher's
-- average and against the guilds' own, the lower of the two where both are there.
--
-- On the results list:
--   a deal's row is framed in gold, carries its margin after the name ("+7.9k") and has its
--     prices in gold;
--   the tooltip of the listing under the cursor says both margins, deal or not;
--   Next Deal moves the cursor through the page's deals, best first;
--   Find Deals turns the pages until one holds a deal, and stops there with the cursor on it
--     (Back stops it sooner: while a page is awaited the list's own buttons are away).
--
-- The game's own code does the searching: Find Deals calls TRADING_HOUSE_SEARCH:SearchNextPage(),
-- the call behind the right trigger, so the cooldown, the waiting and the results list are the
-- game's. Nothing is wrapped: two SecurePostHooks on the results list (after it has taken a page
-- of results in, and after it has set a row up), two buttons appended to its own keybind group,
-- and the search's own callbacks. The buttons are the stick clicks: the third face button on this
-- list is Trader Filter's where that add-on is installed.
--
-- Turning pages serves one reader at a time: Find Deals here, the trader scan in ScanActions
-- (Deals.TurnPages). The turning asks for one page at a time and sees to it that the page comes
-- or the turning ends with a reason: a page the trader refuses, does not answer, or the game
-- never sends is asked for again (MAX_TRIES in all), and each such time is a log line that says
-- what the game's search stood at.
-- A reader is a table:
--   lastPage    what reaching the last page is called, for the player
--   plain       true: the pages are not judged for deals while they are turned
--   OnPage(turning) -> an outcome that ends the turning, or nil to turn on; a second value of
--                      true: the results list has not taken the page in, look again
--   OnWaiting(turning)  optional: a page has been asked for and the list is empty
--   OnStopped()         optional: after an outcome of its own OnPage ended the turning
--   OnEnd(turning, outcome, quiet, complete)  every end; quiet: the player's own doing;
--                                             complete: the last page was reached
-- A turning may be given an order of its own (Deals.TurnPages' `order`: the trader scan's, newest
-- first): every page is asked for in it, and the player's own order is the search's again at the
-- turning's end, for his next page or Search. The trader's results stay on the page the turning
-- last read, whether it was stopped or reached the last page (gsl-ux; James, 2026-12-08 about 00:40:
-- "When we abort a scan from the market page and go back to the guild trader, we don't need to
-- restore the first page that it was at. You can just leave it at whatever the scan finished at."
-- and "When we abort the scan, just leave it on whatever the last page that it was scanning was.
-- It's fine."). Through 0.50.1 his page was asked for once more, in his order (GiveBack): a
-- request of its own after every scan, under the trader's cooldown.
local GSL = GuildSalesLedger
local Query = GSL.Query
local QueryUtils = GSL.QueryUtils
local DealsUtils = GSL.DealsUtils

local Deals = {}

local MAX_PAGES = 300           -- a search is never followed further than this in one go
local PAGE_SETTLE_MS = 50       -- after a page arrives: the results list has taken it in by then
local RESETTLE_MS = 250         -- where it has not: looked at again this much later,
local MAX_SETTLES = 8           -- this many times, before the page is asked for again
local ANSWER_WAIT_MS = 20000    -- a page asked for that has neither come nor been refused by then is asked for again
local RETRY_MS = 2000           -- after a refusal, before asking again: this much a try, on top of the game's cooldown
local ASK_AGAIN_MS = 100        -- the least wait before a page is asked for again
local MAX_TRIES = 4             -- times one page is asked for before the turning gives up
local WATCH_MS = 1000
local AVERAGES_LIMIT = 5000     -- links whose averages are kept while the trader is open
local KEEP_PROBE = 1000000
local FRAME_TEMPLATE = "ZO_GamepadWhiteOutlineHighlight"
local FRAME_INSET = 4

local state = "not set up yet"
local page = { deals = {}, bySlot = {}, listings = 0 }   -- of the results the list holds now
local onPage = {}               -- slot -> the listing the list held there, to tell which one a purchase took
-- The page as the list held it before it last took in a different one: { listings, atMs }. The
-- list hears of a purchase before any add-on does (it was made first) and has built itself anew
-- without the bought listing by the time the ledger hears the same word, so the bought listing
-- is found here and not in onPage. (0.11.0 to 0.16.0 looked in onPage alone, and on the console
-- no purchase was ever noticed: the user, 2026-12-05, "it's still showing that old deal".)
local pageBefore = nil
local SAME_WORD_MS = 500        -- the list's rebuilding and the ledger's hearing are one call; this is generous
-- While pages are being turned: { reader, pages, listings, fromPage (as the footer numbers it), startedMs,
--   wanted (the page asked for, the first being 0), askedMs (since when; nil once it is taken),
--   asks (requests made, late ones told apart by it), tries (of the page wanted), settles,
--   order (the turning's own: { field, ascending }; nil: the search's), theirs (the player's order
--   as the turning began, where it has an order of its own: { field, ascending }) }
local turning = nil
-- The player's order, kept aside while the trader's results show the page an ordered turning ended on, in the turning's
-- order (EndTurning): the search's again at his next search of his own, the next turning, or the trader left (Finish);
-- his next and previous page go on in the order on show. { theirs = { field, ascending }, order = the turning's,
-- held = the page it asked for last is still held back by the cooldown }
local finishing = nil
-- The ledger's own table is up inside the trader's scene (TableActions, while a scan runs or on
-- the item of a row): the trader's results list is out of sight and not active, and pages turn
-- on all the same. `returning`: the table was taken off and the trader's results are being made
-- active again; until they are, the turning does not ask for it either (it ends with the turning).
local away, returning = false, false
local cameAway = false          -- while away, the game went to make the trader's results active (a search's results came): Deals.ResultsCame

---@return boolean pages may turn though the results list is not up
local function Loose()
    return away or returning
end
local hooked = false
local averages, averagesCount = {}, 0
local keepShare = nil           -- what a seller keeps of a price at this trader
local buttons = nil
local buttonsQueued = false

local function Results()
    local results = rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS")
    return type(results) == "table" and results or nil
end

local function Search()
    local search = rawget(_G, "TRADING_HOUSE_SEARCH")
    return type(search) == "table" and search or nil
end

---The order the trader's results are in, set in the one place both readers of it look: the search, whose next and
---previous page are sent in it (sortField/sortOrder, tradinghouse_shared.lua:440-454, 537), and the results' column
---header, which shows it (gsl-ux2, 2026-12-08; James: "When backing out of a scan, on the page that it's on, the content
---seems right, but the table column headers where it should be sorted by time do not seem right."). The header is set
---from the search only once, as the list is made (SetupSort with GetSortOptions, tradinghouse_browseresults_gamepad.lua:43),
---and after that only by a header pressed (ZO_SortFilterList:OnSortHeaderClicked, zo_sortfilterlist.lua:211-215, its
---RefreshSort the search's ChangeSort, tradinghouse_browseresults_gamepad.lua:432-436), so an order the add-on sets on
---the search alone left it naming the order before. It is selected with its callbacks held back
---(ZO_SortHeaderGroup:SelectHeaderByKey, zo_sortheadergroup.lua:159-200), so no search is asked for by it.
---@param search table TRADING_HOUSE_SEARCH
---@param field integer a TRADING_HOUSE_SORT_* type
---@param ascending boolean ZO_SORT_ORDER_UP or ZO_SORT_ORDER_DOWN
local function SetOrder(search, field, ascending)
    search.sortField, search.sortOrder = field, ascending
    local results = Results()
    local group = results and results.sortHeaderGroup
    if type(group) == "table" and type(group.SelectHeaderByKey) == "function" then
        local SUPPRESS_CALLBACKS = true
        group:SelectHeaderByKey(field, SUPPRESS_CALLBACKS, nil, ascending)
        results.currentSortKey, results.currentSortOrder = field, ascending
    end
end

local function Alert(text)
    if rawget(_G, "ZO_Alert") and rawget(_G, "UI_ALERT_CATEGORY_ALERT") then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, text)
    end
end

-- What counts as a deal is fixed (the lean pass, 2026-12-07; the owner: "There are also tons of
-- settings that I don't even mess with. I think we have to stay with the happy path there, and the
-- stuff that I'm using should just be the default for now unless I ask for it to be configurable"):
-- the four figures are GSL.Fixed's, what his console used in every line of his log, and Deals at
-- traders is on. Through 0.37.3 they were the settings Deal from (saved 5 on his console; the
-- code's default had become 10, which a saved key never sees), Deals: sells at least, Fast seller
-- from and Fast deal from, read from the saved data here and clamped to their sliders' ranges, and
-- the switch Deals at traders stood before every marking, button and tooltip line.

---@return integer the margin in gold a deal starts at
local function Threshold()
    return GSL.Fixed.dealGoldK * 1000
end

Deals.Threshold = Threshold

---What counts as a deal: the margin a deal starts at, and for a fast seller (an item the guilds
---sold GSL.Fixed.fastSales times or more in the Days counted) the smaller one; and only on an item
---that sells at least as fast as GSL.Fixed.dealPace asks (DealsUtils.Tier).
---@return table { threshold, quick, fastSales, minTier }
function Deals.Rule()
    local fixed = GSL.Fixed
    return { threshold = Threshold(), quick = fixed.quickGoldK * 1000, fastSales = fixed.fastSales, minTier = fixed.dealPace }
end

local function KeepShare()
    if not keepShare then
        local ok, fee, cut = pcall(GetTradingHousePostPriceInfo, KEEP_PROBE)
        keepShare = DealsUtils.KeepShare(KEEP_PROBE, ok and fee or nil, ok and cut or nil)
    end
    return keepShare
end

---@param itemLink string
---@param quality integer|nil the quality the result is shown in (its displayQuality, as a scan keeps it): TSC's average is read by it off the ledger's copy where TSC is off, with no question to the game
---@return table { tsc, guild, guildSales }
local function AveragesFor(itemLink, quality)
    local known = averages[itemLink]
    if known then
        return known
    end
    if averagesCount >= AVERAGES_LIMIT then
        averages, averagesCount = {}, 0
    end
    local guild, guildSales, second = Query.GuildAverage(itemLink)
    -- (Its key is kept for what listings of it at other traders probably sold for, 0.31.0: that
    -- is asked each time, since a scan's end changes it and these are kept through scans.)
    known = { tsc = GSL.Tooltip.TscPrice(itemLink, quality), guild = guild, guildSales = guildSales, second = second, key = (GSL.StoreUtils.KeyOfLink(itemLink)) or false }
    averages[itemLink] = known
    averagesCount = averagesCount + 1
    return known
end

---A search result's averages, read by the quality it is shown in.
---@param itemData table a search result as the game's list holds it
---@return table AveragesFor's
local function AveragesOf(itemData)
    return AveragesFor(itemData.itemLink, tonumber(itemData.displayQuality))
end

---@param itemData table a search result as the game's list holds it
---@return integer|nil margin, integer|nil marginTsc, integer|nil marginGuild, integer|nil guildSales, integer|nil tier how fast it sells (DealsUtils.Tier), integer|nil marginListed the margin, where it is by the Market's figure and less than by the item's own averages, string|nil whose that figure is ("listed", "gear": Finder.GoesFor)
local function Judge(itemData)
    if itemData.isGuildSpecificItem or type(itemData.itemLink) ~= "string" or itemData.itemLink == "" then
        return nil
    end
    local price, stack = tonumber(itemData.purchasePrice), tonumber(itemData.stackCount)
    if not price or not stack or price <= 0 or stack <= 0 then
        return nil
    end
    local currency = rawget(_G, "CURT_MONEY")
    if itemData.currencyType ~= nil and currency ~= nil and itemData.currencyType ~= currency then
        return nil
    end
    local known = AveragesOf(itemData)
    local went = known.key and GSL.Gone and GSL.Gone.Figure(known.key) or nil
    local Finder = GSL.Finder
    if Finder and known.text == nil then
        known.text = Finder.TextOfRow(itemData) or false
    end
    -- (TSC's figure set aside, sales-first part 2: it takes no part in a trader's results' judging either,
    -- as in the index's (Finder.TscAsideOf: the index's mark of the item, else of any kind by its key). The
    -- merge of 0.35.0 into sales-first, point A: until then a listing whose Market price was made by few
    -- listings was judged here against TSC's figure the Market had set aside.)
    local tsc = known.tsc
    if tsc and Finder and Finder.TscAsideOf and known.text and Finder.TscAsideOf(known.text) then
        tsc = nil
    elseif tsc and not Finder and known.key and GSL.FinderUtils and GSL.FinderUtils.TscPart(known.key, tsc, nil) then
        -- (With no Market's code: of any kind by the key alone, by the same rule. Live-price part 2.)
        tsc = nil
    end
    local margin, marginTsc, marginGuild, marginWent = DealsUtils.Judge(price, stack, tsc, known.guild, known.guildSales, KeepShare(), went)
    -- Where the Market has read the scans: what the item's listings everywhere say it goes for,
    -- where that is less than its averages (the user, 2026-12-05: "I think the deals are
    -- compared against the TSE average, even though we have tons of data about live listings
    -- where the price is much cheaper ... I accidentally bought something").
    -- (2026-12-06, part C: the Market's price wherever it has one, above the averages as well as
    -- below them, and where the item has no average but five or more listings priced it: one price
    -- on every surface; the user, 2026-12-06: "Everywhere throughout our add-on should definitely be
    -- using the same prices". A price made by "few" is not handed over, so it marks nothing. Through
    -- part B the Market's figure was taken only where it left less than the item's averages did.)
    local marginListed, whose = nil, nil
    if Finder then
        local goes, why
        if known.text then
            goes, why = Finder.GoesFor(known.text)
        end
        if goes then
            local byMarket = DealsUtils.Margin(price, stack, goes, KeepShare())
            margin, marginListed, whose = byMarket, byMarket, why
        end
    end
    -- How fast it sells as the Market has it: listings a rescan found gone count as sales beside the
    -- guilds' (review R1 of 0.33.0, blocker 1; the owner, 2026-12-06 19:40, on 0.32.0: "It looked
    -- like a good deal, so I went back to the trader to find the item. The item did not have the
    -- gold outline or the profit-in-percent information on it."). Until then the guilds' sales
    -- alone: an item the Market showed in gold under Deals had no mark here.
    -- (A pace is counts from the storage rework on: the faster of the two by its rank, DealsUtils.FasterPace.)
    local second = DealsUtils.FasterPace(Finder and known.text and Finder.PaceOf(known.text) or nil, known.second)
    return margin, marginTsc, marginGuild, known.guildSales, DealsUtils.Tier(second), marginListed, whose, marginWent
end
-- The same judging, for an item's account in the log (gsl-explain, part B): its verdict is this
-- function's, never a copy of it.
Deals.JudgeListing = Judge

local function RefreshButtons()
    buttonsQueued = false
    local results = Results()
    if results and type(results.keybindStripDescriptor) == "table" then
        KEYBIND_STRIP:UpdateKeybindButtonGroup(results.keybindStripDescriptor)
    end
end

---The buttons say what the page holds; they are looked at again once the list has settled.
local function QueueButtons()
    if not buttonsQueued then
        buttonsQueued = true
        zo_callLater(GSL.Guard("DealsButtons", RefreshButtons), PAGE_SETTLE_MS)
    end
end

---@param a table|nil a listing as the results list holds it
---@param b table|nil
---@return boolean the two are one listing
local function SameListing(a, b)
    return a ~= nil and b ~= nil and a.itemLink == b.itemLink and a.purchasePrice == b.purchasePrice and a.stackCount == b.stackCount and a.sellerName == b.sellerName
end

---After the results list's FilterScrollList: it has just taken the results in, rows not yet set up.
---@param again boolean|nil the page the list holds judged once more (Deals.JudgeAgain): taken in and noted already
local function OnFiltered(results, again)
    if results ~= Results() then
        return
    end
    local deals, bySlot, listings = {}, {}, 0
    local judged = not (turning and turning.reader.plain)
    -- Nothing is bought while pages are turned: the page it ends on is taken in then.
    if not turning and not again and type(results.searchResultItemDataList) == "table" then
        local taken, differs = {}, false
        for slot, itemData in pairs(results.searchResultItemDataList) do
            if not itemData.isGuildSpecificItem then
                taken[slot] = itemData
                if not SameListing(onPage[slot], itemData) then
                    differs = true
                end
            end
        end
        for slot in pairs(onPage) do
            if not taken[slot] then
                differs = true
            end
        end
        -- Built anew twice with nothing changed (the last listing bought: the list does), the
        -- page before stays the one that held more.
        if differs then
            pageBefore = { listings = onPage, atMs = GetGameTimeMilliseconds() }
        end
        onPage = taken
    end
    -- What the page says each item is listed for, for a listing's start price (a scan keeps its own pages).
    -- (Cheapest listing first, a switch through 0.37.3, is fixed on: the lean pass, 2026-12-07.)
    if judged and not again and type(results.searchResultItemDataList) == "table" then
        GSL.Market.NotePage(results.searchResultItemDataList, GetDisplayName())
    end
    if judged and type(results.searchResultItemDataList) == "table" then
        local rule = Deals.Rule()
        local me = GetDisplayName()
        for slot, itemData in pairs(results.searchResultItemDataList) do
            listings = listings + 1
            if itemData.sellerName ~= me then
                local margin, marginTsc, marginGuild, guildSales, tier = Judge(itemData)
                if DealsUtils.IsDeal(margin, guildSales, tier, rule) then
                    local deal = { data = itemData, slot = slot, margin = margin, marginTsc = marginTsc, marginGuild = marginGuild, fast = DealsUtils.Fast(guildSales, rule), tier = tier }
                    deals[#deals + 1] = deal
                    bySlot[slot] = deal
                end
            end
        end
        DealsUtils.Sort(deals)
    end
    page = { deals = deals, bySlot = bySlot, listings = listings }
    if #deals > 0 and not again then
        GSL.Count("dealsSeen", #deals)
    end
    QueueButtons()
end

---The Market's index has just become right (built, or put right after a scan or a listing found):
---the page of the trader's results taken in since the trader was opened is judged again by it, and
---its rows in sight are drawn again (ZO_SortFilterList:RefreshVisible runs SetupResultItemRow on
---each, and OnRow frames a deal). While the index is put right, or with none held, the results
---have no figure of the Market's and judge by the averages; a page judged then kept that verdict
---until a new page came, so an item the Market showed in gold had no mark there (review R1 of
---0.33.0, blocker 2; the owner, 2026-12-06 19:40, on 0.32.0: "It looked like a good deal, so I went
---back to the trader to find the item. The item did not have the gold outline or the
---profit-in-percent information on it."). Not while pages are turned: the turning judges its own.
function Deals.JudgeAgain()
    local results = Results()
    if turning or not results or next(onPage) == nil then
        return
    end
    OnFiltered(results, true)
    if type(results.RefreshVisible) == "function" then
        results:RefreshVisible()
    end
end

---The frame a deal's row is drawn in: the game's own outline (the one its cursor draws in white)
---in the deal colour, a little inside the row so the cursor's shows around it. Made the first
---time a row control holds a deal; the list reuses its row controls.
---@param control table a row of the results list
---@return table|nil
local function Frame(control)
    local frame = control.gslDealFrame
    if frame == nil then
        frame = false
        local ok, created = pcall(CreateControlFromVirtual, "$(parent)GslDeal", control, FRAME_TEMPLATE)
        if ok and created then
            created:ClearAnchors()
            created:SetAnchor(TOPLEFT, control, TOPLEFT, FRAME_INSET, FRAME_INSET)
            created:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, -FRAME_INSET, -FRAME_INSET)
            if type(created.SetEdgeColor) == "function" then
                created:SetEdgeColor(DealsUtils.DEAL_COLOR[1], DealsUtils.DEAL_COLOR[2], DealsUtils.DEAL_COLOR[3], 1)
            end
            frame = created
        else
            GSL.Log("deals: no frame on a row: %s", tostring(created))
        end
        control.gslDealFrame = frame
    end
    return frame or nil
end

---@param label table|nil a price label of a row
local function ColorPrice(label)
    if label and type(label.SetColor) == "function" then
        label:SetColor(DealsUtils.DEAL_COLOR[1], DealsUtils.DEAL_COLOR[2], DealsUtils.DEAL_COLOR[3], 1)
    end
end

---After the results list's SetupResultItemRow(control, itemData): a deal's row is framed, its
---name carries its margin and its prices are in the deal colour. The game has just written the
---row afresh, so a row that is no deal only has the frame of the deal before it taken off.
local function OnRow(_results, control, itemData)
    if not control then
        return
    end
    local deal = itemData and page.bySlot[itemData.slotIndex]
    if deal and deal.data ~= itemData then
        deal = nil
    end
    -- The listing a handoff from the Market looked for and found (HandoffActions, 2026-12-06) is
    -- framed as a deal is, deal or not: the frame alone, the row's words as the game wrote them.
    local found = deal == nil and itemData ~= nil and GSL.Handoff ~= nil and GSL.Handoff.IsFound(itemData) == true
    local frame = (deal or found) and Frame(control) or control.gslDealFrame
    if frame then
        frame:SetHidden(deal == nil and not found)
    end
    if not deal then
        return
    end
    if control.nameLabel then
        control.nameLabel:SetText(ZO_TradingHouse_GetItemDataFormattedName(itemData) .. "  " .. DealsUtils.Mark(deal.margin, tonumber(itemData.purchasePrice)))
    end
    -- Also where the game wrote the price red for gold the character does not carry: the
    -- player's gold is in the bank, and a deal is a deal.
    ColorPrice(control.unitPriceLabel)
    ColorPrice(control.priceLabel)
end

---The lines for an item's tooltip while that item is the listing under the cursor.
---@param itemLink string
---@return string[]|nil
function Deals.TooltipLines(itemLink)
    local results = Results()
    if not results then
        return nil
    end
    local selected = results.previewItemData or (results.GetSelectedData and results:GetSelectedData())
    if type(selected) ~= "table" or selected.itemLink ~= itemLink then
        return nil
    end
    if selected.sellerName == GetDisplayName() then
        return nil      -- the player's own listing: nothing to buy and sell on
    end
    -- The deals' gold from what makes it a deal on its row: the one verdict (DealsUtils.IsDeal: a fast seller's
    -- smaller floor where it is one, and how fast it sells), so the tooltip is gold exactly where the row has the
    -- mark (flowmkt's review, 2026-12-07; through 0.39.0 green by the floor alone).
    local margin, marginTsc, marginGuild, guildSales, tier, marginListed, whose, marginWent = Judge(selected)
    local rule = Deals.Rule()
    return DealsUtils.Lines(marginTsc, marginGuild, DealsUtils.Floor(guildSales, rule), marginListed, whose, marginWent, DealsUtils.IsDeal(margin, guildSales, tier, rule))
end

---@return table|nil the listing the cursor is on at the trader's search results, as the game's list holds it
function Deals.SelectedListing()
    local results = Results()
    if not (results and results.control and not results.control:IsHidden()) then
        return nil
    end
    local selected = results.previewItemData or (results.GetSelectedData and results:GetSelectedData())
    if type(selected) ~= "table" or type(selected.itemLink) ~= "string" or selected.itemLink == "" or selected.isGuildSpecificItem then
        return nil
    end
    return selected
end

---@param results table
---@param deal table
local function Select(results, deal)
    local ANIMATE_INSTANTLY = true
    ZO_ScrollList_SelectDataAndScrollIntoView(results.list, deal.data, nil, ANIMATE_INSTANTLY)
end

---Next Deal: the deal after the one the cursor is on, the best where it is on none.
local function NextDeal()
    local results = Results()
    if not results or #page.deals == 0 then
        return
    end
    local selected = results:GetSelectedData()
    local current = nil
    for position, deal in ipairs(page.deals) do
        if deal.data == selected then
            current = position
            break
        end
    end
    Select(results, page.deals[DealsUtils.NextPosition(#page.deals, current)])
end

---@return boolean the results list is up and holds a finished search
local function ResultsUp()
    local results, search = Results(), Search()
    return results ~= nil and search ~= nil and results.control ~= nil and not results.control:IsHidden() and results:IsActive() == true
end

local WATCH_NAME = GSL.name .. "_DealsWatch"

---What the game's search stands at, for the log line of a page that did not come.
---@return string
local function SearchText()
    local search = Search()
    if not search then
        return "no search"
    end
    local remaining = rawget(_G, "GetTradingHouseCooldownRemaining")
    local ok, leftMs = pcall(remaining or error)
    local atTrader = type(search.IsAtTradingHouse) == "function" and search:IsAtTradingHouse()
    return GSL.Fmt("search state %s, outcome %s, page %s, more pages %s, awaiting response %s%s, request held back %s, cooldown flag %s with %s ms left, at a trader %s, results up %s",
        tostring(search.searchState), tostring(search.searchOutcome), tostring(search.page), tostring(search.hasMorePages), tostring(search.awaitingResponseType),
        search.awaitingResponseTimedOut and " (timed out)" or "", tostring(search.waitingToSearch == true), tostring(search.hasSearchCooldown), ok and tostring(leftMs) or "?",
        tostring(atTrader), tostring(ResultsUp()))
end

---The player's order is the search's again (EndTurning kept it aside); where `dropped`, a page held back at the
---turning's end will not come as it was asked (the search given up, another asked for), and its page number and "same
---filters" go with it, so the search sent is his own.
---@param dropped boolean
local function Finish(dropped)
    local search = Search()
    if finishing and search then
        SetOrder(search, finishing.theirs.field, finishing.theirs.ascending)
        if dropped then
            search.targetPage = nil
            search.useLastExecutedSearchFilters = false
        end
    end
    finishing = nil
end

---@param outcome string what ended it, for the player
---@param quiet boolean|nil the player's own doing
---@param complete boolean|nil the last page was reached
local function EndTurning(outcome, quiet, complete)
    local ended = turning
    turning = nil
    if not ended then
        return
    end
    -- The turning that was on its way back to the trader's results is over: nothing is. (From
    -- 0.32.0 Back out of the table stops the scan in the call that took the table off, before a
    -- page could turn; left standing, this let the next turning at the trader's own screen run
    -- on with its results left by Back.)
    returning = false
    EVENT_MANAGER:UnregisterForUpdate(WATCH_NAME)
    -- A page asked for and not yet sent (the cooldown held it back: the game's search sends it by itself once the
    -- cooldown is over, ZO_TradingHouseSearch:DoSearchWhenReady, tradinghouse_shared.lua:466-479) goes out as it was
    -- asked, its page in the turning's order with the same filters, so the trader's results end on the page the turning
    -- was reading (gsl-ux, 2026-12-08; James: "When we abort the scan, just leave it on whatever the last page that it
    -- was scanning was. It's fine."). Asking for a page clears the list it shows at once (DoSearch's ResetPageData,
    -- :490-491, and the results' RefreshData on the WAITING state, tradinghouse_browseresults_gamepad.lua:199-219), so
    -- a page held back is the only page there is to leave the list on. While that page is up, the search keeps the
    -- turning's order, so his next and previous page (SearchNextPage/SearchPreviousPage: the page beside it, sent in the
    -- search's sortField/sortOrder, tradinghouse_shared.lua:440-454, 537) go on in the order on show, and the results'
    -- sort header (the search's own, GetSortOptions :436-438) names it; his order is kept aside and is the search's again
    -- at his next search of his own (OnSearchRequested, below), the next turning, or the trader left (Finish). (Through
    -- 0.50.1 the page held back was turned into his search's first page: its page number and "same filters" cleared
    -- here, the order his at once.)
    local search = Search()
    local theirs = ended.theirs
    local held = search and search.targetPage ~= nil and search.waitingToSearch
    if search and search.targetPage ~= nil and not held then
        -- (Held back no more: the game gave it up, CancelPendingSearch. Its page number and "same filters" go, or the
        -- player's next search would pick them up.)
        search.targetPage = nil
        search.useLastExecutedSearchFilters = false
    end
    if search and theirs then
        local state = search:GetSearchState()
        if held or state == TRADING_HOUSE_SEARCH_STATE_COMPLETE or state == TRADING_HOUSE_SEARCH_STATE_WAITING then
            finishing = { theirs = theirs, order = ended.order, held = held }
        else
            -- (No page of the turning's on show nor to come: his order at once.)
            SetOrder(search, theirs.field, theirs.ascending)
        end
    end
    GSL.SafeCall("TurningEnd", ended.reader.OnEnd, ended, outcome, quiet == true, complete == true)
    if ended.reader.plain and ResultsUp() then
        -- The page the turning ended on was not judged: its deals are counted now.
        GSL.SafeCall("TurningJudge", OnFiltered, Results())
        -- And its rows, set up unjudged while pages turned, drawn again with their marks: until
        -- 2026-12-06 the page Back stopped a scan on showed no frame until the cursor moved (review
        -- R1 of 0.33.0, finding 3; ZO_SortFilterList:RefreshVisible runs SetupResultItemRow, so OnRow).
        local results = Results()
        if results and type(results.RefreshVisible) == "function" then
            GSL.SafeCall("TurningRedraw", results.RefreshVisible, results)
        end
    end
    QueueButtons()
end

---Ask the game's search for a page: its own lines for another page (SearchNextPage,
---SearchPreviousPage), with the page named, so a page that did not come can be asked for again.
---@param pageIndex integer the first page is 0
local ownRequest = false     -- Ask's own page request under way (Deals.OwnRequest)
local function Ask(pageIndex)
    local search = Search()
    turning.wanted = pageIndex
    turning.asks = turning.asks + 1
    turning.askedMs = GetGameTimeMilliseconds()
    turning.settles = 0
    search.targetPage = pageIndex
    search.useLastExecutedSearchFilters = true
    if turning.order then
        SetOrder(search, turning.order.field, turning.order.ascending)
    end
    -- (Said while it is asked: a search requested meanwhile is the reader's own page, not one made under it. ScanActions
    -- counts the others into its search's token: Deals.OwnRequest.)
    ownRequest = true
    local ok, err = pcall(search.DoSearch, search)
    ownRequest = false
    if not ok then
        error(err, 0)
    end
end

---@return boolean the search being requested now is the page reader's own (Ask), not the player's or another's
function Deals.OwnRequest()
    return ownRequest
end

---The page wanted did not come as it should: ask for it again, or give up after MAX_TRIES.
---@param reason string what happened, to follow "page N"
---@param waitMs integer|nil how long to leave the trader alone first
local function Again(reason, waitMs)
    local current = turning
    if not current then
        return
    end
    current.tries = current.tries + 1
    local wanted = current.wanted
    GSL.Log("pages: page %d %s (try %d of %d, %d page(s) in); %s", wanted + 1, reason, current.tries, MAX_TRIES, current.pages, SearchText())
    if current.tries >= MAX_TRIES then
        EndTurning(GSL.Fmt("stopped: page %d %s, asked for %d times", wanted + 1, reason, MAX_TRIES))
        -- A request the game still holds back would go out later, and holds the trader's screen
        -- locked until it does: the game's own giving up of it (Back does the same).
        local search = Search()
        if search and search.waitingToSearch then
            GSL.SafeCall("TurningCancel", search.CancelPendingSearch, search)
        end
        return
    end
    -- The watch counts from here: the wait and the answer both fall inside it. Whether the
    -- results are still up is not asked: leaving them ends the turning by itself (OnDeactivated).
    current.askedMs = GetGameTimeMilliseconds()
    current.asks = current.asks + 1
    local asks = current.asks
    local function AskAgain()
        if turning == current and current.asks == asks then
            Ask(wanted)
        end
    end
    -- Never at once: this runs inside the search's own callbacks, whose other listeners (the
    -- trader screen unlocking its input) are still to come.
    zo_callLater(GSL.Guard("DealsAskAgain", AskAgain), math.max(waitMs or 0, ASK_AGAIN_MS))
end

local function TurnPage()
    if not turning then
        return
    end
    local search = Search()
    if returning and ResultsUp() then
        returning = false       -- the trader's screen has its results again: as before the table
    end
    -- The reader may name the next page itself (ScanActions' NextPage: a page read again after a purchase off a page
    -- already read, gate S4): a page index, false where the last page has been read, nil for the one after the page in hand.
    local named = nil
    if turning.reader.NextPage then
        named = turning.reader.NextPage(search:GetPage())
    end
    if not ResultsUp() and not Loose() then
        EndTurning("stopped: the results were left")
    elseif named == false or (named == nil and not search:HasNextPage()) then
        local QUIET, COMPLETE = false, true
        EndTurning(turning.reader.lastPage, QUIET, COMPLETE)
    elseif turning.pages >= MAX_PAGES then
        EndTurning(GSL.Fmt("stopped after %d pages", MAX_PAGES))
    else
        Ask(named or search:GetPage() + 1)
    end
end

---A page has arrived and the list has taken it in: the reader takes it and ends the turning, or it turns on.
local function AfterPage()
    if not turning then
        return
    end
    local search = Search()
    if not search or search:GetSearchState() ~= TRADING_HOUSE_SEARCH_STATE_COMPLETE then
        return      -- a request is under way: its page comes here again, or the watch sees that it does not
    end
    if search:GetPage() ~= turning.wanted then
        -- The answer to an earlier request (one given up as unanswered, say).
        Again(GSL.Fmt("was due and page %d came", search:GetPage() + 1))
        return
    end
    if (tonumber(search:GetNumItemsOnPage()) or 0) == 0 then
        -- An empty page in hand or come late (TurnPages' page in hand, the watch): an answer with no listing, as
        -- OnSearchState ends on one; never a page taken (the re-check's F1).
        turning.answer = TRADING_HOUSE_SEARCH_OUTCOME_NO_RESULTS
        local QUIET, COMPLETE = false, true
        EndTurning(turning.reader.lastPage, QUIET, COMPLETE)
        return
    end
    local reader = turning.reader
    local outcome, notYet = reader.OnPage(turning)
    if notYet then
        turning.settles = turning.settles + 1
        if turning.settles <= MAX_SETTLES then
            zo_callLater(GSL.Guard("DealsAfterPage", AfterPage), RESETTLE_MS)
        else
            -- Asked for again, the page comes with a change of state, which rebuilds the list.
            Again("was not taken in by the results list")
        end
        return
    end
    turning.pages = turning.pages + 1
    turning.listings = turning.listings + page.listings
    turning.tries, turning.settles, turning.askedMs = 0, 0, nil
    if outcome then
        EndTurning(outcome)
        if reader.OnStopped then
            reader.OnStopped()
        end
        return
    end
    TurnPage()
end

---Every second while pages are turned: a page asked for ANSWER_WAIT_MS ago that has neither come
---nor been refused. The game has no word for that case and the turning would wait for ever.
local function Watch()
    local current = turning
    if not current then
        EVENT_MANAGER:UnregisterForUpdate(WATCH_NAME)
        return
    end
    if not current.askedMs or GetGameTimeMilliseconds() - current.askedMs < ANSWER_WAIT_MS then
        return
    end
    local search = Search()
    if not search then
        EndTurning("stopped: the trader's search is gone")
        return
    end
    if search:GetSearchState() == TRADING_HOUSE_SEARCH_STATE_COMPLETE and search:GetPage() == current.wanted then
        -- The page is there and was not taken (its look fell on a moment another request was under way).
        GSL.Log("pages: page %d is there and was not taken: taken now; %s", current.wanted + 1, SearchText())
        current.askedMs = GetGameTimeMilliseconds()
        AfterPage()
        return
    end
    -- What holds a request back in the game's search, put right where it stands for no reason.
    local remaining = rawget(_G, "GetTradingHouseCooldownRemaining")
    local ok, leftMs = pcall(remaining or error)
    if search.hasSearchCooldown and ok and leftMs == 0 then
        search.hasSearchCooldown = false
    end
    if search.awaitingResponseType ~= nil and not search.awaitingResponseTimedOut then
        search.awaitingResponseTimedOut = true
    end
    Again(GSL.Fmt("did not come in %d s", ANSWER_WAIT_MS / 1000))
end

---A purchase went through: the listings of the page the game no longer has are the ones bought
---(one, as the game buys). The game is asked slot by slot, since the results list rebuilds
---itself on the same word and may or may not have done so yet.
local function OnPurchased()
    local info = rawget(_G, "GetTradingHouseSearchResultItemInfo")
    if type(info) ~= "function" or not (GSL.Scan and GSL.Scan.Bought) then
        return
    end
    local function Gone(slot)
        local _icon, name, _quality, stack = info(slot)
        return name == nil or name == "" or (tonumber(stack) or 0) <= 0
    end
    local bought, seen = {}, {}
    -- The list has not built itself anew yet: the listing is still in the page.
    for slot, itemData in pairs(onPage) do
        if Gone(slot) then
            onPage[slot] = nil
            bought[#bought + 1], seen[slot] = itemData, true
        end
    end
    -- It has (the game's order): the listing is in the page as it was before, and the page now
    -- is that one less it. The same page, so no other search's: every listing still there is
    -- the one it was.
    local before = pageBefore
    local held, heldBefore = 0, 0
    for _ in pairs(onPage) do
        held = held + 1
    end
    if before then
        local same = GetGameTimeMilliseconds() - before.atMs <= SAME_WORD_MS
        for slot, itemData in pairs(onPage) do
            if not SameListing(before.listings[slot], itemData) then
                same = false
            end
        end
        for slot, itemData in pairs(before.listings) do
            heldBefore = heldBefore + 1
            if same and not seen[slot] and onPage[slot] == nil and Gone(slot) then
                bought[#bought + 1], seen[slot] = itemData, true
            end
        end
        if same then
            pageBefore = nil
        end
    end
    for _, itemData in ipairs(bought) do
        GSL.Scan.Bought(itemData)
        if GSL.Market and GSL.Market.Bought then
            GSL.Market.Bought(itemData)
        end
    end
    if #bought == 0 then
        -- For the log: a purchase the ledger could not put a listing to.
        GSL.Log("bought: a purchase went through and no listing of the page is missing (the page holds %d, the one before it %s)", held, before and tostring(heldBefore) or "none")
    end
end

---The search's own "OnResponseReceived": a purchase that went through; and a request the trader
---refused, which leaves the search waiting with nothing to come (the game says why in an alert
---and does no more).
local function OnResponse(responseType, result)
    if responseType == TRADING_HOUSE_RESULT_PURCHASE_PENDING and result == TRADING_HOUSE_RESULT_SUCCESS then
        OnPurchased()
        return
    end
    if not turning or responseType ~= TRADING_HOUSE_RESULT_SEARCH_PENDING or result == TRADING_HOUSE_RESULT_SUCCESS then
        return
    end
    local ok, text = pcall(GetString, "SI_TRADINGHOUSERESULT", result)
    Again(GSL.Fmt("was refused (result %s%s)", tostring(result), ok and text and text ~= "" and (": " .. tostring(text)) or ""), RETRY_MS * (turning.tries + 1))
end

---EVENT_TRADING_HOUSE_ERROR while pages are turned: for the log; the watch or the refusal acts.
local function OnTraderError(_eventCode, errorCode)
    if turning then
        local ok, text = pcall(GetString, "SI_TRADINGHOUSERESULT", errorCode)
        GSL.Log("pages: the trader reports error %s%s with page %s asked for; %s", tostring(errorCode), ok and text and text ~= "" and (" (" .. tostring(text) .. ")") or "",
            tostring(turning.wanted and turning.wanted + 1), SearchText())
    end
end

---The search's own "OnSearchStateChanged".
local function OnSearchState(searchState, searchOutcome)
    if finishing and searchState == TRADING_HOUSE_SEARCH_STATE_NONE then
        Finish(true)        -- (the search given up: the page held back, if any, will not come, and none is on show)
    elseif finishing and searchState ~= TRADING_HOUSE_SEARCH_STATE_WAITING then
        finishing.held = false
    end
    if not turning then
        return
    end
    if searchState == TRADING_HOUSE_SEARCH_STATE_NONE then
        local QUIET = true
        EndTurning("stopped: the search was given up", QUIET)
    elseif searchState == TRADING_HOUSE_SEARCH_STATE_WAITING then
        if turning.reader.OnWaiting then
            turning.reader.OnWaiting(turning)
        end
    elseif searchState == TRADING_HOUSE_SEARCH_STATE_COMPLETE then
        if searchOutcome == TRADING_HOUSE_SEARCH_OUTCOME_HAS_RESULTS then
            zo_callLater(GSL.Guard("DealsAfterPage", AfterPage), PAGE_SETTLE_MS)
        else
            -- An answer with no page in it (no results; a purchase emptied the page in hand): never a page taken. The reader's
            -- rule judges the end by the last page it took and this answer (ScanActions' Unproven, the re-check's F1).
            turning.answer = searchOutcome
            local QUIET, COMPLETE = false, true
            EndTurning(turning.reader.lastPage, QUIET, COMPLETE)
        end
    end
end

---After the results list's Deactivate: the player backed out of the results or began another
---search (turning a page deactivates nothing).
local function OnDeactivated(results)
    -- Hidden under the ledger's table the list is deactivated by the game: that is no leaving.
    if turning and results == Results() and not Loose() then
        local QUIET = true      -- the player's own doing
        EndTurning("stopped: the results were left", QUIET)
    end
    -- A handoff from the Market whose results are up (HandoffActions): Back from them returns to the Market.
    if results == Results() and GSL.Handoff ~= nil then
        GSL.SafeCall("HandoffResultsLeft", GSL.Handoff.OnResultsDeactivated)
    end
end

---The ledger's table goes up inside the trader's scene, or comes off it (TableActions).
---
---The trader's screen locks itself while a request is out (ZO_GamepadTradingHouse:LockForInput:
---it pushes an empty state onto the button strip and pops it on the answer). That would take the
---table's buttons off the strip for most of every three seconds of a scan, so while the table is
---up the lock is not taken (the hook in Initialize), and a lock already held is given back before
---the table shows, by the trader's own UnlockForInput, so push and pop stay paired.
---And when a page comes, the trader's screen makes its results list active
---(ZO_GamepadTradingHouse:ActivateBrowseResults, from the list's OnSearchStateChanged, whenever
---the trader's scene is the one on show, which it stays): under the table that would put the
---results' buttons on the strip beside the table's and have both lists follow the stick, so
---that is not done either while the table is up (the second hook in Initialize).
---@param on boolean
function Deals.SetAway(on)
    if on then
        away, returning, cameAway = true, false, false
        local trader = rawget(_G, "TRADING_HOUSE_GAMEPAD")
        if type(trader) == "table" and trader.lockedForInput and type(trader.UnlockForInput) == "function" then
            GSL.SafeCall("DealsUnlock", trader.UnlockForInput, trader)
        end
    elseif away then
        away = false
        returning = turning ~= nil
    end
end

---@return boolean the ledger's table is over the trader's screen
function Deals.IsAway()
    return away
end

---@return boolean since the table last went up over the trader's screen, a search's results came under it: the game
---went to make its results list active (ZO_GamepadTradingHouse:ActivateBrowseResults, held off while the table is up).
---The table, gone up over the Browse tab before any search, gives the results back from then on (TableActions).
function Deals.ResultsCame()
    return cameAway
end

---The deals of a page of listings, as the trader's rows are judged (the page's own judging is
---left out while pages are turned for a scan): for a scan to say what it passes.
---@param list table<integer, table> the results list's item data by slot
---@param picked table<table, boolean>|nil the rows that may be deals (Finder.PageBound): the others are not judged; nil: every row is
---@return table[] deals { data, margin, fast, tier }, the best first: what sells fastest, and among those the highest return
function Deals.JudgePage(list, picked)
    local found = {}
    local rule = Deals.Rule()
    local me = GetDisplayName()
    for _, itemData in pairs(list) do
        if (picked == nil or picked[itemData]) and itemData.sellerName ~= me and not itemData.isGuildSpecificItem then
            local margin, _marginTsc, _marginGuild, guildSales, tier = Judge(itemData)
            if DealsUtils.IsDeal(margin, guildSales, tier, rule) then
                found[#found + 1] = { data = itemData, margin = margin, fast = DealsUtils.Fast(guildSales, rule), tier = tier, rank = DealsUtils.Rank(tier, margin, tonumber(itemData.purchasePrice)) }
            end
        end
    end
    table.sort(found, function(a, b)
        if a.rank ~= b.rank then
            return a.rank > b.rank
        end
        if a.margin ~= b.margin then
            return a.margin > b.margin
        end
        return tostring(a.data.name) < tostring(b.data.name)
    end)
    return found
end

---Turn the pages of the search the results list holds, for a reader. One reader at a time.
---@param reader table see the head of this file
---@param fromPage integer|nil a page (the first is 0): from that page on, the page in hand included where it is that one (and in the order asked for); nil: from the page after the one in hand
---@param order table|nil { field, ascending }: every page is asked for in this order, and the player's is put back at the end; nil: the search's own
---@return boolean started
function Deals.TurnPages(reader, fromPage, order)
    local search = Search()
    -- (The results list up, or the Market up over it (Loose): the scan on arrival begins under the Market, 0.49.0.)
    if turning or not search or not (ResultsUp() or Loose()) then
        return false
    end
    -- The page in hand is in the order the search holds (a new order is asked for at once: ZO_TradingHouseSearch:ChangeSort).
    -- (A page an ordered turning ended on is in that turning's order while his own is kept aside: Finish.)
    local inHand = finishing and finishing.order or { field = search.sortField, ascending = search.sortOrder }
    local wanted = order or (finishing and finishing.theirs) or inHand
    local inOrder = inHand.field == wanted.field and inHand.ascending == wanted.ascending
    local function Begin(first)
        Finish(true)        -- (a page held back at the last turning's end: this turning asks for its own)
        turning = { reader = reader, pages = 0, listings = 0, fromPage = first + 1, startedMs = GetGameTimeMilliseconds(), wanted = first, asks = 0, tries = 0, settles = 0, order = order }
        if order then
            turning.theirs = { field = search.sortField, ascending = search.sortOrder }
            SetOrder(search, order.field, order.ascending)
        end
        EVENT_MANAGER:RegisterForUpdate(WATCH_NAME, WATCH_MS, GSL.Guard("DealsWatch", Watch))
    end
    if not fromPage then
        if not search:HasNextPage() then
            return false
        end
        Begin(search:GetPage() + 1)
        TurnPage()
        return true
    end
    if search:GetSearchState() ~= TRADING_HOUSE_SEARCH_STATE_COMPLETE then
        return false
    end
    Begin(fromPage)
    if search:GetPage() == fromPage and inOrder then
        AfterPage()
    else
        Ask(fromPage)
    end
    return true
end

---@return integer the links whose averages are kept for the visit (Finder.LogHeld)
function Deals.AveragesKept()
    return averagesCount
end

---@return boolean pages are being turned, for whichever reader
function Deals.IsTurning()
    return turning ~= nil
end

---End the turning under way, if any.
---@param outcome string what ended it, for the player
function Deals.StopTurning(outcome)
    EndTurning(outcome)
end

-- Find Deals' reader: a page with a deal ends the turning, the cursor on the best.
local findReader = {
    lastPage = "no deal up to the last page",
    OnPage = function()
        if #page.deals == 0 then
            return nil
        end
        return GSL.Fmt("%d deal(s) on page %d, the best %s", #page.deals, Search():GetPage() + 1, GSL.QueryUtils.SignedGold(page.deals[1].margin))
    end,
    OnStopped = function()
        local results = Results()
        if results and ResultsUp() and page.deals[1] then
            Select(results, page.deals[1])
        end
    end,
    OnEnd = function(ended, outcome, quiet)
        GSL.Log("deals: %s after %d page(s) from page %d, %d listing(s), %d s; %s", outcome, ended.pages, ended.fromPage, ended.listings,
            math.floor((GetGameTimeMilliseconds() - ended.startedMs) / 1000), GSL.MemText())
        if not quiet then
            Alert("Guild Sales Ledger: " .. outcome .. GSL.Fmt(" (%d page(s) read).", ended.pages))
        end
    end,
}

---Find Deals: turn the pages from here on until one holds a deal.
local function FindDeals()
    if turning then
        if turning.reader == findReader then
            EndTurning("stopped")
        end
        return
    end
    if Deals.TurnPages(findReader) then
        GSL.Count("dealScans")
        Alert("Guild Sales Ledger: looking for deals from the next page on. Back stops it.")
    end
end

local function CanFind()
    local search = Search()
    if search == nil then
        return false
    end
    if turning then
        return turning.reader == findReader
    end
    return search:HasNextPage() == true
end

local function HasDeals()
    return #page.deals > 0
end

---The trader was left: nothing of it is kept.
local function OnClose()
    EndTurning("stopped: the trader was left", true)
    Finish(true)            -- (his order the search's again for the next trader: the search is the session's one)
    page = { deals = {}, bySlot = {}, listings = 0 }
    onPage, pageBefore = {}, nil
    away, returning = false, false
    averages, averagesCount, keepShare = {}, 0, nil
end

---The table along a class's line of parents that itself holds a method: the one to hook.
---@param class table
---@param name string
---@return table|nil
local function Owner(class, name)
    local candidate = class
    for _ = 1, 8 do
        if type(candidate) ~= "table" then
            return nil
        end
        if type(rawget(candidate, name)) == "function" then
            return candidate
        end
        local meta = getmetatable(candidate)
        candidate = meta and meta.__index
    end
    return nil
end

---Append buttons to the results list's own keybind group. A keybind the group already has is left to its owner.
---@param descriptors table[]
---@return string[] added keybinds
---@return string[] skipped keybinds taken already
local function AppendButtons(descriptors)
    local group = Results().keybindStripDescriptor
    local taken, added, skipped = {}, {}, {}
    for _, descriptor in ipairs(group) do
        if descriptor.keybind then
            taken[descriptor.keybind] = true
        end
    end
    local onStrip = KEYBIND_STRIP.HasKeybindButtonGroup and KEYBIND_STRIP:HasKeybindButtonGroup(group)
    if onStrip then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(group)
    end
    for _, descriptor in ipairs(descriptors) do
        if taken[descriptor.keybind] then
            skipped[#skipped + 1] = descriptor.keybind
        else
            group[#group + 1] = descriptor
            added[#added + 1] = descriptor.keybind
        end
    end
    if onStrip then
        KEYBIND_STRIP:AddKeybindButtonGroup(group)
    end
    return added, skipped
end

---Buttons of another part of this add-on on the results list (the trader scan's).
---@param descriptors table[]
---@return string[]|nil added nil where the results list is not hooked
---@return string[]|nil skipped
function Deals.AddButtons(descriptors)
    if not hooked then
        return nil, nil
    end
    return AppendButtons(descriptors)
end

---Hook the results list, once.
---@return boolean hooked
function Deals.Initialize()
    local results, search = Results(), Search()
    if type(rawget(_G, "SecurePostHook")) ~= "function" then
        state = "no SecurePostHook on this client: no deals"
        return false
    end
    local class = results and getmetatable(results)
    local filterOwner, rowOwner, deactivateOwner = Owner(class, "FilterScrollList"), Owner(class, "SetupResultItemRow"), Owner(class, "Deactivate")
    if not search or not filterOwner or not rowOwner or not deactivateOwner or type(results.keybindStripDescriptor) ~= "table"
        or type(results.GetSelectedData) ~= "function" or type(results.IsActive) ~= "function" or type(search.RegisterCallback) ~= "function" then
        state = "the gamepad search results are not as expected: no deals"
        return false
    end
    SecurePostHook(filterOwner, "FilterScrollList", GSL.Guard("DealsFiltered", OnFiltered))
    SecurePostHook(rowOwner, "SetupResultItemRow", GSL.Guard("DealsRow", OnRow))
    -- Another add-on may have put its own version of either on the list object itself (Trader
    -- Filter does), which the class's is then called from or not: hook that one as well.
    local shadowed = {}
    for _, name in ipairs({ "FilterScrollList", "SetupResultItemRow" }) do
        if type(rawget(results, name)) == "function" then
            SecurePostHook(results, name, GSL.Guard("Deals" .. name, name == "FilterScrollList" and OnFiltered or OnRow))
            shadowed[#shadowed + 1] = name
        end
    end
    -- Deactivate is a parent class's (every gamepad list of that kind): the hook looks at the results list only.
    SecurePostHook(deactivateOwner, "Deactivate", GSL.Guard("DealsDeactivated", OnDeactivated))
    search:RegisterCallback("OnSearchStateChanged", GSL.Guard("DealsSearchState", OnSearchState))
    -- A search asked for while his order is kept aside (EndTurning), in DoSearch before it is sent
    -- (tradinghouse_shared.lua:489-495): a sort he chose (ChangeSort sets it first, :456-458) stands, his order let go;
    -- his next or previous page (the same filters, :440-454) goes on in the order on show; any other search of his own
    -- (his Search, a search a Market row hands over, another search over a page still held back) is sent in his order,
    -- a page held back given up (Finish).
    search:RegisterCallback("OnSearchRequested", GSL.Guard("DealsSearchRequested", function()
        if not finishing or turning then
            return
        end
        local order = finishing.order
        local sorted = order and (search.sortField ~= order.field or search.sortOrder ~= order.ascending)
        if sorted then
            if finishing.held and search.waitingToSearch then
                search.targetPage = nil
            end
            finishing = nil
        elseif search.useLastExecutedSearchFilters and not (finishing.held and search.waitingToSearch) then
            return
        else
            Finish(true)
        end
    end))
    search:RegisterCallback("OnResponseTimeout", GSL.Guard("DealsTimeout", function() Again("was not answered by the trader") end))
    search:RegisterCallback("OnResponseReceived", GSL.Guard("DealsResponse", OnResponse))
    if rawget(_G, "EVENT_TRADING_HOUSE_ERROR") then
        EVENT_MANAGER:RegisterForEvent(GSL.name .. "_DealsError", EVENT_TRADING_HOUSE_ERROR, GSL.Guard("DealsError", OnTraderError))
    end
    EVENT_MANAGER:RegisterForEvent(GSL.name .. "_Deals", EVENT_CLOSE_TRADING_HOUSE, GSL.Guard("DealsClose", OnClose))
    -- While the ledger's table is up inside the trader's scene, the trader's screen does not
    -- lock itself and does not make its results active when a page comes (Deals.SetAway).
    local trader = rawget(_G, "TRADING_HOUSE_GAMEPAD")
    if type(trader) == "table" and type(trader.LockForInput) == "function" then
        ZO_PreHook(trader, "LockForInput", function()
            return away
        end)
    end
    if type(trader) == "table" and type(trader.ActivateBrowseResults) == "function" then
        ZO_PreHook(trader, "ActivateBrowseResults", function()
            cameAway = cameAway or away
            return away
        end)
    end
    -- Nor do the trader's results lay their row's tooltip out, or clear it: it is the same
    -- tooltip the table's row has (GAMEPAD_RIGHT_TOOLTIP), and every page that comes moves the
    -- results' cursor (ZO_GamepadTradingHouse_BrowseResults:OnSelectionChanged). Through 0.23.0
    -- the table laid its own out again after each page, which put a tooltip the player had
    -- scrolled back at its top every three seconds of a scan (the user, 2026-12-05).
    local resultsList = rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS")
    if type(resultsList) == "table" and type(resultsList.UpdateItemSelectedTooltip) == "function" then
        ZO_PreHook(resultsList, "UpdateItemSelectedTooltip", function()
            return away
        end)
    end

    buttons = {
        { name = function() return GSL.Fmt("Next Deal (%d)", #page.deals) end, keybind = "UI_SHORTCUT_LEFT_STICK", alignment = KEYBIND_STRIP_ALIGN_LEFT, visible = HasDeals,
            callback = GSL.Guard("DealsNext", NextDeal) },
        { name = "Find Deals", keybind = "UI_SHORTCUT_RIGHT_STICK", alignment = KEYBIND_STRIP_ALIGN_LEFT, visible = CanFind,
            callback = GSL.Guard("DealsFind", FindDeals) },
    }
    local added, skipped = AppendButtons(buttons)
    hooked = true
    state = GSL.Fmt("on the trader's search results; buttons %s%s%s", #added > 0 and table.concat(added, ", ") or "none",
        #skipped > 0 and (" (taken already: " .. table.concat(skipped, ", ") .. ")") or "",
        #shadowed > 0 and ("; replaced on the list by another add-on: " .. table.concat(shadowed, ", ")) or "")
    return true
end

---The deals on the page the results list holds, best first (for tests and /gsl status).
---@return table[]
function Deals.OnPage()
    return page.deals
end

---@return boolean pages are being turned for Find Deals
function Deals.IsFinding()
    return turning ~= nil and turning.reader == findReader
end

---@return string
function Deals.StateText()
    return state
end

---@param itemData table a search result as the game's list holds it
---@return number|nil TSC's average the result is judged against (tests, the log)
function Deals.TscOf(itemData)
    return AveragesOf(itemData).tsc
end

GSL.Deals = Deals

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("DealsActions")
end
