-- An item's card: all the add-on knows of one item, in a dialog over whatever screen is up.
--
-- Since 0.22.0 the fallback of View Listings at a guild trader: the button there opens the item's
-- listings in the ledger's table inside the trader's screen (TableActions), and the card only
-- where that table cannot go up.
--
-- A dialog, not a screen: at a guild trader, showing another scene ends the visit (the trader
-- closes under it, and the UI was reloaded: the user's logs of 2026-12-05, three times on
-- 0.18.0), where a dialog is the game's own way of putting something over a screen and giving
-- the screen back as it was. Asked for from a trader's row (the Ledger button there) and from a
-- row of the ledger's own tables (the same button), so the same question has the same answer
-- wherever it is asked (the user, 2026-12-05: "when I'm in a guild trader and I'm hovered over an
-- item ... I want to pop open our add-on to see the information that we know about it").

local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local TooltipUtils = GSL.TooltipUtils
local DealsUtils = GSL.DealsUtils

local Card = {}

Card.DIALOG = "GUILD_SALES_LEDGER_ITEM_CARD"

local job = nil     -- the reading of the item's listings under way
local shownDialog = nil     -- the dialog while it is up (the game's control of it)

Card.LISTINGS = 40  -- listings a card lists, the cheapest first

local function Alert(text)
    local alert = rawget(_G, "ZO_Alert")
    if alert then
        alert(UI_ALERT_CATEGORY_ALERT, nil, text)
    end
end

---@return boolean the dialog is there to be shown
function Card.Ready()
    return type(rawget(_G, "ESO_Dialogs")) == "table" and ESO_Dialogs[Card.DIALOG] ~= nil
end

-- ---------------------------------------------------------------- the card's words (gsl-same, 2026-12-07)
-- The owner, 2026-12-07: "When it comes to the polish stuff, I also think there should be a focus on consistency:
-- pretty much looking for where values surface in different places, making sure all the values are correct and the
-- same everywhere." So the card writes each figure by the writer every other surface uses (QueryUtils.Gold, Stack,
-- Ago, Sold): the values audit's V5, V7, V13 and V14 on the card. They stand here, in the card's own file, and
-- take the place of TooltipUtils.CardRow and TooltipUtils.Lines, which the card called through 0.39.0.
local QueryUtils = GSL.QueryUtils
local GOLD, OFF = "|cDBC14D", "|r"     -- the gold the tooltips write a price in (TooltipUtils), as the card's rows had it

local function Gold(n)
    return GOLD .. QueryUtils.Gold(n) .. OFF
end

---One listing as a row of the card: what one costs and how many (the one stack notation, "500 (20)"), where, when
---its trader was SEEN (the scan's age, labelled: through 0.39.0 a bare "2 h", which on the Listings page is the
---listing's own age), and what a deal leaves. Through 0.39.0: "500 x20  Mournhold - Guild  2 h  +576".
---@param price number the stack's price
---@param stack integer
---@param where string the trader
---@param at integer|nil when its scan was made
---@param own boolean|nil the player's own listing
---@param margin number|nil what it leaves, where it is a deal
---@param now integer
---@return string "500 (20)  Mournhold - Guild  seen 2 h ago  +576"
function Card.RowWords(price, stack, where, at, own, margin, now)
    stack = math.max(1, tonumber(stack) or 1)
    return string.format("%s  %s  seen %s%s", QueryUtils.Stack(Gold(price / stack), stack), tostring(where), QueryUtils.Ago(math.max(0, now - (at or now))),
        own and "  (yours)" or margin and ("  " .. QueryUtils.SignedGold(margin)) or "")
end

---The trader's row the card was asked from: the same notation, and the stack's price in words of its own.
---Through 0.39.0 "Here: 10,000 for x20 (500 each)": commas where every other surface has K, and a third way to
---write a stack.
---@param price number the stack's price
---@param stack integer
---@return string "Here: 500 (20), 10K in all"; "Here: 12.3K" for one alone
function Card.HereWords(price, stack)
    stack = math.max(1, tonumber(stack) or 1)
    if stack > 1 then
        return string.format("Here: %s, %s in all", QueryUtils.Stack(QueryUtils.Gold(price / stack), stack), QueryUtils.Gold(price))
    end
    return "Here: " .. QueryUtils.Gold(price)
end

---@param days integer 0 for everything held
---@return string "Sales 24h", "Sales 7d", "Sales all kept"
local function SalesLabel(days)
    if days <= 0 then
        return "Sales all kept"
    elseif days == 1 then
        return "Sales 24h"
    end
    return string.format("Sales %dd", days)
end

---The guilds' sales of an item, as the card's rows (the user's layout, 2026-12-05):
---  Sales Latest: 3 h ago
---  Sales 7d: 12 sales, 2,340 units, 571 avg
---  Sales 30d: 9,800 units, 590 avg
---"sales" counts sales and "units" counts units (QueryUtils.Sold): through 0.39.0 the line said "2,340 sold" of
---units under the name Sales, where a listing's tooltip says "(12 sales)" of sales. The first stretch (the Days
---counted) has both counts; a wider stretch has its units alone, since the ledger keeps no count of sales for it.
---The first stretch and the next always have their line, "none" where they hold no sale; a wider one only where it
---holds more than the line above (as TooltipUtils.Lines laid them out).
---@param figures GuildSalesLedgerFigures|nil the item's (QueryUtils.Figures)
---@param now integer
---@param days integer the first stretch (the Days counted)
---@return string[]|nil lines nil where the ledger never saw the item sold
function Card.SalesWords(figures, now, days)
    if not figures or not figures.last then
        return nil
    end
    local lines = { "Sales Latest: " .. QueryUtils.Ago(now - figures.last) }
    local shown = 0
    local function Stretch(stretch, sales, units, gold, always)
        if units <= shown and not always then
            return
        end
        if units > 0 then
            lines[#lines + 1] = string.format("%s: %s, %s avg", SalesLabel(stretch), QueryUtils.Sold(sales, units), Gold(gold / units))
        else
            lines[#lines + 1] = SalesLabel(stretch) .. ": none"
        end
        shown = math.max(shown, units)
    end
    Stretch(days, figures.count, figures.units or 0, figures.gold or 0, true)
    for index, window in ipairs(figures.wide or {}) do
        Stretch(window.days, nil, window.units, window.gold, index == 1)
    end
    return lines
end

---How fast it sells, as the card says it: the ONE word of the pace (DealsUtils.PaceWord: the Market's Sells
---column's and the tooltip's), the wait in brackets, then what the wait rests on. Through 0.39.0 the card opened
---with the step's long words in the word's place ("a listing at a busy trader waits about a day (about 33 h):
---...", DealsUtils.WaitWords), a fourth vocabulary for one figure (the values audit's V3). The wait and what it
---rests on are WaitWords' own, from its bracket on (the owner, 2026-12-07 about 03:30: "how long I can expect to
---wait for the item to sell").
---@param pace number|nil the packed rate (Tooltip.Pace)
---@param tier integer|nil DealsUtils.Tier's of it
---@return string|nil "day (about 33 h): 3 sale(s) seen in 3 days, one about every 17 h over the 1 trader(s) it is on offer at"; nil where no pace is known
function Card.SellsWords(pace, tier)
    if not pace or (tier or 0) < 1 then
        return nil
    end
    local rest = string.match(DealsUtils.WaitWords(pace), "(%(about [^)]*%).*)$")
    return DealsUtils.PaceWord(tier) .. (rest and (" " .. rest) or "")
end

---A row of the card's list.
---@param text string
---@param header string|nil the row opens a section of this name
local function Row(text, header)
    return { template = "ZO_GamepadMenuEntryTemplate", header = header, templateData = { text = text, setup = ZO_SharedGamepadEntry_OnSetup } }
end

---Show the card of an item: at once, with its listings over every scan as rows to move through
---once they are read (a second or so). 0.21.0 showed a block of text and only when the reading
---had ended (the user, 2026-12-05: "super delayed ... what showed up was not even useful at all
---... show listings across all traders").
---@param itemLink string
---@param here string[]|nil lines of the place it was asked from (a trader's row), shown first
---@param bought table|nil { each, stack } the listing it was asked from: judged by flow among the card's flow lines (gsl-flowbuild, 2026-12-07)
---@return boolean shown
function Card.Show(itemLink, here, bought)
    local key = type(itemLink) == "string" and GSL.Item.HeldKeyOfLink(itemLink, true) or nil     -- (the item resolver's: a craft bag's link names the entry the scans hold)
    if not key or not Card.Ready() then
        return false
    end
    GSL.Query.Cancel(job)
    local askedMs = GetGameTimeMilliseconds()
    local now = GetTimeStamp()
    local name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(itemLink))
    local Finder, Scan = GSL.Finder, GSL.Scan
    local top = {}
    for _, line in ipairs(here or {}) do
        top[#top + 1] = line
    end
    -- (gsl-same, 2026-12-07, the values audit's V7: the card's Fair Price line is the tooltip's own, with the
    -- confidence mark right after it (TooltipUtils.ConfMark; the owner, 2026-12-07: "Yeah, that's a good idea: to put
    -- the confidence score near the fair price. You should color-code it too."), and it is left out where no Fair
    -- Price is known, as the tooltip leaves it out. Through 0.39.0 no mark, and "Fair Price: not known".)
    local fair = GSL.Tooltip.FairPrice(itemLink)
    if fair then
        top[#top + 1] = TooltipUtils.FairLine(fair) .. TooltipUtils.ConfMark(GSL.Tooltip.Confidence(itemLink))
    end
    -- (In the deals' gold only where the pace is a day or faster, DealsUtils.PaceText: the user, 2026-12-06 19:00: "The pace cadence should be only highlighted if it's day, hour, or minute."; until then plain.)
    -- (How fast it sells as the tooltip and the Market have it, the listings found gone counted:
    -- Tooltip.Pace. Through review R2 of 0.33.0, F1, the guilds' sales alone, Query.Pace.)
    -- (gsl-demand, 2026-12-07: the card has the longer words of the sell rate, DealsUtils.WaitWords: the wait a
    -- competitively priced listing can expect at a busy trader, the sales it rests on and the traders it is on
    -- offer at; the tooltip keeps the word alone. Through 0.37.2 the step's words, "two or more sales in a day".)
    -- (gsl-same, 2026-12-07: the line opens with the one word of the pace, then the wait in brackets and what it
    -- rests on, Card.SellsWords; and where no pace is known the line is left out, as the tooltip leaves it out,
    -- never "not known" in one place and nothing in another. Through 0.39.0 "Sells: not known: fewer than two
    -- sales seen in four weeks" stood here.)
    local pace = GSL.Tooltip.Pace(itemLink)
    local tier = DealsUtils.Tier(pace, now)
    local sells = Card.SellsWords(pace, tier)
    if sells then
        top[#top + 1] = "Sells: " .. DealsUtils.PaceText(tier, sells)
    end
    local info = ESO_Dialogs[Card.DIALOG]
    info.parametricList = { Row("Reading your trader scans...", "Listed, cheapest first") }
    shownDialog = nil
    ZO_Dialogs_ShowGamepadDialog(Card.DIALOG, { itemLink = itemLink }, { titleParams = { name }, mainTextParams = { table.concat(top, "\n") } })
    -- A dialog that cannot show says nothing (no error, no event): its setup not having run is how it is known.
    local shown = shownDialog ~= nil
    GSL.Count("cardsAsked")
    GSL.Log("card: %s asked for at %d ms: the dialog %s", tostring(key), askedMs, shown and "is up" or "did NOT show")
    if not shown then
        return false
    end
    local dialog = shownDialog
    job = Finder.Listings({ key = key, sort = "unitLow", limit = Card.LISTINGS }, nil, GSL.Guard("CardListings", function(rows, summary)
        job = nil
        local list = {}
        local item = summary.item
        local header = (summary.scans or 0) == 0 and "No trader scan is kept"
            or string.format("%s listed at %d of %d trader(s), cheapest first", GSL.QueryUtils.Number(summary.total or 0), item and item.traders or 0, summary.scans or 0)
        for index, row in ipairs(rows) do
            local record = Scan.Record(row.trader)
            -- (Card.RowWords, gsl-same: no table made a row to hand the figures over, as TooltipUtils.CardRow took.)
            list[index] = Row(Card.RowWords(row.price, row.stack, Finder.TraderLabel(row.trader), record and record.at or now, row.own, row.deal and row.margin or nil, GetTimeStamp()),
                index == 1 and header or nil)
        end
        if #list == 0 then
            list[1] = Row("None listed", header)
        elseif (summary.total or 0) > #list then
            list[#list + 1] = Row(string.format("and %s more, dearer", GSL.QueryUtils.Number(summary.total - #rows)))
        end
        -- (The guilds' three lines stay on the card: 2026-12-06, part D. Whatever the Guild sales in tooltips setting
        -- was: it is fixed on since the lean pass, so the card can no longer say "None on record" of an item the
        -- Sales page lists. gsl-same: sales and units each by their name, Card.SalesWords.)
        local sales = Card.SalesWords(GSL.Query.FiguresOf(itemLink), GetTimeStamp(), GSL.Fixed.tooltipDays)
        if sales and #sales > 0 then
            for index, line in ipairs(sales) do
                list[#list + 1] = Row(line, index == 1 and "Your guilds' sales" or nil)
            end
        else
            list[#list + 1] = Row("None on record", "Your guilds' sales")
        end
        info.parametricList = list
        -- Still up, and still this item's: the rows take the place of "Reading".
        if shownDialog == dialog and dialog.setupFunc then
            dialog:setupFunc()
        end
        GSL.Count("cardsShown")
        GSL.Log("card: %s: %d listing(s) of it in %d scan(s), %d row(s), %d ms after it was asked for; %s", tostring(key), summary.total or 0, summary.scans or 0, #list,
            GetGameTimeMilliseconds() - askedMs, GSL.MemText())
        -- (gsl-flowbuild, 2026-12-07: the item's flow, read once the card: the wait at Fair Price and those ahead, what it
        -- goes for now and the confidence read against it, the price's trend, the TSC gap. Finder.FlowCard has the lines.)
        if Finder.FlowOfLink then
            Finder.FlowOfLink(itemLink, function(flow)
                if shownDialog ~= dialog or info.parametricList ~= list then
                    return
                end
                for index, line in ipairs(Finder.FlowCard(flow, itemLink, bought)) do
                    list[#list + 1] = Row(line, index == 1 and "Selling it now" or nil)
                end
                if dialog.setupFunc then
                    dialog:setupFunc()
                end
            end)
        end
    end))
    return true
end

---View Listings on the row the cursor is on at a guild trader's search results: the item's
---listings over every scan, in the ledger's table inside the trader's screen (the user,
---2026-12-05: "When I hold it, I want an overlay to show up that we can navigate with that item
---selected ... pop open the market and show listings across all traders"). Where the table
---cannot go up there (the Wide screen setting off, or the trader's screen not as expected), the
---item's card in a dialog, which says the same in less room.
function Card.OfTraderRow()
    local listing = GSL.Deals.SelectedListing()
    GSL.Log("where listed: the button at a trader at %d ms, on %s", GetGameTimeMilliseconds(), listing and tostring(listing.itemLink) or "no row")
    if not listing then
        return
    end
    local key = StoreUtils.KeyOfLink(listing.itemLink)
    -- (The Wide screen is fixed on, GSL.Fixed: the lean pass, 2026-12-07, its hand-off 1, taken by gsl-same. Through 0.39.0
    -- this read the saved key, the last line of this file to.)
    if key and GSL.Fixed.wideScreen and GSL.Table and GSL.Table.OpenAtTrader then
        local name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(listing.itemLink))
        -- Gear of several kinds is one item of the Market, and its tooltip's lowest price and
        -- Location are over every kind: so are the listings opened here (the user, 2026-12-05:
        -- "the tooltip for the location is not the same as when I look at where it's listed").
        local opened, why = GSL.Table.OpenAtTrader({ key = key, quality = listing.displayQuality or listing.quality or 1, name = name,
            gear = GSL.Finder and GSL.Finder.GearOfLink(listing.itemLink) or nil })
        if opened then
            return
        end
        GSL.Log("where listed: the table did not go up inside the trader (%s): the item's card instead", tostring(why))
    end
    local here = {}
    local price, stack = tonumber(listing.purchasePrice) or 0, math.max(1, tonumber(listing.stackCount) or 1)
    here[1] = Card.HereWords(price, stack)
    for _, line in ipairs(GSL.Deals.TooltipLines(listing.itemLink) or {}) do
        here[#here + 1] = line
    end
    if not Card.Show(listing.itemLink, here, { price / stack, stack }) then
        Alert("Guild Sales Ledger: the item's card could not be shown here.")
    end
end

---The Market from the item under the cursor on a trader's Sell tab (0.50.0; James, 2026-12-07: "when I'm going to list
---items via my trader, I want to be able to search our market listings and past sales and stuff ... Right now, if I
---hold square, it searches the trader for that item, but if the trader doesn't have that item, then I have nothing to
---anchor on and actually search our market from. ... Straight from the item that I'm hovered over and I'm planning on
---selling, I want to be able to do that, regardless of whether or not the trader has an item that I can launch our
---market off of."): the item's listings over every scan, in the table inside the trader's screen, up over the Sell tab
---(Table.OpenAtTrader's OwnList). Back from the item is the Market, Back from there the Sell tab with the cursor where
---it was. Where the table cannot go up there, the item's card in a dialog.
function Card.OfSellItem()
    local sell = rawget(_G, "GAMEPAD_TRADING_HOUSE_SELL")
    local data = type(sell) == "table" and type(sell.itemList) == "table" and sell.itemList:GetTargetData() or nil
    local link = nil
    if data then
        local bag, index = ZO_Inventory_GetBagAndIndex(data)
        link = bag and index and GetItemLink(bag, index) or nil
    end
    Card.OnOwnItem(link, "Sell")
end

---The Market on one item of his, from a tab of the trader's that is his own (Sell: his bag; Listings: his listings up),
---the same for both: the item's listings over every scan in the table up over the tab (Table.OpenAtTrader's OwnList),
---Back from the item the Market, Back from there the tab with the cursor where it was; where the table cannot go up
---there, the item's card in a dialog.
---@param link string|nil
---@param tab string "Sell", "Listings": for the log
function Card.OnOwnItem(link, tab)
    local key = type(link) == "string" and link ~= "" and StoreUtils.KeyOfLink(link) or nil
    GSL.Log("where listed: the button on the %s tab at %d ms, on %s", tab, GetGameTimeMilliseconds(), key and tostring(link) or "no item")
    if not key then
        return
    end
    GSL.Count(tab == "Sell" and "sellLookups" or "listingsLookups")
    if GSL.Fixed.wideScreen and GSL.Table and GSL.Table.OpenAtTrader then
        local opened, why = GSL.Table.OpenAtTrader({ key = key, quality = GetItemLinkDisplayQuality(link) or 1, name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link)),
            gear = GSL.Finder and GSL.Finder.GearOfLink(link) or nil })
        if opened then
            return
        end
        GSL.Log("where listed: the table did not go up over the %s tab (%s): the item's card instead", tab, tostring(why))
    end
    Card.Show(link)
end

---The Market from his own listing under the cursor on a trader's Listings tab (gsl-ux2; James, 2026-12-08 about 02:45:
---"When I'm looking at my current listings on a trader, like the ones that I'm actually selling, I want you to put the
---hold triangle button so that I can access the market (the same as when I'm trying to sell things from my inventory,
---and I can just pop it open). If I'm browsing the current listings that I have in some trader, it should have the same
---options without me needing to search the store and then do it."): the listing's item, as from the Sell tab. The
---list's entries are the posted items' data, their link in `itemLink` (tradinghouse_listings_gamepad.lua:91-119, the
---game's own Search From Item reads it so, :159-169).
function Card.OfListingItem()
    local tab = rawget(_G, "GAMEPAD_TRADING_HOUSE_LISTINGS")
    local data = type(tab) == "table" and type(tab.itemList) == "table" and tab.itemList:GetTargetData() or nil
    Card.OnOwnItem(type(data) == "table" and data.itemLink or nil, "Listings")
end

---The button on a tab of his own (the Sell tab's, 0.50.0; the Listings tab's, gsl-ux2), on that tab's own keybind group,
---once, as Scan Trader goes on the Browse tab's (ScanActions): the game makes the tabs at the first trader opened, so this
---is tried at load and again as a trader's screen shows. Market on the hold of the third button
---(Scan.TraderKeybinds().ledger, UI_SHORTCUT_QUINARY): the game's own buttons on those tabs are Create Listing and
---Search From Item on the Sell tab (tradinghouse_sell_gamepad.lua:160-203), Remove, Search From Item, the sort and, with
---more than one trading guild, Guild on the third button pressed on the Listings tab (tradinghouse_listings_gamepad.lua:
---139-189, tradinghouse_templates_gamepad.lua:44-56); none holds it.
---@param global string the tab object's global name
---@param words string the tab, for the log
---@param callback function
---@return string|nil what became of it; nil: the game has not made the tab yet
local function AddTabButton(global, words, callback)
    local tab = rawget(_G, global)
    local group = type(tab) == "table" and tab.keybindStripDescriptor or nil
    if type(group) ~= "table" or type(tab.itemList) ~= "table" then
        return nil
    end
    local keybind = GSL.Scan.TraderKeybinds().ledger
    for _, descriptor in ipairs(group) do
        if descriptor.keybind == keybind then
            return keybind .. " is taken on the " .. words .. " tab"
        end
    end
    local onStrip = KEYBIND_STRIP.HasKeybindButtonGroup and KEYBIND_STRIP:HasKeybindButtonGroup(group)
    if onStrip then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(group)
    end
    group[#group + 1] = { name = "Market", keybind = keybind, alignment = KEYBIND_STRIP_ALIGN_LEFT, callback = callback,
        visible = function() return tab.itemList:GetTargetData() ~= nil end }
    if onStrip then
        KEYBIND_STRIP:AddKeybindButtonGroup(group)
    end
    return "Market put on the " .. words .. " tab (" .. keybind .. ")"
end
local tabButtons = {}       -- global -> what became of its button, once there is a tab
local TABS = {
    { "GAMEPAD_TRADING_HOUSE_SELL", "Sell", function() return GSL.Guard("CardOfSellItem", Card.OfSellItem) end },
    { "GAMEPAD_TRADING_HOUSE_LISTINGS", "Listings", function() return GSL.Guard("CardOfListingItem", Card.OfListingItem) end },
}
---@return string[] what became of each button newly put on
local function AddTabButtons()
    local said = {}
    for _, one in ipairs(TABS) do
        if not tabButtons[one[1]] then
            tabButtons[one[1]] = AddTabButton(one[1], one[2], one[3]())
            said[#said + 1] = tabButtons[one[1]]
        end
    end
    return said
end

function Card.Initialize()
    if not (rawget(_G, "ZO_Dialogs_RegisterCustomDialog") and rawget(_G, "GAMEPAD_DIALOGS")) then
        return
    end
    ZO_Dialogs_RegisterCustomDialog(Card.DIALOG, {
        canQueue = true,
        -- A list to move through, as the game's own choice dialogs are.
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
        setup = function(dialog)
            shownDialog = dialog
            dialog:setupFunc()
        end,
        title = { text = "<<1>>" },
        mainText = { text = "<<1>>" },
        parametricList = {},
        buttons = { { keybind = "DIALOG_NEGATIVE", text = SI_DIALOG_CLOSE or SI_DIALOG_CANCEL } },
        finishedCallback = function()
            shownDialog = nil
            GSL.Query.Cancel(job)
            job = nil
        end,
    })
    -- At a trader: on the results' rows, beside Scan Trader (ScanActions has the two buttons' places).
    -- (The lean pass, 2026-12-07, its hand-off 1, taken by gsl-same: View Listings at a trader is fixed on the hold of the
    -- third button, so Scan.TraderKeybinds always names it and the test for it went; and the log says only when the button
    -- is NOT set up, as the pass's other set-up lines do. Through 0.39.0 a line at every load named the button added.)
    local added = GSL.Deals.AddButtons({
        { name = "View Listings", keybind = GSL.Scan.TraderKeybinds().ledger, alignment = KEYBIND_STRIP_ALIGN_LEFT,
          visible = function() return GSL.Deals.SelectedListing() ~= nil and not GSL.Scan.IsScanning() and not GSL.Deals.IsTurning() and not (GSL.Handoff ~= nil and GSL.Handoff.Returning()) end,
          callback = GSL.Guard("CardOfTraderRow", Card.OfTraderRow) },
    })
    if not (added and #added > 0) then
        GSL.Log("where listed: the button at a trader: not added (taken already, or the results are not hooked)")
    end
    -- On the Sell and Listings tabs: the Market from the item about to be listed (OfSellItem) or listed (OfListingItem).
    local said = AddTabButtons()
    local scene = rawget(_G, "TRADING_HOUSE_GAMEPAD_SCENE")
    if #said < #TABS and scene and scene.RegisterCallback then
        scene:RegisterCallback("StateChange", GSL.Guard("CardTabButtons", function(_oldState, newState)
            if newState == SCENE_SHOWING then
                for _, words in ipairs(AddTabButtons()) do
                    GSL.Log("where listed: %s, its tab made by the game at the first trader opened", words)
                end
            end
        end))
    end
    for _, words in ipairs(said) do
        GSL.Log("where listed: %s", words)
    end
end

GSL.Card = Card

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("CardActions")
end
