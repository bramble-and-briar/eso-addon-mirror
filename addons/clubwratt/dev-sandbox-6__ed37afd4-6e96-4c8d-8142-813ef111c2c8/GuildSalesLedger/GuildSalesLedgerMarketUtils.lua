-- GuildSalesLedgerMarketUtils.lua: what an item is listed for right now, and the price a new
-- listing starts at (pure).
--
-- A start price leans on the listings that are for sale now, where any are known, and on what
-- the item sold for only where none are:
--   1. the cheapest listing of another seller that is a price to beat, less the Percent under;
--   2. else the lower of TSC Price Fetcher's average and the guilds' own, less the same.
-- A listing under half the average is a bargain that will be gone, not the price to beat, so the
-- next one up counts; and where even the cheapest listing known lies more than half above the
-- average, the listings known are no guide (one hopeful seller) and the average stands.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils

local MarketUtils = {}

MarketUtils.KEEP = 8                -- an item's cheapest prices for one that are kept
MarketUtils.BARGAIN_SHARE = 0.5     -- under this share of the average a listing is no price to beat
MarketUtils.HOPEFUL_SHARE = 1.5     -- a cheapest listing over this share of the average is no guide
MarketUtils.GUILD_MIN_SALES = 3     -- the guilds' average counts from this many sales where TSC has one too

local EPOCH = StoreUtils.EPOCH

---Put a price for one into a list kept in rising order and cut to the cheapest few.
---@param prices number[] rising
---@param each number
---@param keep integer|nil how many to keep (MarketUtils.KEEP)
function MarketUtils.AddPrice(prices, each, keep)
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
    if #prices > keep then
        prices[#prices] = nil
    end
end

---@param items string[] an item list (the ledger's, or a scan's own)
---@param key string an item's key
---@return integer|nil position
function MarketUtils.ItemPosition(items, key)
    local prefix = key .. ";"
    local length = #prefix
    for position = 1, #items do
        if string.sub(items[position], 1, length) == prefix then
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
---@return integer listings counted
function MarketUtils.BlockPrices(block, item, now, skipSeller, prices)
    local counted = 0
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
        stack, price = tonumber(stack), tonumber(price)
        if stack > 0 and price > 0 and tonumber(expiry) + EPOCH >= now and (skipSeller == 0 or seller == "" or tonumber(seller) ~= skipSeller) then
            MarketUtils.AddPrice(prices, price / stack)
            counted = counted + 1
        end
        from = stop
    end
    return counted
end

---The average a start price may lean on: the lower of TSC's and the guilds' own. The guilds'
---counts beside TSC's from GUILD_MIN_SALES sales; alone it counts from one.
---@param tsc number|nil
---@param guild number|nil
---@param guildSales integer
---@return number|nil average
---@return "tsc"|"guild"|nil base
function MarketUtils.Reference(tsc, guild, guildSales)
    local hasTsc = type(tsc) == "number" and tsc > 0
    local hasGuild = type(guild) == "number" and guild > 0
    if hasTsc and hasGuild and (guildSales or 0) >= MarketUtils.GUILD_MIN_SALES then
        if guild < tsc then
            return guild, "guild"
        end
        return tsc, "tsc"
    end
    if hasTsc then
        return tsc, "tsc"
    end
    if hasGuild then
        return guild, "guild"
    end
    return nil, nil
end

---The cheapest listing that is a price to beat.
---@param prices number[]|nil other sellers' prices for one, rising
---@param reference number|nil the average, where there is one
---@return number|nil each nil where the listings known are no guide
function MarketUtils.Beat(prices, reference)
    if type(prices) ~= "table" then
        return nil
    end
    for _, each in ipairs(prices) do
        if not reference or each >= reference * MarketUtils.BARGAIN_SHARE then
            if reference and each > reference * MarketUtils.HOPEFUL_SHARE then
                return nil
            end
            return each
        end
    end
    return nil
end

---What a listing starts from.
---@param prices number[]|nil other sellers' prices for one, rising
---@param tsc number|nil
---@param guild number|nil
---@param guildSales integer
---@param useListings boolean the setting
---@return number|nil figure the price for one the percentage comes off
---@return "listed"|"tsc"|"guild"|nil base
function MarketUtils.StartBase(prices, tsc, guild, guildSales, useListings)
    local reference, base = MarketUtils.Reference(tsc, guild, guildSales)
    if useListings then
        local beat = MarketUtils.Beat(prices, reference)
        if beat then
            return beat, "listed"
        end
    end
    return reference, base
end

GSL.MarketUtils = MarketUtils
