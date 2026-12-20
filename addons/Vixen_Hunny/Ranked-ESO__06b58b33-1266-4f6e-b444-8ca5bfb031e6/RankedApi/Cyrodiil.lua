-- Ranked API - Cyrodiil.
--
-- Records each visit to Cyrodiil as a session and asks to send it to the website when you
-- leave, like duels and battlegrounds: an address opened in the browser (ESO asks first), signed
-- with your website key.
--
--   kills           your killing blows on players
--   deaths          when a player had a hand in it, from the death recap
--   assists         someone you hit in the last ASSIST_SECONDS died to another player
--                   (the kill feed, when ESO sends it, adds to all three and has @names)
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
local SAME_DEATH_MS = 10000 -- reports of a death this close together are about the same one
local AP_KILL_MS = 1500     -- how long to wait for other reports after AP for a kill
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
local recentHits = {}    -- character name -> { at = when you last hit them (ms), isPlayer }
local counts = {}        -- character name ("" for your own deaths) -> the last death counted
local known = {}         -- character name -> { display = @name, alliance }
local blowOnYou          -- the last killing blow a player dealt you
local signals = { feed = 0, blows = 0, died = 0, dead = 0, ap = 0 } -- what the game reported, for /rankedcyro status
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
--
-- No single event tells them all: the kill feed alone can stay silent. So every source
-- that knows about a death reports it to Count(), which counts each death once.
---------------------------------------------------------------------------
local function AddEvent(kind, name, alliance)
    current[kind .. "s"] = current[kind .. "s"] + 1
    local list, event = current.events, { t = math.max(0, GetTimeStamp() - current.startedAt), kind = kind, name = name, alliance = alliance or 0 }
    if #list < MAX_EVENTS then list[#list + 1] = event end
    return event
end

-- character names of players end in ^Mx or ^Fx, those of guards and monsters don't
local function IsPlayerName(raw)
    return type(raw) == "string" and (raw:find("%^[MmFf]x") ~= nil or known[Clean(raw)] ~= nil)
end

local function IsRecent(at, ms) return at ~= nil and GetGameTimeMilliseconds() - at <= ms end

-- who: the character name of the enemy. Reports of the same death within SAME_DEATH_MS are
-- one death; a later one can still add the @name or turn an assist into a kill.
local function Count(kind, who, display, alliance, guess)
    local k = known[who]
    if not display or display == "" then display = k and k.display end
    if Num(alliance) == 0 then alliance = k and k.alliance end
    local key = kind == "death" and "" or who
    local record = counts[key]
    if record and not IsRecent(record.at, SAME_DEATH_MS) then record = nil end
    if not record and kind == "assist" and not guess then
        -- we only knew that someone died: now we know who
        for other, r in pairs(counts) do
            if r.guess and IsRecent(r.at, SAME_DEATH_MS) then
                record, counts[other] = r, nil
                r.event.name, r.event.alliance = who, 0
                break
            end
        end
    end
    if record then
        local event = record.event
        if display then event.name = display end
        if Num(alliance) > 0 then event.alliance = alliance end
        if not guess then record.guess = nil end
        if kind == "kill" and event.kind == "assist" then
            event.kind = "kill"
            current.kills, current.assists = current.kills + 1, current.assists - 1
        end
    else
        record = { at = GetGameTimeMilliseconds(), guess = guess, event = AddEvent(kind, display or who, alliance) }
    end
    counts[key] = record
    if kind ~= "death" then recentHits[who] = nil end
    C:Changed()
    return record
end

local function YouHit(who) return IsRecent(recentHits[who] and recentHits[who].at, ASSIST_SECONDS * 1000) end

local function WasCounted(who) return IsRecent(counts[who] and counts[who].at, SAME_DEATH_MS) end

-- the kill feed
local function OnKillFeed(_, _, killer, killerCharacter, killerAlliance, _, victim, victimCharacter, victimAlliance)
    if not current then return end
    signals.feed = signals.feed + 1
    local me, mine = GetDisplayName(), current.character
    local killerName, victimName = Clean(killerCharacter), Clean(victimCharacter)
    local youKilled, youDied = killer == me or killerName == mine, victim == me or victimName == mine
    if youDied then
        if not youKilled and (killer ~= "" or killerName ~= "") then Count("death", killerName, killer, killerAlliance) end
    elseif youKilled then
        Count("kill", victimName, victim, victimAlliance)
    elseif (YouHit(victimName) or WasCounted(victimName)) and victimAlliance ~= current.alliance then
        Count("assist", victimName, victim, victimAlliance)
    end
end

-- the combat log: killing blows, and deaths of players around you
local function OnDeathResult(_, result, _, _, _, _, sourceName, sourceType, targetName, targetType)
    if not current then return end
    local blow = result == ACTION_RESULT_KILLING_BLOW
    if targetType == COMBAT_UNIT_TYPE_PLAYER then
        if blow and IsPlayerName(sourceName) then blowOnYou = { at = GetGameTimeMilliseconds(), name = Clean(sourceName) } end
        return
    end
    if not IsPlayerName(targetName) then return end
    local who = Clean(targetName)
    if who == current.character then return end
    if blow and (sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET) then
        signals.blows = signals.blows + 1
        Count("kill", who)
    elseif YouHit(who) then
        signals.died = signals.died + 1
        Count("assist", who)
    end
end

