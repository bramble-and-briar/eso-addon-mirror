-- GuildSalesLedgerMarketUtils.lua: what an item is listed for right now, and the price a new
-- listing starts at (pure).
--
-- A start price is so many percent under a base, and the player picks which of two (the user,
-- 2026-12-05: "when we go to list something, we should be choosing whether it's a quick sell,
-- which means list it at pretty much the lowest price out of what's out there ... Then there
-- should be the reasonable mode, where it's more of an average ... what was average that it
-- sold at"):
--   Fair Price   what the item goes for (FairBase): the average, the lower of TSC Price
--                Fetcher's and the guilds' own, the guilds' from GUILD_MIN_SALES sales ("we
--                should still require three of them"); or, where CROWD listings over every
--                trader known lie under it, the CROWD-th cheapest of them: one or two cheap
--                listings are a seller or two, from three on they are what the item goes for.
--                With no average the cheapest listing known is all there is; with nothing
--                known there is no start price.
--   Quick Sell   the cheapest listing of another seller over every trader known that is a
--                price to beat (QuickBase), where that is under the fair price; else the fair
--                price, which is then the lowest out there.
--
-- A listing under half the average is a bargain that will be gone, not the price to beat, so the
-- next one up counts. A listing above the average is a price to beat only while it is new
-- (STALE_S: "if those listings have been up for a long time, then they might be too high": a
-- price that has stood a day unsold is not one that sells within a day) and no more than half
-- above it (one hopeful seller); else the average stands.
--
-- Where enough listings are known (MIN_SPREAD, and all of them, not only the cheapest few), the
-- listings say themselves which of them is out of line: Tukey's fence on the prices' logarithms,
-- the usual rule for an outlier where values spread by ratio as prices do. A listing under
--     Q1 * (Q1 / Q3) ^ 1.5        (the lower quartile, less one and a half times the spread of the middle half)
-- is somebody's mistake or a clearance, and the price to beat is the cheapest above it.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils

local MarketUtils = {}

MarketUtils.KEEP = 8                -- an item's cheapest prices for one that are kept from pages looked at
MarketUtils.KEEP_SCAN = 200         -- and from a scan: enough for the listings' own spread
MarketUtils.MIN_SPREAD = 5          -- listings from which their own spread says what is out of line
MarketUtils.FENCE = 1.5             -- Tukey's: how many spreads of the middle half under the lower quartile
MarketUtils.BARGAIN_SHARE = 0.5     -- under this share of the average a listing is no price to beat
MarketUtils.HOPEFUL_SHARE = 1.5     -- a cheapest listing over this share of the average is no guide
MarketUtils.GUILD_MIN_SALES = 3     -- the guilds' average counts from this many sales
MarketUtils.STALE_S = 86400         -- a listing above the average, up longer than this, is a price that did not sell
MarketUtils.CROWD = 3               -- this many listings under the average are what the item goes for (FinderUtils.CROWD)

local EPOCH = StoreUtils.EPOCH

---Put a price for one into a list kept in rising order and cut to the cheapest few.
---@param prices number[] rising
---@param each number
---@param keep integer|nil how many to keep (MarketUtils.KEEP)
---@param times integer[]|nil when each listing was put up, beside the prices (0: not known)
---@param listedAt integer|nil when this one was
function MarketUtils.AddPrice(prices, each, keep, times, listedAt)
    keep = keep or MarketUtils.KEEP
    local count = #prices
    if count >= keep and each >= prices[count] then
        return
    end
    local at = count + 1
    while at > 1 and prices[at - 1] > each do
        at = at - 1
    end
    table.insert(prices, at, each)
    if times then
        table.insert(times, at, listedAt or 0)
    end
    if #prices > keep then
        prices[#prices] = nil
        if times then
            times[#times] = nil
        end
    end
end

---@param items string[] an item list (the ledger's, or a scan's own)
---@param key string an item's key
---@return integer|nil position
function MarketUtils.ItemPosition(items, key)
    -- (A comparison of bytes, no string made a step: the one item list of the storage rework is
    -- some 14,000 items long, where a scan's own list was a few thousand.)
    local IsKeyOf = GSL.StoreUtils.IsKeyOf
    for position = 1, #items do
        if IsKeyOf(key, items[position]) then
            return position
        end
    end
    return nil
end

---Every item of a name in an item list: a set piece in each trait, quality and level it is
---there in, and whatever else goes by that name.
---@param items string[] an item list
---@param name string
---@return integer[] positions
function MarketUtils.NamedPositions(items, name)
    local suffix = ";" .. StoreUtils.NameText(name)
    local length = #suffix
    local positions = {}
    local PLAIN = true
    for position = 1, #items do
        -- Looked for from where the name would begin, so no string is made per item.
        if string.find(items[position], suffix, -length, PLAIN) then
            positions[#positions + 1] = position
        end
    end
    return positions
end

---@param sellers string[] a scan's seller list
---@param name string
---@return integer position 0 where the name is not among them
function MarketUtils.SellerPosition(sellers, name)
    for position = 1, #sellers do
        if sellers[position] == name then
            return position
        end
    end
    return 0
end

---The prices for one of an item's listings in one block of a scan.
---@param block string listings as "item,stack,price,expiry[,seller];"
---@param item integer the item's position in the scan's item list
---@param now integer seconds since 1970: a listing run out is skipped
---@param skipSeller integer a seller's position whose listings are skipped (0: nobody's)
---@param prices number[] rising; added to
---@param keep integer|nil how many of the cheapest to keep (MarketUtils.KEEP)
---@param times integer[]|nil when each listing was put up, beside the prices; added to
---@param t0 integer|nil the scan's t0 where it is in the packed form: `item` is then a place of the one item list
---@return integer listings counted
function MarketUtils.BlockPrices(block, item, now, skipSeller, prices, keep, times, t0)
    local counted = 0
    local runs = GSL.ListedUtils.DURATION_S
    if t0 then
        StoreUtils.EachSale(block, function(place, stack, price, expiry, seller)
            if place == item and stack > 0 and price > 0 and expiry >= now and (skipSeller == 0 or seller ~= skipSeller) then
                MarketUtils.AddPrice(prices, price / stack, keep, times, expiry - runs)
                counted = counted + 1
            end
        end, t0)
        return counted
    end
    local head = item .. ","
    local needle = ";" .. head
    local from = 1
    while true do
        local start
        if from == 1 and string.sub(block, 1, #head) == head then
            start = 1
        else
            local found = string.find(block, needle, from == 1 and 1 or from - 1, true)
            if not found then
                break
            end
            start = found + 1
        end
        local stack, price, expiry, seller, stop = string.match(block, "^%d+,(%d+),(%d+),(%d+),?(%d*);()", start)
        if not stop then
            break
        end
        stack, price, expiry = tonumber(stack), tonumber(price), tonumber(expiry) + EPOCH
        if stack > 0 and price > 0 and expiry >= now and (skipSeller == 0 or seller == "" or tonumber(seller) ~= skipSeller) then
            MarketUtils.AddPrice(prices, price / stack, keep, times, expiry - runs)
            counted = counted + 1
        end
        from = stop
    end
    return counted
end

---The average a start price may lean on: the lower of TSC's and the guilds' own. The guilds'
---counts from GUILD_MIN_SALES sales, beside TSC's and alone (before 0.23.0 it counted alone from
---one sale, and one odd sale set a price).
---@param tsc number|nil
---@param guild number|nil
---@param guildSales integer
---@param went number|nil what listings of it at other traders probably sold for (0.31.0, GoneUtils.Middle): the lowest of the three counts
---@return number|nil average
---@return "tsc"|"guild"|"sold"|nil base
function MarketUtils.Reference(tsc, guild, guildSales, went)
    local average, base = nil, nil
    if type(tsc) == "number" and tsc > 0 then
        average, base = tsc, "tsc"
    end
    if type(guild) == "number" and guild > 0 and (guildSales or 0) >= MarketUtils.GUILD_MIN_SALES and (not average or guild < average) then
        average, base = guild, "guild"
    end
    if type(went) == "number" and went > 0 and (not average or went < average) then
        average, base = went, "sold"
    end
    return average, base
end

---A quantile of values in rising order, between two of them where it falls between (the usual
---linear rule: a spreadsheet's QUARTILE).
---@param sorted number[] rising
---@param share number 0 to 1
---@return number
function MarketUtils.Quantile(sorted, share)
    local at = 1 + (#sorted - 1) * share
    local below = math.floor(at)
    local above = math.min(#sorted, below + 1)
    return sorted[below] + (sorted[above] - sorted[below]) * (at - below)
end

---What the listings themselves say of their spread.
---@param prices number[] every listing's price for one, rising
---@return table|nil { median, q1, q3, fence } nil with fewer than MIN_SPREAD listings; fence: a listing under it is out of line
function MarketUtils.Spread(prices)
    if type(prices) ~= "table" or #prices < MarketUtils.MIN_SPREAD then
        return nil
    end
    local q1, q3 = MarketUtils.Quantile(prices, 0.25), MarketUtils.Quantile(prices, 0.75)
    return { median = MarketUtils.Quantile(prices, 0.5), q1 = q1, q3 = q3, fence = q1 * (q1 / q3) ^ MarketUtils.FENCE }
end

---The cheapest listing that is a price to beat.
---@param prices number[]|nil other sellers' prices for one, rising
---@param reference number|nil the average, where there is one
---@param listings integer|nil how many listings there are; the prices' own spread is asked only where the prices are all of them
---@param times integer[]|nil when each was put up, beside the prices (0 or nil: not known, taken for new)
---@param now integer|nil seconds since 1970; without it no listing is old
---@return number|nil each nil where the listings known are no guide
---@return integer skipped listings passed over as out of line
---@return integer|nil listedAt when the one returned, or the one that was no guide, was put up
function MarketUtils.Beat(prices, reference, listings, times, now)
    if type(prices) ~= "table" then
        return nil, 0, nil
    end
    local spread = (listings == nil or #prices >= listings) and MarketUtils.Spread(prices) or nil
    local skipped = 0
    for index, each in ipairs(prices) do
        if spread and each < spread.fence then
            skipped = skipped + 1
        elseif not reference or each >= reference * MarketUtils.BARGAIN_SHARE then
            local listedAt = times and times[index] and times[index] > 0 and times[index] or nil
            if reference and each > reference then
                -- Above the average: a hopeful seller's, or a price that has stood unsold. Whatever
                -- is listed dearer still is no guide either.
                local stale = listedAt ~= nil and now ~= nil and now - listedAt > MarketUtils.STALE_S
                if stale or each > reference * MarketUtils.HOPEFUL_SHARE then
                    return nil, skipped, listedAt
                end
            end
            return each, skipped, listedAt
        end
    end
    return nil, skipped, nil
end

---What the listings say the item goes for where they say less than the average: the CROWD-th
---cheapest of them, where that many lie under it.
---@param prices number[]|nil other sellers' prices for one over every trader known, rising
---@param reference number the average
---@param listings integer|nil how many listings there are (MarketUtils.Beat)
---@return number|nil each nil where fewer than CROWD lie under the average: it stands
---@return integer skipped listings passed over as out of line
function MarketUtils.Crowd(prices, reference, listings)
    if type(prices) ~= "table" then
        return nil, 0
    end
    local spread = (listings == nil or #prices >= listings) and MarketUtils.Spread(prices) or nil
    local skipped, under = 0, 0
    for _, each in ipairs(prices) do
        if each >= reference then
            break
        end
        if spread and each < spread.fence then
            skipped = skipped + 1
        elseif each >= reference * MarketUtils.BARGAIN_SHARE then
            under = under + 1
            if under >= MarketUtils.CROWD then
                return each, skipped
            end
        end
    end
    return nil, skipped
end

---What the item goes for: the base of a Fair Price.
---@param all GuildSalesLedgerMarket|nil other sellers' listings over every trader known
---@param tsc number|nil
---@param guild number|nil
---@param guildSales integer
---@return number|nil figure the price for one the percentage comes off
---@return "market"|"tsc"|"guild"|"listed"|nil base the going price of a crowd of listings, the lower average, or (no average) the cheapest listing known
---@return integer skipped listings passed over as out of line with the rest
function MarketUtils.FairBase(all, tsc, guild, guildSales, went)
    local reference, base = MarketUtils.Reference(tsc, guild, guildSales, went)
    if not reference then
        -- Nothing sold that counts: the cheapest listing known is all there is.
        local beat, skipped = nil, 0
        if all then
            beat, skipped = MarketUtils.Beat(all.prices, nil, all.listings)
        end
        return beat, beat and "listed" or nil, beat and skipped or 0
    end
    if all then
        local crowd, passed = MarketUtils.Crowd(all.prices, reference, all.listings)
        if crowd then
            return crowd, "market", passed
        end
    end
    return reference, base, 0
end

---The lowest out there: the base of a Quick Sell.
---@param all GuildSalesLedgerMarket|nil other sellers' listings over every trader known
---@param tsc number|nil
---@param guild number|nil
---@param guildSales integer
---@param now integer seconds since 1970
---@return number|nil figure the price for one the percentage comes off
---@return "listed"|"market"|"tsc"|"guild"|nil base the cheapest listing that is a price to beat, else the Fair Price's
---@return integer skipped listings passed over as out of line with the rest
---@return number|nil beat the cheapest listing that is a price to beat, whichever the base
function MarketUtils.QuickBase(all, tsc, guild, guildSales, now, went)
    local fair, base, skipped = MarketUtils.FairBase(all, tsc, guild, guildSales, went)
    local reference = MarketUtils.Reference(tsc, guild, guildSales, went)
    local beat, passed = nil, 0
    if all then
        beat, passed = MarketUtils.Beat(all.prices, reference, all.listings, all.times, now)
    end
    if beat and (not fair or beat < fair) then
        return beat, "listed", passed, beat
    end
    return fair, base, skipped, beat
end

GSL.MarketUtils = MarketUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("MarketUtils")
end
