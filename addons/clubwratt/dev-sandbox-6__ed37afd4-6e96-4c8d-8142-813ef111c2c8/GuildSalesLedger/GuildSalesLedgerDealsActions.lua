-- GuildSalesLedgerDealsActions.lua: a guild trader's search results (gamepad), read for listings
-- worth buying to sell on.
--
-- A deal is a listing that, bought and sold again at the average, leaves at least the Deal from
-- setting in gold after the listing fee and the trader's cut: against TSC Price Fetcher's
-- average and against the guilds' own, the lower of the two where both are there.
--
-- On the results list:
--   a deal's row carries its margin after the name ("+7.9k");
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
-- (Deals.TurnPages). A reader is a table:
--   lastPage    what reaching the last page is called, for the player
--   plain       true: the pages are not judged for deals while they are turned
--   OnPage(turning) -> an outcome that ends the turning, or nil to turn on
--   OnWaiting(turning)  optional: a page has been asked for and the list is empty
--   OnStopped()         optional: after an outcome of its own OnPage ended the turning
--   OnEnd(turning, outcome, quiet, complete)  every end; quiet: the player's own doing;
--                                             complete: the last page was reached
local GSL = GuildSalesLedger
local Query = GSL.Query
local QueryUtils = GSL.QueryUtils
local DealsUtils = GSL.DealsUtils

local Deals = {}

local MAX_PAGES = 300           -- a search is never followed further than this in one go
local PAGE_SETTLE_MS = 50       -- after a page arrives: the results list has taken it in by then
local AVERAGES_LIMIT = 5000     -- links whose averages are kept while the trader is open
local KEEP_PROBE = 1000000

local state = "not set up yet"
local page = { deals = {}, bySlot = {}, listings = 0 }   -- of the results the list holds now
local turning = nil             -- { reader, pages, listings, fromPage (as the footer numbers it), startedMs } while pages are being turned
local hooked = false
local averages, averagesCount = {}, 0
local keepShare = nil           -- what a seller keeps of a price at this trader
local buttons = nil
local buttonsQueued = false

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

---@return integer the margin in gold a deal starts at
local function Threshold()
    return math.max(1, tonumber(S().dealGoldK) or 5) * 1000
end

local function KeepShare()
    if not keepShare then
        local ok, fee, cut = pcall(GetTradingHousePostPriceInfo, KEEP_PROBE)
        keepShare = DealsUtils.KeepShare(KEEP_PROBE, ok and fee or nil, ok and cut or nil)
    end
    return keepShare
end

---@param itemLink string
---@return table { tsc, guild, guildSales }
local function AveragesFor(itemLink)
    local known = averages[itemLink]
    if known then
        return known
    end
    if averagesCount >= AVERAGES_LIMIT then
        averages, averagesCount = {}, 0
    end
    local guild, guildSales = Query.GuildAverage(itemLink)
    known = { tsc = GSL.Tooltip.TscPrice(itemLink), guild = guild, guildSales = guildSales }
    averages[itemLink] = known
    averagesCount = averagesCount + 1
    return known
end

---@param itemData table a search result as the game's list holds it
---@return integer|nil margin, integer|nil marginTsc, integer|nil marginGuild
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
    local known = AveragesFor(itemData.itemLink)
    return DealsUtils.Judge(price, stack, known.tsc, known.guild, known.guildSales, KeepShare())
end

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

