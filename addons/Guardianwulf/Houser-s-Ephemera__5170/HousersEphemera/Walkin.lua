-- Houser's Ephemera 1.1: walk-in papers.
-- The owner's own small decor carries the words of the home's papers in tilts too small to see
-- (at most 128 steps of 65536 per turn, about 0.7 degrees, on each axis), so visitors read them with no code.
--
-- How a visitor finds the words: owner and visitor list the home's pieces in the same order (proven Dec 6
-- 2026: same IDs, same order, "Fingerprint 36a883c0 (776 pieces)" on both screens) and keep only the same
-- "carrier" pieces: small decor that isn't a paper, a structure, a mount, a pet, a service or on a path.
-- That rule never looks at rotation, so it comes out the same for everyone. Each carrier holds 19 bits:
-- three axes, each read as its step mod 256 in levels 3 apart (so a one-step slip still reads right).
local HE = HousersEphemera
local W = {}
HE.Walkin = W

local STEP = 2 * math.pi / 65536
local MAGIC = { 1, 0, 1, 1, 0, 0, 1 }      -- 7 bits that say "walk-in papers start here"
local STUBGEN = 131                        -- 1.3.1: lists of "won't turn" pieces made before this are forgotten
local VERSION = 4                          -- 3 bits. 2 = 1.1 (small decor, 19 bits each); 3 = 1.2 (size-aware, every size)
                                           -- 4 = 1.2.1: as 3, but linked furniture (parent or child) never carries words
local MAXLEN = 131071                      -- 17-bit length
local SMALL = 1.5                          -- 1.1 (version 2) used only pieces up to this size, in metres
local ROLL_SKIP = 30                       -- version 2: roll level 30 (= step 90) is the paper mark
-- 1.2 (version 3): how far a piece's far edge may move, by edge code (the gentlest that fits is used)
local EDGES = { 0.005, 0.01, 0.02 }        -- metres: 0.5 cm, 1 cm, 2 cm
local MAXNUDGE = 512                       -- steps (2.8 degrees): even the tiniest piece never tilts more

-- category IDs never used as carriers (Structures, Mounts, Non-Combat Pets, Services); the game's own numbers,
-- the same in every language
W.EXCLUDE_CATS = { [13] = "Structures", [16] = "Mounts", [25] = "Services", [33] = "Non-Combat Pets" }   -- read in game Dec 6 2026

local function say(msg) d("|c9fd6ff[Ephemera]|r " .. msg) end
local function steps(a) return zo_round((a or 0) / STEP) end
local function canEdit()
    return IsOwnerOfCurrentHouse() or HasAnyEditingPermissionsForCurrentHouse()
end
local LOG2 = math.log(2)

-- would a piece turned like this read as a paper mark? (same test as HE.ReadMark in the main file)
local function near1(a, b) local dd = (a - b) % 256; return dd <= 1 or dd >= 255 end
function W.LooksLikeMark(p, y, r)
    if not near1(steps(r) % 256, 90) then return false end
    local rp = steps(p) % 256
    local n = zo_round(rp / 3)
    if n < 1 or n > 85 or math.abs(rp - 3 * n) > 1 then return false end
    return near1(steps(y) % 256, (n * 37 + 11) % 256)
end

