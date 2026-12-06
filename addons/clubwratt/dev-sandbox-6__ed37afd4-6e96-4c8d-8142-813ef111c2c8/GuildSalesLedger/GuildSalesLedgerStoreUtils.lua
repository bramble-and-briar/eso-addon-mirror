-- GuildSalesLedgerStoreUtils.lua: the ledger's text forms (pure).
--
-- An item is "id:subtype:level:instance;quality;name". The four numbers come from an item link
-- and are what tells two things of one name apart: the id (which carries a set piece's trait),
-- the subtype and level (quality and level of gear), the instance field (a crafted potion's
-- effects). Enchantment, style, charges and who crafted it are left out, so one sword sold
-- twice is one item. A link the game accepts is built back from those four numbers.
-- That is the key a link gives. The ledger's key of an item is ItemActions': a set piece of the
-- set collection has its piece's key (PieceKey) in whatever trait, quality and level.
--
-- A sale is "item,quantity,price,time[,flag];", every field a decimal number: the item's
-- position in the item list, the stack size, the gold paid for the stack, the time in seconds
-- since EPOCH, and 1 where the player was the seller. Sales are held as blocks of text under
-- BLOCK_LIMIT bytes: a table per sale would cost ten times the memory, and the console fails
-- to save any string of 2000 bytes or more.
--
-- What has been read from a guild's history is a list of event id ranges, lowest first, as
-- pairs: { lowest, highest, lowest, highest, ... }. Event ids only grow, so a range says
-- "every sale between these two has been read".
local GSL = GuildSalesLedger

local StoreUtils = {}

StoreUtils.EPOCH = 1700000000
StoreUtils.BLOCK_LIMIT = 1800
-- item, quantity, price, time, flag ("" where the sale has none)
StoreUtils.SALE_PATTERN = "(%d+),(%d+),(%d+),(%d+),?(%d*);"

local byte = string.byte
local MAX_NAME_LENGTH = 120
local LINK_ZEROES = string.rep("0:", 17) -- fields 4 to 20 of an item link
-- A set piece is one item whatever its trait, quality and level (ItemActions): its key carries
-- this subtype and level, a champion 160 epic's, so the link built from it shows a real item.
local PIECE_FIELDS = ":364:50:0"

-- What an item's key is. 2: a set piece's key is its piece's (1: every trait, quality and level
-- of it had a key of its own). A ledger kept under another number is read again (StoreActions).
StoreUtils.KEYS = 2

---@param link string an item link as the game writes it
---@return string|nil key "id:subtype:level:instance", nil where this is no item link
---@return integer|nil itemId
function StoreUtils.KeyOfLink(link)
    if type(link) ~= "string" then
        return nil, nil
    end
    local data = string.match(link, "^|H%d:item:([%-%d:]+)|h")
    if not data then
        return nil, nil
    end
    local id, subtype, level, rest = string.match(data, "^(%d+):(%-?%d+):(%-?%d+)(.*)$")
    if not id then
        id, subtype, level, rest = string.match(data, "^(%d+)"), "0", "0", ""
        if not id then
            return nil, nil
        end
    end
    local instance = "0"
    local _, colons = string.gsub(rest, ":", "")
    if colons == 18 then
        instance = string.match(rest, ":(%-?%d+)$") or "0"
    end
    return id .. ":" .. subtype .. ":" .. level .. ":" .. instance, tonumber(id)
end

---@param pieceId integer the id the set collection names a piece by
---@return string key the key of that piece in every trait, quality and level
function StoreUtils.PieceKey(pieceId)
    return string.format("%d", pieceId) .. PIECE_FIELDS
end

---@param key string
---@return string|nil link
function StoreUtils.LinkOfKey(key)
    local id, subtype, level, instance = string.match(key, "^(%d+):(%-?%d+):(%-?%d+):(%-?%d+)$")
    if not id then
        return nil
    end
    return "|H1:item:" .. id .. ":" .. subtype .. ":" .. level .. ":" .. LINK_ZEROES .. instance .. "|h|h"
end

