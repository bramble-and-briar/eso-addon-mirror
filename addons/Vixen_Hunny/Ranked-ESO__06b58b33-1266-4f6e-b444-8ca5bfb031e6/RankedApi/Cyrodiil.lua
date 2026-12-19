-- Ranked API - Cyrodiil.
--
-- Records each visit to Cyrodiil as a session and sends it to the website when you leave,
-- like duels and battlegrounds: an address opened in the browser (ESO asks first), signed
-- with your website key.
--
--   kills, deaths   ESO's PvP kill feed, as @names
--   assists         someone you hit in the last ASSIST_SECONDS died to another player
--   alliance points every gain, without bank withdrawals
--   combat stats    LibFights, when it's installed: logging runs only while you're there.
--                   Without it a session still has its kills, deaths, assists and AP.
--
-- The session being recorded is in the saved variables, so /reloadui or a short
-- disconnect carries on with it.

RankedApi = RankedApi or {}
local R = RankedApi
local C = {}
R.Cyrodiil = C

local BASE = "https://eso.demoness.site"
local MAX_URL = 1950       -- Windows opens addresses up to about 2000 characters
local MAX_PARTS = 40       -- the most the website takes for one session
local MAX_SESSIONS = 20    -- finished sessions kept
local MAX_EVENTS = 300     -- kills, deaths and assists kept per session
local RESUME_SECONDS = 600 -- back within this: still the same session
local ASSIST_SECONDS = 20
local TOP = 5              -- abilities / players sent per list
local NS = "RankedApi_Cyrodiil"

-- LibFights' fight summary -> the session's totals, added up
local SUMMED = {
    "damage", "directDamage", "dotDamage", "bossDamage", "damageShielded", "overkill", "hits", "crits",
    "healing", "overheal", "selfHealing", "healingTaken", "damageTaken", "mitigated", "shield", "shieldGained",
    "blockedHits", "dodges", "killingBlows", "deaths", "skillCasts", "lightAttacks", "heavyAttacks", "ultimates",
    "weaves", "barSwaps", "interruptsOut", "ccOut", "ccIn", "procActivations", "activeSec",
}

local current            -- the session being recorded (R.sv.cyroCurrent), or nil
local counted = setmetatable({}, { __mode = "k" }) -- LibFights fights already added
local recentHits = {}    -- character name -> when you last hit them (ms)
local feedSeen = {}      -- the kill feed reports some deaths twice
local weLog = false      -- we started LibFights' logging, so we stop it

local floor, byte = math.floor, string.byte
local function Num(v) return type(v) == "number" and v or 0 end
local function Clean(name) return name and name ~= "" and zo_strformat("<<1>>", name) or "" end
local function Say(text, ...)
    if select("#", ...) > 0 then text = string.format(text, ...) end
    d("[Ranked API] " .. text)
end

-- Something the Cyrodiil screen (CyrodiilUI.lua) shows has changed.
function C:Changed()
    if self.UI then self.UI:Refresh() end
end

-- Cyrodiil with its delves and towns; not Imperial City, not a battleground
local function InCyrodiil()
    return IsPlayerInAvAWorld() and not IsInImperialCity() and not IsActiveWorldBattleground()
end

