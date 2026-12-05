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
-- other stores' pages and scans together.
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

local seen = {}                     -- guildId -> key -> { at, n, prices (rising) }
local seenItems = 0
local cache = nil                   -- { key, guildId, at, answer }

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
                    entry = { at = now, n = 0, prices = {} }
                    byKey[key] = entry
                    seenItems = seenItems + 1
                elseif now - entry.at > SEEN_FRESH_S then
                    entry.n, entry.prices = 0, {}
                end
                entry.at = now
                entry.n = entry.n + 1
                MarketUtils.AddPrice(entry.prices, price / stack)
                noted = noted + 1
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

---@param guildId integer
---@param key string
---@param pieceName string|nil the item's name where it is a set piece
---@param now integer
---@param me string
---@return number[]|nil prices rising
---@return integer listings
---@return integer at when the scan ended
local function ScannedAt(guildId, key, pieceName, now, me)
    local record = Store.Traders()[guildId]
    if not ScanUtils.Valid(record) or now - record.at > SCAN_MAX_AGE_S then
        return nil, 0, 0
    end
    local positions = ScanPositions(record.items, key, pieceName)
    if #positions == 0 then
        return nil, 0, record.at
    end
    local skip = MarketUtils.SellerPosition(record.sellers, me)
    local prices, listings = {}, 0
    for _, item in ipairs(positions) do
        for _, block in ipairs(record.blocks) do
            listings = listings + MarketUtils.BlockPrices(block, item, now, skip, prices)
        end
    end
    if listings == 0 then
        return nil, 0, record.at
    end
    return prices, listings, record.at
end

---What an item is listed for by other sellers, as far as the ledger has seen.
---@param itemLink string
---@param guildId integer|nil the store the listing goes into (the open one where nil)
---@return GuildSalesLedgerMarket|nil nil where nothing is known
function Market.For(itemLink, guildId)
    local key, _itemId, piece = Item.KeyOfLink(itemLink)
    if not key then
        return nil
    end
    local pieceName = piece and Item.NameOfLink(itemLink) or nil
    guildId = guildId or OpenGuild() or 0
    local now = GetTimeStamp()
    if cache and cache.key == key and cache.guildId == guildId and now - cache.at <= CACHE_S then
        return cache.answer
    end
    local me = GetDisplayName()
    local answer = nil
    local here = SeenAt(guildId, key, now)
    if here then
        answer = { prices = here.prices, listings = here.n, at = here.at, source = "seen", here = true }
    end
    if not answer then
        local prices, listings, at = ScannedAt(guildId, key, pieceName, now, me)
        if prices then
            answer = { prices = prices, listings = listings, at = at, source = "scan", here = true }
        end
    end
    if not answer then
        -- The other stores, pages and scans together: the newest of them dates the answer.
        local prices, listings, at = {}, 0, 0
        for otherId, byKey in pairs(seen) do
            local entry = otherId ~= guildId and byKey[key]
            if entry and now - entry.at <= SEEN_MAX_AGE_S then
                for _, each in ipairs(entry.prices) do
                    MarketUtils.AddPrice(prices, each)
                end
                listings, at = listings + entry.n, math.max(at, entry.at)
            end
        end
        for otherId in pairs(Store.Traders()) do
            if otherId ~= guildId then
                local scanned, count, scanAt = ScannedAt(otherId, key, pieceName, now, me)
                if scanned then
                    for _, each in ipairs(scanned) do
                        MarketUtils.AddPrice(prices, each)
                    end
                    listings, at = listings + count, math.max(at, scanAt)
                end
            end
        end
        if listings > 0 then
            answer = { prices = prices, listings = listings, at = at, source = "elsewhere", here = false }
        end
    end
    cache = { key = key, guildId = guildId, at = now, answer = answer }
    return answer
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
