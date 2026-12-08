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
function Tooltip.TscShown(itemLink)
    if type(itemLink) ~= "string" then
        return nil
    end
    local api = rawget(_G, "TSCPriceDataAPI")
    if not GSL.Tsc.Live() or type(api.GetItemData) ~= "function" then
        local exact, whole = GSL.Tsc.OfLink(itemLink)
        return whole or exact
    end
    local ok, data = pcall(api.GetItemData, api, itemLink)
    if not ok or type(data) ~= "table" or data == api.LOADING then
        return nil
    end
    for _, figure in ipairs({ data.legacyAvg or false, data.avgPrice or false }) do
        if type(figure) == "number" and figure > 0 then
            return figure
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

-- Two kinds of asker. What is drawn as the cursor moves (an item's tooltip, the words beside a row) asks the Market's
-- index alone, in constant time: FairInHand, PaceInHand. Where the index is not built, or does not hold the item, there
-- is no Fair Price to show and none is looked for. A button press (an item's card, a purchase kept, a listing posted)
-- may read every scan kept for its one item: FairPrice, Confidence, Pace.
-- (James, 2026-12-07, of 0.48.0 on his console: "There is definitely still stutter." Its log: each tooltip laid out
-- with no index built took 28 to 36 ms in its frame for one item's read. The answer he was given the same evening:
-- before the Market's first opening in a session, and for items no scanned trader lists, a tooltip shows TSC's price
-- and how often it sells, with no Fair Price.)

---What the Market's index says an item goes for; nothing is read.
---@param itemLink string
---@return number|nil fair nil where the index is not built, does not hold the item, or has no price for it
---@return integer|nil conf its confidence figure, 1 to 99
---@return number|nil pace how fast it sells as the Market's Sells column has it
function Tooltip.FairInHand(itemLink)
    local Finder = GSL.Finder
    local text = Finder and Finder.TextOfLink(itemLink) or nil
    if not text then
        return nil, nil, nil
    end
    local fair, _how, conf, pace = Finder.PriceAt(text)
    return fair, conf, pace
end

---How fast an item sells, for what is drawn as the cursor moves: the Market's own pace where its index holds the item,
---else the guilds' sales alone (their totals, kept by item: Query.Pace). Nothing is read.
---@param itemLink string
---@return number|nil
function Tooltip.PaceInHand(itemLink)
    local _fair, _conf, pace = Tooltip.FairInHand(itemLink)
    return pace or Query.Pace(itemLink)
end

---How fast an item sells, for a button press: the Market's own pace where its index holds the item, else the same
---reckoning over that one item's sales and listings gone (Finder.ItemPrice: a read).
---@param itemLink string
---@return number|nil
function Tooltip.Pace(itemLink)
    local Finder = GSL.Finder
    local text = Finder and Finder.ItemPrice and Finder.TextOfLink(itemLink) or nil
    if text then
        return Finder.ItemPrice(text).pace
    end
    return Query.Pace(itemLink)
end

---The one line that says how often an item sells, in the Market's Sells column's word, beside a row (the user,
---2026-12-06: "Instead of "sales latest," "sales 7-day," "sales 30-day," just say how often it sells in one line.").
---@param itemLink string
---@return string "Sells: week", "Sells: not known"
function Tooltip.SellsLine(itemLink)
    return TooltipUtils.SellsLine(GSL.DealsUtils.Tier(Tooltip.PaceInHand(itemLink), GetTimeStamp()))
end

---What an item goes for, for a button press: THE price of the add-on (the user, 2026-12-06: "Everywhere throughout our
---add-on should definitely be using the same prices, whether it's the fair price or the lowest price"): the Market's
---index's where it holds the item, else one item's read of the scans kept, the same rule over the same listings
---(Finder.ItemPrice). TSC's average is in it as one of the averages (the user, 2026-12-05: "Those TSC numbers should
---already be baked into our intelligent fair price estimate").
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

---How sure an item's Fair Price is, for a button press: the figure the Market's Confidence column shows
---(Finder.ItemPrice; FinderUtils.Confidence).
---@param itemLink string
---@return integer|nil figure 1 to 99; nil where there is none (no price, or no listing of it in the scans kept)
function Tooltip.Confidence(itemLink)
    local Finder = GSL.Finder
    local text = Finder and Finder.ItemPrice and Finder.TextOfLink(itemLink) or nil
    return text and Finder.ItemPrice(text).conf or nil
end

---Whether TSC's figure is set aside for an item, for a button press (FinderUtils.TscPart): the one item's read's mark
---where the Market's code is there (Finder.ItemPrice: of any kind, or far from its sales); else of any kind by its key
---alone ("apart" needs sales to set it against).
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

---The ledger's lines for an item's tooltip, in the order they are written. Everything in them is in hand already: the
---Market's index answers for the item in constant time (Tooltip.FairInHand, Finder.TooltipLines), the guilds' totals
---are kept by item (Query.Pace), TSC's figure is one look-up. No scan is read and nothing is asked for later, so a
---tooltip is written once, whole.
---
---Beside the wide screen's own row: the row's lines (Tooltip.SetContext). Anywhere else, where the index holds the item:
---Fair Price, Low Price, TSC Price and Listings (James, 2026-12-07: "for an individual item, what we'd want to just see
---is: fair price, low price, TSC price, the number of listings, how often it sells"). Where it does not, or is not built:
---TSC's figure alone (James, 2026-12-07: "we want to see what others will see as the TSC price even if we know its
---wrong."). Then how often it sells; and, while a guild store is open, which of the player's guilds list the item.
---@param itemLink string
---@param title string|nil the title the game wrote, where it carries a stack's count (TooltipUtils.TitleCount)
---@param rowLines string[]|nil the wide screen's own lines for the row its cursor is on (Tooltip.SetContext)
---@return string[] lines
---@return boolean priced the ledger says what the item goes for, by its Fair Price or by TSC's figure in a line of the
---  ledger's own: TSC Price Fetcher's own lines are left out (MarkForTsc)
local function Lines(itemLink, title, rowLines)
    local lines = {}
    local Finder = GSL.Finder
    local text = Finder and Finder.TextOfLink(itemLink) or nil
    local fair, conf, pace = nil, nil, nil
    if text then
        local _how
        fair, _how, conf, pace = Finder.PriceAt(text)
    end
    local priced = false
    if rowLines then
        local unknown = TooltipUtils.FairLine(nil)
        priced = true
        for _, line in ipairs(rowLines) do
            lines[#lines + 1] = line
            if line == unknown then
                priced = false
            end
        end
    else
        local words = text and Finder.TooltipLines(text, itemLink, TooltipUtils.TitleCount(title)) or nil
        if words then
            for _, line in ipairs(words) do
                lines[#lines + 1] = line
                priced = priced or string.find(line, "^Fair Price: ") ~= nil or string.find(line, "^TSC Price: ") ~= nil
            end
        else
            -- The index does not answer: TSC's figure as TSC reports it, marked where it is known to be a mismatch: of
            -- any kind of the item, or far from what the guilds sold it for (their average over three or more sales, the
            -- tooltip's totals: a look-up; the index's own mark goes by the median of every sale known).
            local figure = Tooltip.TscShown(itemLink)
            local key = figure and GSL.StoreUtils.KeyOfLink(itemLink) or nil
            local evidence = nil
            if key and text then
                local average, sales = Query.GuildAverage(itemLink)
                evidence = (average and GSL.FinderUtils.Anchored(text, sales or 0)) and average or nil
            end
            local line = TooltipUtils.TscLine(figure, key and GSL.FinderUtils.TscPart(key, figure, evidence) or nil, TooltipUtils.TitleCount(title))
            if line then
                lines[#lines + 1] = line
                priced = true
            end
        end
    end
    -- How sure the Fair Price is, right after it: the Market's Confidence column's figure, form and colour.
    if conf then
        for index, line in ipairs(lines) do
            if string.find(line, "^Fair Price: ") then
                lines[index] = line .. TooltipUtils.ConfMark(conf)
                break
            end
        end
    end
    -- How often it sells, in the Market's Sells column's word; left out where no pace is known.
    do
        pace = pace or Query.Pace(itemLink)
        local now = GetTimeStamp()
        local line = TooltipUtils.SellsLine(GSL.DealsUtils.Tier(pace, now))
        -- (A pace kept of sales too old for any word says "not known" as no pace does: left out alike.)
        if pace ~= nil and line ~= TooltipUtils.SellsLine(GSL.DealsUtils.Tier(nil, now)) then
            lines[#lines + 1] = line
        end
    end
    -- (No line of the listing under the cursor at a trader: its price against the Fair Price and what it would bring sold
    -- on left the tooltip, gsl-ux2; James, 2026-12-08 about 02:20: "the last item on a tooltip where it says \"Price 3K,
    -- which is 201% over fair price, resell at what its listing ask, -200K or whatever\": that doesn't need to be there at
    -- all. The user can see the price in the table, so it's kind of irrelevant. I don't know if that same tooltip is shown
    -- in other views, but my hunch is that that information probably is not needed." The verdict behind them still marks
    -- the trader's rows, Deals.OnRow.)
    -- While a guild store is open: which of the player's guilds hold a listing of it, and which do not.
    local listedLines = GSL.Listed and GSL.Listed.TooltipLines(itemLink)
    for _, line in ipairs(listedLines or {}) do
        lines[#lines + 1] = line
    end
    return lines, priced
end

---After the game writes an item's title into a tooltip: the ledger's lines, right under it, as one section, the way the
---game adds its own body content.
---@param tooltip table the tooltip object whose title was just written
---@param itemLink string
---@param title string|nil the title the game wrote where it is not the item's bare name
local function OnItemTitle(tooltip, itemLink, title)
    local rowLines = context and context.link == itemLink and context.lines or nil
    -- Composed before a section is acquired, so an error leaves none acquired and never added.
    local lines, priced = Lines(itemLink, title, rowLines)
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

-- A tooltip whose lines took over SLOW_MS to lay out is named in the log, with its scene (James, 2026-12-07 about
-- 19:45: "the stutter had to do with navigating inventory, or when I was going to deposit stuff in my bank. It was just
-- stuttering while I was navigating up and down, hovering over different items."). Nothing a tooltip does is meant to
-- take that long (Lines): a line here names a fault. One line an item, not for the item the last such line named; at
-- most SLOW_SAID a UI load, so the log's buffer, which every add-on shares, is not filled by a scroll.
local SLOW_MS = 16          -- a frame at 60 frames a second
local SLOW_SAID = 20
local slowSaid, slowLast = 0, nil

---The scene shown, by name, for the slow tooltip's line.
---@return string
local function SceneName()
    local manager = rawget(_G, "SCENE_MANAGER")
    local scene = manager and manager.GetCurrentScene and manager:GetCurrentScene()
    return scene and scene.GetName and tostring(scene:GetName()) or "?"
end

---OnItemTitle, timed: a slow one is named in the log (SLOW_MS above).
---@param tooltip table
---@param itemLink string
---@param title string|nil
local function OnItemTitleTimed(tooltip, itemLink, title)
    local startedMs = GetGameTimeMilliseconds()
    OnItemTitle(tooltip, itemLink, title)
    local ms = GetGameTimeMilliseconds() - startedMs
    if ms > SLOW_MS and slowSaid < SLOW_SAID and itemLink ~= slowLast then
        slowSaid, slowLast = slowSaid + 1, itemLink
        GSL.Log("tooltip: %s took %d ms to lay out the ledger's lines (scene %s)", zo_strformat("<<1>>", GetItemLinkName(itemLink)), ms, SceneName())
    end
end

---Hook the tooltips, once.
---@return boolean hooked
function Tooltip.Initialize()
    local class = rawget(_G, "ZO_Tooltip")
    if type(class) ~= "table" or type(class.AddItemTitle) ~= "function" then
        state = "the gamepad tooltip class is not there: no ledger lines"
        return false
    end
    local guarded = GSL.Guard("TooltipItemTitle", OnItemTitleTimed)
    local hook = rawget(_G, "SecurePostHook") or ZO_PostHook
    hook(class, "AddItemTitle", guarded)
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
