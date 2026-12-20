-- Ranked API - battlegrounds.
--
-- Sends finished battlegrounds to the website. BattlegroundRecorder.lua records them; a
-- finished match is kept here as the text that gets uploaded.
--
-- If you also have Scoreboard Remastered, its battle report has an upload button that
-- calls B:Upload(). Nothing here needs it.
--
-- Like duels, a match goes out by opening an address in the browser (ESO asks first),
-- signed with HMAC-SHA256 and your website key. The key itself is never sent.
--
-- The short form, for /submit, only has names, teams and scores:
--   BG1|you|battleground|gameType|teamSize|seconds|ended|team~score~...|name~team~score~left~...
-- Names are lower case, the player list is without the @. "~" separates the lists because
-- a URL keeps it as it is.
-- The full form (the default) has every score, medal and fight stat, see "the whole match".

RankedApi = RankedApi or {}
local R = RankedApi
local B = {}
R.Battlegrounds = B

local floor, byte, rep = math.floor, string.byte, string.rep

local function Say(text, ...)
    if select("#", ...) > 0 then text = string.format(text, ...) end
    d("[Ranked API] " .. text)
end

---------------------------------------------------------------------------
-- the short form
---------------------------------------------------------------------------
local function Whole(v) return type(v) == "number" and math.max(0, floor(v + 0.5)) or 0 end
local function Encode(s)
    return (s:gsub("[^%w%-_%.~]", function(c) return string.format("%%%02X", byte(c)) end))
end
-- nothing in a name may look like a separator
local function Name(s) return ((s or ""):gsub("^@", ""):gsub("[|~%c]", ""):lower()) end

-- match -> payload, or nil and why not
function B:BuildPayload(match)
    if not match then return nil, "there's no finished match yet" end
    if match.short then return match.short end -- one of ours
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
B.SCORE_KEYS = SCORE_KEYS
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
function B:BuildFull(match)
    local ok, why = self:BuildPayload(match)
    if not ok then return nil, why end
    if match.full then return table.concat(match.full) end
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
-- finished matches
---------------------------------------------------------------------------
local MAX_MATCHES = 20
local PIECE = 1900 -- saved variables only hold texts up to about 2000 characters

