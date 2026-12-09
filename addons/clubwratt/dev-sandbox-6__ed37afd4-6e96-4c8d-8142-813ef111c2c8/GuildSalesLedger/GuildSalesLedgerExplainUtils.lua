-- GuildSalesLedgerExplainUtils.lua: how an item's account in the log is written (gsl-explain, part B,
-- 2026-12-06). Pure: figures in, lines out.
--
-- Why: the owner's saved data cannot leave his PlayStation; all that reaches the Mac is the log he
-- exports. Three times on 2026-12-06 he reported an item whose figures looked wrong (the owner, about
-- 21:32: "I found another item where the fair price doesn't seem correct at all. If I look at current
-- listings and current sales for the Bewitched Sugar Skulls, which you'll see in the logs, it looks
-- like the fair price should have been 50 ... Maybe you can look at the logic and determine where that
-- error came from.") and the log named the item by its key alone. So opening one item's listings or
-- sales writes every figure its price, confidence, pace and verdicts were made of (ExplainActions),
-- and test/replay_explain.lua builds the item again from those lines.
--
-- The lines: each begins `explain <key>: <kind> `, so one grep collects a block; at most LINE_MAX
-- characters a line and MAX_LINES a block; gold exactly (whole gold, or up to four decimals for a
-- price for one); `name=value` pairs, or `;`-separated lists of `,`-separated fields in a fixed
-- order. The format, line by line, is in ARCHITECTURE.md ("An item's account in the log").

local GSL = GuildSalesLedger
local ExplainUtils = {}

ExplainUtils.LINE_MAX = 480     -- a line's characters at the most
ExplainUtils.MAX_LINES = 40     -- a block's lines at the most
ExplainUtils.FULL = 30          -- the cheapest listings written in full; the rest by band
ExplainUtils.NEWEST = 20        -- the newest sales, and listings gone, written in full
ExplainUtils.PER_STEP = 8       -- lines written a frame (the add-on's queue)
-- The player's own trades of the item, after its market account (gsl-tradesdbg, 2026-12-07; James: "When I do hard
-- searches for items like that, you might also include trade data about it"): their own bound, apart from MAX_LINES.
ExplainUtils.TRADE_LINES = 16   -- the trade lines at the most
ExplainUtils.TRADES_FULL = 24   -- of each list (purchases, own sales, listings, rows, pairings), the newest written in full
ExplainUtils.BANDS = { 0, 0.5, 1, 1.5, 2 }  -- where the bands of the rest begin, as shares of the Fair Price

---A figure as it is written: whole gold as a whole number, else up to four decimals; `-` for none.
---@param value number|boolean|nil
---@return string
function ExplainUtils.Num(value)
    if value == nil or value == false then
        return "-"
    elseif value == true then
        return "1"
    end
    if value == math.floor(value) and math.abs(value) < 1e15 then
        return string.format("%d", value)
    end
    local text = string.format("%.4f", value):gsub("0+$", ""):gsub("%.$", "")
    return text
end

---A figure with as many decimals as asked (ages and hours: exact to the second when read back).
---@param value number|nil
---@param decimals integer
---@return string
function ExplainUtils.Fixed(value, decimals)
    if value == nil then
        return "-"
    end
    local text = string.format("%." .. decimals .. "f", value):gsub("0+$", ""):gsub("%.$", "")
    return text
end

---@param flag any
---@return string "1" or "0"
function ExplainUtils.Bit(flag)
    return flag and "1" or "0"
end

---One line of a block.
---@param key string the item's key
---@param kind string the line's kind
---@param body string
---@return string at most LINE_MAX characters
function ExplainUtils.Line(key, kind, body)
    local line = "explain " .. key .. ": " .. kind .. (body ~= "" and (" " .. body) or "")
    if #line > ExplainUtils.LINE_MAX then
        line = string.sub(line, 1, ExplainUtils.LINE_MAX)
    end
    return line
end

---`name=value` pairs in the order given.
---@param pairs_ table { { name, value }, ... } values already written (strings)
---@return string
function ExplainUtils.Pairs(pairs_)
    local out = {}
    for index, pair in ipairs(pairs_) do
        out[index] = pair[1] .. "=" .. pair[2]
    end
    return table.concat(out, " ")
end

---A list of items as lines of one kind, as many to a line as fit.
---@param lines string[] appended to
---@param key string
---@param kind string
---@param items string[] each one item, its fields joined by commas
function ExplainUtils.Packed(lines, key, kind, items)
    local room = ExplainUtils.LINE_MAX - #("explain " .. key .. ": " .. kind .. " ")
    local current = {}
    local length = 0
    for _, item in ipairs(items) do
        if #current > 0 and length + 1 + #item > room then
            lines[#lines + 1] = ExplainUtils.Line(key, kind, table.concat(current, ";"))
            current, length = {}, 0
        end
        current[#current + 1] = item
        length = length + (#current > 1 and 1 or 0) + #item
    end
    if #current > 0 then
        lines[#lines + 1] = ExplainUtils.Line(key, kind, table.concat(current, ";"))
    end
end

---Which test a listing failed as the Market's index judged it, with its two numbers.
---@param deal boolean the index holds the listing as a deal
---@param margin number|nil what it leaves against the item's price
---@param floor number the margin a deal needs (DealsUtils.Floor)
---@param how string|nil how the price was made ("few" judges nothing)
---@param why string|nil the index's own reason for holding no deal of the item (Finder.ItemRow's `why`: FinderUtils.WHY_*)
---@return string "-" (a deal), "noPrice", "few", "floor:<margin>:<floor>", "<why>:<margin>:<floor>" (it clears the floor and the index names why it holds no deal: "unjudged", "cheaper", "wait"), or "notJudged:<margin>:<floor>" (it clears the floor and the index holds another listing, or none, as the deal, and names no reason)
function ExplainUtils.MarketFail(deal, margin, floor, how, why)
    if deal then
        return "-"
    elseif margin == nil then
        return "noPrice"
    elseif how == "few" then
        return "few"
    elseif margin < floor then
        return "floor:" .. ExplainUtils.Num(margin) .. ":" .. ExplainUtils.Num(floor)
    end
    -- (gsl-miss, 2026-12-06: the index's own reason where it names one. The owner's Sugar Skulls read
    -- `notJudged:19800:5000`, which could not tell the bound on judgings from any other cause.)
    return (why or "notJudged") .. ":" .. ExplainUtils.Num(margin) .. ":" .. ExplainUtils.Num(floor)
end

---Which test a listing failed as the trader's results judged it.
---@param deal boolean their judging calls it a deal (Deals.JudgePage)
---@param margin number|nil
---@param floor number
---@param tier integer
---@param minTier integer
---@return string "-", "noAverage", "floor:<margin>:<floor>" or "pace:<tier>:<minTier>"
function ExplainUtils.TraderFail(deal, margin, floor, tier, minTier)
    if deal then
        return "-"
    elseif margin == nil then
        return "noAverage"
    elseif margin < floor then
        return "floor:" .. ExplainUtils.Num(margin) .. ":" .. ExplainUtils.Num(floor)
    end
    return "pace:" .. ExplainUtils.Num(tier) .. ":" .. ExplainUtils.Num(minTier)
end

---Hours from a time to now, to three decimals (`-` for none).
---@param at integer|nil
---@param now integer
---@return string
function ExplainUtils.HoursAgo(at, now)
    if not at or at <= 0 then
        return "-"
    end
    return ExplainUtils.Fixed((now - at) / 3600, 3)
end

---The band of the rest a price for one falls in, by the Fair Price.
---@param each number
---@param price number|nil the Fair Price; nil: one band
---@return integer index into BANDS
function ExplainUtils.BandOf(each, price)
    local band = 1
    if price and price > 0 then
        for index, share in ipairs(ExplainUtils.BANDS) do
            if each >= share * price then
                band = index
            end
        end
    end
    return band
end

GSL.ExplainUtils = ExplainUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("ExplainUtils")
end
