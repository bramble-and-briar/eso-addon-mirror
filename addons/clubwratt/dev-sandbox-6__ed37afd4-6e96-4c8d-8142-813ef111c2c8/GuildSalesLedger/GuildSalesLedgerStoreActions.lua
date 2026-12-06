-- GuildSalesLedgerStoreActions.lua: the ledger in saved variables.
--
-- One ledger per megaserver (GetWorldName), since an account's NA and EU guilds share the saved
-- variables file. Its text forms are StoreUtils'. Held beside it, for this UI load only: the
-- item index (item id -> position in the item list) and each guild's read ranges as numbers.
-- The megaserver's trader scans live in the same record; ScanActions keeps them.
--
-- A sale names its item by the item's key, and what a key is has changed once (StoreUtils.KEYS:
-- a set piece became one item whatever its trait). A ledger kept under other keys is not
-- rewritten: its sales are dropped and read again, since the game keeps its guilds' history on
-- the client for as long as the ledger keeps sales, and reading it asks the game about no more
-- items than rewriting would.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils

local Store = {}

local MAX_RANGES = 24

---@type GuildSalesLedgerWorld|nil
local world = nil
local worldName = "?"
local byId = nil    -- item id -> position, or a list of positions where one id is sold in several forms
local ranges = {}   -- guild id -> number[]
local generation = 0 -- bumped whenever items or blocks change, so a renumbering can tell its reading is stale

local function NewWorld()
    return { items = {}, guilds = {}, traders = {}, keys = StoreUtils.KEYS }
end

---Drop what a ledger kept under other keys holds by key: the sales with their items, and the
---own sales remembered per item. The read ranges go with the guilds' records, so the history
---the game holds is read again under today's keys.
---@param saved GuildSalesLedgerWorld
local function DropOldKeys(saved)
    local sales = 0
    for _, record in pairs(saved.guilds) do
        sales = sales + (type(record) == "table" and tonumber(record.n) or 0)
    end
    saved.items, saved.guilds, saved.keys = {}, {}, StoreUtils.KEYS
    if type(saved.listed) == "table" then
        saved.listed.sold = {}
    end
    GSL.Log("the ledger's items are keyed anew (a set piece is one item whatever its trait, quality and level): %d sale(s) dropped, to be read again from the game's history", sales)
end

---Point the store at this megaserver's ledger, creating it on first use.
function Store.Initialize()
    local savedVars = GSL.state.savedVars
    if type(savedVars.worlds) ~= "table" then
        savedVars.worlds = {}
    end
    local getWorldName = rawget(_G, "GetWorldName")
    worldName = type(getWorldName) == "function" and tostring(getWorldName()) or "?"
    local saved = savedVars.worlds[worldName]
    if type(saved) ~= "table" or type(saved.items) ~= "table" or type(saved.guilds) ~= "table" then
        saved = NewWorld()
        savedVars.worlds[worldName] = saved
    end
    if saved.keys ~= StoreUtils.KEYS then
        DropOldKeys(saved)
    end
    world = saved
    byId = nil
    ranges = {}
end

---@return string
function Store.WorldName()
    return worldName
end

---@return string[] the item list; a sale names an item by its position here
function Store.Items()
    return world.items
end

---@param position integer
---@return string|nil key
---@return integer quality
---@return string name
function Store.Item(position)
    return StoreUtils.ReadItem(world.items[position])
end

