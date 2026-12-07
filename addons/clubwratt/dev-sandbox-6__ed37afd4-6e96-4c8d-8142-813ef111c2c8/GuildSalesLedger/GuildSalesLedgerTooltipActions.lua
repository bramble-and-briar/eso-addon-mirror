-- GuildSalesLedgerTooltipActions.lua: the ledger's lines in gamepad item tooltips.
--
-- Every gamepad item tooltip writes its title through ZO_Tooltip:AddItemTitle(itemLink, name).
-- A section with the ledger's lines is added right after it, the way the game adds its own body
-- content (AcquireSection, AddLine, AddSection).
--
-- The tooltip objects are controls, and ZO_Tooltip's methods are copied into each one when the
-- game first initializes it. So the hook goes on the class (SecurePostHook: the game's call
-- stays secure) for every tooltip initialized from now on, and on the object itself for the
-- ones initialized before this add-on loaded.
local GSL = GuildSalesLedger
local Item = GSL.Item
local Query = GSL.Query
local TooltipUtils = GSL.TooltipUtils

local Tooltip = {}

local TOOLTIP_TYPES = { "GAMEPAD_LEFT_TOOLTIP", "GAMEPAD_RIGHT_TOOLTIP", "GAMEPAD_QUAD3_TOOLTIP", "GAMEPAD_QUAD1_TOOLTIP", "GAMEPAD_QUAD_2_3_TOOLTIP", "GAMEPAD_MOVABLE_TOOLTIP", "GAMEPAD_LEFT_DIALOG_TOOLTIP" }

local state = "not set up yet"

---TSC Price Fetcher's figure for an item, for the narrow list's comparison. Compare with TSC, a
---switch through 0.37.3, is fixed on (the lean pass, 2026-12-07).
---(flowmkt, 2026-12-07; the values audit's V4: "TSC shows three different numbers for one item". The owner,
---2026-12-07: "there should be a focus on consistency: pretty much looking for where values surface in different
---places, making sure all the values are correct and the same everywhere." The figure is the one every line
---headed TSC shows, Tooltip.TscShown: the Item Avg first, as TSC's own tooltip leads with. Through 0.39.0 this
---was Tooltip.TscPrice, the link's own quality first, so an item whose two averages differ read 1,000 beside
---its row of the ledger screen and 1,300 on its tooltip.)
---@param itemLink string
---@return number|nil
function Tooltip.TscAverage(itemLink)
    return (Tooltip.TscShown(itemLink))
end

---The price TSC Price Fetcher's own Auto List Average lists an item at, where that add-on is
---loaded and has one: its average for the item in that very trait and quality, else for the item.
---@param itemLink string
---@return number|nil price
---@return boolean itemWide the price is the item's over every quality: TSC has none for this quality
---(`quality`: the quality the item is shown in, where the asker has it; read by the copy alone, Tsc.OfLink.)
function Tooltip.TscOwnPrice(itemLink, quality)
    local api = rawget(_G, "TSCPriceDataAPI")
    if not GSL.Tsc.Live() or type(api.GetPrice) ~= "function" then
        -- TSC is switched off, or still reading its table: the Ledger's own copy of its averages
        -- answers (TscActions; the lean-memory plan, P3), by TSC's own rule.
        local exact, whole = GSL.Tsc.OfLink(itemLink, quality)
        return exact or whole, exact == nil and whole ~= nil
    end
    local ok, price, itemWide = pcall(api.GetPrice, api, itemLink)
    if ok and type(price) == "number" and price > 0 then
        return price, itemWide == true
    end
    return nil, false
end

