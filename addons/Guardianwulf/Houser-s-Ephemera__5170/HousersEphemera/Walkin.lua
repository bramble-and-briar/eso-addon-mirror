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
local BITS_PER_PIECE = 19
local MAGIC = { 1, 0, 1, 1, 0, 0, 1 }      -- 7 bits that say "walk-in papers start here"
local VERSION = 2                          -- 3 bits; version 2 = dictionary v1 + list of pieces to step over
local MAXLEN = 131071                      -- 17-bit length
local SMALL = 1.5                          -- longest side in metres
local ROLL_SKIP = 30                       -- roll level 30 (= step 90) is the paper mark: carriers never use it

-- category IDs never used as carriers (Structures, Mounts, Non-Combat Pets, Services); filled in from the
-- game's own numbers (see /ephemera survey), the same in every language
W.EXCLUDE_CATS = { [13] = "Structures", [16] = "Mounts", [25] = "Services", [33] = "Non-Combat Pets" }   -- read in game Dec 6 2026

local function say(msg) d("|c9fd6ff[Ephemera]|r " .. msg) end
local function steps(a) return zo_round((a or 0) / STEP) end
local function canEdit()
    return IsOwnerOfCurrentHouse() or (HasAnyEditingPermissionsForCurrentHouse and HasAnyEditingPermissionsForCurrentHouse())
end

---------------------------------------------------------------- which pieces carry words
local function isCarrier(id)
    if HE.ReadMark(id) then return false end
    local _, _, dataId = GetPlacedHousingFurnitureInfo(id)
    if not dataId or dataId == 0 then return false end
    local cat = GetFurnitureDataInfo(dataId)
    if cat and W.EXCLUDE_CATS[cat] then return false end
    if HousingEditorGetNumPathNodesForFurniture and (HousingEditorGetNumPathNodesForFurniture(id) or 0) > 0 then return false end
    local x1, y1, z1, x2, y2, z2 = HousingEditorGetFurnitureLocalBounds(id)
    if not x1 then return false end
    local longest = math.max(x2 - x1, y2 - y1, z2 - z1)
    return longest > 0.02 and longest <= SMALL
end

function W.Carriers()
    local list = {}
    local id = GetNextPlacedHousingFurnitureId()
    while id do
        if isCarrier(id) then list[#list + 1] = id end
        id = GetNextPlacedHousingFurnitureId(id)
    end
    return list
end

---------------------------------------------------------------- one piece = 19 bits
local function level(a)              -- an angle's level 0..84, or nil if it's between levels
    local s = steps(a) % 256
    if s >= 254 then return s == 255 and 0 or nil end
    local L = zo_round(s / 3)
    if math.abs(s - 3 * L) > 1 or L > 84 then return nil end
    return L
end
local function toward(a, L)          -- the closest angle to a whose level is L
    local s = steps(a)
    local delta = (3 * L - s) % 256
    if delta > 128 then delta = delta - 256 end
    return (s + delta) * STEP
end
local function levelsOf(v)           -- 0 .. 2^19-1  ->  pitch, yaw, roll levels
    local a, b, c = v % 85, math.floor(v / 85) % 85, math.floor(v / 7225)
    if c >= ROLL_SKIP then c = c + 1 end
    return a, b, c
end
function W.ReadPiece(id)
    local p, y, r = HousingEditorGetFurnitureOrientation(id)
    if not p then return nil end
    local a, b, c = level(p), level(y), level(r)
    if not (a and b and c) or c == ROLL_SKIP then return nil end
    if c > ROLL_SKIP then c = c - 1 end
    local v = a + b * 85 + c * 7225
    if v >= 524288 then return nil end
    return v
end
function W.TargetOf(id, v, base)      -- base: the piece's true rotation (so nudges never pile up)
    local p, y, r = HousingEditorGetFurnitureOrientation(id)
    if base then p, y, r = base.p, base.y, base.r end
    local a, b, c = levelsOf(v)
    return toward(p, a), toward(y, b), toward(r, c)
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
                 "guild", "guildName", "story", "storyRating" }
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

-- The stream for a home:  magic(7) version(3) skips(5) skip offsets(11 each) length(17) CRC-16 payload
-- A few pieces may refuse to turn (seen Dec 6 2026: "Hakoshae Hook, Block" at Lucky Cat Landing). The owner's
-- addon notices, starts the stream after them if they come first, and lists the rest in the header so
-- visitors step over them. Visitors find the start by looking for the magic in the first 64 carriers.
local SEARCH = 64
local MAXSKIP = 31

