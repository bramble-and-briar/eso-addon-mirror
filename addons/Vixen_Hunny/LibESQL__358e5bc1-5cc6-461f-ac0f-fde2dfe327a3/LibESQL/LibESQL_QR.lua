-- LibESQL QR codes: a pure Lua 5.1 QR code encoder (byte mode, versions 1-40,
-- error correction L/M/Q/H, automatic mask choice), plus helpers to split long
-- text over several codes and to turn a code into rectangles for drawing.
--
-- Consoles can't write files or use the clipboard, so a QR code on screen is the
-- one way to get data out of the game: scan it with a phone.
--
--   local qr = LibESQL.QR.Encode("hello")      -- qr.size, qr:IsDark(x, y)
--   local parts = LibESQL.QR.Split(csvText, { name = "abilities", format = "csv" })
--   for _, r in ipairs(LibESQL.QR.Rects(qr)) do ... r.x, r.y, r.w, r.h ... end
--
-- Follows ISO/IEC 18004; tables as in Project Nayuki's QR Code generator (MIT).

local E = LibESQL
local floor, ceil, abs, min, max = math.floor, math.ceil, math.abs, math.min, math.max
local byte, sub, format = string.byte, string.sub, string.format

local QR = {}
E.QR = QR

---------------------------------------------------------------------------
-- small integer helpers (Lua 5.1 has no bit operators)

local XOR4 = {}
for a = 0, 15 do
    XOR4[a] = {}
    for b = 0, 15 do
        local r, bit, x, y = 0, 1, a, b
        for _ = 1, 4 do
            if x % 2 ~= y % 2 then r = r + bit end
            x, y, bit = floor(x / 2), floor(y / 2), bit * 2
        end
        XOR4[a][b] = r
    end
end

-- xor of two numbers 0..65535
local function bxor(a, b)
    local r, mul = 0, 1
    while a > 0 or b > 0 do
        r = r + XOR4[a % 16][b % 16] * mul
        a, b, mul = floor(a / 16), floor(b / 16), mul * 16
    end
    return r
end

local function getBit(x, i)
    return floor(x / 2 ^ i) % 2 == 1
end

-- GF(256) with the QR polynomial 0x11D
local EXP, LOG = {}, {}
do
    local x = 1
    for i = 0, 254 do
        EXP[i] = x
        LOG[x] = i
        x = x * 2
        if x >= 256 then x = bxor(x, 0x11D) end
    end
    for i = 255, 511 do EXP[i] = EXP[i - 255] end
end

local function gfMul(a, b)
    if a == 0 or b == 0 then return 0 end
    return EXP[LOG[a] + LOG[b]]
end

---------------------------------------------------------------------------
-- tables, indexed [level][version]

local LEVELS = { L = 1, M = 2, Q = 3, H = 4 }
local LEVEL_NAMES = { "L", "M", "Q", "H" }
local FORMAT_BITS = { 1, 0, 3, 2 } -- L M Q H

local ECC_PER_BLOCK = {
    { 7, 10, 15, 20, 26, 18, 20, 24, 30, 18, 20, 24, 26, 30, 22, 24, 28, 30, 28, 28, 28, 28, 30, 30, 26, 28, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30 },
    { 10, 16, 26, 18, 24, 16, 18, 22, 22, 26, 30, 22, 22, 24, 24, 28, 28, 26, 26, 26, 26, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28 },
    { 13, 22, 18, 26, 18, 24, 18, 22, 20, 24, 28, 26, 24, 20, 30, 24, 28, 28, 26, 30, 28, 30, 30, 30, 30, 28, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30 },
    { 17, 28, 22, 16, 22, 28, 26, 26, 24, 28, 24, 28, 22, 24, 24, 30, 28, 28, 26, 28, 30, 24, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30 },
}
local NUM_BLOCKS = {
    { 1, 1, 1, 1, 1, 2, 2, 2, 2, 4, 4, 4, 4, 4, 6, 6, 6, 6, 7, 8, 8, 9, 9, 10, 12, 12, 12, 13, 14, 15, 16, 17, 18, 19, 19, 20, 21, 22, 24, 25 },
    { 1, 1, 1, 2, 2, 4, 4, 4, 5, 5, 5, 8, 9, 9, 10, 10, 11, 13, 14, 16, 17, 17, 18, 20, 21, 23, 25, 26, 28, 29, 31, 33, 35, 37, 38, 40, 43, 45, 47, 49 },
    { 1, 1, 2, 2, 4, 4, 6, 6, 8, 8, 8, 10, 12, 16, 12, 17, 16, 18, 21, 20, 23, 23, 25, 27, 29, 34, 34, 35, 38, 40, 43, 45, 48, 51, 53, 56, 59, 62, 65, 68 },
    { 1, 1, 2, 4, 4, 4, 5, 6, 8, 8, 11, 11, 16, 16, 18, 16, 19, 21, 25, 25, 25, 34, 30, 32, 35, 37, 40, 42, 45, 48, 51, 54, 57, 60, 63, 66, 70, 74, 77, 81 },
}

