-- GuildSalesLedgerListedActions.lua: where the player's own listings are, guild by guild, and
-- the tooltip lines that say where an item is listed and where it is not.
--
-- The game tells an add-on its own listings one guild at a time, and only once the Listings tab
-- of a guild store has fetched them. So the ledger keeps what it learns, per guild:
--   the whole list    whenever the game has fetched it (the Listings tab) or shortened it (a
--                     listing cancelled): read off the game's own list a moment later;
--   a listing made    the game's request to post names the item, the stack and the price; it is
--                     kept once the trader confirms, with the item's Fair Price for one as the
--                     Create Listing screen read it (Tooltip.FairPrice), which a read of the game's
--                     list after keeps (ListedUtils.CarryFair);
--   a listing sold    the guild's history says the player sold that item, stack and price there:
--                     the listing is taken out and the sale remembered, and its Fair Price and
--                     when it was put up go to the journal with the sale (Listed.OnOwnSale).
-- Nothing is requested: a guild whose Listings tab was never opened is "not read".
--
-- While a guild store is open, an item's tooltip says which of the player's guilds hold a
-- listing of it and which do not, the last ones with a recent own sale where there was one.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local Item = GSL.Item
local Store = GSL.Store
local ListedUtils = GSL.ListedUtils

local Listed = {}

local READ_DELAY_MS = 250       -- after the trading house answers: the game's list is in place by then

local state = "not set up yet"
local open = false
local pendingPost = nil         -- { key, stack, price } between the request to post and the answer
local readQueued = false
local postHooked = false

---@param guildId integer
---@return string
local function GuildName(guildId)
    local record = Store.Record(guildId)
    if record and record.name and record.name ~= "" then
        return record.name
    end
    local getName = rawget(_G, "GetGuildName")
    local name = type(getName) == "function" and getName(guildId) or nil
    if type(name) == "string" and name ~= "" then
        return name
    end
    return "Guild " .. tostring(guildId)
end

---@param guildId integer
---@param create boolean
---@return GuildSalesLedgerListed|nil
local function Record(guildId, create)
    local guilds = Store.Listed().guilds
    local record = guilds[guildId]
    if not ListedUtils.Valid(record) then
        if not create then
            return nil
        end
        record = ListedUtils.NewRecord(GuildName(guildId))
        guilds[guildId] = record
    end
    return record
end

---Rows kept while every trait of a set piece had a key of its own are keyed anew, once: each
---row's item is asked about (the player's own listings, 30 a guild at most).
local function Rekey()
    local world = Store.Listed()
    if world.keys == StoreUtils.KEYS then
        return
    end
    world.keys = StoreUtils.KEYS
    local changed = 0
    for _, record in pairs(world.guilds) do
        if ListedUtils.Valid(record) then
            for index, row in ipairs(record.rows) do
                local key, stack, price, expiry = ListedUtils.ReadRow(row)
                local link = key and StoreUtils.LinkOfKey(key)
                local keyNow = link and Item.KeyOfLink(link)
                if keyNow and keyNow ~= key then
                    record.rows[index] = ListedUtils.Row(keyNow, stack, price, expiry, (select(5, ListedUtils.ReadRow(row))))
                    changed = changed + 1
                end
            end
        end
    end
    GSL.Log("own listings keyed anew: %d row(s) are a set piece's now", changed)
end

---@param name string a game function
---@return boolean an add-on may call it here
local function Callable(name)
    local isPrivate, isProtected = rawget(_G, "IsPrivateFunction"), rawget(_G, "IsProtectedFunction")
    if type(isPrivate) == "function" and isPrivate(name) then
        return false
    end
    if type(isProtected) == "function" and isProtected(name) then
        return false
    end
    return type(rawget(_G, name)) == "function"
end