---After the results list's FilterScrollList: it has just taken the results in, rows not yet set up.
local function OnFiltered(results)
    if results ~= Results() then
        return
    end
    local deals, bySlot, listings = {}, {}, 0
    local judged = not (turning and turning.reader.plain)
    -- What the page says each item is listed for, for a listing's start price (a scan keeps its own pages).
    if judged and S().listListed == true and type(results.searchResultItemDataList) == "table" then
        GSL.Market.NotePage(results.searchResultItemDataList, GetDisplayName())
    end
    if judged and S().deals == true and type(results.searchResultItemDataList) == "table" then
        local threshold = Threshold()
        local me = GetDisplayName()
        for slot, itemData in pairs(results.searchResultItemDataList) do
            listings = listings + 1
            if itemData.sellerName ~= me then
                local margin, marginTsc, marginGuild = Judge(itemData)
                if margin and margin >= threshold then
                    local deal = { data = itemData, slot = slot, margin = margin, marginTsc = marginTsc, marginGuild = marginGuild }
                    deals[#deals + 1] = deal
                    bySlot[slot] = deal
                end
            end
        end
        DealsUtils.Sort(deals)
    end
    page = { deals = deals, bySlot = bySlot, listings = listings }
    if #deals > 0 then
        GSL.Count("dealsSeen", #deals)
    end
    QueueButtons()
end

---After the results list's SetupResultItemRow(control, itemData): a deal's name carries its margin.
local function OnRow(_results, control, itemData)
    local deal = itemData and page.bySlot[itemData.slotIndex]
    if deal and deal.data == itemData and control and control.nameLabel then
        control.nameLabel:SetText(ZO_TradingHouse_GetItemDataFormattedName(itemData) .. "  " .. DealsUtils.Mark(deal.margin))
    end
end

---The lines for an item's tooltip while that item is the listing under the cursor.
---@param itemLink string
---@return string[]|nil
function Deals.TooltipLines(itemLink)
    if S().deals ~= true then
        return nil
    end
    local results = Results()
    if not results then
        return nil
    end
    local selected = results.previewItemData or (results.GetSelectedData and results:GetSelectedData())
    if type(selected) ~= "table" or selected.itemLink ~= itemLink then
        return nil
    end
    local _, marginTsc, marginGuild = Judge(selected)
    return DealsUtils.Lines(marginTsc, marginGuild, Threshold())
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

---@param outcome string what ended it, for the player
---@param quiet boolean|nil the player's own doing
---@param complete boolean|nil the last page was reached
local function EndTurning(outcome, quiet, complete)
    local ended = turning
    turning = nil
    if not ended then
        return
    end
    -- A page asked for and not yet sent (the cooldown held it back) leaves its page number and
    -- "same filters" in the search, where the player's next search would pick them up.
    local search = Search()
    if search and search.targetPage ~= nil then
        search.targetPage = nil
        search.useLastExecutedSearchFilters = false
    end
    GSL.SafeCall("TurningEnd", ended.reader.OnEnd, ended, outcome, quiet == true, complete == true)
    if ended.reader.plain and ResultsUp() then
        -- The page the turning ended on was not judged: its deals are counted now.
        GSL.SafeCall("TurningJudge", OnFiltered, Results())
    end
    QueueButtons()
end

local function TurnPage()
    if not turning then
        return
    end
    local search = Search()
    if not ResultsUp() then
        EndTurning("stopped: the results were left")
    elseif not search:HasNextPage() then
        local QUIET, COMPLETE = false, true
        EndTurning(turning.reader.lastPage, QUIET, COMPLETE)
    elseif turning.pages >= MAX_PAGES then
        EndTurning(GSL.Fmt("stopped after %d pages", MAX_PAGES))
    else
        search:SearchNextPage()
    end
end

---A page has arrived and the list has taken it in: the reader takes it and ends the turning, or it turns on.
local function AfterPage()
    if not turning then
        return
    end
    local search = Search()
    if not search or search:GetSearchState() ~= TRADING_HOUSE_SEARCH_STATE_COMPLETE then
        return
    end
    local reader = turning.reader
    turning.pages = turning.pages + 1
    turning.listings = turning.listings + page.listings
    local outcome = reader.OnPage(turning)
    if outcome then
        EndTurning(outcome)
        if reader.OnStopped then
            reader.OnStopped()
        end
        return
    end
    TurnPage()
end

---The search's own "OnSearchStateChanged".
local function OnSearchState(searchState, searchOutcome)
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
            local QUIET, COMPLETE = false, true
            EndTurning(turning.reader.lastPage, QUIET, COMPLETE)
        end
    end
end

---After the results list's Deactivate: the player backed out of the results or began another
---search (turning a page deactivates nothing).
local function OnDeactivated(results)
    if turning and results == Results() then
        local QUIET = true      -- the player's own doing
        EndTurning("stopped: the results were left", QUIET)
    end
end

---Turn the pages of the search the results list holds, for a reader. One reader at a time.
---@param reader table see the head of this file
---@param fromFirst boolean|nil true: from the first page on, the page in hand included; otherwise from the next page on
---@return boolean started
function Deals.TurnPages(reader, fromFirst)
    local search = Search()
    if turning or not search or not ResultsUp() then
        return false
    end
    local now = GetGameTimeMilliseconds()
    if not fromFirst then
        if not search:HasNextPage() then
            return false
        end
        turning = { reader = reader, pages = 0, listings = 0, fromPage = search:GetPage() + 2, startedMs = now }
        TurnPage()
        return true
    end
    if search:GetSearchState() ~= TRADING_HOUSE_SEARCH_STATE_COMPLETE then
        return false
    end
    turning = { reader = reader, pages = 0, listings = 0, fromPage = 1, startedMs = now }
    if search:GetPage() == 0 then
        AfterPage()
    else
        -- The search's own lines for another page (SearchPreviousPage), with the first page as the target.
        search.targetPage = 0
        search.useLastExecutedSearchFilters = true
        search:DoSearch()
    end
    return true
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
        return GSL.Fmt("%d deal(s) on page %d, the best %s", #page.deals, Search():GetPage() + 1, DealsUtils.Signed(page.deals[1].margin))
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
    if S().deals ~= true or search == nil then
        return false
    end
    if turning then
        return turning.reader == findReader
    end
    return search:HasNextPage() == true
end

local function HasDeals()
    return S().deals == true and #page.deals > 0
end

---The trader was left: nothing of it is kept.
local function OnClose()
    EndTurning("stopped: the trader was left", true)
    page = { deals = {}, bySlot = {}, listings = 0 }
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
    search:RegisterCallback("OnResponseTimeout", GSL.Guard("DealsTimeout", function() EndTurning("stopped: the trader did not answer") end))
    EVENT_MANAGER:RegisterForEvent(GSL.name .. "_Deals", EVENT_CLOSE_TRADING_HOUSE, GSL.Guard("DealsClose", OnClose))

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

GSL.Deals = Deals
