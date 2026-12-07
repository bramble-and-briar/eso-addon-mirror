-- GuildSalesLedgerListingActions.lua: the guild trader's Create Listing screen (gamepad).
--
-- Three additions to the game's own screen:
--   rows under Profit: the listing's price for one, and how that lies against the cheapest
--     listing seen, TSC Price Fetcher's average and the guilds' own;
--   a start price, set as the listing begins: so many percent under the cheapest listing of
--     another seller the ledger has seen (pages of search results, trader scans), or, where it
--     has seen none that is a guide, under the lower of TSC's average and the guilds' own;
--   buttons: the price for one a gold down or up, and back to the start price.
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
-- after the rows of before, which stay where they were. NOT SEEN ON A CONSOLE: with every row shown there are nine of 50
-- under Profit, and whether the last of them clear the screen's foot is not known.)
local ROW_NAMES = { "mode", "each", "listed", "tsc", "guild", "wait", "ahead", "trend", "now" }
local ROW_GAP = 25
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
    local key = GSL.StoreUtils.KeyOfLink(link)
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
    local function Start(figure)
        return figure and ListingUtils.Total(ListingUtils.StartEach(figure, percent), stack) or nil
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

---Show the rows that have something to say, stacked under Profit without gaps.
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
        local above, gap = screen.listingProfitControl, ROW_GAP
        for _, name in ipairs(shown) do
            local control = rows[name].control
            control:ClearAnchors()
            control:SetAnchor(TOP, above, BOTTOM, 0, gap)
            above, gap = control, 0
        end
    end
end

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
    end
    local texts = {}
    if on then
        local each = ListingUtils.Each(price, current.stack)
        if current.start then
            -- Which of the two start prices this listing began at, and what that is under.
            texts.mode = { ListingUtils.MODE_LABELS[current.mode], ListingUtils.StartLabel(current.percent, current.base) }
        end
        if current.stack > 1 then
            texts.each = { "Price for one", ListingUtils.EachText(price, current.stack) }
        end
        if current.listed then
            -- (The one lowest price, with when it was seen: 2026-12-06, part C.)
            local when = current.lowestSeen and (" " .. QueryUtils.Ago(math.max(0, GetTimeStamp() - current.lowestSeen))) or ""
            texts.listed = { "Low Price " .. QueryUtils.Each(current.listed) .. when, ListingUtils.Against(each, current.listed) }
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
        -- TSC's own price for this listing, should it come: its average times the stack.
        local tscOwn = GSL.Tooltip.TscOwnPrice(current.link)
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
    RefreshRows(screen, price)
end

local function CanStep()
    return current ~= nil and current.stack > 1
end

local function HasStart()
    return current ~= nil and current.start ~= nil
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

---@return boolean the two start prices differ: the third button goes from the one to the other
local function ModesDiffer()
    return current ~= nil and current.fair.start ~= nil and current.quick.start ~= nil and current.fair.start ~= current.quick.start
end

---The third button's name: the other start price where there is one ("Quick Sell 4,924", the
---price for one), else what the start price is under ("3% Under TSC": back to it).
---@return string
local function StartButtonName()
    if not current then
        return ListingUtils.StartLabel(0, "guild")
    end
    if ModesDiffer() then
        local other = ListingUtils.OtherMode(current.mode)
        return GSL.Fmt("%s %s", ListingUtils.MODE_LABELS[other], QueryUtils.Each(ListingUtils.Each(current[other].start, current.stack)))
    end
    return ListingUtils.StartLabel(current.percent, current.base)
end

---The third button: to the other start price, which is the one the next listing begins at
---too; with one start price, back to it.
local function ToStart()
    local screen = Screen()
    if not screen or not HasStart() then
        return
    end
    if ModesDiffer() then
        local mode = ListingUtils.OtherMode(current.mode)
        S().listQuick = mode == "quick"
        UseMode(current, mode)
        GSL.Count("listingModeSwitched")
        GSL.Log("listing: %s picked: %d, %s for one (%s%% under %s)", ListingUtils.MODE_LABELS[mode], current.start, ListingUtils.EachText(current.start, current.stack), tostring(current.percent),
            ListingUtils.BaseText(current.base))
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