---The guilds the player may sell in, in the game's order.
---@return integer[]
local function SellingGuilds()
    local ids = {}
    local mayAsk = Callable("DoesPlayerHaveGuildPermission") and rawget(_G, "GUILD_PERMISSION_STORE_SELL") ~= nil
    local storeAsk = Callable("DoesGuildHavePrivilege") and rawget(_G, "GUILD_PRIVILEGE_TRADING_HOUSE") ~= nil
    for index = 1, GetNumGuilds() do
        local guildId = GetGuildId(index)
        if guildId and guildId ~= 0 then
            local may = true
            if mayAsk then
                local ok, answer = pcall(DoesPlayerHaveGuildPermission, guildId, GUILD_PERMISSION_STORE_SELL)
                may = not ok or answer ~= false
            end
            if may and storeAsk then
                -- A guild too small to have a store is none to list in.
                local ok, answer = pcall(DoesGuildHavePrivilege, guildId, GUILD_PRIVILEGE_TRADING_HOUSE)
                may = not ok or answer ~= false
            end
            if may then
                ids[#ids + 1] = guildId
            end
        end
    end
    return ids
end

---Read the game's own list of the player's listings in the guild store that is open.
local function ReadList()
    readQueued = false
    if not open then
        return
    end
    local guildId = GSL.Market.OpenGuild()
    if not guildId or not Callable("GetNumTradingHouseListings") or not Callable("GetTradingHouseListingItemInfo") or not Callable("GetTradingHouseListingItemLink") then
        return
    end
    local now = GetTimeStamp()
    local rows, unread = {}, 0
    for index = 1, GetNumTradingHouseListings() or 0 do
        local key = Item.KeyOfLink(GetTradingHouseListingItemLink(index))
        local _icon, _name, _quality, stack, _seller, timeRemaining, price = GetTradingHouseListingItemInfo(index)
        stack, price = tonumber(stack), tonumber(price)
        if key and stack and price and stack > 0 then
            rows[#rows + 1] = ListedUtils.Row(key, math.floor(stack), math.floor(price), now + math.max(0, math.floor(tonumber(timeRemaining) or 0)))
        else
            unread = unread + 1
        end
    end
    local record = Record(guildId, true)
    -- (The Fair Price each was posted with is not on the game's list: kept from the rows held for the same posting.)
    ListedUtils.CarryFair(record.rows, rows)
    record.name, record.at, record.rows = GuildName(guildId), now, rows
    GSL.Count("listingsRead")
    GSL.Log("own listings in %s (%d): %d read off the game's list%s", record.name, guildId, #rows, unread > 0 and GSL.Fmt(", %d could not be read", unread) or "")
end

local function QueueRead()
    if not readQueued then
        readQueued = true
        zo_callLater(GSL.Guard("ListedRead", ReadList), READ_DELAY_MS)
    end
end

---After the game's RequestPostItemOnTradingHouse(bag, slot, quantity, price): what is being listed, and the item's Fair
---Price for one now: the tooltip's, which the Create Listing screen shows (Tooltip.FairPrice: the Market's index where it
---is in hand, else one item's read of the scans kept), for its sale to carry into the journal (the plan's E6). None where
---it cannot be read; the listing is kept either way.
local function OnPostRequested(bag, slot, quantity, price)
    local link = GetItemLink(bag, slot)
    local key = Item.KeyOfLink(link)
    quantity, price = tonumber(quantity), tonumber(price)
    pendingPost = key and quantity and price and { key = key, stack = math.floor(quantity), price = math.floor(price) } or nil
    local Tooltip = GSL.Tooltip
    if pendingPost and Tooltip and Tooltip.FairPrice then
        local ok, fair = pcall(Tooltip.FairPrice, link)
        pendingPost.fair = ok and tonumber(fair) or nil
    end
end

local function HookPost()
    if postHooked or type(rawget(_G, "SecurePostHook")) ~= "function" or not Callable("RequestPostItemOnTradingHouse") then
        return
    end
    postHooked = true
    SecurePostHook(_G, "RequestPostItemOnTradingHouse", GSL.Guard("ListedPost", OnPostRequested))
end

local function OnOpen()
    open, pendingPost = true, nil
    HookPost()
    Rekey()
end

local function OnClose()
    open, pendingPost = false, nil
end

local function OnResponse(_event, responseType, result)
    local succeeded = result == TRADING_HOUSE_RESULT_SUCCESS
    if responseType == rawget(_G, "TRADING_HOUSE_RESULT_POST_PENDING") then
        local posted = pendingPost
        pendingPost = nil
        local guildId = succeeded and posted and GSL.Market.OpenGuild()
        if guildId then
            local record = Record(guildId, true)
            record.rows[#record.rows + 1] = ListedUtils.Row(posted.key, posted.stack, posted.price, GetTimeStamp() + ListedUtils.DURATION_S, posted.fair)
            GSL.Count("listingsPosted")
        end
    elseif succeeded and (responseType == rawget(_G, "TRADING_HOUSE_RESULT_LISTINGS_PENDING") or responseType == rawget(_G, "TRADING_HOUSE_RESULT_CANCEL_SALE_PENDING")) then
        -- The game's own list is current at both moments: just fetched, or just shortened.
        QueueRead()
    end
end

---The guild's history says the player sold something there (CaptureActions, as it reads a sale).
---@param guildId integer
---@param key string
---@param quantity integer
---@param price integer gold for the stack
---@param time integer
---@return integer|nil listedAt when the listing it was out of was put up (FinderUtils.ListedAt of its expiry: the last
---posting, where it was taken down and put up anew); nil where no listing kept was matched
---@return number|nil fair the Fair Price for one that listing was posted with; nil where none was kept
function Listed.OnOwnSale(guildId, key, quantity, price, time)
    Rekey()
    local world = Store.Listed()
    local record = Record(guildId, false)
    local listedAt, fair = nil, nil
    -- A sale from before the game's list was last read is not in that list: it takes nothing out
    -- (a second listing of the same item, stack and price would go otherwise).
    if record and time >= record.at then
        local removed, expiry, posted = ListedUtils.RemoveSold(record.rows, key, quantity, price, time)
        if removed then
            GSL.Count("listingsSold")
            listedAt, fair = GSL.FinderUtils.ListedAt(expiry), posted
        end
    end
    local sold = world.sold[guildId]
    if type(sold) ~= "table" then
        sold = {}
        world.sold[guildId] = sold
    end
    local last = ListedUtils.ReadSold(sold[key])
    if not last or time > last then
        sold[key] = ListedUtils.SoldText(time, quantity, price)
    end
    return listedAt, fair
end

---An item's standing in each guild the player may sell in.
---@param key string
---@param now integer
---@return table[] guilds { guildId, name, read, count, each, soldAt }
function Listed.Standing(key, now)
    local world = Store.Listed()
    local soldSince = now - GSL.Fixed.tooltipDays * 86400
    local guilds = {}
    for _, guildId in ipairs(SellingGuilds()) do
        local record = Record(guildId, false)
        local count, each = 0, nil
        if record then
            count, each = ListedUtils.Of(record, key, now)
        end
        local soldAt = ListedUtils.ReadSold(type(world.sold[guildId]) == "table" and world.sold[guildId][key] or nil)
        if soldAt and soldAt < soldSince then
            soldAt = nil
        end
        guilds[#guilds + 1] = { guildId = guildId, name = GuildName(guildId), read = record ~= nil and record.at > 0, count = count, each = each, soldAt = soldAt }
    end
    return guilds
end

---The tooltip's lines for an item, while a guild store is open.
---@param itemLink string
---@return string[]|nil
function Listed.TooltipLines(itemLink)
    -- (Where it is listed, a switch through 0.37.3, is fixed on: the lean pass, 2026-12-07.)
    if not open then
        return nil
    end
    local key = Item.KeyOfLink(itemLink)
    if not key then
        return nil
    end
    local now = GetTimeStamp()
    return ListedUtils.Lines(Listed.Standing(key, now), now)
end

---Drop what has run out: listings past their 30 days, sales older than the ledger keeps.
local function Upkeep()
    local world = Store.Listed()
    local now = GetTimeStamp()
    -- (As long as the sales' lines are kept, 90 days; through 0.32.0 the Keep setting.)
    local cutoff = now - GSL.StoreUtils.KEEP_DAYS * 86400
    for guildId, record in pairs(world.guilds) do
        if ListedUtils.Valid(record) then
            ListedUtils.DropExpired(record.rows, now)
        else
            world.guilds[guildId] = nil
        end
    end
    for guildId, sold in pairs(world.sold) do
        if type(sold) == "table" then
            for key, text in pairs(sold) do
                local time = ListedUtils.ReadSold(text)
                if not time or time < cutoff then
                    sold[key] = nil
                end
            end
        else
            world.sold[guildId] = nil
        end
    end
end

---@return integer guilds whose listings were read whole
---@return integer listings kept
function Listed.Totals()
    local guilds, listings = 0, 0
    for _, record in pairs(Store.Listed().guilds) do
        if ListedUtils.Valid(record) then
            guilds = guilds + (record.at > 0 and 1 or 0)
            listings = listings + #record.rows
        end
    end
    return guilds, listings
end

---@return boolean a guild store is open
function Listed.IsOpen()
    return open
end

---Register for the trading house's events, once the saved variables are loaded.
---@return boolean ready
function Listed.Initialize()
    local opened, closed, response = rawget(_G, "EVENT_OPEN_TRADING_HOUSE"), rawget(_G, "EVENT_CLOSE_TRADING_HOUSE"), rawget(_G, "EVENT_TRADING_HOUSE_RESPONSE_RECEIVED")
    if not opened or not closed or not response or rawget(_G, "TRADING_HOUSE_RESULT_LISTINGS_PENDING") == nil then
        state = "this client names no trading house events: own listings are not kept"
        return false
    end
    Upkeep()
    EVENT_MANAGER:RegisterForEvent(GSL.name .. "_ListedOpen", opened, GSL.Guard("ListedOpen", OnOpen))
    EVENT_MANAGER:RegisterForEvent(GSL.name .. "_ListedClose", closed, GSL.Guard("ListedClose", OnClose))
    EVENT_MANAGER:RegisterForEvent(GSL.name .. "_ListedResponse", response, GSL.Guard("ListedResponse", OnResponse))
    local guilds, listings = Listed.Totals()
    state = GSL.Fmt("own listings kept: %d listing(s), %d guild(s) read whole", listings, guilds)
    return true
end

---@return string
function Listed.StateText()
    return state
end

GSL.Listed = Listed

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("ListedActions")
end
