-- GuildSalesLedgerDealsUtils.lua: what buying a trader's listing and selling it on would bring (pure).
local GSL = GuildSalesLedger
local QueryUtils = GSL.QueryUtils

local DealsUtils = {}

-- A guild average stands on at least this many sales; one odd sale is no market.
DealsUtils.MIN_GUILD_SALES = 3
-- What a seller keeps of a price where the trader will not say (1% listing fee, 7% cut).
DealsUtils.DEFAULT_KEEP_SHARE = 0.92

local GOLD = "|cDBC14D"
local GREEN = "|c40E040"
local OFF = "|r"
local EPSILON = 1e-6

---The share of a price its seller keeps, from what the trader takes of a probe price.
---@param probe integer a price
---@param fee integer the listing fee on it
---@param cut integer the trader's cut of it
---@return number between 0 and 1
function DealsUtils.KeepShare(probe, fee, cut)
    if type(probe) ~= "number" or probe <= 0 or type(fee) ~= "number" or type(cut) ~= "number" or fee + cut <= 0 or fee + cut >= probe then
        return DealsUtils.DEFAULT_KEEP_SHARE
    end
    return (probe - fee - cut) / probe
end

---The gold left after buying a listing and selling it at an average, fee and cut paid.
---@param price integer the listing's price
---@param stack integer
---@param average number the price for one it would sell at
---@param keepShare number
---@return integer negative where the listing costs more than it would bring
function DealsUtils.Margin(price, stack, average, keepShare)
    return math.floor(average * stack * keepShare + EPSILON) - price
end

---A listing against both averages.
---@param price integer
---@param stack integer
---@param tsc number|nil TSC Price Fetcher's average for one
---@param guild number|nil the guilds' average for one
---@param guildSales integer the sales behind it
---@param keepShare number
---@return integer|nil margin the lower of the two margins there are; nil with no average to go by
---@return integer|nil marginTsc
---@return integer|nil marginGuild nil where the guilds sold it too rarely to say
function DealsUtils.Judge(price, stack, tsc, guild, guildSales, keepShare)
    local marginTsc = type(tsc) == "number" and tsc > 0 and DealsUtils.Margin(price, stack, tsc, keepShare) or nil
    local marginGuild = type(guild) == "number" and guild > 0 and (guildSales or 0) >= DealsUtils.MIN_GUILD_SALES and DealsUtils.Margin(price, stack, guild, keepShare) or nil
    local margin = marginTsc
    if marginGuild and (not margin or marginGuild < margin) then
        margin = marginGuild
    end
    return margin, marginTsc, marginGuild
end

---@param n number
---@return string "+7,930", "-1,200", "0"
function DealsUtils.Signed(n)
    if n > 0 then
        return "+" .. QueryUtils.Number(n)
    end
    return QueryUtils.Number(n)
end

---The mark a deal's row carries after its name.
---@param margin integer
---@return string "+7.9k" in green
function DealsUtils.Mark(margin)
    return GREEN .. "+" .. QueryUtils.Short(margin) .. OFF
end

---The tooltip's lines for the listing the cursor is on.
---@param marginTsc integer|nil
---@param marginGuild integer|nil
---@param threshold integer margins from here up are written in green
---@return string[]|nil nil with no average to go by
function DealsUtils.Lines(marginTsc, marginGuild, threshold)
    local lines = {}
    local function Line(label, margin)
        if margin then
            lines[#lines + 1] = string.format("Resell at %s avg: %s%s%s net", label, margin >= threshold and GREEN or GOLD, DealsUtils.Signed(margin), OFF)
        end
    end
    Line("TSC", marginTsc)
    Line("guild", marginGuild)
    if #lines == 0 then
        return nil
    end
    return lines
end

---Best first; among equals, the listing higher up the page.
---@param deals table[] each { margin = integer, slot = integer }
function DealsUtils.Sort(deals)
    table.sort(deals, function(a, b)
        if a.margin ~= b.margin then
            return a.margin > b.margin
        end
        return a.slot < b.slot
    end)
end

---The deal the Next Deal button goes to: the one after the deal the cursor is on, the best otherwise.
---@param count integer deals on the page
---@param current integer|nil the position of the deal the cursor is on
---@return integer|nil
function DealsUtils.NextPosition(count, current)
    if count <= 0 then
        return nil
    end
    if not current then
        return 1
    end
    return current % count + 1
end

GSL.DealsUtils = DealsUtils