-- The player who killed you, from the death recap: the killing blow's, or else one who
-- helped. nil when no player was involved (a guard, a fall).
local function Killer()
    local who, display, alliance
    for i = 1, Num(GetNumKillingAttacks()) do
        if DoesKillingAttackHaveAttacker(i) then
            local raw, _, _, _, isPlayer, _, side, _, name = GetKillingAttackerInfo(i)
            local _, _, _, wasBlow = GetKillingAttackInfo(i)
            if isPlayer and Clean(raw) ~= current.character and (wasBlow or not who) then
                who, display, alliance = Clean(raw), name, side
                if wasBlow then break end
            end
        end
    end
    if not who and blowOnYou and IsRecent(blowOnYou.at, SAME_DEATH_MS) then who = blowOnYou.name end
    return who, display, alliance
end

local function OnPlayerDead()
    local session = current
    if not session then return end
    signals.dead = signals.dead + 1
    -- a moment later, when the death recap is there
    zo_callLater(function()
        if current ~= session then return end
        local who, display, alliance = Killer()
        blowOnYou = nil
        if who then Count("death", who, display, alliance) end
    end, 500)
end

local function OnYourHit(_, _, _, _, _, _, _, _, targetName, targetType, hitValue)
    if targetType == COMBAT_UNIT_TYPE_PLAYER or Num(hitValue) <= 0 or not targetName or targetName == "" then return end
    recentHits[Clean(targetName)] = { at = GetGameTimeMilliseconds(), isPlayer = IsPlayerName(targetName) }
end

-- AP for a kill that nothing else reported: someone you helped to kill died out of the
-- combat log's sight. Most likely the player you hit last.
local function CountAPKill(at)
    for _, r in pairs(counts) do
        if not r.paid and r.event.kind ~= "death" and math.abs(r.at - at) <= AP_KILL_MS then
            r.paid = true
            return
        end
    end
    local who, last
    for name, hit in pairs(recentHits) do
        if hit.isPlayer and at - hit.at <= ASSIST_SECONDS * 1000 and (not last or hit.at > last) then who, last = name, hit.at end
    end
    if who then Count("assist", who, nil, nil, true).paid = true end
end

local function OnAlliancePoints(_, _, _, difference, reason)
    if not current or Num(difference) <= 0 or reason == CURRENCY_CHANGE_REASON_BANK_WITHDRAWAL then return end
    current.ap = current.ap + difference
    if reason == CURRENCY_CHANGE_REASON_KILL then
        signals.ap = signals.ap + 1
        local session, at = current, GetGameTimeMilliseconds()
        zo_callLater(function() if current == session then CountAPKill(at) end end, AP_KILL_MS)
    end
    C:Changed()
end

-- the combat log only has character names: remember the @names of players you look at
local function OnTarget()
    if not IsUnitPlayer("reticleover") then return end
    known[Clean(GetUnitName("reticleover"))] = { display = GetUnitDisplayName("reticleover"), alliance = GetUnitAlliance("reticleover") }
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
    Register("Dead", EVENT_PLAYER_DEAD, OnPlayerDead)
    Register("Target", EVENT_RETICLE_TARGET_CHANGED, OnTarget)
    for _, result in ipairs({ ACTION_RESULT_KILLING_BLOW, ACTION_RESULT_DIED, ACTION_RESULT_DIED_XP }) do
        Register("Death" .. result, EVENT_COMBAT_EVENT, OnDeathResult, REGISTER_FILTER_COMBAT_RESULT, result, REGISTER_FILTER_IS_ERROR, false)
    end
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
    registered, recentHits, counts, known, blowOnYou = {}, {}, {}, {}, nil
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
    recentHits, counts, blowOnYou = {}, {}, nil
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
        C:AskUpload(done)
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

-- asks: AskUpload brings up the next part by itself
function C:Upload(s, asks)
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
        Say("Opening browser to send the Cyrodiil session, part %d of %d (click Confirm). %s", part, count,
            asks and "You'll be asked about the next part." or "Then type /rankedcyro for the next part.")
    else
        self:MarkSent(s)
        Say("Opening browser to send the Cyrodiil session (click Confirm).")
    end
    self:Changed()
    return true
end

-- Asks first, and again for every further part.
function C:AskUpload(s)
    local r = s.record
    local text = string.format("%s: %d kills, %d deaths, %d assists, %d AP.", s.campaign ~= "" and s.campaign or "Cyrodiil",
        r.kills, r.deaths, r.assists, s.ap)
    local p = progress[s.id]
    if p then text = string.format("%s\n\nConfirm the browser question for part %d first. Send part %d of %d now?", text, p.sent, p.sent + 1, p.count) end
    R.AskUpload(text, function()
        if C:Upload(s, true) and progress[s.id] then C:AskUpload(s) end
    end)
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
    elseif arg == "status" then
        Say("%s", C:StatusText())
        Say("Seen since login or /reloadui: %d kill feed lines, %d killing blows, %d deaths of players you hit, %d times AP for a kill, %d own deaths.",
            signals.feed, signals.blows, signals.died, signals.ap, signals.dead)
    elseif arg == "" then C:Upload(C:Latest())
    elseif tonumber(arg) then C:Upload(R.sv.cyroSessions[tonumber(arg)])
    else Say("Usage: /rankedcyro, /rankedcyro <session number>, /rankedcyro status or /rankedcyro ladder") end
end
