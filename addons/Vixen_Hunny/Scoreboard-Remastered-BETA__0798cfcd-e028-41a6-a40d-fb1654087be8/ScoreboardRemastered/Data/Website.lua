-- Battleground results for the ranked website, for its ELO ladder.
--
-- Add-ons can't talk to the internet, so this works like the Ranked API add-on: it opens
-- BASE/submit in the browser (ESO asks first) with the result in the address and an
-- HMAC-SHA256 signature made with your website key. The key itself is never sent.
--
-- The result, as the server reads it (server/bg_elo.py must match this):
--   BG1|you|battleground|gameType|teamSize|seconds|ended|team~score~...|name~team~score~left~...
-- Names are lower case, the player list is without the @. "~" separates the lists because
-- a URL keeps it as it is, so the address stays short.
--
-- With "Send the full scoreboard" on (the default) the whole match goes instead: every
-- score, medal and fight stat. That takes more than one address, see "the whole match".
local SBR = ScoreboardRemastered
local Web = {}
SBR.Website = Web

local BASE = "https://battlegrounds.demoness.site"

---------------------------------------------------------------------------
-- HMAC-SHA256
---------------------------------------------------------------------------
local MOD = 4294967296
local floor, byte, char, rep = math.floor, string.byte, string.char, string.rep