---A link with its twentieth field set: there a piece of armour has its condition (10000 is
---whole) and a weapon its enchantment's charges. A link made from a key has 0 there, and the
---game's tooltip then says "Armor 0/2772" over an empty bar.
---@param link string
---@param amount integer
---@return string the link as it was where it has not the 21 fields of an item's
function StoreUtils.WithCharge(link, amount)
    local head, data, tail = string.match(link, "^(|H%d:item:)([%-%d:]+)(|h.*)$")
    if not head then
        return link
    end
    local fields = {}
    for field in string.gmatch(data, "[^:]+") do
        fields[#fields + 1] = field
    end
    if #fields ~= 21 then
        return link
    end
    fields[20] = string.format("%d", amount)
    return head .. table.concat(fields, ":") .. tail
end

---@param name string
---@return string name as an item list keeps it: cut to 120 bytes
function StoreUtils.NameText(name)
    name = tostring(name or "")
    if #name > MAX_NAME_LENGTH then
        name = string.sub(name, 1, MAX_NAME_LENGTH)
    end
    return name
end

---@param key string
---@param quality integer the game's display quality (0 to 6)
---@param name string
---@return string
function StoreUtils.ItemText(key, quality, name)
    return key .. ";" .. tostring(math.floor(tonumber(quality) or 0)) .. ";" .. StoreUtils.NameText(name)
end

---@param text string an entry of the item list
---@return string|nil key
---@return integer quality
---@return string name
function StoreUtils.ReadItem(text)
    local key, quality, name = string.match(text or "", "^([^;]*);(%d+);(.*)$")
    if not key then
        return nil, 0, ""
    end
    return key, tonumber(quality) or 0, name
end

---@param text string an entry of the item list
---@return string|nil key
function StoreUtils.KeyOfItem(text)
    return string.match(text or "", "^([^;]*);")
end

---@param item integer position in the item list
---@param quantity integer
---@param price integer gold for the whole stack
---@param time integer seconds since 1970
---@param flag integer|nil 1 where the player sold it
---@return string
function StoreUtils.EncodeSale(item, quantity, price, time, flag)
    if flag and flag > 0 then
        return string.format("%d,%d,%d,%d,%d;", item, quantity, price, time - StoreUtils.EPOCH, flag)
    end
    return string.format("%d,%d,%d,%d;", item, quantity, price, time - StoreUtils.EPOCH)
end

---Call `each(item, quantity, price, time, flag)` for every sale of a block, the numbers read
---off the block's bytes. No string is made on the way: a pattern's captures are five strings
---a sale, megabytes over a ledger or a trader's scan, and the console's collector leaves
---released memory standing in the add-on pool for a long while.
---@param block string sales (or a scan's listings, which have a sale's form) one after another
---@param each fun(item: integer, quantity: integer, price: integer, time: integer, flag: integer) time in seconds since 1970; flag 0 where the sale has none
function StoreUtils.EachSale(block, each)
    local field, value, digits, sound = 1, 0, 0, true
    local item, quantity, price, time = 0, 0, 0, 0
    for position = 1, #block do
        local code = byte(block, position)
        if code >= 48 and code <= 57 then
            value, digits = value * 10 + (code - 48), digits + 1
        elseif code == 44 then
            -- "," ends a field; each of the first four holds a number
            if digits == 0 then
                sound = false
            elseif field == 1 then
                item = value
            elseif field == 2 then
                quantity = value
            elseif field == 3 then
                price = value
            elseif field == 4 then
                time = value
            end
            field, value, digits = field + 1, 0, 0
        elseif code == 59 then
            -- ";" ends a sale: after four fields the value is the time, after five the flag
            -- (which may be empty). A record of another form is passed over.
            if sound then
                if field == 4 and digits > 0 then
                    each(item, quantity, price, value + StoreUtils.EPOCH, 0)
                elseif field == 5 then
                    each(item, quantity, price, time + StoreUtils.EPOCH, value)
                end
            end
            field, value, digits, sound = 1, 0, 0, true
        else
            sound = false
        end
    end
end

---An item text's numbers, read off its bytes with no string made (EachSale's reason).
---@param text string an entry of an item list, "id:subtype:level:instance;quality;name"
---@return integer|nil itemId nil where the text does not begin with one
---@return integer level the key's level field
---@return integer quality
function StoreUtils.ItemNumbers(text)
    local field, value, digits = 1, 0, 0     -- fields 1 to 4 are the key's, 5 the quality
    local itemId, level = nil, 0
    for position = 1, #text do
        local code = byte(text, position)
        if code >= 48 and code <= 57 then
            value, digits = value * 10 + (code - 48), digits + 1
        elseif code == 58 or code == 59 then
            -- ":" ends a field of the key, ";" the key and then the quality
            if field == 1 then
                if digits == 0 then
                    return nil, 0, 0
                end
                itemId = value
            elseif field == 3 then
                level = value
            elseif field == 5 then
                return itemId, level, value
            end
            field = (code == 59) and 5 or (field + 1)
            value, digits = 0, 0
        end
    end
    return itemId, level, 0
end

---@param a string an entry of an item list
---@param b string another, of whichever item list
---@return boolean both name the same key
function StoreUtils.SameKey(a, b)
    for position = 1, #a do
        local code = byte(a, position)
        if code ~= byte(b, position) then
            return false
        end
        if code == 59 then
            return true
        end
    end
    return false
end

