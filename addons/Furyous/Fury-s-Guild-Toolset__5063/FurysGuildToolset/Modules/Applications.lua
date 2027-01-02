-- Applications log: a running list of every guild application GT sees, with the application text, when
-- they applied and what was done with it, plus accept, decline, whisper, mail and blacklist from a
-- right-click menu. It is a third view of the Recruit tab (zones, scoreboard, applications), part of
-- the Recruit module and its saved settings.

local GT = FurysGuildToolset
local U = GT.Util
local Recruit = GT:GetModule("recruit")
Recruit.appInner = {}   -- what the Applications files share
local I = Recruit.appInner
local d = Recruit.defaults
d.appLog = false        -- keep the applications log
d.appKeepDays = 90      -- closed applications are kept this many days
d.appChat = false       -- chat line when a new application comes in
d.apps = {}             -- ["guildId:@account"] = record (see Scan)
d.appShow = "pending"   -- view filter: "pending" (pending first, then the rest), "all", "a", "d", "w", "x", "j", "i", "n"
d.appGuild = 0          -- view filter: 0 = every guild

local EVENTS = "FurysGuildToolset_RecruitApps"
local ACCEPT_ALL_GAP_MS = 1000
local EXPIRED_SLACK = 300   -- gone within 5 minutes of its end time = expired
local INVITE_SETTLE = 60    -- an invite has to be this old before "not in the invite list" counts

local function Key(guildId, name) return guildId .. ":" .. zo_strlower(name) end
-- Waiting for an answer: yours to an application, or theirs to an invite.
local function IsPending(r) return r.st == "p" or r.st == "i" end
local function Life() return MAX_GUILD_APPLICATION_TIME_IN_DAYS * 86400 end

local function LevelText(r)
    if not (r.lv or r.cp) then return "-" end   -- whisper invites: the game gives no level
    if (r.cp or 0) > 0 then return string.format(GetString(SI_LIBFURY_W_CP_N), r.cp) end
    return GetString(SI_FURYSGUILDTOOLSET_LV) .. tostring(r.lv or "?")
end

-- Switches

function Recruit:ListenApps()
    if self.sv.appLog then
        if self.appsListening then return end
        self.appsListening = true
        -- Every invite you send (game menu, chat name menu, this addon). A hook can't be taken off, so
        -- it is set the first time the log is on; AppInvited checks the switch.
        if not self.inviteHooked then
            self.inviteHooked = true
            ZO_PreHook("GuildInvite", function(guildId, name) self:AppInvited(guildId, name) end)
        end
        self.appData = self.appData or {}
        local function Arrived(_, guildId) self.appData[guildId] = true; self:AppScan(guildId); self:AppChanged() end
        EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_GUILD_FINDER_GUILD_NEW_APPLICATIONS, Arrived)
        EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_GUILD_FINDER_APPLICATION_RESULTS_GUILD, Arrived)
        EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_GUILD_FINDER_PROCESS_APPLICATION_RESPONSE, function(_, guildId, account, result)
            self:AppResponse(guildId, account, result)
        end)
        EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_GUILD_MEMBER_ADDED, function(_, guildId, name) self:AppJoined(guildId, name) end)
        EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_GUILD_INVITE_REMOVED, function(_,
            guildId) self:AppScan(guildId); self:AppChanged() end)
        EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_PLAYER_ACTIVATED, function()
            EVENT_MANAGER:UnregisterForEvent(EVENTS, EVENT_PLAYER_ACTIVATED)
            self.appsQuiet = true   -- no chat lines for what was already waiting at login
            self:AppScanAll()
            self.appsQuiet = false
        end)
        self:AppPrune()
    elseif self.appsListening then
        self.appsListening = false
        for _, event in ipairs({ EVENT_GUILD_FINDER_GUILD_NEW_APPLICATIONS, EVENT_GUILD_FINDER_APPLICATION_RESULTS_GUILD,
                EVENT_GUILD_FINDER_PROCESS_APPLICATION_RESPONSE, EVENT_GUILD_MEMBER_ADDED, EVENT_GUILD_INVITE_REMOVED,
                    EVENT_PLAYER_ACTIVATED }) do
            EVENT_MANAGER:UnregisterForEvent(EVENTS, event)
        end
        self.acceptQueue = nil
        if self.view == "apps" then self.view = "zones" end
    end
end

function Recruit:AppChanged()
    if self:BarWanted() then self:UpdateBar() end
    GT.Report:RefreshIfShown()
end

function Recruit:AppPrune()
    local cutoff = GetTimeStamp() - self.sv.appKeepDays * 86400
    for key, r in pairs(self.sv.apps) do
        if not IsPending(r) and (r.done or r.seen or 0) < cutoff then self.sv.apps[key] = nil end
    end
end

-- Reading the game's list

function Recruit:AppScanAll()
    for _, guildId in ipairs(U.GetGuildIds()) do self:AppScan(guildId) end
