-- Packs text for the trip to the home server. From LibConsoleLogger 0.9.3 (MIT, see LICENSE-Deflate.txt), renamed for this add-on.
-- LibConsoleLoggerDeflate.lua: DEFLATE (RFC 1951) packing of export text (pure: no game API)
--
-- An export leaves the console as URLs of at most 8191 characters, one browser round trip each. Log text
-- repeats itself heavily (tags, stack frames, the same line with another number), so each chunk is packed
-- before it is encoded: a chunk then carries several times the text and an export takes that many fewer trips.
--
-- Deflate.Pack takes whole lines from a position on and returns them as one complete raw DEFLATE stream of at
-- most maxBytes: a single block with its own Huffman codes, final bit set. Every chunk stands alone (no
-- history is shared between chunks), so a receiver inflates each request by itself, in any order, and one
-- that is sent again needs nothing else: Python's zlib.decompress(data, -15) reads it.
--
-- Matching is the plain greedy kind: the last place the same three bytes were seen, within this chunk.

TradeScout = TradeScout or {}
TradeScout.Deflate = TradeScout.Deflate or {}

local Deflate = TradeScout.Deflate

local byte, find, floor, sort = string.byte, string.find, math.floor, table.sort

local MIN_MATCH = 3
local MAX_MATCH = 258
local WINDOW = 32768
local HASH_SIZE = 16381
local MAX_BITS = 15
local MAX_CODE_LENGTH_BITS = 7
local END_OF_BLOCK = 256
-- Rounds of "more text would still fit" before a chunk is taken as it stands.
local MAX_GROW_ROUNDS = 8

-- Length codes 257..285 and distance codes 0..29: the first value each stands for and its extra bits.
local LENGTH_BASE = { 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258 }
local LENGTH_EXTRA = { 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0 }
local DIST_BASE = { 1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577 }
local DIST_EXTRA = { 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13 }
-- The order the lengths of the code length codes are sent in.
local CODE_LENGTH_ORDER = { 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 }

local POW2 = {}
for i = 0, 31 do POW2[i] = 2 ^ i end

-- lengthCode[length] and the distance's code, as indexes 0..28 and 0..29.
local lengthCode = {}
for code = 0, 28 do
    local last = (code < 28) and (LENGTH_BASE[code + 2] - 1) or MAX_MATCH
    if code == 27 then last = MAX_MATCH - 1 end
    for length = LENGTH_BASE[code + 1], last do
        lengthCode[length] = code
    end
end
-- Distances up to 256 by themselves; longer ones by (distance - 1) / 128, which every code from 16 on spans whole.
local distCodeNear, distCodeFar = {}, {}
for code = 0, 29 do
    local first = DIST_BASE[code + 1]
    local last = (code < 29) and (DIST_BASE[code + 2] - 1) or WINDOW
    for distance = first, math.min(last, 256) do
        distCodeNear[distance] = code
    end
    if last > 256 then
        for index = floor((math.max(first, 257) - 1) / 128), floor((last - 1) / 128) do
            distCodeFar[index] = code
        end
    end
end

---@param distance number 1..32768
---@return number code 0..29
local function DistCode(distance)
    if distance <= 256 then
        return distCodeNear[distance]
    end
    return distCodeFar[floor((distance - 1) / 128)]
end

-- ============================================================================
-- Huffman codes
-- ============================================================================

