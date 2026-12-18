--[[
    Arena - Sync

    Authenticated sync for the official website ladder. This layer is OPTIONAL and
    invisible to gameplay: Arena queues, duels, rates and records matches exactly the
    same whether or not the player ever runs Arena Companion. Nothing here prompts,
    blocks or warns during a queue or a match. The companion app is just a dumb file
    reader: after /reloadui, a logout or a zone change writes SavedVariables to disk,
    it uploads whatever this file queued in the outbox.

    How a result becomes trustworthy
      * On first run the addon generates its own secret key, in game, from local
        entropy (see EnsureIdentity). There are no manual keys: nobody is added by
        hand, and the key never leaves this player's SavedVariables except inside
        outbox records the companion forwards to the server.
      * When a match finishes, the addon builds one canonical payload string from
        facts both clients already agree on (the shared match id, winner, loser,
        round score, zone) and signs it with HMAC-SHA256 keyed by that secret.
        The result is a "duel code". A result typed up outside the game carries no
        code, and a code for one match cannot be reused for another, so the server
        can tell a played duel from a hand-posted one.
      * Both players' clients sign the same payload with their own keys. The server
        pairs the two reports by match id, checks the payloads are byte-identical
        and verifies each code against the key that account registered with.

    SHA-256 / HMAC-SHA256 are implemented in pure Lua below: ESO runs Lua 5.1 with
    no crypto library, and there is no guarantee a global `bit` library exists, so
    32-bit operations are done arithmetically (doubles are exact up to 2^53, and
    these functions only ever hash short strings, so speed does not matter).
]]

local A = ArenaAddon
local S = {}
A.Sync = S

---------------------------------------------------------------------------
-- 32-bit arithmetic helpers (no `bit` library, no bitwise operators)
---------------------------------------------------------------------------

local MOD = 4294967296 -- 2^32

local POW2 = {}
for i = 0, 32 do
    POW2[i] = 2 ^ i
end

local function band(a, b)
    local result, weight = 0, 1
    a, b = a % MOD, b % MOD
    while a > 0 or b > 0 do
        local abit, bbit = a % 2, b % 2
        if abit == 1 and bbit == 1 then
            result = result + weight
        end
        a = (a - abit) / 2
        b = (b - bbit) / 2
        weight = weight * 2
    end
    return result
end

local function bor(a, b)
    local result, weight = 0, 1
    a, b = a % MOD, b % MOD
    while a > 0 or b > 0 do
        local abit, bbit = a % 2, b % 2
        if abit == 1 or bbit == 1 then
            result = result + weight
        end
        a = (a - abit) / 2
        b = (b - bbit) / 2
        weight = weight * 2
    end
    return result
end

local function bxor(a, b)
    local result, weight = 0, 1
    a, b = a % MOD, b % MOD
    while a > 0 or b > 0 do
        local abit, bbit = a % 2, b % 2
        if abit ~= bbit then
            result = result + weight
        end
        a = (a - abit) / 2
        b = (b - bbit) / 2
        weight = weight * 2
    end
    return result
end

local function bnot(a)
    return (MOD - 1) - (a % MOD)
end

local function rotr(x, n)
    x = x % MOD
    return (math.floor(x / POW2[n]) + (x % POW2[n]) * POW2[32 - n]) % MOD
end

local function shr(x, n)
    return math.floor((x % MOD) / POW2[n])
end

local function add32(...)
    local sum = 0
    for i = 1, select("#", ...) do
        sum = sum + select(i, ...)
    end
    return sum % MOD
end

---------------------------------------------------------------------------
-- SHA-256
---------------------------------------------------------------------------

local K = {
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}

local H_INIT = {
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
}

