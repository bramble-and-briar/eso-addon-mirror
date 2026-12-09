-- GuildSalesLedgerMarketActions.lua: what an item is listed for right now, as far as the ledger
-- has seen it.
--
-- Two sources, neither of which sends a request:
--   pages seen   every page of search results the trader's results list takes in (the player's
--                own searching, Find Deals) leaves each item's cheapest prices for one, other
--                sellers' only, per guild store. Held for the UI load, not saved.
--   scans        the trader scans kept (Scan Trader), read for one item when it is asked about:
--                the item's place in the scan's item list, then a plain text search of the
--                scan's blocks for that place. No index is built: a scan is megabytes of text
--                and an index of it would cost the add-on memory it was packed to save.
--
-- A set piece is one item in whatever trait, quality and level (ItemActions). Pages seen are
-- kept under the piece's key. A scan keeps each listing under its own link's key, since asking
-- the game about every item of a store costs memory it does not give back; asked about a piece,
-- the scan's items of the piece's name are the candidates, and only those are asked about.
--
-- An answer prefers the store the listing goes into: pages seen there, then its scan, then the
-- other stores' pages and scans together (Market.For). Every store together, that one included,
-- is Market.Everywhere: what the item goes for, beside the one store's competition.
--
-- Each price comes with when its listing was put up (a listing runs 30 days, so its time left
-- says so): a listing above the average is a price to beat only while it is new (MarketUtils).
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local Item = GSL.Item
local Store = GSL.Store
local ScanUtils = GSL.ScanUtils
local MarketUtils = GSL.MarketUtils

local Market = {}

local SEEN_MAX_AGE_S = 2 * 3600     -- pages seen longer ago than this are no longer "now"
local SEEN_FRESH_S = 900            -- a page seen within this long of the last adds to it; later it replaces it
local SEEN_MAX_ITEMS = 2000         -- items remembered from pages; over it, the stalest half is dropped
local SCAN_MAX_AGE_S = 7 * 86400    -- a scan older than this is no longer "now"
local CACHE_S = 60                  -- an answer is reused this long (stack after stack of one item)