-- list = carriers in order; stubborn(id) = true for pieces that won't turn.
-- Returns { [position] = value }, the start position, the number of pieces used; or nil + why.
function W.Build(papers, list, stubborn)
    local payload = HE.WalkinCodec.Pack(W.PapersToText(papers))
    if #payload > MAXLEN then return nil, "long" end
    local bad = {}
    for pos, id in ipairs(list) do if stubborn and stubborn(id) then bad[pos] = true end end
    for start = 1, math.min(SEARCH, #list) do
        if not bad[start] then
            local skips = {}
            for pos = start + 1, #list do if bad[pos] then skips[#skips + 1] = pos end end
            if #skips > MAXSKIP then return nil, "stubborn" end
            local bits, skipEnds = {}, {}
            for _, b in ipairs(MAGIC) do bits[#bits + 1] = b end
            pushNumber(bits, VERSION, 3)
            pushNumber(bits, #skips, 5)
            for j, pos in ipairs(skips) do pushNumber(bits, pos - start, 11); skipEnds[j] = #bits end
            pushNumber(bits, #payload, 17)
            pushNumber(bits, crc16(payload, 1, #payload), 16)
            for _, b in ipairs(payload) do bits[#bits + 1] = b end
            -- lay the bits over the pieces, stepping over the stubborn ones; a visitor must already have read
            -- a skip's entry before reaching that piece, otherwise try a later start
            local place, pos, at, ok, j = {}, start, 1, true, 1
            while at <= #bits do
                while bad[pos] do
                    if (skipEnds[j] or math.huge) >= at then ok = false break end
                    j = j + 1; pos = pos + 1
                end
                if not ok then break end
                if pos > #list then return nil, "long" end
                place[pos] = readNumber(bits, at, BITS_PER_PIECE)
                at = at + BITS_PER_PIECE; pos = pos + 1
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
local function readFrom(list, start)
    local skip, pos, buf, at = {}, start, {}, 1
    local function need(k)          -- make sure buf holds bits at .. at+k-1
        while #buf < at + k - 1 do
            while skip[pos] do pos = pos + 1 end
            local id = list[pos]
            if not id then return false end
            local v = W.ReadPiece(id)
            if not v then return false end
            pushNumber(buf, v, BITS_PER_PIECE)
            pos = pos + 1
        end
        return true
    end
    local function take(k) if not need(k) then return nil end local n = readNumber(buf, at, k); at = at + k; return n end
    if not need(15) then return nil, "none" end
    for i, b in ipairs(MAGIC) do if buf[i] ~= b then return nil, "none" end end
    at = 8
    local ver = take(3)
    if ver ~= VERSION then return nil, ver and ver > VERSION and "newer" or "none" end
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
function W.ReadHome(list)
    list = list or W.Carriers()
    local why = "none"
    for start = 1, math.min(SEARCH, #list) do
        local papers, w = readFrom(list, start)
        if papers then return papers end
        if w ~= "none" then why = w end
    end
    return nil, why
end

---------------------------------------------------------------- owners: keeping the words in the decor
-- This runs by itself: whenever an owner is home (outside the housing editor) the addon makes sure the decor
-- carries the current papers. Writing, editing or marking a paper, adding or removing furniture, or turning a
-- piece by hand are all caught within about 15 seconds. "/ephemera walkin off" stops it and puts everything back.
local queue, busy = {}, false
local function record(key)
    HE.sv.walkin = HE.sv.walkin or {}
    HE.sv.walkin[key] = HE.sv.walkin[key] or { orig = {} }
    return HE.sv.walkin[key]
end

local function pump()
    local job = table.remove(queue, 1)
    if not job then busy = false; if W.onDone then local f = W.onDone; W.onDone = nil; f() end return end
    job()
    zo_callLater(pump, 120)
end
local function enqueue(fn) queue[#queue + 1] = fn; if not busy then busy = true; zo_callLater(pump, 50) end end

local function setPiece(id, v, base) enqueue(function()
    if HousingEditorGetFurnitureOrientation(id) then
        local p, y, r = W.TargetOf(id, v, base)
        HousingEditorRequestChangeOrientation(id, p, y, r)
    end
end) end
local function restorePiece(id, o) enqueue(function()
    if HousingEditorGetFurnitureOrientation(id) then HousingEditorRequestChangeOrientation(id, o.p, o.y, o.r) end
end) end

-- has the owner turned this piece by hand since we first used it? Our nudge never moves an axis more than
-- 128 steps (plus a 1-step slip) from how the piece really sits, so anything further was done by hand.
local function turnedByHand(id, o)
    local p, y, r = HousingEditorGetFurnitureOrientation(id)
    local function far(a, b) local dd = math.abs(steps(a) - steps(b)) % 65536; return math.min(dd, 65536 - dd) > 130 end
    return far(p, o.p) or far(y, o.y) or far(r, o.r)
end

local publish

-- after writing: read every piece back, retry the ones that didn't take; pieces that still refuse are
-- remembered as stubborn and the words are laid out again around them
local function verifyLater(key, list, place, auto)
    local round = 0
    local function verify()
        round = round + 1
        local rec = record(key)
        local wrong = {}
        for pos, v in pairs(place) do if W.ReadPiece(list[pos]) ~= v then wrong[#wrong + 1] = pos end end
        if #wrong == 0 then
            if W.ReadHome(list) then
                if not HE.sv.walkinExplained then
                    HE.sv.walkinExplained = true
                    say("Visitors with Houser's Ephemera can now read your papers here just by walking in, no code needed. " ..
                        "Your papers ride along in tiny tilts on small decor (under 1 degree, too small to see). " ..
                        "This happens by itself whenever you're home. To stop it: /ephemera walkin off")
                elseif not auto then
                    say("Done! Visitors can read this home's papers just by walking in.")
                elseif rec.announce then
                    say("Your papers are updated in your decor. Visitors will see the new words.")
                end
                rec.announce = nil
            elseif rec.failTold ~= rec.text then
                rec.failTold = rec.text
                say("Hmm, the words didn't read back from your decor. Please tell the addon's author (type /ephemera walkin and screenshot it).")
            end
            return
        end
        if round >= 3 then
            -- these pieces won't turn: step around them from now on
            rec.stubborn = rec.stubborn or {}
            for _, pos in ipairs(wrong) do rec.stubborn[Id64ToString(list[pos])] = true end
            rec.text = nil                      -- forces a fresh layout on the next check
            zo_callLater(function() publish(auto, true) end, 500)
            return
        end
        local orig = rec.orig
        for _, pos in ipairs(wrong) do setPiece(list[pos], place[pos], orig[Id64ToString(list[pos])]) end
        W.onDone = function() zo_callLater(verify, 1500) end
    end
    W.onDone = function() zo_callLater(verify, 1500) end
end

-- make the decor carry the current papers; auto = called by the background check (quiet unless something changed)
publish = function(auto, relayout)
    local key = HE.HouseKey()
    local rec = record(key)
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
    local list = W.Carriers()
    local stub = rec.stubborn or {}
    local place, start, used = W.Build(mine, list, function(id) return stub[Id64ToString(id)] end)
    if not place then
        if rec.tooLong ~= text or not auto then
            rec.tooLong = text
            if start == "stubborn" then
                say("Too many pieces of decor here won't take the hidden words, so visitors will need your code for now (/ephemera share).")
            else
                say(string.format("Your papers here are a little too long to hide in this home's decor (it has %d small pieces). " ..
                    "Shorten them a bit, or visitors will need your code (/ephemera share).", #list))
            end
        end
        rec.text = text                          -- don't try again until the papers or the decor change
        rec.place = {}
        rec.ids = {}
        return
    end
    rec.tooLong = nil
    local inUse, changes = {}, 0
    for pos, v in pairs(place) do
        local id = list[pos]
        local ids = Id64ToString(id)
        inUse[ids] = true
        if W.ReadPiece(id) ~= v then
            local p, y, r = HousingEditorGetFurnitureOrientation(id)
            -- remember how the piece really sits: first time we use it, or when you've turned it by hand since
            if not rec.orig[ids] or turnedByHand(id, rec.orig[ids]) then
                rec.orig[ids] = { p = p, y = y, r = r }
            end
            setPiece(id, v, rec.orig[ids]); changes = changes + 1
        end
    end
    for ids, o in pairs(rec.orig) do
        if not inUse[ids] then restorePiece(StringToId64(ids), o); rec.orig[ids] = nil end
    end
    rec.text, rec.place, rec.ids = text, {}, {}
    for pos, v in pairs(place) do rec.place[#rec.place + 1] = { pos = pos, v = v, ids = Id64ToString(list[pos]) } end
    rec.values = nil
    if changes == 0 then
        if not auto and not relayout then say("Your papers are already in your decor. Visitors can read them without a code.") end
        return
    end
    if not auto and not relayout then
        say(string.format("Writing your papers into %d pieces of decor (about %d seconds)...", used, math.ceil(changes * 0.12) + 2))
    end
    verifyLater(key, list, place, auto)
end

local function ready()
    -- only the owner: a friend with decorating rights would otherwise overwrite the owner's words with their own
    return GetCurrentZoneHouseId() ~= 0 and IsOwnerOfCurrentHouse() and GetHousingEditorMode() == HOUSING_EDITOR_MODE_DISABLED
        and not busy and not IsUnitInCombat("player")
end

-- the background check: cheap when nothing changed (compares the text and the pieces it put the words on)
local lastCheck = 0
function W.Maintain()
    if HE.sv.walkinOff or not ready() then return end
    local now = GetFrameTimeSeconds()
    if now - lastCheck < 15 then return end
    lastCheck = now
    local key = HE.HouseKey()
    local mine = HE.sv.mine[key]
    local rec = HE.sv.walkin and HE.sv.walkin[key]
    if not mine or next(mine) == nil then
        if rec then publish(true) end
        return
    end
    if not rec or not rec.place or rec.text ~= W.PapersToText(mine) then
        if rec and rec.place and rec.place[1] then record(key).announce = true end
        return publish(true)
    end
    if not rec.place[1] then return end          -- too long / too stubborn: waits for a change to the papers
    local list = W.Carriers()
    for _, e in ipairs(rec.place) do
        local id = list[e.pos]
        if not id or Id64ToString(id) ~= e.ids or W.ReadPiece(id) ~= e.v then return publish(true) end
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
    publish(false)
end

-- put every piece back exactly how it was
function W.Unpublish(silent)
    local key = HE.HouseKey()
    local rec = HE.sv.walkin and HE.sv.walkin[key]
    if not rec or not next(rec.orig) then if not silent then say("Nothing to undo here.") end return end
    local n = 0
    for ids, o in pairs(rec.orig) do restorePiece(StringToId64(ids), o); n = n + 1 end
    HE.sv.walkin[key] = nil
    if not silent then say(string.format("Putting %d pieces of decor back exactly how they were.", n)) end
end

-- one line for the writer window: can visitors read this home's papers without a code?
function W.StatusText()
    if not IsOwnerOfCurrentHouse() then return "" end
    if HE.sv.walkinOff then return "|c999999Visitors need your code: walk-in papers are off (/ephemera walkin on).|r" end
    local key = HE.HouseKey()
    local mine = HE.sv.mine[key]
    if not mine or next(mine) == nil then return "" end
    local rec = HE.sv.walkin and HE.sv.walkin[key]
    if rec and rec.tooLong and rec.tooLong == W.PapersToText(mine) then
        return "|cd0a050Too long to hide in this home's decor: visitors need your code (Share), or shorten a paper.|r"
    end
    if busy then return "|cbbbbbbPutting your papers into your decor...|r" end
    if rec and rec.place and rec.place[1] and rec.text == W.PapersToText(mine) then
        return "|c80d080Visitors can read this home's papers without a code.|r"
    end
    return "|cbbbbbbYour saved papers go into your decor by themselves within a few seconds (outside the housing editor).|r"
end

---------------------------------------------------------------- slash commands
HE.SUBCOMMANDS = HE.SUBCOMMANDS or {}
HE.SUBCOMMANDS.publish = function() W.Publish() end
HE.SUBCOMMANDS.unpublish = function() HE.sv.walkinOff = true; W.Unpublish() end
HE.SUBCOMMANDS.walkin = function(rest)
    rest = zo_strlower(rest or "")
    if rest == "off" then
        HE.sv.walkinOff = true
        if canEdit() then W.Unpublish() end
        say("Walk-in papers are off: your decor stays exactly as you place it, and visitors need your code (/ephemera share). /ephemera walkin on to turn it back on.")
        return
    elseif rest == "on" then
        HE.sv.walkinOff = nil
        lastCheck = 0
        say("Walk-in papers are on.")
        if ready() then publish(false) end
        return
    end
    if busy then say("Still writing your papers into your decor, one moment...") return end
    local list = W.Carriers()
    local papers, why = W.ReadHome()
    local n = 0
    if papers then for _ in pairs(papers) do n = n + 1 end end
    say(string.format("Walk-in%s: %d pieces of decor can carry words here. %s", HE.sv.walkinOff and " (off)" or "", #list,
        papers and string.format("Read %d paper%s from the decor.", n, n == 1 and "" or "s") or ("No words found (" .. tostring(why) .. ").")))
end
