-- GuildSalesLedgerStoreUtils.lua: the ledger's text forms (pure).
--
-- An item is "id:subtype:level:instance;quality;name". The four numbers come from an item link
-- and are what tells two things of one name apart: the id (which carries a set piece's trait),
-- the subtype and level (quality and level of gear), the instance field (a crafted potion's
-- effects). Enchantment, style, charges and who crafted it are left out, so one sword sold
-- twice is one item. A link the game accepts is built back from those four numbers.
-- A master writ's key has six numbers more after them, "id:subtype:level:instance:f7:...:f12":
-- the fields of its link that say what it asks for (WRIT_PATTERN below).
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
local EachPacked     -- below, with the packed form
local EachPackedSale -- below, with the packed form
local MAX_NAME_LENGTH = 120
local LINK_ZEROES = string.rep("0:", 17) -- fields 4 to 20 of an item link
-- A master writ's requirements are fields 7 to 12 of its link (what to make: the item, material,
-- quality, set, trait and style, or a potion's solvent and traits); the game's tooltip writes
-- them from the link alone (GenerateMasterWritBaseText, itemtooltips.lua:1094-1110). Every other
-- item has 0 there. So two writs that ask for different things are two items, and the link built
-- back from the key carries what the writ asks for (the user, 2026-12-06: "some items will have
-- tons of different variations, which need to be tracked separately, like potions and master
-- writs"; "the tooltip is not rendering any of that"). Through 0.32.0 the key left them out:
-- every writ of one id, quality and reward was one item, its tooltip with no requirement.
local WRIT_PATTERN = "^:[^:]*:[^:]*:[^:]*:([^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*):"
local NO_WRIT = "0:0:0:0:0:0"
local WRIT_TAIL_ZEROES = string.rep("0:", 8) -- fields 13 to 20
-- A set piece is one item whatever its trait, quality and level (ItemActions): its key carries
-- this subtype and level, a champion 160 epic's, so the link built from it shows a real item.
local PIECE_FIELDS = ":364:50:0"

-- What an item's key is. 2: a set piece's key is its piece's (1: every trait, quality and level
-- of it had a key of its own). A ledger kept under another number is read again (StoreActions).
StoreUtils.KEYS = 2

-- What the key leaves out of the link (its enchantment, fields 4 to 6; its style and the rest), and what keeping it
-- would cost, counted over three scans on the owner's console by 0.49.0 (console.log L23240, L23301, L23330; James,
-- 2026-12-07: "we potentially are not tracking enchantments on items ... Maybe it makes sense to store those." and
-- "I'm just worried if it would consume a lot more memory by doing that."): of 1,677 listings 1,189 items by this key,
-- 1,190 with the enchantment, 1,193 by the whole link but its charge; of 900: 702, 702, 717; of 3,010: 2,036, 2,038,
-- 2,065. The enchantment adds a thousandth to the items a scan keeps and the whole link under 2 in 100. (The count is
-- gone from the scan; the saved form is as it was.)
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
    local instance, writ = "0", NO_WRIT
    local _, colons = string.gsub(rest, ":", "")
    if colons == 18 then
        instance = string.match(rest, ":(%-?%d+)$") or "0"
        writ = string.match(rest, WRIT_PATTERN) or NO_WRIT
    end
    if writ ~= NO_WRIT then
        return id .. ":" .. subtype .. ":" .. level .. ":" .. instance .. ":" .. writ, tonumber(id)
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
    local id, subtype, level, instance, writ = string.match(key, "^(%d+):(%-?%d+):(%-?%d+):(%-?%d+)(.*)$")
    if not id then
        return nil
    end
    if writ == "" then
        return "|H1:item:" .. id .. ":" .. subtype .. ":" .. level .. ":" .. LINK_ZEROES .. instance .. "|h|h"
    end
    -- A master writ's: its requirements back in fields 7 to 12, for the game's tooltip to say.
    writ = string.match(writ, "^:(%-?%d+:%-?%d+:%-?%d+:%-?%d+:%-?%d+:%-?%d+)$")
    if not writ then
        return nil
    end
    return "|H1:item:" .. id .. ":" .. subtype .. ":" .. level .. ":0:0:0:" .. writ .. ":" .. WRIT_TAIL_ZEROES .. instance .. "|h|h"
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