-- Called by the recorder. Keeps what an upload needs, and returns it; nil if this match
-- can't be ranked.
function B:Save(match)
    local short = self:BuildPayload(match)
    if not short then return nil end
    local full, pieces = self:BuildFull(match), {}
    for i = 1, #full, PIECE do pieces[#pieces + 1] = full:sub(i, i + PIECE - 1) end
    local saved = { id = match.id, name = match.name, battlegroundId = match.battlegroundId, account = match.account,
        result = match.result, endedAt = match.endedAt, short = short, full = pieces }
    local list = R.sv.bgMatches
    list[#list + 1] = saved
    while #list > MAX_MATCHES do table.remove(list, 1) end
    return saved
end

-- Scoreboard Remastered's report hands us its own record of a match. Ours is the one that
-- counts: sending both would put the match on the website twice.
local function Ours(match)
    if not match or match.short then return match end
    for _, m in ipairs(R.sv.bgMatches) do
        if m.battlegroundId == match.battlegroundId and math.abs(m.endedAt - (match.endedAt or 0)) <= 30 then return m end
    end
    return match -- from before we recorded them
end

---------------------------------------------------------------------------
-- sending
---------------------------------------------------------------------------
-- ESO asks before each address and only shows one question at a time, so every upload
-- sends the next part, then starts over.
local progress = {} -- match id -> { sent = parts sent so far, count = parts }

-- match, part -> the address to open and how many parts there are, or nil and why not
function B:BuildURL(match, part)
    local payload, why = self:BuildPayload(match)
    if not payload then return nil, why end
    local code = R.GetCode()
    if not code then return nil, "log in on the website, then type /rankedkey and the key it shows you" end
    local Sign = R.Crypto.HmacSha256Hex
    local account = match.account:gsub("^@?", "@", 1) -- with its capitals: the website tells names apart by them
    if not R.sv.bgFull then
        return string.format("%s/submit?account=%s&payload=%s&code=%s", R.BASE, Encode(account), Encode(payload), Sign(code, payload)), 1
    end
    local data = self:BuildFull(match)
    local ended = Whole(match.endedAt)
    local format = "%s/api/bg/submit/full?a=%s&m=%d&p=%d&n=%d&d=%s&code=%s"
    local size = MAX_URL - #string.format(format, R.BASE, Encode(account), ended, 10, 10, "", rep("0", 64))
    local count = math.ceil(#data / size)
    if part > count then part = 1 end
    local d = data:sub((part - 1) * size + 1, part * size)
    local signature = Sign(code, string.format("BG2|%s|%d|%d|%d|%s", account, ended, part, count, d))
    return string.format(format, R.BASE, Encode(account), ended, part, count, d, signature), count
end

function B:CanUpload(match)
    return self:BuildPayload(match) ~= nil
end

function B:ButtonText(match)
    match = Ours(match)
    local p = match and progress[match.id]
    return p and string.format("Upload part %d of %d", p.sent + 1, p.count) or "Upload to ladder"
end

-- asks: AskUpload brings up the next part by itself
function B:Upload(match, asks)
    match = Ours(match)
    local p = match and progress[match.id]
    local part = p and p.sent + 1 or 1
    local url, count = self:BuildURL(match, part)
    if not url then
        Say("Can't upload the battleground: %s.", count)
        return false
    end
    -- the number of parts changed (the full scoreboard was switched on or off): start over
    if p and p.count ~= count then
        part = 1
        url = self:BuildURL(match, part)
    end
    RequestOpenUnsafeURL(url)
    if part < count then
        progress[match.id] = { sent = part, count = count }
        Say("Opening browser to send the battleground, part %d of %d (click Confirm). %s", part, count,
            asks and "You'll be asked about the next part." or "Then type /rankedbg for the next part.")
    else
        progress[match.id] = nil
        Say("Opening browser to send the battleground (click Confirm).")
    end
    return true
end

function B:LatestMatch()
    local list = R.sv.bgMatches
    return list[#list]
end

-- One line for the settings: which match the upload button sends, and how far it is.
function B:LatestText()
    local m = self:LatestMatch()
    if not m then return "Finish a battleground and you can upload it here." end
    local result = ({ won = "Victory", lost = "Defeat", tie = "Draw" })[m.result]
    local text = string.format("%s, %s, %s.", m.name or "Battleground", result, ZO_FormatDurationAgo(GetTimeStamp() - m.endedAt))
    if not R.HasCode() then return text .. " Set your website code first." end
    local p = progress[m.id]
    if p then return string.format("%s Press again to send part %d of %d.", text, p.sent + 1, p.count) end
    return text
end

function B:OpenLadder() RequestOpenUnsafeURL(R.BASE .. "/bg") end

---------------------------------------------------------------------------
-- after each battleground
---------------------------------------------------------------------------
-- Asks first, and again for every further part.
function B:AskUpload(match)
    local result = ({ won = "Victory", lost = "Defeat", tie = "Draw" })[match.result]
    local text = string.format("%s: %s.", match.name or "Battleground", result)
    local p = progress[match.id]
    if p then text = string.format("%s\n\nConfirm the browser question for part %d first. Send part %d of %d now?", text, p.sent, p.sent + 1, p.count) end
    R.AskUpload(text, function()
        if B:Upload(match, true) and progress[match.id] then B:AskUpload(match) end
    end)
end

local reminded = false
function B:OnMatchLeft(match)
    if not R.sv.bgAuto then return end
    if not R.HasCode() then
        if not reminded then
            reminded = true
            Say("Battleground not sent: no code set. Log in on the website, run /rankedkey <code>, then /rankedbg.")
        end
        return
    end
    B:AskUpload(match)
end

-- Called from Core.lua once the saved variables are there.
function R.InitializeBattlegrounds()
    B:StartRecorder()
end

-- /rankedbg      : upload the latest battleground (or the next part of it)
-- /rankedbg <n>  : upload saved match n (1 = oldest)
-- /rankedbg ladder : open the battleground ladder
SLASH_COMMANDS["/rankedbg"] = function(arg)
    arg = (arg or ""):gsub("%s+", ""):lower()
    if arg == "ladder" then return B:OpenLadder() end
    if arg == "" then return B:Upload(B:LatestMatch()) end
    local n = tonumber(arg)
    if not n then return Say("Usage: /rankedbg, /rankedbg <match number> or /rankedbg ladder") end
    B:Upload(R.sv.bgMatches[n])
end