local function AddToIndex(index, position, text)
    local id = tonumber(string.match(text, "^(%d+)"))
    if not id then
        return
    end
    local entry = index[id]
    if entry == nil then
        index[id] = position
    elseif type(entry) == "number" then
        index[id] = { entry, position }
    else
        entry[#entry + 1] = position
    end
end

local function Index()
    if not byId then
        byId = {}
        for position, text in ipairs(world.items) do
            AddToIndex(byId, position, text)
        end
    end
    return byId
end

---@param key string Item.KeyOfLink's
---@param itemId integer
---@return integer|nil position
function Store.FindItem(key, itemId)
    local entry = Index()[itemId]
    if not entry then
        return nil
    end
    local items, prefix = world.items, key .. ";"
    if type(entry) == "number" then
        return string.sub(items[entry], 1, #prefix) == prefix and entry or nil
    end
    for _, position in ipairs(entry) do
        if string.sub(items[position], 1, #prefix) == prefix then
            return position
        end
    end
    return nil
end

---Where the ledger holds the item an item text of another list names (a trader scan's), found
---without a string being made of its key.
---@param text string an entry of an item list, "key;quality;name"
---@param itemId integer the id its key begins with
---@return integer|nil position
function Store.FindItemLike(text, itemId)
    local entry = Index()[itemId]
    if not entry then
        return nil
    end
    local items = world.items
    if type(entry) == "number" then
        return StoreUtils.SameKey(items[entry], text) and entry or nil
    end
    for _, position in ipairs(entry) do
        if StoreUtils.SameKey(items[position], text) then
            return position
        end
    end
    return nil
end

---What the ledger holds under an item id, in whatever subtype, level and instance.
---@param itemId integer
---@return integer|integer[]|nil one position, the positions where the id is held in several forms (not to be changed), or nil
function Store.HeldUnderId(itemId)
    return Index()[itemId]
end

---@return integer ids the ledger holds under more than one key (for the log)
function Store.IdsInSeveralForms()
    local several = 0
    for _, entry in pairs(Index()) do
        if type(entry) == "table" then
            several = several + 1
        end
    end
    return several
end

---@param key string
---@param quality integer
---@param name string
---@return integer position
function Store.AddItem(key, quality, name)
    local items = world.items
    local position = #items + 1
    items[position] = StoreUtils.ItemText(key, quality, name)
    AddToIndex(Index(), position, items[position])
    generation = generation + 1
    return position
end

---@return integer[] guild ids with a record, lowest first
function Store.GuildIds()
    local ids = {}
    for guildId in pairs(world.guilds) do
        ids[#ids + 1] = guildId
    end
    table.sort(ids)
    return ids
end

---@param guildId integer
---@return GuildSalesLedgerGuild|nil
function Store.Record(guildId)
    return world.guilds[guildId]
end

---A guild's record, created on first use; a name given replaces the one held.
---@param guildId integer
---@param name string|nil
---@return GuildSalesLedgerGuild
function Store.Guild(guildId, name)
    local record = world.guilds[guildId]
    if type(record) ~= "table" or type(record.blocks) ~= "table" or type(record.bn) ~= "table" or type(record.bo) ~= "table" then
        record = { name = "", blocks = {}, bn = {}, bo = {}, cov = {}, n = 0 }
        world.guilds[guildId] = record
        ranges[guildId] = nil
    end
    if name and name ~= "" then
        record.name = name
    end
    return record
end

---@param guildId integer
---@return number[] the event id ranges already read (StoreUtils), as numbers
function Store.Ranges(guildId)
    local list = ranges[guildId]
    if not list then
        list = StoreUtils.RangesFromText(Store.Guild(guildId).cov)
        ranges[guildId] = list
    end
    return list
end

---Mark every event id from lo to hi as read.
---@param guildId integer
---@param lo number
---@param hi number
function Store.AddRange(guildId, lo, hi)
    local list = Store.Ranges(guildId)
    StoreUtils.AddRange(list, lo, hi)
    StoreUtils.TrimRanges(list, MAX_RANGES)
    Store.Guild(guildId).cov = StoreUtils.RangesToText(list)
end

---@param guildId integer
---@param records string[] encoded sales
---@param times integer[] their times
function Store.AppendSales(guildId, records, times)
    if #records == 0 then
        return
    end
    local record = Store.Guild(guildId)
    StoreUtils.Pack(record.blocks, record.bn, record.bo, records, times)
    record.n = (record.n or 0) + #records
    generation = generation + 1
end

---@return integer when the game was last asked for this megaserver's guild history, seconds since 1970 (0: never)
function Store.FetchedAt()
    return tonumber(world.fetchedAt) or 0
end

---@param time integer
function Store.SetFetchedAt(time)
    world.fetchedAt = time
end

---@return table<integer, GuildSalesLedgerTrader> this megaserver's trader scans, by guild id (ScanActions keeps them)
function Store.Traders()
    if type(world.traders) ~= "table" then
        world.traders = {}
    end
    return world.traders
end

---@return table this megaserver's listings that went: { v, traders = { [guildId] = record } } (GoneActions keeps them, GoneUtils says what a record is)
function Store.Gone()
    local gone = world.gone
    if type(gone) ~= "table" or type(gone.traders) ~= "table" then
        gone = { v = GSL.GoneUtils.VERSION, traders = {} }
        world.gone = gone
    end
    return gone
end

---@return GuildSalesLedgerListedWorld this megaserver's own listings by guild, and the last own sale per guild and item (ListedActions keeps them)
function Store.Listed()
    local listed = world.listed
    if type(listed) ~= "table" then
        listed = {}
        world.listed = listed
    end
    if type(listed.guilds) ~= "table" then
        listed.guilds = {}
    end
    if type(listed.sold) ~= "table" then
        listed.sold = {}
    end
    return listed
end

---@return integer a number that changes whenever an item or a sale is added or dropped
function Store.Generation()
    return generation
end

---@param guildId integer
---@return integer|nil time of the newest sale held for the guild
function Store.NewestTime(guildId)
    local record = world.guilds[guildId]
    local newest = nil
    if record then
        for _, time in ipairs(record.bn) do
            if not newest or time > newest then
                newest = time
            end
        end
    end
    return newest
end

---Drop every block whose newest sale is older than the cutoff.
---@param cutoff integer seconds since 1970
---@return integer sales dropped
function Store.Prune(cutoff)
    local dropped = 0
    for _, record in pairs(world.guilds) do
        for k = #record.blocks, 1, -1 do
            if (record.bn[k] or 0) < cutoff then
                local sales = StoreUtils.CountSales(record.blocks[k])
                table.remove(record.blocks, k)
                table.remove(record.bn, k)
                table.remove(record.bo, k)
                record.n = math.max(0, (record.n or 0) - sales)
                dropped = dropped + sales
            end
        end
    end
    if dropped > 0 then
        generation = generation + 1
    end
    return dropped
end

---Replace the item list and every guild's blocks in one step (a renumbering). Refused when
---anything was added or dropped since the renumbering read the ledger.
---@param items string[]
---@param blocksByGuild table<integer, string[]>
---@param readAtGeneration integer Store.Generation() when the renumbering began
---@return boolean replaced
function Store.Replace(items, blocksByGuild, readAtGeneration)
    if readAtGeneration ~= generation then
        return false
    end
    for guildId, record in pairs(world.guilds) do
        local blocks = blocksByGuild[guildId]
        if type(blocks) ~= "table" or #blocks ~= #record.blocks then
            return false
        end
    end
    world.items = items
    for guildId, record in pairs(world.guilds) do
        record.blocks = blocksByGuild[guildId]
    end
    byId = nil
    generation = generation + 1
    return true
end

---Forget every sale and every item of this megaserver.
function Store.Forget()
    world.items = {}
    world.guilds = {}
    byId = nil
    ranges = {}
    generation = generation + 1
end

---@return integer sales
---@return integer items
---@return integer bytes what the ledger's text costs in memory, roughly
---@return integer blocks
function Store.Totals()
    local sales, blocks = 0, 0
    local bytes = StoreUtils.BytesOf(world.items)
    for _, record in pairs(world.guilds) do
        sales = sales + (record.n or 0)
        blocks = blocks + #record.blocks
        bytes = bytes + StoreUtils.BytesOf(record.blocks) + 32 * #record.blocks
    end
    return sales, #world.items, bytes, blocks
end

GSL.Store = Store