---TSC Price Fetcher's average for an item as the ledger counts items.
---  A set piece goes for what the piece goes for, so its average is TSC's "Item Avg" (one figure
---    for the item over every trait and quality; the exact one is a sale or two of that very
---    trait and quality).
---  Other gear goes for its own quality (Item.OwnQuality): a companion's gear in purple sells and
---    in green is worth nothing, so the Item Avg TSC falls back on where it has no sale of the
---    quality is no price for it. Such an item has TSC's average of its quality or none.
---  Everything else, and a piece TSC has no Item Avg for, has the average TSC lists at.
---@param itemLink string
---@return number|nil
---@param quality integer|nil the quality the item is shown in, where the asker has it (a trader's result): with TSC off the game is not asked the link's
function Tooltip.TscPrice(itemLink, quality)
    local api = rawget(_G, "TSCPriceDataAPI")
    local piece = Item.IsPiece(itemLink)
    if piece and not GSL.Tsc.Live() then
        -- (TSC off or still loading: the copy's Item Avg, as below from TSC itself.)
        local _exact, whole = GSL.Tsc.OfLink(itemLink, quality)
        if whole then
            return whole
        end
    elseif piece and type(api.GetItemData) == "function" then
        local ok, data = pcall(api.GetItemData, api, itemLink)
        local average = ok and type(data) == "table" and data.legacyAvg
        if type(average) == "number" and average > 0 then
            return average
        end
    end
    local price, itemWide = Tooltip.TscOwnPrice(itemLink, quality)
    if price and itemWide and not piece and Item.OwnQuality(itemLink) then
        return nil
    end
    return price
end

---The figure a player with TSC Price Fetcher alone sees first on an item's tooltip: the one the
---ledger's TSC line shows (2026-12-06, part H; TooltipUtils.TscLine has the user's words). TSC's
---tooltip (TSCPriceFetcher2.lua v120, addPriceToTooltip) writes "Item Avg" (GetItemData().legacyAvg:
---the item over every trait and quality) first where it has one, else "Exact Avg" (avgPrice: the
---link's quality); "Loading..." while its table is read, "No Price Data" where it has none. So: the
---Item Avg, else the Exact Avg, else nothing. It is read through TSC's own API as its tooltip reads
---it, for the one item a tooltip or a row under the cursor is of: never in a loop over listings.
---(The price rule reads TSC's table itself and takes the LOWER of the two, the quality's average
---and the Item Avg, as one of its averages: FinderUtils.TscLowest. Where the two differ, the line
---and the rule's figure differ; the rule is not changed by the line.)
---With TSC switched off, or still reading its table, the same two figures come from the Ledger's own
---copy of TSC's averages (TscActions; the lean-memory plan, P3): the Item Avg, else the quality's.
---@param itemLink string
---@return number|nil nil where there is no figure: TSC has none, or it is off and there is no copy
---@return integer|nil ageDays days since the copy the figure is of was taken; nil with TSC on (Tsc.AgeDays; TooltipUtils.TscLine says it from a day on)
function Tooltip.TscShown(itemLink)
    if type(itemLink) ~= "string" then
        return nil
    end
    local api = rawget(_G, "TSCPriceDataAPI")
    if not GSL.Tsc.Live() or type(api.GetItemData) ~= "function" then
        local exact, whole = GSL.Tsc.OfLink(itemLink)
        local figure = whole or exact
        return figure, figure and GSL.Tsc.AgeDays() or nil
    end
    local ok, data = pcall(api.GetItemData, api, itemLink)
    if not ok or type(data) ~= "table" or data == api.LOADING then
        return nil
    end
    for _, figure in ipairs({ data.legacyAvg or false, data.avgPrice or false }) do
        if type(figure) == "number" and figure > 0 then
            return figure, GSL.Tsc.AgeDays()
        end
    end
    return nil
end

---The guilds' sales of an item as the three lines that were its tooltip's through part C (Sales
---Latest, Sales 7d, Sales 30d: TooltipUtils.Lines): now an item's card's alone ("Your guilds'
---sales"). An item's tooltip says how often it sells in one line instead (Tooltip.SellsLine); the
---counts and averages are in the item's Sales view. (Guild sales in tooltips, a switch through
---0.37.3, is fixed on, and the Days counted are GSL.Fixed.tooltipDays: the lean pass, 2026-12-07.)
---@param itemLink string
---@return string[]|nil lines
function Tooltip.SalesLines(itemLink)
    local figures = Query.FiguresOf(itemLink)
    if not figures then
        return nil
    end
    return TooltipUtils.Lines(figures, GetTimeStamp(), GSL.Fixed.tooltipDays)
end

---How fast an item sells: when the second-newest sale known of it was (DealsUtils.Tier reads it).
---The Market's own pace where its index is in hand and holds the item, else the same reckoning over
---that one item's sales (Finder.ItemPrice, Finder.ReadItem), so its tooltip and its Sells column
---never part ways; the guilds' sales alone where the Market's code is not loaded.
---@param itemLink string
---@return integer|nil
function Tooltip.Pace(itemLink)
    local Finder = GSL.Finder
    local text = Finder and Finder.ItemPrice and Finder.TextOfLink(itemLink) or nil
    if text then
        return Finder.ItemPrice(text).pace
    end
    return Query.Pace(itemLink)
end

---The one line of an item's tooltip that says how often it sells, in the Market's Sells column's
---word (2026-12-06, part D; the user, 2026-12-06: "It would also be nice if the tooltip has that
---sells data. Instead of "sales latest," "sales 7-day," "sales 30-day," just say how often it sells
---in one line."). It took the place of those three lines (Tooltip.SalesLines).
---@param itemLink string
---@return string "Sells: week", "Sells: not known"
function Tooltip.SellsLine(itemLink)
    return TooltipUtils.SellsLine(GSL.DealsUtils.Tier(Tooltip.Pace(itemLink), GetTimeStamp()))
end

---What an item goes for: THE price of the add-on (2026-12-06, part C; the user, 2026-12-06:
---"Everywhere throughout our add-on should definitely be using the same prices, whether it's the
---fair price or the lowest price"): the Market's index's where it is in hand, else one item's read
---of the scans kept, the same rule over the same listings with the same average (Finder.ItemPrice).
---TSC's average is in it as one of the three averages (the user, 2026-12-05: "Those TSC numbers
---should already be baked into our intelligent fair price estimate").
---(Through part B: the lower of TSC's average by the link, the guilds' from MIN_GUILD_SALES sales
---and the sold figure, the tooltip's own reckoning, AverageByLink below; it stands only where the
---Market's code is not loaded.)
---@param itemLink string
---@return number|nil nil where nothing is known
function Tooltip.FairPrice(itemLink)
    local Finder = GSL.Finder
    local text = Finder and Finder.ItemPrice and Finder.TextOfLink(itemLink) or nil
    if text then
        return Finder.ItemPrice(text).price
    end
    return Tooltip.AverageByLink(itemLink)
end

---How sure an item's Fair Price is: the confidence figure the add-on already has for it, the one the
---Market's Confidence column shows (Finder.ItemPrice: the index's where it holds the item, else one item's
---read; FinderUtils.Confidence). The tooltip asks it here alone (extras, 2026-12-07), so a change to what the
---figure means needs no change in the tooltip.
---@param itemLink string
---@return integer|nil figure 1 to 99; nil where there is none (no price, or no listing of it in the scans kept)
function Tooltip.Confidence(itemLink)
    local Finder = GSL.Finder
    local text = Finder and Finder.ItemPrice and Finder.TextOfLink(itemLink) or nil
    return text and Finder.ItemPrice(text).conf or nil
end

---A listing at a trader against the item's Fair Price: the line of its tooltip where the tooltip is of the
---listing under the cursor on the trader's search results (Deals.SelectedListing: the game's own data of the
---row, its price and stack; no read of the scans kept), else none (extras, 2026-12-07; the owner, 2026-12-07:
---"Feel free to also show how far its price is under or over the fair price."; TooltipUtils.AgainstFairLine).
---@param itemLink string
---@param fair number|nil the Fair Price for one the tooltip shows
---@return string|nil
function Tooltip.AgainstFair(itemLink, fair)
    local listing = fair and GSL.Deals and GSL.Deals.SelectedListing() or nil
    if not listing or listing.itemLink ~= itemLink then
        return nil
    end
    return TooltipUtils.AgainstFairLine(tonumber(listing.purchasePrice), tonumber(listing.stackCount), fair)
end

---Whether TSC's figure is set aside for an item no scan lists (FinderUtils.TscPart, sales-first part 2):
---the one item's read's mark where the Market's code is there (Finder.ItemPrice: of any kind, or far from
---its sales); else of any kind by its key alone ("apart" needs sales to set it against). Live-price part 2.
---@param itemLink string
---@param figure number|nil TSC's figure
---@return string|nil "generic", "apart"
function Tooltip.TscAsideByLink(itemLink, figure)
    local Finder = GSL.Finder
    local text = Finder and Finder.ItemPrice and Finder.TextOfLink(itemLink) or nil
    if text then
        return Finder.ItemPrice(text).tscAside
    end
    local key = GSL.StoreUtils.KeyOfLink(itemLink)
    return key and GSL.FinderUtils and GSL.FinderUtils.TscPart(key, figure, nil) or nil
end

---The tooltip's own reckoning of the average, by the link (through part B its Fair Price).
---@param itemLink string
---@return number|nil
function Tooltip.AverageByLink(itemLink)
    local tsc = Tooltip.TscPrice(itemLink)
    -- (TSC's figure of any kind prices nothing here either: live-price part 2. Until then it was counted.)
    if tsc and Tooltip.TscAsideByLink(itemLink, tsc) then
        tsc = nil
    end
    local guild, sales = Query.GuildAverage(itemLink)
    if guild and (sales or 0) < GSL.DealsUtils.MIN_GUILD_SALES then
        guild = nil
    end
    -- And what listings of it at other traders probably sold for (0.31.0, GoneActions): the
    -- lowest of the three.
    local key = GSL.StoreUtils.KeyOfLink(itemLink)
    local went = key and GSL.Gone and GSL.Gone.Figure(key) or nil
    return GSL.DealsUtils.Lowest(tsc, guild, went)
end

-- TSC Price Fetcher's own lines (Item Avg, Item Range, Exact Avg, Exact Range) are left out of a
-- tooltip the ledger writes its lines into (the user, 2026-12-05: "Dont show the TSC lines if
-- you can erase them"). TSC writes them from its own hook on the left and the right tooltip's
-- AddItemTitle, after the ledger's, unless it finds a price there already: a label among the
-- tooltip's own children whose text has "TSC" in it (its tooltipHasPriceInfo, TSCPriceFetcher2
-- v125). The ledger keeps such a label on each tooltip, unseen, and sets its text: "TSC" where
-- it wrote a Fair Price, none where it wrote none, so TSC still speaks where the ledger has no
-- figure (an item it knows nothing of, or one whose only lines are on the player's listings).
-- Nothing of TSC's is changed; should a later version look elsewhere, its lines are back.
local tscMarks = setmetatable({}, { __mode = "k" })     -- [tooltip control] = the label, or false where none could be made

---@param tooltip table the tooltip the ledger's hook was called for
---@param written boolean the ledger wrote what the item goes for into it
local function MarkForTsc(tooltip, written)
    local mark = tscMarks[tooltip]
    if mark == nil then
        mark = false
        tscMarks[tooltip] = false   -- tried once a tooltip, also where the making fails
        local manager = rawget(_G, "WINDOW_MANAGER")
        local name = type(tooltip.GetName) == "function" and tooltip:GetName() or nil
        if manager and type(name) == "string" and name ~= "" then
            local label = manager:CreateControl(name .. "GuildSalesLedgerTscMark", tooltip, CT_LABEL)
            if label then
                label:SetHidden(true)
                label:SetFont("ZoFontGamepad18")
                label:SetDimensions(0, 0)
                label:SetAnchor(TOPLEFT, tooltip, TOPLEFT, 0, 0)
                if label.SetExcludeFromResizeToFitExtents then
                    label:SetExcludeFromResizeToFitExtents(true)
                end
                mark = label
            end
        end
        tscMarks[tooltip] = mark
        if not mark then
            GSL.Count("tscMarksNotMade")
        end
    end
    if mark then
        mark:SetText(written and "TSC" or "")
    end
end

-- What the wide screen adds to the tooltip of the row its cursor is on: { link, lines }, set
-- around the one layout call it is for.
local context = nil

---@param itemLink string|nil the item the next tooltip is laid out for; nil: no more
---@param lines string[]|nil what is written above the ledger's own lines in it
function Tooltip.SetContext(itemLink, lines)
    context = (itemLink and lines and #lines > 0) and { link = itemLink, lines = lines } or nil
end

---@param tooltip table the tooltip object whose title was just written
---@param itemLink string
---@param title string|nil the title the game wrote where it is not the item's bare name: with the count of a stack (TooltipUtils.TitleCount)
local function OnItemTitle(tooltip, itemLink, title)
    -- Composed before a section is acquired, so an error leaves none acquired and never added.
    local lines = {}
    local own = context and context.link == itemLink
    -- TSC Price Fetcher's lines are left out only where the ledger says what the item goes for
    -- (MarkForTsc): not for a word on the player's own listings or on a deal alone, nor where
    -- the ledger has no Fair Price for it.
    local priced = false
    local fair = nil      -- (the Fair Price for one of an item's tooltip anywhere: its listing at a trader is set against it below)
    if own then
        local unknown = TooltipUtils.FairLine(nil)
        priced = true
        for _, line in ipairs(context.lines) do
            lines[#lines + 1] = line
            if line == unknown then
                priced = false
            end
        end
    end
    if not own then
        -- Anywhere but beside the wide screen's own row (which says all this itself): what the
        -- scans hold of the item and what it goes for, in the row's own words and order
        -- (FinderUtils.ItemWords), whether or not the guilds ever sold it; where the scans list
        -- none of it, or the Market was not opened since the last scan, its Fair Price alone.
        fair = Tooltip.FairPrice(itemLink)
        local stack = TooltipUtils.TitleCount(title)
        local words = GSL.Finder and GSL.Finder.TooltipLines(itemLink, fair, stack) or nil
        if words then
            -- (Priced where a Fair Price line is there: Finder.TooltipLines leaves it out where it has no figure,
            -- tip 2026-12-07; until then the line said "not known" and that line unmarked it.)
            for _, line in ipairs(words) do
                lines[#lines + 1] = line
                if string.find(line, "^Fair Price: ") then
                    priced = true
                end
            end
        elseif fair then
            priced = true
            lines[#lines + 1] = TooltipUtils.FairLine(fair, stack)
            -- With no listing of it in hand there is no Price line: TSC's figure stands under the
            -- Fair Price (2026-12-06, part H; TooltipUtils.TscLine).
            -- (And whether it takes no part, as beside a row: "(any kind)", "(differs)". Live-price part 2: until
            -- then this line, of an item no scan lists, carried no mark; the owner, 2026-12-06 about 22:42:
            -- "sometimes the TSC data can be incorrect, so we'll need to account for that, surely.")
            local figure, age = Tooltip.TscShown(itemLink)
            lines[#lines + 1] = TooltipUtils.TscLine(figure, age, Tooltip.TscAsideByLink(itemLink, figure))    -- (the figure and its data's age)
        end
    end
    -- How sure the Fair Price is, right after it, in every tooltip that has a Fair Price line: the
    -- Market's Confidence column's figure, form and colour (TooltipUtils.ConfMark; extras, 2026-12-07; the
    -- owner, 2026-12-07: "Yeah, that's a good idea: to put the confidence score near the fair price. You
    -- should color-code it too."). Beside the wide screen's own row too: the Listings page dropped that
    -- column in 0.37.2, and its tooltip is where the figure went. Asked only where a Fair Price is written.
    for index, line in ipairs(lines) do
        if string.find(line, "^Fair Price: ") then
            if priced then
                lines[index] = line .. TooltipUtils.ConfMark(Tooltip.Confidence(itemLink))
            end
            break
        end
    end
    -- How often it sells last, where the guilds' sales stood as the user laid the lines out: one line
    -- in the Sells column's word (2026-12-06, part D; the user, 2026-12-06: "It would also be nice if
    -- the tooltip has that sells data. Instead of "sales latest," "sales 7-day," "sales 30-day," just
    -- say how often it sells in one line."; through part C the three lines Sales Latest, Sales 7d and
    -- Sales 30d). It stands wherever the ledger wrote lines of the item above, "not known" where no
    -- pace is, and alone where a pace is known and nothing else is: an item the ledger knows nothing
    -- of gets no line. (Through 0.37.3 with the Tooltips setting on, as the three were; the setting
    -- is fixed on: the lean pass, 2026-12-07.)
    -- (An item's tooltip has the line where a pace is known, and none rather than "Sells: not known": the
    -- owner's five lines, each left out where there is no figure; the owner, 2026-12-07 02:40, at
    -- Finder.TooltipLines: "for an individual item, what we'd want to just see is: fair price, low price,
    -- TSC price, the number of listings, how often it sells." Through 0.37.1 "Sells: not known" stood under
    -- any other line; beside the wide screen's own row it still does.)
    do
        local pace = Tooltip.Pace(itemLink)
        local now = GetTimeStamp()
        local line = TooltipUtils.SellsLine(GSL.DealsUtils.Tier(pace, now))
        -- (A pace kept of sales too old for any word says "not known" as no pace does: left out alike.)
        local known = pace ~= nil and line ~= TooltipUtils.SellsLine(GSL.DealsUtils.Tier(nil, now))
        -- (gsl-close, 2026-12-07: beside the wide screen's row too a pace not known leaves the line out, as every
        -- other surface leaves an unknown out; through 0.40.0 "Sells: not known" stood there under any other line.)
        if known then
            lines[#lines + 1] = line
        end
    end
    -- On a trader's search results, the listing under the cursor against the Fair Price, right after the
    -- item's own lines and before what it would bring sold on (extras, 2026-12-07; the owner, 2026-12-07:
    -- "Feel free to also show how far its price is under or over the fair price."): "Price: 3.84K, 20% under
    -- Fair Price". With a Fair Price written, as the lines above it.
    if priced and fair and not own then
        local against = Tooltip.AgainstFair(itemLink, fair)
        if against then
            lines[#lines + 1] = against
        end
    end
    -- On a trader's search results: what the listing under the cursor would bring, sold on.
    local dealLines = GSL.Deals and GSL.Deals.TooltipLines(itemLink)
    for _, line in ipairs(dealLines or {}) do
        lines[#lines + 1] = line
    end
    -- While a guild store is open: which of the player's guilds hold a listing of it, and which do not.
    local listedLines = GSL.Listed and GSL.Listed.TooltipLines(itemLink)
    for _, line in ipairs(listedLines or {}) do
        lines[#lines + 1] = line
    end
    if #lines == 0 then
        GSL.SafeCall("TooltipTscMark", MarkForTsc, tooltip, false)
        return
    end
    GSL.Count("tooltips")
    local section = tooltip:AcquireSection(tooltip:GetStyle("bodySection"))
    local style = tooltip:GetStyle("bodyDescription")
    for _, line in ipairs(lines) do
        section:AddLine(line, style)
    end
    tooltip:AddSection(section)
    -- After the lines are in: a fault in the marking costs TSC's lines being there, not the ledger's.
    GSL.SafeCall("TooltipTscMark", MarkForTsc, tooltip, priced)
end

---Hook the tooltips, once.
---@return boolean hooked
function Tooltip.Initialize()
    local class = rawget(_G, "ZO_Tooltip")
    if type(class) ~= "table" or type(class.AddItemTitle) ~= "function" then
        state = "the gamepad tooltip class is not there: no ledger lines"
        return false
    end
    local guarded = GSL.Guard("TooltipItemTitle", OnItemTitle)
    if rawget(_G, "SecurePostHook") then
        SecurePostHook(class, "AddItemTitle", guarded)
    else
        ZO_PostHook(class, "AddItemTitle", guarded)
    end
    local alreadyInitialized = {}
    local tooltips = rawget(_G, "GAMEPAD_TOOLTIPS")
    for _, tooltipTypeName in ipairs(TOOLTIP_TYPES) do
        local tooltipType = rawget(_G, tooltipTypeName)
        if tooltipType and tooltips then
            local ok, container = pcall(function() return tooltips:GetTooltipContainer(tooltipType) end)
            local tip = ok and container and container.tip
            if tip and tip.initialized and tip.tooltip and type(tip.tooltip.AddItemTitle) == "function" then
                ZO_PostHook(tip.tooltip, "AddItemTitle", guarded)
                alreadyInitialized[#alreadyInitialized + 1] = tooltipTypeName
            end
        end
    end
    state = "ledger lines in gamepad item tooltips" .. (#alreadyInitialized > 0 and (" (hooked directly: " .. table.concat(alreadyInitialized, ", ") .. ")") or "")
    return true
end

---@return string
function Tooltip.StateText()
    return state
end

GSL.Tooltip = Tooltip
