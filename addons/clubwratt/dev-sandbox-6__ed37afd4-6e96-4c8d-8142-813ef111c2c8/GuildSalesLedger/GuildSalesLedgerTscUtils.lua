-- GuildSalesLedgerTscUtils.lua: the text forms of the Ledger's own copy of TSC Price Fetcher's averages (pure).
--
-- The lean-memory plan's third part. The user, 2026-12-06: "I'm thinking that, as a user, what I
-- can do once a day is enable TSC, but then I can disable it because TSC probably has a huge,
-- huge database as well. It's probably redundant data with what we have. Perhaps once a day, I
-- can enable TSC, and then our add-on can say to disable it or something like that." TSC's own
-- table answers 42,000 item ids and holds about 7 MB once read (its v120, measured), read anew at
-- every arrival in the world. The Ledger reads two figures of it: the average of the item's quality
-- and the item's average over every quality (FinderUtils.TscExact and TscWhole; the price rule's
-- estimates and the tooltip's line are made of those two). So it keeps those figures (each
-- quality's average and the item's) for every id TSC holds, and reads them when TSC is switched off.
-- (The owner, 2026-12-07: "Why does it only copy items I've already scanned, theres no way I'm going
-- to encounter every item they have data for". Through 0.36.5 the copy held two figures for each
-- place of the Ledger's one item list, the items of the trader scans alone: version 1, 14 digits a
-- place, read by place. It is no longer read: a saved copy of that form is taken as none.)
-- The form is below, under "the full copy's form".
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils

local TscUtils = {}

