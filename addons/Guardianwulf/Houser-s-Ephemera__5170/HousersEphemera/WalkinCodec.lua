-- Houser's Ephemera 1.1: the word packer for walk-in papers.
-- Squeezes a home's papers into as few bits as possible, so they fit in tiny furniture tilts.
-- An arithmetic coder driven by a fixed English model: common words from a frozen dictionary,
-- other words spelled letter by letter, repeated names fetched from a short "recent words" list.
-- Pure Lua 5.1 arithmetic (no bit library); every number stays below 2^53, so it is exact everywhere.
local HE = HousersEphemera
local C = {}
HE.WalkinCodec = C

---------------------------------------------------------------- arithmetic coder (32-bit, bit output)
local TOP, HALF, Q1, Q3 = 4294967296, 2147483648, 1073741824, 3221225472

local function newEncoder()
    return { low = 0, high = TOP - 1, pending = 0, bits = {} }
end
local function emit(e, b)
    local bits = e.bits
    bits[#bits + 1] = b
    for _ = 1, e.pending do bits[#bits + 1] = 1 - b end
    e.pending = 0
end
local function encode(e, cumLo, cumHi, total)
    local range = e.high - e.low + 1
    e.high = e.low + math.floor(range * cumHi / total) - 1
    e.low = e.low + math.floor(range * cumLo / total)
    while true do
        if e.high < HALF then emit(e, 0)
        elseif e.low >= HALF then emit(e, 1); e.low = e.low - HALF; e.high = e.high - HALF
        elseif e.low >= Q1 and e.high < Q3 then e.pending = e.pending + 1; e.low = e.low - Q1; e.high = e.high - Q1
        else break end
        e.low = e.low * 2; e.high = e.high * 2 + 1
    end
end
local function finish(e)
    e.pending = e.pending + 1
    if e.low < Q1 then emit(e, 0) else emit(e, 1) end
    return e.bits
end

local function newDecoder(bits)
    local d = { low = 0, high = TOP - 1, value = 0, bits = bits, pos = 1 }
    for _ = 1, 32 do d.value = d.value * 2 + (bits[d.pos] or 0); d.pos = d.pos + 1 end
    return d
end
local function target(d, total)
    local range = d.high - d.low + 1
    return math.floor(((d.value - d.low + 1) * total - 1) / range)
end
local function consume(d, cumLo, cumHi, total)
    local range = d.high - d.low + 1
    d.high = d.low + math.floor(range * cumHi / total) - 1
    d.low = d.low + math.floor(range * cumLo / total)
    while true do
        if d.high < HALF then
        elseif d.low >= HALF then d.low = d.low - HALF; d.high = d.high - HALF; d.value = d.value - HALF
        elseif d.low >= Q1 and d.high < Q3 then d.low = d.low - Q1; d.high = d.high - Q1; d.value = d.value - Q1
        else break end
        d.low = d.low * 2; d.high = d.high * 2 + 1
        d.value = d.value * 2 + (d.bits[d.pos] or 0); d.pos = d.pos + 1
    end
end

---------------------------------------------------------------- frequency tables
-- an adaptive table: counts start at the given priors and grow as symbols are used
local function newTable(priors)
    local t = { f = {}, total = 0, n = #priors }
    for i, v in ipairs(priors) do t.f[i] = v; t.total = t.total + v end
    return t
end
local function cumOf(t, s)
    local lo = 0
    for i = 1, s - 1 do lo = lo + t.f[i] end
    return lo, lo + t.f[s]
end
local function bump(t, s, inc)
    t.f[s] = t.f[s] + inc; t.total = t.total + inc
    if t.total > 60000 then
        t.total = 0
        for i = 1, t.n do t.f[i] = math.floor((t.f[i] + 1) / 2); t.total = t.total + t.f[i] end
    end
end
local function put(e, t, s, inc)
    local lo, hi = cumOf(t, s)
    encode(e, lo, hi, t.total)
    if inc then bump(t, s, inc) end
end
local function get(d, t, inc)
    local x = target(d, t.total)
    local lo, s = 0, 1
    while lo + t.f[s] <= x do lo = lo + t.f[s]; s = s + 1 end
    consume(d, lo, lo + t.f[s], t.total)
    if inc then bump(t, s, inc) end
    return s
end
-- a uniform choice among n (n <= 65536)
local function putUniform(e, k, n) encode(e, k - 1, k, n) end
local function getUniform(d, n)
    local x = target(d, n)
    consume(d, x, x + 1, n)
    return x + 1
end

---------------------------------------------------------------- the model
-- symbols of the "what comes next" table
local K_DICT, K_SPELL, K_REP, K_END = 1, 2, 3, 4
local CHARS = { " ", "\n" }                     -- then every printable non-letter, then "other byte"
for b = 33, 126 do
    local ch = string.char(b)
    if not ch:match("[A-Za-z]") then CHARS[#CHARS + 1] = ch end
end
local K_BYTE = 4 + #CHARS + 1
local CHARSYM = {}
for i, ch in ipairs(CHARS) do CHARSYM[ch] = 4 + i end
local NSYM = K_BYTE

-- contexts: 1 after a word, 2 after a space, 3 at the start or after a line break, 4 after other marks
local function priors(ctx)
    local p = {}
    for i = 1, NSYM do p[i] = 1 end
    local function set(sym, v) p[sym] = v end
    local function setc(ch, v) p[CHARSYM[ch]] = v end
    if ctx == 1 then
        setc(" ", 480); setc("\n", 40); setc(".", 96); setc(",", 88); setc("!", 24); setc("?", 24); setc("'", 40)
        setc(";", 24); setc(":", 12); setc("-", 12); setc("|", 24); setc("^", 8); set(K_END, 12)
    elseif ctx == 2 then
        set(K_DICT, 480); set(K_SPELL, 64); set(K_REP, 64); setc("\"", 3); setc("-", 12)
        for b = 48, 57 do setc(string.char(b), 8) end
    elseif ctx == 3 then
        set(K_DICT, 240); set(K_SPELL, 48); set(K_REP, 40); setc("\n", 48); setc("-", 16); setc("|", 16); set(K_END, 12)
        for b = 48, 57 do setc(string.char(b), 12) end
    else
        setc(" ", 240); setc("\n", 64); set(K_DICT, 40); set(K_SPELL, 16); set(K_REP, 16); setc(".", 24); set(K_END, 24)
        setc("|", 40); setc("^", 16); setc("=", 32)
        for b = 48, 57 do setc(string.char(b), 16) end
    end
    return p
end

local dict                 -- { words = {...}, index = {word = i}, cum = {...}, total }
local function loadDict()
    if dict then return dict end
    local src = HE.WALKIN_DICT1
    dict = { words = {}, index = {}, cum = { 0 }, letters = {} }
    for w in src.words:gmatch("%S+") do
        dict.words[#dict.words + 1] = w
        dict.index[w] = #dict.words
    end
    local total = 0
    for i = 1, #dict.words do
        total = total + math.max(1, math.floor(9000 / (i + 2)))
        dict.cum[i + 1] = total
    end
    dict.total = total
    for c = 1, 27 do
        local row = src.letters[c]
        local t = { f = {}, total = 0, n = 27 }
        for s = 1, 27 do t.f[s] = row[s]; t.total = t.total + row[s] end
        dict.letters[c] = t
    end
    return dict
end

local function newModel()
    local m = { next = {}, case = {}, rep = {} }
    for ctx = 1, 4 do m.next[ctx] = newTable(priors(ctx)) end
    m.case[1] = newTable({ 2, 30, 2, 1 })    -- sentence start: lower, Capital, UPPER, mixed
    m.case[2] = newTable({ 40, 6, 2, 1 })    -- mid-sentence
    m.mixed = newTable({ 1, 1 })
    return m
end

-- the "recent words" list: most recent first, at most 32
local REPMAX = 32
local function remember(m, w)
    for i, v in ipairs(m.rep) do if v == w then table.remove(m.rep, i) break end end
    table.insert(m.rep, 1, w)
    if #m.rep > REPMAX then m.rep[#m.rep] = nil end
end

local LOG2 = math.log(2)
local function dictCost(D, i) return math.log(D.total / (D.cum[i + 1] - D.cum[i])) / LOG2 end

-- split text into words (runs of letters) and single other bytes
local function tokens(text)
    local out, i, n = {}, 1, #text
    while i <= n do
        local s, e = text:find("^[A-Za-z]+", i)
        if s then out[#out + 1] = { word = text:sub(s, e) }; i = e + 1
        else out[#out + 1] = { ch = text:sub(i, i) }; i = i + 1 end
    end
    return out
end

local function caseOf(w)
    if w == w:lower() then return 1 end
    if w:sub(1, 1) == w:sub(1, 1):upper() and w:sub(2) == w:sub(2):lower() then return 2 end
    if #w > 1 and w == w:upper() then return 3 end
    return 4
end

---------------------------------------------------------------- pack / unpack
function C.Pack(text)
    local D = loadDict()
    local m, e = newModel(), newEncoder()
    local ctx, sentence = 3, true
    for _, tk in ipairs(tokens(text)) do
        local nt = m.next[ctx]
        if tk.word then
            local w = tk.word
            local lw = w:lower()
            local rep, di
            for i, v in ipairs(m.rep) do if v == lw then rep = i break end end
            di = D.index[lw]
            local kind
            if rep and (not di or math.log(#m.rep) / LOG2 + 0.5 < dictCost(D, di)) then kind = K_REP
            elseif di then kind = K_DICT else kind = K_SPELL end
            put(e, nt, kind, 24)
            if kind == K_REP then putUniform(e, rep, #m.rep)
            elseif kind == K_DICT then encode(e, D.cum[di], D.cum[di + 1], D.total)
            else
                local prev = 1
                for k = 1, #lw do
                    local s = lw:byte(k) - 96
                    put(e, D.letters[prev], s); prev = s + 1
                end
                put(e, D.letters[prev], 27)
            end
            local cs = caseOf(w)
            put(e, m.case[sentence and 1 or 2], cs, 24)
            if cs == 4 then
                for k = 1, #w do local c = w:sub(k, k); put(e, m.mixed, c == c:upper() and 2 or 1, 8) end
            end
            remember(m, lw)
            ctx, sentence = 1, false
        else
            local ch = tk.ch
            local sym = CHARSYM[ch]
            if sym then put(e, nt, sym, 24)
            else put(e, nt, K_BYTE, 24); putUniform(e, ch:byte() + 1, 256) end
            if ch == " " then ctx = 2
            elseif ch == "\n" then ctx = 3; sentence = true
            else ctx = 4; if ch == "." or ch == "!" or ch == "?" or ch == "|" or ch == "^" then sentence = true end end
        end
    end
    put(e, m.next[ctx], K_END)
    return finish(e)
end

function C.Unpack(bits, maxLen)
    local D = loadDict()
    local m, d = newModel(), newDecoder(bits)
    local ctx, sentence = 3, true
    local out, len = {}, 0
    maxLen = maxLen or 20000
    while len < maxLen do
        local nt = m.next[ctx]
        local sym = get(d, nt, 24)
        if sym == K_END then return table.concat(out) end
        if sym <= K_REP then
            local lw
            if sym == K_REP then
                if #m.rep == 0 then return nil end
                lw = m.rep[getUniform(d, #m.rep)]
            elseif sym == K_DICT then
                local x = target(d, D.total)
                local lo, hi = 1, #D.words          -- find i with cum[i] <= x < cum[i+1]
                while lo < hi do
                    local mid = math.floor((lo + hi + 1) / 2)
                    if D.cum[mid] <= x then lo = mid else hi = mid - 1 end
                end
                consume(d, D.cum[lo], D.cum[lo + 1], D.total)
                lw = D.words[lo]
            else
                local t, prev = {}, 1
                while true do
                    local s = get(d, D.letters[prev])
                    if s == 27 then break end
                    t[#t + 1] = string.char(96 + s); prev = s + 1
                    if #t > 60 then return nil end
                end
                lw = table.concat(t)
                if lw == "" then return nil end
            end
            local cs = get(d, m.case[sentence and 1 or 2], 24)
            local w = lw
            if cs == 2 then w = lw:sub(1, 1):upper() .. lw:sub(2)
            elseif cs == 3 then w = lw:upper()
            elseif cs == 4 then
                local t = {}
                for k = 1, #lw do local c = lw:sub(k, k); t[k] = get(d, m.mixed, 8) == 2 and c:upper() or c end
                w = table.concat(t)
            end
            remember(m, lw)
            out[#out + 1] = w; len = len + #w
            ctx, sentence = 1, false
        else
            local ch
            if sym == K_BYTE then ch = string.char(getUniform(d, 256) - 1) else ch = CHARS[sym - 4] end
            out[#out + 1] = ch; len = len + 1
            if ch == " " then ctx = 2
            elseif ch == "\n" then ctx = 3; sentence = true
            else ctx = 4; if ch == "." or ch == "!" or ch == "?" or ch == "|" or ch == "^" then sentence = true end end
        end
    end
    return nil
end