---------------------------------------------------------------- which pieces carry words
-- One pass over the home: every piece that may carry words, with its longest side. Never looks at rotation
-- (except to leave paper marks alone), so owner and visitor get the same list.
local function survey()
    local out = {}
    local id = GetNextPlacedHousingFurnitureId()
    while id do
        if not HE.ReadMark(id) then
            local _, _, dataId = GetPlacedHousingFurnitureInfo(id)
            if dataId and dataId ~= 0 then
                local cat = GetFurnitureDataInfo(dataId)
                local onPath = HousingEditorGetNumPathNodesForFurniture(id) > 0
                if not (cat and W.EXCLUDE_CATS[cat]) and not onPath then
                    local x1, y1, z1, x2, y2, z2 = HousingEditorGetFurnitureLocalBounds(id)
                    if x1 then
                        local longest = math.max(x2 - x1, y2 - y1, z2 - z1)
                        local thinnest = math.min(x2 - x1, y2 - y1, z2 - z1)
                        -- flat pieces (rugs, carpets, paintings, plates, papers): any tilt pushes one edge into the
                        -- floor or wall and lifts the other, so they never carry words in 1.2 (user, Dec 8 19:59: a
                        -- rug at Lucky Cat no longer sat flush; judges look for floaters)
                        local flat = thinnest < 0.03 or thinnest < 0.08 * longest
                        if longest > 0.02 then out[#out + 1] = { id = id, L = longest, flat = flat, linked = HE.IsLinked(id) } end
                    end
                end
            end
        end
        id = GetNextPlacedHousingFurnitureId(id)
    end
    return out
end

-- the carriers for one scheme: { ver = 2 } (1.1) or { ver = 3, edge = 1..3 } (1.2)
-- each entry: { id, levels, m (modulus), nudge (largest move, steps), bits }
function W.Carriers(scheme, all)
    scheme = scheme or { ver = VERSION, edge = 3 }
    all = all or survey()
    local list = {}
    for _, p in ipairs(all) do
        if scheme.ver == 2 then
            if p.L <= SMALL then list[#list + 1] = { id = p.id, levels = 85, m = 256, nudge = 128, bits = 19, v2 = true } end
        else
            local n = math.min(MAXNUDGE, math.floor(EDGES[scheme.edge] / (p.L / 2) / STEP))
            local levels = math.floor(2 * n / 3)
            if levels >= 2 and not p.flat and not (scheme.ver >= 4 and p.linked) then
                local bits = math.floor(3 * math.log(levels) / LOG2 + 1e-9)
                list[#list + 1] = { id = p.id, levels = levels, m = 3 * levels, nudge = math.floor(3 * levels / 2), bits = bits }
            end
        end
    end
    return list
end
W.Survey = survey

---------------------------------------------------------------- one piece
-- version 2 (1.1): 19 bits, mod 256
local function level2(a)
    local s = steps(a) % 256
    if s >= 254 then return s == 255 and 0 or nil end
    local L = zo_round(s / 3)
    if math.abs(s - 3 * L) > 1 or L > 84 then return nil end
    return L
end
-- version 3 (1.2): levels 3 steps apart in a modulus of 3 x levels
local function level3(a, e)
    local s = steps(a) % e.m
    local L = zo_round(s / 3)
    if math.abs(s - 3 * L) > 1 then return nil end
    return L % e.levels
end
local function toward(a, L, m)       -- the closest angle to a whose level is L
    local s = steps(a)
    local delta = (3 * L - s) % m
    if delta > m / 2 then delta = delta - m end
    return (s + delta) * STEP
end

function W.ReadPiece(e)
    local p, y, r = HousingEditorGetFurnitureOrientation(e.id)
    if not p then return nil end
    if e.v2 then
        local a, b, c = level2(p), level2(y), level2(r)
        if not (a and b and c) or c == ROLL_SKIP then return nil end
        if c > ROLL_SKIP then c = c - 1 end
        local v = a + b * 85 + c * 7225
        if v >= 524288 then return nil end
        return v
    end
    local a, b, c = level3(p, e), level3(y, e), level3(r, e)
    if not (a and b and c) then return nil end
    local v = a + b * e.levels + c * e.levels * e.levels
    if v >= 2 ^ e.bits then return nil end
    return v
end

-- where the piece goes to carry value v, measured from its true rotation (base) so nudges never pile up
function W.TargetOf(e, v, base)
    local p, y, r = HousingEditorGetFurnitureOrientation(e.id)
    if base then p, y, r = base.p, base.y, base.r end
    if e.v2 then
        local a, b, c = v % 85, math.floor(v / 85) % 85, math.floor(v / 7225)
        if c >= ROLL_SKIP then c = c + 1 end
        return toward(p, a, 256), toward(y, b, 256), toward(r, c, 256)
    end
    local L = e.levels
    local a, b, c = v % L, math.floor(v / L) % L, math.floor(v / (L * L))
    return toward(p, a, e.m), toward(y, b, e.m), toward(r, c, e.m)
end

---------------------------------------------------------------- bits
local function pushNumber(bits, n, width)
    for k = width - 1, 0, -1 do bits[#bits + 1] = math.floor(n / 2 ^ k) % 2 end
end
local function readNumber(bits, pos, width)
    local n = 0
    for k = 0, width - 1 do n = n * 2 + (bits[pos + k] or 0) end
    return n
end
local crc16    -- CRC-16/CCITT over a run of bits (defined below)
-- (plain XOR without a bit library: CRC-16 polynomial 0x1021 = 4129)
local function xor16(a, b)
    local r, p = 0, 1
    for _ = 1, 16 do
        if (a % 2) ~= (b % 2) then r = r + p end
        a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2
    end
    return r
end
crc16 = function(bits, from, to)
    local crc = 65535
    for i = from, to do
        local top = math.floor(crc / 32768) % 2
        crc = (crc * 2) % 65536
        if top ~= (bits[i] or 0) then crc = xor16(crc, 4129) end
    end
    return crc
end

---------------------------------------------------------------- papers <-> text
-- one paper: n|title|body|key=value|...  (only choices that differ from a new paper); papers joined by ^
local FIELDS = { "paper", "voice", "size", "ink", "overlay", "spot", "seal", "corner", "glow", "glowMode",
                 "guild", "guildName", "story", "storyRating", "overlay2" }
local function esc(s) return (tostring(s or ""):gsub("[%%|%^=\r]", function(c) return string.format("%%%02X", c:byte()) end)) end
local function unesc(s) return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end

function W.PapersToText(papers)
    local numbers = {}
    for n in pairs(papers) do numbers[#numbers + 1] = n end
    table.sort(numbers)
    local base = HE.NewSpec()
    local out = {}
    for _, n in ipairs(numbers) do
        local spec = papers[n]
        local cols = { tostring(n), esc(spec.title), esc(spec.body) }
        for _, f in ipairs(FIELDS) do
            local v = spec[f]
            if v ~= nil and v ~= "" and tostring(v) ~= tostring(base[f]) then cols[#cols + 1] = f .. "=" .. esc(v) end
        end
        out[#out + 1] = table.concat(cols, "|")
    end
    return table.concat(out, "^")
end

function W.TextToPapers(text)
    local papers, count = {}, 0
    for entry in (text .. "^"):gmatch("([^%^]*)%^") do
        local cols = {}
        for c in (entry .. "|"):gmatch("([^|]*)|") do cols[#cols + 1] = c end
        local n = tonumber(cols[1])
        if n and n >= 1 and n <= 85 and cols[3] then
            local spec = HE.NewSpec()
            spec.title = unesc(cols[2]):sub(1, 80)
            spec.body = unesc(cols[3]):sub(1, 4000)
            for i = 4, #cols do
                local k, v = cols[i]:match("^(%w+)=(.*)$")
                if k then spec[k] = HE.Share.ValidKey(k, unesc(v)) or spec[k] end
            end
            papers[n] = spec; count = count + 1
        end
    end
    return count > 0 and papers or nil
end

-- The stream for a home:
--   version 2 (1.1): magic(7) version(3)         skips(5) skip offsets(11 each) length(17) CRC-16 payload
--   version 3 (1.2): magic(7) version(3) edge(2) skips(5) skip offsets(11 each) length(17) CRC-16 payload
-- Pieces that won't turn (seen Dec 6 2026: "Hakoshae Hook, Block" at Lucky Cat Landing), pieces the owner
-- asked us to leave alone, and pieces whose new tilt would look like a paper mark are stepped over: the
-- stream starts after them if they come first, and the rest are listed in the header. Visitors look for the
-- magic in the first 64 carriers.
local SEARCH = 64
local MAXSKIP = 31

-- list = carriers for the scheme; bad[pos] = true for pieces to step over.
-- Returns { [position] = value }, the start position, the number of pieces used; or nil + why.
local function layout(payload, list, bad, scheme)
    for start = 1, math.min(SEARCH, #list) do
        if not bad[start] then
            local skips = {}
            for pos = start + 1, #list do if bad[pos] then skips[#skips + 1] = pos end end
            if #skips > MAXSKIP then return nil, "stubborn" end
            local bits, skipEnds = {}, {}
            for _, b in ipairs(MAGIC) do bits[#bits + 1] = b end
            pushNumber(bits, scheme.ver, 3)
            if scheme.ver >= 3 then pushNumber(bits, scheme.edge, 2) end
            pushNumber(bits, #skips, 5)
            for j, pos in ipairs(skips) do pushNumber(bits, pos - start, 11); skipEnds[j] = #bits end
            pushNumber(bits, #payload, 17)
            pushNumber(bits, crc16(payload, 1, #payload), 16)
            for _, b in ipairs(payload) do bits[#bits + 1] = b end
            -- lay the bits over the pieces, stepping over the bad ones; a visitor must already have read a
            -- skip's entry before reaching that piece, otherwise try a later start
            local place, pos, at, ok, j = {}, start, 1, true, 1
            while at <= #bits do
                while bad[pos] do
                    if (skipEnds[j] or math.huge) >= at then ok = false break end
                    j = j + 1; pos = pos + 1
                end
                if not ok then break end
                if pos > #list then return nil, "long" end
                local w = list[pos].bits
                place[pos] = readNumber(bits, at, w)
                at = at + w; pos = pos + 1
            end
            if ok then
                local used = 0
                for _ in pairs(place) do used = used + 1 end
                return place, start, used
            end
        end
    end
    return nil, "stubborn"
end

-- read the words starting at a given carrier; nil + why if it isn't a good start
local function readFrom(list, start, scheme)
    local skip, pos, buf, at = {}, start, {}, 1
    local function need(k)          -- make sure buf holds bits at .. at+k-1
        while #buf < at + k - 1 do
            while skip[pos] do pos = pos + 1 end
            local e = list[pos]
            if not e then return false end
            local v = W.ReadPiece(e)
            if not v then return false end
            pushNumber(buf, v, e.bits)
            pos = pos + 1
        end
        return true
    end
    local function take(k) if not need(k) then return nil end local n = readNumber(buf, at, k); at = at + k; return n end
    if not need(12) then return nil, "none" end
    for i, b in ipairs(MAGIC) do if buf[i] ~= b then return nil, "none" end end
    at = 8
    local ver = take(3)
    if ver ~= scheme.ver then
        -- a future layout will say so with version 7 plus a 16-bit check word (random tilts can't fake that)
        if ver == 7 and take(16) == 59809 then return nil, "newer" end
        return nil, "none"
    end
    if ver >= 3 and take(2) ~= scheme.edge then return nil, "none" end
    local k = take(5)
    for _ = 1, k or 0 do
        local off = take(11)
        if not off then return nil, "short" end
        skip[start + off] = true
    end
    local len, crc = take(17), take(16)
    if not crc or not need(len) then return nil, "short" end
    local payload = {}
    for i = 1, len do payload[i] = buf[at + i - 1] end
    if crc16(payload, 1, len) ~= crc then return nil, "damaged" end
    local text = HE.WalkinCodec.Unpack(payload)
    if not text then return nil, "damaged" end
    local papers = W.TextToPapers(text)
    if not papers then return nil, "damaged" end
    return papers
end

---------------------------------------------------------------- visitors: read the words
-- tries 1.2's three tilt sizes, then 1.1's layout; returns papers (and the scheme), or nil + why
local SCHEMES = { { ver = 4, edge = 1 }, { ver = 4, edge = 2 }, { ver = 4, edge = 3 },
                  { ver = 3, edge = 1 }, { ver = 3, edge = 2 }, { ver = 3, edge = 3 }, { ver = 2 } }
function W.ReadHome(all)
    all = all or survey()
    local why = "none"
    for _, scheme in ipairs(SCHEMES) do
        local list = W.Carriers(scheme, all)
        for start = 1, math.min(SEARCH, #list) do
            local papers, w = readFrom(list, start, scheme)
            if papers then return papers, scheme end
            if w == "newer" then return nil, "newer" end
            if w ~= "none" then why = w end
        end
    end
    return nil, why
end

---------------------------------------------------------------- owners: keeping the words in the decor
-- This runs by itself: whenever an owner is home (outside the housing editor) the addon makes sure the decor
-- carries the current papers, with the gentlest tilt that fits. Writing, editing or marking a paper, adding or
-- removing furniture, or turning a piece by hand are all caught within about 15 seconds.
-- "/ephemera walkin off" stops it and puts everything back.
local queue, busy = {}, false
local function record(key)
    HE.sv.walkin = HE.sv.walkin or {}
    HE.sv.walkin[key] = HE.sv.walkin[key] or { orig = {} }
    return HE.sv.walkin[key]
end

local function pump()
    -- 1.3.1 (GusThermopyle, Dec 15 2026): nothing is turned while the housing editor is open; the jobs wait for it
    if queue[1] and GetCurrentZoneHouseId() ~= 0 and GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_DISABLED then
        zo_callLater(pump, 1000) return
    end
    local job = table.remove(queue, 1)
    if not job then busy = false; if W.onDone then local f = W.onDone; W.onDone = nil; f() end return end
    job()
    zo_callLater(pump, 120)
end
local function enqueue(fn) queue[#queue + 1] = fn; if not busy then busy = true; zo_callLater(pump, 50) end end

local function setPiece(e, v, base) enqueue(function()
    if HousingEditorGetFurnitureOrientation(e.id) and not HE.IsLinked(e.id) and not HE.ReadMark(e.id) then
        local p, y, r = W.TargetOf(e, v, base)
        HE.Turn(e.id, p, y, r)
    end
end) end
local function restorePiece(id, o) enqueue(function()
    -- a linked piece keeps its hair of tilt: turning it back could knock its linked pieces loose (Dec 9 2026)
    -- a paper keeps its mark: turning it back would erase the mark (Dec 9 2026, Catnip Tea at Lucky Cat)
    if HousingEditorGetFurnitureOrientation(id) and not HE.IsLinked(id) and not HE.ReadMark(id) then
        HE.Turn(id, o.p, o.y, o.r)
    end
end) end

-- has the owner turned this piece by hand since we first used it? Our nudge never moves an axis further than
-- the largest nudge we ever use (plus a slip), so anything further was done by hand.
local function turnedByHand(id, o, limit)
    local p, y, r = HousingEditorGetFurnitureOrientation(id)
    limit = (limit or MAXNUDGE) + 2
    local function far(a, b) local dd = math.abs(steps(a) - steps(b)) % 65536; return math.min(dd, 65536 - dd) > limit end
    return far(p, o.p) or far(y, o.y) or far(r, o.r)
end

local function sameScheme(a, b) return a and b and a.ver == b.ver and a.edge == b.edge end

-- Lay the papers out with the gentlest tilt that fits. bad(id) = pieces to step over (won't turn / left alone).
-- base(id) = the piece's true rotation, so a new tilt that would look like a paper mark can be stepped over too.
function W.Plan(papers, all, bad, base)
    local payload = HE.WalkinCodec.Pack(W.PapersToText(papers))
    if #payload > MAXLEN then return nil, "long" end
    local why = "long"
    for edge = 1, #EDGES do
        local scheme = { ver = VERSION, edge = edge }
        local list = W.Carriers(scheme, all)
        local skip = {}
        for pos, e in ipairs(list) do if bad(e.id) then skip[pos] = true end end
        for _ = 1, 6 do
            local place, start, used = layout(payload, list, skip, scheme)
            if not place then why = start break end
            local again = false
            for pos, v in pairs(place) do
                local e = list[pos]
                local o = base(e.id)
                if o and W.LooksLikeMark(W.TargetOf(e, v, o)) then skip[pos] = true; again = true end
            end
            if not again then return place, list, scheme, used, #payload end
        end
    end
    return nil, why, nil, nil, #payload
end

-- How much room is left in this home's decor for these papers (at the roomiest tilt). Characters are a rough
-- guide: about 3.1 bits per character of ordinary writing. Returns charactersLeft (negative = too long).
function W.Room(papers, all, bad)
    local payload = HE.WalkinCodec.Pack(W.PapersToText(papers))
    local list = W.Carriers({ ver = VERSION, edge = #EDGES }, all)
    local cap, skips = 0, 0
    for _, e in ipairs(list) do
        if bad and bad(e.id) then skips = skips + 1 else cap = cap + e.bits end
    end
    local header = 7 + 3 + 2 + 5 + 11 * skips + 17 + 16
    return math.floor((cap - header - #payload) / 3.1)
end

-- is a paper here missing its mark right now? Then it would look like ordinary decor and could be picked to carry
-- words, and the two would fight over its tilt (Dec 9 2026: the Catnip Tea letter at Lucky Cat lost its glow and
-- E opened the game's own letter). Walk-in waits until every paper's mark is back.
local function markMissing(key)
    for ids, rec in pairs(HE.sv.marks and HE.sv.marks[key] or {}) do
        local id = StringToId64(ids)
        if rec.n and HousingEditorGetFurnitureOrientation(id) and HE.ReadMark(id) ~= rec.n then return true end
    end
    return false
end

local publish

-- after writing: read every piece back, retry the ones that didn't take; pieces that still refuse are
-- remembered as stubborn and the words are laid out again around them
-- 1.3.1 (GusThermopyle, Dec 15 2026: "about 2201 characters too long" with about 1,500 written). Leaving the home, or
-- anything that kept the game from turning pieces for a moment, made every piece look as if it refused; they were
-- all written off for good, which left no room and blamed the writer. Now: no verdict unless the owner is still in
-- that home with the editor closed; when many refuse together it's the game, not the pieces, so nothing is written
-- off and it tries again later.
local MANY = 8
local RETRY = { 60, 300, 900 }           -- seconds to wait after the 1st, 2nd and 3rd failure; then stop for this visit
local function verifyLater(key, list, place, scheme, auto)
    local round = 0
    local function verify()
        if HE.HouseKey() ~= key or not IsOwnerOfCurrentHouse() then
            local rec = HE.sv.walkin and HE.sv.walkin[key]
            if rec then rec.text = nil end              -- laid out again on the next visit
            return
        end
        if GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_DISABLED then zo_callLater(verify, 2000) return end
        round = round + 1
        local rec = record(key)
        local wrong = {}
        for pos, v in pairs(place) do if W.ReadPiece(list[pos]) ~= v then wrong[#wrong + 1] = pos end end
        if #wrong == 0 then
            W.fails = nil
            local papers, got = W.ReadHome()
            if papers and sameScheme(got, scheme) then
                if not HE.sv.walkinExplained then
                    HE.sv.walkinExplained = true
                    say("Visitors with Houser's Ephemera can now read your papers here just by walking in, no code needed. " ..
                        "Your papers ride along in tiny tilts on your decor (the gentlest that fits, too small to see). " ..
                        "This happens by itself whenever you're home. To stop it: /ephemera walkin off")
                elseif not auto then
                    say("Done! Visitors can read this home's papers just by walking in.")
                elseif rec.announce then
                    say("Your papers are updated in your decor. Visitors will see the new words.")
                end
                rec.announce = nil
                rec.freshTry = nil
            elseif rec.failTold ~= rec.text then
                rec.failTold = rec.text
                say("Hmm, the words didn't read back from your decor. Please tell the addon's author (type /ephemera walkin and screenshot it).")
            end
            return
        end
        if round >= 3 and #wrong > MANY then
            rec.text = nil                      -- try the whole layout again later
            -- 1.3.1 (Dec 16 2026): not forever. After 1, 5 and 15 minutes it stops until the owner's next visit, so a
            -- home where the game won't turn pieces never keeps sending requests to the server
            if W.gaveUp == key or GetFrameTimeSeconds() < (W.holdUntil or 0) then return end      -- an overlapping check already counted this one
            W.fails = (W.fails or 0) + 1
            local wait = RETRY[W.fails]
            if wait then
                W.holdUntil = GetFrameTimeSeconds() + wait
            else
                W.gaveUp = key
                say("The game isn't letting Ephemera turn your decor right now, so it has stopped trying. Your papers are safe. " ..
                    "It will try again on your next visit.")
            end
            return
        end
        if round >= 3 then
            -- these pieces won't turn: step around them from now on
            rec.stubborn = rec.stubborn or {}
            rec.stubbornVer = STUBGEN
            for _, pos in ipairs(wrong) do rec.stubborn[Id64ToString(list[pos].id)] = true end
            rec.text = nil                      -- forces a fresh layout on the next check
            zo_callLater(function() if HE.HouseKey() == key and IsOwnerOfCurrentHouse() then publish(auto, true) end end, 500)
            return
        end
        local orig = rec.orig
        for _, pos in ipairs(wrong) do setPiece(list[pos], place[pos], orig[Id64ToString(list[pos].id)]) end
        W.onDone = function() zo_callLater(verify, 1500) end
    end
    W.onDone = function() zo_callLater(verify, 1500) end
end

local function badFor(rec)
    local stub, skip = rec.stubborn or {}, rec.leaveAlone or {}
    return function(id) local ids = Id64ToString(id); return stub[ids] or skip[ids] end
end

-- make the decor carry the current papers; auto = called by the background check (quiet unless something changed)
publish = function(auto, relayout)
    local key = HE.HouseKey()
    -- every way in (background check, a saved paper, a retry) waits until every paper reads as a paper
    if markMissing(key) then
        if HE.RestoreMarks then HE.RestoreMarks() end
        return
    end
    local rec = record(key)
    -- 1.2.2: pieces remembered as "won't turn" under an older version (1.2.0 knocked linked pieces about, so many
    -- were wrongly listed; Dec 9 2026 CeeCee had 49) are forgotten once and found again if they really won't turn
    if rec.stubborn and rec.stubbornVer ~= STUBGEN then rec.stubborn, rec.stubbornVer, rec.freshTry = nil, nil, nil end
    local mine = HE.sv.mine[key]
    if not mine or next(mine) == nil then
        -- no papers any more: give the decor back
        local n = 0
        for ids, o in pairs(rec.orig) do restorePiece(StringToId64(ids), o); n = n + 1 end
        HE.sv.walkin[key] = nil
        if n > 0 and not auto then say("No papers here, so your decor is back exactly how it was.") end
        return
    end
    local text = W.PapersToText(mine)
    local all = survey()
    -- the largest nudge any tilt size could give each piece (a bigger difference means you turned it by hand)
    local limit = {}
    for _, e in ipairs(W.Carriers({ ver = VERSION, edge = #EDGES }, all)) do limit[Id64ToString(e.id)] = math.max(e.nudge, 128) end
    -- the true rotation of a piece: what we recorded, unless you've turned it by hand since
    local function base(id)
        local ids = Id64ToString(id)
        local o = rec.orig[ids]
        if o and not turnedByHand(id, o, limit[ids]) then return o end
        local p, y, r = HousingEditorGetFurnitureOrientation(id)
        return p and { p = p, y = y, r = r } or nil
    end
    local place, list, scheme, used, need = W.Plan(mine, all, badFor(rec), base)
    if not place then
        if list == "stubborn" and rec.stubborn and next(rec.stubborn) and not rec.freshTry then
            -- a piece may only have refused for a moment (lag, the editor opening): forget the list once and try
            -- again; if as many refuse a second time, they really won't turn
            rec.stubborn, rec.stubbornVer, rec.freshTry, rec.text = nil, nil, true, nil
            zo_callLater(function() if HE.HouseKey() == key and IsOwnerOfCurrentHouse() then publish(auto, true) end end, 500)
            return
        end
        if rec.tooLong ~= text or not auto then
            rec.tooLong = text
            rec.why = list
            if list == "stubborn" then
                say("Too many pieces of decor here won't take the hidden words, so visitors will need your code for now (/ephemera share).")
            else
                local over = -W.Room(mine, all, badFor(rec))
                say(string.format("Your papers here are about %d characters too long to hide in this home's decor. " ..
                    "Shorten them a little, or visitors will need your code (/ephemera share).", math.max(over, 1)))
            end
        end
        rec.text = text                          -- don't try again until the papers or the decor change
        rec.place = {}
        rec.waitVer, rec.waitPieces = VERSION, #all   -- (or the addon gets more room in an update)
        return
    end
    rec.tooLong, rec.why = nil, nil
    local inUse, changes = {}, 0
    for pos, v in pairs(place) do
        local e = list[pos]
        local ids = Id64ToString(e.id)
        inUse[ids] = true
        if W.ReadPiece(e) ~= v or not rec.orig[ids] then
            rec.orig[ids] = base(e.id)
            if W.ReadPiece(e) ~= v then setPiece(e, v, rec.orig[ids]); changes = changes + 1 end
        end
    end
    for ids, o in pairs(rec.orig) do
        if not inUse[ids] then restorePiece(StringToId64(ids), o); rec.orig[ids] = nil end
    end
    rec.text, rec.place, rec.scheme = text, {}, { ver = scheme.ver, edge = scheme.edge }
    for pos, v in pairs(place) do rec.place[#rec.place + 1] = { pos = pos, v = v, ids = Id64ToString(list[pos].id) } end
    rec.ids, rec.values = nil, nil
    if changes == 0 then
        if not auto and not relayout then say("Your papers are already in your decor. Visitors can read them without a code.") end
        return
    end
    if not auto and not relayout then
        say(string.format("Writing your papers into %d pieces of decor (about %d seconds)...", used, math.ceil(changes * 0.12) + 2))
    end
    verifyLater(key, list, place, scheme, auto)
end

local function ready()
    -- only the owner: a friend with decorating rights would otherwise overwrite the owner's words with their own
    return GetCurrentZoneHouseId() ~= 0 and IsOwnerOfCurrentHouse() and GetHousingEditorMode() == HOUSING_EDITOR_MODE_DISABLED
        and not busy and not IsUnitInCombat("player")
end

-- the background check: cheap when nothing changed (compares the text and the pieces it put the words on)
local lastCheck = 0
-- (user, Dec 8 2026: "full disclosure is always best") walk-in papers are opt-in: nothing in a home is tilted until
-- the owner says yes. Owners who already had walk-in papers (1.1) keep them, and are told once what it does.
local function hasWalkinHomes()
    for _, rec in pairs(HE.sv.walkin or {}) do if type(rec) == "table" and rec.place and rec.place[1] then return true end end
    return false
end
local function optedIn()
    if HE.sv.walkinOptIn == nil and hasWalkinHomes() then
        HE.sv.walkinOptIn = true
        say("Walk-in papers are on in your homes: some of your decor is tilted by a hair so visitors can read your papers " ..
            "without a code. Rugs, paintings, plates and structures are never touched. /ephemera walkin off puts everything back exactly.")
    end
    return HE.sv.walkinOptIn == true
end
W.OptedIn = optedIn

-- asked once, the first time an owner saves a paper
function W.AskOptIn()
    if HE.sv.walkinOptIn ~= nil or hasWalkinHomes() or not IsOwnerOfCurrentHouse() then return end
    if not W._dialog then
        W._dialog = true
        ZO_Dialogs_RegisterCustomDialog("HOUSERSEPHEMERA_WALKIN_ASK", {
            title = { text = "Walk-in papers" },
            mainText = { text = "Hide your papers in your decor, so visitors with the addon can read them without a code?\n\n" ..
                "This tilts some of your small decor by a hair (at most a few millimetres at the far edge). " ..
                "Rugs, paintings, plates and structures are never touched.\n\n" ..
                "You can turn it off any time with /ephemera walkin off, and every piece goes back exactly how it was. " ..
                "If you say no, visitors read your papers with your share code instead." },
            buttons = {
                { text = "Yes, hide them", callback = function()
                    HE.sv.walkinOptIn = true; HE.sv.walkinOff = nil; lastCheck = 0
                    say("Walk-in papers are on. Your papers go into your decor within a few seconds (outside the housing editor).")
                end },
                { text = "No, use codes", callback = function()
                    HE.sv.walkinOptIn = false
                    say("Walk-in papers are off: your decor stays exactly as you place it. Visitors read your papers with your code (/ephemera share). " ..
                        "Change your mind any time: /ephemera walkin on")
                end },
            },
        })
    end
    ZO_Dialogs_ShowDialog("HOUSERSEPHEMERA_WALKIN_ASK")
end

local function paused() return HE.sv.walkinPaused and HE.sv.walkinPaused[HE.HouseKey()] end
local function unpause() if HE.sv.walkinPaused then HE.sv.walkinPaused[HE.HouseKey()] = nil end end

-- 1.3.0 (user, Dec 14 2026: having to relog after every piece added or stowed, "the game is still trying to resolve
-- a moved piece", chat flickering). Adding or removing one piece shifts the list of pieces that carry the words, so
-- every change set off a rewrite of the whole layout, many small moves at once, again after each piece. Now the
-- background rewrite waits until the owner has stopped decorating: no housing editor, no piece placed or stowed,
-- for QUIET seconds. (/ephemera publish still writes at once.)
local QUIET = 180
local quietUntil = 0
local function decorating() quietUntil = GetFrameTimeSeconds() + QUIET end
W.Decorating = decorating
-- called from the main file's EVENT_ADD_ON_LOADED
function W.RegisterEvents()
    local name = "HousersEphemeraWalkin"
    EVENT_MANAGER:RegisterForEvent(name, EVENT_HOUSING_EDITOR_MODE_CHANGED, decorating)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_HOUSING_FURNITURE_PLACED, decorating)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_HOUSING_FURNITURE_REMOVED, decorating)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, function() W.triedHere, W.fails, W.gaveUp, W.holdUntil, HE.markTries = nil, nil, nil, nil, nil end)   -- every arrival is a new visit
end

function W.Maintain()
    -- 1.2.4: the safety check paused walk-in here (a piece Ephemera turned was found moved); nothing more is turned
    if HE.sv.walkinOff or paused() or not optedIn() or not ready() then return end
    if GetFrameTimeSeconds() < math.max(quietUntil, W.holdUntil or 0) then return end
    local now = GetFrameTimeSeconds()
    if now - lastCheck < 15 then return end
    lastCheck = now
    local key = HE.HouseKey()
    if W.gaveUp == key then return end          -- too many refusals this visit (see RETRY)
    if markMissing(key) then
        if HE.RestoreMarks then HE.RestoreMarks() end
        return
    end
    local mine = HE.sv.mine[key]
    local rec = HE.sv.walkin and HE.sv.walkin[key]
    if not mine or next(mine) == nil then
        if rec then publish(true) end
        return
    end
    if not rec or not rec.place or not rec.scheme and rec.place[1] or rec.text ~= W.PapersToText(mine) then
        if rec and rec.place and rec.place[1] then record(key).announce = true end
        return publish(true)
    end
    -- homes laid out by 1.2.0 may have words on linked pieces: lay them out again, around those pieces
    if rec.place[1] and rec.scheme and rec.scheme.ver ~= VERSION then return publish(true) end
    if not rec.place[1] then
        -- too long / too stubborn: try again when the papers change (above), when pieces are added or removed,
        -- or after an update that makes more room (Dec 8 2026: Seaveil's letter was "too long" under 1.1 and
        -- 1.2 never looked again)
        -- 1.3.1: pieces that wouldn't turn get a fresh chance on every visit
        if rec.why == "stubborn" and W.triedHere ~= key then
            W.triedHere = key; rec.stubborn, rec.stubbornVer, rec.freshTry = nil, nil, nil
            return publish(true)
        end
        if rec.waitVer ~= VERSION or rec.waitPieces ~= #survey() then return publish(true) end
        if rec.stubborn and rec.stubbornVer ~= STUBGEN then return publish(true) end   -- 1.2.2: stuck on an old list
        return
    end
    local list = W.Carriers(rec.scheme)
    for _, p in ipairs(rec.place) do
        local e = list[p.pos]
        if not e or Id64ToString(e.id) ~= p.ids or W.ReadPiece(e) ~= p.v then return publish(true) end
    end
end

function W.Publish()
    if not ready() then
        if GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_DISABLED then say("Close the housing editor first.")
        elseif busy then say("Still writing your papers into your decor, one moment...")
        else say("Go into a home you can decorate first.") end
        return
    end
    HE.sv.walkinOff = nil
    HE.sv.walkinOptIn = true
    unpause()
    W.fails, W.gaveUp, W.holdUntil = nil, nil, nil
    publish(false)
end

-- put every piece back exactly how it was
function W.Unpublish(silent)
    local key = HE.HouseKey()
    local rec = HE.sv.walkin and HE.sv.walkin[key]
    if not rec or not next(rec.orig) then if not silent then say("Nothing to undo here.") end return end
    local n = 0
    for ids, o in pairs(rec.orig) do restorePiece(StringToId64(ids), o); n = n + 1 end
    local keep = rec.leaveAlone
    HE.sv.walkin[key] = nil
    if keep then record(key).leaveAlone = keep end
    if not silent then say(string.format("Putting %d pieces of decor back exactly how they were.", n)) end
end

-- "don't use this piece": aim at it in the housing editor (or stand beside it) and type /ephemera walkin leave
local function aimedPiece()
    if GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_DISABLED then
        local id = HousingEditorGetTargetInfo()
        if id and id ~= 0 then return id end
    end
end
function W.LeaveAlone(id, undo)
    if not IsOwnerOfCurrentHouse() then say("Only the home's owner can choose which pieces carry words.") return end
    if not id then say("Open the housing editor and aim at the piece first.") return end
    local rec = record(HE.HouseKey())
    rec.leaveAlone = rec.leaveAlone or {}
    local ids = Id64ToString(id)
    local name = zo_strformat("<<1>>", (GetPlacedHousingFurnitureInfo(id)))
    if undo then
        rec.leaveAlone[ids] = nil
        say(name .. " may carry words again.")
    else
        local n = 0
        for _ in pairs(rec.leaveAlone) do n = n + 1 end
        if n >= MAXSKIP - 5 then say("That's the most pieces you can leave alone in one home.") return end
        rec.leaveAlone[ids] = true
        say(name .. " will be left alone (it goes back exactly how it was once you close the editor).")
    end
    rec.text = nil; lastCheck = 0              -- lay the words out again at the next check
end

-- writer window: can visitors read this home's papers without a code, and how much room is left?
local roomCache = {}
function W.StatusText()
    if not IsOwnerOfCurrentHouse() then return "" end
    if HE.sv.walkinOff then return "|c999999Visitors need your code: walk-in papers are off (/ephemera walkin on).|r" end
    if paused() then return "|cd0a050Walk-in papers are paused here by the safety check (a piece moved). /ephemera walkin on to carry on.|r" end
    local key = HE.HouseKey()
    local mine = HE.sv.mine[key]
    if not mine or next(mine) == nil then return "" end
    local rec = HE.sv.walkin and HE.sv.walkin[key]
    local text = W.PapersToText(mine)
    local now = GetFrameTimeSeconds()
    if roomCache.key ~= key or roomCache.text ~= text or now - (roomCache.t or 0) > 20 then
        -- an old "won't turn" list (before 1.3.1) is about to be forgotten, so it doesn't count
        local current = rec and (not rec.stubborn or rec.stubbornVer == STUBGEN)
        roomCache = { key = key, text = text, t = now, left = W.Room(mine, nil, current and badFor(rec)) }
    end
    local left = roomCache.left
    local room = left >= 0 and string.format("\n|c999999Room for about %d more characters here.|r", left)
        or string.format("\n|cd0a050About %d characters too long for this home.|r", -left)
    if rec and rec.tooLong and rec.tooLong == text and rec.why == "stubborn" then
        return "|cd0a050Some decor here wouldn't turn, so your papers aren't hidden yet. It's not your writing: " ..
            "the addon tries again next time you visit. Until then visitors need your code (Share).|r"
    end
    if rec and rec.tooLong and rec.tooLong == text then
        return "|cd0a050Too long to hide in this home's decor: visitors need your code (Share), or shorten a paper.|r" .. room
    end
    if busy then return "|cbbbbbbPutting your papers into your decor...|r" .. room end
    if rec and rec.place and rec.place[1] and rec.text == text then
        return "|c80d080Visitors can read this home's papers without a code.|r" .. room
    end
    if HE.sv.walkinOff or HE.sv.walkinOptIn == false then
        return "|cbbbbbbWalk-in papers are off: visitors read your papers with your code. /ephemera walkin on to hide them in your decor.|r" .. room
    end
    return "|cbbbbbbSaved papers go into your decor by themselves within a few seconds (outside the housing editor).|r" .. room
end

---------------------------------------------------------------- slash commands
HE.SUBCOMMANDS = HE.SUBCOMMANDS or {}
HE.SUBCOMMANDS.publish = function() W.Publish() end
HE.SUBCOMMANDS.unpublish = function() HE.sv.walkinOff = true; W.Unpublish() end
HE.SUBCOMMANDS.walkin = function(rest)
    rest = zo_strlower(rest or "")
    if rest == "off" then
        HE.sv.walkinOff = true
        if HE.sv.walkinOptIn == nil then HE.sv.walkinOptIn = false end
        if canEdit() then W.Unpublish() end
        say("Walk-in papers are off: your decor stays exactly as you place it, and visitors need your code (/ephemera share). /ephemera walkin on to turn it back on.")
        return
    elseif rest == "on" then
        HE.sv.walkinOff = nil
        HE.sv.walkinOptIn = true
        unpause()
        lastCheck = 0
        say("Walk-in papers are on.")
        if ready() then publish(false) end
        return
    elseif rest == "leave" or rest == "use" then
        W.LeaveAlone(aimedPiece(), rest == "use")
        return
    end
    if busy then say("Still writing your papers into your decor, one moment...") return end
    local all = survey()
    local papers, got = W.ReadHome(all)
    local n = 0
    if papers then for _ in pairs(papers) do n = n + 1 end end
    local tilt = papers and (got.ver == 2 and "1.1 layout" or string.format("%.1f cm tilt", EDGES[got.edge] * 100)) or ""
    local line = string.format("Walk-in%s: %d pieces of decor can carry words here. %s", HE.sv.walkinOff and " (off)" or "",
        #W.Carriers(nil, all), papers and string.format("Read %d paper%s from the decor (%s).", n, n == 1 and "" or "s", tilt)
            or ("No words found (" .. tostring(got) .. ")."))
    say(line)
    if paused() then say("Paused in this home by the safety check (a piece Ephemera turned was found moved). /ephemera walkin on to carry on.") end
    local mine = HE.sv.mine[HE.HouseKey()]
    if IsOwnerOfCurrentHouse() and mine and next(mine) then
        local rec = HE.sv.walkin and HE.sv.walkin[HE.HouseKey()]
        local left = W.Room(mine, all, rec and (not rec.stubborn or rec.stubbornVer == STUBGEN) and badFor(rec))
        local off = 0
        for _ in pairs(rec and rec.stubborn or {}) do off = off + 1 end
        if off > 0 then say(string.format("%d pieces of decor wouldn't turn, so they're being stepped around.", off)) end
        say(left >= 0 and string.format("Room for about %d more characters in this home.", left)
            or string.format("About %d characters too long for this home.", -left))
    end
end
