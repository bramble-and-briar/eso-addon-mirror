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

---TSC Price Fetcher's average for an item, for the tooltip's comparison (the Compare setting).
---@param itemLink string
---@return number|nil
function Tooltip.TscAverage(itemLink)
    if not GSL.state.savedVars.compareTsc then
        return nil
    end
    return Tooltip.TscPrice(itemLink)
end

---The price TSC Price Fetcher's own Auto List Average lists an item at, where that add-on is
---loaded and has one: its average for the item in that very trait and quality, else for the item.
---@param itemLink string
---@return number|nil price
---@return boolean itemWide the price is the item's over every quality: TSC has none for this quality
function Tooltip.TscOwnPrice(itemLink)
    local api = rawget(_G, "TSCPriceDataAPI")
    if type(api) ~= "table" or type(api.GetPrice) ~= "function" then
        return nil, false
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
function Tooltip.TscPrice(itemLink)
    local api = rawget(_G, "TSCPriceDataAPI")
    local piece = Item.IsPiece(itemLink)
    if piece and type(api) == "table" and type(api.GetItemData) == "function" then
        local ok, data = pcall(api.GetItemData, api, itemLink)
        local average = ok and type(data) == "table" and data.legacyAvg
        if type(average) == "number" and average > 0 then
            return average
        end
    end
    local price, itemWide = Tooltip.TscOwnPrice(itemLink)
    if price and itemWide and not piece and Item.OwnQuality(itemLink) then
        return nil
    end
    return price
end

---@param itemLink string
---@return string[]|nil lines
function Tooltip.LinesFor(itemLink)
    if GSL.state.savedVars.tooltip ~= true then
        return nil
    end
    local figures = Query.FiguresOf(itemLink)
    if not figures then
        return nil
    end
    return TooltipUtils.Lines(figures, GetTimeStamp(), tonumber(GSL.state.savedVars.tooltipDays) or 7)
end

---What an item goes for, as deals and listings take it: the lower of TSC's average and the guilds'
---(theirs only where they sold it DealsUtils.MIN_GUILD_SALES times or more in the Days counted).
---The tooltip's Fair Price: the one figure, with TSC's in it (the user, 2026-12-05: "Those TSC
---numbers should already be baked into our intelligent fair price estimate").
---@param itemLink string
---@return number|nil nil where neither is known
function Tooltip.FairPrice(itemLink)
    local tsc = Tooltip.TscPrice(itemLink)
    local guild, sales = Query.GuildAverage(itemLink)
    if guild and (sales or 0) < GSL.DealsUtils.MIN_GUILD_SALES then
        guild = nil
    end
    return (tsc and guild) and math.min(tsc, guild) or tsc or guild or nil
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
        if mark then
            GSL.Log("tooltip: a mark for TSC Price Fetcher on %s: its own lines are left out where the ledger writes", tostring(tooltip:GetName()))
        else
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
    if not own and GSL.state.savedVars.tooltip == true then
        -- Anywhere but beside the wide screen's own row (which says all this itself): what the
        -- scans hold of the item and what it goes for, in the row's own words and order
        -- (FinderUtils.ItemWords), whether or not the guilds ever sold it; where the scans list
        -- none of it, or the Market was not opened since the last scan, its Fair Price alone.
        local fair = Tooltip.FairPrice(itemLink)
        local stack = TooltipUtils.TitleCount(title)
        local words = GSL.Finder and GSL.Finder.TooltipLines(itemLink, fair, stack) or nil
        local unknown = TooltipUtils.FairLine(nil)
        if words then
            priced = true
            for _, line in ipairs(words) do
                lines[#lines + 1] = line
                if line == unknown then
                    priced = false
                end
            end
        elseif fair then
            priced = true
            lines[#lines + 1] = TooltipUtils.FairLine(fair, stack)
        end
    end
    -- The guilds' sales last, as the user laid the lines out.
    for _, line in ipairs(Tooltip.LinesFor(itemLink) or {}) do
        lines[#lines + 1] = line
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