local function numRawDataModules(ver)
    local result = (16 * ver + 128) * ver + 64
    if ver >= 2 then
        local numAlign = floor(ver / 7) + 2
        result = result - ((25 * numAlign - 10) * numAlign - 55)
        if ver >= 7 then result = result - 36 end
    end
    return result
end

local function numDataCodewords(ver, lvl)
    return floor(numRawDataModules(ver) / 8) - ECC_PER_BLOCK[lvl][ver] * NUM_BLOCKS[lvl][ver]
end

local function charCountBits(ver)
    return ver <= 9 and 8 or 16
end

local function levelIndex(level)
    local lvl = LEVELS[tostring(level or "M"):upper()]
    if not lvl then error("LibESQL.QR: error correction must be L, M, Q or H", 3) end
    return lvl
end

-- the most bytes a code of this version and level holds
function QR.MaxBytes(version, level)
    local lvl = levelIndex(level)
    version = floor(tonumber(version) or 40)
    if version < 1 or version > 40 then return 0 end
    return floor((numDataCodewords(version, lvl) * 8 - 4 - charCountBits(version)) / 8)
end

-- modules per side for a version
function QR.Size(version)
    return version * 4 + 17
end

---------------------------------------------------------------------------
-- Reed-Solomon

local DIVISORS = {}
local function rsDivisor(degree)
    local d = DIVISORS[degree]
    if d then return d end
    d = {}
    for i = 1, degree - 1 do d[i] = 0 end
    d[degree] = 1
    local root = 1
    for _ = 1, degree do
        for j = 1, degree do
            d[j] = gfMul(d[j], root)
            if j < degree then d[j] = bxor(d[j], d[j + 1]) end
        end
        root = gfMul(root, 2)
    end
    DIVISORS[degree] = d
    return d
end

local function rsRemainder(data, first, last, divisor)
    local n = #divisor
    local r = {}
    for i = 1, n do r[i] = 0 end
    for k = first, last do
        local factor = bxor(data[k], r[1])
        for i = 1, n - 1 do r[i] = r[i + 1] end
        r[n] = 0
        if factor ~= 0 then
            local lf = LOG[factor]
            for i = 1, n do
                local dv = divisor[i]
                if dv ~= 0 then r[i] = bxor(r[i], EXP[LOG[dv] + lf]) end
            end
        end
    end
    return r
end