-- Runs the compression over one message and returns the 8 state words.
local function Sha256Words(message)
    local length = #message
    local bitLength = length * 8

    -- Padding: 0x80, zeros, then the 64-bit big-endian bit length. Our messages are
    -- far below 2^32 bits, so the high length word is 0.
    local padded = message .. "\128"
    local zeroCount = (56 - (#padded % 64)) % 64
    padded = padded .. string.rep("\0", zeroCount)
    padded = padded .. "\0\0\0\0"
        .. string.char(
            math.floor(bitLength / 16777216) % 256,
            math.floor(bitLength / 65536) % 256,
            math.floor(bitLength / 256) % 256,
            bitLength % 256)

    local h = {}
    for i = 1, 8 do
        h[i] = H_INIT[i]
    end

    local w = {}
    for blockStart = 1, #padded, 64 do
        for i = 0, 15 do
            local o = blockStart + i * 4
            w[i + 1] = string.byte(padded, o) * 16777216
                + string.byte(padded, o + 1) * 65536
                + string.byte(padded, o + 2) * 256
                + string.byte(padded, o + 3)
        end
        for i = 17, 64 do
            local x, y = w[i - 15], w[i - 2]
            local s0 = bxor(bxor(rotr(x, 7), rotr(x, 18)), shr(x, 3))
            local s1 = bxor(bxor(rotr(y, 17), rotr(y, 19)), shr(y, 10))
            w[i] = add32(w[i - 16], s0, w[i - 7], s1)
        end

        local a, b, c, d, e, f, g, hh = h[1], h[2], h[3], h[4], h[5], h[6], h[7], h[8]
        for i = 1, 64 do
            local bigS1 = bxor(bxor(rotr(e, 6), rotr(e, 11)), rotr(e, 25))
            local ch = bxor(band(e, f), band(bnot(e), g))
            local temp1 = add32(hh, bigS1, ch, K[i], w[i])
            local bigS0 = bxor(bxor(rotr(a, 2), rotr(a, 13)), rotr(a, 22))
            local maj = bxor(bxor(band(a, b), band(a, c)), band(b, c))
            local temp2 = add32(bigS0, maj)
            hh, g, f, e, d, c, b, a = g, f, e, add32(d, temp1), c, b, a, add32(temp1, temp2)
        end
        h[1] = add32(h[1], a)
        h[2] = add32(h[2], b)
        h[3] = add32(h[3], c)
        h[4] = add32(h[4], d)
        h[5] = add32(h[5], e)
        h[6] = add32(h[6], f)
        h[7] = add32(h[7], g)
        h[8] = add32(h[8], hh)
    end
    return h
end

local function WordsToBytes(words)
    local bytes = {}
    for i = 1, 8 do
        local v = words[i]
        bytes[#bytes + 1] = string.char(
            math.floor(v / 16777216) % 256,
            math.floor(v / 65536) % 256,
            math.floor(v / 256) % 256,
            v % 256)
    end
    return table.concat(bytes)
end

local function WordsToHex(words)
    local parts = {}
    for i = 1, 8 do
        local v = words[i]
        parts[#parts + 1] = string.format("%04x%04x", math.floor(v / 65536), v % 65536)
    end
    return table.concat(parts)
end

-- SHA-256 of a string, as 64 lowercase hex characters.
function S.Sha256Hex(message)
    return WordsToHex(Sha256Words(message or ""))
end

-- SHA-256 of a string, as the raw 32 bytes.
function S.Sha256Bytes(message)
    return WordsToBytes(Sha256Words(message or ""))
end

---------------------------------------------------------------------------
-- HMAC-SHA256 (RFC 2104). The key is used as the raw bytes of the string
-- given: for Arena identities that string is the 64-character hex key, so the
-- HMAC key is those 64 ASCII characters. The server must do exactly the same
-- (see SERVER-SPEC.md).
---------------------------------------------------------------------------

function S.HmacSha256Hex(key, message)
    key = key or ""
    if #key > 64 then
        key = S.Sha256Bytes(key)
    end
    if #key < 64 then
        key = key .. string.rep("\0", 64 - #key)
    end
    local ipad, opad = {}, {}
    for i = 1, 64 do
        local byte = string.byte(key, i)
        ipad[#ipad + 1] = string.char(bxor(byte, 0x36))
        opad[#opad + 1] = string.char(bxor(byte, 0x5c))
    end
    local inner = S.Sha256Bytes(table.concat(ipad) .. (message or ""))
    return WordsToHex(Sha256Words(table.concat(opad) .. inner))
end

---------------------------------------------------------------------------
-- Identity: generated in game on first run. No manual keys, ever.
---------------------------------------------------------------------------

local OUTBOX_MAX = 100

local function NextSeq()
    local sv = A.sv
    sv.outboxSeq = (sv.outboxSeq or 0) + 1
    return sv.outboxSeq
end

-- Keeps the outbox at OUTBOX_MAX entries, dropping the oldest match entries
-- first. A pending register entry is never dropped: without it the server does
-- not know this identity's key, and every later match would be unverifiable.
function S.TrimOutbox()
    local outbox = A.sv and A.sv.outbox
    if type(outbox) ~= "table" then
        return
    end
    while #outbox > OUTBOX_MAX do
        local dropIndex = nil
        for i = 1, #outbox do
            if outbox[i].type == "match" then
                dropIndex = i
                break
            end
        end
        if not dropIndex then
            return
        end
        table.remove(outbox, dropIndex)
    end
end

local function QueueRecord(record)
    local sv = A.sv
    if type(sv.outbox) ~= "table" then
        sv.outbox = {}
    end
    record.seq = NextSeq()
    sv.outbox[#sv.outbox + 1] = record
    S.TrimOutbox()
end

-- Builds local entropy and hashes it into a 64-hex-character secret key. The
-- inputs do not need to be secret individually; mixed with the game clock at
-- millisecond resolution and several random draws, the digest is not something
-- another player can reproduce or guess.
local function GenerateKey()
    local parts = {}
    parts[#parts + 1] = tostring(GetTimeStamp())
    parts[#parts + 1] = tostring(GetGameTimeMilliseconds())
    parts[#parts + 1] = tostring(GetDisplayName())

    -- A cheap display-name hash so the seed differs per account even if two
    -- players happen to generate a key in the same second.
    local nameHash = 0
    local name = GetDisplayName() or ""
    for i = 1, #name do
        nameHash = (nameHash * 31 + string.byte(name, i)) % MOD
    end
    math.randomseed((GetTimeStamp() % 2147483646) + (GetGameTimeMilliseconds() % 1000003) + nameHash % 100000)
    for _ = 1, 8 do
        parts[#parts + 1] = tostring(math.random(0, 2147483646))
        parts[#parts + 1] = tostring(GetGameTimeMilliseconds())
    end

    if type(GetNumCharacters) == "function" and type(GetCharacterName) == "function" then
        local ok, count = pcall(GetNumCharacters)
        if ok and type(count) == "number" then
            for i = 1, count do
                local okName, charName = pcall(GetCharacterName, i)
                if okName and charName then
                    parts[#parts + 1] = tostring(charName)
                end
            end
        end
    end

    return S.Sha256Hex(table.concat(parts, "|"))
end

-- Returns the saved identity, creating it (and queueing its one registration
-- record) on first call. Safe to call any time after saved variables load.
function S.EnsureIdentity()
    local sv = A.sv
    if not sv then
        return nil
    end
    if type(sv.identity) == "table" and sv.identity.key and sv.identity.key ~= "" then
        return sv.identity
    end
    local identity = {
        account = GetDisplayName(),
        key = GenerateKey(),
        created = GetTimeStamp(),
    }
    sv.identity = identity
    QueueRecord({
        type = "register",
        account = identity.account,
        key = identity.key,
        addonVersion = A.version,
        created = identity.created,
    })
    A.Debug("Sync identity created for " .. tostring(identity.account) .. "; registration queued.")
    return identity
end

function S.HasIdentity()
    local sv = A.sv
    return type(sv and sv.identity) == "table" and sv.identity.key ~= nil and sv.identity.key ~= ""
end

---------------------------------------------------------------------------
-- Match records and duel codes
---------------------------------------------------------------------------

-- The one canonical payload both clients build for the same match. Byte
-- identity matters: names are lowercased, the match id is already in its
-- canonical (Protocol.MatchId) order, and the round scores are the winner's
-- and loser's, which both clients agree on whichever side they were on.
function S.CanonicalPayload(m, won)
    local me = GetDisplayName()
    local opp = m.opponent.displayName
    local winner, loser, winnerRounds, loserRounds
    if won then
        winner, loser = me, opp
        winnerRounds, loserRounds = m.myScore, m.oppScore
    else
        winner, loser = opp, me
        winnerRounds, loserRounds = m.oppScore, m.myScore
    end
    return string.format("ARENA1|%s|%s|%s|%d|%d|%d",
        tostring(m.id or ""),
        string.lower(winner),
        string.lower(loser),
        winnerRounds,
        loserRounds,
        tonumber(m.zoneId) or 0),
        winner, loser, winnerRounds, loserRounds
end

-- Signs the finished match and queues it for the companion. Returns the
-- payload and code so Match.Finish can also stamp them on the history entry.
function S.RecordMatch(m, won, how)
    local identity = S.EnsureIdentity()
    if not identity then
        return nil, nil
    end
    local payload, winner, loser, winnerRounds, loserRounds = S.CanonicalPayload(m, won)
    local code = S.HmacSha256Hex(identity.key, payload)
    QueueRecord({
        type = "match",
        id = m.id,
        me = GetDisplayName(),
        opp = m.opponent.displayName,
        won = won,
        my = m.myScore,
        their = m.oppScore,
        winner = winner,
        loser = loser,
        winnerRounds = winnerRounds,
        loserRounds = loserRounds,
        zone = tonumber(m.zoneId) or 0,
        started = m.startedAt,
        ended = GetTimeStamp(),
        mode = m.mode,
        how = how,
        payload = payload,
        code = code,
        account = identity.account,
        key = identity.key,
    })
    return payload, code
end

---------------------------------------------------------------------------
-- /arena sync: informational only. The key itself is never printed.
---------------------------------------------------------------------------

function S.PrintStatus()
    local sv = A.sv
    if not sv then
        return
    end
    if S.HasIdentity() then
        A.Print(string.format("Sync identity: %s (key created %s, stored only in your SavedVariables).",
            sv.identity.account, A.FormatAgo(sv.identity.created)))
    else
        A.Print("Sync identity: not created yet. It is generated automatically the first time Arena needs it.")
    end
    local pending = type(sv.outbox) == "table" and #sv.outbox or 0
    A.Print(string.format("Sync outbox: %d record(s) waiting. Arena Companion uploads them after /reloadui or logout; playing without the companion is fine, those matches just never reach the website ladder.", pending))
end

function S.Init()
    -- Wrapped by the caller as well; identity creation must never break start-up.
    S.EnsureIdentity()
end