---------------------------------------------------------------------------
-- kills, deaths, assists, AP
---------------------------------------------------------------------------
local function AddEvent(kind, name, alliance)
    current[kind .. "s"] = current[kind .. "s"] + 1
    local list = current.events
    if #list < MAX_EVENTS then
        list[#list + 1] = { t = math.max(0, GetTimeStamp() - current.startedAt), kind = kind, name = name, alliance = alliance }
    end
    C:Changed()
end

local function OnKillFeed(_, _, killer, _, killerAlliance, _, victim, victimCharacter, victimAlliance, _, isKillLocation)
    if not current then return end
    -- The same death can come as a local report and as one for the kill location (ESO's
    -- own chat handler pairs them up too): skip the second.
    local now = GetGameTimeMilliseconds()
    local key = tostring(killer) .. "|" .. tostring(victim)
    local seen = feedSeen[key]
    if seen and seen.location ~= isKillLocation and now - seen.at < 10000 then
        feedSeen[key] = nil
        return
    end
    feedSeen[key] = { location = isKillLocation, at = now }

    local me, victimName = GetDisplayName(), Clean(victimCharacter)
    if victim == me then
        if killer ~= me then AddEvent("death", killer, killerAlliance) end
    elseif killer == me then
        AddEvent("kill", victim, victimAlliance)
    else
        local hit = recentHits[victimName]
        if hit and now - hit <= ASSIST_SECONDS * 1000 and victimAlliance ~= current.alliance then
            AddEvent("assist", victim, victimAlliance)
        end
    end
    recentHits[victimName] = nil
end

local function OnYourHit(_, _, _, _, _, _, _, _, targetName, targetType, hitValue)
    if targetType == COMBAT_UNIT_TYPE_PLAYER or Num(hitValue) <= 0 or not targetName or targetName == "" then return end
    recentHits[Clean(targetName)] = GetGameTimeMilliseconds()
end

local function OnAlliancePoints(_, _, _, difference, reason)
    if current and Num(difference) > 0 and reason ~= CURRENCY_CHANGE_REASON_BANK_WITHDRAWAL then
        current.ap = current.ap + difference
        C:Changed()
    end
end

local registered = {}
local function Register(suffix, event, handler, ...)
    local name = NS .. suffix
    EVENT_MANAGER:RegisterForEvent(name, event, handler)
    if select("#", ...) > 0 then EVENT_MANAGER:AddFilterForEvent(name, event, ...) end
    registered[#registered + 1] = { name, event }
end

local function StartListening()
    if #registered > 0 then return end
    Register("Feed", EVENT_PVP_KILL_FEED_DEATH, OnKillFeed)
    Register("AP", EVENT_ALLIANCE_POINT_UPDATE, OnAlliancePoints)
    -- only your own damage, filtered by the game before it reaches Lua
    for _, result in ipairs({ ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE, ACTION_RESULT_DOT_TICK,
        ACTION_RESULT_DOT_TICK_CRITICAL, ACTION_RESULT_BLOCKED_DAMAGE, ACTION_RESULT_DAMAGE_SHIELDED }) do
        for _, unit in ipairs({ COMBAT_UNIT_TYPE_PLAYER, COMBAT_UNIT_TYPE_PLAYER_PET }) do
            Register("Hit" .. result .. "_" .. unit, EVENT_COMBAT_EVENT, OnYourHit, REGISTER_FILTER_COMBAT_RESULT, result,
                REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, unit, REGISTER_FILTER_IS_ERROR, false)
        end
    end
end

local function StopListening()
    for _, r in ipairs(registered) do EVENT_MANAGER:UnregisterForEvent(r[1], r[2]) end
    registered, recentHits, feedSeen = {}, {}, {}
end

---------------------------------------------------------------------------
-- combat stats from LibFights
---------------------------------------------------------------------------
local function Fights()
    local LF = _G.LibFights
    return type(LF) == "table" and type(LF.Start_Logging) == "function" and type(LF.GetCurrentFight) == "function" and LF or nil
end

local function AddTo(map, name, amount)
    name = Clean(name)
    if name ~= "" and Num(amount) > 0 then map[name] = Num(map[name]) + amount end
end

local function ReadFight(f)
    local s, t = f:GetSummary(), current.totals
    for _, k in ipairs(SUMMED) do t[k] = Num(t[k]) + Num(s[k]) end
    t.fights = Num(t.fights) + 1
    if Num(s.maxHit) > Num(t.maxHit) then
        t.maxHit = s.maxHit
        current.maxHitAbility = Clean(s.maxHitAbility)
    end
    for _, a in ipairs(f:GetAbilityBreakdown("damageOut", "total", 15)) do AddTo(current.abilities, a.name, a.total) end
    for _, a in ipairs(f:GetAbilityBreakdown("healOut", "total", 15)) do AddTo(current.healing, a.name, a.total) end
    for _, x in ipairs(f:GetTargets(15)) do AddTo(current.targets, x.name, x.damage) end
    for _, x in ipairs(f:GetSources(15)) do AddTo(current.sources, x.name, x.damage) end
end

local function AddFight(f)
    if not current or type(f) ~= "table" or counted[f] then return end
    counted[f] = true
    ReadFight(f)
    C:Changed()
end

local function AddRunningFight()
    local LF = Fights()
    if LF then AddFight(LF.GetCurrentFight()) end
end

local function StartFights()
    local LF = Fights()
    if not LF then return end
    if not C.hooked then
        C.hooked = true
        LF.RegisterCallback(LF.EVENTS.FIGHT_ENDED, AddFight)
    end
    -- someone else is logging already: their fights are ours too
    if LF.Is_Logging() then return end
    weLog = LF.Start_Logging({ rawEvents = false, saveFights = false, trackTargetEffects = false, trackPower = false, modelsEnabled = false }) == true
end

local function StopFights()
    if not weLog then return end
    weLog = false
    local LF = Fights()
    if LF then LF.Stop_Logging() end
end

---------------------------------------------------------------------------
-- sessions
---------------------------------------------------------------------------
local function Begin()
    local campaign = GetCurrentCampaignId()
    current = {
        startedAt = GetTimeStamp(), seen = GetTimeStamp(),
        account = GetDisplayName(), character = Clean(GetUnitName("player")),
        classId = GetUnitClassId("player"), className = Clean(GetUnitClass("player")),
        alliance = GetUnitAlliance("player"), campaignId = campaign, campaign = Clean(GetCampaignName(campaign)),
        kills = 0, deaths = 0, assists = 0, ap = 0,
        events = {}, totals = {}, abilities = {}, healing = {}, targets = {}, sources = {},
    }
    R.sv.cyroCurrent = current
end

-- the largest few of a name -> amount map, as a list
local function Largest(map, field)
    local list = {}
    for name, amount in pairs(map) do list[#list + 1] = { name = name, [field] = floor(amount + 0.5) } end
    table.sort(list, function(a, b)
        if a[field] ~= b[field] then return a[field] > b[field] end
        return a.name < b.name
    end)
    for i = #list, TOP + 1, -1 do list[i] = nil end
    return list
end

-- The finished session, with the fields the website's session page shows.
local function Finished(s, endedAt)
    local t = {}
    for k, v in pairs(s.totals) do
        if v > 0 then t[k] = floor(v + 0.5) end
    end
    if Num(t.activeSec) > 0 then
        t.dps, t.hps = floor(Num(t.damage) / t.activeSec + 0.5), floor(Num(t.healing) / t.activeSec + 0.5)
    end
    if Num(t.hits) > 0 then t.critPct = floor(Num(t.crits) / t.hits * 1000 + 0.5) / 10 end
    local duration = math.max(0, endedAt - s.startedAt)
    return {
        id = string.format("%d-%d", s.startedAt, Num(s.campaignId)),
        startedAt = s.startedAt, endedAt = endedAt, duration = duration,
        account = s.account, character = s.character, classId = s.classId, className = s.className,
        alliance = s.alliance, campaign = s.campaign, campaignId = s.campaignId,
        ap = s.ap, maxHitAbility = s.maxHitAbility,
        record = { kills = s.kills, deaths = s.deaths, assists = s.assists, damage = Num(t.damage), healing = Num(t.healing), duration = duration },
        totals = t, events = s.events,
        abilities = Largest(s.abilities, "total"), healing = Largest(s.healing, "total"),
        targets = Largest(s.targets, "damage"), sources = Largest(s.sources, "damage"),
    }
end

local function Finish(endedAt)
    local s = current
    current, R.sv.cyroCurrent = nil, nil
    -- just passing through
    if s.kills + s.deaths + s.assists == 0 and Num(s.totals.damage) + Num(s.totals.healing) == 0 then return end
    local done, list = Finished(s, endedAt), R.sv.cyroSessions
    list[#list + 1] = done
    while #list > MAX_SESSIONS do table.remove(list, 1) end
    C:Changed()
    if not R.sv.cyroAuto then return end
    if R.HasCode() then
        C:Upload(done)
    else
        Say("Cyrodiil session saved, not sent: no code set. Log in on the website, run /rankedkey <code>, then /rankedcyro.")
    end
end

local function OnActivated()
    current = R.sv.cyroCurrent
    local here, now = InCyrodiil(), GetTimeStamp()
    if current then
        AddRunningFight() -- a loading screen ends the fight, maybe only after this
        local same = here and current.account == GetDisplayName() and current.character == Clean(GetUnitName("player"))
            and current.campaignId == GetCurrentCampaignId() and now - Num(current.seen) < RESUME_SECONDS
        if not same then Finish(math.max(current.startedAt, Num(current.seen))) end
    end
    if here and (current or R.sv.cyroRecord) then
        if not current then Begin() end
        current.seen = now
        StartListening()
        -- a moment later, so whoever logged a battleground has stopped after a battleground
        zo_callLater(function() if current then StartFights() end end, 1000)
    else
        StopListening()
        -- a battleground is recorded from these fights too: stop after it
        if not IsActiveWorldBattleground() then StopFights() end
    end
end

-- On: starts right away if you're in Cyrodiil. Off: this visit is still finished.
function C:SetRecording(on)
    R.sv.cyroRecord = on
    if on and not current then OnActivated() end
    self:Changed()
end

-- before a loading screen, /reloadui or logout
local function OnDeactivated()
    if not current then return end
    AddRunningFight()
    current.seen = GetTimeStamp()
end

---------------------------------------------------------------------------
-- sending
--   <BASE>/api/cyro/submit?a=account&s=started&p=part&n=parts&d=data&code=signature
-- d is the packed session in base64url, cut into parts. The signature covers
-- "CY1|account|started|part|parts|data".
---------------------------------------------------------------------------
-- The same text format as SBR.Pack() in Scoreboard Remastered. Keys are sorted: every
-- part is cut from the same text, even when a /reloadui comes in between.
local function Pack(out, v)
    local kind = type(v)
    if kind == "table" then
        local keys = {}
        for k in pairs(v) do
            if k ~= "sent" then keys[#keys + 1] = k end -- ours, not the website's
        end
        table.sort(keys, function(a, b)
            if type(a) == type(b) then return a < b end
            return type(a) == "number"
        end)
        out[#out + 1] = "T"
        for _, k in ipairs(keys) do
            Pack(out, k)
            Pack(out, v[k])
        end
        out[#out + 1] = "E"
    elseif kind == "string" then
        out[#out + 1] = "S" .. #v .. ":" .. v
    elseif kind == "number" then
        out[#out + 1] = string.format(v == floor(v) and "N%d;" or "N%.6g;", v)
    else
        out[#out + 1] = v and "B" or "F"
    end
    return out
end

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local function Base64Url(s)
    local out = {}
    for i = 1, #s, 3 do
        local a, b, c = byte(s, i, i + 2)
        local v = a * 65536 + Num(b) * 256 + Num(c)
        for k = 1, b and (c and 4 or 3) or 2 do
            local index = floor(v / 64 ^ (4 - k)) % 64 + 1
            out[#out + 1] = ALPHABET:sub(index, index)
        end
    end
    return table.concat(out)
end

-- session, part -> the address to open and how many parts there are, or nil and why not.
-- maxUrl: the longest address wanted, if not the longest a browser takes.
function C:BuildURL(s, part, maxUrl)
    if not s then return nil, "there's no finished session yet" end
    local code = R.GetCode()
    if not code then return nil, "log in on the website, then type /rankedkey and the key it shows you" end
    local data = Base64Url(table.concat(Pack({}, s)))
    local format = "%s/api/cyro/submit?a=%s&s=%d&p=%d&n=%d&d=%s&code=%s"
    local account = R.UrlEncode(s.account)
    local size = (maxUrl or MAX_URL) - #string.format(format, BASE, account, s.startedAt, 10, 10, "", string.rep("0", 64))
    size = math.max(size, math.ceil(#data / MAX_PARTS))
    local count = math.ceil(#data / size)
    local d = data:sub((part - 1) * size + 1, part * size)
    local signature = R.Crypto.HmacSha256Hex(code, string.format("CY1|%s|%d|%d|%d|%s", s.account, s.startedAt, part, count, d))
    return string.format(format, BASE, account, s.startedAt, part, count, d, signature), count
end

-- ESO only shows one browser question at a time, so every upload sends the next part,
-- then starts over.
local progress = {} -- session id -> { sent = parts sent so far, count = parts }

function C:Upload(s)
    local p = s and progress[s.id]
    local part = p and p.sent + 1 or 1
    local url, count = self:BuildURL(s, part)
    if not url then
        Say("Can't upload the Cyrodiil session: %s.", count)
        return false
    end
    RequestOpenUnsafeURL(url)
    if part < count then
        progress[s.id] = { sent = part, count = count }
        Say("Opening browser to send the Cyrodiil session, part %d of %d (click Confirm). Then type /rankedcyro for the next part.", part, count)
    else
        self:MarkSent(s)
        Say("Opening browser to send the Cyrodiil session (click Confirm).")
    end
    self:Changed()
    return true
end

-- Every part was opened. Whether the website got them isn't visible from here.
function C:MarkSent(s)
    progress[s.id] = nil
    s.sent = true
end

-- the part the next upload sends, and how many there are (known once one was sent)
function C:NextPart(s)
    local p = progress[s.id]
    return p and p.sent + 1 or 1, p and p.count
end

function C:GetSessions() return R.sv.cyroSessions end

-- the session being recorded as it would be saved now, or nil
function C:Preview()
    if not current then return nil end
    local s = Finished(current, GetTimeStamp())
    s.live = true
    return s
end

function C:HasFights() return Fights() ~= nil end

function C:Latest()
    local list = R.sv.cyroSessions
    return list[#list]
end

-- For the settings: what the upload button sends, and what's going on.
function C:StatusText()
    local s, lines = self:Latest(), {}
    if current then
        lines[1] = string.format("Recording: %d kills, %d deaths, %d assists, %d AP so far.", current.kills, current.deaths, current.assists, current.ap)
    end
    if s then
        local r = s.record
        local text = string.format("%s, %s: %d kills, %d deaths, %d assists, %d AP.", s.campaign ~= "" and s.campaign or "Cyrodiil",
            GetDateStringFromTimestamp(s.startedAt), r.kills, r.deaths, r.assists, s.ap)
        local p = progress[s.id]
        if not R.HasCode() then text = text .. " Set your website code first."
        elseif p then text = string.format("%s Press again to send part %d of %d.", text, p.sent + 1, p.count) end
        lines[#lines + 1] = text
    elseif not current then
        lines[1] = "Visit Cyrodiil and your session shows up here when you leave."
    end
    if not Fights() then lines[#lines + 1] = "Install LibFights to include damage and healing." end
    return table.concat(lines, "\n")
end

function C:OpenLadder() RequestOpenUnsafeURL(BASE .. "/#ladder/cyrodiil") end

-- Called from Core.lua once the saved variables are there.
function R.InitializeCyrodiil()
    EVENT_MANAGER:RegisterForEvent(NS, EVENT_PLAYER_ACTIVATED, OnActivated)
    EVENT_MANAGER:RegisterForEvent(NS, EVENT_PLAYER_DEACTIVATED, OnDeactivated)
end

-- /rankedcyro        : upload the latest session (or the next part of it)
-- /rankedcyro <n>    : upload saved session n (1 = oldest)
-- /rankedcyro ladder : open the Cyrodiil ladder
-- /rankedcyro status : what's being recorded
SLASH_COMMANDS["/rankedcyro"] = function(arg)
    arg = (arg or ""):gsub("%s+", ""):lower()
    if arg == "ladder" then C:OpenLadder()
    elseif arg == "status" then Say("%s", C:StatusText())
    elseif arg == "" then C:Upload(C:Latest())
    elseif tonumber(arg) then C:Upload(R.sv.cyroSessions[tonumber(arg)])
    else Say("Usage: /rankedcyro, /rankedcyro <session number>, /rankedcyro status or /rankedcyro ladder") end
end