-- CLEANUP PASS (cleanup-pass material: to be removed before the add-on is published, with the
-- daily pass's drop of old writs in DailyActions). The user, 2026-12-07 about 00:55: "Im realizing
-- we might be able to just drop listings and sales data for writs that didnt have the full
-- information right, and keep the rest of the data?" A master writ saved before 0.34.0 has the
-- four numbers of its key alone: what it asked for was never saved, so its records can never be
-- told apart again and no new writ (ten numbers, KeyOfLink) ever matches them.

---@param text string an entry of an item list ("key;quality;name") or a key
---@return boolean the key has four numbers alone (none of a writ's six after them); read off its bytes, no string made
function StoreUtils.HasFourNumbers(text)
    local colons = 0
    for position = 1, #text do
        local b = byte(text, position)
        if b == 59 then         -- ";": the key ends
            break
        end
        if b == 58 then         -- ":"
            colons = colons + 1
        end
    end
    return colons == 3
end

---Whether a four-number key may be an old writ's, read off its bytes: its fourth number (the link's
---field 21, where a master writ carries its reward, and a crafted potion its effects) is not 0. A
---key whose fourth number is 0 is never asked of the game (gear, glyphs, materials, furnishings: at
---the owner's scale thousands of ids, each a first question that costs pool no collection returns).
---Not confirmed against the game's source: that every master writ's field 21 is above 0. Where one
---were not, that writ would be left as it is, never another item dropped.
---@param text string an entry of an item list, or a key
---@return boolean
function StoreUtils.MayBeOldWrit(text)
    local colons, from = 0, nil
    for position = 1, #text do
        local b = byte(text, position)
        if b == 59 then
            break
        end
        if b == 58 then
            colons = colons + 1
            if colons == 3 then
                from = position + 1
            elseif colons > 3 then
                return false
            end
        end
    end
    if colons ~= 3 or not from then
        return false
    end
    local b, after = byte(text, from), byte(text, from + 1)
    return not (b == 48 and (after == nil or after == 59))
end

---The rule: an entry of an item list is an OLD WRIT where its key has four numbers and the game
---says the item is a master writ (its type, which the game answers from the item id). A writ
---whose key has ten numbers is never one, nor is an item of any other type.
---@param text string an entry of an item list, or a key
---@param itemType integer|nil what the game says the item is (nil: it said nothing)
---@param writType integer|nil the client's ITEMTYPE_MASTER_WRIT
---@return boolean
function StoreUtils.IsOldWrit(text, itemType, writType)
    return writType ~= nil and itemType == writType and type(text) == "string" and StoreUtils.HasFourNumbers(text)
end

---CLEANUP PASS: a block of fixed-size records without those whose item (their first three of the
---90 digits: a place of the one item list, or a position of the sales' own) `items` names; the
---runs that stay joined, in their order, the block itself where none goes.
---@param block string
---@param size integer bytes a record
---@param items table<integer, any>
---@param countAt integer|nil where a dropped record's count lies (a line's sales: 3), to be added up
---@param countWidth integer|nil its digits
---@return string kept
---@return integer dropped records
---@return integer counted the dropped records' counts added up (0 where countAt is nil)
function StoreUtils.WithoutItems(block, size, items, countAt, countWidth)
    local R = StoreUtils.ReadDigits
    local parts, runFrom, dropped, counted = nil, 1, 0, 0
    for p = 1, #block - size + 1, size do
        if items[R(block, p, 3)] ~= nil then
            parts = parts or {}
            if runFrom and runFrom < p then
                parts[#parts + 1] = string.sub(block, runFrom, p - 1)
            end
            runFrom = nil
            dropped = dropped + 1
            if countAt then
                counted = counted + R(block, p + countAt, countWidth)
            end
        elseif not runFrom then
            runFrom = p
        end
    end
    if dropped == 0 then
        return block, 0, 0
    end
    if runFrom then
        parts[#parts + 1] = string.sub(block, runFrom)
    end
    return table.concat(parts), dropped, counted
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
---A scan's listings in the packed form are read by the same call, given the scan's t0 (the
---record's mark of the form: only a scan in the packed form has one), and hand the callback the
---same values: the item's place, the stack, the price, the end in seconds and the seller's place.
---@param block string sales (or a scan's listings, which have a sale's form) one after another
---@param each fun(item: integer, quantity: integer, price: integer, time: integer, flag: integer) time in seconds since 1970; flag 0 where the sale has none
---@param t0 integer|nil the scan's t0 where the block holds packed listings; nil: today's text form
function StoreUtils.EachSale(block, each, t0)
    if t0 then
        return EachPacked(block, each, t0)
    end
    -- A block of the guilds' sales in the packed form (StoreUtils.EncodePackedSale) is known by
    -- its own last byte: today's text ends every sale with ";", a packed sale with its flag's
    -- digit, "#" or "$". So a guild's record may hold blocks of both forms (today's, saved before 0.34.0, never converted).
    if StoreUtils.IsPackedSales(block) then
        return EachPackedSale(block, each)
    end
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

-- ---------------------------------------------------------------- the packed form
-- The storage rework (the user, 2026-12-06 15:20: "I think our main priority is going to be the
-- memory usage, which means some sort of optimizations with the database and compressing old
-- data"): a record of fixed width, read by position, with no number spelled out and no
-- separator. A digit is one of 90 printable characters, the bytes 35 to 126 without the
-- backslash (92) and the bar (124), the two the game's text treats as marks. A scan's listing is
--   item place (3 digits) stack (2) price of the stack (5) end in minutes after the scan's t0 (3) seller's place (2)
-- 15 bytes, 120 to a block of 1,800 (BLOCK_LIMIT). The item place is in the one item list
-- (StoreActions, world.dict), the seller's in the scan's sellers (packed text, ScanUtils).
-- A record that has this form carries v = 2, and a scan in it its t0: readers go by that mark.
StoreUtils.DIGITS = 90
StoreUtils.LISTING_SIZE = 15
local B1, B2, B3, B4 = 90, 8100, 729000, 65610000
-- A value past its field's limit is kept at the limit (or the record refused) and said: never wrapped.
StoreUtils.LIMITS = { place = B3 - 1, stack = B2 - 1, price = B4 * 90 - 1, minutes = B3 - 1, seller = B2 - 1 }
local LIMITS = StoreUtils.LIMITS
local ENCODE, DECODE = {}, {}   -- value -> byte; byte -> value (every byte has one: a stray byte reads as 0, never as an error)
do
    local value = 0
    for code = 35, 126 do
        if code ~= 92 and code ~= 124 then
            ENCODE[value], DECODE[code] = code, value
            value = value + 1
        end
    end
    for code = 0, 255 do
        DECODE[code] = DECODE[code] or 0
    end
end
local char, floor = string.char, math.floor
-- (The gone listings' records and lines, GoneUtils, are written and read with the same digits.)
StoreUtils.ENCODE, StoreUtils.DECODE = ENCODE, DECODE

---@param value integer 0 to 90^width - 1
---@param width integer digits
---@return string
function StoreUtils.Digits(value, width)
    local codes = {}
    for place = width, 1, -1 do
        codes[place] = ENCODE[value % B1]
        value = floor(value / B1)
    end
    return char(unpack(codes))
end

---A test of a block of fixed-width packed records whose first 3 digits are a place of the one item list (a scan's
---listings, 15 bytes; a record of listings gone, 18; a folded line, 15): true where it holds a record of one of
---`places`. Each place is found by its two low digits with string.find (C), its high digit and its alignment checked where
---found (the high digit, 0 to 3, is a byte most records hold somewhere, so a search for all three stopped at nearly every
---byte). A block's answer is kept by the block itself, a text, for the test's life: a block written anew is a new text.
---(The maintained Market store's round reads only what its groups touch: console-0540.md F1.)
---@param places integer[]
---@param n integer
---@param width integer
---@return fun(block: string): boolean
function StoreUtils.PlacesTest(places, n, width)
    local lows, highs = {}, {}
    for i = 1, n do
        local code = StoreUtils.Digits(places[i], 3)
        lows[i], highs[i] = string.sub(code, 2, 3), byte(code, 1)
    end
    local known, find = {}, string.find
    return function(block)
        local v = known[block]
        if v ~= nil then
            return v
        end
        v = false
        for i = 1, n do
            local low, high, at = lows[i], highs[i], 2
            while true do
                local p = find(block, low, at, true)
                if not p then
                    break
                end
                if (p - 2) % width == 0 and byte(block, p - 1) == high then
                    v = true
                    break
                end
                at = p + 1
            end
            if v then
                break
            end
        end
        known[block] = v
        return v
    end
end

---@param text string
---@param at integer the first digit's byte
---@param width integer
---@return integer
function StoreUtils.ReadDigits(text, at, width)
    local value = 0
    for position = at, at + width - 1 do
        value = value * B1 + DECODE[byte(text, position) or 35]
    end
    return value
end

---A scan's listing in the packed form.
---@param place integer the item's place in the one item list
---@param stack integer
---@param price integer gold for the whole stack
---@param expiry integer when it runs out, seconds since 1970
---@param seller integer the seller's place among the scan's sellers; 0: none
---@param t0 integer the scan's start, a whole minute (seconds since 1970)
---@return string|nil record 15 bytes; nil where the item's place is past the limit (refused)
---@return integer ending the end as it reads back: to the minute after t0
---@return string|nil said the field that was past its limit: "place", "stack", "price", "end" or "seller"
function StoreUtils.EncodeListing(place, stack, price, expiry, seller, t0)
    local said = nil
    if place < 0 or place > LIMITS.place then
        return nil, expiry, "place"
    end
    if stack > LIMITS.stack then
        stack, said = LIMITS.stack, "stack"
    elseif stack < 0 then
        stack, said = 0, "stack"
    end
    if price > LIMITS.price then
        price, said = LIMITS.price, "price"
    elseif price < 0 then
        price, said = 0, "price"
    end
    local minutes = floor((expiry - t0) / 60 + 0.5)
    if minutes > LIMITS.minutes then
        minutes, said = LIMITS.minutes, "end"
    elseif minutes < 0 then
        minutes, said = 0, "end"
    end
    if seller > LIMITS.seller or seller < 0 then
        seller, said = 0, "seller"
    end
    local E = ENCODE
    return char(E[floor(place / B2)], E[floor(place / B1) % B1], E[place % B1],
        E[floor(stack / B1)], E[stack % B1],
        E[floor(price / B4)], E[floor(price / B3) % B1], E[floor(price / B2) % B1], E[floor(price / B1) % B1], E[price % B1],
        E[floor(minutes / B2)], E[floor(minutes / B1) % B1], E[minutes % B1],
        E[floor(seller / B1)], E[seller % B1]), t0 + minutes * 60, said
end

---@param block string records of a fixed width one after another
---@param size integer the width
---@return integer records
function StoreUtils.CountRecords(block, size)
    return floor(#block / size)
end

---Call `each(item, stack, price, end, seller)` for every packed listing of a block (EachSale's
---callback: the end where a sale has its time, the seller where it has its flag).
---@param block string
---@param each function
---@param t0 integer the scan's start
---The same over the listings that begin at bytes `from` to `to` of a block (a reading that looks at its deadline
---inside a block: StoreUtils.PackedRange's caller, FinderActions' Read).
function StoreUtils.EachPackedRange(block, each, t0, from, to)
    local D = DECODE
    for p = from, to, 15 do
        local a, b, c, d, e, f, g, h, i, j, k, l, m, n, o = byte(block, p, p + 14)
        each(D[a] * B2 + D[b] * B1 + D[c], D[d] * B1 + D[e], (((D[f] * B1 + D[g]) * B1 + D[h]) * B1 + D[i]) * B1 + D[j],
            t0 + (D[k] * B2 + D[l] * B1 + D[m]) * 60, D[n] * B1 + D[o])
    end
end

EachPacked = function(block, each, t0)
    local D = DECODE
    for p = 1, #block - 14, 15 do
        local a, b, c, d, e, f, g, h, i, j, k, l, m, n, o = byte(block, p, p + 14)
        each(D[a] * B2 + D[b] * B1 + D[c], D[d] * B1 + D[e], (((D[f] * B1 + D[g]) * B1 + D[h]) * B1 + D[i]) * B1 + D[j],
            t0 + (D[k] * B2 + D[l] * B1 + D[m]) * 60, D[n] * B1 + D[o])
    end
end

-- ---------------------------------------------------------------- the guilds' sales, packed
-- The storage rework, step 4 (the user, 2026-12-06 15:44: "I'm thinking that viewing sales older
-- than even 3 days or more than 100 sales is redundant ... we can drop the rest and archive
-- them"). A sale of the guilds' history in the packed form is
--   item (3 digits: its position in the sales' own item list, world.items) quantity (2)
--   price of the stack (5) minutes since EPOCH (4) flag (1: 0, or 1 where the player sold it)
-- 15 bytes, 120 to a block. Its last byte is the flag's digit, "#" or "$", never the ";" that
-- ends a sale of today's text: a block says by itself which form it is in (EachSale).
-- Older sales are folded into lines (StoreActions' fold): a line is an item's sales of one guild
-- over a day or a week,
--   item (3) sales (2) units (3) gold (6)
-- 14 bytes, 128 to a block, the lines of a span in the order of their items.
StoreUtils.SALE_SIZE = 15
StoreUtils.SALES_PER_BLOCK = 120
StoreUtils.LINE_SIZE = 14
StoreUtils.LINES_PER_BLOCK = 128
local B5, B6 = B4 * 90, B4 * 8100
StoreUtils.SALE_LIMITS = { item = B3 - 1, quantity = B2 - 1, price = B5 - 1, minutes = B4 - 1 }
StoreUtils.LINE_LIMITS = { item = B3 - 1, sales = B2 - 1, units = B3 - 1, gold = B6 - 1 }
local SALE_LIMITS, LINE_LIMITS = StoreUtils.SALE_LIMITS, StoreUtils.LINE_LIMITS

---@param block string
---@return boolean the block holds the guilds' sales in the packed form
function StoreUtils.IsPackedSales(block)
    local last = byte(block, #block)
    return last ~= nil and last ~= 59 and #block % 15 == 0
end

---A sale of the guilds' history in the packed form. A field past its limit is kept at the limit
---and said; an item past the list's limit refuses the sale. Never wrapped.
---@param item integer position in the sales' item list
---@param quantity integer
---@param price integer gold for the whole stack
---@param time integer seconds since 1970: kept to the minute it lies in
---@param flag integer|nil 1 where the player sold it
---@return string|nil record 15 bytes; nil where refused
---@return string|nil said the field past its limit: "item" (refused), "quantity", "price", "time"
function StoreUtils.EncodePackedSale(item, quantity, price, time, flag)
    local said = nil
    if item < 1 or item > SALE_LIMITS.item then
        return nil, "item"
    end
    if quantity > SALE_LIMITS.quantity then
        quantity, said = SALE_LIMITS.quantity, "quantity"
    elseif quantity < 0 then
        quantity, said = 0, "quantity"
    end
    if price > SALE_LIMITS.price then
        price, said = SALE_LIMITS.price, "price"
    elseif price < 0 then
        price, said = 0, "price"
    end
    local minutes = floor((time - StoreUtils.EPOCH) / 60)
    if minutes > SALE_LIMITS.minutes then
        minutes, said = SALE_LIMITS.minutes, "time"
    elseif minutes < 0 then
        minutes, said = 0, "time"
    end
    local E = ENCODE
    return char(E[floor(item / B2)], E[floor(item / B1) % B1], E[item % B1],
        E[floor(quantity / B1)], E[quantity % B1],
        E[floor(price / B4)], E[floor(price / B3) % B1], E[floor(price / B2) % B1], E[floor(price / B1) % B1], E[price % B1],
        E[floor(minutes / B3)], E[floor(minutes / B2) % B1], E[floor(minutes / B1) % B1], E[minutes % B1],
        E[(flag and flag > 0) and 1 or 0]), said
end

---The time a packed sale reads back as: the start of the minute it lies in.
---@param time integer
---@return integer
function StoreUtils.SaleMinute(time)
    return time - (time - StoreUtils.EPOCH) % 60
end

---Call `each(item, quantity, price, time, flag)` for every packed sale of a block (EachSale's callback).
EachPackedSale = function(block, each)
    local D, EPOCH = DECODE, StoreUtils.EPOCH
    for p = 1, #block - 14, 15 do
        local a, b, c, d, e, f, g, h, i, j, k, l, m, n, o = byte(block, p, p + 14)
        each(D[a] * B2 + D[b] * B1 + D[c], D[d] * B1 + D[e], (((D[f] * B1 + D[g]) * B1 + D[h]) * B1 + D[i]) * B1 + D[j],
            EPOCH + (((D[k] * B1 + D[l]) * B1 + D[m]) * B1 + D[n]) * 60, D[o])
    end
end

---A line: an item's sales of one guild over a span. A field past its limit is kept at the limit
---and said (StoreUtils.Lines opens a second line for the rest).
---@param item integer
---@param sales integer
---@param units integer
---@param gold integer
---@return string|nil line 14 bytes; nil where the item is past the limit
---@return string|nil said "item" (refused), "sales", "units", "gold"
function StoreUtils.EncodeLine(item, sales, units, gold)
    local said = nil
    if item < 1 or item > LINE_LIMITS.item then
        return nil, "item"
    end
    if sales > LINE_LIMITS.sales then
        sales, said = LINE_LIMITS.sales, "sales"
    end
    if units > LINE_LIMITS.units then
        units, said = LINE_LIMITS.units, "units"
    end
    if gold > LINE_LIMITS.gold then
        gold, said = LINE_LIMITS.gold, "gold"
    end
    local E = ENCODE
    return char(E[floor(item / B2)], E[floor(item / B1) % B1], E[item % B1],
        E[floor(sales / B1)], E[sales % B1],
        E[floor(units / B2)], E[floor(units / B1) % B1], E[units % B1],
        E[floor(gold / B5)], E[floor(gold / B4) % B1], E[floor(gold / B3) % B1], E[floor(gold / B2) % B1], E[floor(gold / B1) % B1], E[gold % B1]), said
end

---How many lines an item's sales over a span take: one, and one more for each time a field of
---one line is full (a line is never wrapped). Every part but the last is full in its fullest field.
---@param sales integer
---@param units integer
---@param gold integer
---@return integer parts
function StoreUtils.LineParts(sales, units, gold)
    return math.max(1, math.ceil(sales / LINE_LIMITS.sales), math.ceil(units / LINE_LIMITS.units), math.ceil(gold / LINE_LIMITS.gold))
end

---An item's sales over a span as lines: one where they fit, more where a field would pass its
---limit, each a share of the sales, units and gold (in whole numbers, the remainder in the last).
---@return string lines one after another
function StoreUtils.Lines(item, sales, units, gold)
    local parts = StoreUtils.LineParts(sales, units, gold)
    if parts == 1 then
        return (StoreUtils.EncodeLine(item, sales, units, gold)) or ""
    end
    local out = {}
    local s, u, g = floor(sales / parts), floor(units / parts), floor(gold / parts)
    for index = 1, parts do
        if index == parts then
            s, u, g = sales - s * (parts - 1), units - u * (parts - 1), gold - g * (parts - 1)
        end
        out[index] = (StoreUtils.EncodeLine(item, s, u, g)) or ""
    end
    return table.concat(out)
end

---Call `each(item, sales, units, gold)` for every line of a block.
---@param block string
---@param each fun(item: integer, sales: integer, units: integer, gold: integer)
function StoreUtils.EachLine(block, each)
    local D = DECODE
    for p = 1, #block - 13, 14 do
        local a, b, c, d, e, f, g, h, i, j, k, l, m, n = byte(block, p, p + 13)
        each(D[a] * B2 + D[b] * B1 + D[c], D[d] * B1 + D[e], (D[f] * B1 + D[g]) * B1 + D[h],
            ((((D[i] * B1 + D[j]) * B1 + D[k]) * B1 + D[l]) * B1 + D[m]) * B1 + D[n])
    end
end

---Merge two runs of lines, each in the order of its items, into one in that order: an item in
---both becomes one line of their sums (more where a field would pass its limit). Read by
---position: no table a line. The runs' blocks may be any length of whole lines.
---@param a string[] blocks
---@param b string[] blocks
---@return string[] blocks of LINES_PER_BLOCK lines
function StoreUtils.MergeLines(a, b)
    local R = StoreUtils.ReadDigits
    -- Runs of lines are copied into the blocks as they are written (StoreUtils.NewBlockWriter), a
    -- block joined from its own runs: one copy of a span's lines where a line a string, the span
    -- joined whole and cut again made three (the daily pass's slices: coder-daily).
    local writer = StoreUtils.NewBlockWriter(StoreUtils.LINE_SIZE * StoreUtils.LINES_PER_BLOCK)
    local runBlock, runFrom, runTo = nil, 0, 0
    local ai, ap, bi, bp = 1, 1, 1, 1
    while true do
        while a[ai] and ap > #a[ai] - 13 do
            ai, ap = ai + 1, 1
        end
        while b[bi] and bp > #b[bi] - 13 do
            bi, bp = bi + 1, 1
        end
        local blockA, blockB = a[ai], b[bi]
        local ia = blockA and R(blockA, ap, 3)
        local ib = blockB and R(blockB, bp, 3)
        if not ia and not ib then
            break
        end
        if ia ~= ib then
            local block, at = blockA, ap
            if not ia or (ib and ib < ia) then
                block, at = blockB, bp
                bp = bp + 14
            else
                ap = ap + 14
            end
            if runBlock == block and runTo == at - 1 then
                runTo = at + 13
            else
                if runBlock then
                    writer.Put(runBlock, runFrom, runTo)
                end
                runBlock, runFrom, runTo = block, at, at + 13
            end
        else
            if runBlock then
                writer.Put(runBlock, runFrom, runTo)
                runBlock = nil
            end
            -- (An item already split over two lines, a field full, has its parts merged one by one.)
            writer.Put(StoreUtils.Lines(ia, R(blockA, ap + 3, 2) + R(blockB, bp + 3, 2), R(blockA, ap + 5, 3) + R(blockB, bp + 5, 3),
                R(blockA, ap + 8, 6) + R(blockB, bp + 8, 6)))
            ap, bp = ap + 14, bp + 14
        end
    end
    if runBlock then
        writer.Put(runBlock, runFrom, runTo)
    end
    return writer.Blocks()
end

---Blocks of `limit` bytes written from runs of text, each block joined from its own runs (no
---string of the whole made first): Put(text, from, to) adds text's bytes from..to (all of it where
---they are nil); Blocks() ends the last block and gives the list. A run that fills a block whole
---is that very string (strings are kept once: nothing is copied).
---@param limit integer bytes a block, a whole number of lines
---@return table writer { Put: fun(text: string, from: integer|nil, to: integer|nil), Blocks: fun(): string[] }
function StoreUtils.NewBlockWriter(limit)
    local blocks, parts, size = {}, {}, 0
    local writer = {}
    local function Close()
        blocks[#blocks + 1] = table.concat(parts)
        for index = #parts, 1, -1 do
            parts[index] = nil
        end
        size = 0
    end
    function writer.Put(text, from, to)
        from, to = from or 1, to or #text
        while from <= to do
            local take = math.min(to - from + 1, limit - size)
            parts[#parts + 1] = (from == 1 and take == #text) and text or string.sub(text, from, from + take - 1)
            size, from = size + take, from + take
            if size >= limit then
                Close()
            end
        end
    end
    function writer.Blocks()
        if size > 0 then
            Close()
        end
        return blocks
    end
    return writer
end

-- How long a sale stays single, and its lines kept (the user, 2026-12-06 15:44: "if it's older
-- than 3 days or there are already 100 listings, we can drop the rest and archive them"; 15:20:
-- "90d, 30d, 2w, week, and 3 days make sense for tallies"). The gone listings fold by the same.
StoreUtils.SINGLE_DAYS = 3
StoreUtils.CAP = 100
StoreUtils.DAY_LINE_DAYS = 14
StoreUtils.KEEP_DAYS = 90
StoreUtils.DAY = 86400
StoreUtils.WEEK = 7 * 86400

---@param span string "days" or "weeks"
---@param number integer days (weeks) since EPOCH
---@return integer from
---@return integer to the span is [from, to)
function StoreUtils.SpanOf(span, number)
    local length = span == "days" and StoreUtils.DAY or StoreUtils.WEEK
    return StoreUtils.EPOCH + number * length, StoreUtils.EPOCH + (number + 1) * length
end

---@param span string "days" or "weeks"
---@param time integer
---@return integer the day (week) it lies in, since EPOCH
function StoreUtils.SpanNumber(span, time)
    return floor((time - StoreUtils.EPOCH) / (span == "days" and StoreUtils.DAY or StoreUtils.WEEK))
end

---The share of [from, to) that lies at or after `since` (and before `upTo`, where given).
---@return number 0 to 1
function StoreUtils.Share(from, to, since, upTo)
    local a = math.max(from, since)
    local b = upTo and math.min(to, upTo) or to
    if b <= a or to <= from then
        return 0
    end
    return (b - a) / (to - from)
end

---Packed sales one after another (a run, one string) into blocks of SALES_PER_BLOCK, each with
---its newest and oldest sale read off its records: no string a record.
---@param blocks string[]
---@param bn integer[]
---@param bo integer[]
---@param all string
function StoreUtils.PackSalesRun(blocks, bn, bo, all)
    local size = StoreUtils.SALE_SIZE * StoreUtils.SALES_PER_BLOCK
    for p = 1, #all, size do
        local block = string.sub(all, p, p + size - 1)
        local newest, oldest = nil, nil
        for q = 11, #block, 15 do
            local at = StoreUtils.EPOCH + StoreUtils.ReadDigits(block, q, 4) * 60
            newest, oldest = math.max(newest or at, at), math.min(oldest or at, at)
        end
        blocks[#blocks + 1], bn[#bn + 1], bo[#bo + 1] = block, newest, oldest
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
            -- (A master writ's key has six fields more after the fourth: they are not the quality.)
            field = (code == 59) and 5 or (field < 4 and field + 1 or 4)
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

---@param key string an item's key
---@param text string an entry of an item list
---@return boolean the entry is an item of that key, read off its bytes: no string made (a master
---writ's id holds an item a distinct writ, hundreds under one id, and a lookup walks them all)
function StoreUtils.IsKeyOf(key, text)
    local length = #key
    return byte(text, length + 1) == 59 and string.find(text, key, 1, true) == 1
end

---@param block string
---@return integer sales
function StoreUtils.CountSales(block)
    if StoreUtils.IsPackedSales(block) then
        return floor(#block / 15)
    end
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
---@param block string sales in either form, or (`lines`) a span's lines
---@param remap table<integer, integer> old position -> new position
---@param lines boolean|nil the block holds lines (StoreUtils.EachLine)
---@return string
function StoreUtils.RemapBlock(block, remap, lines)
    if lines or StoreUtils.IsPackedSales(block) then
        -- The item's three digits begin every record (a sale 15 bytes, a line 14): rewritten in
        -- place. A renumbering keeps the items' order, so a span's lines stay in it.
        local size = lines and 14 or 15
        local parts = {}
        for p = 1, #block - size + 1, size do
            local item = remap[StoreUtils.ReadDigits(block, p, 3)] or 0
            parts[#parts + 1] = StoreUtils.Digits(item, 3) .. string.sub(block, p + 3, p + size - 1)
        end
        return table.concat(parts)
    end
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

---What a list of strings costs in Lua memory: a Lua 5.1 string is 25 bytes and its length, and
---its slot in the list 16 (through 0.32.0 a flat 40 a string).
---@param list string[]
---@return integer bytes
function StoreUtils.BytesOf(list)
    local bytes = 0
    for i = 1, #list do
        local text = list[i]
        bytes = bytes + (type(text) == "string" and #text + 25 or 0) + 16
    end
    return bytes
end

-- ---------------------------------------------------------------- older forms: one rule
-- A record saved in a form written before 0.34.0 (an "older form"): a trader's scan with an item list and a seller list
-- of its own (no `v = 2`), or a scan of that form carried as the base of a packed one; a trader's gone listings without
-- the mark `v = 2`, or the earlier ones a marked record carries beside it (`old`); a block of the guilds' sales as text.
-- Nothing writes these forms for new data, and no code converts them any more (James, 2026-12-08 about 00:05: "Okay,
-- yeah, feel free to remove conversion code."); his console converted all of them at 0.34.0 (console.log L11740) and
-- has counted none since (L25357, 0.51.0: "older forms: 0 scan(s) ... 0 guild(s) of sales in 0 block(s)").
-- The rule, for every kind (James, about 02:50: "might be worth a cleanup pass at the end for dead migration code and
-- stuff"): such a record is never deleted and never pushes a current record out. Every prune by age (ScanUtils.Outdated,
-- Gone.Prune, Store.Prune), every fit for room and every count of room (ScanUtils.Overflow, GoneUtils.Overflow) asks
-- it here and passes it over; a packed scan that carries one as its base is passed over whole, since it cannot be
-- dropped without it. It is counted at the arrival (Daily.OlderForms, through the same questions) and said in one log
-- line a load only when there is any (StoreUtils.OlderLine). The readers read it in its own form, as before; the daily
-- pass's sheds, folds and old-writ drop act on the current form alone, each asking the form of the record, part or
-- block in hand (`v == 2`, ScanUtils.IsPacked, StoreUtils.IsPackedSales), so they pass an older one over unchanged.
-- Two writers replace one as they replace any record: a rescan of the trader puts its new scan in the old one's place,
-- and Forget, pressed twice, drops everything.

---@param record any a trader's scan as the saved variables hold it
---@return boolean it is a scan of an older form, or carries one as its base
function StoreUtils.OlderScan(record)
    local ScanUtils = GSL.ScanUtils
    if not ScanUtils.Valid(record) then
        return false
    end
    return record.v ~= 2 or (ScanUtils.Valid(record.base) and record.base.v ~= 2)
end

---@param record table a trader's gone listings (GoneUtils.Valid)
---@return boolean its own records are of an older form (no `v = 2`); the earlier ones a marked record carries (`old`) are older whatever it is
function StoreUtils.OlderGone(record)
    return record.v ~= 2
end

---@param block string a block of a guild's sales
---@return boolean it holds them as text
function StoreUtils.OlderSales(block)
    return not StoreUtils.IsPackedSales(block)
end

---@param n table Daily.OlderForms' count: { scans, bases, gone, goneOld, guilds, blocks }
---@return string|nil the line that says it; nil where there is none of any kind
function StoreUtils.OlderLine(n)
    if n.scans + n.bases + n.gone + n.goneOld + n.guilds + n.blocks == 0 then
        return nil
    end
    return string.format("older forms: %d scan(s) and %d scan(s) carried by a newer one, %d trader(s) of gone listings and %d with earlier ones beside, %d guild(s) of sales in %d block(s), kept in a form saved before 0.34.0: left in their form, read as before, never converted or dropped",
        n.scans, n.bases, n.gone, n.goneOld, n.guilds, n.blocks)
end

GSL.StoreUtils = StoreUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("StoreUtils")
end
