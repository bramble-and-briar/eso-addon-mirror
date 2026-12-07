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
    return { items = {}, guilds = {}, traders = {}, keys = StoreUtils.KEYS, dict = {} }
end

-- ---------------------------------------------------------------- the one item list
-- Every scan in the packed form names its items by a place in one list, world.dict, where each
-- scan in today's form had a list of its own (the storage rework, step 2; the user, 2026-12-06
-- 15:00: "I don't know how many copies of records we need to keep"): an item's text,
-- "key;quality;name", is held once for every scan. A place no record names any longer is
-- freed ("", by the daily pass) and given to the next new item: nothing is renumbered.
-- The lookup from a text to its place is by the item's id (the number its key begins with): the
-- id's first place, and beside the list one number a place, the next place of the same id (0:
-- none). Made at the first need of a UI load and kept. (A list of places an id took a table an
-- id held in several forms: 0.96 MB for the memory harness's 19,332 places, where this takes
-- about a third of it.)
local dictById = nil    -- item id -> its first place
local dictNext = nil    -- place -> the next place of the same id; 0: none
local dictFree = nil    -- the free places, the lowest last

local function DictIndex()
    if not dictById then
        dictById, dictNext, dictFree = {}, {}, {}
        local dict = Store.Dict()
        for place = 1, #dict do
            dictNext[place] = 0
        end
        for place = #dict, 1, -1 do
            local text = dict[place]
            local id = type(text) == "string" and StoreUtils.ItemNumbers(text) or nil
            if id then
                dictNext[place] = dictById[id] or 0
                dictById[id] = place
            else
                dictFree[#dictFree + 1] = place
            end
        end
    end
    return dictById
end

---@return string[] the one item list: a scan in the packed form names an item by its place here ("" is a free place)
function Store.Dict()
    if type(world.dict) ~= "table" then
        world.dict = {}
    end
    return world.dict
end

---@param text string an item's text, "key;quality;name"
---@param itemId integer the id its key begins with
---@return integer|nil place where the one item list holds that text
function Store.PlaceOf(text, itemId)
    local place, dict = DictIndex()[itemId], world.dict
    while place and place > 0 do
        if dict[place] == text then
            return place
        end
        place = dictNext[place]
    end
    return nil
end

---@param key string an item's key
---@param itemId integer
---@return integer|nil place a place of the one item list that holds an item of that key: the lowest where no lookup is held or it was just made, the newest made since where one is held (a writer's use: any place of the key will do; a reader asks Store.PlacesOfKey for them all)
function Store.PlaceOfKey(key, itemId)
    local IsKeyOf = StoreUtils.IsKeyOf
    if not dictById then
        -- No lookup held (none made yet this UI load, or let go: Store.ReleaseLookup): the list is
        -- walked, the lowest place first as a lookup just made has it, and none is built for it.
        local dict = Store.Dict()
        for at = 1, #dict do
            local text = dict[at]
            if type(text) == "string" and IsKeyOf(key, text) then
                return at
            end
        end
        return nil
    end
    local place, dict = DictIndex()[itemId], world.dict
    while place and place > 0 do
        if IsKeyOf(key, dict[place]) then
            return place
        end
        place = dictNext[place]
    end
    return nil
end

---Let the lookup of the one item list go (item id -> its places, and the free places): a writer
---makes it anew at its first need (Store.Place: a scan's first listing), a reader walks the list.
---Called where the conversion and the daily pass end: both write through it away from a trader,
---and a UI load in which no trader is scanned then holds none (about half a megabyte at 14,000
---items by LuaJIT's count, 0.8 to 0.9 at Lua 5.1's sizes; the review of the storage release, the
---harness question. The owner, 2026-12-06: "the focus for development right now is just on
---minimizing memory"). A scan's own is kept from that scan on, as before: making it anew at every
---trader would put its half megabyte of building where the pool stands highest.
function Store.ReleaseLookup()
    dictById, dictNext, dictFree = nil, nil, nil
end

---@return boolean held the lookup of the one item list is made and held (tests, the log)
function Store.LookupHeld()
    return dictById ~= nil
end

---Every place of the one item list holding an item of a key (one key may be held under several texts).
---@param key string
---@param itemId integer
---@return integer[]
function Store.PlacesOfKey(key, itemId)
    local IsKeyOf = StoreUtils.IsKeyOf
    if not dictById then
        -- A reader (an item's tooltip, its Sales view) builds no lookup: that is made by the first
        -- writer of a UI load (a scan, the conversion) and kept, about half a megabyte at 14,000
        -- items. The list is walked instead, a comparison of bytes a place and no string made.
        local places, dict = {}, Store.Dict()
        for place = 1, #dict do
            local text = dict[place]
            if type(text) == "string" and IsKeyOf(key, text) then
                places[#places + 1] = place
            end
        end
        return places
    end
    local places, place, dict = {}, DictIndex()[itemId], world.dict
    while place and place > 0 do
        if IsKeyOf(key, dict[place]) then
            places[#places + 1] = place
        end
        place = dictNext[place]
    end
    return places
end

---The place of an item's text in the one item list, added where it is new (in a free place first).
---@param text string
---@param itemId integer
---@return integer place
function Store.Place(text, itemId)
    local place = Store.PlaceOf(text, itemId)
    if place then
        return place
    end
    local dict = Store.Dict()
    place = table.remove(dictFree) or (#dict + 1)
    dict[place] = text
    dictNext[place] = dictById[itemId] or 0
    dictById[itemId] = place
    return place
end

---Free a place no record names any longer: it is given to the next new item (the daily pass's).
---@param place integer
function Store.FreePlace(place)
    local dict = Store.Dict()
    local text = dict[place]
    if type(text) ~= "string" or text == "" then
        return
    end
    -- A listing that went names its item by place too (GoneActions): such a place stays its item's.
    if GSL.Gone and GSL.Gone.Names and GSL.Gone.Names(place) then
        GSL.Log("item list: place %d (%s) not freed: a listing that went names it", place, text)
        return
    end
    local id = StoreUtils.ItemNumbers(text)
    local at = DictIndex()[id]
    if at == place then
        dictById[id] = dictNext[place] > 0 and dictNext[place] or nil
    else
        while at and at > 0 do
            if dictNext[at] == place then
                dictNext[at] = dictNext[place]
                break
            end
            at = dictNext[at]
        end
    end
    dictNext[place] = 0
    if place == #dict then
        dict[place] = nil       -- the last: the list is shorter, no free place is left behind
        dictNext[place] = nil
        return
    end
    dict[place] = ""
    dictFree[#dictFree + 1] = place
    table.sort(dictFree, function(a, b) return a > b end)
end

---Free every place of the one item list that no record names (the daily pass's tidying: `named`
---holds the places its marking found). The list is written in place; the lookup, where it is
---held, is put right in place (each freed place taken out of its id's chain); the free places are
---gathered once, the lowest last, so the next new item takes the lowest. Trailing free places
---leave the list. Nothing is renumbered: a place still named keeps its number.
---@param named table<integer, boolean> the places some scan, gone listing or gone line names
---@return integer freed
function Store.FreeUnnamed(named)
    local dict, freed = Store.Dict(), 0
    for place = 1, #dict do
        local text = dict[place]
        if text ~= "" and not named[place] then
            if dictById then
                local id = StoreUtils.ItemNumbers(text)
                local at = id and dictById[id]
                if at == place then
                    dictById[id] = dictNext[place] > 0 and dictNext[place] or nil
                else
                    while at and at > 0 do
                        if dictNext[at] == place then
                            dictNext[at] = dictNext[place]
                            break
                        end
                        at = dictNext[at]
                    end
                end
                dictNext[place] = 0
            end
            dict[place] = ""
            freed = freed + 1
        end
    end
    while #dict > 0 and dict[#dict] == "" do
        if dictNext then
            dictNext[#dict] = nil
        end
        dict[#dict] = nil
    end
    if dictById then
        dictFree = {}
        for place = #dict, 1, -1 do
            if dict[place] == "" then
                dictFree[#dictFree + 1] = place
            end
        end
    end
    return freed
end

---@param guildId integer
---@return integer|nil at when the scan of that trader had ended that was dropped to make room (none kept of it since)
function Store.ScanDroppedAt(guildId)
    local dropped = world.scansDropped
    return type(dropped) == "table" and tonumber(dropped[guildId]) or nil
end

---Note when a trader's scan that is dropped to make room had ended (world.scansDropped: guild id ->
---seconds since 1970, a number a trader), or forget it (at nil: a scan of the trader is kept again).
---@param guildId integer
---@param at integer|nil
function Store.SetScanDropped(guildId, at)
    if type(world.scansDropped) ~= "table" then
        if not at then
            return
        end
        world.scansDropped = {}
    end
    world.scansDropped[guildId] = at
end

---Forget every such note (the player's Forget of every trader scan: nothing of a scan is left to speak of).
function Store.ForgetScansDropped()
    world.scansDropped = nil
end

---Where each guild's trader stood when its scans were kept (world.stands; PlaceActions writes and
---reads it, Place.NoteStand and Place.StandAt): { places = { "city/zone", ... }, guilds = { [guildId]
---= "since,place;since,place;" } }, a place by its number in `places`, newest last.
---@param make boolean|nil make it where there is none (the one writer, Place.NoteStand)
---@return table|nil
function Store.Stands(make)
    local stands = world.stands
    if type(stands) ~= "table" or type(stands.places) ~= "table" or type(stands.guilds) ~= "table" then
        stands = nil
        if make then
            stands = { places = {}, guilds = {} }
            world.stands = stands
        end
    end
    return stands
end

---Forget every stand (the player's Forget of every trader scan: they are scan data).
function Store.ForgetStands()
    world.stands = nil
end

---@return integer|nil the day the daily pass last ended (DailyActions: Daily.Today's), written last
function Store.PassDay()
    return tonumber(world.passDay)
end

---@param day integer
function Store.SetPassDay(day)
    world.passDay = day
end

-- CLEANUP PASS (cleanup-pass material: goes with the drop of master writs saved before 0.34.0,
-- DailyActions). The one saved marker the drop needs: telling an old writ from a potion of four
-- numbers takes a question to the game an item id, whose answer for a potion is not saved, so a
-- standing step would ask again every day; after one whole drop nothing can bring an old writ back
-- (a writ scanned or sold since 0.34.0 has ten numbers), so the drop runs until it has ended once.
---@return integer|nil the day the drop of old writs ended, nil where it has not
function Store.WritsDropped()
    return tonumber(world.writsDropped)
end

---@param day integer
function Store.SetWritsDropped(day)
    world.writsDropped = day
end

---@return integer bytes what the one item list takes, by the add-on's own count (Lua 5.1's)
---@return integer places
function Store.DictBytes()
    local dict = Store.Dict()
    return StoreUtils.BytesOf(dict) + 64, #dict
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
    dictById, dictNext, dictFree = nil, nil, nil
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
    local items, IsKeyOf = world.items, StoreUtils.IsKeyOf
    if type(entry) == "number" then
        return IsKeyOf(key, items[entry]) and entry or nil
    end
    for _, position in ipairs(entry) do
        if IsKeyOf(key, items[position]) then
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
        -- A guild's sales are written in the packed form from the first load of the storage rework
        -- on (v = 2: every block of it packed; StoreUtils.EncodePackedSale).
        record = { v = 2, name = "", blocks = {}, bn = {}, bo = {}, cov = {}, n = 0 }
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
    local last = record.blocks[#record.blocks]
    if last and StoreUtils.IsPackedSales(records[1]) ~= StoreUtils.IsPackedSales(last) then
        -- A block holds one form: packed sales after a block of today's text open a block of their own.
        local blocks, bn, bo = {}, {}, {}
        StoreUtils.Pack(blocks, bn, bo, records, times)
        for k = 1, #blocks do
            record.blocks[#record.blocks + 1], record.bn[#record.bn + 1], record.bo[#record.bo + 1] = blocks[k], bn[k], bo[k]
        end
    else
        StoreUtils.Pack(record.blocks, record.bn, record.bo, records, times)
    end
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

---@return table|nil this megaserver's copy of TSC Price Fetcher's averages (TscActions keeps it, TscUtils says what it is)
function Store.Tsc()
    return world.tsc
end

---@param copy table|nil the copy that takes the place of the one held, whole; nil: there is none any longer
function Store.SetTsc(copy)
    world.tsc = copy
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
function Store.Replace(items, blocksByGuild, readAtGeneration, linesByGuild)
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
        -- A span's lines, written again for the new positions (QueryActions' renumbering), each whole.
        for span, set in pairs(linesByGuild and linesByGuild[guildId] or {}) do
            for number, blocks in pairs(set) do
                if record[span] and record[span][number] then
                    record[span][number] = blocks
                end
            end
        end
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
        -- The lines: a table a span and its blocks (their sales are in the guild's count, record.n).
        Store.EachLineSpan(record, function(_span, _number, spanBlocks)
            blocks = blocks + #spanBlocks
            bytes = bytes + StoreUtils.BytesOf(spanBlocks) + 64 + 40
        end)
    end
    return sales, #world.items, bytes, blocks
end

-- ---------------------------------------------------------------- the fold of the guilds' sales
-- The storage rework, step 4 (the user, 2026-12-06 15:44: "I'm thinking that viewing sales older
-- than even 3 days or more than 100 sales is redundant. I'd say that if it's older than 3 days or
-- there are already 100 listings, we can drop the rest and archive them"). A sale stays single
-- while it is 3 days old or newer and among the newest 100 of its item over all of the player's
-- guilds together (the Sales view lists an item's sales over every guild); the rest is folded
-- into its guild's line of the item for the sale's day (record.days[day]), a day's lines past 14
-- days into the line of their week (record.weeks[week]), and weeks past 90 days are dropped. A
-- line holds sales, units and gold: sums, so a sale folded late lands in the very line it would
-- have been in, and the same sales give the same lines whatever order they came in.
-- Each function below works on one bounded unit a call and writes what it touches again whole
-- (a guild's single blocks, a span's lines), so a save between two calls leaves every part sound.
-- Packed single blocks taken a slice at most: 1,440 sales. 20 (2,400) through coder-sales: a
-- slice of the first daily pass after the conversion then made 0.55 to 0.66 MB at the owner's
-- scale, over the 0.5 a slice of the pass may make there (coder-daily; 12 make 0.4 at most).
local FOLD_BLOCKS = 12

---Every span of a guild's lines, the days first, each in order: `each(span, number, blocks, from, to)`.
---@param record GuildSalesLedgerGuild
---@param each function
function Store.EachLineSpan(record, each)
    for _, span in ipairs({ "days", "weeks" }) do
        local set = record[span]
        if type(set) == "table" and next(set) then
            local numbers = {}
            for number in pairs(set) do
                numbers[#numbers + 1] = number
            end
            table.sort(numbers)
            for _, number in ipairs(numbers) do
                local from, to = StoreUtils.SpanOf(span, number)
                each(span, number, set[number], from, to)
            end
        end
    end
end

---@param guildId integer
---@return boolean the guild has sales kept, single or in lines
function Store.HasSales(guildId)
    local record = world.guilds[guildId]
    return record ~= nil and (#record.blocks > 0 or (type(record.days) == "table" and next(record.days) ~= nil) or (type(record.weeks) == "table" and next(record.weeks) ~= nil))
end

---The stretch a span's lines hold at `now`: a day's, less what of it is still single (the last 3
---days); a week's, less the days still a day's lines (the last 14). A window counts a line by the
---share of this stretch inside it. (The gone listings' Gone.LineSpan, for the sales.)
---@param span string
---@param number integer
---@param now integer
---@return integer from
---@return integer to
function Store.LineSpan(span, number, now)
    local from, to = StoreUtils.SpanOf(span, number)
    if span == "days" then
        local single = now - StoreUtils.SINGLE_DAYS * StoreUtils.DAY
        to = math.min(to, from < single and single or now)
    else
        local dayLines = now - StoreUtils.DAY_LINE_DAYS * StoreUtils.DAY
        to = math.min(to, StoreUtils.EPOCH + StoreUtils.SpanNumber("days", dayLines) * StoreUtils.DAY)
    end
    return from, math.max(from + 1, to)
end

---Where a sale folded at `now` goes: its day's line, its week's past 14 days, none past 90 days.
---@param time integer
---@param now integer
---@return string|nil span
---@return integer|nil number
local function Route(time, now)
    local day = StoreUtils.SpanNumber("days", time)
    local _, dayEnd = StoreUtils.SpanOf("days", day)
    if dayEnd > now - StoreUtils.DAY_LINE_DAYS * StoreUtils.DAY then
        return "days", day
    end
    local week = StoreUtils.SpanNumber("weeks", time)
    local _, weekEnd = StoreUtils.SpanOf("weeks", week)
    if weekEnd > now - StoreUtils.KEEP_DAYS * StoreUtils.DAY then
        return "weeks", week
    end
    return nil, nil
end

---The 100th newest single sale of each item that has more over all guilds in the last 3 days
---(the rest of its sales is folded however young): once a pass, before the guilds' slices.
---@param now integer
---@return table<integer, table> item -> { at, text } the 100th newest: what is older, or as old and after it in text, is beyond
function Store.SalesCapTimes(now)
    local since = now - StoreUtils.SINGLE_DAYS * StoreUtils.DAY
    local R, EPOCH = StoreUtils.ReadDigits, StoreUtils.EPOCH
    local counts, over, any = {}, {}, false
    local function Walk(each)
        for _, record in pairs(world.guilds) do
            for k, block in ipairs(record.blocks) do
                if (record.bn[k] or 0) >= since and StoreUtils.IsPackedSales(block) then
                    for p = 1, #block - 14, 15 do
                        local at = EPOCH + R(block, p + 10, 4) * 60
                        if at >= since then
                            each(block, p, R(block, p, 3), at)
                        end
                    end
                end
            end
        end
    end
    Walk(function(_block, _p, item)
        counts[item] = (counts[item] or 0) + 1
    end)
    for item, count in pairs(counts) do
        if count > StoreUtils.CAP then
            over[item], any = {}, true
        end
    end
    counts = nil
    local caps = {}
    if not any then
        return caps
    end
    Walk(function(block, p, item, at)
        local list = over[item]
        if list then
            list[#list + 1] = { at = at, text = string.sub(block, p, p + 14) }
        end
    end)
    for item, list in pairs(over) do
        table.sort(list, function(a, b)
            if a.at ~= b.at then
                return a.at > b.at
            end
            return a.text < b.text
        end)
        caps[item] = list[StoreUtils.CAP]
    end
    return caps
end

---@return boolean a single sale of the last 3 days is beyond its item's newest 100 (Store.SalesCapTimes)
local function Capped(block, p, item, at, caps)
    local cap = caps and caps[item]
    if not cap or at > cap.at then
        return false
    end
    return at < cap.at or string.sub(block, p, p + 14) > cap.text
end

---What is due to be folded at `now`: the guilds with single sales past single, the days of lines
---past 14 days, the weeks past 90 (the slices of the daily pass).
---@param now integer
---@param caps table|nil Store.SalesCapTimes' (made here where nil)
---@return table { singles = integer[] (guild ids), days = { { guildId, day } }, weeks = { { guildId, week } } }
function Store.SalesFoldDue(now, caps)
    caps = caps or Store.SalesCapTimes(now)
    local due = { singles = {}, days = {}, weeks = {} }
    local cut = now - StoreUtils.SINGLE_DAYS * StoreUtils.DAY
    local R, EPOCH = StoreUtils.ReadDigits, StoreUtils.EPOCH
    for _, guildId in ipairs(Store.GuildIds()) do
        local record = world.guilds[guildId]
        local hit = false
        for k, block in ipairs(record.blocks) do
            if not hit and StoreUtils.IsPackedSales(block) and ((record.bo[k] or 0) < cut or next(caps)) then
                for p = 1, #block - 14, 15 do
                    local at = EPOCH + R(block, p + 10, 4) * 60
                    if at < cut or Capped(block, p, R(block, p, 3), at, caps) then
                        hit = true
                        break
                    end
                end
            end
        end
        if hit then
            due.singles[#due.singles + 1] = guildId
        end
        Store.EachLineSpan(record, function(span, number, _blocks, _from, to)
            if span == "days" and to <= now - StoreUtils.DAY_LINE_DAYS * StoreUtils.DAY then
                due.days[#due.days + 1] = { guildId, number }
            elseif span == "weeks" and to <= now - StoreUtils.KEEP_DAYS * StoreUtils.DAY then
                due.weeks[#due.weeks + 1] = { guildId, number }
            end
        end)
    end
    return due
end

---Merge one slice's sums into a span's lines and write them again whole.
---@param record GuildSalesLedgerGuild
---@param span string
---@param number integer
---@param sums table<integer, integer[]> item -> { sales, units, gold }
local function MergeSpan(record, span, number, sums)
    -- (A slice's sums to a span: sales, units and gold by item, three maps where a table an item
    -- was made: coder-daily, the slices' garbage.)
    local salesOf, unitsOf, goldOf = sums[1], sums[2], sums[3]
    local items = {}
    for item in pairs(salesOf) do
        items[#items + 1] = item
    end
    -- In the order of the items: StoreUtils.MergeLines makes one line of an item only where both runs are.
    table.sort(items)
    local parts = {}
    for _, item in ipairs(items) do
        local sales, units, gold = salesOf[item], unitsOf[item], goldOf[item]
        local sum = StoreUtils.LineParts(sales, units, gold)
        if sum > 1 then
            GSL.Log("sales lines: %s %d, item %d: more than one line holds (%d sales, %d units, %d gold): %d lines", span, number, item, sales, units, gold, sum)
        end
        parts[#parts + 1] = StoreUtils.Lines(item, sales, units, gold)
    end
    record[span] = type(record[span]) == "table" and record[span] or {}
    local blocks = StoreUtils.MergeLines(record[span][number] or {}, { table.concat(parts) })
    record[span][number] = #blocks > 0 and blocks or nil
end

---Fold one guild's single sales that are past single (older than 3 days, or beyond their item's
---newest 100 over all guilds): one slice, out of at most FOLD_BLOCKS packed blocks. The blocks
---that held any are written again whole with what stays single; each span the slice adds to is
---written again whole. Call again while it says there is more.
---@param guildId integer
---@param now integer
---@param caps table Store.SalesCapTimes'
---@return integer folded sales taken out of single (into lines, or dropped: past 90 days)
---@return boolean more sales of that guild are left past single
function Store.FoldSalesSingles(guildId, now, caps)
    local record = world.guilds[guildId]
    if not record then
        return 0, false
    end
    local R, EPOCH = StoreUtils.ReadDigits, StoreUtils.EPOCH
    local cut = now - StoreUtils.SINGLE_DAYS * StoreUtils.DAY
    local capped = next(caps or {}) ~= nil
    local adds = { days = {}, weeks = {} }
    local keepBlocks, keepBn, keepBo, stay = {}, {}, {}, {}
    local folded, dropped, touched, more = 0, 0, 0, false
    for k, block in ipairs(record.blocks) do
        local hit = false
        if StoreUtils.IsPackedSales(block) and ((record.bo[k] or 0) < cut or capped) then
            for p = 1, #block - 14, 15 do
                local at = EPOCH + R(block, p + 10, 4) * 60
                if at < cut or Capped(block, p, R(block, p, 3), at, caps) then
                    hit = true
                    break
                end
            end
        end
        if hit and touched >= FOLD_BLOCKS then
            hit, more = false, true
        end
        if hit then
            touched = touched + 1
            local runFrom = nil
            for p = 1, #block - 14, 15 do
                local item, at = R(block, p, 3), EPOCH + R(block, p + 10, 4) * 60
                if at < cut or Capped(block, p, item, at, caps) then
                    if runFrom then
                        stay[#stay + 1] = string.sub(block, runFrom, p - 1)
                        runFrom = nil
                    end
                    folded = folded + 1
                    local span, number = Route(at, now)
                    if span then
                        local set = adds[span]
                        local sums = set[number]
                        if not sums then
                            sums = { {}, {}, {} }
                            set[number] = sums
                        end
                        local salesOf, unitsOf, goldOf = sums[1], sums[2], sums[3]
                        salesOf[item], unitsOf[item], goldOf[item] = (salesOf[item] or 0) + 1, (unitsOf[item] or 0) + R(block, p + 3, 2), (goldOf[item] or 0) + R(block, p + 5, 5)
                    else
                        dropped = dropped + 1
                    end
                elseif not runFrom then
                    runFrom = p
                end
            end
            if runFrom then
                stay[#stay + 1] = string.sub(block, runFrom)
            end
        else
            keepBlocks[#keepBlocks + 1], keepBn[#keepBn + 1], keepBo[#keepBo + 1] = block, record.bn[k], record.bo[k]
        end
    end
    if folded == 0 then
        return 0, more
    end
    StoreUtils.PackSalesRun(keepBlocks, keepBn, keepBo, table.concat(stay))
    record.blocks, record.bn, record.bo = keepBlocks, keepBn, keepBo
    -- (The guild's count is of every sale it holds, single or in a line: only those past 90 days leave it.)
    record.n = math.max(0, (record.n or 0) - dropped)
    for span, set in pairs(adds) do
        for number, sums in pairs(set) do
            MergeSpan(record, span, number, sums)
        end
    end
    generation = generation + 1
    return folded, more
end

---Fold a guild's day of lines past 14 days into the line of its week (or drop them, the week past
---90 days): one slice.
---@param guildId integer
---@param day integer
---@param now integer
---@return integer lines taken out of the day
function Store.FoldSalesDay(guildId, day, now)
    local record = world.guilds[guildId]
    local blocks = record and type(record.days) == "table" and record.days[day]
    local from, to = StoreUtils.SpanOf("days", day)
    if not blocks or to > now - StoreUtils.DAY_LINE_DAYS * StoreUtils.DAY then
        return 0
    end
    local count = 0
    for _, block in ipairs(blocks) do
        count = count + math.floor(#block / StoreUtils.LINE_SIZE)
    end
    local span, number = Route(from, now)
    if span ~= "weeks" then
        for _, block in ipairs(blocks) do
            StoreUtils.EachLine(block, function(_item, n)
                record.n = math.max(0, (record.n or 0) - n)
            end)
        end
    end
    if span == "weeks" then
        record.weeks = type(record.weeks) == "table" and record.weeks or {}
        local merged = StoreUtils.MergeLines(record.weeks[number] or {}, blocks)
        record.weeks[number] = #merged > 0 and merged or nil
    end
    record.days[day] = nil
    generation = generation + 1
    return count
end

---Drop a guild's week of lines past 90 days: one slice.
---@param guildId integer
---@param week integer
---@param now integer
---@return integer lines dropped
function Store.DropSalesWeek(guildId, week, now)
    local record = world.guilds[guildId]
    local blocks = record and type(record.weeks) == "table" and record.weeks[week]
    local _, to = StoreUtils.SpanOf("weeks", week)
    if not blocks or to > now - StoreUtils.KEEP_DAYS * StoreUtils.DAY then
        return 0
    end
    local count, sales = 0, 0
    for _, block in ipairs(blocks) do
        count = count + math.floor(#block / StoreUtils.LINE_SIZE)
        StoreUtils.EachLine(block, function(_item, n)
            sales = sales + n
        end)
    end
    record.weeks[week] = nil
    record.n = math.max(0, (record.n or 0) - sales)
    generation = generation + 1
    return count
end

---CLEANUP PASS (cleanup-pass material, with the drop of master writs saved before 0.34.0 in
---DailyActions): a guild's sales of the items named (positions in the sales' item list) dropped,
---single and in day and week lines, and its count of sales held put right. One slice: each block
---that held any is written again in its place with what stays (its newest and oldest read off it
---by the packer of a run, StoreUtils.PackSalesRun), each span that held any written again whole
---(StoreUtils.NewBlockWriter, as the lines are written); every other block as it was. The ranges
---of history read stay, so what was dropped is not read again. A block in the text form is left.
---@param guildId integer
---@param items table<integer, any>
---@return integer sales dropped, single and in lines
---@return integer lines dropped
---@return integer singles of those sales, dropped single
function Store.DropSalesOf(guildId, items)
    local record = world.guilds[guildId]
    if not record then
        return 0, 0, 0
    end
    local sales, lines, singles = 0, 0, 0
    for k = #record.blocks, 1, -1 do
        local block = record.blocks[k]
        if StoreUtils.IsPackedSales(block) then
            local kept, dropped = StoreUtils.WithoutItems(block, StoreUtils.SALE_SIZE, items)
            if dropped > 0 then
                sales, singles = sales + dropped, singles + dropped
                if kept == "" then
                    table.remove(record.blocks, k)
                    table.remove(record.bn, k)
                    table.remove(record.bo, k)
                else
                    local blocks, bn, bo = {}, {}, {}
                    StoreUtils.PackSalesRun(blocks, bn, bo, kept)
                    record.blocks[k], record.bn[k], record.bo[k] = blocks[1], bn[1], bo[1]
                end
            end
        end
    end
    for _, span in ipairs({ "days", "weeks" }) do
        local set = record[span]
        if type(set) == "table" then
            local numbers = {}
            for number in pairs(set) do
                numbers[#numbers + 1] = number
            end
            for _, number in ipairs(numbers) do
                local blocks, writer = set[number], nil
                for index, block in ipairs(blocks) do
                    local kept, dropped, counted = StoreUtils.WithoutItems(block, StoreUtils.LINE_SIZE, items, 3, 2)
                    if dropped > 0 and not writer then
                        writer = StoreUtils.NewBlockWriter(StoreUtils.LINE_SIZE * StoreUtils.LINES_PER_BLOCK)
                        for before = 1, index - 1 do
                            writer.Put(blocks[before])
                        end
                    end
                    if writer then
                        if kept ~= "" then
                            writer.Put(kept)
                        end
                        lines, sales = lines + dropped, sales + counted
                    end
                end
                if writer then
                    local written = writer.Blocks()
                    set[number] = #written > 0 and written or nil
                end
            end
        end
    end
    if sales + lines > 0 then
        record.n = math.max(0, (record.n or 0) - sales)
        generation = generation + 1
    end
    return sales, lines, singles
end

---Everything due at once, in the daily pass's order (the checks and the probe; the pass and the
---fold after a reading of history call the slices).
---@param now integer
---@return integer sales folded
function Store.FoldSales(now)
    local caps = Store.SalesCapTimes(now)
    local due = Store.SalesFoldDue(now, caps)
    local folded = 0
    for _, guildId in ipairs(due.singles) do
        local more = true
        while more do
            local count
            count, more = Store.FoldSalesSingles(guildId, now, caps)
            folded = folded + count
        end
    end
    -- (What went into a day's line just now may be past 14 days: due anew.)
    due = Store.SalesFoldDue(now, caps)
    for _, entry in ipairs(due.days) do
        Store.FoldSalesDay(entry[1], entry[2], now)
    end
    for _, entry in ipairs(due.weeks) do
        Store.DropSalesWeek(entry[1], entry[2], now)
    end
    return folded
end

-- ---------------------------------------------------------------- the conversion's stage of the sales
-- The guilds' sales saved in today's text, written again in the packed form, a bounded batch a
-- step (the design study measured 60 of today's blocks a step: 9 steps for 36,000 sales, 0.33 MB
-- a step): the lowest guild first, its oldest blocks of today's text first, replaced in one step
-- by what a fresh writing of the same sales writes. Folding by age follows, as the daily pass's
-- work. A guild's sales that do not read back as they were read are dropped alone and logged; its
-- history is read again from the game, as on a first run.
local CONVERT_BLOCKS = 60

---@param record table
---@return integer blocks of today's text the guild holds
local function TodaysBlocks(record)
    local count = 0
    for _, block in ipairs(type(record) == "table" and type(record.blocks) == "table" and record.blocks or {}) do
        if not StoreUtils.IsPackedSales(block) then
            count = count + 1
        end
    end
    return count
end

---@return integer batches of today's blocks left to convert, every guild together
function Store.SalesConvertLeft()
    local left = 0
    for _, record in pairs(world.guilds) do
        left = left + math.ceil(TodaysBlocks(record) / CONVERT_BLOCKS)
    end
    return left
end

---One batch: the lowest guild with blocks of today's text, its first CONVERT_BLOCKS of them.
---@return string|nil line for the log
---@return boolean|nil dropped the guild's sales were dropped, not converted
function Store.SalesConvertStep()
    local guildId = nil
    for _, id in ipairs(Store.GuildIds()) do
        if TodaysBlocks(world.guilds[id]) > 0 then
            guildId = id
            break
        end
    end
    if not guildId then
        return nil
    end
    local record = world.guilds[guildId]
    local keepBlocks, keepBn, keepBo, taken = {}, {}, {}, {}
    for k, block in ipairs(record.blocks) do
        if #taken < CONVERT_BLOCKS and not StoreUtils.IsPackedSales(block) then
            taken[#taken + 1] = block
        else
            keepBlocks[#keepBlocks + 1], keepBn[#keepBn + 1], keepBo[#keepBo + 1] = block, record.bn[k], record.bo[k]
        end
    end
    -- (One callback for every sale and one for every record read back: no closure, no table a sale.)
    local records, expected, read, refused, said = {}, 0, 0, 0, 0
    local sums, backSums = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
    local function Add(into, i, q, p, t)
        into[1], into[2], into[3], into[4] = into[1] + i, into[2] + q, into[3] + p, into[4] + (t - StoreUtils.EPOCH) / 60
    end
    local function Take(item, quantity, price, time, flag)
        read = read + 1
        local packed, why = StoreUtils.EncodePackedSale(item, quantity, price, time, flag)
        if not packed then
            refused = refused + 1
            return
        end
        if why then
            said = said + 1
        end
        records[#records + 1] = packed
        -- What it should read back as: the clamped fields, the time to the minute.
        local back = math.min(quantity, StoreUtils.SALE_LIMITS.quantity)
        Add(sums, item, back, math.min(price, StoreUtils.SALE_LIMITS.price), StoreUtils.SaleMinute(math.max(time, StoreUtils.EPOCH)))
    end
    for _, block in ipairs(taken) do
        expected = expected + StoreUtils.CountSales(block)
        StoreUtils.EachSale(block, Take)
    end
    -- Read back what was written: the same sales, item for item, to the minute.
    local all = table.concat(records)
    records = nil
    local back = 0
    StoreUtils.EachSale(all, function(i, q, p, t)
        back = back + 1
        Add(backSums, i, q, p, t)
    end)
    local name = record.name ~= "" and record.name or tostring(guildId)
    if read ~= expected or back ~= read - refused or backSums[1] ~= sums[1] or backSums[2] ~= sums[2] or backSums[3] ~= sums[3] or backSums[4] ~= sums[4] then
        world.guilds[guildId] = nil
        ranges[guildId] = nil
        generation = generation + 1
        return GSL.Fmt("the sales of %s (%d) could not be converted (%d of %d sale(s) read back): dropped alone, the others go on; its history is read again from the game", name, guildId,
            back, expected), true
    end
    record.blocks, record.bn, record.bo = keepBlocks, keepBn, keepBo
    record.n = math.max(0, (record.n or 0) - refused)
    if #all > 0 then
        -- Appended as a fresh writing appends (StoreUtils.Pack): the last block filled up where it is
        -- packed and not full, then blocks of 120; read off the run, no string a sale.
        local last = record.blocks[#record.blocks]
        if last and StoreUtils.IsPackedSales(last) and #last < StoreUtils.SALE_SIZE * StoreUtils.SALES_PER_BLOCK then
            all = last .. all
            record.blocks[#record.blocks], record.bn[#record.bn], record.bo[#record.bo] = nil, nil, nil
        end
        StoreUtils.PackSalesRun(record.blocks, record.bn, record.bo, all)
    end
    if TodaysBlocks(record) == 0 then
        record.v = 2
    end
    generation = generation + 1
    return GSL.Fmt("the sales of %s (%d) in the packed form: %d of today's block(s), %d sale(s)%s%s", name, guildId, #taken, back,
        refused > 0 and GSL.Fmt(", %d refused (an item past the list)", refused) or "", said > 0 and GSL.Fmt(", %d kept at a field's limit", said) or "")
end

GSL.Store = Store