TscUtils.VERSION = 2            -- the full copy (1: the item list's places, through 0.36.5)
TscUtils.SPAN = 1500            -- item ids a slice of the copying walks (TSC's table answers by id alone: it cannot be listed)
TscUtils.FLOOR = 300000         -- the copying walks ids up to this at least (TSC v120's highest id: 225,220)
TscUtils.GAP = 50000            -- and on past the highest id found until this many in a row hold nothing (v120's widest gap: 10,011)
TscUtils.STALE_DAYS = 7         -- a copy taken longer ago than this is said to be old
TscUtils.SAVED_MOST = 1800      -- the longest block a sound copy has (a saved string of 2,000 corrupts the console's save)
-- TSC Price Fetcher 2's public listing (the add-on whose data file and API the Ledger reads).
TscUtils.ADDON_NAME = "TSCPriceFetcher2"
TscUtils.PAGE_URL = "https://mods.bethesda.net/en/elderscrollsonline/details/2a88cc14-8e8c-4b73-9605-2e1d7c764e23"

local ENCODE, DECODE = StoreUtils.ENCODE, StoreUtils.DECODE
local byte, char, floor = string.byte, string.char, math.floor

-- Which of an entry's five triples is an item's quality's: the quality's own number, white (1) in the 1st to
-- legendary (5) in the 5th, for every item. TSC's own collector (TSCDataHub v127, extractSalesDetails and
-- encodeFlags) sends each sale with the game's functional quality, 1 to 5 ("1=Normal, 2=Fine, 3=Superior, 4=Epic,
-- 5=Legendary"; trash sent as 1): five qualities for five triples. TSC Price Fetcher's own reader (v120 API.lua,
-- GetPrice and GetItemData) takes the triple at quality + 1 under its comment "0-4", one too high (TscReaderIndex).
-- The data agrees: the green Companion's Ring 176995 has its one per-quality figure, 2,237, in the 2nd triple, the
-- purple Companion's Helm 177061 its 349,227 in the 4th, the purple Mace of Shared Pain 210659 its 4,153 in the 4th;
-- 168 ids fill the 1st triple, which under quality + 1 would be trash the collector never sends (v120, PlayStation
-- NA; reports/tsc and reports/tscline, 2026-12-08). Through 0.56.3 only companion gear was read so.
---@param quality integer|nil an item's quality as a scan keeps it (0 to 5)
---@return integer index its triple's place in TSC's entry, 1 to 5 (trash, 0, reads the 1st: TSC keeps none of its own)
function TscUtils.QualityIndex(quality)
    return math.max(1, math.min(5, tonumber(quality) or 0))
end

---THE choice of TSC's figure for an item, for every reader: the tooltip's TSC line, the Market's row, the price and a
---deal's bound, "Others see TSC". James, 2026-12-08 about 16:50: "if we know that TSC matches the gear the same way
---that we do, then we show the price. But if it does not match the same qualifiers that we have, then it should show
---mismatch on the tooltips." And about 23:15: "If TSC is a mismatch with item, you just ... need to show me that it's a
---mismatch."
---  TSC's figure of the item's own quality (QualityIndex) is of this item: it is the figure.
---  Where TSC keeps figures by quality for the id but none of this quality, its figure over every quality is of other
---    items (the id in other qualities): it is shown marked, and prices nothing (the Mara's Balm Ring: a white one).
---  Where TSC keeps the id as one item (the figure over every quality alone: a material, a style page, a potion), that
---    figure is the item's own price: shown unmarked (James, 2026-12-08 about 02:45, of Scrib Jelly and a style page:
---    an item TSC prices directly never says "(mismatch)").
---  Except an item known to go for its own quality (`own`: companion gear, by the 0.54.2 rule, and other gear the
---    ledger knows so where the asker has it): its figure over every quality is never its own.
---Makes no table and no string.
---@param exact number|nil TSC's figure of the item's own quality
---@param whole number|nil TSC's figure of the id over every quality (its "Item Avg")
---@param byQuality boolean|nil TSC keeps a figure for some quality of the id
---@param own boolean|nil the item goes for its own quality
---@return number|nil figure nil where TSC has none
---@return boolean mismatch the figure is no figure of this item: shown "(mismatch)", priced by no reader
function TscUtils.Pick(exact, whole, byQuality, own)
    if exact then
        return exact, false
    end
    if whole then
        return whole, (byQuality or own) and true or false
    end
    return nil, false
end

---The triple TSC Price Fetcher's own reader takes for a quality (v120 API.lua, GetPrice and GetItemData): the
---functional quality + 1, whatever the item. The price TSC's Auto List Average sets is read by it (Tsc.AsTscPrices),
---whatever the Ledger reads as the item's own figure (QualityIndex). (The release gate's review of gsl-tsc, R1.)
---@param quality integer|nil
---@return integer index 1 to 5
function TscUtils.TscReaderIndex(quality)
    return math.max(1, math.min(5, (tonumber(quality) or 0) + 1))
end

-- ---------------------------------------------------------------- the full copy's form
-- (The owner, 2026-12-07: "Why does it only copy items I've already scanned, theres no way I'm going to
-- encounter every item they have data for".) Every id TSC holds, in item id order. A record:
--   the id's step from the record before (the whole id where it opens a block)   a base-45 number
--   which figures follow (one digit: 1, 2, 4, 8, 16 for the qualities' averages, 32 for the item's)
--   the item's average over every quality, where TSC has one                     a base-45 number
--   each quality's average that TSC has, in order; 0 where it is the item's     a base-45 number each
-- A base-45 number is written low digits first: a digit of 45 or more says another follows (its value
-- less 45), one under 45 ends it. Blocks of at most 300 digits (under the 1,800 a saved string may have:
-- the console corrupts its save at a string of 2,000), a record never split between two; each block
-- opens with its first id whole, so a binary search over the blocks' first digits finds an item's block
-- with no index held beside them, and a lookup walks at most one block's 40 or so records.
-- Measured on TSC's PlayStation NA data of 2025-12-24 (42,287 ids; reports/tsc-full/probe_real.lua,
-- JIT off): 1,126 blocks, 0.33 MB of text, 0.36 MB held with the strings and their list; a lookup 7 us
-- and no garbage, against 1.4 us to read TSC's own entry. Blocks of 1,800: 0.32 MB held, 30 us.
TscUtils.MAX_BLOCK = 300

local POW = { 1, 2, 4, 8, 16, 32 }
local FIGURES = {}          -- [mask] = how many numbers follow it (made once: 64 numbers)
for mask = 0, 63 do
    local count = 0
    for bit = 1, 6 do
        if floor(mask / POW[bit]) % 2 == 1 then
            count = count + 1
        end
    end
    FIGURES[mask] = count
end

local find = string.find

---A field's figure as FinderUtils' NumberField reads it (digits; a decimal point after them rounds
---up; none, or 0, is no figure), from `at` on.
local function FieldAt(entry, at)
    local value, digits = 0, 0
    while true do
        local code = byte(entry, at)
        if not code or code < 48 or code > 57 then
            if code == 46 and digits > 0 then
                value = value + 1
            end
            break
        end
        value, digits, at = value * 10 + (code - 48), digits + 1, at + 1
    end
    if digits == 0 or value <= 0 then
        return nil
    end
    return value
end

---The six figures the Ledger reads of one of TSC's entries, in one pass: each quality's average
---(fields 1, 4, 7, 10, 13) and the item's over every quality (field 16), exactly as
---FinderUtils.TscExact and TscWhole read them. Makes no table and no string.
---@param entry string
---@return number|nil q1, number|nil q2, number|nil q3, number|nil q4, number|nil q5, number|nil whole
function TscUtils.Figures(entry)
    local q1, q2, q3, q4, q5, whole
    local at = 1
    for field = 1, 16 do
        if field == 1 then q1 = FieldAt(entry, at)
        elseif field == 4 then q2 = FieldAt(entry, at)
        elseif field == 7 then q3 = FieldAt(entry, at)
        elseif field == 10 then q4 = FieldAt(entry, at)
        elseif field == 13 then q5 = FieldAt(entry, at)
        elseif field == 16 then whole = FieldAt(entry, at)
        end
        if field < 16 then
            local comma = find(entry, ",", at, true)
            if not comma then
                break
            end
            at = comma + 1
        end
    end
    return q1, q2, q3, q4, q5, whole
end

---@return integer the new length
local function PutNumber(buf, n, value)
    while value >= 45 do
        n = n + 1
        buf[n] = ENCODE[45 + value % 45]
        value = floor(value / 45)
    end
    n = n + 1
    buf[n] = ENCODE[value]
    return n
end

local function PutRecord(buf, n, step, q1, q2, q3, q4, q5, whole)
    n = PutNumber(buf, n, step)
    local mask = (q1 and 1 or 0) + (q2 and 2 or 0) + (q3 and 4 or 0) + (q4 and 8 or 0) + (q5 and 16 or 0) + (whole and 32 or 0)
    n = n + 1
    buf[n] = ENCODE[mask]
    if whole then n = PutNumber(buf, n, whole) end
    if q1 then n = PutNumber(buf, n, q1 == whole and 0 or q1) end
    if q2 then n = PutNumber(buf, n, q2 == whole and 0 or q2) end
    if q3 then n = PutNumber(buf, n, q3 == whole and 0 or q3) end
    if q4 then n = PutNumber(buf, n, q4 == whole and 0 or q4) end
    if q5 then n = PutNumber(buf, n, q5 == whole and 0 or q5) end
    return n
end

---The digits put so far, as a block's text (in pieces of 200: a call takes a bounded count of arguments).
local function Text(take)
    local parts, buf, n = take.parts, take.buf, take.n
    for from = 1, n, 200 do
        parts[#parts + 1] = char(unpack(buf, from, math.min(n, from + 199)))
    end
    local text = table.concat(parts)
    for index = #parts, 1, -1 do
        parts[index] = nil
    end
    return text
end

---A take of TSC's table under way: what the copying adds to, slice by slice.
---@return table
function TscUtils.NewTake()
    return { blocks = {}, buf = {}, parts = {}, n = 0, prev = 0, items = 0, byq = 0 }     -- (byq: ids with figures by quality, TscUtils.Pick)
end

---Add one of TSC's entries. Ids come in item id order (fail fast where one does not).
---@param take table
---@param itemId integer
---@param entry string TSC's entry for the id
---@return boolean added it has a figure (an entry with none is left out)
function TscUtils.Add(take, itemId, entry)
    if itemId <= take.prev then
        error(string.format("TSC copy: id %s after %s: a take is in item id order", tostring(itemId), tostring(take.prev)))
    end
    local q1, q2, q3, q4, q5, whole = TscUtils.Figures(entry)
    if not (q1 or q2 or q3 or q4 or q5 or whole) then
        return false
    end
    local n = PutRecord(take.buf, take.n, take.n == 0 and itemId or itemId - take.prev, q1, q2, q3, q4, q5, whole)
    if n > TscUtils.MAX_BLOCK then
        -- The block is full: closed as it stood, and the record opens the next with its id whole.
        take.blocks[#take.blocks + 1] = Text(take)
        n = PutRecord(take.buf, 0, itemId, q1, q2, q3, q4, q5, whole)
    end
    take.n, take.prev, take.items = n, itemId, take.items + 1
    if q1 or q2 or q3 or q4 or q5 then
        take.byq = take.byq + 1
    end
    return true
end

---Close the take: its last block.
---@return string[] blocks
---@return integer items
function TscUtils.Close(take)
    if take.n > 0 then
        take.blocks[#take.blocks + 1] = Text(take)
        take.n = 0
    end
    return take.blocks, take.items
end

---@return integer value, integer at  the base-45 number at `at`, and where the next begins (a stray byte, or the end, reads 0)
local function GetNumber(block, at)
    local value, scale = 0, 1
    while true do
        local digit = DECODE[byte(block, at) or 35]
        at = at + 1
        if digit < 45 then
            return value + digit * scale, at
        end
        value, scale = value + (digit - 45) * scale, scale * 45
    end
end

---@param block string
---@return integer the id its first record is of
function TscUtils.FirstId(block)
    return (GetNumber(block, 1))
end

---The block an item's record would lie in: the last whose first id is not above it.
---@param blocks string[]
---@param itemId integer
---@return integer|nil k nil where the id lies before the first block
function TscUtils.BlockOf(blocks, itemId)
    local low, high, found = 1, #blocks, nil
    while low <= high do
        local middle = floor((low + high) / 2)
        if GetNumber(blocks[middle], 1) <= itemId then
            found, low = middle, middle + 1
        else
            high = middle - 1
        end
    end
    return found
end

---An item's figures off one block: a walk of its records from the block's start.
---@param block string
---@param itemId integer
---@param index integer the quality's place, 1 to 5
---@return number|nil exact, number|nil whole, boolean byQuality TSC holds a figure for some quality of the id (an entry with the Item Avg alone has none)
function TscUtils.InBlock(block, itemId, index)
    local at, id, length = 1, 0, #block
    while at <= length do
        local step
        step, at = GetNumber(block, at)
        id = id + step
        local mask = DECODE[byte(block, at)]
        at = at + 1
        if mask > 63 or id > itemId then
            return nil, nil
        end
        if id == itemId then
            local whole, exact = nil, nil
            if mask >= 32 then
                whole, at = GetNumber(block, at)
            end
            for quality = 1, index do
                if floor(mask / POW[quality]) % 2 == 1 then
                    local value
                    value, at = GetNumber(block, at)
                    if quality == index then
                        exact = value == 0 and whole or value
                    end
                end
            end
            return exact, whole, mask % 32 > 0
        end
        for _ = 1, FIGURES[mask] do
            at = (find(block, "[#-O]", at) or length) + 1      -- (a number ends at its first digit under 45: bytes 35 to 79)
        end
    end
    return nil, nil
end

---An item's figures off the copy: its block by a binary search, then that block's records.
---@param blocks string[]
---@param itemId integer
---@param index integer the quality's place, 1 to 5
---@return number|nil exact, number|nil whole  nil each where TSC holds none
function TscUtils.Lookup(blocks, itemId, index)
    local k = TscUtils.BlockOf(blocks, itemId)
    if not k then
        return nil, nil
    end
    return TscUtils.InBlock(blocks[k], itemId, index)
end

---@param top integer|nil the highest id with an entry found so far
---@return integer the id the copying walks to, at least: past the highest id found by TscUtils.GAP, never under TscUtils.FLOOR
function TscUtils.End(top)
    return math.max(TscUtils.FLOOR, (top or 0) + TscUtils.GAP)
end

---Whether a copy has its shape: this version's, its dates numbers, its blocks digits of at most
---1,800 bytes whose first ids rise. Looked at once a UI load; a block's bytes are looked at when the
---block is first read (BlockSound).
---@param copy any
---@return boolean
function TscUtils.Valid(copy)
    if type(copy) ~= "table" or copy.v ~= TscUtils.VERSION or type(copy.blocks) ~= "table" then
        return false
    end
    for _, key in ipairs({ "items", "date", "version", "at" }) do
        if type(copy[key]) ~= "number" then
            return false
        end
    end
    local before = 0
    for k = 1, #copy.blocks do
        local block = copy.blocks[k]
        if type(block) ~= "string" or #block == 0 or #block > TscUtils.SAVED_MOST then
            return false
        end
        local first = TscUtils.FirstId(block)
        if first <= before then
            return false    -- (a binary search needs them rising; a stray first byte reads 0)
        end
        before = first
    end
    return #copy.blocks > 0
end

---Whether a copy just taken is refused, the copy held kept (the review of 0.35.0, B1, restated for
---ids): where TSC's table gave no figure at all (TSC on, but its world's table or its data file
---missing: its API then gives `priceData = {}`), or a figure for under half the ids the copy held
---has. Half: TSC's tables are renewed over the same items (v120's four files hold 29,363 to 45,365
---ids each), so one that lost half is taken as cut short, not as a changed market; keeping the copy
---held costs its age, taking the short one costs every lost item's TSC figure until TSC is on again.
---(Through 0.36.5 the count was of the held copy's items still in the item list: the copy no longer
---depends on the list.)
---@param takenItems integer the ids the new copy has a figure for
---@param held table|nil the copy held (sound), or nil
---@return boolean refused
function TscUtils.Refused(takenItems, held)
    if takenItems == 0 then
        return true
    end
    return held ~= nil and held.items > takenItems * 2
end

---@param block string
---@return boolean every byte is one of the 90 digits
function TscUtils.BlockSound(block)
    for at = 1, #block do
        local code = byte(block, at)
        if code < 35 or code > 126 or code == 92 or code == 124 then
            return false
        end
    end
    return true
end

---@param seconds number|nil seconds since 1970
---@return string "2025-12-24" (the day by universal time); "?" where there is no date
function TscUtils.DateText(seconds)
    if type(seconds) ~= "number" or seconds <= 0 then
        return "?"
    end
    -- Days to a civil date (the proleptic Gregorian calendar), with no os library: the game's Lua has none to rely on.
    local z = floor(seconds / 86400) + 719468
    local era = floor(z / 146097)
    local doe = z - era * 146097
    local yoe = floor((doe - floor(doe / 1460) + floor(doe / 36524) - floor(doe / 146096)) / 365)
    local doy = doe - (365 * yoe + floor(yoe / 4) - floor(yoe / 100))
    local mp = floor((5 * doy + 2) / 153)
    local day = doy - floor((153 * mp + 2) / 5) + 1
    local month = mp < 10 and mp + 3 or mp - 9
    local year = yoe + era * 400 + (month <= 2 and 1 or 0)
    return string.format("%04d-%02d-%02d", year, month, day)
end

---@param since number|nil
---@param now number
---@return integer|nil days whole days from `since` to `now`, never under 0; nil without a date
function TscUtils.AgeDays(since, now)
    if type(since) ~= "number" or since <= 0 then
        return nil
    end
    return math.max(0, floor((now - since) / 86400))
end

---@param title any a catalog listing's title, or an add-on's name
---@return boolean it is TSC Price Fetcher's ("TSC Price Fetcher 2", "TSCPriceFetcher2"), whatever its spacing and case
function TscUtils.SameAddOn(title)
    if type(title) ~= "string" then
        return false
    end
    local bare = string.gsub(string.lower(title), "[^%w]", "")
    return bare == "tscpricefetcher2" or bare == "tscpricefetcher"
end

---@param days integer
---@return string "today", "1 day ago", "8 days ago"
function TscUtils.Ago(days)
    if days <= 0 then
        return "today"
    end
    return days == 1 and "1 day ago" or (days .. " days ago")
end

GSL.TscUtils = TscUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("TscUtils")
end
