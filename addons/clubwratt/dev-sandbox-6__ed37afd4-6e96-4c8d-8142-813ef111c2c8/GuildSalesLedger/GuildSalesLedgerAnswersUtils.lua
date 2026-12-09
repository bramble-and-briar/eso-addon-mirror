-- GuildSalesLedgerAnswersUtils.lua: the text forms of the game's answers about items (pure).
--
-- The lean-memory plan's first part (the user, 2026-12-06: "the focus for development right now is
-- just on minimizing memory. We're kind of optimizing it while trying to stay lean and modular so
-- that we don't corrupt our own data and so that people can use it without worrying too much about
-- their memory"). A first question to the game about an item by its link costs add-on memory that
-- no collection gives back, and the first Market of every UI load asked the same few thousand
-- questions as the UI load before it. Their answers are kept in the saved variables instead, so an
-- item is asked about once.
--
-- A record is one item id's answers, 8 of StoreUtils' 90 digits:
--   item id (3)   category (1: 0 unknown, else CATEGORIES' place)   flags (1)   the piece's id (3)
-- The flags are three answers, each unknown (0), no (1) or yes (2): piece + 3 * own quality +
-- 9 * companion. The piece's id is the set collection's name for a set piece (ItemActions), 0
-- where the item is none or was not asked.
--
-- By item id, not by a place of the one item list (the plan's first form): every reader that asks
-- the game holds a link or an id and never a place, so by place each would need the list's lookup
-- from a text to its place held from the first tooltip of a UI load, and a guard against a place
-- given to another item. A record that names its own item needs neither, and nothing of the
-- item list, the daily pass or the scans is touched for it.
--
-- The records lie in 256 buckets, an id's bucket its remainder by 256: a bucket is one saved
-- string of 1,800 bytes at most (225 items; the console corrupts its save at a string of 2,000),
-- found without a lookup held, and read by walking its records' first three bytes.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils

local AnswersUtils = {}

AnswersUtils.VERSION = 1
AnswersUtils.SIZE = 8
AnswersUtils.BUCKETS = 256
AnswersUtils.LIMIT = 1800       -- a bucket's bytes at most: 225 items
AnswersUtils.CAP = 40000        -- items at most in all (0.32 MB): past it the store is begun anew
AnswersUtils.RANKS_CAP = 300    -- level codes at most (a few dozen are met)
AnswersUtils.MAX_ID = 729000 - 1

-- What the Market files an item under, in the order their digits were given: a new one is added at
-- the end, never in between (a saved digit keeps its meaning).
local CATEGORIES = { "furnishing", "recipe", "motif", "gear", "setgear", "companion", "material", "consumable", "other" }
local CATEGORY_CODE = {}
for code, name in ipairs(CATEGORIES) do
    CATEGORY_CODE[name] = code
end

local ENCODE, DECODE = StoreUtils.ENCODE, StoreUtils.DECODE
local byte, char, floor = string.byte, string.char, math.floor
local SIZE = AnswersUtils.SIZE

---@param name any a category's name (FinderUtils.CATEGORIES, never "all")
---@return integer|nil code its digit; nil where the list does not hold it
function AnswersUtils.CategoryCode(name)
    return CATEGORY_CODE[name]
end

---@param code integer
---@return string|nil name nil for 0 (unknown) and for a digit no category has
function AnswersUtils.CategoryName(code)
    return CATEGORIES[code]
end

---@param itemId integer
---@return integer bucket 1 to 256
function AnswersUtils.BucketOf(itemId)
    return itemId % AnswersUtils.BUCKETS + 1
end

local function Whole(value, most)
    return type(value) == "number" and value >= 0 and value <= most and value == floor(value)
end

---One item's record.
---@param itemId integer
---@param category integer 0 unknown, else a category's digit
---@param piece integer 0 unknown, 1 no, 2 yes
---@param own integer the same, of "goes for its own quality"
---@param companion integer the same, of "a companion's gear"
---@param pieceId integer the piece's id; 0 where none
---@return string|nil text nil where a value is past its field: refused, never wrapped
function AnswersUtils.Encode(itemId, category, piece, own, companion, pieceId)
    if not (Whole(itemId, AnswersUtils.MAX_ID) and Whole(category, #CATEGORIES) and Whole(piece, 2) and Whole(own, 2) and Whole(companion, 2) and Whole(pieceId, AnswersUtils.MAX_ID)) then
        return nil
    end
    return char(ENCODE[floor(itemId / 8100)], ENCODE[floor(itemId / 90) % 90], ENCODE[itemId % 90], ENCODE[category], ENCODE[piece + 3 * own + 9 * companion],
        ENCODE[floor(pieceId / 8100)], ENCODE[floor(pieceId / 90) % 90], ENCODE[pieceId % 90])
end

---@param bucket string
---@param at integer a record's first byte
---@return integer itemId, integer category, integer piece, integer own, integer companion, integer pieceId
function AnswersUtils.Decode(bucket, at)
    local a, b, c, category, flags, x, y, z = byte(bucket, at, at + SIZE - 1)
    flags = DECODE[flags or 35]
    return (DECODE[a or 35] * 90 + DECODE[b or 35]) * 90 + DECODE[c or 35], DECODE[category or 35], flags % 3, floor(flags / 3) % 3, floor(flags / 9),
        (DECODE[x or 35] * 90 + DECODE[y or 35]) * 90 + DECODE[z or 35]
end

---Where a bucket holds an item's record: its first three bytes are looked at, record by record,
---with no string made.
---@param bucket string
---@param itemId integer
---@return integer|nil at the record's first byte
function AnswersUtils.Find(bucket, itemId)
    local a, b, c = ENCODE[floor(itemId / 8100)], ENCODE[floor(itemId / 90) % 90], ENCODE[itemId % 90]
    if not a then
        return nil
    end
    for at = 1, #bucket - SIZE + 1, SIZE do
        local x, y, z = byte(bucket, at, at + 2)
        if z == c and y == b and x == a then
            return at
        end
    end
    return nil
end

---Whether a bucket is sound: whole records, 1,800 bytes at most, every byte a digit, every id of
---this bucket and there once, every field within its values. Looked at once a UI load, at the
---bucket's first reading (AnswersActions): one that is not sound is emptied, and it alone.
---@param bucket any
---@param index integer the bucket's number, 1 to 256
---@return boolean
function AnswersUtils.Valid(bucket, index)
    if type(bucket) ~= "string" or #bucket % SIZE ~= 0 or #bucket > AnswersUtils.LIMIT then
        return false
    end
    for at = 1, #bucket do
        local code = byte(bucket, at)
        if code < 35 or code > 126 or code == 92 or code == 124 then
            return false
        end
    end
    local seen = {}
    for at = 1, #bucket, SIZE do
        local itemId, category, _piece, _own, companion, _pieceId = AnswersUtils.Decode(bucket, at)
        if itemId % AnswersUtils.BUCKETS + 1 ~= index or seen[itemId] or category > #CATEGORIES or companion > 2 then
            return false
        end
        seen[itemId] = true
    end
    return true
end

GSL.AnswersUtils = AnswersUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("AnswersUtils")
end