---Code lengths for the symbols 0..count-1 from how often each occurs, none longer than maxBits, as zlib
---builds them: a Huffman tree, then the lengths past the limit pushed back under it. At least two symbols get
---a code, since a stream needs one bit per symbol even when only one symbol occurs.
---@param freq number[] freq[symbol + 1]
---@param count number
---@param maxBits number
---@return number[] lengths lengths[symbol + 1], 0 for a symbol that does not occur
local function CodeLengths(freq, count, maxBits)
    local lengths = {}
    local leaves = {}
    for symbol = 0, count - 1 do
        lengths[symbol + 1] = 0
        if (freq[symbol + 1] or 0) > 0 then
            leaves[#leaves + 1] = symbol
        end
    end
    local weightOf = {}
    for i = 1, #leaves do
        weightOf[leaves[i]] = freq[leaves[i] + 1]
    end
    if #leaves < 2 then
        local extra = (leaves[1] == 0) and 1 or 0
        leaves[#leaves + 1] = extra
        weightOf[extra] = 1
        if #leaves < 2 then
            leaves[#leaves + 1] = 1
            weightOf[1] = 1
        end
    end
    -- Least frequent first; the symbol number settles a tie, so the same text always packs the same way.
    sort(leaves, function(a, b)
        if weightOf[a] ~= weightOf[b] then
            return weightOf[a] < weightOf[b]
        end
        return a < b
    end)

    -- Nodes 1..m are the leaves in that order, m+1..2m-1 the inner nodes in the order they are made, so a
    -- parent always has a higher number than its children. Two queues: both are sorted by weight already.
    local m = #leaves
    local weight, parent = {}, {}
    for i = 1, m do
        weight[i] = weightOf[leaves[i]]
    end
    local nextLeaf, nextInner, made = 1, m + 1, m
    local function take()
        if nextLeaf <= m and (nextInner > made or weight[nextLeaf] <= weight[nextInner]) then
            nextLeaf = nextLeaf + 1
            return nextLeaf - 1
        end
        nextInner = nextInner + 1
        return nextInner - 1
    end
    for _ = 1, m - 1 do
        local a = take()
        local b = take()
        made = made + 1
        weight[made] = weight[a] + weight[b]
        parent[a], parent[b] = made, made
    end

    -- Depths from the root down, cut at maxBits; each cut is counted and paid back below.
    local depth, lengthCount, overflow = {}, {}, 0
    for bits = 0, maxBits do
        lengthCount[bits] = 0
    end
    depth[made] = 0
    for node = made - 1, 1, -1 do
        local bits = depth[parent[node]] + 1
        if bits > maxBits then
            bits = maxBits
            overflow = overflow + 1
        end
        depth[node] = bits
        if node <= m then
            lengthCount[bits] = lengthCount[bits] + 1
        end
    end
    while overflow > 0 do
        local bits = maxBits - 1
        while lengthCount[bits] == 0 do
            bits = bits - 1
        end
        lengthCount[bits] = lengthCount[bits] - 1
        lengthCount[bits + 1] = lengthCount[bits + 1] + 2
        lengthCount[maxBits] = lengthCount[maxBits] - 1
        overflow = overflow - 2
    end
    -- The longest codes go to the least frequent symbols.
    local leaf = 1
    for bits = maxBits, 1, -1 do
        for _ = 1, lengthCount[bits] do
            lengths[leaves[leaf] + 1] = bits
            leaf = leaf + 1
        end
    end
    return lengths
end

-- For the tests: the limit on a code's length is seldom reached by real text, and a set of lengths that is
-- not a complete code is refused by every inflater.
Deflate._CodeLengths = CodeLengths

---The canonical codes for a set of lengths, each with its bits reversed: DEFLATE sends a Huffman code from its
---first bit, and the stream is filled from the low bit up.
---@param lengths number[]
---@param count number
---@return number[] codes codes[symbol + 1]
local function ReversedCodes(lengths, count)
    local lengthCount, nextCode = {}, {}
    for bits = 0, MAX_BITS do
        lengthCount[bits] = 0
    end
    for i = 1, count do
        lengthCount[lengths[i]] = lengthCount[lengths[i]] + 1
    end
    lengthCount[0] = 0
    local code = 0
    for bits = 1, MAX_BITS do
        code = (code + lengthCount[bits - 1]) * 2
        nextCode[bits] = code
    end
    local codes = {}
    for i = 1, count do
        local bits = lengths[i]
        if bits > 0 then
            local value = nextCode[bits]
            nextCode[bits] = value + 1
            local reversed = 0
            for _ = 1, bits do
                reversed = reversed * 2 + value % 2
                value = floor(value / 2)
            end
            codes[i] = reversed
        else
            codes[i] = 0
        end
    end
    return codes
end

-- ============================================================================
-- One block: what it holds, what it costs, its bytes
-- ============================================================================

-- Working tables, kept between chunks of one export and dropped by Deflate.Release.
---@type { head: number[], symbols: number[], distances: number[], markTokens: number[], markPositions: number[], bytes: number[] }|nil
local work = nil

local function Work()
    if work == nil then
        local head = {}
        for i = 1, HASH_SIZE do
            head[i] = 0
        end
        work = { head = head, symbols = {}, distances = {}, markTokens = {}, markPositions = {}, bytes = {} }
    end
    return work
end

---Drop the working tables (some 300 KB while an export is packed).
function Deflate.Release()
    work = nil
end

---The plan for a block holding the first tokenCount tokens: the codes, the header and the size in bytes.
---@param symbols number[]
---@param distances number[]
---@param tokenCount number
---@return table plan
local function Plan(symbols, distances, tokenCount)
    local literalFreq, distFreq = {}, {}
    for i = 1, 286 do literalFreq[i] = 0 end
    for i = 1, 30 do distFreq[i] = 0 end
    for k = 1, tokenCount do
        local symbol = symbols[k]
        if symbol < 256 then
            literalFreq[symbol + 1] = literalFreq[symbol + 1] + 1
        else
            local code = lengthCode[symbol - 256]
            literalFreq[code + 258] = literalFreq[code + 258] + 1
            local distCode = DistCode(distances[k])
            distFreq[distCode + 1] = distFreq[distCode + 1] + 1
        end
    end
    literalFreq[END_OF_BLOCK + 1] = 1

    local literalLengths = CodeLengths(literalFreq, 286, MAX_BITS)
    local distLengths = CodeLengths(distFreq, 30, MAX_BITS)
    local literalCount, distCount = 286, 30
    while literalCount > 257 and literalLengths[literalCount] == 0 do
        literalCount = literalCount - 1
    end
    while distCount > 1 and distLengths[distCount] == 0 do
        distCount = distCount - 1
    end

    -- Both sets of lengths as one run, runs of zero folded into the codes 17 (3..10) and 18 (11..138).
    local all = {}
    for i = 1, literalCount do all[i] = literalLengths[i] end
    for i = 1, distCount do all[literalCount + i] = distLengths[i] end
    local headerSymbols, headerExtra, headerFreq = {}, {}, {}
    for i = 1, 19 do headerFreq[i] = 0 end
    local i, total, h = 1, literalCount + distCount, 0
    while i <= total do
        local value = all[i]
        local run = 1
        if value == 0 then
            while i + run <= total and all[i + run] == 0 and run < 138 do
                run = run + 1
            end
        end
        h = h + 1
        if run >= 11 then
            headerSymbols[h], headerExtra[h] = 18, run - 11
        elseif run >= 3 then
            headerSymbols[h], headerExtra[h] = 17, run - 3
        else
            run = 1
            headerSymbols[h], headerExtra[h] = value, 0
        end
        headerFreq[headerSymbols[h] + 1] = headerFreq[headerSymbols[h] + 1] + 1
        i = i + run
    end
    local headerLengths = CodeLengths(headerFreq, 19, MAX_CODE_LENGTH_BITS)
    local headerCount = 19
    while headerCount > 4 and headerLengths[CODE_LENGTH_ORDER[headerCount] + 1] == 0 do
        headerCount = headerCount - 1
    end

    local bits = 3 + 5 + 5 + 4 + 3 * headerCount
    for k = 1, h do
        local symbol = headerSymbols[k]
        bits = bits + headerLengths[symbol + 1] + ((symbol == 17) and 3 or (symbol == 18) and 7 or 0)
    end
    for symbol = 0, 255 do
        bits = bits + literalFreq[symbol + 1] * literalLengths[symbol + 1]
    end
    bits = bits + literalLengths[END_OF_BLOCK + 1]
    for code = 0, 28 do
        bits = bits + literalFreq[code + 258] * (literalLengths[code + 258] + LENGTH_EXTRA[code + 1])
    end
    for code = 0, 29 do
        bits = bits + distFreq[code + 1] * (distLengths[code + 1] + DIST_EXTRA[code + 1])
    end

    return {
        tokenCount = tokenCount,
        bytes = floor((bits + 7) / 8),
        literalLengths = literalLengths, literalCount = literalCount,
        distLengths = distLengths, distCount = distCount,
        headerSymbols = headerSymbols, headerExtra = headerExtra, headerSymbolCount = h,
        headerLengths = headerLengths, headerCount = headerCount,
    }
end

---The bytes of the block a plan describes, written into out from its first place on.
---@param symbols number[]
---@param distances number[]
---@param plan table
---@param out number[]
---@return number count
local function Write(symbols, distances, plan, out)
    local n = 0
    local buffer, held = 0, 0
    local function put(value, bits)
        buffer = buffer + value * POW2[held]
        held = held + bits
        while held >= 8 do
            local low = buffer % 256
            n = n + 1
            out[n] = low
            buffer = (buffer - low) / 256
            held = held - 8
        end
    end

    local literalLengths, distLengths, headerLengths = plan.literalLengths, plan.distLengths, plan.headerLengths
    local literalCodes = ReversedCodes(literalLengths, 286)
    local distCodes = ReversedCodes(distLengths, 30)
    local headerCodes = ReversedCodes(headerLengths, 19)

    put(1, 1) -- the last block of its stream
    put(2, 2) -- with its own Huffman codes
    put(plan.literalCount - 257, 5)
    put(plan.distCount - 1, 5)
    put(plan.headerCount - 4, 4)
    for k = 1, plan.headerCount do
        put(headerLengths[CODE_LENGTH_ORDER[k] + 1], 3)
    end
    for k = 1, plan.headerSymbolCount do
        local symbol = plan.headerSymbols[k]
        put(headerCodes[symbol + 1], headerLengths[symbol + 1])
        if symbol == 17 then
            put(plan.headerExtra[k], 3)
        elseif symbol == 18 then
            put(plan.headerExtra[k], 7)
        end
    end

    for k = 1, plan.tokenCount do
        local symbol = symbols[k]
        if symbol < 256 then
            put(literalCodes[symbol + 1], literalLengths[symbol + 1])
        else
            local length = symbol - 256
            local code = lengthCode[length]
            put(literalCodes[code + 258], literalLengths[code + 258])
            local extra = LENGTH_EXTRA[code + 1]
            if extra > 0 then
                put(length - LENGTH_BASE[code + 1], extra)
            end
            local distance = distances[k]
            local distCode = DistCode(distance)
            put(distCodes[distCode + 1], distLengths[distCode + 1])
            extra = DIST_EXTRA[distCode + 1]
            if extra > 0 then
                put(distance - DIST_BASE[distCode + 1], extra)
            end
        end
    end
    put(literalCodes[END_OF_BLOCK + 1], literalLengths[END_OF_BLOCK + 1])
    if held > 0 then
        n = n + 1
        out[n] = buffer
    end
    return n
end

-- ============================================================================
-- Pack
-- ============================================================================

---Pack whole lines of text, from position start on, into one raw DEFLATE stream of at most maxBytes.
---A line ends at its "\n" (the last one at the end of the text). Returns nil when not even the first line
---fits; the caller then sends the text as it is.
---@param text string
---@param start number 1-based
---@param maxBytes number
---@return number[]|nil bytes the stream, one number per byte. The table is the packer's own and is written
---over by the next call: take the bytes out before packing again.
---@return number count how many bytes (the table may hold more, left from a longer chunk)
---@return number next the position after the last line packed
function Deflate.Pack(text, start, maxBytes)
    local size = #text
    if start > size or maxBytes < 16 then
        return nil, 0, start
    end
    local w = Work()
    local head, symbols, distances = w.head, w.symbols, w.distances
    local markTokens, markPositions = w.markTokens, w.markPositions

    local tokens, marks = 0, 0
    local position = start
    -- Where the line being read ends. No match runs past it, so every line ends on a token and a chunk can
    -- stop after any line; a match is at most a line long, which costs little since few lines pass 258 bytes.
    local lineEnd = find(text, "\n", position, true) or size
    -- A literal costs some 6 bits and a match some 16: enough to know when to stop and count properly.
    local roughBits, target = 0, maxBytes * 8 * 1.15

    ---Turn text into tokens until the rough size reaches the target or the text ends. Every line's end is
    ---marked: a chunk can stop there.
    local function Advance()
        while position <= size and roughBits < target do
            local length, distance = 0, 0
            if position + 2 <= size then
                local b1, b2, b3 = byte(text, position, position + 2)
                local slot = (b1 * 1024 + b2 * 32 + b3) % HASH_SIZE + 1
                local candidate = head[slot]
                head[slot] = position
                -- A candidate from an earlier chunk, or from text this chunk gave back, is no use here.
                if candidate >= start and candidate < position and position - candidate <= WINDOW then
                    local c1, c2, c3 = byte(text, candidate, candidate + 2)
                    if c1 == b1 and c2 == b2 and c3 == b3 then
                        local limit = lineEnd - position + 1
                        if limit > MAX_MATCH then limit = MAX_MATCH end
                        length = 3
                        while length < limit and byte(text, candidate + length) == byte(text, position + length) do
                            length = length + 1
                        end
                        if length > limit then length = 0 end
                        distance = position - candidate
                    end
                end
            end
            tokens = tokens + 1
            if length >= MIN_MATCH then
                symbols[tokens] = 256 + length
                distances[tokens] = distance
                position = position + length
                roughBits = roughBits + 16
            else
                symbols[tokens] = byte(text, position)
                distances[tokens] = 0
                position = position + 1
                roughBits = roughBits + 6
            end
            if position > lineEnd then
                marks = marks + 1
                markTokens[marks] = tokens
                markPositions[marks] = position
                lineEnd = find(text, "\n", position, true) or size
            end
        end
    end

    Advance()
    if marks == 0 then
        return nil, 0, start
    end

    local mark = marks
    local plan = Plan(symbols, distances, markTokens[mark])
    -- Room left and text left: take more, a few times.
    local rounds = 0
    while plan.bytes <= maxBytes * 0.94 and position <= size and rounds < MAX_GROW_ROUNDS do
        rounds = rounds + 1
        target = roughBits * (maxBytes / plan.bytes) * 1.03
        local before = marks
        Advance()
        if marks == before then
            break
        end
        mark = marks
        plan = Plan(symbols, distances, markTokens[mark])
    end
    -- Too big: back to an earlier line end, by how far over it is.
    while plan.bytes > maxBytes do
        local wanted = start + floor((markPositions[mark] - start) * (maxBytes / plan.bytes) * 0.98)
        local back = mark - 1
        while back >= 1 and markPositions[back] > wanted do
            back = back - 1
        end
        if back < 1 then
            -- Nothing that early: the first line alone, or nothing fits.
            if mark == 1 then
                return nil, 0, start
            end
            back = 1
        end
        mark = back
        plan = Plan(symbols, distances, markTokens[mark])
    end

    local count = Write(symbols, distances, plan, w.bytes)
    return w.bytes, count, markPositions[mark]
end
