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
local Store = GSL.Store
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
---@return number|nil
function Tooltip.TscOwnPrice(itemLink)
    local api = rawget(_G, "TSCPriceDataAPI")
    if type(api) ~= "table" or type(api.GetPrice) ~= "function" then
        return nil
    end
    local ok, price = pcall(api.GetPrice, api, itemLink)
    if ok and type(price) == "number" and price > 0 then
        return price
    end
    return nil
end

---TSC Price Fetcher's average for an item as the ledger counts items. A set piece goes for what
---the piece goes for, so its average is TSC's "Item Avg" (one figure for the item over every
---trait and quality; the exact one is a sale or two of that very trait and quality). Everything
---else, and a piece TSC has no Item Avg for, has the average TSC lists at.
---@param itemLink string
---@return number|nil
function Tooltip.TscPrice(itemLink)
    local api = rawget(_G, "TSCPriceDataAPI")
    if type(api) == "table" and type(api.GetItemData) == "function" and Item.IsPiece(itemLink) then
        local ok, data = pcall(api.GetItemData, api, itemLink)
        local average = ok and type(data) == "table" and data.legacyAvg
        if type(average) == "number" and average > 0 then
            return average
        end
    end
    return Tooltip.TscOwnPrice(itemLink)
end

---@param itemLink string
---@return string[]|nil lines
function Tooltip.LinesFor(itemLink)
    if GSL.state.savedVars.tooltip ~= true then
        return nil
    end
    local totals = Query.Stats()
    if not totals then
        return nil
    end
    local key, itemId = Item.KeyOfLink(itemLink)
    if not key then
        return nil
    end
    local item = Store.FindItem(key, itemId)
    if not item then
        return nil
    end
    return TooltipUtils.Lines(totals, item, GetTimeStamp(), tonumber(GSL.state.savedVars.tooltipDays) or 7, Tooltip.TscAverage(itemLink))
end

---@param tooltip table the tooltip object whose title was just written
---@param itemLink string
local function OnItemTitle(tooltip, itemLink)
    -- Composed before a section is acquired, so an error leaves none acquired and never added.
    local lines = Tooltip.LinesFor(itemLink) or {}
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
        return
    end
    GSL.Count("tooltips")
    local section = tooltip:AcquireSection(tooltip:GetStyle("bodySection"))
    local style = tooltip:GetStyle("bodyDescription")
    for _, line in ipairs(lines) do
        section:AddLine(line, style)
    end
    tooltip:AddSection(section)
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
