-- An item's card: all the add-on knows of one item, in a dialog over whatever screen is up.
--
-- Since 0.22.0 the fallback of Where Listed at a guild trader: the button there opens the item's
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
---@return boolean shown
function Card.Show(itemLink, here)
    local key = type(itemLink) == "string" and StoreUtils.KeyOfLink(itemLink) or nil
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
    top[#top + 1] = GSL.TooltipUtils.FairLine(GSL.Tooltip.FairPrice(itemLink))
    top[#top + 1] = "Sells: " .. DealsUtils.TIER_WORDS[DealsUtils.Tier(GSL.Query.Pace(itemLink), now)]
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
            list[index] = Row(TooltipUtils.CardRow({ price = row.price, stack = row.stack, where = Finder.TraderLabel(row.trader), at = record and record.at or now, own = row.own, deal = row.deal,
                margin = row.margin }, GetTimeStamp()), index == 1 and header or nil)
        end
        if #list == 0 then
            list[1] = Row("None listed", header)
        elseif (summary.total or 0) > #list then
            list[#list + 1] = Row(string.format("and %s more, dearer", GSL.QueryUtils.Number(summary.total - #rows)))
        end
        local sales = GSL.Tooltip.LinesFor(itemLink)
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
    end))
    return true
end

---Where Listed on the row the cursor is on at a guild trader's search results: the item's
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
    if key and GSL.state.savedVars.wideScreen ~= false and GSL.Table and GSL.Table.OpenAtTrader then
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
    here[1] = string.format("Here: %s%s", GSL.QueryUtils.Number(price), stack > 1 and string.format(" for %s (%s each)", "x" .. GSL.QueryUtils.Number(stack), GSL.QueryUtils.Each(price / stack)) or "")
    for _, line in ipairs(GSL.Deals.TooltipLines(listing.itemLink) or {}) do
        here[#here + 1] = line
    end
    if not Card.Show(listing.itemLink, here) then
        Alert("Guild Sales Ledger: the item's card could not be shown here.")
    end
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
    local keybind = GSL.Scan.TraderKeybinds().ledger
    if keybind then
        local added = GSL.Deals.AddButtons({
            { name = "Where Listed", keybind = keybind, alignment = KEYBIND_STRIP_ALIGN_LEFT,
              visible = function() return GSL.Deals.SelectedListing() ~= nil and not GSL.Scan.IsScanning() and not GSL.Deals.IsTurning() end,
              callback = GSL.Guard("CardOfTraderRow", Card.OfTraderRow) },
        })
        GSL.Log("where listed: the button at a trader: %s", added and #added > 0 and table.concat(added, ", ") or "not added (taken already, or the results are not hooked)")
    end
end

GSL.Card = Card
