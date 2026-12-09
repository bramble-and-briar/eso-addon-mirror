-- GuildSalesLedgerMarketStoreUtils.lua: the maintained Market store's text form (pure: strings in, values out).
--
-- The store (GuildSalesLedgerMarketStoreActions.lua) keeps every figure the Market's index holds of an item as one
-- short record of text, records in blocks of text, each saved string under 1,800 bytes. This file is that form: the
-- base-90 codec of a value, the block's layout, the packed number lists, the signature. Its specification is the
-- design's probe (store-design v4, store4_probe.lua:187-283 the codec, 286-287 the field order, 347-416 the blocks):
-- ported, not re-invented. James, 2026-12-07 about 23:50, of what the store is for: "I really feel like what we need is a
-- database implementation that doesnt consume runtime memory, that we project only what we need based on filters or
-- sorting, even if slightly slower."
--
-- A value: one tag byte, then its digits. Every byte of every saved string is in the alphabet, 35 to 125 less 92 (no
-- quote, no backslash, no control byte): a string's bytes outside it, and the escape byte itself, are written as the
-- escape and the byte's value in two digits. Reading a value makes no table and no string for a number (string.byte).
local GSL = GuildSalesLedger

local MarketStoreUtils = {}

MarketStoreUtils.CAP = 1800      -- the most bytes of any saved string, less one (the console's corrupt-save suspect is 2,000 and more)
MarketStoreUtils.LAYOUT = 4      -- the record's shape; a store saved in another is not read (MarketStore.Load)

local byte, floor = string.byte, math.floor

local B90 = {}       -- value -> byte
local V90 = {}       -- byte -> value
for v = 0, 89 do
    local b = v < 57 and 35 + v or 36 + v
    B90[v] = b
    V90[b] = v
end
MarketStoreUtils.B90, MarketStoreUtils.V90 = B90, V90
local POW = { [0] = 1 }
for w = 1, 10 do
    POW[w] = POW[w - 1] * 90
end
MarketStoreUtils.POW = POW

-- The tags: T_INT .. T_INT + 8 a whole number of 1 to 9 digits, T_NEG the same below 0, T_HUN a number of hundredths.
local T_NIL, T_FALSE, T_TRUE, T_INT, T_NEG, T_FLOAT, T_NFLOAT, T_STR, T_TAB, T_HUN = 0, 1, 2, 3, 12, 21, 22, 23, 24, 25
MarketStoreUtils.T_NIL, MarketStoreUtils.T_TAB = T_NIL, T_TAB
local ESC = 125
local TWO53 = 2 ^ 53
local HUGE = math.huge

-- The record: every figure of the index's item, the ones a tooltip reads first (store4_probe.lua:286-287).
MarketStoreUtils.FIELDS = { "count", "deal", "est", "sales", "why", "wait", "rival", "lo", "loStack", "loAt", "loEnds", "text", "pace", "traders", "soonest", "seen", "gone",
    "units", "total", "avg", "kinds", "tscLow", "rivalStack", "rivalAt", "rivalEnds", "rivalGoes", "rivalKind", "levels" }
-- How a field other than a plain value is written: a trader as its slot, a text as its place in the one item list, a
-- word as its number, the deal row as a table, the levels as their count and four values each.
MarketStoreUtils.KIND = { loAt = "trader", rivalAt = "trader", text = "text", rivalKind = "text", levels = "levels", deal = "deal", why = "word" }
MarketStoreUtils.FIELDNO = {}
for i, f in ipairs(MarketStoreUtils.FIELDS) do
    MarketStoreUtils.FIELDNO[f] = i
end
MarketStoreUtils.LEVELS_NO = MarketStoreUtils.FIELDNO.levels

-- ---------------------------------------------------------------- reading (no table, no string made for a number)

---@param s string
---@param i integer
---@param w integer digits
---@return integer
local function DigitsAt(s, i, w)
    local n = 0
    for j = i, i + w - 1 do
        n = n * 90 + V90[byte(s, j)]
    end
    return n
end
MarketStoreUtils.DigitsAt = DigitsAt

local SBUF = {}     -- (an escaped string's bytes, reused)
local function StrAt(s, i, enc)
    local e = i + enc - 1
    local x = string.find(s, "}", i, true)
    if not x or x > e then
        return string.sub(s, i, e)
    end
    local m, j = 0, i
    while j <= e do
        local c = byte(s, j)
        if c == ESC then
            m = m + 1
            SBUF[m] = DigitsAt(s, j + 1, 2)
            j = j + 3
        else
            m = m + 1
            SBUF[m] = c
            j = j + 1
        end
    end
    return MarketStoreUtils.Chars(SBUF, 1, m)
end

---@param s string
---@param i integer where a value's tag is
---@param keys string[]|nil the deal row's field names, by number (a table's keys)
---@return any value
---@return integer next where the next value's tag is
local function GetAt(s, i, keys)
    local tag = V90[byte(s, i)]
    if tag == T_NIL then
        return nil, i + 1
    elseif tag == T_FALSE then
        return false, i + 1
    elseif tag == T_TRUE then
        return true, i + 1
    elseif tag >= T_INT and tag < T_NEG then
        local w = tag - T_INT + 1
        return DigitsAt(s, i + 1, w), i + 1 + w
    elseif tag >= T_NEG and tag < T_FLOAT then
        local w = tag - T_NEG + 1
        return -DigitsAt(s, i + 1, w), i + 1 + w
    elseif tag == T_FLOAT or tag == T_NFLOAT then
        -- (m x 2^e, exact: the game's own source uses `^`, never math.ldexp, which the console is not known to have)
        local v = DigitsAt(s, i + 1, 9) / TWO53 * 2 ^ (DigitsAt(s, i + 10, 2) - 1100)
        return tag == T_NFLOAT and -v or v, i + 12
    elseif tag >= T_HUN and tag < T_HUN + 9 then
        local w = tag - T_HUN + 1
        return DigitsAt(s, i + 1, w) / 100, i + 1 + w
    elseif tag == T_STR then
        local enc = DigitsAt(s, i + 1, 2)
        return StrAt(s, i + 3, enc), i + 3 + enc
    elseif tag == T_TAB then
        local n, t = DigitsAt(s, i + 1, 1), {}
        local j = i + 2
        for _ = 1, n do
            local k = keys and keys[DigitsAt(s, j, 1)]
            local v
            v, j = GetAt(s, j + 1, keys)
            if k ~= nil then
                t[k] = v
            end
        end
        return t, j
    end
    error("market store: a bad tag " .. tostring(tag) .. " at " .. tostring(i))
end
MarketStoreUtils.GetAt = GetAt

---A table value (the deal row) read into a table the caller keeps and empties: nothing made but its strings, which the
---game's string table already holds where they stand elsewhere.
---@param s string
---@param i integer where the value's tag is
---@param keys string[]
---@param into table emptied by the caller
---@return table|nil into; nil where the value is no table (nil: no deal)
function MarketStoreUtils.ReadTableInto(s, i, keys, into)
    if V90[byte(s, i)] ~= T_TAB then
        return nil
    end
    local j = i + 2
    for _ = 1, DigitsAt(s, i + 1, 1) do
        local k = keys[DigitsAt(s, j, 1)]
        local v
        v, j = GetAt(s, j + 1, keys)
        if k ~= nil then
            into[k] = v
        end
    end
    return into
end

---A value walked over, nothing made (a table's too: store4_probe.lua:279).
---@param s string
---@param i integer
---@return integer next
local function SkipAt(s, i)
    local tag = V90[byte(s, i)]
    if tag <= T_TRUE then
        return i + 1
    elseif tag < T_FLOAT then
        return i + 1 + (tag - (tag < T_NEG and T_INT or T_NEG) + 1)
    elseif tag <= T_NFLOAT then
        return i + 12
    elseif tag >= T_HUN then
        return i + 1 + (tag - T_HUN + 1)
    elseif tag == T_STR then
        return i + 3 + DigitsAt(s, i + 1, 2)
    end
    local j = i + 2
    for _ = 1, DigitsAt(s, i + 1, 1) do
        j = SkipAt(s, j + 1)
    end
    return j
end
MarketStoreUtils.SkipAt = SkipAt

-- The same walk over the write buffer (an array of bytes): a record encoded there is walked field by field with no string
-- made of it (the field check, MarketStore.Check).
local bufRef = nil
local function DigitsBuf(i, w)
    local n = 0
    for j = i, i + w - 1 do
        n = n * 90 + V90[bufRef[j]]
    end
    return n
end
local function SkipBuf(i)
    local tag = V90[bufRef[i]]
    if tag <= T_TRUE then
        return i + 1
    elseif tag < T_FLOAT then
        return i + 1 + (tag - (tag < T_NEG and T_INT or T_NEG) + 1)
    elseif tag <= T_NFLOAT then
        return i + 12
    elseif tag >= T_HUN then
        return i + 1 + (tag - T_HUN + 1)
    elseif tag == T_STR then
        return i + 3 + DigitsBuf(i + 1, 2)
    end
    local j = i + 2
    for _ = 1, DigitsBuf(i + 1, 1) do
        j = SkipBuf(j + 1)
    end
    return j
end
MarketStoreUtils.SkipBuf = SkipBuf
---@param i integer where a whole number's tag is in the buffer
---@return integer|nil the number; nil for any other tag
function MarketStoreUtils.IntBuf(i)
    local tag = V90[bufRef[i]]
    if tag >= T_INT and tag < T_NEG then
        return DigitsBuf(i + 1, tag - T_INT + 1)
    end
    return nil
end

-- ---------------------------------------------------------------- writing: one byte buffer, reused by every write

local buf, bn = {}, 0
MarketStoreUtils.buf = buf
bufRef = buf
---@return integer bytes in the buffer
function MarketStoreUtils.Len()
    return bn
end
---@param n integer the buffer cut back to n bytes
function MarketStoreUtils.SetLen(n)
    bn = n
end
---@param b integer one byte appended
function MarketStoreUtils.PutByte(b)
    bn = bn + 1
    buf[bn] = b
end

local function PutDigits(n, w)
    for i = w - 1, 0, -1 do
        local d = floor(n / POW[i]) % 90
        bn = bn + 1
        buf[bn] = B90[d]
    end
end
MarketStoreUtils.PutDigits = PutDigits

local function WidthOf(n)
    local w = 1
    while n >= POW[w] do
        w = w + 1
    end
    return w
end

local function Plain(c)
    return c >= 35 and c < 125 and c ~= 92
end

---A plain value (nil, a boolean, a number, a string) appended. A table is the caller's (Put's deal row).
---@param v any
function MarketStoreUtils.Put(v)
    local t = type(v)
    if v == nil then
        bn = bn + 1
        buf[bn] = B90[T_NIL]
    elseif v == false then
        bn = bn + 1
        buf[bn] = B90[T_FALSE]
    elseif v == true then
        bn = bn + 1
        buf[bn] = B90[T_TRUE]
    elseif t == "number" then
        -- (A figure that is not finite is refused: the halving below never ends on an infinite one, and a NaN would be
        -- written as digits of nothing. The store's writers hand none: MarketStoreActions' Finite. The release gate, RC4.)
        assert(v == v and v ~= HUGE and v ~= -HUGE, "market store: a figure that is not a finite number")
        local a = math.abs(v)
        if v == floor(v) and a < POW[9] then
            local w = WidthOf(a)
            bn = bn + 1
            buf[bn] = B90[(v < 0 and T_NEG or T_INT) + w - 1]
            PutDigits(a, w)
        elseif v > 0 and v * 100 == floor(v * 100) and floor(v * 100) / 100 == v and v * 100 < POW[9] then
            local n = floor(v * 100)
            local w = WidthOf(n)
            bn = bn + 1
            buf[bn] = B90[T_HUN + w - 1]
            PutDigits(n, w)
        else
            -- a = m x 2^e with 0.5 <= m < 1, found by halving and doubling (exact for a binary number; the game's own
            -- source never calls math.frexp, which the console is not known to have: review-1, S5). Each loop ends by
            -- the exponent of a finite double: at most 1,024 halvings, at most 1,075 doublings (the smallest subnormal)
            local m, e = a, 0
            while m >= 1 do
                m = m / 2
                e = e + 1
            end
            while m < 0.5 do
                m = m * 2
                e = e - 1
            end
            bn = bn + 1
            buf[bn] = B90[v < 0 and T_NFLOAT or T_FLOAT]
            PutDigits(m * TWO53, 9)
            PutDigits(e + 1100, 2)
        end
    elseif t == "string" then
        local n = #v
        local enc = n
        for i = 1, n do
            if not Plain(byte(v, i)) then
                enc = enc + 2
            end
        end
        assert(enc < 8100, "market store: a string too long for a record")
        bn = bn + 1
        buf[bn] = B90[T_STR]
        PutDigits(enc, 2)
        for i = 1, n do
            local c = byte(v, i)
            if Plain(c) then
                bn = bn + 1
                buf[bn] = c
            else
                bn = bn + 1
                buf[bn] = ESC
                PutDigits(c, 2)
            end
        end
    else
        error("market store: cannot write a " .. t)
    end
end

---A table's head: its tag and how many pairs follow (each its key's number, one digit, then its value).
---@param n integer
function MarketStoreUtils.PutTableHead(n)
    assert(n < 90, "market store: a table of more than 89 pairs")
    bn = bn + 1
    buf[bn] = B90[T_TAB]
    PutDigits(n, 1)
end

-- ---------------------------------------------------------------- blocks: [records in it, 1 digit][each record's start, 2 digits each][the records]

---@param s string a block
---@return integer records in it
function MarketStoreUtils.BlockCount(s)
    return V90[byte(s, 1)]
end

---@param s string a block
---@param j integer a record's number in it, from 0
---@return integer start
function MarketStoreUtils.StartOf(s, j)
    return DigitsAt(s, 2 + 2 * j, 2)
end

---@param s string a block
---@param j integer from 0
---@return integer start, integer stop (one past its last byte)
function MarketStoreUtils.RecordSpan(s, j)
    local c = V90[byte(s, 1)]
    local i = DigitsAt(s, 2 + 2 * j, 2)
    local e = (j < c - 1) and DigitsAt(s, 4 + 2 * j, 2) or (#s + 1)
    return i, e
end

-- ---------------------------------------------------------------- packed numbers: w digits each, in strings under CAP bytes

---@param w integer digits a number
---@return integer how many a string holds
function MarketStoreUtils.PerString(w)
    return floor((MarketStoreUtils.CAP - 1) / w)
end

---@param strs string[]
---@param i integer from 1
---@param w integer
---@param per integer PerString(w)
---@return integer|nil the number; nil past the end
function MarketStoreUtils.NumberAt(strs, i, w, per)
    local s = strs[floor((i - 1) / per) + 1]
    if not s then
        return nil
    end
    local o = ((i - 1) % per) * w + 1
    if o > #s then
        return nil
    end
    return DigitsAt(s, o, w)
end

-- Bytes t[i..j] as a string, no call passing more than 200 values (the console's runtime is not known to take more in
-- one call: the release gate's S2; stock Lua 5.1 takes 8,000). Past 200 the bytes are joined by table.concat over the
-- bytes' one-character strings (made once, 256 of them): one call of four values, and no piece made per 200 bytes (pieces
-- of string.char doubled what a fill allocates: measured, golden (z)). CBUF stays at its largest, as the write buffer.
local CHARS_MOST = 200
local CH, CBUF = {}, {}
for b = 0, 255 do
    CH[b] = string.char(b)
end
local function Chars(t, i, j)
    if j - i < CHARS_MOST then
        return string.char(unpack(t, i, j))
    end
    local n = 0
    for k = i, j do
        n = n + 1
        CBUF[n] = CH[t[k]]
    end
    return table.concat(CBUF, "", 1, n)
end
MarketStoreUtils.Chars = Chars

---One string of list[from..to], w digits each (the buffer's bytes before it kept).
---@return string
function MarketStoreUtils.PackRange(list, from, to, w)
    local keep = bn
    for i = from, to do
        PutDigits(list[i] or 0, w)
    end
    local s = Chars(buf, keep + 1, bn)
    bn = keep
    return s
end

---@param list integer[] numbers 0 to 90^w - 1 (nil and false read as 0)
---@param n integer how many
---@param w integer digits each
---@return string[]
function MarketStoreUtils.Pack(list, n, w)
    local per = MarketStoreUtils.PerString(w)
    local strs = {}
    for a = 1, n, per do
        strs[#strs + 1] = MarketStoreUtils.PackRange(list, a, math.min(n, a + per - 1), w)
    end
    return strs
end

-- ---------------------------------------------------------------- the saved signature
-- What the records stand on beside the scans: the deal rule's figures, the averages' saved stamp and the layout. Never a
-- counter of the UI load (Query.Revision starts at 0 at every load and moves at its first reading of the totals, so a
-- signature that held it was refused at every load: the design's (o)).

---@param rule table Deals.Rule's
---@param stamp integer the averages' stamp
---@return string
function MarketStoreUtils.Signature(rule, stamp)
    return string.format("%d/%d/%d/%s/%d/L%d", rule.threshold, rule.quick, rule.fastSales, tostring(rule.minTier), stamp or 0, MarketStoreUtils.LAYOUT)
end

GSL.MarketStoreUtils = MarketStoreUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("MarketStoreUtils")
end