end

-- Saves every application the game lists for this guild and closes the ones that are gone.
-- record = { g, n (@account), c (character), lv, cp, cl (class id), al (alliance), ap
-- (achievement points), m (text), seen, at (applied), exp (expires), st, by, done, times }
function Recruit:AppScan(guildId)
    if not self.sv.appLog then return end
    local apps, now = self.sv.apps, GetTimeStamp()
    local here, new = {}, {}
    local count = GetGuildFinderNumGuildApplications(guildId)
    for i = 1, count do
        local level, cp, alliance, classId, account, character, points, text = GetGuildFinderGuildApplicationInfoAt(guildId, i)
        account = U.NormalizeName(account)
        local key = Key(guildId, account)
        here[key] = true
        local r = apps[key]
        if not r or r.st ~= "p" then
            r = { g = guildId, n = account, seen = now, st = "p", times = (r and r.times or 0) + 1 }
            apps[key] = r
            new[#new + 1] = r
        end
        r.c, r.lv, r.cp, r.cl, r.al, r.ap, r.m = character, level, cp, classId, alliance, points, text
        r.exp = now + GetGuildFinderGuildApplicationDuration(guildId, i)
        r.at = math.min(r.seen, r.exp - Life())
    end
    -- An empty list only counts once the game has sent this guild's applications this session.
    if count > 0 or (self.appData and self.appData[guildId]) then
        for key, r in pairs(apps) do
            if r.g == guildId and r.st == "p" and not here[key] then self:AppClose(r, now) end
        end
    end
    -- Past its end time is expired whatever the list says.
    for key, r in pairs(apps) do
        if r.g == guildId and r.st == "p" and not here[key] and r.exp and r.exp + EXPIRED_SLACK < now then
            self:AppClose(r, now)
        end
    end
    if #new > 0 and self.sv.appChat and not self.appsQuiet then self:AppTell(guildId, new) end
    self:AppInvites(guildId, now)
end

-- A whisper invite you sent. An open application for them stays as it is. Every invite you send is
-- logged; text = what they whispered, nil for a plain invite (src "i").
function Recruit:AppInvited(guildId, name, text)
    if not self.sv.appLog then return end
    name = U.NormalizeName(name)
    if U.IsMember(guildId, name) then return end
    local key, now = Key(guildId, name), GetTimeStamp()
    local r = self.sv.apps[key]
    if r and r.st == "p" then return end
    if not text and r and r.st == "i" and r.src == "w" then return end   -- keep what they whispered
    self.sv.apps[key] = { g = guildId, n = name, seen = now, at = now, st = "i", src = text and "w" or "i", m = text,
        by = GetDisplayName(), times = (r and r.times or 0) + 1 }
    self:AppChanged()
end

-- Whisper invites still waiting: joined, or no longer in the game's invite list (no answer).
local function OpenInvites(guildId)
    local open = {}
    for i = 1, GetNumGuildInvitees(guildId) do
        open[zo_strlower(U.NormalizeName(GetGuildInviteeInfo(guildId, i)))] = true
    end
    return open
end

function Recruit:AppInvites(guildId, now)
    local open
    for _, r in pairs(self.sv.apps) do
        local mine = r.g == guildId and r.st == "i"
        if mine and U.IsMember(guildId, r.n) then
            r.st, r.done = "j", now
        elseif mine and now - r.seen > INVITE_SETTLE then
            open = open or OpenInvites(guildId)
            if not open[zo_strlower(r.n)] then r.st, r.done = "n", now end
        end
    end
    -- Every invite the game lists shows as Invited, also ones sent by other officers or before the log
    -- was on.
    for i = 1, GetNumGuildInvitees(guildId) do
        local name = U.NormalizeName(GetGuildInviteeInfo(guildId, i))
        local key = Key(guildId, name)
        local r = self.sv.apps[key]
        local justCanceled = r and r.st == "c" and now - (r.done or 0) < INVITE_SETTLE
        if not (r and (r.st == "i" or r.st == "p")) and not justCanceled and not U.IsMember(guildId, name) then
            self.sv.apps[key] = { g = guildId, n = name, seen = now, at = now, st = "i", src = "i", times = (r and r.times or 0) + 1 }
        end
    end
end

-- An application left the list: what happened to it, as far as anyone can tell.
function Recruit:AppClose(r, now)
    local told = self.appResult and self.appResult[Key(r.g, r.n)]
    if told then
        r.st, r.by = told.st, told.by
    elseif U.IsMember(r.g, r.n) then
        r.st = "a"
    elseif r.exp and r.exp - now <= EXPIRED_SLACK then
        r.st = "x"
    else
        r.st = "w"
    end
    r.done = now
end

function Recruit:AppTell(guildId, list)
    local names = {}
    for i, r in ipairs(list) do
        if i > 3 then
            names[#names + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE), #list - 3)
            break
        end
        names[#names + 1] = string.format("%s (%s)", r.n, LevelText(r))
    end
    U.Tell("recruit", "imp",
        GetString(#list == 1 and SI_FURYSGUILDTOOLSET_NEW_TO_1_APPLICATION or SI_FURYSGUILDTOOLSET_NEW_TO_N_APPLICATIONS),
        U.GuildName(guildId),
        table.concat(names, ", "), Recruit.Link(GetString(SI_FURYSGUILDTOOLSET_SEE_APPLICATIONS), "apps", guildId, ""))
end

-- Outcomes

-- The answer to an accept or decline you sent (also a rescind, when the game sends one).
function Recruit:AppResponse(guildId, account, result)
    account = U.NormalizeName(account)
    local st
    if result == GUILD_PROCESS_APP_RESPONSE_APPLICATION_PROCESSED_ACCEPT then st = "a"
    elseif result == GUILD_PROCESS_APP_RESPONSE_APPLICATION_PROCESSED_DECLINE then st = "d"
    elseif result == GUILD_PROCESS_APP_RESPONSE_APPLICATION_PROCESSED_RESCIND then st = "w"
    elseif result == GUILD_PROCESS_APP_RESPONSE_APPLICANT_IN_MAX_GUILDS then
        self:AppFiveGuilds(guildId, account)
    end
    if st then
        local key = Key(guildId, account)
        local by
        if st ~= "w" then by = GetDisplayName() end   -- a withdrawn one has nobody who acted
        self.appResult = self.appResult or {}
        self.appResult[key] = { st = st, by = by }
        local r = self.sv.apps[key]
        if r then
            if r.st == "p" or r.st == "w" or r.st == "x" then r.st, r.done = st, GetTimeStamp() end
            r.by = by or r.by
        end
    end
    self.appData = self.appData or {}
    self.appData[guildId] = true
    self:AppScan(guildId)
    self:AppChanged()
    local q = self.acceptQueue
    if q and q.guildId == guildId and zo_strlower(q.names[q.i] or "") == zo_strlower(account) then
        zo_callLater(function() self:AcceptNext() end, ACCEPT_ALL_GAP_MS)
    end
end

-- Roster history: who accepted, declined or blacklisted an applicant (any officer).
function Recruit:AppHistory(guildId, info)
    local t = info.eventType
    local st = (t == GUILD_HISTORY_ROSTER_EVENT_APPLICATION_ACCEPTED and "a")
        or (t == GUILD_HISTORY_ROSTER_EVENT_APPLICATION_DECLINED and "d")
        or (t == GUILD_HISTORY_ROSTER_EVENT_ADDED_TO_BLACKLIST and "b") or nil
    if not st then return end
    local r = self.sv.apps[Key(guildId, U.NormalizeName(info.targetDisplayName or ""))]
    -- Only events about this application, not an older one of theirs.
    if not r or info.timestampS < (r.at or r.seen) - 60 then return end
    if st == "b" then
        if r.st == "p" then return end   -- blacklisted while still applying: the decline follows
        if r.st == "a" or r.st == "j" then return end
        r.st = "b"
    else
        if r.st == "b" and st == "d" then return end
        r.st = st
    end
    r.by = U.NormalizeName(info.actingDisplayName or "")
    r.done = r.done or info.timestampS
    GT.Report:RefreshIfShown()
end

-- Someone with a closed application joined after all (an invite, or an accept we missed).
function Recruit:AppJoined(guildId, name)
    local r = self.sv.apps[Key(guildId, U.NormalizeName(name))]
    if not r then return end
    if r.st == "p" then
        self:AppScan(guildId)
    elseif r.st == "w" or r.st == "x" or r.st == "d" or r.st == "i" or r.st == "n" or r.st == "c" then
        r.st, r.done = "j", GetTimeStamp()
    end
    self:AppChanged()
end

-- Accepting a player who is in five guilds fails. The Guild Crier's "already in 5 guilds"
-- whisper goes in the chat box (you press Enter), if you aren't typing.
function Recruit:AppFiveGuilds(guildId, account)
    local text
    for _, m in ipairs(GT.Crier.Messages()) do
        if m.cat == "Applications" and m.chan == "whisper" and m.text then text = m.text break end
    end
    if text and not CHAT_SYSTEM:IsTextEntryOpen() then
        text = text:gsub("{guild}", function() return U.GuildName(guildId) end)
        StartChatInput(text, CHAT_CHANNEL_WHISPER, account)
        U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_ALREADY_IN_5_GUILDS_SO), account)
    else
        U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_ALREADY_IN_5_GUILDS_SO_2), account)
    end
end

I.ACCEPT_ALL_GAP_MS, I.Key, I.IsPending, I.LevelText = ACCEPT_ALL_GAP_MS, Key, IsPending, LevelText