local function addEccAndInterleave(data, ver, lvl)
    local numBlocks = NUM_BLOCKS[lvl][ver]
    local eccLen = ECC_PER_BLOCK[lvl][ver]
    local rawCodewords = floor(numRawDataModules(ver) / 8)
    local numShort = numBlocks - rawCodewords % numBlocks
    local shortLen = floor(rawCodewords / numBlocks)
    local divisor = rsDivisor(eccLen)

    local blocks, k = {}, 1
    for i = 0, numBlocks - 1 do
        local datLen = shortLen - eccLen + (i < numShort and 0 or 1)
        local block = {}
        for j = 1, datLen do block[j] = data[k + j - 1] end
        local ecc = rsRemainder(data, k, k + datLen - 1, divisor)
        k = k + datLen
        if i < numShort then block[#block + 1] = false end -- padding slot
        for j = 1, eccLen do block[#block + 1] = ecc[j] end
        blocks[i + 1] = block
    end

    local result = {}
    local skip = shortLen - eccLen + 1 -- 1-based index of the padding slot
    for i = 1, shortLen + 1 do
        for j = 1, numBlocks do
            if i ~= skip or j > numShort then
                result[#result + 1] = blocks[j][i]
            end
        end
    end
    return result
end

---------------------------------------------------------------------------
-- the module grid

local function alignmentPositions(ver)
    if ver == 1 then return {} end
    local size = ver * 4 + 17
    local numAlign = floor(ver / 7) + 2
    local step = floor((ver * 8 + numAlign * 3 + 5) / (numAlign * 4 - 4)) * 2
    local result = { 6 }
    local pos = size - 7
    for _ = 1, numAlign - 1 do
        table.insert(result, 2, pos)
        pos = pos - step
    end
    return result
end

local Grid = {}
Grid.__index = Grid

local function newGrid(ver)
    local size = ver * 4 + 17
    local g = setmetatable({ size = size, version = ver, modules = {}, fn = {} }, Grid)
    for i = 1, size * size do
        g.modules[i] = false
        g.fn[i] = false
    end
    return g
end

function Grid:SetFunction(x, y, dark)
    local i = y * self.size + x + 1
    self.modules[i] = dark
    self.fn[i] = true
end

function Grid:DrawFinder(cx, cy)
    local size = self.size
    for dy = -4, 4 do
        for dx = -4, 4 do
            local x, y = cx + dx, cy + dy
            if x >= 0 and x < size and y >= 0 and y < size then
                local d = max(abs(dx), abs(dy))
                self:SetFunction(x, y, d ~= 2 and d ~= 4)
            end
        end
    end
end

function Grid:DrawAlignment(cx, cy)
    for dy = -2, 2 do
        for dx = -2, 2 do
            self:SetFunction(cx + dx, cy + dy, max(abs(dx), abs(dy)) ~= 1)
        end
    end
end

function Grid:DrawFormat(lvl, mask)
    local data = FORMAT_BITS[lvl] * 8 + mask
    local rem = data
    for _ = 1, 10 do
        rem = bxor(rem * 2, floor(rem / 512) * 0x537)
    end
    local bits = bxor(data * 1024 + rem, 0x5412)
    local size = self.size
    for i = 0, 5 do self:SetFunction(8, i, getBit(bits, i)) end
    self:SetFunction(8, 7, getBit(bits, 6))
    self:SetFunction(8, 8, getBit(bits, 7))
    self:SetFunction(7, 8, getBit(bits, 8))
    for i = 9, 14 do self:SetFunction(14 - i, 8, getBit(bits, i)) end
    for i = 0, 7 do self:SetFunction(size - 1 - i, 8, getBit(bits, i)) end
    for i = 8, 14 do self:SetFunction(8, size - 15 + i, getBit(bits, i)) end
    self:SetFunction(8, size - 8, true)
end

function Grid:DrawVersion()
    local ver = self.version
    if ver < 7 then return end
    local rem = ver
    for _ = 1, 12 do
        rem = bxor(rem * 2, floor(rem / 2048) * 0x1F25)
    end
    local bits = ver * 4096 + rem
    local size = self.size
    for i = 0, 17 do
        local bit = getBit(bits, i)
        local a, b = size - 11 + i % 3, floor(i / 3)
        self:SetFunction(a, b, bit)
        self:SetFunction(b, a, bit)
    end
end

function Grid:DrawFunctionPatterns(lvl)
    local size = self.size
    for i = 0, size - 1 do
        self:SetFunction(6, i, i % 2 == 0)
        self:SetFunction(i, 6, i % 2 == 0)
    end
    self:DrawFinder(3, 3)
    self:DrawFinder(size - 4, 3)
    self:DrawFinder(3, size - 4)
    local pos = alignmentPositions(self.version)
    local n = #pos
    for i = 1, n do
        for j = 1, n do
            if not ((i == 1 and j == 1) or (i == 1 and j == n) or (i == n and j == 1)) then
                self:DrawAlignment(pos[i], pos[j])
            end
        end
    end
    self:DrawFormat(lvl, 0) -- placeholder, redrawn after masking
    self:DrawVersion()
end

function Grid:DrawCodewords(codewords)
    local size, modules, fn = self.size, self.modules, self.fn
    local total = #codewords * 8
    local i = 0
    local right = size - 1
    while right >= 1 do
        if right == 6 then right = 5 end
        local upward = floor((right + 1) / 2) % 2 == 0
        for vert = 0, size - 1 do
            local y = upward and (size - 1 - vert) or vert
            for j = 0, 1 do
                local x = right - j
                local idx = y * size + x + 1
                if not fn[idx] and i < total then
                    local cw = codewords[floor(i / 8) + 1]
                    modules[idx] = getBit(cw, 7 - i % 8)
                    i = i + 1
                end
            end
        end
        right = right - 2
    end
end

local MASKS = {
    [0] = function(x, y) return (x + y) % 2 == 0 end,
    function(x, y) return y % 2 == 0 end,
    function(x, y) return x % 3 == 0 end,
    function(x, y) return (x + y) % 3 == 0 end,
    function(x, y) return (floor(x / 3) + floor(y / 2)) % 2 == 0 end,
    function(x, y) return x * y % 2 + x * y % 3 == 0 end,
    function(x, y) return (x * y % 2 + x * y % 3) % 2 == 0 end,
    function(x, y) return ((x + y) % 2 + x * y % 3) % 2 == 0 end,
}

-- flips every data module the mask selects (applying twice undoes it)
function Grid:ApplyMask(mask)
    local f = MASKS[mask]
    local size, modules, fn = self.size, self.modules, self.fn
    for y = 0, size - 1 do
        local row = y * size + 1
        for x = 0, size - 1 do
            local idx = row + x
            if not fn[idx] and f(x, y) then modules[idx] = not modules[idx] end
        end
    end
end

-- the standard penalty score: lower scans better
local LINE = {}
local function linePenalty(get, size)
    local score = 0
    local line = LINE
    for a = 0, size - 1 do
        -- runs of 5+ of the same colour
        local runColor, runLen = get(a, 0), 1
        for b = 1, size - 1 do
            local c = get(a, b)
            if c == runColor then
                runLen = runLen + 1
                if runLen == 5 then score = score + 3 elseif runLen > 5 then score = score + 1 end
            else
                runColor, runLen = c, 1
            end
        end
        -- finder-like dark:light:dark*3:light:dark with 4 light on one side;
        -- outside the code counts as light. line[k + 5] is module k.
        for k = 1, 4 do line[k] = false; line[size + 4 + k] = false end
        for b = 0, size - 1 do line[b + 5] = get(a, b) end
        for s = 5, size - 2 do
            if line[s] and not line[s + 1] and line[s + 2] and line[s + 3] and line[s + 4]
                and not line[s + 5] and line[s + 6] then
                local before = s >= 5 and not line[s - 1] and not line[s - 2] and not line[s - 3] and not line[s - 4]
                local after = not line[s + 7] and not line[s + 8] and not line[s + 9] and not line[s + 10]
                if before or after then score = score + 40 end
            end
        end
    end
    return score
end

function Grid:Penalty()
    local size, m = self.size, self.modules
    local function row(a, b) return m[a * size + b + 1] end
    local function col(a, b) return m[b * size + a + 1] end
    local score = linePenalty(row, size) + linePenalty(col, size)
    local dark = 0
    for y = 0, size - 1 do
        local r = y * size + 1
        for x = 0, size - 1 do
            local c = m[r + x]
            if c then dark = dark + 1 end
            if x < size - 1 and y < size - 1 then
                if c == m[r + x + 1] and c == m[r + x + size] and c == m[r + x + size + 1] then
                    score = score + 3
                end
            end
        end
    end
    local total = size * size
    local k = ceil(abs(dark * 20 - total * 10) / total) - 1
    return score + max(k, 0) * 10
end

---------------------------------------------------------------------------
-- public: encoding

local Code = {}
Code.__index = Code

-- true when the module at column x, row y (0-based) is dark
function Code:IsDark(x, y)
    if x < 0 or y < 0 or x >= self.size or y >= self.size then return false end
    return self.modules[y * self.size + x + 1]
end

-- the code as text, two characters per module (for chat or debugging)
function Code:ToText(dark, light, quiet)
    dark, light, quiet = dark or "##", light or "  ", quiet or 2
    local lines = {}
    for y = -quiet, self.size - 1 + quiet do
        local parts = {}
        for x = -quiet, self.size - 1 + quiet do
            parts[#parts + 1] = self:IsDark(x, y) and dark or light
        end
        lines[#lines + 1] = table.concat(parts)
    end
    return table.concat(lines, "\n")
end

-- Encode(text [, opts]) -> code, or nil and an error
-- opts.level "L" | "M" (default) | "Q" | "H"; opts.minVersion, opts.maxVersion (1-40);
-- opts.mask 0-7 (default: best); opts.boost (default true) raises the level when it fits
function QR.Encode(text, opts)
    opts = opts or {}
    text = tostring(text or "")
    local lvl = levelIndex(opts.level)
    local minV = max(1, floor(tonumber(opts.minVersion) or 1))
    local maxV = min(40, floor(tonumber(opts.maxVersion) or 40))
    local n = #text

    local ver
    for v = minV, maxV do
        if n <= QR.MaxBytes(v, LEVEL_NAMES[lvl]) and (v > 9 or n < 256) then
            ver = v
            break
        end
    end
    if not ver then
        return nil, format("%d bytes don't fit in one QR code up to version %d (level %s holds %d)",
            n, maxV, LEVEL_NAMES[lvl], QR.MaxBytes(maxV, LEVEL_NAMES[lvl]))
    end
    if opts.boost ~= false then
        for l = lvl + 1, 4 do
            if n <= QR.MaxBytes(ver, LEVEL_NAMES[l]) then lvl = l end
        end
    end

    -- bit stream: mode 0100, count, bytes, terminator, padding
    local capacity = numDataCodewords(ver, lvl)
    local bits = {}
    local function put(value, len)
        for i = len - 1, 0, -1 do bits[#bits + 1] = getBit(value, i) and 1 or 0 end
    end
    put(4, 4)
    put(n, charCountBits(ver))
    for i = 1, n do put(byte(text, i), 8) end
    local capBits = capacity * 8
    put(0, min(4, capBits - #bits))
    put(0, (8 - #bits % 8) % 8)
    local data = {}
    for i = 1, #bits, 8 do
        local v = 0
        for j = 0, 7 do v = v * 2 + bits[i + j] end
        data[#data + 1] = v
    end
    local pad = 0xEC
    while #data < capacity do
        data[#data + 1] = pad
        pad = (pad == 0xEC) and 0x11 or 0xEC
    end

    local grid = newGrid(ver)
    grid:DrawFunctionPatterns(lvl)
    grid:DrawCodewords(addEccAndInterleave(data, ver, lvl))

    local mask = opts.mask and floor(tonumber(opts.mask)) or nil
    if not mask or mask < 0 or mask > 7 then
        local best, bestScore = 0, nil
        for m = 0, 7 do
            grid:ApplyMask(m)
            grid:DrawFormat(lvl, m)
            local s = grid:Penalty()
            if not bestScore or s < bestScore then best, bestScore = m, s end
            grid:ApplyMask(m)
        end
        mask = best
    end
    grid:ApplyMask(mask)
    grid:DrawFormat(lvl, mask)

    return setmetatable({
        size = grid.size,
        version = ver,
        level = LEVEL_NAMES[lvl],
        mask = mask,
        bytes = n,
        modules = grid.modules,
    }, Code)
end

---------------------------------------------------------------------------
-- public: drawing

-- Rects(code) -> list of { x, y, w, h } (in modules) covering every dark module.
-- Few rectangles means few textures to draw.
function QR.Rects(code)
    local size, m = code.size, code.modules
    local used = {}
    local rects = {}
    for y = 0, size - 1 do
        for x = 0, size - 1 do
            local idx = y * size + x + 1
            if m[idx] and not used[idx] then
                local w = 1
                while x + w < size and m[idx + w] and not used[idx + w] do w = w + 1 end
                local h = 1
                while y + h < size do
                    local base = (y + h) * size + x + 1
                    local ok = true
                    for k = 0, w - 1 do
                        if not m[base + k] or used[base + k] then ok = false break end
                    end
                    if not ok then break end
                    h = h + 1
                end
                for dy = 0, h - 1 do
                    local base = (y + dy) * size + x + 1
                    for k = 0, w - 1 do used[base + k] = true end
                end
                rects[#rects + 1] = { x = x, y = y, w = w, h = h }
            end
        end
    end
    return rects
end

---------------------------------------------------------------------------
-- public: long text over several codes
--
-- A text that fits in one code is returned as it is, so any phone camera reads it.
-- Otherwise every part starts with a line
--   ESQL|1|<id>|<part>|<total>|<format>|<name>[|deflate]
-- followed by that part's bytes. Join the parts' bytes in order; with "deflate"
-- the joined bytes are raw DEFLATE (RFC 1951) of the text, so unpack them.
-- ESQL/tools/qr_receiver.html does both. Without compression, parts never
-- split a UTF-8 character.

QR.HEADER = "ESQL"
QR.PROTOCOL = 1

local function cleanField(s)
    return (tostring(s or ""):gsub("[|\r\n]", "_"))
end

local function partHeader(id, part, total, fmt, name, enc)
    return format("%s|%d|%s|%d|%d|%s|%s%s\n", QR.HEADER, QR.PROTOCOL, id, part, total, fmt, name,
        enc and ("|" .. enc) or "")
end

-- back off so a cut never lands inside a UTF-8 character
local function utf8Cut(text, first, last)
    if last >= #text then return #text end
    while last > first do
        local b = byte(text, last + 1)
        if not b or b < 0x80 or b >= 0xC0 then break end
        last = last - 1
    end
    return last
end

-- Split(text [, opts]) -> list of part strings, plus info { compressed, bytes, packedBytes }
-- opts.level, opts.maxVersion (default 25): the biggest code to use
-- opts.compress = true packs the text with DEFLATE first (far fewer parts; needs the receiver)
-- opts.format ("csv", "json", "tsv", "sql", "txt"), opts.name, opts.id
-- opts.header = true forces the header line even for a single part
function QR.Split(text, opts)
    opts = opts or {}
    text = tostring(text or "")
    local level = opts.level or "M"
    local maxV = min(40, max(1, floor(tonumber(opts.maxVersion) or 25)))
    local cap = QR.MaxBytes(maxV, level)
    local info = { compressed = false, bytes = #text, packedBytes = #text }
    if #text <= cap and not opts.header then return { text }, info end

    local data, enc = text, nil
    if opts.compress and E.Deflate then
        local packed = E.Deflate(text)
        if #packed < #text then
            data, enc = packed, "deflate"
            info.compressed, info.packedBytes = true, #packed
        end
    end
    local cut = enc and function(_, _, last) return min(last, #data) end or utf8Cut

    local fmt = cleanField(opts.format or "txt")
    local name = cleanField(opts.name or "esql")
    local id = cleanField(opts.id or format("%04x", floor((GetGameTimeMilliseconds and GetGameTimeMilliseconds() or os.time()) % 65536)))
    -- the header's length depends on how many parts there are
    local total = 1
    for _ = 1, 4 do
        local room = cap - #partHeader(id, total, total, fmt, name, enc)
        if room < 16 then error("LibESQL.QR.Split: maxVersion is too small", 2) end
        local count, pos = 0, 1
        while pos <= #data do
            pos = cut(data, pos, pos + room - 1) + 1
            count = count + 1
        end
        if count == total then break end
        total = max(count, 1)
    end
    local room = cap - #partHeader(id, total, total, fmt, name, enc)
    local parts, pos = {}, 1
    repeat
        local last = cut(data, pos, pos + room - 1)
        parts[#parts + 1] = sub(data, pos, last)
        pos = last + 1
    until pos > #data
    for i = 1, #parts do
        parts[i] = partHeader(id, i, #parts, fmt, name, enc) .. parts[i]
    end
    return parts, info
end
