-- GuildSalesLedgerTradesUtils.lua: the journal of the player's own trades, its saved form (pure).
--
-- The owner, 2026-12-07: "it would be really nice to see my own past purchases and my own sales"; "It would just be
-- good to start tracking our data". Two kinds of record, each a run of blocks in time order, oldest first, with each
-- block's newest and oldest time beside it (as a guild's sales: `bn` / `bo`):
--   a purchase  item place (3 digits) guild place (2) units (2) price of the stack (5) minute (4) the history's event id (9)
--               the Fair Price for one when it was bought, in tenths of gold (6)                                    31 bytes
--   an own sale item place (3) guild place (2) units (2) price of the listing (5) minute (4) the history's event id (9)
--               the Fair Price for one when its listing was posted, in tenths (6) the minute its listing was put up (4)  35 bytes
-- in the 90 digits of the packed form (StoreUtils.Digits). A Fair Price of 0 and a minute put up of 0 are none known: a
-- record taken where no figure was in hand (a purchase read from the history, a sale of a listing posted before this form,
-- or of none the ledger kept), never a guess (gsl-trades round 2, the plan's E5, E6 and E9). The places are in the journal's own lists (`items`: the
-- item's text, `key;quality;name`; `guilds`: `id;name`), never the scans' `dict` (its places are freed and given to
-- the next item) nor the sales' `items` (renumbered): a record names its item and guild for as long as it is kept.
-- A minute is the start of the minute the time lies in (StoreUtils.SaleMinute). The event id is an integer53: 9
-- digits of the 90 reach 3.9e17, past 2^53 (8 stop at 4.3e15). 0: none known (a sale salvaged from a single sale, a
-- purchase caught live or salvaged until its history event is read: gsl-trades card 4, the backfill, A14). A block holds
-- 58 purchases (1,798 bytes) or 51 sales (1,785), within StoreUtils.BLOCK_LIMIT's 1,800. The forms before: VERSION 1 (card
-- 1) kept a purchase in 16 bytes with no event id and a sale in 25; VERSION 2 (0.41.x) both in 25, no Fair Price and no
-- time put up. TradesUtils.Widen turns a run of either into this form (TradesUtils.SIZES_OF names their sizes).
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils

local TradesUtils = {}

TradesUtils.VERSION = 3
TradesUtils.KEEP_DAYS = 180
TradesUtils.MAX_RECORDS = 12000
TradesUtils.KINDS = { "bought", "sold" }
-- Record sizes by kind.
TradesUtils.SIZE = { bought = 31, sold = 35 }
-- Record sizes by kind in the forms before this one, by their VERSION: widened at load (Trades.Initialize).
TradesUtils.SIZES_OF = { [1] = { bought = 16, sold = 25 }, [2] = { bought = 25, sold = 25 } }
TradesUtils.LIMITS = { item = 90 ^ 3 - 1, guild = 90 ^ 2 - 1, units = 90 ^ 2 - 1, price = 90 ^ 5 - 1, minutes = 90 ^ 4 - 1, event = 90 ^ 9 - 1, fair = 90 ^ 6 - 1 }
local LIMITS = TradesUtils.LIMITS

local sub, floor = string.sub, math.floor
local Digits, ReadDigits = StoreUtils.Digits, StoreUtils.ReadDigits

---@return table a run of records: { blocks, bn, bo, n }
function TradesUtils.NewRun()
    return { blocks = {}, bn = {}, bo = {}, n = 0 }
end

---@param run any
---@return boolean
function TradesUtils.ValidRun(run)
    return type(run) == "table" and type(run.blocks) == "table" and type(run.bn) == "table" and type(run.bo) == "table" and type(run.n) == "number"
end

---@param keys integer StoreUtils.KEYS: what the items' keys are
---@return table a journal with nothing in it
function TradesUtils.NewStore(keys)
    return { v = TradesUtils.VERSION, keys = keys, items = {}, guilds = {}, bought = TradesUtils.NewRun(), sold = TradesUtils.NewRun() }
end

---@param store any
---@return boolean it has the journal's shape
function TradesUtils.Valid(store)
    return type(store) == "table" and type(store.items) == "table" and type(store.guilds) == "table" and TradesUtils.ValidRun(store.bought) and TradesUtils.ValidRun(store.sold)
end

---@param guildId integer
---@param name string
---@return string the text of a guild in the journal's list
function TradesUtils.GuildText(guildId, name)
    return string.format("%d", guildId) .. ";" .. StoreUtils.NameText(name)
end

---@param text string|nil
---@return integer|nil guildId
---@return string name
function TradesUtils.ReadGuild(text)
    local id, name = string.match(text or "", "^(%d+);(.*)$")
    return tonumber(id), name or ""
end

---@param time integer seconds since 1970
---@return integer the start of its minute, within what a record holds
function TradesUtils.Minute(time)
    local minutes = floor((time - StoreUtils.EPOCH) / 60)
    if minutes < 0 then
        minutes = 0
    elseif minutes > LIMITS.minutes then
        minutes = LIMITS.minutes
    end
    return StoreUtils.EPOCH + minutes * 60
end

---@param value number
---@param limit number
---@return integer value within 0 and limit
---@return boolean said it was past them
local function Within(value, limit)
    value = floor(tonumber(value) or 0)
    if value < 0 then
        return 0, true
    end
    if value > limit then
        return limit, true
    end
    return value, false
end

---A record of a kind. A field past its limit is kept at the limit and said; an item or a guild place past its
---list's limit refuses the record.
---@param kind string "bought" or "sold"
---@param item integer the item's place in the journal's items
---@param guild integer the guild's place in the journal's guilds
---@param units integer
---@param price integer gold for the stack
---@param time integer seconds since 1970: kept to its minute
---@param eventId number|nil the record's event id in the guild's history; 0 or nil: none
---@param fair number|nil the Fair Price for one at the time (a purchase's when bought, a sale's when listed); nil: none known
---@param listedAt integer|nil a sale's: when its listing was put up, seconds since 1970; nil: none known
---@return string|nil record
---@return string|nil said the field past its limit: "item" or "guild" (refused), "units", "price", "time", "event", "fair", "listed"
function TradesUtils.Encode(kind, item, guild, units, price, time, eventId, fair, listedAt)
    if item < 1 or item > LIMITS.item then
        return nil, "item"
    end
    if guild < 1 or guild > LIMITS.guild then
        return nil, "guild"
    end
    local said, past = nil, false
    units, past = Within(units, LIMITS.units)
    said = past and "units" or said
    price, past = Within(price, LIMITS.price)
    said = past and "price" or said
    local minutes = floor((time - StoreUtils.EPOCH) / 60)
    minutes, past = Within(minutes, LIMITS.minutes)
    said = past and "time" or said
    local event = 0
    event, past = Within(eventId or 0, LIMITS.event)
    said = past and "event" or said
    local tenths = 0
    tenths, past = Within(TradesUtils.Tenths(fair), LIMITS.fair)
    said = past and "fair" or said
    local record = Digits(item, 3) .. Digits(guild, 2) .. Digits(units, 2) .. Digits(price, 5) .. Digits(minutes, 4) .. Digits(event, 9) .. Digits(tenths, 6)
    if kind == "sold" then
        local listed = 0
        if listedAt then
            listed, past = Within(floor((listedAt - StoreUtils.EPOCH) / 60), LIMITS.minutes)
            said = past and "listed" or said
        end
        record = record .. Digits(listed, 4)
    end
    return record, said
end

---A Fair Price for one as a record holds it: tenths of gold, a half up; 0 where none is known.
---@param fair number|nil
---@return integer
function TradesUtils.Tenths(fair)
    fair = tonumber(fair)
    if not fair or fair <= 0 then
        return 0
    end
    return floor(fair * 10 + 0.5)
end

---The time of the record at byte `p` of a block (the start of its minute).
---@param block string
---@param p integer
---@return integer
local function TimeAt(block, p)
    return StoreUtils.EPOCH + ReadDigits(block, p + 12, 4) * 60
end
TradesUtils.TimeAt = TimeAt

---The Fair Price of its time and when its listing was put up, of the record at byte `p` (none in a form before VERSION 3).
---@return number|nil fair the Fair Price for one at the time; nil where none is known
---@return integer|nil listedAt a sale's: when its listing was put up; nil where none is known
local function FiguresAt(block, p, size)
    local tenths = size >= 31 and ReadDigits(block, p + 25, 6) or 0
    local listed = size >= 35 and ReadDigits(block, p + 31, 4) or 0
    return tenths > 0 and tenths / 10 or nil, listed > 0 and StoreUtils.EPOCH + listed * 60 or nil
end
TradesUtils.FiguresAt = FiguresAt

---The record at byte `p` of a block.
---@return integer item
---@return integer guild
---@return integer units
---@return integer price
---@return integer time
---@return number eventId 0 where none is known
---@return number|nil fair the Fair Price for one at the time; nil where none is known
---@return integer|nil listedAt a sale's: when its listing was put up; nil where none is known
function TradesUtils.Read(block, p, size)
    local fair, listedAt = FiguresAt(block, p, size)
    return ReadDigits(block, p, 3), ReadDigits(block, p + 3, 2), ReadDigits(block, p + 5, 2), ReadDigits(block, p + 7, 5), TimeAt(block, p),
        size > 16 and ReadDigits(block, p + 16, 9) or 0, fair, listedAt
end
local Read = TradesUtils.Read

---@param size integer a record's bytes
---@return integer records a block holds
function TradesUtils.PerBlock(size)
    return floor(StoreUtils.BLOCK_LIMIT / size)
end

---Put a record into its place by time: after every record of its minute or before, so records of one minute keep
---the order they came in. A newer record than all opens a block of its own when the last is full; one that falls
---inside a full block splits it in two.
---@param run table
---@param size integer
---@param record string
---@param time integer the record's minute (TradesUtils.Minute)
function TradesUtils.Insert(run, size, record, time)
    local blocks, bn, bo = run.blocks, run.bn, run.bo
    local per = TradesUtils.PerBlock(size)
    local k = #blocks
    run.n = run.n + 1
    if k == 0 then
        blocks[1], bn[1], bo[1] = record, time, time
        return
    end
    -- The last block whose oldest record is at or before it; else the first.
    while k > 1 and bo[k] > time do
        k = k - 1
    end
    local block = blocks[k]
    local count = #block / size
    local at = count
    while at > 0 and TimeAt(block, (at - 1) * size + 1) > time do
        at = at - 1
    end
    if count >= per and (at == count or at == 0) then
        -- A full block, the record at its end: into the next block's start where that has room, else a block of its
        -- own after it. (At its start only where it is the first block, the record older than all: a block before it.)
        -- Records arriving in time order, or the reverse, so fill their blocks whole; only one that falls inside a full
        -- block splits it. Batches each read newest first leave part-filled blocks between them: Compact packs them.
        if at == count and blocks[k + 1] and #blocks[k + 1] / size < per then
            blocks[k + 1], bo[k + 1] = record .. blocks[k + 1], time
            return
        end
        local into = at == count and k + 1 or k
        table.insert(blocks, into, record)
        table.insert(bn, into, time)
        table.insert(bo, into, time)
        return
    end
    -- A record inside a full block splits it where it falls: with the records after it where it falls in the block's
    -- second half, else with those before it. A run of records arriving in order (or the reverse) at one place then
    -- fills the small part, and the other part stays full; a cut in half would leave half-full blocks behind it.
    local cut = at * 2 >= count and at * size or (at + 1) * size
    block = sub(block, 1, at * size) .. record .. sub(block, at * size + 1)
    count = count + 1
    if count <= per then
        blocks[k] = block
        if time < bo[k] then bo[k] = time end
        if time > bn[k] then bn[k] = time end
        return
    end
    local first, second = sub(block, 1, cut), sub(block, cut + 1)
    blocks[k], bo[k], bn[k] = first, TimeAt(first, 1), TimeAt(first, #first - size + 1)
    table.insert(blocks, k + 1, second)
    table.insert(bo, k + 1, TimeAt(second, 1))
    table.insert(bn, k + 1, TimeAt(second, #second - size + 1))
end

---Call `each(item, guild, units, price, time, eventId, fair, listedAt)` for every record from `since` to `upTo` (both
---included; nil: no bound), newest first. `each` returning true stops the walk.
---@param run table
---@param size integer
---@param since integer|nil
---@param upTo integer|nil
---@param each fun(item: integer, guild: integer, units: integer, price: integer, time: integer, eventId: number, fair: number|nil, listedAt: integer|nil): boolean|nil
function TradesUtils.EachNewest(run, size, since, upTo, each)
    local blocks, bn, bo = run.blocks, run.bn, run.bo
    for k = #blocks, 1, -1 do
        if since and bn[k] < since then
            return
        end
        if not (upTo and bo[k] > upTo) then
            local block = blocks[k]
            for p = #block - size + 1, 1, -size do
                local item, guild, units, price, time, eventId, fair, listedAt = Read(block, p, size)
                if (not since or time >= since) and (not upTo or time <= upTo) then
                    if each(item, guild, units, price, time, eventId, fair, listedAt) then
                        return
                    end
                end
            end
        end
    end
end

---Call `each(item, guild, units, price, time, eventId, fair, listedAt)` for every record of the items at the places
---`codes` names (each place as a record holds it, StoreUtils.Digits(place, 3)), newest first; `each` returning true
---stops the walk. Only those records are read: each block is searched for the codes (string.find, plain) at a record's
---first byte, so a journal of 12,000 records a kind costs what one item's records do, not a decoding of every record
---(the tradesdbg review's S1: an item's account read the whole journal, 31 ms in one frame at the cap).
---@param run table
---@param size integer
---@param codes string[]
---@param each fun(item: integer, guild: integer, units: integer, price: integer, time: integer, eventId: number, fair: number|nil, listedAt: integer|nil): boolean|nil
function TradesUtils.EachOfItems(run, size, codes, each)
    local blocks, find = run.blocks, string.find
    for k = #blocks, 1, -1 do
        local block, at = blocks[k], nil
        for _, code in ipairs(codes) do
            local from = 1
            while true do
                local p = find(block, code, from, true)
                if not p then
                    break
                end
                local into = (p - 1) % size
                if into == 0 then
                    at = at or {}
                    at[#at + 1] = p
                    from = p + size
                else
                    from = p - into + size      -- (inside a record: the next one's first byte)
                end
            end
        end
        if at then
            table.sort(at, function(x, y) return x > y end)      -- newest first, as a block holds them oldest first
            for _, p in ipairs(at) do
                if each(Read(block, p, size)) then
                    return
                end
            end
        end
    end
end

---Call `each(item, guild, units, price, time, eventId, k, p)` for every record of one minute: `k` its block, `p` its
---first byte. `each` returning true stops the walk.
---@param run table
---@param size integer
---@param time integer the minute (TradesUtils.Minute)
---@param each fun(item: integer, guild: integer, units: integer, price: integer, time: integer, eventId: number, k: integer, p: integer): boolean|nil
function TradesUtils.EachAt(run, size, time, each)
    local blocks, bn, bo = run.blocks, run.bn, run.bo
    for k = #blocks, 1, -1 do
        if bn[k] < time then
            return
        end
        if bo[k] <= time then
            local block = blocks[k]
            for p = 1, #block - size + 1, size do
                if TimeAt(block, p) == time then
                    local item, guild, units, price, at, eventId = Read(block, p, size)
                    if each(item, guild, units, price, at, eventId, k, p) then
                        return
                    end
                end
            end
        end
    end
end

---Call `each(item, guild, units, price, time, eventId, k, p)` for every record from `since` to `upTo` (both included),
---newest first: `k` its block, `p` its first byte. `each` returning true stops the walk.
---@param run table
---@param size integer
---@param since integer
---@param upTo integer
---@param each fun(item: integer, guild: integer, units: integer, price: integer, time: integer, eventId: number, k: integer, p: integer): boolean|nil
function TradesUtils.EachWithin(run, size, since, upTo, each)
    local blocks, bn, bo = run.blocks, run.bn, run.bo
    for k = #blocks, 1, -1 do
        if bn[k] < since then
            return
        end
        if bo[k] <= upTo then
            local block = blocks[k]
            for p = #block - size + 1, 1, -size do
                local t = TimeAt(block, p)
                if t >= since and t <= upTo then
                    local item, guild, units, price, at, eventId = Read(block, p, size)
                    if each(item, guild, units, price, at, eventId, k, p) then
                        return
                    end
                end
            end
        end
    end
end

---A run of records of a form before (`from` bytes each) in a form of `to` bytes: each record given the fields it did not
---hold as none (an event id, a Fair Price, a minute put up: 0), the blocks' newest and oldest and the count worked out
---anew. The fields are appended in the order the forms added them, so 0s after a record are its new fields; a block of
---more records than the wider form holds is cut (112 purchases of the first form, 72 of the second, 58 of this).
---@param run table
---@param from integer a record's bytes as it was saved
---@param to integer a record's bytes in this form
---@return integer records widened
function TradesUtils.Widen(run, from, to)
    local none, widened = string.rep(Digits(0, 1), to - from), 0
    local per = TradesUtils.PerBlock(to)
    local blocks = {}
    for _, block in ipairs(run.blocks) do
        if type(block) == "string" and #block % from == 0 then
            local parts = {}
            for p = 1, #block - from + 1, from do
                parts[#parts + 1] = sub(block, p, p + from - 1) .. none
                widened = widened + 1
            end
            for first = 1, #parts, per do
                blocks[#blocks + 1] = table.concat(parts, "", first, math.min(#parts, first + per - 1))
            end
        end
    end
    local size, bn, bo = to, {}, {}
    for k, block in ipairs(blocks) do
        bo[k], bn[k] = TimeAt(block, 1), TimeAt(block, #block - size + 1)
    end
    run.blocks, run.bn, run.bo, run.n = blocks, bn, bo, widened
    return widened
end

---Give a record held with no event id the id of the history's event it is.
---@param run table
---@param k integer its block
---@param p integer its first byte
---@param eventId number
function TradesUtils.SetEvent(run, k, p, eventId)
    local block = run.blocks[k]
    run.blocks[k] = sub(block, 1, p + 15) .. Digits((Within(eventId, LIMITS.event)), 9) .. sub(block, p + 25)
end

---Give a record held with no Fair Price of its time, or (a sale) no time put up, the one handed in: a sale written
---before the listing it was out of was matched (the backfill's, then the capture's) takes them then. A figure held stays.
---@param run table
---@param size integer
---@param k integer its block
---@param p integer its first byte
---@param fair number|nil
---@param listedAt integer|nil
---@return boolean changed
function TradesUtils.SetFigures(run, size, k, p, fair, listedAt)
    local block = run.blocks[k]
    local heldFair, heldListed = FiguresAt(block, p, size)
    local changed = false
    if not heldFair and TradesUtils.Tenths(fair) > 0 then
        block = sub(block, 1, p + 24) .. Digits((Within(TradesUtils.Tenths(fair), LIMITS.fair)), 6) .. sub(block, p + 31)
        changed = true
    end
    if size >= 35 and not heldListed and listedAt then
        local minutes = Within(floor((listedAt - StoreUtils.EPOCH) / 60), LIMITS.minutes)
        if minutes > 0 then
            block = sub(block, 1, p + 30) .. Digits(minutes, 4) .. sub(block, p + 35)
            changed = true
        end
    end
    run.blocks[k] = block
    return changed
end

---Drop the oldest records, `count` of them.
---@param run table
---@param size integer
---@param count integer
local function DropOldest(run, size, count)
    local blocks, bn, bo = run.blocks, run.bn, run.bo
    local left = count
    while left > 0 and #blocks > 0 do
        local held = #blocks[1] / size
        if held <= left then
            table.remove(blocks, 1)
            table.remove(bn, 1)
            table.remove(bo, 1)
            left = left - held
        else
            blocks[1] = sub(blocks[1], left * size + 1)
            bo[1] = TimeAt(blocks[1], 1)
            left = 0
        end
    end
    run.n = run.n - (count - left)
    return count - left
end

---Drop every record older than `cutoff`.
---@param run table
---@param size integer
---@param cutoff integer seconds since 1970
---@return integer dropped
function TradesUtils.DropBefore(run, size, cutoff)
    local older = 0
    for k = 1, #run.blocks do
        if run.bo[k] >= cutoff then
            break
        end
        local block = run.blocks[k]
        if run.bn[k] < cutoff then
            older = older + #block / size
        else
            for p = 1, #block - size + 1, size do
                if TimeAt(block, p) >= cutoff then
                    break
                end
                older = older + 1
            end
            break
        end
    end
    return DropOldest(run, size, older)
end

---Drop the oldest records past `max`.
---@param run table
---@param size integer
---@param max integer
---@return integer dropped
function TradesUtils.DropToCount(run, size, max)
    if run.n <= max then
        return 0
    end
    return DropOldest(run, size, run.n - max)
end

---Write a run's blocks again whole, the records in their order, where they take a tenth more blocks than they need
---(Insert leaves part-filled blocks between batches read newest first). The daily pass's.
---@param run table
---@param size integer
---@return integer blocks saved; 0 where the run was left as it was
function TradesUtils.Compact(run, size)
    local per = TradesUtils.PerBlock(size)
    local need = math.ceil(run.n / per)
    local before = #run.blocks
    if before <= need + floor(need / 10) then
        return 0
    end
    local blocks, bn, bo, parts, held = {}, {}, {}, {}, 0
    local function Flush()
        if held > 0 then
            local block = table.concat(parts)
            blocks[#blocks + 1], bo[#bo + 1], bn[#bn + 1] = block, TimeAt(block, 1), TimeAt(block, #block - size + 1)
            parts, held = {}, 0
        end
    end
    for _, block in ipairs(run.blocks) do
        local p, count = 1, #block / size
        while count > 0 do
            local take = math.min(per - held, count)
            parts[#parts + 1] = sub(block, p, p + take * size - 1)
            p, count, held = p + take * size, count - take, held + take
            if held == per then
                Flush()
            end
        end
    end
    Flush()
    run.blocks, run.bn, run.bo = blocks, bn, bo
    return before - #blocks
end

---A run as saved, mended where it is short of its form: blocks that are not whole records dropped, each block's
---newest and oldest and the count worked out again from the blocks. (The journal is the player's own record and
---cannot be read again from the game: mended, never begun anew where its blocks can be read.)
---@param run any
---@param size integer
---@return table run a sound run (a new empty one where `run` had no blocks)
---@return boolean mended something was out of step
function TradesUtils.Repair(run, size)
    if type(run) ~= "table" or type(run.blocks) ~= "table" then
        return TradesUtils.NewRun(), true
    end
    local blocks, bn, bo, n = {}, {}, {}, 0
    for _, block in ipairs(run.blocks) do
        if type(block) == "string" and #block > 0 and #block % size == 0 then
            blocks[#blocks + 1], bo[#bo + 1], bn[#bn + 1] = block, TimeAt(block, 1), TimeAt(block, #block - size + 1)
            n = n + #block / size
        end
    end
    local mended = #blocks ~= #run.blocks or run.n ~= n or type(run.bn) ~= "table" or type(run.bo) ~= "table"
    for k = 1, #blocks do
        if not mended and (run.bn[k] ~= bn[k] or run.bo[k] ~= bo[k]) then
            mended = true
        end
    end
    if mended then
        run.blocks, run.bn, run.bo, run.n = blocks, bn, bo, n
    end
    return run, mended
end

---Call `each(item, guild)` for every record of a run, in no order (the places it names).
---@param run table
---@param size integer
---@param each fun(item: integer, guild: integer)
function TradesUtils.EachPlace(run, size, each)
    for _, block in ipairs(run.blocks) do
        for p = 1, #block - size + 1, size do
            each(ReadDigits(block, p, 3), ReadDigits(block, p + 3, 2))
        end
    end
end

GSL.TradesUtils = TradesUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("TradesUtils")
end
