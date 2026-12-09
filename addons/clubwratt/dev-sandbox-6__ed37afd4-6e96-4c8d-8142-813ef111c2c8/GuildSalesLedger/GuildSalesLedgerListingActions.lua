-- GuildSalesLedgerListingActions.lua: the guild trader's Create Listing screen (gamepad).
--
-- Three additions to the game's own screen:
--   rows under Profit: the listing's price for one, and how that lies against the cheapest
--     listing seen, TSC Price Fetcher's average and the guilds' own;
--   a start price, set as the listing begins: so many percent under the cheapest listing of
--     another seller the ledger has seen (pages of search results, trader scans), or, where it
--     has seen none that is a guide, under the lower of TSC's average and the guilds' own;
--   buttons: the price for one a gold down or up, to the other of the two start prices, and (0.50.0) the bumpers: the
--     price a share of the Fair Price down or up, where TSC Price Fetcher's own bumpers are not there.
--
-- The screen ends in a sale, so nothing here wraps a game function: the hooks are
-- SecurePostHook (the game's calls stay on its own stack), and the buttons are appended to the
-- screen's own keybind group, which the game adds and removes with its other buttons (they are
-- gone while the price is being typed, as the game's are).
--
-- TSC Price Fetcher sets its own price (the average) 200 ms after a listing begins, where its
-- Auto List Average is on. That one price is replaced by the start price; whatever is set
-- afterwards, by a button of either add-on or by typing, stands.
--
-- The lean pass, 2026-12-07 (the owner: "the stuff that I'm using should just be the default for
-- now unless I ask for it to be configurable"): all of it is fixed on, as his console has it. The
-- settings Price for one when listing, Start price and Cheapest listing first were switches
-- through 0.37.3 and Percent under a slider; their guards went, with the branch that read the
-- start prices off the averages alone (Cheapest listing first off), and the percent is
-- GSL.Fixed.listPercent. Which start price a listing begins at is still the player's, set by the
-- screen's third button (savedVars.listQuick).
local GSL = GuildSalesLedger
local Query = GSL.Query
local QueryUtils = GSL.QueryUtils
local ListingUtils = GSL.ListingUtils

local Listing = {}

local ROW_TEMPLATE = "ZO_TradingHouse_CreateListing_PriceTemplate"   -- the game's own rows (Listing Fee, Profit)
-- (gsl-flowbuild, 2026-12-07: `wait`, `ahead`, `trend` and `now` are the item's flow at the price shown, Finder.FlowRows,
-- after the rows of before, which stay where they were. Through 0.50.1, with every row shown, the last of them lay below
-- the panel's foot, cut off: James, 2026-12-08, "I can't even read the stuff at the bottom right now". From gsl-ux every
-- row stands at ROW_PITCH, below.)
-- (gsl-ux2, 2026-12-08: `flip`, what he paid for what is listed and the flip it would make, after the price for one.)
local ROW_NAMES = { "mode", "each", "flip", "listed", "tsc", "guild", "wait", "ahead", "trend", "now" }
Listing.ROW_NAMES = ROW_NAMES
-- Every row of the screen, the game's four (Total Price, Listing Fee, House Cut, Profit) and the add-on's under them, one
-- pitch apart from the top of the panel (gsl-ux; James, 2026-12-08 about 00:40: "Above total price, there's a whole bunch
-- of space, so I think everything should be raised up. There's random spacing throughout the whole thing. I think all
-- the rows on the create listing page should have equal spacing, pretty much." and "I can't even read the stuff at the
-- bottom right now, and I have no way of scrolling down there on the left."). The game's XML
-- (tradinghouse_createlisting_gamepad.xml:29-67) puts Total Price 150 under the panel's top and 110 high, Listing Fee 35
-- under it, House Cut on it, its rail 60 under House Cut's top and Profit 35 under House Cut: row tops 150, 295, 345,
-- 430, the add-on's from 505, 50 apart; with nine of them the last ended at 955 of a panel about 625 high (the first
-- quadrant, 54 to 955 of 1080, less the header's 276: common/gamepad/gamepadquadrants.xml:139-143,
-- libraries/zo_gamepad/zo_gamepadlayoutconstants.lua:61-64, common/gamepad/genericheaders/genericheaders.lua:92-133), its Mask a Scroll that cuts off what lies below. Here: 4 + 9 rows from ROW_TOP at
-- ROW_PITCH, the last ending inside 625 (the figures below, ROW_PITCH). ROW_PITCH is under the template's 50 (each row is
-- 50 high, its words in its middle: ZO_TradingHouse_CreateListing_PriceTemplate, :3-13), so the boxes overlap by 6,
-- the words do not.
-- While a price is typed the game shows its price selector in Total Price's place (FocusPriceSelector,
-- tradinghouse_createlisting_gamepad.lua:233-241): its frame, the gold spinner's Highlight, reaches 60 above and below it
-- (gamepadtemplates.xml:343-348) and its digits' arrows 19 (currencyselector_gamepad.xml:23-38); the game's own layout
-- left it that room. Here the frame is drawn SELECTOR_FRAME_OUT round it, just round the arrows, its top at the panel's
-- top (ROW_TOP - SELECTOR_FRAME_OUT = 0), and while the selector is up the rows under it stand TYPING_ROOM lower, clear
-- of the frame (the selector at 20, its frame to 90, Listing Fee from 90): the last row then ends inside 625 too. (gsl-ux review R2: in this branch's first cut, rows from 10 at 46 apart, the frame lay over Listing Fee and House Cut.)
local ROW_HEIGHT_TEMPLATE = 50     -- the game's row template's (ZO_TradingHouse_CreateListing_PriceTemplate, :3-13)
-- (gsl-ux2, 2026-12-08: with the flip row, 4 + 10 rows at most. ROW_PITCH 40, so the last of 14 ends at 20 + 13 x 40 + 50
-- = 590 of 625; typing, Listing Fee at the frame's foot, 90, and the last at 90 + 12 x 40 + 50 = 620. The rows' boxes
-- now overlap by 10, their words centred in 50. Through 0.51.0 ROW_PITCH was 44 (13 rows, 598), and TYPING_ROOM was
-- reckoned as 2 x 20 + 50 - 44 = 46, which put Listing Fee 20 under the frame's foot while typing: 13 rows would have
-- ended at 644.)
local ROW_TOP = 20
local ROW_PITCH = 40
local SELECTOR_FRAME_OUT = 20
local TYPING_ROOM = ROW_HEIGHT_TEMPLATE + SELECTOR_FRAME_OUT - ROW_PITCH     -- 30: Listing Fee's top at the frame's foot (ROW_TOP + 50 + 20)
local ROW_HEIGHT = ROW_HEIGHT_TEMPLATE
local TSC_SETTLE_MS = 1000    -- TSC sets its price 200 ms after a listing begins

local state = "not set up yet"
local rows = nil            -- name -> { control, descriptor, amount } once made; false where making them failed
local rowsShown = nil       -- which rows the anchors were last set for
local current = nil         -- the listing being made
local applying = false      -- this add-on is setting the price
local buttonsAppended = false

local function S()
    return GSL.state.savedVars
end

local function Screen()
    local screen = rawget(_G, "TRADING_HOUSE_CREATE_LISTING_GAMEPAD")
    return type(screen) == "table" and screen or nil
end

local function SceneShowing()
    local scene = rawget(_G, "TRADING_HOUSE_CREATE_LISTING_GAMEPAD_SCENE")
    return scene ~= nil and scene:IsShowing()
end

---The listing starts from one of its two prices: `start`, `base` and `skipped` are that one's.
---@param listing GuildSalesLedgerListing
---@param mode "fair"|"quick"
local function UseMode(listing, mode)
    local of = listing[mode]
    listing.mode, listing.start, listing.base, listing.skipped = mode, of.start, of.base, of.skipped
end

---@return boolean the listing's two start prices come to the same: its Quick Sell is no lower than its Fair Price
local function StartsSame()
    return current ~= nil and current.fair.start ~= nil and current.fair.start == current.quick.start
end

---What is being listed, its averages and the price it starts at.
---@param link string the item being listed
---@param stack integer how many
---@return GuildSalesLedgerListing
function Listing.Describe(link, stack)
    stack = math.max(1, tonumber(stack) or 1)
    local tsc = GSL.Tooltip.TscPrice(link)
    local guild, guildSales = Query.GuildAverage(link)
    local percent = GSL.Fixed.listPercent
    -- Two start prices, and the player's pick of them (MarketUtils): the Fair Price, under what
    -- the item goes for, and the Quick Sell, under the cheapest listing out there.
    local market = GSL.Market.For(link)
    local all = GSL.Market.Everywhere(link)
    -- And what listings of it at other traders probably sold for (0.31.0, GoneActions).
    local key = GSL.Item.HeldKeyOfLink(link, true)     -- (the item resolver's: a craft bag's link names the entry the scans hold)
    local went = key and GSL.Gone and GSL.Gone.Figure(key) or nil
    -- (2026-12-06, part C; the user, 2026-12-06: "Everywhere throughout our add-on should definitely be
    -- using the same prices, whether it's the fair price or the lowest price".) The Fair Price is THE
    -- price, the Market's row's (Finder.ItemPrice: the index's where it is in hand, else one item's read
    -- of the scans kept). The Quick Sell stays its own named thing, the price to beat (MarketUtils.Beat:
    -- a bargain, a listing out of line with the rest, or one over the average up a day are no price to
    -- beat), cut from the same current listings the Fair Price is made of. The lowest price is the one
    -- lowest, the cheapest listing of another seller in the scans kept, with when it was seen. Through
    -- part B the screen had its own rule (MarketUtils.FairBase: the third cheapest under the average of
    -- scans of 7 days and pages seen in 2 hours, its fence, its averages by the link) and said 704 where
    -- the Market said 510, 867 where it said 320, 700 where it was blank. What goes: that crowd rule,
    -- the 7 days and the pages seen for the two prices (the pages and this store's scan still make the
    -- log's words and the median); the fence stays, for the price to beat only, being its own rule of
    -- what is out of line.
    local fairBase, fairFrom, fairSkipped, quickBase, quickFrom, quickSkipped, beat = nil, nil, 0, nil, nil, 0, nil
    local lowest, lowestSeen = nil, nil
    local Finder = GSL.Finder
    local text = Finder and Finder.ItemPrice and Finder.TextOfLink(link) or nil
    if text then
        local one = Finder.ItemPrice(text)
        local read = one.prices and one or Finder.ReadItem(text, one.clock)
        fairBase = one.price
        if one.how == "average" and one.anchored then
            -- The median of its known sales is the price (sales first, 2026-12-06): its base is "Sales".
            -- (The merge of 0.35.0 into sales-first, gap 2 of the sales-first report: until then the base
            -- was named by MarketUtils.Reference, "TSC" or "Guild", where the anchor was the figure.)
            fairFrom = "sales"
        elseif one.how == "average" then
            -- (TSC's figure set aside, sales-first part 2: no base is named by it, and where it alone
            -- prices the item the base is the Market's price, which that is. Gap 2, as above.)
            local _reference, named = GSL.MarketUtils.Reference((not one.tscAside) and tsc or nil, guild, guildSales, went)
            fairFrom = named or (one.tscAside and "market") or "tsc"
        elseif one.how then
            fairFrom = "market"
        end
        local passed
        beat, passed = GSL.MarketUtils.Beat(read.prices, one.average or read.average, #read.prices, read.times, GetTimeStamp())
        quickSkipped = passed
        if beat and (not fairBase or beat < fairBase) then
            quickBase, quickFrom = beat, "listed"
        else
            quickBase, quickFrom, quickSkipped = fairBase, fairFrom, 0
        end
        lowest, lowestSeen = one.lo, one.loSeen
    else
        -- (TSC's figure of any kind by the key, with no read to say more, is no base: live-price part 2. Until then counted.)
        local trusted = tsc
        if tsc and key and GSL.FinderUtils and GSL.FinderUtils.TscPart(key, tsc, nil) then
            trusted = nil
        end
        fairBase, fairFrom, fairSkipped = GSL.MarketUtils.FairBase(all, trusted, guild, guildSales, went)
        quickBase, quickFrom, quickSkipped, beat = GSL.MarketUtils.QuickBase(all, trusted, guild, guildSales, GetTimeStamp(), went)
        lowest = beat or all and all.prices[1] or nil
    end
    local spread = market and #market.prices >= market.listings and GSL.MarketUtils.Spread(market.prices) or nil
    -- (0.50.0: from 100 for one a start price ends in 9, ListingUtils.Nine.)
    local function Start(figure)
        return figure and ListingUtils.Total(ListingUtils.Nine(ListingUtils.StartEach(figure, percent)), stack) or nil
    end
    local described = {
        link = link,
        piece = GSL.Item.IsPiece(link),
        stack = stack,
        tsc = tsc,
        guild = guild,
        guildSales = guildSales,
        percent = percent,
        market = market,
        everywhere = all,
        -- The listings' own middle.
        median = spread and spread.median or nil,
        fair = { base = fairFrom, start = Start(fairBase), skipped = fairSkipped },
        quick = { base = quickFrom, start = Start(quickBase), skipped = quickSkipped },
        -- The two prices for one before the percentage comes off (for the log and the checks).
        fairEach = fairBase,
        quickEach = quickBase,
        -- The listing the rows compare with: the one lowest price and when it was seen (2026-12-06, part C;
        -- through part B the cheapest that is a price to beat, or the cheapest seen where none is).
        listed = lowest,
        lowest = lowest,
        lowestSeen = lowestSeen,
        beganMs = GetGameTimeMilliseconds(),
    }
    UseMode(described, S().listQuick == true and "quick" or "fair")
    return described
end

---What is being listed on the game's Create Listing screen (Listing.Describe).
---@param screen table the game's Create Listing screen, after SetupListing
---@return GuildSalesLedgerListing|nil
local function Describe(screen)
    local bag, index = screen.itemBag, screen.itemIndex
    if bag == nil or index == nil then
        return nil
    end
    local link = GetItemLink(bag, index)
    if type(link) ~= "string" or link == "" then
        return nil
    end
    local stack = screen.selectedData and tonumber(screen.selectedData.stackCount) or tonumber((GetSlotStackSize(bag, index))) or 1
    return Listing.Describe(link, stack)
end

---What he paid for the units about to be listed, from his trades journal, by the journal's own matching (MatchUtils.Next:
---his own sales and running listings of the item take the oldest purchases' units first, and this listing comes after
---them), read once as a listing begins: a button press, reading his records of the one item (Trades.RecordsOf decodes
---only its records). None where the journal holds no purchase of it with units left.
---@param link string
---@param stack integer
---@return table|nil { units: the units covered, cost: what they cost }
function Listing.FlipBasis(link, stack)
    local Trades, MatchUtils = GSL.Trades, GSL.MatchUtils
    local key = GSL.Item and GSL.Item.KeyOfLink(link) or nil
    if not (key and Trades and Trades.Ready() and MatchUtils) then
        return nil
    end
    local records = Trades.RecordsOf(key)
    if #records.bought == 0 then
        return nil
    end
    local now = GetTimeStamp()
    local purchases, sales, listings = MatchUtils.NewColumns(), MatchUtils.NewColumns(), MatchUtils.NewColumns()
    for _, r in ipairs(records.bought) do MatchUtils.Add(purchases, key, r.units, r.price, r.time) end
    for _, r in ipairs(records.sold) do MatchUtils.Add(sales, key, r.units, r.price, r.time) end
    local listed = GSL.Store and GSL.Store.Listed and GSL.Store.Listed() or nil
    local all = MatchUtils.Listings(listed and listed.guilds or nil, now)
    for index = 1, all.n do
        if all.key[index] == key then MatchUtils.Add(listings, key, all.units[index], all.price[index], all.time[index]) end
    end
    local took, spent = MatchUtils.Next(purchases, sales, listings, key, stack, now, GSL.DealsUtils.DEFAULT_KEEP_SHARE, Trades.HeldOf)
    if took <= 0 then
        return nil
    end
    return { units = took, cost = QueryUtils.Round(spent) }
end

---Three rows of the game's own template, 390 wide: a label on the left, a figure on the right.
---The texts are kept short so the two never meet.
---@param screen table
---@return table
local function MakeRows(screen)
    local profit = screen.listingProfitControl
    local parent = profit:GetParent() or screen.control
    local made = {}
    for _, name in ipairs(ROW_NAMES) do
        local control = CreateControlFromVirtual("GuildSalesLedger_Listing_" .. name, parent, ROW_TEMPLATE)
        made[name] = { control = control, descriptor = control:GetNamedChild("DescriptorLabel"), amount = control:GetNamedChild("AmountLabel") }
        control:SetHidden(true)
    end
    GSL.Log("listing: rows made under Profit")
    return made
end

---The game's own rows at the one pitch from the panel's top (above, ROW_PITCH), once, as the add-on's rows are made:
---Total Price made one row's height with its figure in the middle as the others have it (its XML: 110 high, the figure
---30 from its top, :33-45), the price selector (shown in its place while a price is typed, FocusPriceSelector) on it,
---Listing Fee, House Cut and Profit under it, the rail midway between House Cut and Profit.
---@param screen table
local laidOut = false     -- LayOutGame has run
local function LayOutGame(screen)
    local price, fee, cut, profit = screen.listingPriceControl, screen.listingFeeControl, screen.listingHouseCutControl, screen.listingProfitControl
    local container = profit:GetParent()
    price:ClearAnchors()
    price:SetAnchor(TOP, container, TOP, 0, ROW_TOP)
    price:SetHeight(ROW_HEIGHT)
    local amount = screen.listingPriceAmountLabel
    amount:ClearAnchors()
    amount:SetAnchor(RIGHT, price, RIGHT, 0, 0)
    local selector = screen.priceSelectorControl
    if selector then
        selector:ClearAnchors()
        selector:SetAnchor(TOP, price, TOP, 0, 0)
        local highlight = selector:GetNamedChild("Highlight")
        if highlight then
            -- (The anchor points as the game numbers them, TOPLEFT 3 and BOTTOMRIGHT 12.)
            local topLeft, bottomRight = rawget(_G, "TOPLEFT") or 3, rawget(_G, "BOTTOMRIGHT") or 12
            highlight:ClearAnchors()
            highlight:SetAnchor(topLeft, selector, topLeft, 0, -SELECTOR_FRAME_OUT)
            highlight:SetAnchor(bottomRight, selector, bottomRight, 0, SELECTOR_FRAME_OUT)
        end
    end
    local above = price
    for _, row in ipairs({ fee, cut, profit }) do
        row:ClearAnchors()
        row:SetAnchor(TOP, above, TOP, 0, ROW_PITCH)
        above = row
    end
    -- The rail above Profit is hidden (gsl-ux2; James, 2026-12-08 about 02:20: "I want you to remove the bar above
    -- profit"). It is the XML's divider (tradinghouse_createlisting_gamepad.xml:57-60), no row: the pitch is unchanged.
    local rail = container:GetNamedChild("Rail")
    if rail then
        rail:SetHidden(true)
    end
    laidOut = true
    local height = container:GetHeight()
    GSL.Log("listing: rows laid out %d apart from %d under the header; the panel is %s high, %d rows at most end at %d (%d while a price is typed)",
        ROW_PITCH, ROW_TOP, type(height) == "number" and string.format("%.0f", height) or "?", 4 + #ROW_NAMES,
        ROW_TOP + (3 + #ROW_NAMES) * ROW_PITCH + ROW_HEIGHT, ROW_TOP + (3 + #ROW_NAMES) * ROW_PITCH + ROW_HEIGHT + TYPING_ROOM)
end

---The rows under the price selector stand clear of its frame while it is up (above: TYPING_ROOM), at the one pitch
---again once it is away: Listing Fee, which the rest hang from, moved.
---@param screen table
---@param typing boolean
local function MakeRoom(screen, typing)
    if not laidOut then
        return
    end
    local fee = screen.listingFeeControl
    fee:ClearAnchors()
    fee:SetAnchor(TOP, screen.listingPriceControl, TOP, 0, ROW_PITCH + (typing and TYPING_ROOM or 0))
end

---Show the rows that have something to say, under Profit at the one pitch (ROW_PITCH).
---@param screen table
---@param texts table name -> { descriptor, amount } for the rows to show
local function ShowRows(screen, texts)
    local shown = {}
    for _, name in ipairs(ROW_NAMES) do
        local row, text = rows[name], texts[name]
        row.control:SetHidden(text == nil)
        if text then
            row.descriptor:SetText(text[1])
            row.amount:SetText(text[2])
            shown[#shown + 1] = name
        end
    end
    local pattern = table.concat(shown, ",")
    if pattern ~= rowsShown then
        rowsShown = pattern
        local above = screen.listingProfitControl
        for _, name in ipairs(shown) do
            local control = rows[name].control
            control:ClearAnchors()
            control:SetAnchor(TOP, above, TOP, 0, ROW_PITCH)
            above = control
        end
    end
end

---A tone of ListingUtils' palette as the game's colour: cost the game's error red (ZO_ERROR_COLOR, an interface colour,
---libraries/globals/defaultcolordefs.lua:306), gain the deals' gold the Market's Profit column paints a gain in
---(DealsUtils.DEAL_COLOR), ahead the green of the game's item qualities the tables use (TableUtils.ACCENT_COLOR).
---@param tone string|nil
---@return number[]|nil { r, g, b }
local function ToneColor(tone)
    if tone == ListingUtils.TONES.cost then
        local red = rawget(_G, "ZO_ERROR_COLOR")
        if type(red) == "table" and type(red.UnpackRGB) == "function" then
            return { red:UnpackRGB() }
        end
        return { 1, 0.25, 0.25 }
    elseif tone == ListingUtils.TONES.gain then
        return GSL.DealsUtils.DEAL_COLOR
    elseif tone == ListingUtils.TONES.ahead then
        return GSL.TableUtils.ACCENT_COLOR.green
    end
    return nil
end

---Text in a tone's colour, as inline markup (the trend's arrows are coloured so too); as it is with no tone.
local function Toned(text, tone)
    local color = ToneColor(tone)
    return color and GSL.TableUtils.Paint(text, color) or text
end
Listing.Toned = Toned

---@param screen table
---@param price number the price shown, a typed one not yet accepted included
local function RefreshRows(screen, price)
    if rows == false then
        return
    end
    local on = current ~= nil
    if not rows then
        if not on or not screen.isInitialized or not screen.listingProfitControl then
            return
        end
        local ok, made = GSL.SafeCall("ListingRows", MakeRows, screen)
        rows = ok and made or false
        if not rows then
            state = "the rows could not be made: buttons and start price only"
            return
        end
        GSL.SafeCall("ListingLayout", LayOutGame, screen)
    end
    local texts = {}
    if on then
        local each = ListingUtils.Each(price, current.stack)
        if current.start then
            -- Which of the two start prices this listing is on, and what that is under; once the price shown is another
            -- (a bumper, a step, a typed price), how it lies against the Fair Price instead.
            local under = ListingUtils.UnderLabel(current.mode, current.percent, current.base, StartsSame())
            if price ~= current.start and current.fairEach then
                under = ListingUtils.AgainstFair(each, current.fairEach)
            end
            texts.mode = { ListingUtils.MODE_LABELS[current.mode], under }
        end
        if current.stack > 1 then
            texts.each = { "Price for one", ListingUtils.EachText(price, current.stack) }
        end
        if current.flip then
            -- What he paid and the flip (gsl-ux2; James, 2026-12-08 about 02:20: "I'm also thinking it could be useful to
            -- show the price that we bought it at (if applicable) so that you can display the flip profit as well if
            -- that's possible."): what the listing brings after the fee and the cut (the game's own reckoning,
            -- GetTradingHousePostPriceInfo, as its Profit row), its share for the units a purchase covers, less what they
            -- cost; the price for one he paid, and for the units covered where more than one. Every price shown.
            local flip = current.flip
            local _fee, _cut, brings = GetTradingHousePostPriceInfo(price)
            local share = flip.units >= current.stack and brings or QueryUtils.Round(brings * flip.units / current.stack)
            local paid = "bought " .. QueryUtils.Each(flip.cost / flip.units) .. (flip.units > 1 and (" (" .. QueryUtils.Gold(flip.cost) .. ")") or "")
            local text, tone = ListingUtils.Signed(share - flip.cost)
            texts.flip = { (flip.units < current.stack and string.format("Flip on %d of %d, ", flip.units, current.stack) or "Flip, ") .. paid, Toned(text, tone) }
        end
        if current.listed then
            -- (The one lowest price, with when it was seen: 2026-12-06, part C.)
            local when = current.lowestSeen and (" " .. QueryUtils.Ago(math.max(0, GetTimeStamp() - current.lowestSeen))) or ""
            -- (gsl-ux2: green where his price for one stands first in line, at or under it: the palette's `ahead`.)
            local against = ListingUtils.Against(each, current.listed)
            texts.listed = { "Low Price " .. QueryUtils.Each(current.listed) .. when, against and Toned(against, each <= current.listed and ListingUtils.TONES.ahead or nil) }
        end
        if current.tsc then
            -- (gsl-close, 2026-12-07, the values audit's V8 and V4: the rows are headed as every other surface names the
            -- two figures, Low Price and TSC Price; "Lowest" and "TSC avg" through 0.40.0. The TSC figure itself is still
            -- the one the start price is worked from (Tooltip.TscPrice, Listing.Describe), so "3% Under TSC" above and
            -- this row never disagree; where an item's two TSC averages differ it is not the tooltip's (Tooltip.TscShown).)
            texts.tsc = { "TSC Price " .. QueryUtils.Each(current.tsc), ListingUtils.Against(each, current.tsc) }
        end
        if current.guild then
            texts.guild = { "Guild avg " .. QueryUtils.Each(current.guild), ListingUtils.Against(each, current.guild) }
        end
        if current.flow then
            -- (gsl-flowbuild, 2026-12-07: the wait at this price, those ahead of it, the price's trend. Worked from the flow in hand.)
            for name, text in pairs(GSL.Finder.FlowRows(current.flow, each)) do
                texts[name] = text
            end
        end
    end
    ShowRows(screen, texts)
end

---The game's Listing Fee, House Cut and Profit with their signs and colours, written over the figures the game has just
---written (its SetListingPrice, every price shown, a typed one included: tradinghouse_createlisting_gamepad.lua:267-286):
---the fee and the cut as costs, the profit as a gain, each by the one writer of signed gold and then the game's gold icon
---as its own currency labels end (ZO_CurrencyControl_FormatCurrencyAndAppendIcon, currency.lua:204-219). (gsl-ux2;
---James, 2026-12-08 about 02:20: "Listing fee should be a negative red number, house cut should be a negative red number,
---and profit should be a plus gold number.") A price the game refuses (validPrice false: the fee is more than the
---character carries) keeps the game's own figures in its error colour, which is the warning.
---@param screen table
local function SignGame(screen)
    if screen.validPrice == false or type(screen.listingFee) ~= "number" then
        return
    end
    local iconOf = rawget(_G, "ZO_Currency_GetGamepadFormattedCurrencyIcon")
    local icon = iconOf and rawget(_G, "CURT_MONEY") ~= nil and iconOf(CURT_MONEY) or ""
    for _, one in ipairs({ { screen.listingFeeAmountLabel, -screen.listingFee }, { screen.listingHouseCutAmountLabel, -(screen.tradingHouseCut or 0) },
        { screen.listingProfitAmountLabel, screen.profit or 0 } }) do
        local label = one[1]
        if label then
            local text, tone = ListingUtils.Signed(one[2])
            label:SetText(Toned(text, tone) .. (icon ~= "" and (" " .. icon) or ""))
        end
    end
end

---Set the listing's price as this add-on's doing.
---@param screen table
---@param price integer
local function Apply(screen, price)
    local limit = rawget(_G, "MAX_PLAYER_CURRENCY")
    if type(limit) == "number" then
        price = math.min(price, limit)
    end
    applying = true
    if screen.isInitialized and SceneShowing() then
        screen:SetListingPrice(price)
    else
        -- Not on screen yet: the screen sets the price it holds as it shows.
        screen.listingPrice = price
    end
    applying = false
end

---After the game's ZO_TradingHouse_CreateListing_Gamepad_BeginCreateListing(selectedData, bag, index, listingPrice).
local function OnBegin(_selectedData, _bag, _index, gamePrice)
    current = nil
    local screen = Screen()
    if not screen then
        return
    end
    current = Describe(screen)
    if current then
        local ok, basis = GSL.SafeCall("ListingFlip", Listing.FlipBasis, current.link, current.stack)
        current.flip = ok and basis or nil
    end
    -- (gsl-flowbuild, 2026-12-07: the item's flow, read once as its listing begins; its rows follow every price shown.)
    local begun = current
    if begun and GSL.Finder and GSL.Finder.FlowOfLink then
        GSL.Finder.FlowOfLink(begun.link, function(flow)
            if current == begun then
                begun.flow = flow
                RefreshRows(screen, tonumber(screen.listingPrice) or 0)
            end
        end)
    end
    local starts = current ~= nil and current.start ~= nil
    if current then
        GSL.Count("listings")
        local market = current.market
        GSL.Log("listing x%d of %s%s: the game's price %s, TSC average %s, guild average %s (%d sale(s)), %s; %s", current.stack, current.link,
            current.piece and " (a set piece: every trait and quality counts)" or "", tostring(gamePrice), tostring(current.tsc),
            current.guild and QueryUtils.Each(current.guild) or "none", current.guildSales,
            market and GSL.Fmt("listed from %s by others (%d listing(s), %s, %s%s%s%s%s)", QueryUtils.Each(market.prices[1]), market.listings,
                market.source == "seen" and "pages seen here" or market.source == "scan" and "this trader's scan" or "other traders",
                QueryUtils.Ago(GetTimeStamp() - market.at), current.median and GSL.Fmt(", their median %s", QueryUtils.Each(current.median)) or "",
                (current.skipped or 0) > 0 and GSL.Fmt(", the %d cheapest out of line with the rest and passed over", current.skipped) or "",
                (market.times[1] or 0) > 0 and GSL.Fmt(", the cheapest put up %s", QueryUtils.Ago(math.max(0, GetTimeStamp() - market.times[1]))) or "",
                current.everywhere and GSL.Fmt("; %d over every trader known", current.everywhere.listings) or "") or "no listing of others seen",
            starts and GSL.Fmt("starts at %d, %s for one (%s: %s%% under %s; %s would be %s)", current.start, ListingUtils.EachText(current.start, current.stack),
                ListingUtils.MODE_LABELS[current.mode], tostring(current.percent), ListingUtils.BaseText(current.base), ListingUtils.MODE_LABELS[ListingUtils.OtherMode(current.mode)],
                tostring(current[ListingUtils.OtherMode(current.mode)].start)) or "no start price set")
    end
    if starts then
        -- TSC's own price for this listing, should it come: what TSC's own GetPrice gives, times the stack (asked of
        -- TSC itself, never the Ledger's reading of the item: the release gate's review of gsl-tsc, R1).
        local tscOwn = GSL.Tooltip.TscAutoPrice(current.link)
        current.tscAuto = tscOwn and tscOwn * current.stack or nil
        Apply(screen, current.start)
    elseif screen.isInitialized and SceneShowing() then
        -- On screen already, at the game's price: the rows and buttons there are the last listing's.
        RefreshRows(screen, tonumber(screen.listingPrice) or 0)
        KEYBIND_STRIP:UpdateKeybindButtonGroup(screen.keybindStripDescriptor)
    end
end

---After the screen's SetListingPrice(price, isPreview): every change of the price shown.
local function OnPrice(screen, price, isPreview)
    if screen ~= Screen() or type(price) ~= "number" then
        return
    end
    if current and current.tscAuto and not isPreview and not applying and price ~= current.start then
        local tscAuto = current.tscAuto
        current.tscAuto = nil
        if math.abs(price - tscAuto) < 1 and GetGameTimeMilliseconds() - current.beganMs <= TSC_SETTLE_MS then
            GSL.Count("tscPricesReplaced")
            GSL.Log("listing: TSC's price %s replaced by the start price %d", tostring(price), current.start)
            Apply(screen, current.start)
            return
        end
    end
    GSL.SafeCall("ListingSigns", SignGame, screen)
    RefreshRows(screen, price)
end

local function CanStep()
    return current ~= nil and current.stack > 1
end

---@return boolean the listing has a start price, the one it is on or the other: the third button leads to it
local function HasStart()
    return current ~= nil and (current.start ~= nil or current[ListingUtils.OtherMode(current.mode)].start ~= nil)
end

---@param direction integer -1 or 1
local function Step(direction)
    local screen = Screen()
    if not screen or not CanStep() then
        return
    end
    current.tscAuto = nil
    Apply(screen, ListingUtils.Step(tonumber(screen.listingPrice) or 0, current.stack, direction))
end

---@return boolean the bumpers are this add-on's: a listing is being made, and TSC Price Fetcher, whose own bumpers sit
---on the same two buttons where it is on, is not
local function CanBump()
    return current ~= nil and rawget(_G, "TSCPriceFetcher_BumpUp") == nil
end

---A bumper: the price a share of the listing's Fair Price down or up (ListingUtils.Bump); with no Fair Price, of the
---price to beat, else of the price shown.
---@param direction integer -1 or 1
local function Bump(direction)
    local screen = Screen()
    if not screen or not CanBump() then
        return
    end
    current.tscAuto = nil
    local price = tonumber(screen.listingPrice) or 0
    local bumped = ListingUtils.Bump(price, current.stack, direction, current.fairEach or current.quickEach, GSL.Fixed.listBumpPercent)
    GSL.Count("listingBumps")
    Apply(screen, bumped)
end

---The third button's name: the other start price with what it comes to for one ("Quick Sell 4,924",
---then "Fair Price 5,419"); where the other has no price, what this one is under ("3% Under TSC": back to it).
---(2026-12-07; the owner: "when I list an item and I toggle between 3% under fair price and quick sell, it
---doesn't ever go back, I don't think. The second time I try to list and I click the triangle, it does nothing,
---and I can't tell which one I'm on. I think it's like I'm stuck on 3% under fair price, and that there is no
---quick sell." Through 0.40.6 the button went to the other start price only where the two differed. Where
---nothing was listed under the Fair Price, 20 of the 77 items his log has a listing of, the Quick Sell came to
---the same price and the button read what the start was under, "3% Under Fair Price", and led back to it: a
---press changed nothing on screen, and the first row kept the pick of the listing before, "Quick Sell" beside
---"3% Under Fair Price". Now a press always goes to the other of the two and the first row says which one the
---listing is on; a Quick Sell that is no lower says "Same As Fair Price".)
---@return string
local function StartButtonName()
    if not current then
        return ListingUtils.StartLabel(0, "guild")
    end
    local mode = ListingUtils.OtherMode(current.mode)
    local other = current[mode]
    if other.start then
        return GSL.Fmt("%s %s", ListingUtils.MODE_LABELS[mode], QueryUtils.Each(ListingUtils.Each(other.start, current.stack)))
    end
    return ListingUtils.StartLabel(current.percent, current.base)
end

---The third button: to the other start price, which is the one the next listing begins at
---too; where the other has no price, back to this one.
local function ToStart()
    local screen = Screen()
    if not screen or not HasStart() then
        return
    end
    local mode = ListingUtils.OtherMode(current.mode)
    if current[mode].start then
        S().listQuick = mode == "quick"
        UseMode(current, mode)
        GSL.Count("listingModeSwitched")
        GSL.Log("listing: %s picked: %d, %s for one (%s)", ListingUtils.MODE_LABELS[mode], current.start, ListingUtils.EachText(current.start, current.stack),
            mode == "quick" and StartsSame() and "the same as the Fair Price"
                or GSL.Fmt("%s%% under %s", tostring(current.percent), ListingUtils.BaseText(current.base)))
    end
    current.tscAuto = nil
    Apply(screen, current.start)
    RefreshRows(screen, current.start)
    if screen.keybindStripDescriptor then
        KEYBIND_STRIP:UpdateKeybindButtonGroup(screen.keybindStripDescriptor)
    end
end

---The buttons, appended once to the screen's own group (after the screen's InitializeKeybindStripDescriptors).
---@param screen table
local function AppendButtons(screen)
    local group = screen.keybindStripDescriptor
    if buttonsAppended or type(group) ~= "table" then
        return
    end
    buttonsAppended = true
    local buttons = {
        { name = "-1 Each", keybind = "UI_SHORTCUT_LEFT_STICK", visible = CanStep, callback = GSL.Guard("ListingDown", function() Step(-1) end) },
        { name = "+1 Each", keybind = "UI_SHORTCUT_RIGHT_STICK", visible = CanStep, callback = GSL.Guard("ListingUp", function() Step(1) end) },
        { name = StartButtonName, keybind = "UI_SHORTCUT_TERTIARY", visible = HasStart, callback = GSL.Guard("ListingStart", ToStart) },
    }
    -- (0.50.0) The bumpers, where TSC Price Fetcher's own are not: it puts its bumpers on the same two buttons in a
    -- group of its own, and two buttons on one key, shown or not, are a duplicate the strip reports each time the
    -- screen shows and may drop one of (zo_keybindstrip.lua:322-345; the gate review of 0.50.0, N1). Every add-on has
    -- loaded by the screen's first showing, when this runs. The names are made once: the share is fixed.
    if rawget(_G, "TSCPriceFetcher_BumpUp") == nil then
        buttons[#buttons + 1] = { name = GSL.Fmt("-%d%%", GSL.Fixed.listBumpPercent), keybind = "UI_SHORTCUT_LEFT_SHOULDER", visible = CanBump, callback = GSL.Guard("ListingBumpDown", function() Bump(-1) end) }
        buttons[#buttons + 1] = { name = GSL.Fmt("+%d%%", GSL.Fixed.listBumpPercent), keybind = "UI_SHORTCUT_RIGHT_SHOULDER", visible = CanBump, callback = GSL.Guard("ListingBumpUp", function() Bump(1) end) }
    end
    local taken, added, skipped = {}, {}, {}
    for _, descriptor in ipairs(group) do
        if descriptor.keybind then
            taken[descriptor.keybind] = true
        end
    end
    -- A group already on the strip is taken off while it grows, so the strip sees the new buttons.
    local onStrip = KEYBIND_STRIP.HasKeybindButtonGroup and KEYBIND_STRIP:HasKeybindButtonGroup(group) and SceneShowing()
    if onStrip then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(group)
    end
    for _, descriptor in ipairs(buttons) do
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
    state = GSL.Fmt("on the Create Listing screen; buttons %s%s", #added > 0 and table.concat(added, ", ") or "none",
        #skipped > 0 and (" (taken by the game: " .. table.concat(skipped, ", ") .. ")") or "")
    GSL.Log("listing: %s", state)
end

---Hook the Create Listing screen, once.
---@return boolean hooked
function Listing.Initialize()
    local class = rawget(_G, "ZO_GamepadTradingHouse_CreateListing")
    if type(rawget(_G, "SecurePostHook")) ~= "function" then
        state = "no SecurePostHook on this client: no listing helper"
        return false
    end
    if type(class) ~= "table" or type(class.SetListingPrice) ~= "function" or type(class.InitializeKeybindStripDescriptors) ~= "function"
        or type(rawget(_G, "ZO_TradingHouse_CreateListing_Gamepad_BeginCreateListing")) ~= "function" then
        state = "the gamepad Create Listing screen is not there: no listing helper"
        return false
    end
    SecurePostHook(_G, "ZO_TradingHouse_CreateListing_Gamepad_BeginCreateListing", GSL.Guard("ListingBegin", OnBegin))
    SecurePostHook(class, "SetListingPrice", GSL.Guard("ListingPrice", OnPrice))
    SecurePostHook(class, "InitializeKeybindStripDescriptors", GSL.Guard("ListingButtons", AppendButtons))
    if type(class.FocusPriceSelector) == "function" and type(class.UnfocusPriceSelector) == "function" then
        SecurePostHook(class, "FocusPriceSelector", GSL.Guard("ListingTyping", function(screen) MakeRoom(screen, true) end))
        SecurePostHook(class, "UnfocusPriceSelector", GSL.Guard("ListingTyped", function(screen) MakeRoom(screen, false) end))
    end
    state = "waiting for the Create Listing screen's first showing"
    local screen = Screen()
    if screen and screen.isInitialized then
        GSL.SafeCall("ListingButtons", AppendButtons, screen)
    end
    return true
end

---The listing being made, for tests and /gsl status.
---@return GuildSalesLedgerListing|nil
function Listing.Current()
    return current
end

---@return string
function Listing.StateText()
    return state
end

GSL.Listing = Listing

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("ListingActions")
end
