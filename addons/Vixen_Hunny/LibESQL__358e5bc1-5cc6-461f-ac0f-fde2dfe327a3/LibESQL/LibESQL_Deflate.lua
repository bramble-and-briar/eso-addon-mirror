-- LibESQL DEFLATE: compresses text into raw DEFLATE (RFC 1951) in pure Lua 5.1.
-- LZ77 with hash chains plus the fixed Huffman codes: simple and quick, and
-- CSV usually shrinks to a third or less. Browsers unpack it natively
-- (DecompressionStream("deflate-raw")), as do zlib (wbits -15), Python, etc.
--
--   local packed = LibESQL.Deflate(text)
--
-- Calls LibESQL.Tick(), so long text spreads over frames inside RunAsync.

local E = LibESQL
local floor, min, char, byte, format = math.floor, math.min, string.char, string.byte, string.format

local WINDOW = 32768
local MIN_MATCH, MAX_MATCH = 3, 258
local MAX_CHAIN = 48      -- candidates tried per position (speed vs size)
local GOOD_ENOUGH = 64    -- stop searching once a match is this long

-- reverse the low n bits (Huffman codes are sent most significant bit first)
local function reverse(code, n)
    local r = 0
    for _ = 1, n do
        r = r * 2 + code % 2
        code = floor(code / 2)
    end
    return r
end

-- fixed literal/length codes 0-287: reversed code and bit count
local LIT_CODE, LIT_LEN = {}, {}
for v = 0, 287 do
    local code, n
    if v <= 143 then code, n = 0x30 + v, 8
    elseif v <= 255 then code, n = 0x190 + v - 144, 9
    elseif v <= 279 then code, n = v - 256, 7
    else code, n = 0xC0 + v - 280, 8 end
    LIT_CODE[v], LIT_LEN[v] = reverse(code, n), n
end
local DIST_CODE = {}
for d = 0, 29 do DIST_CODE[d] = reverse(d, 5) end

local LEN_BASE = { 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258 }
local LEN_EXTRA = { 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0 }
local DIST_BASE = { 1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577 }
local DIST_EXTRA = { 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13 }

-- length 3..258 -> symbol index (1-based into LEN_BASE); distance 1..32768 -> index
local LEN_INDEX = {}
for i = 1, 29 do
    local last = (i < 29) and (LEN_BASE[i + 1] - 1) or 258
    if i == 28 then last = 257 end
    for l = LEN_BASE[i], last do LEN_INDEX[l] = i end
end
LEN_INDEX[258] = 29
local function distIndex(d)
    local lo, hi = 1, 30
    while lo < hi do
        local mid = floor((lo + hi + 1) / 2)
        if DIST_BASE[mid] <= d then lo = mid else hi = mid - 1 end
    end
    return lo
end

function E.Deflate(text)
    text = tostring(text or "")
    local n = #text
    local out, outN = {}, 0
    local acc, nbits = 0, 0
    local POW = {}
    for i = 0, 24 do POW[i] = 2 ^ i end

    local function put(value, len)
        acc = acc + value * POW[nbits]
        nbits = nbits + len
        while nbits >= 8 do
            local b = acc % 256
            outN = outN + 1
            out[outN] = char(b)
            acc = (acc - b) / 256
            nbits = nbits - 8
        end
    end

    put(1, 1) -- BFINAL
    put(1, 2) -- BTYPE = 01, fixed Huffman

    -- bytes of the text, read in slices (string.byte has an argument limit)
    local b = {}
    for i = 1, n, 4096 do
        local slice = { byte(text, i, min(n, i + 4095)) }
        for k = 1, #slice do b[i + k - 1] = slice[k] end
        E.Tick(8)
    end

    local head, prev = {}, {}
    local function insert(p)
        if p + 2 <= n then
            local key = (b[p] * 256 + b[p + 1]) * 256 + b[p + 2]
            prev[p] = head[key]
            head[key] = p
        end
    end

    local function literal(v)
        put(LIT_CODE[v], LIT_LEN[v])
    end

    local i = 1
    while i <= n do
        E.Tick()
        local bestLen, bestDist = 0, 0
        if i + 2 <= n then
            local key = (b[i] * 256 + b[i + 1]) * 256 + b[i + 2]
            local cand = head[key]
            local chain = MAX_CHAIN
            local maxLen = min(MAX_MATCH, n - i + 1)
            while cand and chain > 0 and i - cand <= WINDOW do
                if b[cand + bestLen] == b[i + bestLen] then
                    local l = 0
                    while l < maxLen and b[cand + l] == b[i + l] do l = l + 1 end
                    if l > bestLen then
                        bestLen, bestDist = l, i - cand
                        if l >= GOOD_ENOUGH or l == maxLen then break end
                    end
                end
                cand = prev[cand]
                chain = chain - 1
            end
        end
        if bestLen >= MIN_MATCH then
            local li = LEN_INDEX[bestLen]
            local sym = 256 + li
            put(LIT_CODE[sym], LIT_LEN[sym])
            if LEN_EXTRA[li] > 0 then put(bestLen - LEN_BASE[li], LEN_EXTRA[li]) end
            local di = distIndex(bestDist)
            put(DIST_CODE[di - 1], 5)
            if DIST_EXTRA[di] > 0 then put(bestDist - DIST_BASE[di], DIST_EXTRA[di]) end
            for p = i, i + bestLen - 1 do insert(p) end
            i = i + bestLen
        else
            literal(b[i])
            insert(i)
            i = i + 1
        end
    end
    put(LIT_CODE[256], LIT_LEN[256]) -- end of block
    if nbits > 0 then put(0, 8 - nbits) end
    return table.concat(out)
end

---------------------------------------------------------------------------
-- Base64 and packed text
---------------------------------------------------------------------------
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64C = {}
for i = 1, 64 do B64C[i - 1] = B64:sub(i, i) end

-- Base64(bytes [, lineLength]) -> standard base64 (RFC 4648), optionally in lines
function E.Base64(s, lineLength)
    local out, n = {}, #s
    for i = 1, n, 3 do
        if i % 3000 == 1 then E.Tick() end
        local a, b, c = byte(s, i, i + 2)
        local v = a * 65536 + (b or 0) * 256 + (c or 0)
        local c1, c2 = floor(v / 262144), floor(v / 4096) % 64
        local c3, c4 = floor(v / 64) % 64, v % 64
        out[#out + 1] = B64C[c1] .. B64C[c2] .. (b and B64C[c3] or "=") .. (c and B64C[c4] or "=")
    end
    local text = table.concat(out)
    if lineLength and lineLength > 0 and #text > lineLength then
        local lines = {}
        for i = 1, #text, lineLength do lines[#lines + 1] = text:sub(i, i + lineLength - 1) end
        text = table.concat(lines, "\n")
    end
    return text
end

-- Pack(text, format, name) -> a short text to copy and paste somewhere else:
--   ESQL-PACKED:1:<format>:<name>:<bytes>:
--   <base64 of the raw DEFLATE of text, in lines of 100>
-- The header ends with its own ":", so it still reads right if a copy loses
-- the line breaks. ESQL/tools/qr_receiver.html ("Paste packed text") turns it
-- back into the file.
function E.Pack(text, fmt, name)
    text = tostring(text or "")
    local clean = function(x) return (tostring(x or ""):gsub("[%s:]", "_")) end
    return format("ESQL-PACKED:1:%s:%s:%d:\n", clean(fmt or "txt"), clean(name or "esql"), #text)
        .. E.Base64(E.Deflate(text), 100)
end