local function Words(hex)
    local list = {}
    for w in hex:gmatch("%x%x%x%x%x%x%x%x") do list[#list + 1] = tonumber(w, 16) end
    return list
end
-- the standard's constants
local H0 = Words("6a09e667bb67ae853c6ef372a54ff53a510e527f9b05688c1f83d9ab5be0cd19")
local K = Words("428a2f9871374491b5c0fbcfe9b5dba53956c25b59f111f1923f82a4ab1c5ed5"
    .. "d807aa9812835b01243185be550c7dc372be5d7480deb1fe9bdc06a7c19bf174"
    .. "e49b69c1efbe47860fc19dc6240ca1cc2de92c6f4a7484aa5cb0a9dc76f988da"
    .. "983e5152a831c66db00327c8bf597fc7c6e00bf3d5a7914706ca635114292967"
    .. "27b70a852e1b21384d2c6dfc53380d13650a7354766a0abb81c2c92e92722c85"
    .. "a2bfe8a1a81a664bc24b8b70c76c51a3d192e819d6990624f40e3585106aa070"
    .. "19a4c1161e376c082748774c34b0bcb5391c0cb34ed8aa4a5b9cca4f682e6ff3"
    .. "748f82ee78a5636f84c878148cc7020890befffaa4506cebbef9a3f7c67178f2")

local function Rotate(x, n)
    local p = 2 ^ n
    return floor(x / p) + (x % p) * (MOD / p)
end

-- message -> 32 raw bytes. BitAnd / BitXor are ESO's own.
local function Sha256(message)
    local And, Xor = BitAnd, BitXor
    local bits = #message * 8
    local data = message .. "\128" .. rep("\0", (55 - #message) % 64 + 4)
        .. char(floor(bits / 16777216) % 256, floor(bits / 65536) % 256, floor(bits / 256) % 256, bits % 256)
    local h, w = {}, {}
    for i = 1, 8 do h[i] = H0[i] end
    for start = 1, #data, 64 do
        for i = 1, 16 do
            local a, b, c, d = byte(data, start + i * 4 - 4, start + i * 4 - 1)
            w[i] = a * 16777216 + b * 65536 + c * 256 + d
        end
        for i = 17, 64 do
            local x, y = w[i - 15], w[i - 2]
            local s0 = Xor(Xor(Rotate(x, 7), Rotate(x, 18)), floor(x / 8))
            local s1 = Xor(Xor(Rotate(y, 17), Rotate(y, 19)), floor(y / 1024))
            w[i] = (w[i - 16] + s0 + w[i - 7] + s1) % MOD
        end
        local a, b, c, d, e, f, g, hh = unpack(h)
        for i = 1, 64 do
            local s1 = Xor(Xor(Rotate(e, 6), Rotate(e, 11)), Rotate(e, 25))
            local ch = Xor(And(e, f), And(MOD - 1 - e, g))
            local t1 = hh + s1 + ch + K[i] + w[i]
            local s0 = Xor(Xor(Rotate(a, 2), Rotate(a, 13)), Rotate(a, 22))
            local maj = Xor(Xor(And(a, b), And(a, c)), And(b, c))
            a, b, c, d, e, f, g, hh = (t1 + s0 + maj) % MOD, a, b, c, (d + t1) % MOD, e, f, g
        end
        local sums = { a, b, c, d, e, f, g, hh }
        for i = 1, 8 do h[i] = (h[i] + sums[i]) % MOD end
    end
    local out = {}
    for i = 1, 8 do
        local v = h[i]
        out[i] = char(floor(v / 16777216), floor(v / 65536) % 256, floor(v / 256) % 256, v % 256)
    end
    return table.concat(out)
end

local function Mask(key, mask)
    local out = {}
    for i = 1, 64 do out[i] = char(BitXor(byte(key, i) or 0, mask)) end
    return table.concat(out)
end

function Web.Sign(key, message)
    if #key > 64 then key = Sha256(key) end
    local digest = Sha256(Mask(key, 0x5c) .. Sha256(Mask(key, 0x36) .. message))
    local hex = {}
    for i = 1, 32 do hex[i] = string.format("%02x", byte(digest, i)) end
    return table.concat(hex)
end

---------------------------------------------------------------------------
-- the key from the website, shared with the Ranked API add-on when it's installed
---------------------------------------------------------------------------
local function Ranked()
    local R = _G.RankedApi
    return type(R) == "table" and type(R.GetCode) == "function" and type(R.SetCode) == "function" and R or nil
end

function Web:GetCode()
    local R = Ranked()
    return SBR.sv.webCode or (R and R.GetCode()) or nil
end

-- 16 letters and digits, or the 5 digits older accounts have until they log in again.
-- Returns false for anything else. Empty clears it.
function Web:SetCode(code)
    code = tostring(code or ""):gsub("%s+", ""):lower()
    local R = Ranked()
    if code == "" then
        SBR.sv.webCode = nil
        if R and R.ClearCode then R.ClearCode() end
        return true
    end
    if not (code:match("^%d%d%d%d%d$") or (#code == 16 and code:match("^%w+$"))) then return false end
    -- Ranked API before 0.5.0 refuses the long key: keep it here then
    SBR.sv.webCode = code
    if R and R.SetCode(code) ~= false then SBR.sv.webCode = nil end
    return true
end

---------------------------------------------------------------------------
-- the result
---------------------------------------------------------------------------
local function Whole(v) return type(v) == "number" and math.max(0, floor(v + 0.5)) or 0 end
local function Encode(s)
    return (s:gsub("[^%w%-_%.~]", function(c) return string.format("%%%02X", byte(c)) end))
end
-- nothing in a name may look like a separator
local function Name(s) return ((s or ""):gsub("^@", ""):gsub("[|~%c]", ""):lower()) end

-- match -> payload, or nil and why not
function Web:BuildPayload(match)
    if not match then return nil, "there's no finished match yet" end
    SBR.Realize(match)
    if not (match.endedAt and (match.result == "won" or match.result == "lost" or match.result == "tie")) then
        return nil, "only matches played to the end can be ranked"
    end
    if Name(match.account) == "" then return nil, "this match has no account name" end
    local players, inTeam = {}, {}
    for _, p in pairs(match.players or {}) do
        local name = Name(p.displayName)
        if name ~= "" and p.team then
            players[#players + 1] = { name, p.team, Whole(p.scores and p.scores.SCORE), p.left and 1 or 0 }
            inTeam[p.team] = true
        end
    end
    table.sort(players, function(a, b) return a[1] < b[1] end)
    -- round-based modes are decided by rounds won, like the result itself
    local rounds = false
    for _, t in pairs(match.teams or {}) do
        if Whole(t.roundsWon) > 0 then rounds = true end
    end
    local ids, teams, list = {}, {}, {}
    for id in pairs(inTeam) do ids[#ids + 1] = id end
    table.sort(ids)
    if #ids < 2 then return nil, "it only has players from one team" end
    for _, id in ipairs(ids) do
        local t = match.teams and match.teams[id] or {}
        local value = t.score
        if rounds then value = t.roundsWon end
        teams[#teams + 1] = string.format("%d~%d", id, Whole(value))
    end
    for _, p in ipairs(players) do list[#list + 1] = string.format("%s~%d~%d~%d", p[1], p[2], p[3], p[4]) end
    return string.format("BG1|@%s|%d|%d|%d|%d|%d|%s|%s", Name(match.account), Whole(match.battlegroundId),
        Whole(match.gameType), Whole(match.teamSize), Whole(match.duration), Whole(match.endedAt),
        table.concat(teams, "~"), table.concat(list, "~"))
end

---------------------------------------------------------------------------
-- the whole match, for /api/bg/submit/full (server/bg_full.py reads it: the order of
-- everything here is the format, so change both or neither)
--
-- A stream of bits, 6 to a character. Player stats go column by column, and each column
-- only takes as many bits as its largest value needs.
---------------------------------------------------------------------------
local MAX_URL = 1950 -- Windows opens addresses up to about 2000 characters
local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local INDEX = {}
for i = 1, 62 do INDEX[byte(ALPHABET, i)] = i - 1 end
local MATCH_KEYS = { "battlegroundId", "gameType", "teamSize", "numTeams", "numRounds", "startedAt", "endedAt", "duration", "localTeam" }
local SCORE_KEYS = {
    "SCORE", "KILL", "DEATH", "ASSISTS", "DAMAGE_DONE", "HEALING_DONE", "FLAG_CAPTURED", "KILLED_FLAG_CARRIER",
    "FLAG_CARRIED_TIME", "CAPTURE_DEFENSE_POINTS", "KILL_STREAK", "DAMAGE_TAKEN", "DAMAGED_FLAG_CARRIER",
    "HEALED_FLAG_CARRIER", "CAPTURE_KILLED_ATTACKER", "CAPTURE_KILLED_DEFENDER", "HEALING_DEFENDERS",
    "DAMAGE_SHIELDS_GRANTED", "BUFFS_GRANTED", "DEBUFFS_GRANTED", "FLAG_RETURNED", "RELIC_CAPTURED", "CAPTURE_POINT",
}
local FIGHT_KEYS = {
    "damageDone", "healingDone", "damageTaken", "healingTaken", "dps", "hps", "killingBlows", "deaths", "interrupts",
    "interrupted", "ccApplied", "ccTaken", "damageShielded", "damageBlocked", "mitigated", "overheal", "critRate",
    "healCritRate", "maxHit", "lightAttacks", "heavyAttacks", "skillCasts", "ultimates", "weaves", "fights", "activeTime",
}
local VS_KEYS = { "damageFromYou", "damageToYou", "healedByYou", "healedYou", "killedByYou", "killedYou" }
local RESULT = { won = 0, lost = 1, tie = 2 }

local function Writer()
    local w = { out = {}, acc = 0, n = 0 }
    function w:put(value, width)
        for i = width - 1, 0, -1 do
            self.acc, self.n = self.acc * 2 + floor(value / 2 ^ i) % 2, self.n + 1
            if self.n == 6 then
                self.out[#self.out + 1] = ALPHABET:sub(self.acc + 1, self.acc + 1)
                self.acc, self.n = 0, 0
            end
        end
    end
    local function Width(value)
        local width = 0
        while value >= 2 ^ width do width = width + 1 end
        return width
    end
    -- nothing is 0, so values go one higher
    function w:number(v)
        if type(v) ~= "number" then return self:put(0, 1) end
        v = Whole(v) + 1
        self:put(1, 1)
        self:put(Width(v), 6)
        self:put(v, Width(v))
    end
    function w:text(s)
        s = type(s) == "string" and s or ""
        if #s > 255 then s = "" end
        self:put(#s, 8)
        for i = 1, #s do
            local b = byte(s, i)
            if INDEX[b] then self:put(INDEX[b], 6)
            elseif b == 32 then self:put(62, 6)
            else self:put(63, 6) self:put(b, 8) end
        end
    end
    -- list[1..count], gaps allowed; kept to two decimals when any value has them
    function w:column(list, count)
        local scale, top = 1, 0
        for i = 1, count do
            if type(list[i]) == "number" and list[i] % 1 ~= 0 then scale = 100 end
        end
        local values = {}
        for i = 1, count do
            values[i] = type(list[i]) == "number" and Whole(list[i] * scale) + 1 or 0
            top = math.max(top, values[i])
        end
        self:put(Width(top), 6)
        self:put(scale == 100 and 1 or 0, 1)
        for i = 1, count do self:put(values[i], Width(top)) end
    end
    function w:finish()
        if self.n > 0 then self:put(0, 6 - self.n) end
        return table.concat(self.out)
    end
    return w
end

-- match -> the whole of it as one text, or nil and why not
function Web:BuildFull(match)
    local ok, why = self:BuildPayload(match)
    if not ok then return nil, why end
    local w = Writer()
    for _, k in ipairs({ "id", "name", "gameTypeName", "account", "character" }) do w:text(match[k]) end
    w:put(RESULT[match.result], 2)
    for _, k in ipairs(MATCH_KEYS) do w:number(match[k]) end

    local ids = {}
    for id in pairs(match.teams or {}) do ids[#ids + 1] = id end
    table.sort(ids)
    w:put(#ids, 3)
    for _, id in ipairs(ids) do
        local t = match.teams[id]
        w:number(id) w:text(t.name) w:text(t.color) w:number(t.score) w:number(t.roundsWon)
    end

    local players = {}
    for key, p in pairs(match.players) do players[#players + 1] = { key = tostring(key), p = p } end
    table.sort(players, function(a, b) return a.key < b.key end)
    while #players > 63 do table.remove(players) end
    local count = #players

    -- texts many players share are written once
    local function Shared(max)
        local list, at = {}, {}
        return list, function(key, value)
            if key == nil then return nil end
            if not at[key] then
                if #list == max then return nil end
                list[#list + 1] = value or key
                at[key] = #list
            end
            return at[key] - 1
        end
    end
    local classes, ClassAt = Shared(63)
    local sources, SourceAt = Shared(63)
    local medals, MedalAt = Shared(255)
    local class, source, earned, which, times = {}, {}, {}, {}, {}
    for i, e in ipairs(players) do
        local p, n = e.p, 0
        class[i] = ClassAt(p.className)
        source[i] = SourceAt(p.fight and p.fight.source)
        for _, m in ipairs(p.medals or {}) do
            local at = MedalAt(m.id or m.name, m)
            if at then
                n = n + 1
                which[#which + 1], times[#times + 1] = at, m.count or 1
            end
        end
        earned[i] = n
    end
    w:put(#classes, 6)
    for _, c in ipairs(classes) do w:text(c) end
    w:put(#sources, 6)
    for _, s in ipairs(sources) do w:text(s) end
    w:put(#medals, 8)
    for _, m in ipairs(medals) do w:text(m.name) w:number(m.id) end

    w:put(count, 6)
    for _, e in ipairs(players) do w:text(e.p.characterName) w:text(e.p.displayName) end
    local function Column(get)
        local list = {}
        for i, e in ipairs(players) do list[i] = get(e.p) end
        w:column(list, count)
    end
    Column(function(p) return p.team end)
    Column(function(p) return p.classId end)
    w:column(class, count)
    Column(function(p) return p.isLocal and 1 or 0 end)
    Column(function(p) return p.left and 1 or 0 end)
    Column(function(p) return p.lives end)
    for _, k in ipairs(SCORE_KEYS) do Column(function(p) return p.scores and p.scores[k] end) end
    Column(function(p) return p.medalCount end)
    for _, k in ipairs(FIGHT_KEYS) do Column(function(p) return p.fight and p.fight[k] end) end
    for _, k in ipairs(VS_KEYS) do Column(function(p) return p.vs and p.vs[k] end) end
    w:column(source, count)
    w:column(earned, count)
    w:column(which, #which)
    w:column(times, #times)
    return w:finish()
end

---------------------------------------------------------------------------
-- sending
---------------------------------------------------------------------------
-- match -> the list of addresses to open, or nil and why not
function Web:BuildURLs(match)
    local payload, why = self:BuildPayload(match)
    if not payload then return nil, why end
    local code = self:GetCode()
    if not code then return nil, "log in on the website, then type /sbr key and the key it shows you" end
    local account = match.account:gsub("^@?", "@", 1) -- with its capitals: the website tells names apart by them
    if not SBR.sv.uploadFull then
        return { string.format("%s/submit?account=%s&payload=%s&code=%s", BASE, Encode(account), Encode(payload), self.Sign(code, payload)) }
    end
    local data = self:BuildFull(match)
    local ended = Whole(match.endedAt)
    local format = "%s/api/bg/submit/full?a=%s&m=%d&p=%d&n=%d&d=%s&code=%s"
    local size = MAX_URL - #string.format(format, BASE, Encode(account), ended, 10, 10, "", rep("0", 64))
    local count, urls = math.ceil(#data / size), {}
    for i = 1, count do
        local d = data:sub((i - 1) * size + 1, i * size)
        local code_ = self.Sign(code, string.format("BG2|%s|%d|%d|%d|%s", account, ended, i, count, d))
        urls[i] = string.format(format, BASE, Encode(account), ended, i, count, d, code_)
    end
    return urls
end

function Web:CanUpload(match)
    return SBR.HasAPI("RequestOpenUnsafeURL") and self:BuildPayload(match) ~= nil
end

-- ESO asks before each address and only shows one question at a time, so every press
-- sends the next part, then starts over.
local progress = {} -- match id -> { sent = parts sent so far, count = parts }

function Web:ButtonText(match)
    local p = match and progress[match.id]
    return p and string.format("Upload part %d of %d", p.sent + 1, p.count) or "Upload to ladder"
end

-- The newest match that can be ranked: one you left early is skipped.
function Web:LatestMatch()
    local history = SBR.MatchLog:GetHistory()
    for i = #history, 1, -1 do
        if self:BuildPayload(history[i]) then return history[i] end
    end
    return nil
end

-- One line for the settings: which match the upload button sends, and how far it is.
function Web:LatestText()
    local m = self:LatestMatch()
    if not m then return "Finish a battleground and you can upload it here." end
    local result = ({ won = "Victory", lost = "Defeat", tie = "Draw" })[m.result]
    local text = string.format("%s, %s, %s.", m.name or "Battleground", result, SBR.FormatTimestamp(m.endedAt))
    if not self:GetCode() then return text .. " Enter your website key below first." end
    local p = progress[m.id]
    if p then return string.format("%s Press again to send part %d of %d.", text, p.sent + 1, p.count) end
    return text
end

function Web:Upload(match)
    local urls, why = self:BuildURLs(match)
    if not urls then
        SBR.Print("Can't upload: %s.", why)
        return false
    end
    if not SBR.HasAPI("RequestOpenUnsafeURL") then
        SBR.Print("This version of ESO can't open web pages.")
        return false
    end
    local p = progress[match.id]
    local part = p and p.count == #urls and p.sent + 1 or 1
    RequestOpenUnsafeURL(urls[part])
    if part < #urls then
        progress[match.id] = { sent = part, count = #urls }
        SBR.Print("Part %d of %d is opening in your browser. Press Upload again (or type /sbr upload) for the next one.", part, #urls)
    else
        progress[match.id] = nil
        SBR.Print("Opening your browser to send the result. The page says whether it was saved.")
    end
    return true
end

function Web:OpenLadder()
    if SBR.HasAPI("RequestOpenUnsafeURL") then RequestOpenUnsafeURL(BASE .. "/bg") end
end

-- Out of the battleground after a finished match.
function Web:OnMatchLeft(match)
    if SBR.sv.autoUpload and self:GetCode() and self:CanUpload(match) then self:Upload(match) end
end
ScoreboardRemastered.Mark("Data/Website.lua")