---@param block string
---@return integer sales
function StoreUtils.CountSales(block)
    local _, sales = string.gsub(block, ";", "")
    return sales
end

---Append sales to a guild's blocks: the last block is filled up first, then new ones opened.
---@param blocks string[]
---@param bn integer[] per block, the time of its newest sale
---@param bo integer[] per block, the time of its oldest sale
---@param records string[] encoded sales
---@param times integer[] their times, seconds since 1970
function StoreUtils.Pack(blocks, bn, bo, records, times)
    if #records == 0 then
        return
    end
    local k = #blocks
    local parts, size, newest, oldest = {}, 0, nil, nil
    if k > 0 then
        parts[1], size, newest, oldest = blocks[k], #blocks[k], bn[k], bo[k]
    else
        k = 1
    end
    for i = 1, #records do
        local record, time = records[i], times[i]
        if size > 0 and size + #record > StoreUtils.BLOCK_LIMIT then
            blocks[k], bn[k], bo[k] = table.concat(parts), newest, oldest
            k = k + 1
            parts, size, newest, oldest = {}, 0, nil, nil
        end
        parts[#parts + 1] = record
        size = size + #record
        if not newest or time > newest then
            newest = time
        end
        if not oldest or time < oldest then
            oldest = time
        end
    end
    blocks[k], bn[k], bo[k] = table.concat(parts), newest, oldest
end

---Rewrite a block for a renumbered item list.
---@param block string
---@param remap table<integer, integer> old position -> new position
---@return string
function StoreUtils.RemapBlock(block, remap)
    return (string.gsub(block, "(%d+)(,[^;]*;)", function(item, rest)
        return tostring(remap[tonumber(item)] or 0) .. rest
    end))
end

-- ---------------------------------------------------------------- ranges of event ids read

---Add a range to the list, merging every range it overlaps or borders (ids are whole numbers:
---a range ending at 7 and one starting at 8 leave nothing between them).
---@param ranges number[] pairs, lowest first; changed in place
---@param lo number
---@param hi number
function StoreUtils.AddRange(ranges, lo, hi)
    local out, placed = {}, false
    for i = 1, #ranges, 2 do
        local a, b = ranges[i], ranges[i + 1]
        if b < lo - 1 then
            out[#out + 1], out[#out + 2] = a, b
        elseif a > hi + 1 then
            if not placed then
                out[#out + 1], out[#out + 2] = lo, hi
                placed = true
            end
            out[#out + 1], out[#out + 2] = a, b
        else
            lo, hi = math.min(lo, a), math.max(hi, b)
        end
    end
    if not placed then
        out[#out + 1], out[#out + 2] = lo, hi
    end
    for i = #ranges, #out + 1, -1 do
        ranges[i] = nil
    end
    for i = 1, #out do
        ranges[i] = out[i]
    end
end

---The newest stretch of [lo, hi] that no range covers.
---@param ranges number[]
---@param lo number
---@param hi number
---@return number|nil gapLo nil where the whole of [lo, hi] is covered
---@return number|nil gapHi
function StoreUtils.NewestGap(ranges, lo, hi)
    local top = hi
    for i = #ranges - 1, 1, -2 do
        if top < lo then
            return nil, nil
        end
        local a, b = ranges[i], ranges[i + 1]
        if b < top then
            return math.max(lo, b + 1), top
        elseif a <= top then
            top = a - 1
        end
    end
    if top < lo then
        return nil, nil
    end
    return lo, top
end

---Keep the list short: the oldest ranges are joined, which marks the gap between them as read.
---@param ranges number[]
---@param maxRanges integer
function StoreUtils.TrimRanges(ranges, maxRanges)
    while #ranges / 2 > maxRanges do
        ranges[2] = ranges[4]
        table.remove(ranges, 4)
        table.remove(ranges, 3)
    end
end

---@param ranges number[]
---@return string[] the same numbers as decimal text
function StoreUtils.RangesToText(ranges)
    local out = {}
    for i = 1, #ranges do
        out[i] = string.format("%.0f", ranges[i])
    end
    return out
end

---@param texts string[]|nil
---@return number[] ranges; an odd or unreadable list reads as empty
function StoreUtils.RangesFromText(texts)
    local out = {}
    if type(texts) ~= "table" or #texts % 2 ~= 0 then
        return out
    end
    for i = 1, #texts do
        local n = tonumber(texts[i])
        if not n then
            return {}
        end
        out[i] = n
    end
    return out
end

---What a list of strings costs in Lua memory, roughly: 24 bytes a string, 16 a slot.
---@param list string[]
---@return integer bytes
function StoreUtils.BytesOf(list)
    local bytes = 0
    for i = 1, #list do
        bytes = bytes + #list[i] + 40
    end
    return bytes
end

GSL.StoreUtils = StoreUtils
