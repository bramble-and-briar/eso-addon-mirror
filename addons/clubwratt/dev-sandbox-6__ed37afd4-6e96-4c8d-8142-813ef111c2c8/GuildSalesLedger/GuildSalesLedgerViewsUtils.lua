-- GuildSalesLedgerViewsUtils.lua
-- Views of the data the ledger already keeps (gsl-views, 2026-12-07): the pure part. No game call, no state.
--
-- The owner, 2026-12-07: "Something else that might be interesting with the flow rates and stuff is having
-- different metrics about the time of day or having a sort of market depth order book. Just different metrics
-- that would be interesting, because, again, we have a ton of data. I know we're surfacing it a certain way
-- right now, but the use cases for the data and the ways of visualizing it are pretty much endless."
--
-- The market depth view of one item ("By Price", the views design's part P1): the item's current listings, the
-- very line the flow counts its queue from (Finder.Flow's `rows`), grouped into price steps. Nothing here works
-- out a rate, a wait, what the item goes for now or a trader's traffic: those are the model's (QueryUtils, "the
-- flow"), asked by GuildSalesLedgerViewsActions.lua. This file only says which step a price stands in.

local GSL = GuildSalesLedger

---@class GuildSalesLedgerViewsUtils
local ViewsUtils = {}

-- The numbers of the depth view, one table (display only: no price, rate or deal reads them).
ViewsUtils.DEPTH = {
    -- A step is about this share of the item's Fair Price (the router's call on the design's open choice 1,
    -- 2026-12-07: 5 percent; the alternatives were 10 percent, half the rows, or a row a distinct price).
    SHARE = 0.05,
    -- Steps are rows up to this many times the Fair Price; listings dearer are one last row. On the 20 items of
    -- the owner's log the design tried: 10 rows in the middle, 14 at the most (reports/views/depth.out:276).
    TOP = 1.5,
}
-- A step is one of these times a power of ten: the round prices players list at. 2.5 only from 25 up, so a
-- step is whole gold from 1 gold up (the design's own examples: 780 -> 25, 50 -> 2).
local ROUND = { 5, 2.5, 2, 1 }

---The step of an item's rows by price: the largest of 1, 2, 2.5 or 5 x 10^k that is at most 5 percent of the
---price the steps are made from (the item's Fair Price; its cheapest listing where it has none).
---39.91 -> 1; 150 -> 5; 780 -> 25; 4,488 -> 200; 150,000 -> 5,000; 500,000 -> 25,000; 50 -> 2.
---@param ref number|nil the price for one the steps are made from
---@return number|nil step nil with no price
function ViewsUtils.StepOf(ref)
    if not ref or ref <= 0 then
        return nil
    end
    local share = ViewsUtils.DEPTH.SHARE * ref
    -- The power of ten at or under the share, by steps of ten (no logarithm is asked of the console's Lua: the
    -- game's own source calls math.log once, labeltemplates_shared.lua:966, and math.log10 nowhere).
    local k, unit = 0, 1
    while unit * 10 <= share * (1 + 1e-9) and k < 12 do
        k, unit = k + 1, unit * 10
    end
    while unit > share * (1 + 1e-9) and k > -6 do
        k, unit = k - 1, unit / 10
    end
    for _, times in ipairs(ROUND) do
        if (times ~= 2.5 or k >= 1) and times * unit <= share * (1 + 1e-9) then
            return times * unit
        end
    end
    return unit
end

---@param price number for one
---@param step number ViewsUtils.StepOf's
---@return number the lowest price of the step `price` stands in
function ViewsUtils.StepLow(price, step)
    local low = math.floor(price / step + 1e-9) * step
    -- (A step under one gold, 0.2 or 0.5, leaves binary dust: 0.6000000000000001.)
    return math.floor(low * 1000 + 0.5) / 1000
end

---One item's line grouped into price steps: a row a step that holds a listing or a mark, from the cheapest up
---to TOP x the price the steps are made from, the dearer listings in one last row. Listings are counted, their
---units beside them (the owner, 2026-12-07: "sales are about the listing, no matter how many are in the stack.").
---@param rows table[] Finder.Flow's `rows`: { each, share, stack, trader, stood hours, busy }, the item's current listings of other sellers
---@param fair number|nil the item's Fair Price for one
---@param marks table[]|nil { { word, price } }: what stands at a price of its own (Fair Price, what it goes for now, TSC's figure, his own price)
---@param all table[]|nil every listing kept of the item, where the caller has them in hand (the page of each listing's rows: { price, stack }): a step then says how many are listed there in all, beside those that count in the wait
---@return table[] steps { low, n (listings of the line: those the wait counts), units, busy (of them at busy traders), traders (at how many traders), oldest (hours; nil: none), listed (every listing kept there; nil where `all` is not given),
---  marks { { word, price } }, dearer: true|nil (the row of the dearer listings: `low` is where it begins, a step's edge), beyond: true|nil (a mark's own row past the dearer row's start: the listings up there are in the dearer row) }, in price order
---@return number|nil step nil where there is neither a listing nor a price
function ViewsUtils.DepthSteps(rows, fair, marks, all)
    local ref = fair
    if not ref then
        for _, row in ipairs(rows) do
            if not ref or row[1] < ref then
                ref = row[1]
            end
        end
    end
    local step = ViewsUtils.StepOf(ref)
    if not step then
        return {}, nil
    end
    -- The dearer row begins on a step's edge, the first at or past TOP x the price (found in review: it began at the
    -- bare product and read "59.86 +").
    local top = math.ceil(ViewsUtils.DEPTH.TOP * ref / step - 1e-9) * step
    top = math.floor(top * 1000 + 0.5) / 1000
    local byLow, steps = {}, {}
    local function At(low, dearer)
        local key = dearer and "dearer" or low
        local one = byLow[key]
        if not one then
            one = { low = low, n = 0, units = 0, busy = 0, traders = 0, oldest = nil, marks = {}, dearer = dearer or nil, at = {} }
            byLow[key] = one
            steps[#steps + 1] = one
        end
        return one
    end
    -- A step that holds a mark is a row however dear it is (TSC's figure far above the listings): the wait at that
    -- price is worth its row. Past the dearer row's start such a row holds the mark alone (`beyond`): the listings up
    -- there are counted in the dearer row, whatever marks stand among them (found in review: a mark's row took the
    -- listings of its step and stood before the dearer row, out of price order).
    for _, mark in ipairs(marks or {}) do
        if mark[2] then
            local one = At(ViewsUtils.StepLow(mark[2], step))
            one.marks[#one.marks + 1] = mark
            one.beyond = one.low >= top or nil
        end
    end
    for _, row in ipairs(rows) do
        local low = ViewsUtils.StepLow(row[1], step)
        local one = low >= top and At(top, true) or At(low)
        one.n, one.units = one.n + 1, one.units + math.max(1, row[3] or 1)
        if row[6] then
            one.busy = one.busy + 1
        end
        if row[4] ~= nil and not one.at[row[4]] then
            one.at[row[4]], one.traders = true, one.traders + 1
        end
        if row[5] and (not one.oldest or row[5] > one.oldest) then
            one.oldest = row[5]
        end
    end
    -- Every listing kept of the item, where in hand: how many are listed in a step in all. A step whose listings do
    -- not count in the wait is a row still.
    if all then
        for _, one in ipairs(steps) do
            one.listed = 0
        end
        for _, listing in ipairs(all) do
            local price, stack = tonumber(listing.price), math.max(1, tonumber(listing.stack) or 1)
            if price then
                local low = ViewsUtils.StepLow(price / stack, step)
                local one = low >= top and At(top, true) or At(low)
                one.listed = (one.listed or 0) + 1
            end
        end
    end
    table.sort(steps, function(a, b)
        if a.low ~= b.low then
            return a.low < b.low
        end
        return a.dearer == true and b.dearer ~= true     -- (a mark on the very edge the dearer row begins at stands after it)
    end)
    for _, one in ipairs(steps) do
        one.at = nil
    end
    return steps, step
end

---A price as a row by price names it: the Market's writing of gold from 1,000 up, the plain figure under it
---with the decimals a step under one gold needs ("37", "37.5", "150K").
---@param price number
---@return string
function ViewsUtils.StepName(price)
    if price >= 1000 or price == math.floor(price) then
        return GSL.QueryUtils.Gold(price)
    end
    return (string.gsub(string.gsub(string.format("%.2f", price), "0+$", ""), "%.$", ""))
end

GSL.ViewsUtils = ViewsUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("ViewsUtils")
end
