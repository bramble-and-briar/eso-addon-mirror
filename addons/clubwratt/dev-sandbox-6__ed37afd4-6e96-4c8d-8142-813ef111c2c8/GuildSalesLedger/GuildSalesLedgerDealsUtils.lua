-- GuildSalesLedgerDealsUtils.lua: what buying a trader's listing and selling it on would bring (pure).
local GSL = GuildSalesLedger
local QueryUtils = GSL.QueryUtils

local DealsUtils = {}

-- A guild average stands on at least this many sales; one odd sale is no market.
DealsUtils.MIN_GUILD_SALES = 3

-- How fast an item sells, read from how long ago its second-newest known sale was (the user,
-- 2026-12-05: "Seeing multiple sales within a given day is probably the best. Multiple within a
-- week would be second best. Multiple within 2 weeks, multiple within 4 weeks, that pretty much
-- tells us the volume"). The quicker, the higher; 0 where two sales are not known in four weeks.
-- A sale is one the guilds' history holds or, in the Market's index, a listing a scan or a
-- search found gone with time left (not one the player bought, nor one its seller put up anew).
DealsUtils.TIER_DAYS = { 28, 14, 7, 1 }
DealsUtils.TIER_LABELS = { [0] = "", "month", "2 wk", "week", "day" }                       -- a table's cell
DealsUtils.TIER_SAYS = { [0] = "", "sells monthly", "sells in 2 weeks", "sells weekly", "sells daily" }  -- an alert's words
DealsUtils.TIER_WORDS = { [0] = "no two sales known in four weeks", "two or more sales in four weeks", "two or more sales in two weeks", "two or more sales in a week", "two or more sales in a day" }
DealsUtils.MAX_TIER = 4
-- A deal is one only on an item that sells at least this fast (the Deals: sells at least
-- setting; 0: on any). The user, 2026-12-05: "filtered by whether or not those things actually
-- sell a moderate amount, not just that we have one sale recorded 30 days ago".
DealsUtils.DEFAULT_MIN_TIER = 1

---@param tier integer
---@param rule table Deals.Rule's
---@return boolean the item sells fast enough for a listing of it to be a deal
function DealsUtils.Sells(tier, rule)
    return tier >= (rule.minTier or 0)
end

---@param second integer|nil when the second-newest sale was, seconds since 1970
---@param now integer
---@return integer tier 0 to 4
function DealsUtils.Tier(second, now)
    if not second then
        return 0
    end
    local age = now - second
    local tier = 0
    for index, days in ipairs(DealsUtils.TIER_DAYS) do
        if age <= days * 86400 then
            tier = index
        end
    end
    return tier
end

---The second-newest of up to four times.
---@return integer|nil
function DealsUtils.Second(a, b, c, d)
    local first, second = 0, 0
    local function Take(time)
        if time and time > 0 then
            if time > first then
                first, second = time, first
            elseif time > second then
                second = time
            end
        end
    end
    Take(a)
    Take(b)
    Take(c)
    Take(d)
    return second > 0 and second or nil
end

---What deals are put in order by: how fast the item sells first, and among those that sell as
---fast, the return on the price (the user: "the deals that are most valuable are the ones that
---are just easy flips ... I'm kind of leaning on percentage as probably the best thing to go by").
---@param tier integer DealsUtils.Tier's
---@param margin integer|nil what the deal leaves; nil: no deal
---@param price integer|nil the listing's price
---@return number higher comes first
function DealsUtils.Rank(tier, margin, price)
    local percent = margin and price and DealsUtils.Return(margin, price) or 0
    return tier * 1000000 + math.max(0, math.min(999999, percent))
end
-- What a seller keeps of a price where the trader will not say (1% listing fee, 7% cut).
DealsUtils.DEFAULT_KEEP_SHARE = 0.92

local GOLD = "|cDBC14D"
local GREEN = "|c40E040"
-- A deal's own colour on a row: its margin, its frame and its prices. No item quality has it
-- brighter (a fine item's name is green, which is why the margin is not).
DealsUtils.DEAL_COLOR = { 1, 0.84, 0.25 }
local DEAL = "|cFFD640"
local OFF = "|r"
local EPSILON = 1e-6

-- A fast seller is an item the guilds sold this many times in the Days counted; a listing of one
-- is a deal from a smaller margin (DEFAULT_QUICK), since it is sold again within the day and, a
-- material, waits in the craft bag without taking a place. Both are settings.
DealsUtils.DEFAULT_FAST_SALES = 20
DealsUtils.DEFAULT_QUICK = 3000

---@param guildSales integer|nil the guilds' sales of the item in the Days counted
---@param rule table { threshold: integer, quick: integer, fastSales: integer (0: no item is a fast seller) }
---@return boolean the item is a fast seller
function DealsUtils.Fast(guildSales, rule)
    return (rule.fastSales or 0) > 0 and (guildSales or 0) >= rule.fastSales
end

---@param guildSales integer|nil
---@param rule table
---@return integer the margin a listing of the item has to leave to be a deal
function DealsUtils.Floor(guildSales, rule)
    if DealsUtils.Fast(guildSales, rule) then
        return math.min(rule.quick or rule.threshold, rule.threshold)
    end
    return rule.threshold
end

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

---What a margin is of the price paid, in whole percent.
---@param margin integer
---@param price integer|nil
---@return integer|nil nil without a price
function DealsUtils.Return(margin, price)
    if type(price) ~= "number" or price <= 0 then
        return nil
    end
    return math.floor(margin / price * 100 + 0.5)
end

---The mark a deal's row carries after its name: the gold it leaves and what that is of the price,
---since 10,000 on a listing of 500,000 is not worth the errand.
---@param margin integer
---@param price integer|nil the listing's price
---@return string "+7.9k 32%" in the deal colour ("+7.9k" without a price)
function DealsUtils.Mark(margin, price)
    local share = DealsUtils.Return(margin, price)
    return DEAL .. "+" .. QueryUtils.Short(margin) .. (share and string.format(" %d%%", share) or "") .. OFF
end

---The tooltip's lines for the listing the cursor is on.
---@param marginTsc integer|nil
---@param marginGuild integer|nil
---@param threshold integer margins from here up are written in green
---@param marginListed integer|nil what it leaves sold at the Market's figure for the item, where that is less than by its own averages
---@param whose string|nil that figure: "gear" (the lowest average of any kind of the gear), else what its listings ask
---@return string[]|nil nil with no average to go by
function DealsUtils.Lines(marginTsc, marginGuild, threshold, marginListed, whose)
    local lines = {}
    -- Green is what makes it a deal: where its listings ask less than its averages, only theirs can.
    local function Line(text, margin, counts)
        if margin then
            lines[#lines + 1] = string.format("Resell at %s: %s%s%s net", text, (counts and margin >= threshold) and GREEN or GOLD, DealsUtils.Signed(margin), OFF)
        end
    end
    Line("TSC avg", marginTsc, marginListed == nil)
    Line("guild avg", marginGuild, marginListed == nil)
    if #lines == 0 then
        return nil
    end
    Line(whose == "gear" and "its cheapest kind's avg" or "what its listings ask", marginListed, true)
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