local seen = {}                     -- guildId -> key -> { at, n, prices (rising), times (beside them), ids = { [a listing's id] = its price for one } }
local seenItems = 0
local cache = nil                   -- { key, guildId, at, here, elsewhere, all }

---@return integer|nil guildId the guild whose store is open
local function OpenGuild()
    -- The scan names its trader by the first of these, so pages and scans of one store share an id.
    for _, name in ipairs({ "GetCurrentTradingHouseGuildDetails", "GetSelectedTradingHouseGuildId" }) do
        local fn = rawget(_G, name)
        if type(fn) == "function" then
            local ok, guildId = pcall(fn)
            if ok and type(guildId) == "number" and guildId > 0 then
                return guildId
            end
        end
    end
    return nil
end
Market.OpenGuild = OpenGuild

---Drop the stalest half of what pages left.
local function Thin()
    local ages = {}
    for _, byKey in pairs(seen) do
        for _, entry in pairs(byKey) do
            ages[#ages + 1] = entry.at
        end
    end
    table.sort(ages)
    local cut = ages[math.floor(#ages / 2)] or 0
    seenItems = 0
    for guildId, byKey in pairs(seen) do
        for key, entry in pairs(byKey) do
            if entry.at <= cut then
                byKey[key] = nil
            else
                seenItems = seenItems + 1
            end
        end
        if next(byKey) == nil then
            seen[guildId] = nil
        end
    end
end

---What tells one listing of a page from another: the game's id of it, else what it reads as.
---@param itemData table
---@return string
local function ListingId(itemData)
    local id = itemData.itemUniqueId
    local toString = rawget(_G, "Id64ToString")
    if id ~= nil and toString then
        return toString(id)
    end
    return string.format("%s/%s/%s", tostring(itemData.sellerName), tostring(itemData.purchasePrice), tostring(itemData.stackCount))
end

---A listing the player bought: it is no price to beat any longer. Before 0.20.1 it stayed one
---for two hours, so the start price for selling it on was 3% under what was just paid for it.
---@param itemData table the listing as the results list held it
---@param boughtGuildId integer|nil the guild of the trader it was listed at, where not the trader open (a purchase from the Market, BuyActions: the trader may be left before it is booked)
function Market.Bought(itemData, boughtGuildId)
    local guildId = boughtGuildId or OpenGuild()
    local key = type(itemData) == "table" and Item.KeyOfLink(itemData.itemLink) or nil
    local entry = guildId and key and seen[guildId] and seen[guildId][key] or nil
    if not entry then
        return
    end
    local id = ListingId(itemData)
    local each = entry.ids[id]
    if not each then
        return
    end
    entry.ids[id] = nil
    entry.n = math.max(0, entry.n - 1)
    for index, price in ipairs(entry.prices) do
        if price == each then
            table.remove(entry.prices, index)
            table.remove(entry.times, index)
            break
        end
    end
    cache = nil
    GSL.Count("listingsSeenBought")
end

---A page of search results the results list has just taken in.
---@param list table the list's item data by slot
---@param me string the player's account name: own listings are no competition
function Market.NotePage(list, me)
    local guildId = OpenGuild()
    if not guildId or type(list) ~= "table" then
        return
    end
    local now = GetTimeStamp()
    local currency = rawget(_G, "CURT_MONEY")
    local runs = GSL.ListedUtils.DURATION_S
    local byKey = seen[guildId]
    local noted = 0
    for _, itemData in pairs(list) do
        local price, stack = tonumber(itemData.purchasePrice), tonumber(itemData.stackCount)
        if not itemData.isGuildSpecificItem and itemData.sellerName ~= me and price and stack and price > 0 and stack > 0
            and (itemData.currencyType == nil or currency == nil or itemData.currencyType == currency) then
            local key = Item.KeyOfLink(itemData.itemLink)
            if key then
                if not byKey then
                    byKey = {}
                    seen[guildId] = byKey
                end
                local entry = byKey[key]
                if not entry then
                    entry = { at = now, n = 0, prices = {}, times = {}, ids = {} }
                    byKey[key] = entry
                    seenItems = seenItems + 1
                elseif now - entry.at > SEEN_FRESH_S then
                    entry.n, entry.prices, entry.times, entry.ids = 0, {}, {}, {}
                end
                entry.at = now
                -- The game hands the same page over again (after a purchase, on coming back to
                -- the results): a listing counts once. Before 0.20.1 four listings read as eight,
                -- which set the outlier rule going that is for five or more.
                local id = ListingId(itemData)
                if not entry.ids[id] then
                    entry.ids[id] = price / stack
                    entry.n = entry.n + 1
                    -- When it was put up, from its time left (0: the page did not say).
                    local left = tonumber(itemData.timeRemaining)
                    MarketUtils.AddPrice(entry.prices, price / stack, nil, entry.times, left and math.floor(now + left - runs) or 0)
                    noted = noted + 1
                end
            end
        end
    end
    if noted > 0 then
        cache = nil
        GSL.Count("listingsSeen", noted)
        if seenItems > SEEN_MAX_ITEMS then
            Thin()
        end
    end
end

---@param guildId integer
---@param key string
---@param now integer
---@return table|nil entry what pages seen at that store left of the item, where it is still "now"
local function SeenAt(guildId, key, now)
    local entry = seen[guildId] and seen[guildId][key]
    if entry and now - entry.at <= SEEN_MAX_AGE_S and #entry.prices > 0 then
        return entry
    end
    return nil
end

---Where an item is in a scan's item list: at one place, or, a set piece, at one for each trait,
---quality and level it was listed in.
---@param items string[] the scan's item list
---@param key string
---@param pieceName string|nil the item's name where it is a set piece
---@return integer[] positions
local function ScanPositions(items, key, pieceName)
    if not pieceName then
        if items == Store.Dict() then
            -- The one item list (a scan in the packed form): every place that holds the key (one for
            -- each text it is held under: the first alone may be one no listing names).
            return Store.PlacesOfKey(key, tonumber(string.match(key, "^(%d+)")) or 0)
        end
        return { MarketUtils.ItemPosition(items, key) }
    end
    local positions = {}
    for _, position in ipairs(MarketUtils.NamedPositions(items, pieceName)) do
        local link = StoreUtils.LinkOfKey(StoreUtils.KeyOfItem(items[position]) or "")
        if link and Item.KeyOfLink(link) == key then
            positions[#positions + 1] = position
        end
    end
    return positions
end

Market.ScanPositions = ScanPositions

---@param guildId integer
---@param key string
---@param pieceName string|nil the item's name where it is a set piece
---@param now integer
---@param me string
---@param memo table|nil positions found already, by item list (every scan in the packed form shares one)
---@return number[]|nil prices rising
---@return integer[]|nil times when each was put up, beside the prices
---@return integer listings
---@return integer at when the scan ended
local function ScannedAt(guildId, key, pieceName, now, me, memo)
    local record = Store.Traders()[guildId]
    if not ScanUtils.Valid(record) or now - record.at > SCAN_MAX_AGE_S then
        return nil, nil, 0, 0
    end
    local items = ScanUtils.ItemsOf(record)
    local positions = memo and memo[items] or ScanPositions(items, key, pieceName)
    if memo then
        memo[items] = positions
    end
    if #positions == 0 then
        return nil, nil, 0, record.at
    end
    local skip = ScanUtils.SellerPlace(record, me)
    local t0 = ScanUtils.IsPacked(record) and record.t0 or nil
    local prices, times, listings = {}, {}, 0
    for _, item in ipairs(positions) do
        for _, block in ipairs(record.blocks) do
            listings = listings + MarketUtils.BlockPrices(block, item, now, skip, prices, MarketUtils.KEEP_SCAN, times, t0)
        end
    end
    if listings == 0 then
        return nil, nil, 0, record.at
    end
    return prices, times, listings, record.at
end

---Other sellers' listings of an item at one store, then at the others, then at all of them.
---@param itemLink string
---@param guildId integer|nil the store the listing goes into (the open one where nil)
---@return table|nil { here, elsewhere, all }, each a GuildSalesLedgerMarket or nil; nil for no item
local function Read(itemLink, guildId)
    local key, _itemId, piece = Item.HeldKeyOfLink(itemLink)     -- (the item resolver's: a craft bag's link names the entry the scans hold)
    if not key then
        return nil
    end
    local pieceName = piece and Item.NameOfLink(itemLink) or nil
    guildId = guildId or OpenGuild() or 0
    local now = GetTimeStamp()
    if cache and cache.key == key and cache.guildId == guildId and now - cache.at <= CACHE_S then
        return cache
    end
    local me = GetDisplayName()
    local here = nil
    local memo = {}
    local seenHere = SeenAt(guildId, key, now)
    if seenHere then
        here = { prices = seenHere.prices, times = seenHere.times, listings = seenHere.n, at = seenHere.at, source = "seen", here = true }
    else
        local prices, times, listings, at = ScannedAt(guildId, key, pieceName, now, me, memo)
        if prices then
            here = { prices = prices, times = times, listings = listings, at = at, source = "scan", here = true }
        end
    end
    -- The other stores, pages and scans together: the newest of them dates the answer.
    local elsewhere = nil
    local prices, times, listings, at = {}, {}, 0, 0
    for otherId, byKey in pairs(seen) do
        local entry = otherId ~= guildId and byKey[key]
        if entry and now - entry.at <= SEEN_MAX_AGE_S then
            for index, each in ipairs(entry.prices) do
                MarketUtils.AddPrice(prices, each, MarketUtils.KEEP_SCAN, times, entry.times[index])
            end
            listings, at = listings + entry.n, math.max(at, entry.at)
        end
    end
    for otherId in pairs(Store.Traders()) do
        if otherId ~= guildId then
            local scanned, scannedTimes, count, scanAt = ScannedAt(otherId, key, pieceName, now, me, memo)
            if scanned then
                for index, each in ipairs(scanned) do
                    MarketUtils.AddPrice(prices, each, MarketUtils.KEEP_SCAN, times, scannedTimes[index])
                end
                listings, at = listings + count, math.max(at, scanAt)
            end
        end
    end
    if listings > 0 then
        elsewhere = { prices = prices, times = times, listings = listings, at = at, source = "elsewhere", here = false }
    end
    -- Every store together: the one store's alone, the others' alone, or the two as one list.
    local all = here or elsewhere
    if here and elsewhere then
        local both, bothTimes = {}, {}
        for _, part in ipairs({ here, elsewhere }) do
            for index, each in ipairs(part.prices) do
                MarketUtils.AddPrice(both, each, MarketUtils.KEEP_SCAN, bothTimes, part.times[index])
            end
        end
        all = { prices = both, times = bothTimes, listings = here.listings + elsewhere.listings, at = math.max(here.at, elsewhere.at), source = "everywhere", here = false }
    end
    cache = { key = key, guildId = guildId, at = now, here = here, elsewhere = elsewhere, all = all }
    return cache
end

---What an item is listed for by other sellers, as far as the ledger has seen: at the store the
---listing goes into where anything is known of it there, else at the others.
---@param itemLink string
---@param guildId integer|nil the store the listing goes into (the open one where nil)
---@return GuildSalesLedgerMarket|nil nil where nothing is known
function Market.For(itemLink, guildId)
    local read = Read(itemLink, guildId)
    return read and (read.here or read.elsewhere) or nil
end

---The same over every store known together, the one the listing goes into included.
---@param itemLink string
---@param guildId integer|nil
---@return GuildSalesLedgerMarket|nil nil where nothing is known
function Market.Everywhere(itemLink, guildId)
    local read = Read(itemLink, guildId)
    return read and read.all or nil
end

---@return integer items remembered from pages seen
function Market.SeenItems()
    return seenItems
end

---Forget what pages left (tests; the scans are the store's).
function Market.Reset()
    seen, seenItems, cache = {}, 0, nil
end

GSL.Market = Market

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("MarketActions")
end
